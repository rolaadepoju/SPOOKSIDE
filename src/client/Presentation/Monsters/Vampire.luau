--!strict
-- Vampire (The Velvet Flicker) presentation profile: one of the six Coin monsters, live in every
-- build since 2026-10-18.
--
-- The base plays idle/run/carry from replicated, authoritative state; this profile adds Bat Burst.
-- Each authoritative hop stamps `bbHopAt` (and `bbHop` 1 or 2): that starts the hop clip (when
-- one is uploaded), the plum-and-teal bat puff at the start point and the ribbon trail (BatBurstFx;
-- along the vault's parabola for hop 1, along the ground for the hop 2 cut), and, for hop 2, the
-- cue the ability stamp does not carry. While the
-- re-hop window is open (`bbWin`, after the vault has landed) a thin candle-amber outline shows that a
-- second hop is ready. The capelet flare is part of the hop clip. Gameplay never waits on any of
-- this: no animation marker feeds the simulation.
--
-- Sockets (the draft template, docs/art/vampire/vampire-production.md): HatAttachment is the carry
-- tether's crown anchor (the pumpkin rides above the head between the ear lobes);
-- SS_TrailTop/SS_TrailBottom and SS_VFX_Cast/SS_VFX_Core are the authored effect sockets.
--
-- CLIPS: the KeyframeSequences are built by tools/roblox/build-vampire-clips.mjs, but playback
-- needs UPLOADED Animation assets (the lead's step). Until an id is filled in below the clip is
-- simply absent: the skin follows the gameplay bones (the proven no-clip mode) and every effect
-- still plays.

local Context = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("Gameplay")
		:WaitForChild("Context")
)
local AudioPlayer = require(script.Parent.Parent.Audio.AudioPlayer)
local BatBurstFx = require(script.Parent.Parent.BatBurstFx)
local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)

type State = MonsterAnimBase.State

-- Uploaded Animation asset ids, by clip. EMPTY until the lead uploads the built
-- KeyframeSequences (sources in assets/skins_draft/anims/); empty entries are skipped.
local CLIP_IDS: { [string]: string } = {
	-- RolaWorks Animation assets (assets/skin_manifests/vampire_assets.json), uploaded 2026-10-16 from
	-- the polished clips.
	idle = "rbxassetid://80084951363343",
	run = "rbxassetid://108406065572403",
	carry = "rbxassetid://74256997032673", -- upper body only
	carryRun = "rbxassetid://105110733172425", -- the run with the carry arms (full body)
	burst = "rbxassetid://92268091369176", -- SS_Vampire_BatBurst
	hop2 = "rbxassetid://71255664878237", -- SS_Vampire_BatBurstHop2 (the low cut, uploaded 2026-10-16)
	-- Personality clips the unlock reveal plays (Presentation/Unlock; not used in matches):
	select = "rbxassetid://128494244710090", -- the stooped aristocratic loop
	mastery = "rbxassetid://132685516104971", -- a reaction (RibbonReveal / EarsPerk markers)
	-- Registered for the presenters that look clips up by role (READY, the Top Keepers pose).
	ready = "rbxassetid://103695435556158", -- SS_Vampire_Ready
	topKeepers = "rbxassetid://95212123398831", -- SS_Vampire_TopKeepers
	reveal = "", -- a dedicated Reveal clip, when one is made (the stage prefers it)
}

local CLIPS: { [string]: string } = {}
for name, id in CLIP_IDS do
	if id ~= "" then
		CLIPS[name] = id
	end
end

-- Used only if the equipped attack's catalog tunables lack a value.
local DEFAULTS = {
	HOP1_REACH = 12,
	HOP1_APEX = 6.5,
	HOP1_AIRTIME = 0.45,
	HOP2_SPEED = 60,
	HOP2_DURATION = 0.1,
}

-- No dedicated Vampire cue exists yet (docs: audio gap). Hop 1 is cued by the ability stamp
-- (Shared/Audio/MonsterAudioCues); hop 2, which does not re-stamp it, reuses the same approved
-- sharp air rush.
local HOP2_CUE = "Ability_Werewolf"

local function tune(state: State, name: string): number
	local value = MonsterAnimBase.tunables(state.model)[name]
	return if typeof(value) == "number" then value else (DEFAULTS :: any)[name]
end

local function simNow(): number
	local clock = Context.clock
	return if clock > 0 then clock else time()
end

local function clearGlint(state: State)
	local cleanup = state.custom.glint
	if cleanup then
		cleanup()
		state.custom.glint = nil
	end
end

local function bursting(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.burst)
		or MonsterAnimBase.isPlaying(state.tracks.hop2)
end

local controller = MonsterAnimBase.new({
	name = "vampire",
	clips = CLIPS,
	priorities = {
		idle = Enum.AnimationPriority.Idle,
		run = Enum.AnimationPriority.Movement,
		carry = Enum.AnimationPriority.Action,
		carryRun = Enum.AnimationPriority.Action2,
		burst = Enum.AnimationPriority.Action2,
		hop2 = Enum.AnimationPriority.Action2,
	},
	signatureTrack = "burst",
	-- the markers authored in SS_Vampire_BatBurst / ...Hop2 (logged for the harness only)
	markers = { "BurstStart", "TrailOn", "TrailOff", "Landing", "Recovery" },
	runThreshold = 2,
	runReference = 14, -- studs/s at 1x (matched by eye once the run clip is uploaded)

	newCustom = function(model: Model): { [string]: any }
		return { hopAt = MonsterAnimBase.num(model, "bbHopAt"), glint = nil }
	end,

	onRagdoll = clearGlint,
	onRelease = clearGlint,

	signature = function(state: State, root: BasePart?)
		local model = state.model
		local custom = state.custom
		local hopAt = MonsterAnimBase.num(model, "bbHopAt")
		if hopAt > 0 and hopAt ~= custom.hopAt then
			state.markerClock = os.clock()
			local second = MonsterAnimBase.num(model, "bbHop") == 2
			local track = if second then state.tracks.hop2 else state.tracks.burst
			if track then
				MonsterAnimBase.stop(if second then state.tracks.burst else state.tracks.hop2, 0.02)
				track:Play(0.02)
				track.TimePosition = 0
			end
			local direction = model:GetAttribute("bbDir")
			if root and typeof(direction) == "Vector3" then
				-- Hop 1 is a vault: the trail follows the authoritative arc (reach, apex, airtime);
				-- hop 2 is the low cut along the ground.
				BatBurstFx.play({
					origin = root.Position,
					direction = direction,
					reach = if second
						then tune(state, "HOP2_SPEED") * tune(state, "HOP2_DURATION")
						else tune(state, "HOP1_REACH"),
					apex = if second then 0 else tune(state, "HOP1_APEX"),
					airtime = if second then 0.1 else tune(state, "HOP1_AIRTIME"),
					second = second,
					accent = MasteryVfx.edge(model),
				})
				if second then
					AudioPlayer.play(HOP2_CUE, { parent = root })
				end
			end
			if second then
				clearGlint(state) -- the window is used
			end
		end
		custom.hopAt = hopAt

		-- "Second hop ready": hop 1 has ended and the authoritative window is still open.
		local now = simNow()
		local open = MonsterAnimBase.num(model, "bbHop") == 1
			and now >= MonsterAnimBase.num(model, "bbEnd")
			and now < MonsterAnimBase.num(model, "bbWin")
		if open and not custom.glint then
			custom.glint = BatBurstFx.glint(state.skin, MasteryVfx.edge(model))
		elseif not open and custom.glint then
			clearGlint(state)
		end
	end,

	blocksCarry = bursting,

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

local Vampire = { key = "vampire", controller = controller, clips = CLIPS }

-- Harness: whether the second-hop-ready glint is showing for an actor.
function Vampire.hopReady(model: Model): boolean
	local state = controller.stateOf(model)
	return state ~= nil and state.custom.glint ~= nil
end

return table.freeze(Vampire)
