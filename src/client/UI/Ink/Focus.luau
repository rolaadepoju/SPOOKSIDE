--!strict
-- Controller focus (docs/ui/MOBILE_CONTROLLER_UI_V1.md, FINAL_PASS_V1_1 §5 "Focus state"): the
-- candle focus mat around the focused control (+9 outset, +12 on TV), a 3 px lift, and the
-- screen's declared focus contract (UX/SliceFocusMaps, validated headless by FocusGraph) applied
-- to the real GuiObjects: initial focus, the NextSelection links and selection groups. Focus is
-- deterministic: every screen names where it starts and where each direction goes.
--
-- TEMP_ART: the approved mat is an exported 9-slice per silhouette with the glow baked in; until
-- it is uploaded the mat is a candle stroke frame (attribute TempArt = "focusMat").

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local SliceFocusMaps = require(UX:WaitForChild("SliceFocusMaps"))
local Theme = require(script.Parent.Parent.Theme)
local Glyphs = require(script.Parent.Glyphs)
local Art = require(script.Parent.Art)
local InputGate = require(script.Parent.InputGate)

local Focus = {}

local function outset(): number
	return if GuiService:IsTenFootInterface()
		then Theme.shape.focusOutsetTv
		else Theme.shape.focusOutset
end

-- The candle mat a control shows while focused (one per control: SelectionImageObject must not
-- be shared across differently shaped controls). The authored mat (Ink/Art focus_mat: a hand-drawn
-- candle line with its glow baked in) once uploaded; until then the TEMP stroke frame.
function Focus.mat(round: boolean?): GuiObject
	local pad = outset()
	-- The authored line sits 17 canvas px inside the texture's edge (34 source px at 2x).
	local glowPad = 17
	if not round and Art.ready("focus_mat") then
		local image = Instance.new("ImageLabel")
		image.Name = "FocusMat"
		image.BackgroundTransparency = 1
		image.ImageColor3 = Theme.state.focus
		image.Size = UDim2.new(1, (pad + glowPad) * 2, 1, (pad + glowPad) * 2)
		image.Position = UDim2.fromOffset(-(pad + glowPad), -(pad + glowPad))
		Art.apply(image, "focus_mat")
		return image
	end
	local mat = Instance.new("Frame")
	mat.Name = "FocusMat"
	mat.BackgroundTransparency = 1
	mat.Size = UDim2.new(1, pad * 2, 1, pad * 2)
	mat.Position = UDim2.fromOffset(-pad, -pad)
	mat:SetAttribute("TempArt", "focusMat")
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.state.focus
	edge.Thickness = 3
	edge.Parent = mat
	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.BackgroundTransparency = 1
	glow.Size = UDim2.fromScale(1, 1)
	local glowEdge = Instance.new("UIStroke")
	glowEdge.Color = Theme.palette.candleBright
	glowEdge.Thickness = 8
	glowEdge.Transparency = 0.75
	glowEdge.Parent = glow
	glow.Parent = mat
	if round then
		for _, target in { mat, glow } do
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = target
		end
	end
	return mat
end

-- Makes `control` focusable with the candle mat.
function Focus.prepare(control: GuiObject, round: boolean?)
	control.Selectable = true
	control.SelectionImageObject = Focus.mat(round)
end

-- The player's default selection adornment is the candle mat too, so a control that never asked
-- for one (a ScrollingFrame, a stray button) still never shows Roblox's default blue box.
local installed = false
function Focus.installDefault(playerGui: PlayerGui)
	if installed then
		return
	end
	installed = true
	playerGui.SelectionImageObject = Focus.mat()
end

-- Gamepad and TV start focus on a screen's main control (every screen has a start). Touch and
-- mouse players never get a stray focus ring.
-- Focus never lands on a control that is not on screen: hidden (itself, an ancestor or its
-- ScreenGui), detached or inert (UI/Ink/InputGate, the INACTIVE CONTRACT). A screen that builds a
-- control and shows it in the same breath gets one retry on the next step.
function Focus.select(control: GuiObject): boolean
	if InputGate.allows(control, "focusStart") then
		GuiService.SelectedObject = control
		return true
	end
	task.defer(function()
		if control.Parent and InputGate.allows(control, "focusStart") then
			GuiService.SelectedObject = control
		end
	end)
	return false
end

function Focus.start(control: GuiObject)
	if Focus.directional() then
		Focus.select(control)
	end
end

-- Whether the player is moving a selection (gamepad last, or a TV): screens own its focus then.
function Focus.directional(): boolean
	return Glyphs.mode() == "gamepad" or GuiService:IsTenFootInterface()
end

-- Applies a declared focus contract: `controls` maps each role of `contractId` to its GuiObject
-- (a `group` role maps to the container that holds the cards). Missing roles are skipped (a
-- control hidden in this state). Returns the initial focus control.
function Focus.apply(contractId: string, controls: { [string]: GuiObject? }): GuiObject?
	local screen = SliceFocusMaps.get(contractId)
	if not screen then
		warn("[Focus] no focus contract " .. contractId)
		return nil
	end
	for role, node in screen.nodes do
		local control = controls[role]
		if not control then
			continue
		end
		if node.group then
			control.SelectionGroup = true
		end
		local function target(name: string?): GuiObject?
			return if name then controls[name] else nil
		end
		-- nil clears a link (the engine's own neighbour search takes over there).
		local links = control :: any
		links.NextSelectionUp = target(node.up)
		links.NextSelectionDown = target(node.down)
		links.NextSelectionLeft = target(node.left)
		links.NextSelectionRight = target(node.right)
	end
	return controls[screen.initialFocus]
end

return table.freeze(Focus)
