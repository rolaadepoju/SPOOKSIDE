--!strict
-- Character-framework spike: Skeleton presentation layer (each client). Throwaway.
--
-- A MonsterAnimBase profile. The base plays idle/run/carry from replicated, authoritative state;
-- this profile adds Rattle Apart, started when "collEnd" (the authoritative collapse end) is newly
-- set. With no clips the skin follows the gameplay bones.
--
-- Rattle Apart: the server ragdolls the gameplay body for the whole collapse. The Rattle clip keys
-- only scatter translations on rest rotations (plus the face), so it plays ON TOP of the ragdoll
-- while the bones follow physics: the chunks burst apart, rattle loose and re-snap at 0.5 s with
-- the server's reassembly. A heavy hit during the collapse clears "collEnd" (no reassembly): the
-- clip stops and the normal ragdoll shows. Any other ragdoll stops every track, as for the other
-- monsters. Gameplay never waits on any of this.

local MonsterAnimBase = require(script.Parent.MonsterAnimBase)
local Presentation = require(script.Parent.Presentation)

type State = MonsterAnimBase.State

-- Rebuilt KeyframeSequences (sampled from Blender, built in Studio), saved under RolaWorks.
local CLIPS: { [string]: string } = {
	idle = "rbxassetid://136242297327834",
	run = "rbxassetid://76878438340651",
	carry = "rbxassetid://80064033798911",
	rattle = "rbxassetid://78034010887962",
}

local controller = MonsterAnimBase.new({
	name = "skeleton",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		rattle = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "rattle",
	-- seconds after the authoritative collapse was seen (presentation only)
	markers = {
		"WindupStart",
		"Collapse",
		"Reassemble",
		"AttackRelease",
		"Impact",
		"VFX",
		"SFX",
		"CameraImpulse",
		"Recovery",
	},
	runThreshold = 2,
	runReference = 14, -- studs/s at 1x (matched by eye)

	newCustom = function(model: Model): { [string]: any }
		return {
			collEnd = MonsterAnimBase.num(model, "collEnd"),
			reasmAt = MonsterAnimBase.num(model, "reasmAt"),
			collapsing = false,
		}
	end,

	-- Rattle Apart: a new authoritative collapse starts the scatter over the ragdoll, so this runs
	-- before the ragdoll check.
	beforeRagdoll = function(state: State)
		local model = state.model
		local custom = state.custom
		local tracks = state.tracks
		local collEnd = MonsterAnimBase.num(model, "collEnd")
		if collEnd > 0 and collEnd ~= custom.collEnd then
			state.markerClock = os.clock()
			custom.collapsing = true
			table.insert(state.markerLog, "Collapse 0.000")
			for name, track in tracks do
				if name ~= "rattle" then
					MonsterAnimBase.stop(track, 0.05)
				end
			end
			local track = tracks.rattle
			if track then
				track:Play(0.02)
				track.TimePosition = 0
			end
		elseif
			collEnd == 0
			and custom.collEnd > 0
			and MonsterAnimBase.num(model, "reasmAt") == custom.reasmAt
		then
			-- Cleared without a reassembly: a heavy hit broke the collapse (normal ragdoll).
			custom.collapsing = false
			MonsterAnimBase.stop(tracks.rattle, 0.08)
			table.insert(
				state.markerLog,
				string.format("Broken %.3f", os.clock() - state.markerClock)
			)
		end
		custom.collEnd = collEnd
		custom.reasmAt = MonsterAnimBase.num(model, "reasmAt")
	end,

	keepDuringRagdoll = function(state: State, trackName: string): boolean
		return state.custom.collapsing and trackName == "rattle"
	end,

	-- The Rattle tail (snap, drop, settle) plays out over locomotion and carry at Action2.
	onActive = function(state: State, recovering: boolean)
		if recovering and state.custom.collapsing then
			table.insert(
				state.markerLog,
				string.format("Reassembled %.3f", os.clock() - state.markerClock)
			)
		end
		state.custom.collapsing = false
	end,

	-- Carrier beacon + tether from the crown socket.
	attachCarrier = function(state: State, part: BasePart): (() -> ())?
		return Presentation.carrier(
			state.skin,
			part,
			MonsterAnimBase.crownAnchor(state.skin),
			state.model
		)
	end,
})

local SkeletonAnim = {}

SkeletonAnim.CLIPS = CLIPS
SkeletonAnim.controller = controller
SkeletonAnim.step = controller.step
SkeletonAnim.takeMarkerLog = controller.takeMarkerLog
SkeletonAnim.trackStates = controller.trackStates

function SkeletonAnim.collapsing(model: Model): boolean
	local state = controller.stateOf(model)
	return state ~= nil and state.custom.collapsing == true
end

return SkeletonAnim
