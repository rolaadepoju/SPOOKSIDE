--!strict
-- Gargoyle (The Rooftop Grump) presentation profile.
--
-- The base plays idle/run/carry from replicated, authoritative state, and `carryRun` (the full-body
-- run with the carry arms) while carrying and moving. The Select, Ready, TopKeepers and Mastery
-- clips are registered for the presenters that look clips up by role (unlock stage, Top3, Locker).
--
-- Stone Drop is real gameplay (Gameplay/AttackBehaviors/StoneDrop). The press stamps `sdAt` (the
-- takeoff), so a new non-zero `sdAt` plays the drop clip. The moment the dive begins (`sdDive`
-- set) the AUTHORITATIVE landing ring (`sdOuter`, plus the heavy `sdInner` core when it has one)
-- appears on the ground under the Gargoyle and tracks its air steering: the 0.25 s warning. The
-- landing (`sdLand` at `sdLandPos`) replaces it with a short amber pulse; a flight that ends any
-- other way (a hit, a long fall: `sdEnd` changes without a landing) just clears it. Presentation
-- only: no animation marker feeds the simulation.
--
-- The drop clip is the uploaded SS_Gargoyle_StoneDrop_Preview asset, reused as the real ability's
-- clip (no new upload); its authored timing is not re-cut to a variable dive.
--
-- Clip ids: RolaWorks Animation assets, assets/skin_manifests/gargoyle_assets.json, verified with
-- GetProductInfo 2026-10-17. Carry offsets stay empty (docs/art/launch-monsters/CARRY_SOCKET_PLAN.md).

local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

local num = MonsterAnimBase.num

local CLIP_IDS: { [string]: string } = {
	idle = "rbxassetid://75619399128530",
	run = "rbxassetid://121061517267490",
	carry = "rbxassetid://71553625202669", -- upper body only
	carryRun = "rbxassetid://106653242958645", -- the run with the carry arms (full body)
	select = "rbxassetid://107098386843502",
	ready = "rbxassetid://126571755276401",
	topKeepers = "rbxassetid://121304638190402",
	mastery = "rbxassetid://71557988917248",
	drop = "rbxassetid://120477888107255", -- SS_Gargoyle_StoneDrop_Preview, the Stone Drop clip
}

local CLIPS: { [string]: string } = {}
for name, id in CLIP_IDS do
	if id ~= "" then
		CLIPS[name] = id
	end
end

-- How far below the Gargoyle the landing ring looks for the ground (the rise is 12 studs).
local GROUND_PROBE = 40

local function dropping(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.drop)
end

local function clearRings(state: State)
	local rings = state.custom.rings
	if rings then
		for _, ring in rings do
			ring.cleanup()
		end
		state.custom.rings = nil
	end
end

local function landingCentre(state: State, root: BasePart): Vector3
	return Effects.groundBelow(root.Position, { state.model, state.skin }, GROUND_PROBE)
		or root.Position
end

local controller = MonsterAnimBase.new({
	name = "gargoyle",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		carryRun = Enum.AnimationPriority.Action2,
		drop = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "drop",
	-- the markers authored in the drop clip (logged for the harness only)
	markers = { "DropStart", "Airborne", "Dive", "Impact", "Recovery" },
	runThreshold = 2,
	runReference = 14, -- studs/s at 1x (matched by eye)

	newCustom = function(model: Model): { [string]: any }
		return {
			sdAt = num(model, "sdAt"),
			sdDive = num(model, "sdDive"),
			sdEnd = num(model, "sdEnd"),
			sdLand = num(model, "sdLand"),
			rings = nil,
		}
	end,

	onRagdoll = clearRings,
	onRelease = clearRings,

	signature = function(state: State, root: BasePart?)
		local custom = state.custom
		local model = state.model
		local sdAt = num(model, "sdAt")
		if sdAt > 0 and sdAt ~= custom.sdAt then
			state.markerClock = os.clock()
			local track = state.tracks.drop
			if track then
				track:Play(0.05)
				track.TimePosition = 0
			end
			clearRings(state)
		end
		custom.sdAt = sdAt
		local dive = num(model, "sdDive")
		if dive > 0 and dive ~= custom.sdDive and root then
			clearRings(state)
			local centre = landingCentre(state, root)
			local rings = {
				Effects.groundRing(centre, num(model, "sdOuter"), Effects.CREAM, 0.3),
			}
			local inner = num(model, "sdInner")
			if inner > 0 then
				table.insert(rings, Effects.groundRing(centre, inner, Effects.SLAM_AMBER, 0.5))
			end
			custom.rings = rings
		end
		custom.sdDive = dive
		local landed = num(model, "sdLand")
		local finished = num(model, "sdEnd")
		if landed ~= custom.sdLand then
			custom.sdLand = landed
			clearRings(state)
			table.insert(
				state.markerLog,
				string.format("ServerLanding %.3f", os.clock() - state.markerClock)
			)
			local at = model:GetAttribute("sdLandPos")
			if typeof(at) == "Vector3" then
				Effects.groundRing(
					at,
					num(model, "sdOuter"),
					MasteryVfx.pick(model, Effects.SLAM_AMBER),
					0.6,
					0.35
				)
			end
		elseif finished ~= custom.sdEnd and custom.rings and landed == custom.sdLand then
			clearRings(state) -- ended without a landing (a hit or a long fall)
		end
		custom.sdEnd = finished
		local rings = custom.rings
		if rings and root then
			local centre = landingCentre(state, root)
			for _, ring in rings do
				ring.move(centre)
			end
		end
	end,

	blocksCarry = dropping,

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

local Gargoyle = { key = "gargoyle", controller = controller, clips = CLIPS }

return table.freeze(Gargoyle)
