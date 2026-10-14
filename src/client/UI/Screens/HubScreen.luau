--!strict
-- The Hub's minimum shell for the first playable slice (docs/reconciliation/HUB_MINIMUM_SLICE.md):
-- profile chip, the saved loadout, PLAY / Current Game with the server's status line, and the menu
-- entries that exist in this slice (Locker, Rewards, Profile, Settings, Ranked as an honest locked
-- checklist). Shop, Battle Pass and Customs are absent, never faked. Every number and state comes
-- from query.hub; every action is an intent the server validates.
--
-- The Current Game is THIS Hub server's own Casual round (docs/architecture/HUB_HOSTED_CASUAL.md):
-- PLAY joins it here, on the same server. The ticket reads the server's CurrentGame view (query.hub,
-- kept live from SpkData.CurrentGame) and never talks about finding or travelling to a game. While
-- the player is in the round (loadout, play, results) this shell steps aside for the match screens.
--
-- Pre-Figma runtime layout (Midnight Paper & Ink tokens via UI/Kit); the approved Figma screens
-- (FIGMA_PRIORITY_SLICE P0-5, P0-12, P0-13) replace it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local AttackCatalog = require(Shared.Catalog:WaitForChild("AttackCatalog"))
local MapCatalog = require(Shared.Catalog:WaitForChild("MapCatalog"))
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local SliceViews = require(Shared:WaitForChild("UX"):WaitForChild("SliceViews"))

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)
local SettingsPanel = require(script.Parent.SettingsPanel)
local TravelCard = require(script.Parent.TravelCard)

local C = Theme.color

local HubScreen = {}

local REFRESH_SECONDS = 10

local gui: ScreenGui
local root: Frame
local state: { [string]: any }? = nil
local panel: Frame? = nil
local graduationShown = false
local noticeUntil = 0 -- a refusal or PLAY error stays readable until then (os.clock)

local refs: { [string]: any } = {}

local function monsterName(id: string?): string
	local def = id and MonsterCatalog.get(id)
	return if def then def.displayName else "Monster"
end

local function attackName(id: string?): string
	local def = id and AttackCatalog.get(id)
	return if def then def.displayName else "Attack"
end

local function closePanel()
	local current = panel
	panel = nil
	Kit.closeModal("hubPanel")
	if current then
		current:Destroy()
	end
end

-- A centered modal card with a title and a close button. Returns the content frame.
local function openPanel(title: string, height: number): Frame
	closePanel()
	local holder, face = Kit.card({
		parent = root,
		size = UDim2.fromOffset(760, height),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "Panel",
	})
	holder.ZIndex = 10
	panel = holder
	Kit.openModal("hubPanel", closePanel, holder) -- B closes it; gameplay input waits
	Kit.padding(face, 28)
	Kit.list(face, 12)
	Kit.text({
		parent = face,
		text = title,
		size = Theme.size.displayL,
		font = Theme.font.display,
		order = 0,
	})
	local close = Kit.button({
		parent = holder,
		text = "Close",
		size = UDim2.fromOffset(120, 44),
		position = UDim2.new(1, -136, 0, 18),
		onClick = closePanel,
	})
	close.holder.ZIndex = 11
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, 0, 1, -80)
	body.LayoutOrder = 1
	body.Parent = face
	Kit.focus(close.button)
	return body
end

-- The ticket from a CurrentGame view (query.hub, or the live SpkData.CurrentGame snapshot).
local function showTicket(view: { [string]: any }?, action: { enabled: boolean, code: string? }?)
	if not refs.play then
		return
	end
	local status = SliceViews.currentGame(view, action, Session.serverNow())
	refs.play.setEnabled(status.enabled)
	refs.play.setText(status.label)
	if os.clock() >= noticeUntil then
		refs.playDetail.Text = status.detail
	end
	local mode = view and view.modeId and ModeCatalog.get(view.modeId)
	local map = view and view.mapId and MapCatalog.get(view.mapId)
	refs.playWhat.Text = if mode and map
		then string.format("%s · %s", mode.displayName, map.displayName)
		else "Current Game"
	-- Queued players may step back out (Return to Hub before the lock).
	refs.leave.holder.Visible = view ~= nil and view.state == "queued"
end

local function refresh()
	local result = Session.request("query.hub")
	if not result.ok then
		if refs.play then
			refs.play.setEnabled(false)
			refs.playDetail.Text = SliceViews.errorText(result.code)
		end
		return
	end
	state = result.data
	local view = state :: { [string]: any }
	if not SettingsPanel.isOpen() then
		Session.applySettings(view.settings) -- never over a live preview the player is adjusting
	end
	local profile = view.profile
	refs.level.Text = string.format("Level %d", profile.level)
	refs.setXp(if profile.xpToNext > 0 then profile.xp / profile.xpToNext else 1)
	refs.coins.Text = string.format("%d Coins", profile.coins)
	local loadout = view.locker and view.locker.loadout or {}
	refs.loadout.Text =
		string.format("%s · %s", monsterName(loadout.Monster), attackName(loadout.Attack))
	refs.playAction = view.actions["casual.join"]
	showTicket(view.currentGame, refs.playAction)
	if view.arrival and view.arrival.graduationPending and not graduationShown then
		graduationShown = true
		HubScreen.graduation()
	end
end

-- PLAY: join this Hub server's game (same server; the server answers with the new state).
local function play()
	refs.play.setEnabled(false)
	local result = Session.request("casual.join", {})
	if result.ok then
		local data = result.data or {}
		if data.reason then
			refs.playDetail.Text = SliceViews.queuedText(data.reason)
			noticeUntil = os.clock() + 6
		end
		refresh()
		return
	end
	refs.playDetail.Text = SliceViews.errorText(result.code)
	noticeUntil = os.clock() + 6 -- long enough to read the reason
	task.delay(6, refresh)
end

-- Leave the queue: SOCIAL again, on the same server (hub.return on a Hub).
local function leave()
	local result = Session.request("hub.return", {})
	if not result.ok then
		refs.playDetail.Text = SliceViews.errorText(result.code)
		noticeUntil = os.clock() + 6
	end
	refresh()
end

-- Locker: pick the monster you play next (its one starter attack; no paid power, ever).
local function locker()
	local body = openPanel("Locker", 520)
	Kit.list(body, 16, true, Enum.HorizontalAlignment.Center)
	local saved = state and state.locker and state.locker.loadout or {}
	for index, def in MonsterCatalog.playable() do
		local holder, face = Kit.card({
			parent = body,
			size = UDim2.fromOffset(160, 330),
			fill = if saved.Monster == def.id then C.plum700 else C.plum800,
			border = if saved.Monster == def.id then C.candle400 else nil,
			name = def.id,
		})
		holder.LayoutOrder = index
		holder.Rotation = if saved.Monster == def.id
			then 0
			else ({ -1.2, 0.8, -0.6, 1 })[index] or 0
		Kit.padding(face, 12)
		Kit.list(face, 6)
		Kit.text({
			parent = face,
			text = def.displayName,
			size = Theme.size.headingS,
			font = Theme.font.display,
			order = 1,
		})
		Kit.text({
			parent = face,
			text = def.title,
			size = Theme.size.caption,
			color = C.moon200,
			wrap = true,
			order = 2,
		})
		Kit.text({
			parent = face,
			text = def.role,
			size = Theme.size.caption,
			color = C.bone300,
			wrap = true,
			order = 3,
		})
		Kit.text({
			parent = face,
			text = "Attack: " .. attackName(def.starterAttack),
			size = Theme.size.caption,
			color = C.teal400,
			wrap = true,
			order = 4,
		})
		Kit.button({
			parent = face,
			text = if saved.Monster == def.id then "Picked" else "Pick",
			kind = if saved.Monster == def.id then "secondary" else "primary",
			size = UDim2.fromOffset(136, 44),
			order = 5,
			onClick = function()
				local result = Session.request("loadout.save", {
					monster = def.id,
					attack = def.starterAttack or "",
					skin = def.defaultSkin or "",
				})
				if result.ok then
					refresh()
					locker()
				end
			end,
		})
	end
end

-- Rewards: the Daily claim when that system is on; otherwise an honest "not in this test" line.
local function rewards()
	local body = openPanel("Rewards", 360)
	Kit.list(body, 12)
	local daily = state and state.rewards and state.rewards.daily
	local action = state and state.actions["reward.daily"]
	if not daily or not daily.enabled then
		Kit.text({
			parent = body,
			text = "Daily rewards aren't on in this test yet.",
			wrap = true,
			order = 1,
		})
		return
	end
	Kit.text({
		parent = body,
		text = if daily.claimable
			then "Today's reward is ready."
			else "Come back tomorrow for the next one.",
		wrap = true,
		order = 1,
	})
	local claim = Kit.button({
		parent = body,
		text = "Claim",
		kind = "primary",
		order = 2,
		onClick = function()
			local result = Session.request("reward.daily", {})
			Kit.stamp(
				root,
				if result.ok then "CLAIMED!" else SliceViews.errorText(result.code),
				nil,
				1.4
			)
			refresh()
			rewards()
		end,
	})
	claim.setEnabled(action ~= nil and action.enabled)
end

local function profileCard()
	local body = openPanel(Session.player.DisplayName, 340)
	Kit.list(body, 10)
	local profile = state and state.profile or {}
	Kit.text({
		parent = body,
		text = string.format("Level %d", profile.level or 1),
		size = Theme.size.headingM,
		font = Theme.font.uiBold,
		order = 1,
	})
	Kit.text({
		parent = body,
		text = string.format(
			"%d / %d XP to the next level",
			profile.xp or 0,
			profile.xpToNext or 0
		),
		color = C.moon200,
		order = 2,
	})
	Kit.text({
		parent = body,
		text = string.format(
			"%d Coins · save them for attacks and style, coming soon.",
			profile.coins or 0
		),
		wrap = true,
		color = C.bone300,
		order = 3,
	})
end

local function ranked()
	local body = openPanel("Ranked", 360)
	Kit.list(body, 10)
	Kit.text({ parent = body, text = "Unlock Ranked:", color = C.moon200, order = 0 })
	for index, line in SliceViews.rankedChecklist(state and state.ranked) do
		Kit.text({ parent = body, text = "• " .. line, wrap = true, order = index })
	end
end

-- First Hub arrival after graduating (GRAD-01…05, minimal): the welcome stamp, then the Gate.
function HubScreen.graduation()
	local body = openPanel("Welcome to Spookside", 320)
	Kit.list(body, 14)
	Kit.text({
		parent = body,
		text = "You've graduated from the First Haunt. Spookside is open: press PLAY for your first match here.",
		wrap = true,
		order = 1,
	})
	local go = Kit.button({
		parent = body,
		text = "Let's go",
		kind = "primary",
		order = 2,
		onClick = function()
			Session.request("graduation.complete", {})
			closePanel()
			Kit.stamp(root, "WELCOME TO SPOOKSIDE", C.candle400, 2)
			refresh()
		end,
	})
	Kit.focus(go.button)
end

function HubScreen.start()
	gui = Kit.screen("SpooksideHub", 10)
	root = Kit.root(gui)

	-- Profile chip (top-left) and the saved loadout under it. The left column fits a phone in
	-- landscape (~550 reference px below the Roblox top bar): 24 + 132 + 54 + five 46 px entries.
	local _, chip = Kit.card({
		parent = root,
		size = UDim2.fromOffset(360, 132),
		position = UDim2.fromOffset(32, 24),
		name = "Profile",
	})
	Kit.padding(chip, 14)
	Kit.list(chip, 6)
	Kit.text({
		parent = chip,
		text = Session.player.DisplayName,
		size = Theme.size.bodyL,
		font = Theme.font.uiBold,
		order = 1,
	})
	refs.level = Kit.text({ parent = chip, text = "Level …", color = C.moon200, order = 2 })
	refs.setXp = Kit.bar(chip, UDim2.new(1, 0, 0, 10), C.candle400)
	refs.coins = Kit.text({
		parent = chip,
		text = "… Coins",
		color = C.amber500,
		size = Theme.size.caption,
		order = 4,
	})

	local _, loadoutCard = Kit.card({
		parent = root,
		size = UDim2.fromOffset(360, 54),
		position = UDim2.fromOffset(32, 168),
		fill = C.plum700,
		name = "Loadout",
	})
	Kit.padding(loadoutCard, 14)
	refs.loadout = Kit.text({ parent = loadoutCard, text = "…", font = Theme.font.uiBold })

	-- Menu entries that exist in the slice (no dead buttons, HUB_MINIMUM_SLICE §4).
	local menu = Instance.new("Frame")
	menu.BackgroundTransparency = 1
	menu.Position = UDim2.fromOffset(32, 234)
	menu.Size = UDim2.fromOffset(220, 262)
	menu.Parent = root
	Kit.list(menu, 8).VerticalAlignment = Enum.VerticalAlignment.Top
	local entries: { { label: string, open: () -> () } } = {
		{ label = "Locker", open = locker },
		{ label = "Rewards", open = rewards },
		{ label = "Profile", open = profileCard },
		{
			label = "Settings",
			open = function()
				SettingsPanel.open(refresh)
			end,
		},
		{ label = "Ranked", open = ranked },
	}
	for index, entry in entries do
		Kit.button({
			parent = menu,
			text = entry.label,
			size = UDim2.fromOffset(220, 46),
			order = index,
			onClick = entry.open,
		})
	end

	-- PLAY / Current Game (bottom-right).
	local _, playCard = Kit.card({
		parent = root,
		size = UDim2.fromOffset(420, 246),
		position = UDim2.new(1, -32, 1, -40),
		anchor = Vector2.new(1, 1),
		name = "CurrentGame",
	})
	Kit.padding(playCard, 18)
	Kit.list(playCard, 8)
	refs.playWhat =
		Kit.text({ parent = playCard, text = "Current Game", color = C.moon200, order = 1 })
	refs.play = Kit.button({
		parent = playCard,
		text = "Play",
		kind = "primary",
		size = UDim2.new(1, 0, 0, 72),
		order = 2,
		onClick = play,
	})
	refs.playDetail = Kit.text({
		parent = playCard,
		text = "Loading your stuff…",
		color = C.bone300,
		size = Theme.size.caption,
		order = 3,
	})
	refs.leave = Kit.button({
		parent = playCard,
		text = "Leave",
		name = "Leave",
		size = UDim2.fromOffset(120, 44),
		order = 4,
		onClick = leave,
	})
	refs.leave.holder.Visible = false
	refs.play.setEnabled(false)
	Kit.focus(refs.play.button)

	-- Sent back from a Match server that could not take us: say why (a stable code from the
	-- server, PlatformRuntime.refuse). Display only; the teleport data is never trusted for more.
	local ok, arrival = pcall(function()
		return TeleportService:GetLocalPlayerTeleportData()
	end)
	if ok and typeof(arrival) == "table" and typeof(arrival.refusal) == "string" then
		refs.playDetail.Text = SliceViews.errorText(arrival.refusal)
		noticeUntil = os.clock() + 10
	end

	Session.on("teleportFailed", function()
		TravelCard.hide()
		refs.playDetail.Text = SliceViews.errorText("TELEPORT_FAILED")
		refresh()
	end)
	-- The Gate's PLAY prompt runs on the server; a refusal comes back here.
	Session.on("playFailed", function(data: any)
		refs.playDetail.Text = SliceViews.errorText(typeof(data) == "table" and data.code or nil)
		noticeUntil = os.clock() + 6
	end)
	Session.on("graduation", function(data: any)
		if typeof(data) == "table" and data.pending and not graduationShown then
			graduationShown = true
			HubScreen.graduation()
		end
	end)
	TravelCard.listen()

	task.spawn(function()
		while gui.Parent do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
	-- The live ticket and the hand-over to the match screens: the server's own snapshot of this
	-- player's Current Game (SpkData.CurrentGame) and participation (the CasualState attribute).
	local lastTicket = ""
	task.spawn(function()
		while gui.Parent do
			local casual = Session.player:GetAttribute("CasualState")
			gui.Enabled = casual == nil or casual == "social" or casual == "queued"
			local raw = Session.rawData("CurrentGame")
			if raw ~= "" and raw ~= lastTicket then
				lastTicket = raw
				showTicket(Session.data("CurrentGame"), refs.playAction)
			elseif raw ~= "" and os.clock() >= noticeUntil then
				showTicket(Session.data("CurrentGame"), refs.playAction) -- countdowns tick
			end
			task.wait(0.5)
		end
	end)
end

return HubScreen
