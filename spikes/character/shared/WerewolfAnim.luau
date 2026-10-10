--!strict
-- Character-framework spike: Werewolf presentation-layer animation controller (each client).
-- Throwaway.
--
-- Plays the uploaded Werewolf clips (RolaWorks, dev only) on the imported skin's own
-- AnimationController, started only from replicated, authoritative gameplay state:
--   * locomotion from the gameplay root's velocity (idle / run, run speed-matched);
--   * carry while the pumpkin's "holder" attribute is this actor (upper-body clip over locomotion);
--   * Pounce when "pwStart" turns on (the clip's AttackRelease is aligned to the end of the
--     0.15 s server windup);
--   * nothing while ragdolled ("ragEnd" > 0): tracks fade out and the bones follow physics; on
--     recovery the driver blends back and locomotion fades in.
-- Gameplay never waits on these tracks or their markers; markers are logged for the harness.

local Presentation = require(script.Parent.Presentation)
local SkinImported = require(script.Parent.SkinImported)

local WerewolfAnim = {}

local CLIPS = {
	idle = "rbxassetid://107371389190778",
	run = "rbxassetid://101984463401076", -- v2 bounding lope (v1 83975290573336 superseded)
	carry = "rbxassetid://118676114644979", -- v2 upper body only (v1 103457365753590 superseded)
	pounce = "rbxassetid://133996030685822",
}
WerewolfAnim.CLIPS = CLIPS

local WINDUP = 0.15 -- SimConfig.ABILITIES.wolf.WINDUP (server-authoritative)
local RELEASE_TIME = 5 / 30 -- AttackRelease in the Pounce clip
local IMPACT_TIME = 16 / 30 -- Impact (contact pose) in the Pounce clip
local CONTACT_RANGE = 14 -- studs: Pounce flies 75 studs/s, so the victim is often behind us when the knock replicates
local RUN_THRESHOLD = 2 -- studs/s
local RUN_REFERENCE = 10.4 -- studs/s: the lope's planted-paw ground speed at 1x (measured from the clip)
local POUNCE_MARKERS =
	{ "WindupStart", "AttackRelease", "TrailOn", "Impact", "CameraImpulse", "TrailOff", "Recovery" }

type State = {
	skin: Model,
	tracks: { [string]: AnimationTrack },
	pounceStart: number,
	pounceAt: number,
	ragdolled: boolean,
	markerLog: { string },
	contactDone: boolean,
	carrierCleanup: (() -> ())?,
}

-- Ragdoll state per actor, to see a victim's authoritative knock land this frame.
local wasRagdolled: { [Model]: boolean } = {}

local states: { [Model]: State } = {}

local function pumpkin(): BasePart?
	for _, part in game:GetService("CollectionService"):GetTagged("SpikeObjective") do
		if part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function pumpkinHolder(): number
	local part = pumpkin()
	local holder = part and part:GetAttribute("holder")
	return if typeof(holder) == "number" then holder else 0
end

local function attach(model: Model, skin: Model): State?
	local controller = skin:FindFirstChildOfClass("AnimationController")
	if not controller then
		return nil
	end
	local animator = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = controller
	local state: State = {
		skin = skin,
		tracks = {},
		pounceStart = 0,
		pounceAt = 0,
		ragdolled = false,
		markerLog = {},
		contactDone = false,
		carrierCleanup = nil,
	}
	for name, id in CLIPS do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = animator:LoadAnimation(animation)
		state.tracks[name] = track
	end
	local pounce = state.tracks.pounce
	for _, marker in POUNCE_MARKERS do
		pounce:GetMarkerReachedSignal(marker):Connect(function()
			-- seconds after the authoritative release (end of windup), and the track time
			local sinceRelease = os.clock() - (state.pounceAt + WINDUP)
			table.insert(
				state.markerLog,
				string.format("%s %.3f tp=%.3f", marker, sinceRelease, pounce.TimePosition)
			)
		end)
	end
	SkinImported.setPresentation(model, true)
	return state
end

local function play(track: AnimationTrack, fade: number, weight: number?)
	if not track.IsPlaying then
		track:Play(fade, weight or 1)
	end
end

local function stop(track: AnimationTrack, fade: number)
	if track.IsPlaying then
		track:Stop(fade)
	end
end

local function ragdolledNow(model: Model): boolean
	local ragEnd = model:GetAttribute("ragEnd")
	return typeof(ragEnd) == "number" and ragEnd > 0
end

-- INK SNAP on the authoritative hit: the attacker's clip jumps to its contact pose so the pose,
-- the Impact marker and the ink frame all land on the real contact.
local function contact(attacker: Model, victim: Model, state: State)
	state.contactDone = true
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

-- Per frame on each client, for every actor model that carries an imported Werewolf skin.
function WerewolfAnim.step(models: { Model })
	local newlyKnocked: { Model } = {}
	for _, model in models do
		local now = ragdolledNow(model)
		if now and not wasRagdolled[model] then
			table.insert(newlyKnocked, model)
		end
		wasRagdolled[model] = now
	end
	for _, model in models do
		local skin = SkinImported.get(model)
		local state = states[model]
		if not skin then
			states[model] = nil
			continue
		end
		if not state or state.skin ~= skin then
			local attached = attach(model, skin)
			if not attached then
				continue
			end
			states[model] = attached
			state = attached
		end
		local s = state :: State
		local tracks = s.tracks
		local ragEnd = model:GetAttribute("ragEnd")
		local ragdolled = typeof(ragEnd) == "number" and ragEnd > 0
		if ragdolled then
			for _, track in tracks do
				stop(track, 0.08)
			end
			if s.carrierCleanup then
				(s.carrierCleanup :: () -> ())()
				s.carrierCleanup = nil
			end
			s.ragdolled = true
			continue
		end
		local recovering = s.ragdolled
		s.ragdolled = false
		local fade = if recovering then 0.25 else 0.15

		-- Pounce: authoritative start
		local pwStart = model:GetAttribute("pwStart")
		local start = if typeof(pwStart) == "number" then pwStart else 0
		if start > 0 and start ~= s.pounceStart then
			s.pounceStart = start
			s.pounceAt = os.clock()
			s.contactDone = false
			-- The authored anticipation (f0-f5) is squeezed into the 0.15 s server windup, so
			-- WindupStart fires and AttackRelease lands exactly at the end of the windup.
			local track = tracks.pounce
			track:Play(0.03, 1, RELEASE_TIME / WINDUP)
			track.TimePosition = 0
		elseif start == 0 then
			s.pounceStart = 0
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
			and not s.contactDone
			and pounceTrack.TimePosition >= RELEASE_TIME * 0.5
		then
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			for _, victim in newlyKnocked do
				local victimRoot = victim:FindFirstChild("HumanoidRootPart") :: BasePart?
				if
					victim ~= model
					and root
					and victimRoot
					and (victimRoot.Position - root.Position).Magnitude <= CONTACT_RANGE
				then
					contact(model, victim, s)
					break
				end
			end
		end

		-- Locomotion
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		if tracks.pounce.IsPlaying then
			stop(tracks.idle, 0.05)
			stop(tracks.run, 0.05)
		elseif speed > RUN_THRESHOLD then
			stop(tracks.idle, fade)
			play(tracks.run, fade)
			tracks.run:AdjustSpeed(math.clamp(speed / RUN_REFERENCE, 0.7, 1.7))
		else
			stop(tracks.run, fade)
			play(tracks.idle, fade)
		end

		-- Carry (upper body over locomotion)
		local aid = model:GetAttribute("aid")
		local carrying = typeof(aid) == "number" and aid ~= 0 and pumpkinHolder() == aid
		if carrying and not tracks.pounce.IsPlaying then
			play(tracks.carry, fade)
		else
			stop(tracks.carry, fade)
		end
		-- Carrier beacon + curl tether follow the authoritative holder, not the animation.
		local part = pumpkin()
		if carrying and part and not s.carrierCleanup then
			s.carrierCleanup = Presentation.carrier(s.skin, part, nil, model)
		elseif not carrying and s.carrierCleanup then
			(s.carrierCleanup :: () -> ())()
			s.carrierCleanup = nil
		end
	end
end

-- Harness: the marker log for one model (and clears it).
function WerewolfAnim.takeMarkerLog(model: Model): { string }
	local state = states[model]
	if not state then
		return {}
	end
	local log = state.markerLog
	state.markerLog = {}
	return log
end

function WerewolfAnim.trackStates(model: Model): { [string]: string }
	local state = states[model]
	local out = {}
	if state then
		for name, track in state.tracks do
			out[name] = string.format(
				"%s w=%.2f t=%.2f/%.2f",
				if track.IsPlaying then "on" else "off",
				track.WeightCurrent,
				track.TimePosition,
				track.Length
			)
		end
	end
	return out
end

return WerewolfAnim
