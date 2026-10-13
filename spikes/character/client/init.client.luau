--!strict
-- Character-framework spike: client entry (Server Authority). Throwaway.
-- Runs the shared greybox simulation for the local character, keeps client-built skins in sync
-- with the experiment variant, and publishes drift measurements as attributes on a local folder
-- so Studio harnesses can read them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sim = require(ReplicatedStorage:WaitForChild("Greybox"):WaitForChild("Sim"))
local CharSpike = ReplicatedStorage:WaitForChild("CharSpike")
local SkinBuilder = require(CharSpike:WaitForChild("SkinBuilder"))
local MonsterAnimBase = require(CharSpike:WaitForChild("MonsterAnimBase"))
local WerewolfAnim = require(CharSpike:WaitForChild("WerewolfAnim"))
local WitchAnim = require(CharSpike:WaitForChild("WitchAnim"))
local GhostAnim = require(CharSpike:WaitForChild("GhostAnim"))
local SkeletonAnim = require(CharSpike:WaitForChild("SkeletonAnim"))
local MonsterCatalog = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"):WaitForChild("MonsterCatalog")
)
local HttpService = game:GetService("HttpService")

Sim.init()

-- Presentation controllers by catalog animation set. Adding a monster adds one entry here (and
-- its profile module); the per-frame dispatch below never names a monster.
local CONTROLLERS: { [string]: MonsterAnimBase.Controller } = {
	werewolf = WerewolfAnim.controller,
	witch = WitchAnim.controller,
	ghost = GhostAnim.controller,
	skeleton = SkeletonAnim.controller,
}
-- Skins that match no catalog monster (placeholders, experiments) use this controller.
local FALLBACK_SET = "werewolf"
-- Harness probe attribute prefixes (track states "<p>_<model>", marker log "<p>m_<model>").
local PROBE_PREFIX: { [string]: string } = {
	werewolf = "ww",
	witch = "wi",
	ghost = "gh",
	skeleton = "sk",
}

-- (skin body part name, animation set) for every playable catalog monster with a controller.
local skinBodies: { { body: string, set: string } } = {}
for _, monster in MonsterCatalog.playable() do
	local body, set = monster.presentation.skinBody, monster.presentation.animationSet
	if body and set and CONTROLLERS[set] then
		table.insert(skinBodies, { body = body, set = set })
	end
end

local function animationSetOf(model: Model): string
	local skin = SkinBuilder.SkinImported.get(model)
	if skin then
		for _, entry in skinBodies do
			if skin:FindFirstChild(entry.body) then
				return entry.set
			end
		end
	end
	return FALLBACK_SET
end

local probe = Instance.new("Folder")
probe.Name = "SpikeClientProbe"
probe.Parent = workspace

local function actorModels(): { Model }
	local models = {}
	for _, actor in Sim.getActors() do
		if actor.model.Parent then
			table.insert(models, actor.model)
		end
	end
	return models
end

-- Prediction cost probe: steps re-run during resimulation, and misprediction events.
local Stats = game:GetService("Stats")
local liveSteps, resimSteps, mispredictions = 0, 0, 0
RunService:BindToSimulation(function()
	if RunService:IsResimulating() then
		resimSteps += 1
	else
		liveSteps += 1
	end
end, Enum.StepFrequency.Hz60)
pcall(function()
	(RunService :: any).Misprediction:Connect(function()
		mispredictions += 1
	end)
end)

probe:GetAttributeChangedSignal("reset"):Connect(function()
	SkinBuilder.resetStats()
	liveSteps, resimSteps, mispredictions = 0, 0, 0
end)

local function appendLog(name: string, log: { string })
	if #log > 0 then
		local previous = probe:GetAttribute(name)
		probe:SetAttribute(
			name,
			(if typeof(previous) == "string" then previous .. "; " else "")
				.. table.concat(log, ", ")
		)
	end
end

RunService.PreRender:Connect(function()
	local models = actorModels()
	SkinBuilder.syncClient(models)
	SkinBuilder.SkinV2.drive()
	SkinBuilder.SkinImported.drive()
	-- Presentation layer per imported skin, chosen through the monster catalog.
	local groups: { [string]: { Model } } = {}
	for set in CONTROLLERS do
		groups[set] = {}
	end
	for _, model in models do
		table.insert(groups[animationSetOf(model)], model)
	end
	for set, controller in CONTROLLERS do
		controller.step(groups[set], models)
	end
	SkinBuilder.followAndMeasure(models)
	local stats = SkinBuilder.stats
	if stats.frames % 10 == 0 then
		probe:SetAttribute("frames", stats.frames)
		probe:SetAttribute("maxDrift", stats.maxDrift)
		probe:SetAttribute(
			"meanDrift",
			if stats.samples > 0 then stats.sumDrift / stats.samples else 0
		)
		probe:SetAttribute("samples", stats.samples)
		probe:SetAttribute("mode", SkinBuilder.mode())
		probe:SetAttribute("liveSteps", liveSteps)
		probe:SetAttribute("resimSteps", resimSteps)
		probe:SetAttribute("mispredictions", mispredictions)
		probe:SetAttribute("memoryMb", Stats:GetTotalMemoryUsageMb())
		probe:SetAttribute("recvKbps", Stats.DataReceiveKbps)
		-- Every controller's track states and marker log per actor, for the harness.
		for _, model in models do
			for set, controller in CONTROLLERS do
				local prefix = PROBE_PREFIX[set]
				probe:SetAttribute(
					prefix .. "_" .. model.Name,
					HttpService:JSONEncode(controller.trackStates(model))
				)
				appendLog(prefix .. "m_" .. model.Name, controller.takeMarkerLog(model))
			end
		end
	end
end)
