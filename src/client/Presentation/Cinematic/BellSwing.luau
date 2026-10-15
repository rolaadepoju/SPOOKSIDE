--!strict
-- The hero bell's swing (FirstKnockKit.FK_HeroBell, YardKit.YARD_HeroBell: Frame, Yoke, Bell and
-- an `Axle` attachment on the Bell). Every part but the Frame turns about the axle, around the
-- model's local X, in a few decaying strokes. Tweens only (no per-frame work); none under Reduced
-- Motion. A bell model without the axle is left alone.

local TweenService = game:GetService("TweenService")

local BellSwing = {}

local STROKES = { 22, -17, 12, -8, 4, 0 }
local STROKE_SECONDS = 0.42

type Rig = {
	axle: CFrame,
	parts: { { part: BasePart, offset: CFrame } },
	value: NumberValue,
	tween: Tween?,
}

local rigs: { [Model]: Rig } = {}

local function rigOf(model: Model): Rig?
	local cached = rigs[model]
	if cached then
		return cached
	end
	local axle = model:FindFirstChild("Axle", true)
	if not (axle and axle:IsA("Attachment")) then
		return nil
	end
	local axleFrame = CFrame.new(axle.WorldPosition) * model:GetPivot().Rotation
	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name ~= "Frame" then
			table.insert(
				parts,
				{ part = descendant, offset = axleFrame:ToObjectSpace(descendant.CFrame) }
			)
		end
	end
	local value = Instance.new("NumberValue")
	local rig: Rig = { axle = axleFrame, parts = parts, value = value, tween = nil }
	value.Changed:Connect(function(angle: number)
		local turn = rig.axle * CFrame.Angles(math.rad(angle), 0, 0)
		for _, entry in rig.parts do
			entry.part.CFrame = turn * entry.offset
		end
	end)
	rigs[model] = rig
	model.Destroying:Connect(function()
		rigs[model] = nil
		value:Destroy()
	end)
	return rig
end

-- Swings the bell once (a new ring restarts the strokes).
function BellSwing.ring(model: Model, reducedMotion: boolean)
	if reducedMotion then
		return
	end
	local rig = rigOf(model)
	if not rig then
		return
	end
	task.spawn(function()
		for _, angle in STROKES do
			local tween = TweenService:Create(
				rig.value,
				TweenInfo.new(STROKE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ Value = angle }
			)
			rig.tween = tween
			tween:Play()
			tween.Completed:Wait()
			if rig.tween ~= tween then
				return -- a newer ring took over
			end
		end
	end)
end

return table.freeze(BellSwing)
