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
local WerewolfAnim = require(CharSpike:WaitForChild("WerewolfAnim"))
local WitchAnim = require(CharSpike:WaitForChild("WitchAnim"))
local GhostAnim = require(CharSpike:WaitForChild("GhostAnim"))
local SkeletonAnim = require(CharSpike:WaitForChild("SkeletonAnim"))
local HttpService = game:GetService("HttpService")

Sim.init()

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

RunService.PreRender:Connect(function()
	local models = actorModels()
	SkinBuilder.syncClient(models)
	SkinBuilder.SkinV2.drive()
	SkinBuilder.SkinImported.drive()
	-- Presentation layer per imported skin: Witch, Ghost and Skeleton skins get their own controllers, every
	-- other skin the Werewolf's.
	local witches, ghosts, skeletons, others = {}, {}, {}, {}
	for _, model in models do
		if WitchAnim.isWitch(model) then
			table.insert(witches, model)
		elseif SkeletonAnim.isSkeleton(model) then
			table.insert(skeletons, model)
		elseif GhostAnim.isGhost(model) then
			table.insert(ghosts, model)
		else
			table.insert(others, model)
		end
	end
	WerewolfAnim.step(others)
	WitchAnim.step(witches)
	GhostAnim.step(ghosts)
	SkeletonAnim.step(skeletons)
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
		-- Werewolf presentation layer: track states and marker log per actor, for the harness.
		for _, model in models do
			probe:SetAttribute(
				"ww_" .. model.Name,
				HttpService:JSONEncode(WerewolfAnim.trackStates(model))
			)
			local log = WerewolfAnim.takeMarkerLog(model)
			if #log > 0 then
				local previous = probe:GetAttribute("wwm_" .. model.Name)
				probe:SetAttribute(
					"wwm_" .. model.Name,
					(if typeof(previous) == "string" then previous .. "; " else "")
						.. table.concat(log, ", ")
				)
			end
			probe:SetAttribute(
				"wi_" .. model.Name,
				HttpService:JSONEncode(WitchAnim.trackStates(model))
			)
			local witchLog = WitchAnim.takeMarkerLog(model)
			if #witchLog > 0 then
				local previous = probe:GetAttribute("wim_" .. model.Name)
				probe:SetAttribute(
					"wim_" .. model.Name,
					(if typeof(previous) == "string" then previous .. "; " else "")
						.. table.concat(witchLog, ", ")
				)
			end
			probe:SetAttribute(
				"gh_" .. model.Name,
				HttpService:JSONEncode(GhostAnim.trackStates(model))
			)
			local ghostLog = GhostAnim.takeMarkerLog(model)
			if #ghostLog > 0 then
				local previous = probe:GetAttribute("ghm_" .. model.Name)
				probe:SetAttribute(
					"ghm_" .. model.Name,
					(if typeof(previous) == "string" then previous .. "; " else "")
						.. table.concat(ghostLog, ", ")
				)
			end
			probe:SetAttribute(
				"sk_" .. model.Name,
				HttpService:JSONEncode(SkeletonAnim.trackStates(model))
			)
			local skeletonLog = SkeletonAnim.takeMarkerLog(model)
			if #skeletonLog > 0 then
				local previous = probe:GetAttribute("skm_" .. model.Name)
				probe:SetAttribute(
					"skm_" .. model.Name,
					(if typeof(previous) == "string" then previous .. "; " else "")
						.. table.concat(skeletonLog, ", ")
				)
			end
		end
	end
end)
