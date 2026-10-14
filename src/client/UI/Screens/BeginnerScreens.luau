--!strict
-- The first-time path's screens on Beginner places (and local test places): the first monster
-- pick (FTUE-02, D-05: before the tutorial; four tarot cards, Pick) and the one-line tutorial
-- prompt for the current stage (TIP strip). Both read PlayerGui.SpkData.Tutorial, which the server
-- publishes (Systems/TutorialSystem); the pick is a validated loadout.save (or the match's
-- RequestLoadout where the platform does not run). Pre-Figma runtime layout.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local AttackCatalog = require(Shared.Catalog:WaitForChild("AttackCatalog"))
local SliceViews = require(Shared:WaitForChild("UX"):WaitForChild("SliceViews"))

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)

local C = Theme.color

local BeginnerScreens = {}

local gui: ScreenGui
local root: Frame
local pickLayer: Frame? = nil
local prompt: TextLabel
local promptCard: Frame
local progress: TextLabel
local picking = false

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

local function tutorialView(): { [string]: any }?
	return Session.data("Tutorial")
end

local function pick(def: MonsterCatalog.MonsterDef)
	if picking then
		return
	end
	picking = true
	local payload =
		{ monster = def.id, attack = def.starterAttack or "", skin = def.defaultSkin or "" }
	local ok
	if Session.platformAvailable() then
		ok = Session.request("loadout.save", payload).ok
		if ok then
			-- Also wear it now while this server's match is still choosing, so the body and the
			-- match loadout show the monster just picked (the lock would apply it only at Live).
			-- The server validates it like any pick and refuses it outside the loadout window.
			task.spawn(Session.invoke, "RequestLoadout", payload)
		end
	else
		ok = Session.invoke("RequestLoadout", payload)
	end
	picking = false
	if ok then
		if pickLayer then
			pickLayer:Destroy()
			pickLayer = nil
			Kit.closeModal("firstPick")
		end
		Kit.stamp(root, string.upper(def.displayName) .. "!", C.candle400, 1.4)
	end
end

local function showFirstPick()
	if pickLayer then
		return
	end
	local frame = Instance.new("Frame")
	frame.Name = "FirstPick"
	frame.BackgroundColor3 = C.ink950
	frame.BackgroundTransparency = 0.15
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = 50
	frame.Parent = root
	pickLayer = frame
	Kit.openModal("firstPick", nil, frame) -- must be answered: B does nothing, gameplay input waits
	local title = Kit.text({
		parent = frame,
		text = "Choose your monster",
		size = Theme.size.displayL,
		font = Theme.font.display,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, 60),
		position = UDim2.new(0.5, 0, 0, 100),
		anchor = Vector2.new(0.5, 0),
	})
	local subtitle = Kit.text({
		parent = frame,
		text = "You can change any time in the Locker.",
		color = C.moon200,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, 28),
		position = UDim2.new(0.5, 0, 0, 166),
		anchor = Vector2.new(0.5, 0),
	})
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(980, 400)
	row.Position = UDim2.fromScale(0.5, 0.55)
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Parent = frame
	Kit.list(row, 24, true, Enum.HorizontalAlignment.Center)
	-- Phone in landscape (~550 px canvas): headings up, cards scaled to fit below them.
	local shrink = Instance.new("UIScale")
	shrink.Parent = row
	Kit.whenCompact(root, frame, function(compact)
		title.Position = UDim2.new(0.5, 0, 0, if compact then 8 else 100)
		subtitle.Position = UDim2.new(0.5, 0, 0, if compact then 66 else 166)
		row.Position = UDim2.fromScale(0.5, if compact then 0.57 else 0.55)
		shrink.Scale = if compact then 0.72 else 1
	end)
	local first: GuiObject? = nil
	for index, def in MonsterCatalog.playable() do
		local holder, face =
			Kit.card({ parent = row, size = UDim2.fromOffset(220, 380), name = def.id })
		holder.LayoutOrder = index
		holder.Rotation = ({ -1.2, 0.8, -0.6, 1 })[index] or 0
		Kit.padding(face, 16)
		Kit.list(face, 8)
		Kit.text({
			parent = face,
			text = def.displayName,
			size = Theme.size.headingM,
			font = Theme.font.display,
			order = 1,
		})
		Kit.text({ parent = face, text = def.title, color = C.moon200, wrap = true, order = 2 })
		Kit.text({
			parent = face,
			text = def.role,
			color = C.bone300,
			size = Theme.size.caption,
			wrap = true,
			order = 3,
		})
		local attack = def.starterAttack and AttackCatalog.get(def.starterAttack)
		Kit.text({
			parent = face,
			text = if attack then attack.displayName .. ": " .. attack.description else "",
			color = C.teal400,
			size = Theme.size.caption,
			wrap = true,
			order = 4,
		})
		local button = Kit.button({
			parent = face,
			text = "Pick",
			kind = "primary",
			size = UDim2.fromOffset(188, 52),
			order = 5,
			onClick = function()
				pick(def)
			end,
		})
		first = first or button.button
	end
	if first then
		Kit.focus(first)
	end
end

local function update()
	local view = tutorialView()
	if not view then
		promptCard.Visible = false
		return
	end
	if view.firstPick then
		showFirstPick()
	elseif pickLayer then
		-- The server says the monster is chosen (another screen or device saved it): close the
		-- first pick, so it never keeps gameplay input paused.
		pickLayer:Destroy()
		pickLayer = nil
		Kit.closeModal("firstPick")
	end
	local state = Session.matchState()
	local phase = state and state:GetAttribute("Phase")
	local line = if view.complete then nil else SliceViews.tutorialPrompt(view.stage, view.monster)
	local show = line ~= nil
		and not view.firstPick
		and not (typeof(phase) == "string" and HIDDEN_PHASES[phase])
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
	task.spawn(function()
		while gui.Parent do
			update()
			task.wait(0.5)
		end
	end)
end

return BeginnerScreens
