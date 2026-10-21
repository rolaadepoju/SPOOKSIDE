--!strict
-- The match screens, routed by UI/Router (UX/UiRoute decides from server facts only): one view at
-- a time, never two (no duplicate HUD, no second scoreboard), and none at all for a social player
-- on a Hub. The views live in Screens/Match:
--
--   waiting      a night plaque: "Waiting for players" with the server's count
--   select       Match/MonsterSelect (READY), or the quick select for a join in progress
--   hud          Match/KeepHud, or Match/CaptureHud when the round is Capture the Pumpkin
--   ending       TIME! / WINS! stamp
--   top3 · scoreboard · rewards · choice   Match/Postmatch
--   cinematic    nothing here: Presentation/Cinematic owns intro, countdown and outro
--
-- Requests go through the match remotes (RequestLoadout, ReadyUp) and platform intents
-- (casual.playAgain, hub.return); the server checks every one.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local CaptureTeamView = require(UX:WaitForChild("CaptureTeamView"))
local PostmatchView = require(UX:WaitForChild("PostmatchView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))
local UiRoute = require(UX:WaitForChild("UiRoute"))

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Router = require(UI.Router)
local Ink = UI:WaitForChild("Ink")
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Match = script.Parent:WaitForChild("Match")
local MonsterSelect = require(Match:WaitForChild("MonsterSelect"))
local KeepHud = require(Match:WaitForChild("KeepHud"))
local CaptureHud = require(Match:WaitForChild("CaptureHud"))
local Postmatch = require(Match:WaitForChild("Postmatch"))
local WatchBar = require(Match:WaitForChild("WatchBar"))
local CustomLobbyScreen = require(Match:WaitForChild("CustomLobbyScreen"))
local SettingsPanel = require(script.Parent.SettingsPanel)
local TravelCard = require(script.Parent.TravelCard)

local MatchScreens = {}

local NEXT_ROUND_SECONDS = 20 -- mirrors MatchService.NEXT_ROUND_SECONDS (display only)

type Mounted = { frame: Frame, destroy: () -> (), enableChoice: (() -> ())? }

local gui: ScreenGui
local root: Frame
local folder: Folder
local role = ""
local current: Mounted? = nil
local currentView = "none"
local graduating = false -- this player's Yard graduation beat is running (the world takes over)
local currentMatch: string? = nil
local closedSeenAt = 0
local returnsAt: number? = nil
local customStaying = false -- a Custom guest pressed PLAY AGAIN on these results

local function isCustom(): boolean
	return folder:GetAttribute("MatchType") == "Custom"
end

-- This player's seat in the Custom session (the newest "customLobby" push).
local function customSeat(): { isHost: boolean, hostName: string }
	local view = CustomLobbyScreen.latestView()
	local hostId = if typeof(view) == "table" then tonumber(view.hostUserId) else nil
	local hostPlayer = if hostId then Players:GetPlayerByUserId(hostId) else nil
	return {
		isHost = typeof(view) == "table" and view.isHost == true,
		hostName = if hostPlayer then hostPlayer.DisplayName else "the host",
	}
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "A monster"
end

local function clear()
	local mounted = current
	current = nil
	currentView = "none"
	if mounted then
		mounted.destroy()
	end
end

local function settingsSeal(parent: Frame)
	local seal = Controls.seal({
		parent = parent,
		icon = "gear",
		size = 52,
		name = "SettingsSeal",
		onClick = function()
			SettingsPanel.open()
		end,
	})
	seal.AnchorPoint = Vector2.new(1, 0)
	seal.Position = UDim2.new(1, -24, 0, 24)
end

local function waiting(): Mounted
	local frame = Instance.new("Frame")
	frame.Name = "Waiting"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	local plaque = Pieces.plaque(
		frame,
		UDim2.fromOffset(460, 96),
		UDim2.new(0.5, 0, 0, 24),
		Vector2.new(0.5, 0),
		"Waiting"
	)
	Type.label({
		parent = plaque.content,
		text = "Waiting for players",
		role = Theme.type.screen,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 40),
		position = UDim2.fromOffset(0, 12),
		shadow = true,
	})
	local count = Type.label({
		parent = plaque.content,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 24),
		position = UDim2.fromOffset(0, 58),
		shadow = true,
	})
	settingsSeal(frame)
	local alive = true
	task.spawn(function()
		while alive do
			local present = folder:GetAttribute("Present")
			count.Text =
				string.format("%d here", if typeof(present) == "number" then present else 1)
			task.wait(0.5)
		end
	end)
	return {
		frame = frame,
		destroy = function()
			alive = false
			frame:Destroy()
		end,
	}
end

local function ending(): Mounted
	local frame = Instance.new("Frame")
	frame.Name = "Ending"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	local completion = folder:GetAttribute("Completion")
	local text = "Time!"
	if folder:GetAttribute("Mode") == "capture_the_pumpkin" then
		-- Capture ends by its own rules (target, Last Stand, overtime, draw): name the team.
		local capture = Session.json(folder, "Capture")
		text = CaptureTeamView.endingText(if capture then capture.scores else nil)
	else
		local rows = Session.json(folder, "Scores") or {}
		local leader = rows[1]
		if completion == "scoreTarget" and leader then
			text = nameOf(leader.u) .. " wins!"
		end
	end
	Kit.stamp(frame, text, Theme.state.focus, 1.2)
	return {
		frame = frame,
		destroy = function()
			frame:Destroy()
		end,
	}
end

local function countdown(): string
	if UiRoute.socialHost(role) then
		-- The Hub and THE YARD: the automatic way back to the social space (never a next round).
		local at = Session.player:GetAttribute("CasualDecideBy")
		local where = if role == "Beginner" then "Back in the Yard in " else "Back in town in "
		return if typeof(at) == "number"
			then where .. SliceViews.clock(at - Session.serverNow())
			else ""
	elseif role == "Match" and isCustom() then
		-- A Custom session: its results reopen the same lobby (never a trip by themselves).
		local at = returnsAt
		return PostmatchView.customCountdown(
			if at then at - Session.serverNow() else nil,
			customStaying,
			customSeat().hostName
		)
	elseif role == "Match" then
		local at = returnsAt
		return if at
			then "Back to Spookside in " .. SliceViews.clock(at - Session.serverNow())
			else ""
	end
	if closedSeenAt == 0 then
		return "" -- the round has not closed yet: no countdown to show (was "0:00")
	end
	return "Next match in " .. SliceViews.clock(closedSeenAt + NEXT_ROUND_SECONDS - os.clock())
end

local function show(view: string)
	local matchId = folder:GetAttribute("MatchId")
	local sameRound = matchId == currentMatch
	currentMatch = if typeof(matchId) == "string" then matchId else nil
	if not sameRound then
		-- A new round (a Custom session plays several on this server): nothing of the last
		-- round's choice carries over.
		customStaying = false
		returnsAt = nil
	end
	if view == currentView and sameRound then
		return
	end
	-- The rewards sheet stays and grows its choice when the server reaches Closed.
	if
		view == "choice"
		and currentView == "rewards"
		and sameRound
		and current
		and current.enableChoice
	then
		currentView = "choice"
		closedSeenAt = os.clock()
		current.enableChoice()
		return
	end
	clear()
	currentView = view
	gui.Enabled = view ~= "none" and view ~= "cinematic" and not graduating
	if view == "waiting" then
		-- A Custom's lobby (code, roster, host settings, START) is its waiting view.
		if folder:GetAttribute("MatchType") == "Custom" then
			current = CustomLobbyScreen.mount(root, settingsSeal)
		else
			current = waiting()
		end
	elseif view == "select" or view == "quickSelect" then
		local quick = view == "quickSelect"
		current = MonsterSelect.mount(root, {
			quick = quick,
			hub = UiRoute.socialHost(role),
			folder = folder,
			onBack = if UiRoute.socialHost(role) and not quick
				then function()
					Router.setSelectHidden(true)
				end
				else nil,
			onDone = if quick then Router.quickDone else nil,
		})
	elseif view == "hud" then
		local function openSettings()
			SettingsPanel.open()
		end
		-- Capture the Pumpkin has its own HUD (teams, two pumpkins, the Candle); Keep is unchanged.
		current = if CaptureHud.isCapture(folder)
			then CaptureHud.mount(root, folder, openSettings)
			else KeepHud.mount(root, folder, openSettings)
	elseif view == "watch" then
		-- A public-match spectator (Shared/Match/Spectating): the Watching bar, the Settings seal.
		local mounted = WatchBar.mount(root, function(sent: boolean)
			-- A Hub watcher never travels: Leave is only the way back to the plaza view.
			if sent and not UiRoute.socialHost(role) then
				TravelCard.show(TravelCard.LINES.RETURN_SOCIAL)
			end
		end)
		settingsSeal(mounted.frame)
		current = { frame = mounted.frame, destroy = mounted.destroy }
	elseif view == "ending" then
		current = ending()
	elseif view == "top3" then
		current = Postmatch.top3(root, folder, function()
			Router.skipTo("scoreboard")
		end)
	elseif view == "scoreboard" then
		current = Postmatch.scoreboard(root, folder, function()
			Router.skipTo("rewards")
		end)
	elseif view == "rewards" or view == "choice" then
		local mounted = Postmatch.rewards(root, folder, {
			role = role,
			countdown = countdown,
			sent = if role == "Match"
				then function(action: string)
					TravelCard.show(TravelCard.LINES[action] or TravelCard.LINES.RETURN_SOCIAL)
				end
				else nil,
			-- A Custom session plays again on this server (Shared/CustomGames/CustomLobby).
			custom = if role == "Match" and isCustom() then customSeat else nil,
			onCustom = function(action: string)
				local actions = PostmatchView.CUSTOM_ACTIONS
				if action == actions.changeMode then
					CustomLobbyScreen.focusNext("mode")
				elseif action == actions.changeMap then
					CustomLobbyScreen.focusNext("map")
				elseif action == actions.playAgain and not customSeat().isHost then
					customStaying = true -- the countdown now says who it waits for
				end
			end,
		})
		current = mounted
		if view == "choice" then
			closedSeenAt = os.clock()
			if mounted.enableChoice then
				mounted.enableChoice()
			end
		end
	end
end

function MatchScreens.start(placeRole: string)
	role = placeRole
	local found = Session.matchState(60)
	if not found then
		return
	end
	folder = found
	if role == "Match" and isCustom() then
		CustomLobbyScreen.listen() -- the results read the host seat from the session's pushes
	end
	gui = Kit.screen("SpooksideMatch", Theme.layer.match)
	gui.Enabled = false
	root = Kit.root(gui)
	-- A Match server's staging pushes: the automatic return deadline and the quick select.
	Session.on("staging", function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if data.stage == "postMatch" and typeof(data.returnsAt) == "number" then
			returnsAt = data.returnsAt
		elseif data.stage == "quickLoadout" and folder:GetAttribute("Phase") == "Live" then
			Router.requestQuick()
		end
	end)
	TravelCard.listen()
	-- The mode is replicated before Live, but a late change while the HUD is up swaps the HUD.
	folder:GetAttributeChangedSignal("Mode"):Connect(function()
		if currentView == "hud" then
			currentView = "none"
			show("hud")
		end
	end)
	Router.watch(function(route)
		show(route.match)
	end)
	-- The Yard's graduation beat (PlayerGui.SpkData.YardGraduation, Cinematic/YardPresentation) is
	-- the world's moment: the results card would cover the bell, the doors and the opening gate, so
	-- the match layer steps aside while this player's beat runs and comes back if it is cancelled.
	task.spawn(function()
		local holder = Session.player:WaitForChild("PlayerGui"):WaitForChild("SpkData", math.huge)
		local value = holder:WaitForChild("YardGraduation", math.huge)
		local function update()
			local view = Session.data("YardGraduation")
			local stage = if typeof(view) == "table" then view.stage else nil
			local now = typeof(stage) == "string" and stage ~= "none"
			if now ~= graduating then
				graduating = now
				gui.Enabled = currentView ~= "none"
					and currentView ~= "cinematic"
					and not graduating
			end
		end
		value.Changed:Connect(update)
		update()
	end)
end

return MatchScreens
