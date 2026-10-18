--!strict
-- Scarecrow (The Straw Stalker) presentation profile. DEV-ONLY with the monster itself
-- (Flags/DevTestGate `launchMonsterTest`): registered everywhere (profiles are code), but the
-- catalog offers the monster only in the production-test place.
--
-- The base plays idle/run/carry from replicated, authoritative state, and `carryRun` (the full-body
-- run with the carry arms) while carrying and moving. The Select, Ready, TopKeepers and Mastery
-- clips are registered for the presenters that look clips up by role (unlock stage, Top3, Locker).
--
-- DEV / ANIMATION PREVIEW: Crow Scatter is PROPOSED, NOT implemented (owner decision). Its attack key
-- is an AnimationPreview row (Gameplay/AttackBehaviors/AnimationPreview): it has no gameplay at
-- all, and the server's only trace is the generic `abAt` stamp. This profile plays the
-- SS_Scarecrow_CrowScatter_Preview clip when `abAt` changes, nothing else: no effect, no sound, no
-- camera impulse, and no animation marker feeds the simulation. The clip carries the
-- DEV_ANIMATION_PREVIEW marker. It is dropped when the real ability lands.
--
-- Clip ids: RolaWorks Animation assets, assets/skins_draft/scarecrow_assets.json, verified with
-- GetProductInfo 2026-10-17. Carry offsets stay empty (docs/art/launch-monsters/CARRY_SOCKET_PLAN.md).

local Effects = require(script.Parent.Parent.Effects)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

local CLIP_IDS: { [string]: string } = {
	idle = "rbxassetid://114195245793055",
	run = "rbxassetid://121537496987135",
	carry = "rbxassetid://86950281268235", -- upper body only
	carryRun = "rbxassetid://107154752738103", -- the run with the carry arms (full body)
	select = "rbxassetid://105917713014583",
	ready = "rbxassetid://78208352750908",
	topKeepers = "rbxassetid://95268809117969",
	mastery = "rbxassetid://114900934670194",
	-- DEV / ANIMATION PREVIEW only (SS_Scarecrow_CrowScatter_Preview): not an implemented ability.
	scatter = "rbxassetid://93795001967595",
}

local CLIPS: { [string]: string } = {}
for name, id in CLIP_IDS do
	if id ~= "" then
		CLIPS[name] = id
	end
end

local function previewing(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.scatter)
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
	-- the markers authored in SS_Scarecrow_CrowScatter_Preview (logged for the harness only)
	markers = { "ScatterStart", "Release", "Recovery" },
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
			local track = state.tracks.scatter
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

local Scarecrow = { key = "scarecrow", controller = controller, clips = CLIPS }

return table.freeze(Scarecrow)
