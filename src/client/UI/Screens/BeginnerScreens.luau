--!strict
-- The Beginner place's own screens (and local test places): the one-line tutorial prompt for the
-- current stage (TIP strip, PlayerGui.SpkData.Tutorial from Systems/TutorialSystem) and the launch
-- roster's unlock choice (Screens/Beginner/RosterChoice over PlayerGui.SpkData.Roster from
-- Systems/RosterSystem, through Platform/RosterClient).
--
-- The roster choice (docs/architecture/HUB_AND_BEGINNER.md §3.1): when the server says a choice is
-- open (the Level 2 or Level 3 pick, or a starter on a place without The First Knock) and it can be
-- made now, the choice sheet opens once no match screen owns the player's attention (outside the
-- loadout and the results). "Later" closes it; a small "New monster" slip then reopens it, and it
-- opens again after the next round. A monster unlocked by itself (Level 4, graduation) gets a
-- stamp. Every decision is the server's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local RosterView = require(UX:WaitForChild("RosterView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)
local RosterClient =
	require(script.Parent.Parent.Parent:WaitForChild("Platform"):WaitForChild("RosterClient"))
local Controls = require(script.Parent.Parent:WaitForChild("Ink"):WaitForChild("Controls"))
local RosterChoice = require(script.Parent:WaitForChild("Beginner"):WaitForChild("RosterChoice"))

local C = Theme.color

local BeginnerScreens = {}

local gui: ScreenGui
local root: Frame
local prompt: TextLabel
local promptCard: Frame
local progress: TextLabel
local reminder: Controls.Button
local choice: RosterChoice.Mounted? = nil
local laterFor: string? = nil -- the open choice the player put off with "Later"
local lastRoster: any = nil

-- The prompt hides while a match screen owns the player's attention: the loadout modal and the
-- results sequence.
local HIDDEN_PHASES: { [string]: boolean } = {
	Loadout = true,
	Ending = true,
	Outro = true,
	Podium = true,
	Scoreboard = true,
	Rewards = true,
	Closed = true,
}

-- The roster choice opens only between rounds, never over a match screen (the server refuses it
-- while a round is in play anyway).
local CHOICE_PHASES: { [string]: boolean } = { Waiting = true, Closed = true }

local function tutorialView(): { [string]: any }?
	return Session.data("Tutorial")
end

local function phase(): string?
	local state = Session.matchState()
	local value = state and state:GetAttribute("Phase")
	return if typeof(value) == "string" then value else nil
end

local function openChoice(screen: RosterView.ChoiceScreen, key: string)
	if choice then
		return
	end
	choice = RosterChoice.mount(root, screen, key, function(chosen: string?)
		choice = nil
		if chosen then
			laterFor = nil
			local line = RosterView.joinedText({ chosen })
			if line then
				Kit.stamp(root, string.upper(line), C.candle400, 1.6)
			end
		else
			laterFor = key
		end
	end)
end

-- The open choice, kept in step with the server's published roster.
local function updateChoice()
	local roster = RosterClient.view()
	-- Monsters that joined by themselves (Level 4, graduation) get a stamp, once.
	if roster ~= lastRoster then
		local joined = RosterView.newlyOwned(lastRoster, roster)
		lastRoster = roster
		if #joined > 0 and not choice then
			local line = RosterView.joinedText(joined)
			if line then
				Kit.stamp(root, string.upper(line), C.candle400, 1.6)
			end
		end
	end
	local screen = RosterView.choice(roster)
	local pending = RosterClient.pending()
	local key = if pending and typeof(pending.key) == "string" then pending.key else nil
	local current = choice
	if current and (not screen or current.key ~= key) then
		current.destroy() -- chosen elsewhere (another device, or a Yard door) or no longer open
		choice = nil
		current = nil
	end
	local now = phase()
	local between = now == nil or CHOICE_PHASES[now] == true
	if current and screen and not (screen.available and between) then
		-- The round started with the sheet open: it must never cover play (or swallow its input).
		-- It opens again after the round, when the choice is available.
		current.destroy()
		choice = nil
		current = nil
	elseif current and screen then
		current.setAvailable(screen.available)
	end
	if screen and key and not current and screen.available and between then
		if laterFor ~= key or screen.kind == "starter" then
			openChoice(screen, key)
		end
	end
	reminder.holder.Visible = screen ~= nil and choice == nil and between and screen.available
end

local function update()
	updateChoice()
	local view = tutorialView()
	if not view then
		promptCard.Visible = false
		return
	end
	local now = phase()
	local line = if view.complete then nil else SliceViews.tutorialPrompt(view.stage, view.monster)
	local show = line ~= nil and choice == nil and not (now ~= nil and HIDDEN_PHASES[now])
	promptCard.Visible = show
	if show then
		prompt.Text = line :: string
		progress.Text = string.format(
			"First Haunt %d / %d",
			math.max(1, (view.index or 1) - 1),
			math.max(1, (view.total or 10) - 1)
		)
	end
end

function BeginnerScreens.start()
	gui = Kit.screen("SpooksideBeginner", 30)
	root = Kit.root(gui)
	local holder, face = Kit.card({
		parent = root,
		-- Left of centre, clear of the top-centre match HUD (clock, "Waiting for players") and
		-- the right-hand Top keepers board.
		size = UDim2.fromOffset(340, 76),
		position = UDim2.new(0, 24, 0.4, 0),
		anchor = Vector2.new(0, 0.5),
		fill = C.ink900,
		border = C.candle400,
		name = "TutorialPrompt",
	})
	promptCard = holder
	Kit.padding(face, 10)
	Kit.list(face, 2, false, Enum.HorizontalAlignment.Center)
	prompt = Kit.text({
		parent = face,
		text = "",
		size = Theme.size.bodyL,
		font = Theme.font.uiBold,
		color = C.candle400,
		align = Enum.TextXAlignment.Center,
		order = 1,
	})
	progress = Kit.text({
		parent = face,
		text = "",
		size = Theme.size.caption,
		color = C.moon200,
		align = Enum.TextXAlignment.Center,
		order = 2,
	})
	promptCard.Visible = false
	-- The put-off choice, one tap away (under the tutorial prompt's place).
	reminder = Controls.button({
		parent = root,
		text = "New monster",
		style = "candle",
		small = true,
		size = UDim2.fromOffset(220, 52),
		position = UDim2.new(0, 24, 0.4, 56),
		anchor = Vector2.new(0, 0),
		icon = "eyes",
		name = "NewMonster",
		onClick = function()
			laterFor = nil
			local screen = RosterView.choice(RosterClient.view())
			local pending = RosterClient.pending()
			if screen and pending and typeof(pending.key) == "string" then
				openChoice(screen, pending.key)
			end
		end,
	})
	reminder.holder.Visible = false
	task.spawn(function()
		while gui.Parent do
			local ok, problem = pcall(update)
			if not ok then
				warn("[Beginner] screens: " .. tostring(problem))
			end
			task.wait(0.5)
		end
	end)
end

return BeginnerScreens
