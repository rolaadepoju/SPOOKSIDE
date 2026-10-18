--!strict
-- The hero pumpkin's visual contract: ONE look for the Keep the Pumpkin objective wherever it
-- appears (Keep in Hub Casual and dedicated Match servers, and The First Knock tutorial).
--
-- The gameplay body is the 2.5-stud physics ball made by src/server/Objective/PumpkinSpawner. It
-- owns position, collision, queries, pickup, throw physics, scoring and the Lit Fuse state. The
-- visual only reads that state; it never touches the body's physics. This module says how:
--   - which art counts as final (only the imported hero art);
--   - the Lit Fuse looks on the same model (NORMAL, LIT, HOT, NEAR POP, then BURST), never a number
--     or a meter, never faster than MotionPolicy.MAX_PULSE_HZ, with no white flash;
--   - the burst and the respawn motion (squash, stem flick, candle flare);
--   - the visual-only pose: it tumbles in flight and rights itself on the ground, while the ball
--     underneath rolls however physics rolls it.
-- Pure (numbers and tables only), so the specs run headless. The client presenter
-- (src/client/Presentation/Objective/PumpkinPresenter) applies it every frame.
--
-- Art: tools/blender/objective/build_hero_pumpkin_v2.py → assets/objective/hero_pumpkin.json.

local MotionPolicy = require(script.Parent.Parent.UX.MotionPolicy)

local PumpkinVisual = {}

local TAU = 2 * math.pi

-- The imported hero art (ReplicatedStorage.ObjectiveArt.HeroPumpkin): a Model whose WorldPivot is
-- the ball centre, with a Body MeshPart (its SurfaceAppearance carries the groove emissive mask)
-- and an optional Stem MeshPart holding a StemBase attachment (the flick pivot).
PumpkinVisual.ART_FOLDER = "ObjectiveArt"
PumpkinVisual.ART_NAME = "HeroPumpkin"
PumpkinVisual.BODY = "Body"
PumpkinVisual.STEM = "Stem"
PumpkinVisual.STEM_BASE = "StemBase"
PumpkinVisual.VISUAL_NAME = "HeroPumpkinVisual"
PumpkinVisual.LIGHT_NAME = "FuseGlow"

-- Every visual part: anchored and moved by the presenter, invisible to physics and queries. It is
-- never welded to the body, so it can't change the body's assembly, mass, collision or queries.
PumpkinVisual.PART_PHYSICS = table.freeze({
	Anchored = true,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
	Massless = true,
})

-- World scale against the gameplay body: 1 = as modelled (2.9 studs wide, a 2.1-stud body, 2.7
-- to the top of the stem hook). Decided against the four launch monsters
-- (docs/art/objective/hero-pumpkin.md): it reads as the objective at gameplay distance, rests on
-- the ground with the ball, and clears the Witch, Ghost and Skeleton in their carry loops (the
-- Werewolf's hands grip it).
PumpkinVisual.SCALE = 1

-- While carried the visual rides this far above the body (visual only; the carry point is
-- gameplay): it opens the Witch hat's clearance from 0.18 to about 0.4 studs in her carry loop.
PumpkinVisual.CARRY_LIFT = 0.22

-- The release handoff (visual only). A throw, a burst or a forced drop starts the authoritative
-- body at its release origin, a couple of studs from the held point, so without it the visible
-- pumpkin jumps in a single frame. The presenter blends the visual from its last held position
-- onto the body over this long, then follows the body exactly. 0.08 s is five frames at 60 Hz:
-- the shortest span where the move reads as travel rather than a cut (a single frame is the pop;
-- past about 0.12 s the visual visibly trails a thrown pumpkin). Reduced Motion halves it.
PumpkinVisual.RELEASE_BLEND_SECONDS = 0.08
PumpkinVisual.RELEASE_BLEND_REDUCED_SECONDS = 0.04
-- A release farther than this from the held point is a teleport (a round reset), not a throw:
-- it takes no blend, so the visual never drags across the map.
PumpkinVisual.RELEASE_BLEND_MAX_GAP = 8

-- How far along the handoff is `elapsed` seconds after the release: 0 at the held point, 1 at the
-- body (ease-out, so a fast throw is caught up quickly). Always 1 for a non-positive duration.
function PumpkinVisual.releaseWeight(elapsed: number, reducedMotion: boolean): number
	local duration = if reducedMotion
		then PumpkinVisual.RELEASE_BLEND_REDUCED_SECONDS
		else PumpkinVisual.RELEASE_BLEND_SECONDS
	if duration <= 0 or elapsed >= duration then
		return 1
	end
	local k = math.max(elapsed, 0) / duration
	return 1 - (1 - k) * (1 - k)
end

-- Whether a release `gap` studs from the held point is blended (a throw) or snapped (a teleport).
function PumpkinVisual.releaseBlends(gap: number): boolean
	return gap <= PumpkinVisual.RELEASE_BLEND_MAX_GAP
end

-- The Body's SurfaceAppearance.Color: the painted map under the night grade and warm lamps
-- overexposed to a glowing yellow with a bloom halo (Studio, the tutorial yard, 2026-10-15); this
-- tint keeps a rich orange with readable grooves, so the Lit Fuse seams are what glows.
PumpkinVisual.BODY_TINT = table.freeze({ 152, 122, 110 })

export type Source = "hero" | "devPreview" | "temp"

-- The art a client shows: the imported hero art when it exists; in Studio, a DEV preview built
-- locally from the Blender export when a dev place registered one; otherwise the TEMP ball.
function PumpkinVisual.chooseSource(
	hasHero: boolean,
	hasDevPreview: boolean,
	isStudio: boolean
): Source
	if hasHero then
		return "hero"
	elseif hasDevPreview and isStudio then
		return "devPreview"
	end
	return "temp"
end

-- Only the imported hero art is final. The DEV preview and the TEMP ball never are.
function PumpkinVisual.isFinal(source: Source): boolean
	return source == "hero"
end

-- The body (the ball) is hidden on a client only while a real model stands in for it.
function PumpkinVisual.hidesBody(source: Source): boolean
	return source ~= "temp"
end

-- Locator -------------------------------------------------------------------------------------

-- A pumpkin-coloured outline drawn through walls, so a player who spawns in a back street behind a
-- house still knows where the pumpkin is (live Hub playtest: "Grab the pumpkin!" with only a wall
-- in view). Shown while the round is Live to players in it (no Hub CasualState, or "playing"),
-- never to the carrier: it rides on their own head.
PumpkinVisual.LOCATOR_NAME = "PumpkinLocator"
PumpkinVisual.LOCATOR_TRANSPARENCY = 0.2

function PumpkinVisual.locatorVisible(
	phase: unknown,
	casualState: unknown,
	holder: unknown,
	localUserId: number
): boolean
	if phase ~= "Live" then
		return false
	end
	if casualState ~= nil and casualState ~= "playing" then
		return false
	end
	return holder ~= localUserId
end

-- The First Knock's pumpkin lessons (no match runs there, so `locatorVisible` stays off): while a
-- lesson runs (FirstKnockLayout.pumpkinLesson) the same outline shows whenever the pumpkin is
-- loose, so a runner coming through the dash gate cannot miss it (live playtest).
function PumpkinVisual.lessonLocatorVisible(lesson: boolean, holder: unknown): boolean
	if not lesson then
		return false
	end
	return not (type(holder) == "number" and holder ~= 0)
end

-- Carrier -------------------------------------------------------------------------------------

-- While carried, the pumpkin's FuseGlow and the carrier beacon (Presentation/Effects.carrier) sit
-- right on the carrier's head. At full strength they blew the bone-white Skeleton out to a white
-- silhouette (live normal-player audit), so each monster's catalog `presentation.carrierGlow`
-- (0..1, default 1) scales both: darker monsters keep the full effect, pale ones stay readable.
PumpkinVisual.CARRIER_OUTLINE_TRANSPARENCY = 0.25 -- the beacon outline at full strength
PumpkinVisual.CARRIER_GLOW_FLOOR = 0.3 -- never weaker than this: the carrier must still read

export type CarrierLook = {
	outlineTransparency: number, -- the beacon Highlight's OutlineTransparency
	lightScale: number, -- multiplies the FuseGlow brightness while this monster carries
}

function PumpkinVisual.carrierLook(glow: number?): CarrierLook
	local strength = if type(glow) == "number" and glow == glow then glow else 1
	strength = math.clamp(strength, PumpkinVisual.CARRIER_GLOW_FLOOR, 1)
	return {
		outlineTransparency = 1 - (1 - PumpkinVisual.CARRIER_OUTLINE_TRANSPARENCY) * strength,
		lightScale = strength,
	}
end

-- Lit Fuse ------------------------------------------------------------------------------------

export type State = "normal" | "lit" | "hot" | "nearPop" | "burst"

-- The body's "fuse" attribute (KeepThePumpkinRules: 0 cold, 1 warming, 2 hot, 3 about to burst).
local BY_STAGE: { State } = { "lit", "hot", "nearPop" }

function PumpkinVisual.stateFor(fuse: unknown, bursting: boolean): State
	if bursting then
		return "burst"
	end
	if type(fuse) == "number" and fuse >= 1 then
		return BY_STAGE[math.min(math.floor(fuse), 3)]
	end
	return "normal"
end

export type RGB = { number } -- 0..255

export type Look = {
	seam: number, -- Body SurfaceAppearance.EmissiveStrength on the groove mask (calibrated in Studio:
	-- about 8 reads as faint warm seams, 20 strong, 50 bright)
	tint: RGB, -- EmissiveTint
	light: number, -- FuseGlow brightness (0 = off)
	range: number,
	lightColor: RGB,
	pulseHz: number, -- base rate; 0 = steady. The irregular pulse adds PULSE_HARMONIC x this.
	pulseDepth: number, -- how much of the seam and light the pulse takes away at its trough
	squash: number, -- vertical squash at the pulse's peak (NEAR POP), 0 = none
}

-- Amber → orange → red (art bible §5: Lit Fuse is orange → red). NORMAL is cold: no glow at all.
PumpkinVisual.LOOKS = table.freeze({
	normal = table.freeze({
		seam = 0,
		tint = { 255, 150, 56 },
		light = 0,
		range = 0,
		lightColor = { 255, 160, 80 },
		pulseHz = 0,
		pulseDepth = 0,
		squash = 0,
	}),
	lit = table.freeze({
		seam = 8,
		tint = { 255, 150, 56 },
		light = 0.9,
		range = 7,
		lightColor = { 255, 160, 80 },
		pulseHz = 0.6,
		pulseDepth = 0.15,
		squash = 0,
	}),
	hot = table.freeze({
		seam = 20,
		tint = { 255, 104, 28 },
		light = 1.8,
		range = 10,
		lightColor = { 255, 118, 44 },
		pulseHz = 1.1,
		pulseDepth = 0.25,
		squash = 0,
	}),
	nearPop = table.freeze({
		seam = 42,
		tint = { 255, 62, 18 },
		light = 2.8,
		range = 13,
		lightColor = { 255, 72, 30 },
		pulseHz = 1.8,
		pulseDepth = 0.35,
		squash = 0.06,
	}),
	burst = table.freeze({
		seam = 0,
		tint = { 255, 176, 90 },
		light = 0,
		range = 16,
		lightColor = { 255, 170, 90 },
		pulseHz = 0,
		pulseDepth = 0,
		squash = 0,
	}),
}) :: { [State]: Look }

-- The pulse is two waves (the second at the golden ratio of the first), so it never settles into
-- a metronome; its fastest component stays within MotionPolicy.MAX_PULSE_HZ.
PumpkinVisual.PULSE_HARMONIC = 1.618

export type Frame = {
	seam: number,
	light: number,
	scaleXZ: number,
	scaleY: number,
	lift: number, -- studs the visual sits above the body (the respawn drop-in)
	stemFlick: number, -- radians the stem bends back at its base
}

local function rest(): Frame
	return { seam = 0, light = 0, scaleXZ = 1, scaleY = 1, lift = 0, stemFlick = 0 }
end
PumpkinVisual.rest = rest

-- The steady Lit Fuse frame at time `t` (seconds, any clock). Reduced Flash holds the seams and
-- the light steady; Reduced Motion drops the squash.
function PumpkinVisual.frame(
	state: State,
	t: number,
	reducedFlash: boolean,
	reducedMotion: boolean
): Frame
	local look = PumpkinVisual.LOOKS[state]
	local wave = 1
	if look.pulseHz > 0 and not reducedFlash then
		local f = MotionPolicy.pulseHz(look.pulseHz, false)
		local h = MotionPolicy.pulseHz(f * PumpkinVisual.PULSE_HARMONIC, false)
		local w = 0.62 * math.sin(TAU * f * t) + 0.38 * math.sin(TAU * h * t + 1.3)
		wave = (w + 1) / 2
	end
	local keep = 1 - look.pulseDepth * (1 - wave)
	local squash = if reducedMotion then 0 else look.squash * wave
	local frame = rest()
	frame.seam = look.seam * keep
	frame.light = look.light * keep
	frame.scaleY = 1 - squash
	frame.scaleXZ = 1 + squash * 0.5
	return frame
end

-- Burst and respawn motion -------------------------------------------------------------------

local function ease(a: number, b: number, t: number): number
	local k = math.clamp(t, 0, 1)
	k = k * k * (3 - 2 * k)
	return a + (b - a) * k
end

-- BURST (Ink Snap language, no explosion): the pumpkin clenches, snaps out past its size and
-- settles; the seams flare warm then go out (the fuse is spent); a warm light flares and fades.
-- No white, no strobe, no particles.
PumpkinVisual.BURST_SECONDS = 0.6
PumpkinVisual.BURST_LIGHT = 5
PumpkinVisual.BURST_SEAM = 60

function PumpkinVisual.burstFrame(
	elapsed: number,
	reducedFlash: boolean,
	reducedMotion: boolean
): Frame
	local frame = rest()
	local t = elapsed
	if not reducedMotion then
		if t < 0.07 then
			frame.scaleY = ease(1, 0.72, t / 0.07)
			frame.scaleXZ = ease(1, 1.16, t / 0.07)
		elseif t < 0.2 then
			frame.scaleY = ease(0.72, 1.18, (t - 0.07) / 0.13)
			frame.scaleXZ = ease(1.16, 0.9, (t - 0.07) / 0.13)
		else
			frame.scaleY = ease(1.18, 1, (t - 0.2) / 0.4)
			frame.scaleXZ = ease(0.9, 1, (t - 0.2) / 0.4)
		end
	end
	local peak = if reducedFlash then 0.4 else 1
	local fade = 1 - math.clamp((t - 0.07) / (PumpkinVisual.BURST_SECONDS - 0.07), 0, 1)
	local rise = math.clamp(t / 0.07, 0, 1)
	frame.light = PumpkinVisual.BURST_LIGHT * peak * math.min(rise, fade)
	frame.seam = PumpkinVisual.BURST_SEAM * peak * math.min(rise, fade)
	return frame
end

-- RESPAWN (the pumpkin comes home, or first appears after a reset): it settles in from a little
-- above with a squash on landing, its stem curl flicks back and springs, and a candle flare warms
-- it. Never a pop from nothing. Reduced Motion keeps only a short warm flare.
PumpkinVisual.SPAWN_SECONDS = 0.6
PumpkinVisual.SPAWN_LIGHT = 1.6

function PumpkinVisual.spawnFrame(
	elapsed: number,
	reducedFlash: boolean,
	reducedMotion: boolean
): Frame
	local frame = rest()
	local t = elapsed
	if not reducedMotion then
		if t < 0.16 then
			frame.lift = ease(0.7, 0, t / 0.16)
			frame.scaleY = ease(1.06, 1, t / 0.16)
			frame.scaleXZ = ease(0.96, 1, t / 0.16)
		elseif t < 0.26 then
			frame.scaleY = ease(1, 0.86, (t - 0.16) / 0.1)
			frame.scaleXZ = ease(1, 1.08, (t - 0.16) / 0.1)
		else
			frame.scaleY = ease(0.86, 1, (t - 0.26) / 0.34)
			frame.scaleXZ = ease(1.08, 1, (t - 0.26) / 0.34)
		end
		-- The curl flicks back as it lands, then springs past and settles.
		local s = math.max(0, t - 0.16)
		frame.stemFlick = math.rad(24)
			* math.exp(-s * 7)
			* math.cos(s * 22)
			* math.clamp(t / 0.16, 0, 1)
			* math.clamp(1 - t / PumpkinVisual.SPAWN_SECONDS, 0, 1)
	end
	local peak = if reducedFlash then 0.5 else 1
	frame.light = PumpkinVisual.SPAWN_LIGHT
		* peak
		* math.clamp(1 - t / PumpkinVisual.SPAWN_SECONDS, 0, 1)
	return frame
end

-- Visual-only pose ---------------------------------------------------------------------------

export type Pose = {
	yaw: number, -- the pumpkin's own facing (kept from the carrier's when it was released)
	heading: number, -- the travel direction the tumble rolls along
	spin: number, -- radians rolled forward along the heading
	spinRate: number,
	wobble: number, -- the landing wobble (radians)
	wobbleRate: number,
	airborne: boolean,
	settling: boolean, -- righting itself toward `target` (latched, so an overshoot can't move it)
	target: number,
}

export type PoseInput = {
	held: boolean,
	grounded: boolean,
	vx: number,
	vz: number,
	heldYaw: number, -- the body's yaw while held (the carrier's facing)
}

PumpkinVisual.SPIN_PER_SPEED = 0.42 -- rad/s of tumble per stud/s of horizontal speed in flight
PumpkinVisual.MAX_SPIN = 14
PumpkinVisual.ROLL_SPEED = 5 -- on the ground above this it keeps rolling (studs/s)
PumpkinVisual.ROLL_RADIUS = 1.2

function PumpkinVisual.newPose(yaw: number?): Pose
	return {
		yaw = yaw or 0,
		heading = yaw or 0,
		spin = 0,
		spinRate = 0,
		wobble = 0,
		wobbleRate = 0,
		airborne = false,
		settling = false,
		target = 0,
	}
end

-- Advances the pose by `dt`. Held: it is the carrier's (no tumble). In flight: it tumbles forward
-- at a rate set by the release speed. On the ground: it rolls while it's fast, then rights itself
-- (to the next upright ahead) with a small landing wobble. The ball's own rotation is ignored.
function PumpkinVisual.stepPose(pose: Pose, input: PoseInput, dt: number): Pose
	if input.held then
		pose.yaw = input.heldYaw
		pose.heading = input.heldYaw
		pose.spin, pose.spinRate = 0, 0
		pose.wobble, pose.wobbleRate = 0, 0
		pose.airborne = false
		pose.settling = false
		return pose
	end
	local speed = math.sqrt(input.vx * input.vx + input.vz * input.vz)
	if speed > 0.5 and (not input.grounded or speed > PumpkinVisual.ROLL_SPEED) then
		pose.heading = math.atan2(-input.vx, -input.vz)
	end
	if not input.grounded then
		if not pose.airborne then
			pose.spinRate = math.min(speed * PumpkinVisual.SPIN_PER_SPEED, PumpkinVisual.MAX_SPIN)
			pose.airborne = true
		end
		pose.settling = false
		pose.spin += pose.spinRate * dt
		return pose
	end
	if pose.airborne then
		-- Landing: a wobble kick that grows with the tumble it carried.
		pose.wobbleRate += 3.5 * math.min(1, pose.spinRate / PumpkinVisual.MAX_SPIN + 0.25)
		pose.airborne = false
	end
	if speed > PumpkinVisual.ROLL_SPEED then
		pose.spinRate = speed / PumpkinVisual.ROLL_RADIUS
		pose.spin += pose.spinRate * dt
		pose.settling = false
	else
		-- Right itself: a damped spring to the next upright ahead of the roll.
		if not pose.settling then
			local turns = pose.spin / TAU
			pose.target = (
				if pose.spinRate > 0.5 then math.ceil(turns) else math.floor(turns + 0.5)
			) * TAU
			pose.settling = true
		end
		local accel = -(pose.spin - pose.target) * 60 - pose.spinRate * 11
		pose.spinRate += accel * dt
		pose.spin += pose.spinRate * dt
	end
	local wobbleAccel = -pose.wobble * 90 - pose.wobbleRate * 7
	pose.wobbleRate += wobbleAccel * dt
	pose.wobble += pose.wobbleRate * dt
	return pose
end

-- True once a loose pumpkin has come to rest upright (used by specs and the presenter's sleep).
function PumpkinVisual.isUpright(pose: Pose): boolean
	local off = math.abs(pose.spin - math.floor(pose.spin / TAU + 0.5) * TAU)
	return off < 0.02 and math.abs(pose.spinRate) < 0.05 and math.abs(pose.wobble) < 0.01
end

return table.freeze(PumpkinVisual)
