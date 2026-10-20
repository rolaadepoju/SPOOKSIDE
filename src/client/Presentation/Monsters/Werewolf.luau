--!strict
-- Werewolf (The Hunchback Hunter) presentation profile. The base plays idle/run/carry from
-- replicated, authoritative state; this profile adds Pounce:
--   * Pounce when "pwStart" (authoritative start) appears. The authored anticipation is squeezed
--     into the server windup, so AttackRelease lands exactly at the end of the windup;
--   * Ink Snap on the authoritative hit: when the server confirms a hit landed by THIS Werewolf
--     during its Pounce (the victim's "hBy" stamp, any monster), the clip jumps to its contact
--     pose and the ink frame and camera punch fire on it. Misses never snap;
--   * Pounce owns the legs and the upper body while it plays (carried Pounce included).
-- Gameplay never waits on these tracks or their markers; markers are logged for the harness.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HitEvents = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gameplay"):WaitForChild("HitEvents")
)
local Effects = require(script.Parent.Parent.Effects)
local MasteryVfx = require(script.Parent.Parent.MasteryVfx)
local MonsterAnimBase = require(script.Parent.Parent.MonsterAnimBase)
local SkinRig = require(script.Parent.Parent.SkinRig)

type State = MonsterAnimBase.State

-- Rebuilt KeyframeSequences, saved under RolaWorks. The only production copy of these ids.
local CLIPS = {
	idle = "rbxassetid://107371389190778",
	run = "rbxassetid://101984463401076", -- v2 bounding lope
	carry = "rbxassetid://118676114644979", -- v2 upper body only
	pounce = "rbxassetid://133996030685822",
	-- RolaWorks presentation clips (assets/skin_manifests/presentation_clips_upload.json), uploaded 2026-10-20
	select = "rbxassetid://95889308019493",
	ready = "rbxassetid://126119594932288",
	topKeepers = "rbxassetid://89183307273633",
	mastery = "rbxassetid://89491240210056",
}

local DEFAULT_WINDUP = 0.15 -- used only if the catalog has no WINDUP for the equipped attack
local RELEASE_TIME = 5 / 30 -- AttackRelease in the Pounce clip
local IMPACT_TIME = 16 / 30 -- Impact (contact pose) in the Pounce clip

-- Confirmed hits from the server's stamps on every actor (not only Werewolves), remembered
-- briefly per attacker so a hit seen in the same frame as the Pounce start still snaps.
local HIT_MEMORY = 0.5 -- seconds
local hitTracker = HitEvents.new()
local recentHits: HitEvents.Memory = {}
local observations: { HitEvents.Observation } = {}
local alive: { [any]: boolean } = {}

local function windup(state: State): number
	local value = MonsterAnimBase.tunables(state.model).WINDUP
	return if typeof(value) == "number" and value > 0 then value else DEFAULT_WINDUP
end

local function pouncing(state: State): boolean
	return MonsterAnimBase.isPlaying(state.tracks.pounce)
end

-- INK SNAP on the authoritative hit: the attacker's clip jumps to its contact pose so the pose,
-- the Impact marker and the ink frame all land on the real contact.
local function contact(state: State, victim: Model)
	state.custom.contactDone = true
	local attacker = state.model
	local track = state.tracks.pounce
	if track.TimePosition < IMPACT_TIME then
		track.TimePosition = IMPACT_TIME - 0.01
	end
	local attackerRoot = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local victimRoot = victim:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (attackerRoot and victimRoot) then
		return
	end
	local direction = victimRoot.Position - attackerRoot.Position
	if direction.Magnitude < 1e-3 then
		direction = attackerRoot.CFrame.LookVector
	end
	local ink = Effects.inkFrame({
		attacker = state.skin,
		victim = SkinRig.get(victim) or victim,
		inkTarget = MonsterAnimBase.skinBody(state),
		contact = victimRoot.Position + Vector3.new(0, 0.6, 0) - direction.Unit * 0.8,
		accent = MasteryVfx.edge(attacker),
		direction = direction,
	})
	Effects.release(ink)
	local localCharacter = Players.LocalPlayer and Players.LocalPlayer.Character
	if localCharacter == attacker or localCharacter == victim then
		local camera = workspace.CurrentCamera
		if camera then
			Effects.cameraPunch(camera, direction)
		end
	end
end

local controller = MonsterAnimBase.new({
	name = "werewolf",
	clips = CLIPS,
	signatureTrack = "pounce",
	markers = {
		"WindupStart",
		"AttackRelease",
		"TrailOn",
		"Impact",
		"CameraImpulse",
		"TrailOff",
		"Recovery",
	},
	-- seconds after the authoritative release (end of windup), and the track time
	formatMarker = function(state: State, marker: string, track: AnimationTrack): string
		local sinceRelease = os.clock() - (state.markerClock + windup(state))
		return string.format("%s %.3f tp=%.3f", marker, sinceRelease, track.TimePosition)
	end,
	runThreshold = 2,
	runReference = 10.4, -- studs/s: the lope's planted-paw ground speed at 1x (measured from the clip)

	newCustom = function(_model: Model): { [string]: any }
		return { pounceStart = 0, contactDone = false }
	end,

	preStep = function(_models: { Model }, allModels: { Model })
		table.clear(observations)
		table.clear(alive)
		for _, model in allModels do
			alive[model] = true
			table.insert(observations, {
				victim = model,
				stamp = MonsterAnimBase.num(model, "hitImmEnd"),
				attacker = MonsterAnimBase.num(model, "hBy"),
			})
		end
		HitEvents.remember(recentHits, HitEvents.update(hitTracker, observations), os.clock())
		HitEvents.prune(hitTracker, alive)
	end,

	signature = function(state: State, _root: BasePart?)
		local custom = state.custom
		local tracks = state.tracks
		local track = tracks.pounce
		if not track then
			return
		end
		local start = MonsterAnimBase.num(state.model, "pwStart")
		if start > 0 and start ~= custom.pounceStart then
			custom.pounceStart = start
			state.markerClock = os.clock()
			custom.contactDone = false
			-- The authored anticipation (f0-f5) is squeezed into the server windup, so
			-- WindupStart fires and AttackRelease lands exactly at the end of the windup.
			track:Play(0.03, 1, RELEASE_TIME / windup(state))
			track.TimePosition = 0
		elseif start == 0 then
			custom.pounceStart = 0
		end
		if track.IsPlaying and track.TimePosition >= RELEASE_TIME and track.Speed ~= 1 then
			track:AdjustSpeed(1)
		end
		if
			track.IsPlaying
			and not custom.contactDone
			and track.TimePosition >= RELEASE_TIME * 0.5
		then
			local aid = MonsterAnimBase.num(state.model, "aid")
			local victim = HitEvents.takeRecent(
				recentHits,
				aid,
				state.model,
				os.clock(),
				HIT_MEMORY,
				state.markerClock - 1 / 30 -- the hit may be seen a frame before the Pounce start
			)
			if victim then
				contact(state, victim)
			end
		end
	end,

	blocksLocomotion = pouncing,
	blocksCarry = pouncing,
})

return table.freeze({ key = "werewolf", controller = controller, clips = CLIPS })
