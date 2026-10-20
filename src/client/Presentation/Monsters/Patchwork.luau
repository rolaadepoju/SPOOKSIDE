--!strict
-- Patchwork (Old Stitch) presentation profile.
--
-- The base plays idle/run/carry from replicated, authoritative state, and `carryRun` (the full-body
-- run with the carry arms) while carrying and moving. The Select, Ready, TopKeepers and Mastery
-- clips are registered for the presenters that look clips up by role (unlock stage, Top3, Locker).
--
-- Static Slam is real gameplay (Gameplay/AttackBehaviors/StaticSlam). The press stamps `ssAt` (the
-- windup end) and the slam's radii (`ssOuter`, `ssInner`: the carrier variant's are smaller), so a
-- new non-zero `ssAt` plays the slam clip and draws the two AUTHORITATIVE rings on the ground under
-- the brute (cream outer, amber heavy core) for the windup. The server's slam (`ssFired`, at
-- `ssPos`) clears them with a short amber pulse at the outer radius; a windup the simulation
-- cancels (`ssAt` cleared without a fire stamp) stops the clip and clears the rings. Presentation
-- only: no animation marker feeds the simulation and no gameplay number is read beyond the stamps.
--
-- The slam clip is the uploaded SS_Patchwork_StaticSlam_Preview asset, reused as the real ability's
-- clip (no new upload); its authored timing is not re-cut to the 0.45 s windup.
--
-- Clip ids: RolaWorks Animation assets, assets/skin_manifests/patchwork_assets.json, verified with
-- GetProductInfo 2026-10-17. Carry offsets stay empty (docs/art/launch-monsters/CARRY_SOCKET_PLAN.md).

local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

local num = MonsterAnimBase.num

local CLIP_IDS: { [string]: string } = {
	idle = "rbxassetid://72060099245243",
	run = "rbxassetid://90723678772161",
	carry = "rbxassetid://124888195734645", -- upper body only
	carryRun = "rbxassetid://88847657014066", -- the run with the carry arms (full body)
	select = "rbxassetid://100630622590332",
	ready = "rbxassetid://108141704626789",
	topKeepers = "rbxassetid://106724121409247",
	mastery = "rbxassetid://108792315956899",
	slam = "rbxassetid://72740714828600", -- SS_Patchwork_StaticSlam_Preview, the Static Slam clip
}

local CLIPS: { [string]: string } = {}
for name, id in CLIP_IDS do
	if id ~= "" then
		CLIPS[name] = id
	end
end

local function slamming(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.slam)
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

local controller = MonsterAnimBase.new({
	name = "patchwork",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		carryRun = Enum.AnimationPriority.Action2,
		slam = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "slam",
	-- the markers authored in the slam clip (logged for the harness only)
	markers = { "SlamStart", "Impact", "Recovery" },
	runThreshold = 2,
	runReference = 12, -- studs/s at 1x (matched by eye)

	newCustom = function(model: Model): { [string]: any }
		return { ssAt = num(model, "ssAt"), ssFired = num(model, "ssFired"), rings = nil }
	end,

	onRagdoll = clearRings,
	onRelease = clearRings,

	signature = function(state: State, root: BasePart?)
		local custom = state.custom
		local model = state.model
		local ssAt = num(model, "ssAt")
		local fired = num(model, "ssFired")
		local track = state.tracks.slam
		if ssAt > 0 and ssAt ~= custom.ssAt then
			state.markerClock = os.clock()
			if track then
				track:Play(0.05)
				track.TimePosition = 0
			end
			clearRings(state)
			if root then
				custom.rings = {
					Effects.groundRing(root.Position, num(model, "ssOuter"), Effects.CREAM, 0.3),
					Effects.groundRing(
						root.Position,
						num(model, "ssInner"),
						Effects.SLAM_AMBER,
						0.5
					),
				}
			end
		elseif ssAt == 0 and custom.ssAt > 0 and fired == custom.ssFired then
			-- The windup was cancelled: no slam.
			MonsterAnimBase.stop(track, 0.1)
			clearRings(state)
		end
		custom.ssAt = ssAt
		if fired ~= custom.ssFired then
			custom.ssFired = fired
			clearRings(state)
			table.insert(
				state.markerLog,
				string.format("ServerSlam %.3f", os.clock() - state.markerClock)
			)
			local at = model:GetAttribute("ssPos")
			if typeof(at) == "Vector3" then
				Effects.groundRing(
					at,
					num(model, "ssOuter"),
					MasteryVfx.pick(model, Effects.SLAM_AMBER),
					0.6,
					0.35
				)
			end
		end
		-- The brute creeps at 30 percent in the windup: the rings stay under it.
		local rings = custom.rings
		if rings and root then
			for _, ring in rings do
				ring.move(root.Position)
			end
		end
	end,

	blocksCarry = slamming,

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

local Patchwork = { key = "patchwork", controller = controller, clips = CLIPS }

return table.freeze(Patchwork)
