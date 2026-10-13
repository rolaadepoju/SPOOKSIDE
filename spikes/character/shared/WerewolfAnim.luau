--!strict
-- Character-framework spike: Werewolf presentation-layer animation controller (each client).
-- Throwaway.
--
-- A MonsterAnimBase profile. The base plays idle/run/carry from replicated, authoritative state;
-- this profile adds Pounce:
--   * Pounce when "pwStart" (authoritative start) appears. The authored anticipation is squeezed
--     into the 0.15 s server windup, so AttackRelease lands exactly at the end of the windup;
--   * Ink Snap on the authoritative hit: when the server confirms a hit landed by THIS Werewolf
--     during its Pounce (the victim's "hBy" stamp, any monster), the clip jumps to its contact
--     pose and the ink frame and camera punch fire on it;
--   * Pounce owns the legs and the upper body while it plays.
-- Gameplay never waits on these tracks or their markers; markers are logged for the harness.

local HitEvents = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("Gameplay")
		:WaitForChild("HitEvents")
)
local MonsterAnimBase = require(script.Parent.MonsterAnimBase)
local Presentation = require(script.Parent.Presentation)
local SkinImported = require(script.Parent.SkinImported)

type State = MonsterAnimBase.State

-- Rebuilt KeyframeSequences, saved under RolaWorks (dev).
local CLIPS = {
	idle = "rbxassetid://107371389190778",
	run = "rbxassetid://101984463401076", -- v2 bounding lope (v1 83975290573336 superseded)
	carry = "rbxassetid://118676114644979", -- v2 upper body only (v1 103457365753590 superseded)
	pounce = "rbxassetid://133996030685822",
}

local WINDUP = 0.15 -- SimConfig.ABILITIES.wolf.WINDUP (server-authoritative)
local RELEASE_TIME = 5 / 30 -- AttackRelease in the Pounce clip
local IMPACT_TIME = 16 / 30 -- Impact (contact pose) in the Pounce clip

-- Confirmed hits from the server's stamps on every actor (not only Werewolves), remembered
-- briefly per attacker so a hit seen in the same frame as the Pounce start still snaps.
local HIT_MEMORY = 0.5 -- seconds
local hitTracker = HitEvents.new()
local recentHits: HitEvents.Memory = {}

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
	local skin = state.skin
	local body = skin:FindFirstChild("SS_Werewolf_Default_Body")
	local victimSkin = SkinImported.get(victim)
	local ink = Presentation.inkFrame({
		attacker = skin,
		victim = victimSkin or victim,
		inkTarget = body,
		contact = victimRoot.Position + Vector3.new(0, 0.6, 0) - direction.Unit * 0.8,
		direction = direction,
	})
	Presentation.release(ink)
	local localCharacter = game:GetService("Players").LocalPlayer.Character
	if localCharacter == attacker or localCharacter == victim then
		local camera = workspace.CurrentCamera
		if camera then
			Presentation.cameraPunch(camera, direction, false)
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
		local sinceRelease = os.clock() - (state.markerClock + WINDUP)
		return string.format("%s %.3f tp=%.3f", marker, sinceRelease, track.TimePosition)
	end,
	runThreshold = 2,
	runReference = 10.4, -- studs/s: the lope's planted-paw ground speed at 1x (measured from the clip)

	newCustom = function(_model: Model): { [string]: any }
		return { pounceStart = 0, contactDone = false }
	end,

	preStep = function(_models: { Model }, allModels: { Model })
		local observations: { HitEvents.Observation } = {}
		local alive: { [any]: boolean } = {}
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
		local start = MonsterAnimBase.num(state.model, "pwStart")
		if start > 0 and start ~= custom.pounceStart then
			custom.pounceStart = start
			state.markerClock = os.clock()
			custom.contactDone = false
			-- The authored anticipation (f0-f5) is squeezed into the 0.15 s server windup, so
			-- WindupStart fires and AttackRelease lands exactly at the end of the windup.
			local track = tracks.pounce
			track:Play(0.03, 1, RELEASE_TIME / WINDUP)
			track.TimePosition = 0
		elseif start == 0 then
			custom.pounceStart = 0
		end
		local pounceTrack = tracks.pounce
		if
			pounceTrack.IsPlaying
			and pounceTrack.TimePosition >= RELEASE_TIME
			and pounceTrack.Speed ~= 1
		then
			pounceTrack:AdjustSpeed(1)
		end
		if
			pounceTrack.IsPlaying
			and not custom.contactDone
			and pounceTrack.TimePosition >= RELEASE_TIME * 0.5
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

local WerewolfAnim = {}

WerewolfAnim.CLIPS = CLIPS
WerewolfAnim.controller = controller
WerewolfAnim.step = controller.step
WerewolfAnim.takeMarkerLog = controller.takeMarkerLog
WerewolfAnim.trackStates = controller.trackStates

return WerewolfAnim
