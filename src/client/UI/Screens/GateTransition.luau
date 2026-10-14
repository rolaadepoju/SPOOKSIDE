--!strict
-- "Through the Gate" (FINAL_PASS_V1_1 §3, SAME-SERVER-transition): the card that covers the body's
-- move between the Hub plaza and the round on THIS server. Kicker, the mode stamped on a candle
-- strip, the map, one objective line from the runtime's own rules (the real score target, never a
-- demo number) and the carved-eyes loader. Never "finding a server", "connecting" or
-- "teleporting": nothing travels. Holds at least 1.2 s and lifts once the new body has settled.
--
-- Reduced Motion: plain cross-fades. No strobe, no white flash, ever. The Curl wipe is EXPORTED
-- ART REQUIRED; until it exists the card fades in over an ink scrim (TEMP).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MapCatalog"))
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Motion = require(Ink.Motion)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)

local GateTransition = {}

GateTransition.MIN_SECONDS = 1.2
GateTransition.MAX_SECONDS = 6 -- the card never stays up longer than this
GateTransition.SETTLE_SECONDS = 0.6

local gui: ScreenGui? = nil
local token = 0

local function hide(mine: number)
	if mine ~= token then
		return
	end
	local current = gui
	gui = nil
	if not current then
		return
	end
	local root = current:FindFirstChild("Root")
	local card = root and root:FindFirstChild("Card")
	local scrim = root and root:FindFirstChild("Scrim")
	if card and card:IsA("CanvasGroup") then
		Motion.fade(card, { GroupTransparency = 1 }, Theme.motion.panelOut)
	end
	if scrim and scrim:IsA("Frame") then
		Motion.fade(scrim, { BackgroundTransparency = 1 }, Theme.motion.panelOut)
	end
	task.delay(Theme.motion.panelOut + 0.05, function()
		current:Destroy()
	end)
end

-- The objective line from the round the player is entering (its own rules).
local function objective(): string
	local folder = Session.matchState()
	local target = folder and folder:GetAttribute("ScoreTarget")
	if typeof(target) == "number" and target > 0 then
		return string.format(
			"Hold the pumpkin to score. First to %d wins. Too hot? Throw it!",
			target
		)
	end
	return "Hold the pumpkin to score. Too hot? Throw it!"
end

local function names(): (string, string)
	local view = Session.data("CurrentGame")
	local mode = typeof(view) == "table" and view.modeId and ModeCatalog.get(view.modeId)
	local map = typeof(view) == "table" and view.mapId and MapCatalog.get(view.mapId)
	return if mode then mode.displayName else "Keep the Pumpkin",
		if map then map.displayName else ""
end

local function build(
	kicker: string,
	stamp: string,
	title: string,
	line: string?,
	loader: string?
): (ScreenGui, CanvasGroup)
	if gui then
		gui:Destroy()
	end
	local screen = Kit.screen("SpooksideGate", Theme.layer.transition)
	screen.ScreenInsets = Enum.ScreenInsets.None -- the scrim covers the whole display
	gui = screen
	local root = Kit.root(screen)
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.BorderSizePixel = 0
	scrim.BackgroundColor3 = Theme.surface.scrim
	scrim.BackgroundTransparency = 1
	scrim.Size = UDim2.fromScale(1, 1)
	scrim:SetAttribute("TempArt", "curlWipe")
	scrim.Parent = root
	Motion.fade(scrim, { BackgroundTransparency = 0.04 }, 0.35)
	local card = Instance.new("CanvasGroup")
	card.Name = "Card"
	card.BackgroundTransparency = 1
	card.GroupTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(820, 420)
	card.Parent = root
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 14)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = card
	Type.label({
		parent = card,
		text = kicker,
		role = Theme.type.kicker,
		color = Theme.state.focus,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 20),
		order = 1,
	})
	local strip = Shapes.new({
		kind = "stamp",
		material = "candle",
		parent = card,
		size = UDim2.fromOffset(560, 84),
		name = "ModeStamp",
		plate = "s",
		order = 2,
		tilt = -3,
	})
	Type.label({
		parent = strip.content,
		text = stamp,
		role = Theme.type.display,
		size = 54,
		color = Theme.text.onCandle,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 1),
		scaled = true,
	})
	Type.label({
		parent = card,
		text = title,
		role = Theme.type.screen,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 34),
		order = 3,
	})
	if line then
		local slip = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = card,
			size = UDim2.fromOffset(560, 64),
			name = "Objective",
			plate = "s",
			padding = 12,
			order = 4,
		})
		Icons.new("pumpkin", 26, slip.content).Position = UDim2.fromOffset(0, 7)
		Type.label({
			parent = slip.content,
			text = line,
			role = Theme.type.compact,
			color = Theme.text.onPaper,
			wrap = true,
			box = UDim2.new(1, -40, 1, 0),
			position = UDim2.fromOffset(40, 0),
		}).FontFace =
			Theme.font.uiSemi
	end
	if loader then
		local row = Instance.new("Frame")
		row.Name = "Loader"
		row.BackgroundTransparency = 1
		row.Size = UDim2.fromOffset(320, 28)
		row.LayoutOrder = 5
		row.Parent = card
		Icons.new("eyes", 22, row).Position = UDim2.fromOffset(40, 3)
		Type.label({
			parent = row,
			text = loader,
			role = Theme.type.caption,
			color = Theme.text.onNightSecondary,
			box = UDim2.new(1, -72, 1, 0),
			position = UDim2.fromOffset(72, 0),
		})
	end
	Motion.fade(card, { GroupTransparency = 0 }, Theme.motion.reveal)
	Motion.stamp(strip.holder, -3)
	return screen, card
end

-- Covers the move until the new body has settled (or the safety timeout), at least MIN_SECONDS.
local function holdUntilSettled(mine: number)
	local spawned = false
	local connection = Session.player.CharacterAdded:Connect(function()
		spawned = true
	end)
	task.spawn(function()
		local started = os.clock()
		while
			(not spawned or os.clock() - started < GateTransition.MIN_SECONDS)
			and os.clock() - started < GateTransition.MAX_SECONDS
		do
			task.wait(0.1)
		end
		connection:Disconnect()
		task.wait(GateTransition.SETTLE_SECONDS)
		hide(mine)
	end)
end

-- Into the round: the Hub plaza → the gameplay region, same server.
function GateTransition.through()
	token += 1
	local mine = token
	local mode, map = names()
	build(
		"Through the Gate",
		string.upper(mode),
		string.upper(map),
		objective(),
		"Lighting the lanterns…"
	)
	holdUntilSettled(mine)
end

-- Back to the social Hub after the round (or leaving it), same server.
function GateTransition.back(saved: boolean)
	token += 1
	local mine = token
	build(
		"Back through the Gate",
		"BACK IN TOWN",
		"",
		nil,
		if saved then "Your haul is saved." else nil
	)
	holdUntilSettled(mine)
end

function GateTransition.copy(): { string }
	return {
		"Through the Gate",
		"Back through the Gate",
		"BACK IN TOWN",
		"Lighting the lanterns…",
		"Your haul is saved.",
		"Hold the pumpkin to score. Too hot? Throw it!",
	}
end

return GateTransition
