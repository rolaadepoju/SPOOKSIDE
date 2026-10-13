--!strict
-- Restrained ambient world motion on this client: hanging signs sway (tag AmbientSway) and lantern
-- lights breathe slightly (tag CandleFlicker). One 15 Hz loop, only for tagged instances within
-- SWAY_RANGE of the camera and at most MAX_UPDATES per tick; tagged sets are tracked by tag
-- events, so there are no Workspace scans. Never touches gameplay geometry (signs are decorative,
-- non-colliding boards) and never animates a light that a sequence has switched off.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Ambient = {}

local SWAY_RANGE = 140
local MAX_UPDATES = 48
local TICK = 1 / 15
local SWAY_DEGREES = 3
local FLICKER = 0.06 -- ± share of base brightness

type Sway = { part: BasePart, rest: CFrame, phase: number }
type Flicker = { light: PointLight, base: number, phase: number }

local sways: { [Instance]: Sway } = {}
local flickers: { [Instance]: Flicker } = {}

local function addSway(instance: Instance)
	if instance:IsA("BasePart") then
		sways[instance] = { part = instance, rest = instance.CFrame, phase = math.random() * 10 }
	end
end

local function addFlicker(instance: Instance)
	local light = instance:FindFirstChildOfClass("PointLight")
	if light then
		flickers[instance] = { light = light, base = light.Brightness, phase = math.random() * 10 }
	end
end

local function watch(tag: string, add: (Instance) -> (), set: { [Instance]: any })
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
		set[instance] = nil
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
end

function Ambient.start()
	watch("AmbientSway", addSway, sways)
	watch("CandleFlicker", addFlicker, flickers)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK then
			return
		end
		acc = 0
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local now = os.clock()
		local budget = MAX_UPDATES
		for _, sway in sways do
			if budget <= 0 then
				break
			end
			if (sway.rest.Position - eye).Magnitude < SWAY_RANGE then
				budget -= 1
				local angle = math.rad(SWAY_DEGREES) * math.sin(now * 1.3 + sway.phase)
				-- Pivot from the board's top edge, like a sign on two hooks.
				local hinge = sway.rest * CFrame.new(0, sway.part.Size.Y / 2, 0)
				sway.part.CFrame = hinge
					* CFrame.Angles(angle, 0, 0)
					* CFrame.new(0, -sway.part.Size.Y / 2, 0)
			end
		end
		for holder, flicker in flickers do
			if budget <= 0 then
				break
			end
			local light = flicker.light
			if light.Enabled and ((holder :: any).Position - eye).Magnitude < SWAY_RANGE then
				budget -= 1
				local wobble = math.sin(now * 7.1 + flicker.phase) * 0.6
					+ math.sin(now * 12.7 + flicker.phase * 2) * 0.4
				light.Brightness = flicker.base * (1 + FLICKER * wobble)
			end
		end
	end)
end

return Ambient
