--!strict
-- Spike client entry (Server Authority arm). Throwaway code.
-- Runs the shared simulation for the local character and draws a deliberately ugly debug overlay.
-- Rendering only reads simulated state; it never writes gameplay state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Spike = ReplicatedStorage:WaitForChild("Spike")
local Sim = require(Spike:WaitForChild("Sim"))
local SimConfig = require(Spike:WaitForChild("SimConfig"))

local player = Players.LocalPlayer
local debugFolder = ReplicatedStorage:WaitForChild("SpikeDebug")

Sim.init()

local gui = Instance.new("ScreenGui")
gui.Name = "SpikeOverlay"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.BackgroundTransparency = 0.4
label.BackgroundColor3 = Color3.new(0, 0, 0)
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.Code
label.TextSize = 14
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.Position = UDim2.fromOffset(8, 60)
label.Size = UDim2.fromOffset(430, 330)
label.Parent = gui

local function remaining(model: Instance, name: string, now: number): string
	local value = model:GetAttribute(name)
	if typeof(value) ~= "number" or value <= now then
		return "-"
	end
	return string.format("%.2fs", value - now)
end

RunService.RenderStepped:Connect(function()
	local now = time()
	local lines = { "SPIKE: Server Authority arm  (Ctrl+Shift+F6 = SA visualizer)" }
	local character = player.Character
	local actor = if character then Sim.getActorByModel(character) else nil
	if character and actor then
		local okStatus, status = pcall(function()
			return RunService:GetPredictionStatus(actor.root)
		end)
		table.insert(
			lines,
			string.format("me: id=%d state=%s", actor.id, actor.humanoid:GetState().Name)
		)
		table.insert(lines, "root prediction: " .. (if okStatus then tostring(status) else "n/a"))
		table.insert(
			lines,
			string.format(
				"dash cd=%s  stun=%s  ragdoll=%s  anti-chain=%s",
				remaining(character, "dCd", now),
				remaining(character, "stunEnd", now),
				remaining(character, "ragEnd", now),
				remaining(character, "immEnd", now)
			)
		)
		local chargeStart = character:GetAttribute("chg")
		if typeof(chargeStart) == "number" and chargeStart > 0 then
			local charge = math.clamp((now - chargeStart) / SimConfig.THROW_CHARGE_TIME, 0, 1)
			table.insert(
				lines,
				string.format(
					"CHARGE %3d%% %s",
					math.floor(charge * 100),
					string.rep("#", math.floor(charge * 20))
				)
			)
		end
		table.insert(lines, "regrab lockout=" .. remaining(character, "lockEnd", now))
	else
		table.insert(lines, "me: not registered yet")
	end

	local obj = Sim.getObjective()
	local predictedHolder = if obj then obj.part:GetAttribute("holder") else "?"
	table.insert(
		lines,
		string.format(
			"holder: predicted=%s server=%s",
			tostring(predictedHolder),
			tostring(debugFolder:GetAttribute("holder"))
		)
	)
	if obj then
		local serverPos = debugFolder:GetAttribute("objectivePos")
		if typeof(serverPos) == "Vector3" then
			table.insert(
				lines,
				string.format(
					"objective local-vs-server delta: %.1f studs (server sample is up to 0.25s old)",
					(obj.part.Position - serverPos).Magnitude
				)
			)
		end
	end
	table.insert(lines, "--- server counters ---")
	for _, key in
		{
			"dashHits",
			"dashRejected",
			"throwHits",
			"grabs",
			"grabDenied",
			"throws",
			"forcedDrops",
			"oobResets",
			"objectiveResets",
			"stuckRecoveries",
			"serverFps",
		}
	do
		table.insert(lines, string.format("%s = %s", key, tostring(debugFolder:GetAttribute(key))))
	end
	table.insert(lines, "keys: Shift dash | R heavy dash (test) | E/click grab, hold+release throw")
	label.Text = table.concat(lines, "\n")
end)
