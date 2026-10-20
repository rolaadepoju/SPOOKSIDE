--!strict
-- Mummy (The Unwound) presentation profile: one of the six Coin monsters, live in every build
-- since 2026-10-18.
--
-- The base plays idle/run/carry from replicated, authoritative state, and `carryRun` (the
-- full-body run with the carry arms) while carrying and moving. Select, Ready, TopKeepers and
-- Mastery are registered for the presenters that look clips up by role.
--
-- Tangle Wrap is IMPLEMENTED gameplay (AttackBehaviors/TangleWrap). The press stamps `twAt` (the
-- windup end, now + WINDUP) on the Mummy, so a new non-zero `twAt` starts the SS_Mummy_TangleWrap
-- clip, whose markers (WindupStart 0 / Release 8 / FlightEnd 16 / Recovery 18 frames at 30 fps)
-- follow the catalog WINDUP (0.25 s) to the Release. A windup the simulation cancels (a stun, hit
-- or ragdoll clears `twAt` without a fire stamp `twFired`) stops the clip. Presentation only: no
-- animation marker feeds the simulation, and no gameplay number is read or changed here.
--
-- Clip ids: RolaWorks Animation assets, assets/skin_manifests/mummy_assets.json, verified with
-- GetProductInfo 2026-10-17. Carry offsets stay empty (docs/art/launch-monsters/CARRY_SOCKET_PLAN.md).

local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

local CLIP_IDS: { [string]: string } = {
	idle = "rbxassetid://114261140628985",
	run = "rbxassetid://98281812658447",
	carry = "rbxassetid://125391079220501", -- upper body only
	carryRun = "rbxassetid://124512331032213", -- the run with the carry arms (full body)
	select = "rbxassetid://99022902422428",
	ready = "rbxassetid://85942625670096",
	topKeepers = "rbxassetid://102795983598723",
	mastery = "rbxassetid://112488148068165",
	wrap = "rbxassetid://93456323214890", -- SS_Mummy_TangleWrap
}

local CLIPS: { [string]: string } = {}
for name, id in CLIP_IDS do
	if id ~= "" then
		CLIPS[name] = id
	end
end

local function wrapping(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.wrap)
end

local controller = MonsterAnimBase.new({
	name = "mummy",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		carryRun = Enum.AnimationPriority.Action2,
		wrap = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "wrap",
	-- the markers authored in SS_Mummy_TangleWrap (logged for the harness only)
	markers = { "WindupStart", "Release", "FlightEnd", "Recovery" },
	runThreshold = 2,
	runReference = 14, -- studs/s at 1x (matched by eye)

	newCustom = function(model: Model): { [string]: any }
		return {
			twAt = MonsterAnimBase.num(model, "twAt"),
			twFired = MonsterAnimBase.num(model, "twFired"),
		}
	end,

	signature = function(state: State, _root: BasePart?)
		local custom = state.custom
		local model = state.model
		local twAt = MonsterAnimBase.num(model, "twAt")
		local fired = MonsterAnimBase.num(model, "twFired")
		local track = state.tracks.wrap
		if twAt > 0 and twAt ~= custom.twAt then
			state.markerClock = os.clock()
			if track then
				track:Play(0.05)
				track.TimePosition = 0
			end
		elseif twAt == 0 and custom.twAt > 0 and fired == custom.twFired then
			-- The windup was cancelled without a throw.
			MonsterAnimBase.stop(track, 0.1)
		end
		if fired ~= custom.twFired and fired > 0 then
			MasteryVfx.mark(model) -- the throw, on a mastered Mummy
		end
		custom.twAt = twAt
		custom.twFired = fired
	end,

	blocksCarry = wrapping,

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

local Mummy = { key = "mummy", controller = controller, clips = CLIPS }

return table.freeze(Mummy)
