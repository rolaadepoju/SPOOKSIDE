--!strict
-- Slime (The Drippy Menace) presentation profile.
--
-- The base plays idle/run/carry from replicated, authoritative state, and `carryRun` (the full-body
-- run with the carry arms) while carrying and moving. The Select, Ready, TopKeepers and Mastery
-- clips are registered for the presenters that look clips up by role (unlock stage, Top3, Locker).
--
-- Sludge Slide is real gameplay (Gameplay/AttackBehaviors/SludgeSlide). A new `slAt` (the slide's
-- start) plays the slide clip. Every puddle the simulation drops (`slN` grows; its centre is
-- `slP<n>`) gets a teal ground ring of the AUTHORITATIVE puddle radius that fades over the
-- catalog PUDDLE_LIFE, so the trail reads exactly where it slows. Presentation only: no animation
-- marker feeds the simulation.
--
-- The slide clip is the uploaded SS_Slime_SludgeSlide_Preview asset, reused as the real ability's
-- clip (no new upload).
--
-- Clip ids: RolaWorks Animation assets, assets/skin_manifests/slime_assets.json, verified with
-- GetProductInfo 2026-10-17. Carry offsets stay empty (docs/art/launch-monsters/CARRY_SOCKET_PLAN.md).

local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

local num = MonsterAnimBase.num

local CLIP_IDS: { [string]: string } = {
	idle = "rbxassetid://114032288342985",
	run = "rbxassetid://138395909412003",
	carry = "rbxassetid://106592118981890", -- upper body only
	carryRun = "rbxassetid://89328616144766", -- the run with the carry arms (full body)
	select = "rbxassetid://111708308737334",
	ready = "rbxassetid://123326966806073",
	topKeepers = "rbxassetid://103566089117757",
	mastery = "rbxassetid://90012163457713",
	slide = "rbxassetid://72016368798667", -- SS_Slime_SludgeSlide_Preview, the Sludge Slide clip
}

local CLIPS: { [string]: string } = {}
for name, id in CLIP_IDS do
	if id ~= "" then
		CLIPS[name] = id
	end
end

-- Teal-amber puddle paint (art direction, kit matrix 3.6): the teal reads on the dark Keep floor.
local PUDDLE = Color3.fromRGB(64, 176, 150)
-- Used only if the equipped attack's catalog tunables lack a value.
local DEFAULTS = { PUDDLE_RADIUS = 3, PUDDLE_LIFE = 1.5 }

local function tune(model: Model, name: string): number
	local value = MonsterAnimBase.tunables(model)[name]
	return if typeof(value) == "number" then value else (DEFAULTS :: any)[name]
end

local function sliding(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.slide)
end

local controller = MonsterAnimBase.new({
	name = "slime",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		carryRun = Enum.AnimationPriority.Action2,
		slide = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "slide",
	-- the markers authored in the slide clip (logged for the harness only)
	markers = { "SlideStart", "Slide", "Recovery" },
	runThreshold = 2,
	runReference = 14, -- studs/s at 1x (matched by eye)

	newCustom = function(model: Model): { [string]: any }
		return { slAt = num(model, "slAt"), slN = num(model, "slN") }
	end,

	signature = function(state: State, _root: BasePart?)
		local custom = state.custom
		local model = state.model
		local slAt = num(model, "slAt")
		if slAt > 0 and slAt ~= custom.slAt then
			state.markerClock = os.clock()
			local track = state.tracks.slide
			if track then
				track:Play(0.05)
				track.TimePosition = 0
			end
			custom.slN = 0 -- a new trail
		end
		custom.slAt = slAt
		local count = num(model, "slN")
		if count > custom.slN then
			local radius = tune(model, "PUDDLE_RADIUS")
			local life = tune(model, "PUDDLE_LIFE")
			for index = custom.slN + 1, count do
				local centre = model:GetAttribute("slP" .. index)
				if typeof(centre) == "Vector3" then
					Effects.groundRing(centre, radius, MasteryVfx.blend(model, PUDDLE), 0.45, life)
				end
			end
		end
		custom.slN = count
	end,

	blocksCarry = sliding,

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

local Slime = { key = "slime", controller = controller, clips = CLIPS }

return table.freeze(Slime)
