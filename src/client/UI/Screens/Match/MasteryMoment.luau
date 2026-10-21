--!strict
-- The postmatch candle moment (docs/art/mastery/mastery-shrine.md): when THIS match lit a Mastery
-- candle, the rewards sheet's progress band opens the Candle Moon over the sheet for a few seconds
-- and plays the ignition (Ink/MasteryStage + UX/MasteryShrineView.ignition): the camera pushes to
-- the candle, the wick glows, a spark, the flame, warm light, the monster reacts, the stamp
-- ("CANDLE III LIT"), the camera settles and Continue appears. Candle X wakes the shrine and the
-- wax seal lands on the plaque. It closes on Continue, a tap on the veil once Continue is up, or
-- by itself shortly after, so the postmatch countdown is never held up. Reduced Motion keeps
-- the ignition and the stamp (MasteryShrineView); the veil fades.
--
-- Only opened when the imported kit exists (the 2D band plays its own moment otherwise). One at a
-- time; built from the settled result only (MasteryView.postmatch), it decides nothing.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local MasteryView = require(UX:WaitForChild("MasteryView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Motion = require(Ink.Motion)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local MasteryStage = require(Ink.MasteryStage)

local MasteryMoment = {}

MasteryMoment.Z = 60
MasteryMoment.ASPECT = 16 / 9

local open: (() -> ())? = nil

-- The skin the player's character wears (its replicated `skn`), when it is this monster's.
local function skinOf(): string?
	local character = Players.LocalPlayer.Character
	local skin = character and character:GetAttribute("skn")
	return if typeof(skin) == "string" then skin else nil
end

-- Opens the moment over `root` (the postmatch screen root). Calls `closed` once it is gone.
-- Returns a function that closes it early (a re-render, leaving the screen).
function MasteryMoment.open(
	root: GuiObject,
	moment: MasteryView.Moment,
	closed: (() -> ())?
): () -> ()
	if open then
		open()
	end
	local canvas = Kit.canvas(root)
	local function px(size: number): number
		return UiLayout.readablePx(size, canvas.s)
	end
	local previous = GuiService.SelectedObject
	local veil = Instance.new("TextButton")
	veil.Name = "MasteryMoment"
	veil.Text = ""
	veil.AutoButtonColor = false
	veil.Selectable = false
	veil.BorderSizePixel = 0
	veil.BackgroundColor3 = Theme.surface.scrim
	veil.BackgroundTransparency = 1
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = MasteryMoment.Z
	veil.Parent = root
	Motion.fade(veil, { BackgroundTransparency = 0.3 }, 0.3)
	-- A controller must not keep pressing the sheet's buttons behind the veil: while the moment
	-- is up the selection lives on the veil (an invisible ring, a group it cannot leave) until
	-- Continue takes it.
	if Focus.directional() then
		local noRing = Instance.new("Frame")
		noRing.Name = "NoRing"
		noRing.BackgroundTransparency = 1
		veil.SelectionImageObject = noRing
		veil.SelectionGroup = true
		veil.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
		veil.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
		veil.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
		veil.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
		veil.Selectable = true
		GuiService.SelectedObject = veil
	end

	local cardW = math.floor(math.min(canvas.w - 48, 980))
	local footH = 72
	local stageW = cardW - 24
	local stageH = math.floor(math.min(stageW / MasteryMoment.ASPECT, canvas.h - footH - 96))
	stageW = math.floor(math.min(stageW, stageH * MasteryMoment.ASPECT))
	cardW = stageW + 24
	local card = Shapes.new({
		kind = "panel",
		material = "nightRaised",
		parent = veil,
		size = UDim2.fromOffset(cardW, stageH + footH + 24),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "MomentCard",
		plate = "night",
		zIndex = MasteryMoment.Z + 1,
	})
	local stage = MasteryStage.new({
		parent = card.content,
		width = stageW,
		height = stageH,
		position = UDim2.fromOffset(12, 12),
		monster = moment.monster,
		skin = skinOf(),
		framing = "portrait",
		labels = true,
		interactive = false,
		name = "MomentStage",
		zIndex = MasteryMoment.Z + 2,
		px = px,
	})

	local done = false
	local continueButton: Controls.Button? = nil
	local function close()
		if done then
			return
		end
		done = true
		if open == close then
			open = nil
		end
		-- Read before the veil goes: destroying the selected Continue (or the veil) clears it.
		local selected = GuiService.SelectedObject
		local ours = selected == nil or selected == veil or selected:IsDescendantOf(veil)
		stage.destroy()
		veil:Destroy()
		if ours then
			GuiService.SelectedObject = if previous and previous.Parent then previous else nil
		end
		if closed then
			closed()
		end
	end
	open = close

	continueButton = Controls.button({
		parent = card.content,
		text = "Continue",
		style = "candle",
		glyph = "confirm",
		size = UDim2.fromOffset(220, 52),
		position = UDim2.new(1, -12, 1, -10),
		anchor = Vector2.new(1, 1),
		name = "Continue",
		onClick = close,
	})
	local button = continueButton :: Controls.Button
	button.holder.Visible = false
	button.holder.ZIndex = MasteryMoment.Z + 6
	-- What the lit candle granted, beside Continue (the server already claimed it).
	local unlocked = if moment.unlockedText
		then Type.label({
			parent = card.content,
			text = moment.unlockedText,
			role = Theme.type.section,
			size = px(18),
			color = Theme.state.focus,
			wrap = true,
			box = UDim2.fromOffset(math.max(120, cardW - 270), 52),
			position = UDim2.new(0, 16, 1, -10),
			anchor = Vector2.new(0, 1),
			name = "Unlocked",
		})
		else nil
	if unlocked then
		unlocked.ZIndex = MasteryMoment.Z + 6
		unlocked.Visible = false
	end

	local seconds = stage.play(moment, {
		onContinue = function()
			if done then
				return
			end
			button.holder.Visible = true
			if unlocked then
				unlocked.Visible = true
			end
			Focus.start(button.button)
			veil.Activated:Connect(close)
		end,
	})
	-- Never holds the postmatch: it closes by itself shortly after Continue shows (always through
	-- close, even when the screen has gone, so `closed` runs and `open` is cleared).
	task.delay(math.max(seconds, 1) + 0.2, close)
	return close
end

-- Closes the open moment, if any.
function MasteryMoment.close()
	if open then
		open()
	end
end

return MasteryMoment
