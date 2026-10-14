--!strict
-- Lit Fuse on the carried pumpkin, from the server's discrete stage (the objective's "fuse"
-- attribute: 0 cold, 1 warming, 2 hot, 3 about to burst; Pumpkin/LitFuse.stage). A light inside
-- the pumpkin brightens, shifts orange → red (the Lit Fuse signal colour) and pulses faster as the
-- stage rises, so everyone can read the heat building. Never a number or a meter, and never faster
-- than 3 Hz (art bible §6, UX/MotionPolicy.MAX_PULSE_HZ): stage 3 is urgent, not a strobe.
-- Reduced Flash keeps it steady. Presentation only: the server owns the heat and the burst.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Simulation = require(Shared:WaitForChild("Gameplay"):WaitForChild("Simulation"))
local MotionPolicy = require(Shared:WaitForChild("UX"):WaitForChild("MotionPolicy"))
local PresentationSettings =
	require(script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("PresentationSettings"))

local FuseController = {}

type Look = { color: Color3, brightness: number, range: number, pulse: number }

local LOOKS: { [number]: Look } = {
	[1] = { color = Color3.fromRGB(255, 160, 70), brightness = 1.4, range = 8, pulse = 1.2 },
	[2] = { color = Color3.fromRGB(255, 112, 40), brightness = 2.4, range = 11, pulse = 2.6 },
	[3] = { color = Color3.fromRGB(255, 56, 28), brightness = 3.4, range = 14, pulse = 3.0 },
}

local LIGHT_NAME = "FuseGlow"

local function glowFor(part: BasePart): PointLight
	local existing = part:FindFirstChild(LIGHT_NAME)
	if existing and existing:IsA("PointLight") then
		return existing
	end
	local light = Instance.new("PointLight")
	light.Name = LIGHT_NAME
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	return light
end

function FuseController.start()
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local steady = not PresentationSettings.allowsFlash()
		for _, tagged in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
			if tagged:IsA("BasePart") then
				local stage = tagged:GetAttribute("fuse")
				local look = if typeof(stage) == "number" then LOOKS[stage] else nil
				local light = glowFor(tagged)
				if not look then
					light.Enabled = false
				else
					local wave = if steady
						then 1
						else 0.7 + 0.3 * math.sin(
							now * MotionPolicy.pulseHz(look.pulse, false) * math.pi * 2
						)
					light.Enabled = true
					light.Color = look.color
					light.Range = look.range
					light.Brightness = look.brightness * wave
				end
			end
		end
	end)
end

return FuseController
