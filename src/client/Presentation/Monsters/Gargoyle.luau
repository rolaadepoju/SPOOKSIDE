--!strict
-- Gargoyle (The Rooftop Grump) presentation profile. DEV-ONLY with the monster itself
-- (Flags/DevTestGate `launchMonsterTest`): registered everywhere (profiles are code), but the
-- catalog offers the monster only in the production-test place.
--
-- The base plays idle/run/carry from replicated, authoritative state, and `carryRun` (the full-body
-- run with the carry arms) while carrying and moving. The Select, Ready, TopKeepers and Mastery
-- clips are registered for the presenters that look clips up by role (unlock stage, Top3, Locker).
--
-- DEV / ANIMATION PREVIEW: Stone Drop is PROPOSED, NOT implemented (owner decision). Its attack key
-- is an AnimationPreview row (Gameplay/AttackBehaviors/AnimationPreview): it has no gameplay at
-- all, and the server's only trace is the generic `abAt` stamp. This profile plays the
-- SS_Gargoyle_StoneDrop_Preview clip when `abAt` changes, nothing else: no effect, no sound, no
-- camera impulse, and no animation marker feeds the simulation. The clip carries the
-- DEV_ANIMATION_PREVIEW marker. It is dropped when the real ability lands.
--
-- Clip ids: RolaWorks Animation assets, assets/skins_draft/gargoyle_assets.json, verified with
-- GetProductInfo 2026-10-17. Carry offsets stay empty (docs/art/launch-monsters/CARRY_SOCKET_PLAN.md).

local Effects = require(script.Parent.Parent.Effects)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

local CLIP_IDS: { [string]: string } = {
	idle = "rbxassetid://75619399128530",
	run = "rbxassetid://121061517267490",
	carry = "rbxassetid://71553625202669", -- upper body only
	carryRun = "rbxassetid://106653242958645", -- the run with the carry arms (full body)
	select = "rbxassetid://107098386843502",
	ready = "rbxassetid://126571755276401",
	topKeepers = "rbxassetid://121304638190402",
	mastery = "rbxassetid://71557988917248",
	-- DEV / ANIMATION PREVIEW only (SS_Gargoyle_StoneDrop_Preview): not an implemented ability.
	drop = "rbxassetid://120477888107255",
}

local CLIPS: { [string]: string } = {}
for name, id in CLIP_IDS do
	if id ~= "" then
		CLIPS[name] = id
	end
end

local function previewing(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.drop)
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
	-- the markers authored in SS_Gargoyle_StoneDrop_Preview (logged for the harness only)
	markers = { "DropStart", "Airborne", "Dive", "Impact", "Recovery" },
	runThreshold = 2,
	runReference = 14, -- studs/s at 1x (matched by eye)

	newCustom = function(model: Model): { [string]: any }
		return { abAt = MonsterAnimBase.num(model, "abAt") }
	end,

	-- DEV / ANIMATION PREVIEW: a new ability stamp plays the preview clip. Presentation only.
	signature = function(state: State, _root: BasePart?)
		local custom = state.custom
		local abAt = MonsterAnimBase.num(state.model, "abAt")
		if abAt > 0 and abAt ~= custom.abAt then
			state.markerClock = os.clock()
			local track = state.tracks.drop
			if track then
				track:Play(0.05)
				track.TimePosition = 0
			end
		end
		custom.abAt = abAt
	end,

	blocksCarry = previewing,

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
