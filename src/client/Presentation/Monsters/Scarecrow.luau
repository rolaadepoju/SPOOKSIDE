--!strict
-- Scarecrow (The Straw Stalker) presentation profile.
--
-- The base plays idle/run/carry from replicated, authoritative state, and `carryRun` (the full-body
-- run with the carry arms) while carrying and moving. The Select, Ready, TopKeepers and Mastery
-- clips are registered for the presenters that look clips up by role (unlock stage, Top3, Locker).
--
-- Crow Scatter is real gameplay (Gameplay/AttackBehaviors/CrowScatter). The press stamps `csAt`
-- (the windup end) and the zone centre `csPos`, fixed at the press, so a new non-zero `csAt` plays
-- the scatter clip and draws the AUTHORITATIVE zone (catalog RADIUS) as a plum ground ring at
-- `csPos` at once: the zone is readable before it exists. The ring stays until the zone ends
-- (`csEnd - csFired` seconds after the server released the flock) and goes at once if the windup
-- is cancelled (`csAt` cleared without a release stamp). Nothing draws over anyone's camera.
-- Presentation only: no animation marker feeds the simulation.
--
-- The scatter clip is the uploaded SS_Scarecrow_CrowScatter_Preview asset, reused as the real
-- ability's clip (no new upload).
--
-- Clip ids: RolaWorks Animation assets, assets/skin_manifests/scarecrow_assets.json, verified with
-- GetProductInfo 2026-10-17. Carry offsets stay empty (docs/art/launch-monsters/CARRY_SOCKET_PLAN.md).

local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

local num = MonsterAnimBase.num

local CLIP_IDS: { [string]: string } = {
	idle = "rbxassetid://114195245793055",
	run = "rbxassetid://121537496987135",
	carry = "rbxassetid://86950281268235", -- upper body only
	carryRun = "rbxassetid://107154752738103", -- the run with the carry arms (full body)
	select = "rbxassetid://105917713014583",
	ready = "rbxassetid://78208352750908",
	topKeepers = "rbxassetid://95268809117969",
	mastery = "rbxassetid://114900934670194",
	scatter = "rbxassetid://93795001967595", -- SS_Scarecrow_CrowScatter_Preview, the Crow Scatter clip
}

local CLIPS: { [string]: string } = {}
for name, id in CLIP_IDS do
	if id ~= "" then
		CLIPS[name] = id
	end
end

-- Used only if the equipped attack's catalog tunables lack the radius.
local DEFAULT_RADIUS = 6

local function scattering(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.scatter)
end

local function clearZone(state: State)
	local zone = state.custom.zone
	if zone then
		zone.cleanup()
		state.custom.zone = nil
		state.custom.zoneUntil = nil
	end
end

local controller = MonsterAnimBase.new({
	name = "scarecrow",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		carryRun = Enum.AnimationPriority.Action2,
		scatter = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "scatter",
	-- the markers authored in the scatter clip (logged for the harness only)
	markers = { "ScatterStart", "Release", "Recovery" },
	runThreshold = 2,
	runReference = 14, -- studs/s at 1x (matched by eye)

	newCustom = function(model: Model): { [string]: any }
		return { csAt = num(model, "csAt"), csFired = num(model, "csFired"), zone = nil }
	end,

	onRelease = clearZone,

	signature = function(state: State, _root: BasePart?)
		local custom = state.custom
		local model = state.model
		local csAt = num(model, "csAt")
		local fired = num(model, "csFired")
		local track = state.tracks.scatter
		if csAt > 0 and csAt ~= custom.csAt then
			state.markerClock = os.clock()
			if track then
				track:Play(0.05)
				track.TimePosition = 0
			end
			clearZone(state)
			local centre = model:GetAttribute("csPos")
			if typeof(centre) == "Vector3" then
				local radius = MonsterAnimBase.tunables(model).RADIUS or DEFAULT_RADIUS
				custom.zone =
					Effects.groundRing(centre, radius, MasteryVfx.blend(model, Effects.PLUM), 0.4)
			end
		elseif csAt == 0 and custom.csAt > 0 and fired == custom.csFired then
			-- The windup was cancelled: no flock, no zone.
			MonsterAnimBase.stop(track, 0.1)
			clearZone(state)
		end
		custom.csAt = csAt
		if fired ~= custom.csFired then
			custom.csFired = fired
			table.insert(
				state.markerLog,
				string.format("ServerRelease %.3f", os.clock() - state.markerClock)
			)
			if custom.zone then
				custom.zoneUntil = os.clock() + math.max(0, num(model, "csEnd") - fired)
			end
		end
		local untilAt = custom.zoneUntil
		if untilAt and os.clock() >= untilAt then
			clearZone(state)
		end
	end,

	blocksCarry = scattering,

	-- Carrier beacon + curl tether from the crown socket (HatAttachment).
	attachCarrier = function(state: State, part: BasePart): (() -> ())?
		return Effects.carrier(
			state.skin,
			part,
			MonsterAnimBase.crownAnchor(state.skin),
			state.model
		)
	end,
})

local Scarecrow = { key = "scarecrow", controller = controller, clips = CLIPS }

return table.freeze(Scarecrow)
