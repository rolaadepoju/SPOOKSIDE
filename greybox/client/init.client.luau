--!strict
-- Greybox client entry (Server Authority). Throwaway code built on the physics spike.
-- Runs the shared simulation for the local character, then renders temporary primitive monster
-- visuals, ability telegraphs, pumpkin heat and a deliberately ugly debug overlay.
-- Rendering only reads simulated state; it never writes gameplay state. All visuals are
-- client-only parts in a local folder, never children of predicted instances.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Greybox = ReplicatedStorage:WaitForChild("Greybox")
local Sim = require(Greybox:WaitForChild("Sim"))
local SimConfig = require(Greybox:WaitForChild("SimConfig"))

local player = Players.LocalPlayer
local debugFolder = ReplicatedStorage:WaitForChild("SpikeDebug")

Sim.init()

local MONSTER_STYLE = {
	wolf = { label = "W", color = Color3.fromRGB(130, 85, 45), name = "Werewolf (Pounce)" },
	ghost = { label = "G", color = Color3.fromRGB(235, 245, 255), name = "Ghost (Phase Glide)" },
	witch = { label = "Wi", color = Color3.fromRGB(130, 60, 180), name = "Witch (Hex Gust)" },
	skel = { label = "S", color = Color3.fromRGB(235, 228, 205), name = "Skeleton (Rattle Apart)" },
}

local fxFolder = Instance.new("Folder")
fxFolder.Name = "GreyboxFX"
fxFolder.Parent = workspace

local function fxPart(shape: Enum.PartType?, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	if shape then
		part.Shape = shape
	end
	part.Parent = fxFolder
	return part
end

-- Per-actor visuals --------------------------------------------------------------------------

type Visual = {
	monster: string,
	highlight: Highlight,
	billboard: BillboardGui,
	text: TextLabel,
	features: { { part: BasePart, offset: CFrame } },
}

local visuals: { [Model]: Visual } = {}

local function buildFeatures(monster: string): { { part: BasePart, offset: CFrame } }
	local features = {}
	local function add(part: BasePart, offset: CFrame)
		table.insert(features, { part = part, offset = offset })
	end
	if monster == "wolf" then
		for _, side in { -1, 1 } do
			local ear = fxPart(nil, Color3.fromRGB(90, 55, 30), 0)
			ear.Material = Enum.Material.SmoothPlastic
			ear.Size = Vector3.new(0.35, 0.9, 0.5)
			add(ear, CFrame.new(0.45 * side, 0.85, 0) * CFrame.Angles(0, 0, math.rad(-15 * side)))
		end
	elseif monster == "witch" then
		local brim = fxPart(Enum.PartType.Cylinder, Color3.fromRGB(25, 15, 35), 0)
		brim.Material = Enum.Material.SmoothPlastic
		brim.Size = Vector3.new(0.15, 2.2, 2.2)
		add(brim, CFrame.new(0, 0.65, 0) * CFrame.Angles(0, 0, math.rad(90)))
		local cone = fxPart(nil, Color3.fromRGB(25, 15, 35), 0)
		cone.Material = Enum.Material.SmoothPlastic
		cone.Size = Vector3.new(0.9, 1.5, 0.9)
		add(cone, CFrame.new(0, 1.45, 0) * CFrame.Angles(math.rad(-10), 0, 0))
	elseif monster == "skel" then
		for _, side in { -1, 1 } do
			local eye = fxPart(nil, Color3.fromRGB(20, 20, 20), 0)
			eye.Material = Enum.Material.SmoothPlastic
			eye.Size = Vector3.new(0.3, 0.3, 0.1)
			add(eye, CFrame.new(0.22 * side, 0.15, -0.6))
		end
	end
	return features
end

local function destroyVisual(visual: Visual)
	visual.highlight:Destroy()
	visual.billboard:Destroy()
	for _, feature in visual.features do
		feature.part:Destroy()
	end
end

local function ensureVisual(model: Model, monster: string): Visual
	local visual = visuals[model]
	if visual and visual.monster == monster then
		return visual
	end
	if visual then
		destroyVisual(visual)
	end
	local style = MONSTER_STYLE[monster] or MONSTER_STYLE.wolf
	local highlight = Instance.new("Highlight")
	highlight.Adornee = model
	highlight.FillColor = style.color
	highlight.FillTransparency = 0.35
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = fxFolder

	local billboard = Instance.new("BillboardGui")
	billboard.Adornee = model:FindFirstChild("Head") :: BasePart?
	billboard.Size = UDim2.fromOffset(60, 30)
	billboard.StudsOffset = Vector3.new(0, 3.2, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = fxFolder
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = style.color
	text.TextStrokeTransparency = 0
	text.Text = style.label
	text.Parent = billboard

	visual = {
		monster = monster,
		highlight = highlight,
		billboard = billboard,
		text = text,
		features = buildFeatures(monster),
	}
	visuals[model] = visual
	return visual
end

local function setCharacterTransparency(model: Model, amount: number)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name ~= "HumanoidRootPart" then
			descendant.LocalTransparencyModifier = amount
		end
	end
end

-- One-shot effects ---------------------------------------------------------------------------

type Burst = { part: BasePart, born: number, life: number, grow: Vector3, base: Vector3 }
local bursts: { Burst } = {}

local function spawnEffect(part: BasePart, life: number, grow: Vector3)
	table.insert(
		bursts,
		{ part = part, born = os.clock(), life = life, grow = grow, base = part.Size }
	)
end

local lastSeen: { [Instance]: { [string]: number } } = {}

local function changed(model: Instance, name: string): boolean
	local value = model:GetAttribute(name)
	local seen = lastSeen[model]
	if not seen then
		seen = {}
		lastSeen[model] = seen
	end
	local number = if typeof(value) == "number" then value else 0
	if seen[name] ~= number then
		local first = seen[name] == nil
		seen[name] = number
		return not first and number > 0
	end
	return false
end

-- Pumpkin heat ---------------------------------------------------------------------------------

local heatGlow = fxPart(Enum.PartType.Ball, Color3.fromRGB(255, 140, 0), 1)
heatGlow.Size = Vector3.new(4, 4, 4)
local heatLight = Instance.new("PointLight")
heatLight.Range = 12
heatLight.Parent = heatGlow

-- Overlay ------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "SpikeOverlay"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.BackgroundTransparency = 0.4
label.BackgroundColor3 = Color3.new(0, 0, 0)
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.Code
label.TextSize = 13
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.AnchorPoint = Vector2.new(1, 0)
label.Position = UDim2.new(1, -8, 0, 60) -- right side: the top-left belongs to Roblox chat
label.Size = UDim2.fromOffset(470, 0)
label.TextWrapped = true
label.AutomaticSize = Enum.AutomaticSize.Y
label.Parent = gui

-- The full stats block covers a third of the screen, so it starts collapsed for playtests.
-- This is a render-only UI toggle, outside the simulation, so plain UserInputService is fine.
local statsExpanded = false
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.H then
		statsExpanded = not statsExpanded
	end
end)

-- Unmistakable dev marker so this test can't be confused with the real game.
local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 4)
banner.Size = UDim2.fromOffset(520, 28)
banner.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
banner.TextColor3 = Color3.new(1, 1, 1)
banner.Font = Enum.Font.GothamBlack
banner.TextSize = 16
banner.Text = "SPOOKSIDE DEV GREYBOX - private test, not the real game"
banner.Parent = gui

local function remaining(model: Instance, name: string, now: number): string
	local value = model:GetAttribute(name)
	if typeof(value) ~= "number" or value <= now then
		return "ready"
	end
	return string.format("%.1fs", value - now)
end

local function num(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- Accumulated phase for the heat pulse. sin(clock * rate) jumps phase whenever the rate
-- changes (clock is large), which reads as a strobe; integrating the phase keeps it smooth.
local pulsePhase = 0

RunService.RenderStepped:Connect(function(deltaTime: number)
	local now = time()

	-- Monsters and ability telegraphs
	local alive: { [Model]: boolean } = {}
	for _, actor in Sim.getActors() do
		local model = actor.model
		if not model.Parent then
			continue
		end
		alive[model] = true
		local monster = Sim.monsterOf(actor)
		local style = MONSTER_STYLE[monster] or MONSTER_STYLE.wolf
		local visual = ensureVisual(model, monster)
		local head = model:FindFirstChild("Head") :: BasePart?
		if head then
			for _, feature in visual.features do
				feature.part.CFrame = head.CFrame * feature.offset
			end
		end

		local fill, outline, fillAlpha = style.color, Color3.new(1, 1, 1), 0.35
		local pounceStart = num(model, "pwStart")
		if pounceStart > 0 then
			fill, outline, fillAlpha = Color3.fromRGB(255, 40, 40), Color3.fromRGB(255, 0, 0), 0.1
			if now < pounceStart then
				fillAlpha = 0.45 -- wind-up: steady, not a strobe
			end
		end
		local phased = monster == "ghost" and now < num(model, "phEnd")
		if monster == "ghost" then
			setCharacterTransparency(model, if phased then 0.85 else 0.45)
			if phased then
				fill, outline, fillAlpha =
					Color3.fromRGB(120, 255, 255), Color3.fromRGB(0, 255, 255), 0.6
			end
		end
		if num(model, "gsAt") > 0 then
			fill, outline, fillAlpha =
				Color3.fromRGB(255, 0, 255), Color3.fromRGB(255, 120, 255), 0.1
		end
		if num(model, "collEnd") > 0 then
			fill, outline, fillAlpha =
				Color3.fromRGB(255, 230, 80), Color3.fromRGB(255, 255, 0), 0.2
		end
		if num(model, "hStart") > 0 then
			outline = Color3.fromRGB(255, 255, 255) -- hit-stop: steady bright fill, not a strobe
			fillAlpha = 0.1
		end
		visual.highlight.FillColor = fill
		visual.highlight.OutlineColor = outline
		visual.highlight.FillTransparency = fillAlpha

		-- One-shot effects keyed off attribute changes
		if changed(model, "gsFired") then
			local direction = model:GetAttribute("gsDir")
			local dir = if typeof(direction) == "Vector3" then direction else Vector3.zAxis
			local range = SimConfig.ABILITIES.witch.RANGE
			local width = 2 * range * math.tan(math.rad(SimConfig.ABILITIES.witch.HALF_ANGLE))
			local cone = fxPart(nil, Color3.fromRGB(255, 80, 255), 0.5)
			cone.Size = Vector3.new(width, 0.3, range)
			local origin = actor.root.Position - Vector3.new(0, 2.5, 0)
			cone.CFrame = CFrame.lookAt(origin, origin + dir) * CFrame.new(0, 0, -range / 2)
			spawnEffect(cone, 0.3, Vector3.zero)
		end
		if changed(model, "reasmAt") then
			local ring = fxPart(Enum.PartType.Cylinder, Color3.fromRGB(255, 240, 150), 0.4)
			local radius = SimConfig.ABILITIES.skel.RADIUS
			ring.Size = Vector3.new(0.3, radius * 0.5, radius * 0.5)
			ring.CFrame = CFrame.new(actor.root.Position - Vector3.new(0, 2.5, 0))
				* CFrame.Angles(0, 0, math.rad(90))
			spawnEffect(ring, 0.3, Vector3.new(0, radius * 1.5, radius * 1.5))
		end
	end
	for model, visual in visuals do
		if not alive[model] then
			destroyVisual(visual)
			visuals[model] = nil
			lastSeen[model] = nil
		end
	end

	-- Pumpkin heat: glow brightens, reddens and flickers faster as the fuse builds. No numbers.
	local obj = Sim.getObjective()
	local heat = num(debugFolder, "heat")
	local holder = num(debugFolder, "holder")
	if obj then
		heatGlow.CFrame = obj.part.CFrame
		if holder ~= 0 and heat > 0 then
			-- Smooth pulse, never faster than 3 Hz. An on/off flicker reached ~7-16 flashes per
			-- second, above the 3-per-second photosensitive-seizure threshold (WCAG 2.3.1).
			-- Escalation now comes from pulse rate, colour, size and brightness instead.
			local pulseHz = 0.75 + heat * 2.25
			pulsePhase = (pulsePhase + pulseHz * deltaTime) % 1
			local pulse = 0.5 + 0.5 * math.sin(pulsePhase * math.pi * 2)
			heatGlow.Color = Color3.fromRGB(255, math.floor(140 * (1 - heat)), 0)
			heatGlow.Transparency = 0.85 - heat * 0.5 * (0.6 + 0.4 * pulse)
			heatGlow.Size = Vector3.one * (3.5 + heat * 2)
			heatLight.Brightness = (1 + heat * 5) * (0.6 + 0.4 * pulse)
			heatLight.Color = heatGlow.Color
		else
			heatGlow.Transparency = 1
			heatLight.Brightness = 0
		end
		local burstAt = num(obj.part, "burstAt")
		if burstAt > 0 and changed(obj.part, "burstAt") then
			local blast = fxPart(Enum.PartType.Ball, Color3.fromRGB(255, 60, 0), 0.3)
			blast.Size = Vector3.new(3, 3, 3)
			blast.CFrame = obj.part.CFrame
			spawnEffect(blast, 0.35, Vector3.new(14, 14, 14))
		end
	end

	for index = #bursts, 1, -1 do
		local effect = bursts[index]
		local t = (os.clock() - effect.born) / effect.life
		if t >= 1 then
			effect.part:Destroy()
			table.remove(bursts, index)
		else
			effect.part.Size = effect.base + effect.grow * t
			effect.part.Transparency = 0.3 + 0.7 * t
		end
	end

	-- Overlay
	local lines = { "GREYBOX: monster abilities (temporary visuals, ugly on purpose)" }
	local character = player.Character
	local me = if character then Sim.getActorByModel(character) else nil
	if character and me then
		local monster = Sim.monsterOf(me)
		local style = MONSTER_STYLE[monster] or MONSTER_STYLE.wolf
		table.insert(lines, string.format("me: id=%d  %s", me.id, style.name))
		table.insert(
			lines,
			string.format(
				"ability=%s  dash=%s  ragdoll=%s",
				remaining(character, "abCd", now),
				remaining(character, "dCd", now),
				if num(character, "ragEnd") > 0 then "YES" else "-"
			)
		)
		local chargeStart = num(character, "chg")
		if chargeStart > 0 then
			local charge = math.clamp((now - chargeStart) / SimConfig.THROW_CHARGE_TIME, 0, 1)
			table.insert(lines, "CHARGE " .. string.rep("#", math.floor(charge * 20)))
		end
	else
		table.insert(lines, "me: not registered yet")
	end
	table.insert(lines, string.format("holder=%d", holder))

	local scores = {}
	for name, value in debugFolder:GetAttributes() do
		if string.sub(name, 1, 6) == "score_" then
			table.insert(
				scores,
				{ id = tonumber(string.sub(name, 7)) or 0, score = value :: number }
			)
		end
	end
	table.sort(scores, function(a, b)
		return a.score > b.score
	end)
	local scoreText = {}
	for index, entry in scores do
		table.insert(
			scoreText,
			string.format("%s%d:%d", if index == 1 then "[LEAD] " else "", entry.id, entry.score)
		)
	end
	table.insert(
		lines,
		"scores: " .. (if #scoreText > 0 then table.concat(scoreText, "  ") else "-")
	)

	table.insert(lines, "keys: Shift dash | Q ability | E grab, hold+release throw")
	if not statsExpanded then
		table.insert(lines, "H: show test stats")
		label.Text = table.concat(lines, "\n")
		return
	end
	table.insert(lines, "--- per monster: uses / gains / assisted / held s / drops caused ---")
	for _, monster in SimConfig.MONSTERS do
		local prefix = "m_" .. monster .. "_"
		table.insert(
			lines,
			string.format(
				"%-6s %3d / %3d / %3d / %6.1f / %3d",
				monster,
				num(debugFolder, prefix .. "uses"),
				num(debugFolder, prefix .. "gains"),
				num(debugFolder, prefix .. "assisted"),
				num(debugFolder, prefix .. "held"),
				num(debugFolder, prefix .. "drops")
			)
		)
	end
	table.insert(lines, "--- server counters ---")
	for _, key in
		{
			"dashHits",
			"throwHits",
			"grabs",
			"grabDenied",
			"throws",
			"forcedDrops",
			"bursts",
			"lightIgnored",
			"oobResets",
			"stuckRecoveries",
			"serverFps",
		}
	do
		table.insert(lines, string.format("%s = %s", key, tostring(debugFolder:GetAttribute(key))))
	end
	table.insert(
		lines,
		"test: Z X C V (or 1-4) switch monster | T reset round | R heavy dash (Studio only)"
	)
	table.insert(lines, "H: hide test stats")
	label.Text = table.concat(lines, "\n")
end)
