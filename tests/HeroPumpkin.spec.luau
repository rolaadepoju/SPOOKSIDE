--!strict
-- The hero pumpkin's visual contract (Shared/Pumpkin/PumpkinVisual): one look for Keep and The
-- First Knock, driven only by the body's replicated Lit Fuse state, with a gameplay body the visual
-- never touches. The presenter's engine side (following the body, hiding the TEMP ball, carry
-- poses with the four monsters) is verified in Studio; the source-level ownership rules (one
-- presenter, no server-side visual) are in tools/tests/ui-static-checks.mjs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local LitFuse = require(Shared.Pumpkin.LitFuse)
local MotionPolicy = require(Shared.UX.MotionPolicy)
local PumpkinVisual = require(Shared.Pumpkin.PumpkinVisual)

local STATES: { PumpkinVisual.State } = { "normal", "lit", "hot", "nearPop", "burst" }

-- Runs a pose for `seconds` at 60 Hz with a fixed input.
local function run(pose: PumpkinVisual.Pose, input: PumpkinVisual.PoseInput, seconds: number)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		PumpkinVisual.stepPose(pose, input, 1 / 60)
	end
	return pose
end

local function loose(grounded: boolean, vx: number, vz: number): PumpkinVisual.PoseInput
	return { held = false, grounded = grounded, vx = vx, vz = vz, heldYaw = 0 }
end

return {
	["only the imported hero art is final; the TEMP ball and the DEV preview never are"] = function()
		Expect.truthy(PumpkinVisual.isFinal("hero"))
		Expect.falsy(PumpkinVisual.isFinal("temp"), "the orange ball is a placeholder")
		Expect.falsy(
			PumpkinVisual.isFinal("devPreview"),
			"a local Studio preview is not shipped art"
		)
	end,

	["the locator shows the pumpkin through walls only to players in a Live round, never its carrier"] = function()
		Expect.truthy(PumpkinVisual.locatorVisible("Live", nil, 0, 7), "loose, Beginner/Match")
		Expect.truthy(
			PumpkinVisual.locatorVisible("Live", "playing", 9, 7),
			"someone else holds it"
		)
		Expect.falsy(PumpkinVisual.locatorVisible("Live", nil, 7, 7), "the carrier wears it")
		Expect.falsy(PumpkinVisual.locatorVisible("Countdown", nil, 0, 7), "only while Live")
		Expect.falsy(PumpkinVisual.locatorVisible(nil, nil, 0, 7), "no match: The First Knock")
		Expect.falsy(PumpkinVisual.locatorVisible("Live", "social", 0, 7), "Hub plaza player")
		Expect.falsy(PumpkinVisual.locatorVisible("Live", "postmatch", 0, 7))
	end,

	["The First Knock's pumpkin lessons outline the loose pumpkin"] = function()
		Expect.truthy(PumpkinVisual.lessonLocatorVisible(true, 0), "loose at its home")
		Expect.truthy(PumpkinVisual.lessonLocatorVisible(true, nil), "no holder attribute yet")
		Expect.falsy(PumpkinVisual.lessonLocatorVisible(true, 7), "held: it rides on the carrier")
		Expect.falsy(PumpkinVisual.lessonLocatorVisible(false, 0), "outside the lessons")
	end,

	["the carrier glow is full by default and softened, never removed, on a pale monster"] = function()
		local full = PumpkinVisual.carrierLook(nil)
		Expect.equal(full.lightScale, 1)
		Expect.equal(full.outlineTransparency, PumpkinVisual.CARRIER_OUTLINE_TRANSPARENCY)
		local skeleton = MonsterCatalog.get("skeleton")
		assert(skeleton, "the Skeleton is in the catalog")
		local glow = skeleton.presentation.carrierGlow
		assert(glow, "the bone-white Skeleton declares a carrier glow")
		local pale = PumpkinVisual.carrierLook(glow)
		Expect.truthy(pale.lightScale < 1, "less light on the Skeleton's head")
		Expect.truthy(pale.outlineTransparency > full.outlineTransparency, "a softer beacon")
		Expect.truthy(pale.outlineTransparency < 1, "the carrier still reads")
		for _, id in { "werewolf", "witch" } do
			local def = MonsterCatalog.get(id)
			assert(def, id)
			Expect.equal(PumpkinVisual.carrierLook(def.presentation.carrierGlow).lightScale, 1, id)
		end
		Expect.equal(
			PumpkinVisual.carrierLook(0).lightScale,
			PumpkinVisual.CARRIER_GLOW_FLOOR,
			"clamped to the floor"
		)
		Expect.equal(PumpkinVisual.carrierLook(0 / 0).lightScale, 1, "NaN is the default")
	end,

	["missing hero art falls back to the TEMP ball, which stays visible"] = function()
		Expect.equal(PumpkinVisual.chooseSource(false, false, false), "temp")
		Expect.equal(PumpkinVisual.chooseSource(false, false, true), "temp")
		Expect.falsy(PumpkinVisual.hidesBody("temp"), "the body is the only thing left to see")
		-- A DEV preview is Studio only; a live server without the art shows the placeholder.
		Expect.equal(PumpkinVisual.chooseSource(false, true, true), "devPreview")
		Expect.equal(PumpkinVisual.chooseSource(false, true, false), "temp")
		-- The imported art always wins and hides the ball.
		Expect.equal(PumpkinVisual.chooseSource(true, true, true), "hero")
		Expect.equal(PumpkinVisual.chooseSource(true, false, false), "hero")
		Expect.truthy(PumpkinVisual.hidesBody("hero"))
	end,

	["the visual is cosmetic: anchored, no collision, no queries, no touches, no mass"] = function()
		local physics = PumpkinVisual.PART_PHYSICS
		Expect.equal(physics.Anchored, true, "never welded into the body's assembly")
		Expect.equal(physics.CanCollide, false)
		Expect.equal(physics.CanQuery, false, "grab range and camera rays ignore it")
		Expect.equal(physics.CanTouch, false)
		Expect.equal(physics.Massless, true)
		Expect.equal(PumpkinVisual.SCALE, 1, "the agreed world scale (the body stays 2.5 studs)")
	end,

	["the Lit Fuse stage drives the state, and a burst overrides it"] = function()
		Expect.equal(
			PumpkinVisual.stateFor(nil, false),
			"normal",
			"a body with no fuse attribute yet"
		)
		Expect.equal(PumpkinVisual.stateFor(0, false), "normal")
		Expect.equal(PumpkinVisual.stateFor(1, false), "lit")
		Expect.equal(PumpkinVisual.stateFor(2, false), "hot")
		Expect.equal(PumpkinVisual.stateFor(3, false), "nearPop")
		Expect.equal(PumpkinVisual.stateFor(7, false), "nearPop", "never past NEAR POP")
		Expect.equal(PumpkinVisual.stateFor("3", false), "normal", "only a number is a stage")
		Expect.equal(PumpkinVisual.stateFor(3, true), "burst")
		-- Every stage the rules can publish has a look (LitFuse.stage over the whole fuse).
		for fraction = 0, 1, 0.05 do
			local stage = LitFuse.stage(fraction)
			Expect.truthy(PumpkinVisual.LOOKS[PumpkinVisual.stateFor(stage, false)] ~= nil)
		end
		Expect.equal(PumpkinVisual.stateFor(LitFuse.stage(0), false), "normal")
		Expect.equal(PumpkinVisual.stateFor(LitFuse.stage(0.999), false), "nearPop")
		Expect.truthy(KeepThePumpkin.FUSE_TIME > 0)
	end,

	["the heat builds on the same model: seams and light rise, NORMAL is cold"] = function()
		local looks = PumpkinVisual.LOOKS
		Expect.equal(looks.normal.seam, 0, "nothing glows when nobody is heating it")
		Expect.equal(looks.normal.light, 0)
		Expect.truthy(looks.lit.seam > 0 and looks.lit.seam < looks.hot.seam)
		Expect.truthy(looks.hot.seam < looks.nearPop.seam)
		Expect.truthy(looks.lit.light < looks.hot.light and looks.hot.light < looks.nearPop.light)
		-- Orange → red (art bible §5): the tint loses green as the heat rises.
		Expect.truthy(
			looks.lit.tint[2] > looks.hot.tint[2] and looks.hot.tint[2] > looks.nearPop.tint[2]
		)
		-- Only NEAR POP squashes, and only slightly.
		Expect.equal(looks.lit.squash, 0)
		Expect.equal(looks.hot.squash, 0)
		Expect.truthy(looks.nearPop.squash > 0 and looks.nearPop.squash <= 0.08)
	end,

	["no pulse is faster than the world cap, and Reduced Flash holds it steady"] = function()
		for _, state in STATES do
			local look = PumpkinVisual.LOOKS[state]
			Expect.truthy(
				look.pulseHz * PumpkinVisual.PULSE_HARMONIC <= MotionPolicy.MAX_PULSE_HZ + 1e-6,
				state .. " pulse (with its harmonic) within " .. MotionPolicy.MAX_PULSE_HZ .. " Hz"
			)
		end
		-- Reduced Flash: the same frame at every instant (no pulse), at the look's full value.
		local a = PumpkinVisual.frame("nearPop", 0.1, true, false)
		local b = PumpkinVisual.frame("nearPop", 0.37, true, false)
		Expect.near(a.seam, PumpkinVisual.LOOKS.nearPop.seam, 1e-6)
		Expect.near(a.seam, b.seam, 1e-6)
		Expect.near(a.light, b.light, 1e-6)
		-- Without it, NEAR POP pulses irregularly within its depth.
		local low, high = math.huge, -math.huge
		for i = 0, 300 do
			local f = PumpkinVisual.frame("nearPop", i / 60, false, false)
			low, high = math.min(low, f.seam), math.max(high, f.seam)
		end
		local look = PumpkinVisual.LOOKS.nearPop
		Expect.truthy(high - low > 0.1, "it pulses")
		Expect.truthy(low >= look.seam * (1 - look.pulseDepth) - 1e-6, "within its depth")
		-- Reduced Motion drops the squash.
		Expect.equal(PumpkinVisual.frame("nearPop", 0.2, false, true).scaleY, 1)
	end,

	["the burst snaps, flares warm and returns to rest; no white flash"] = function()
		local mid = PumpkinVisual.burstFrame(0.07, false, false)
		Expect.truthy(mid.scaleY < 0.8, "it clenches")
		local snap = PumpkinVisual.burstFrame(0.2, false, false)
		Expect.truthy(snap.scaleY > 1.1, "it snaps out")
		Expect.truthy(mid.light > 0 and mid.light <= PumpkinVisual.BURST_LIGHT)
		local done = PumpkinVisual.burstFrame(PumpkinVisual.BURST_SECONDS, false, false)
		Expect.near(done.scaleY, 1, 1e-6)
		Expect.near(done.scaleXZ, 1, 1e-6)
		Expect.near(done.light, 0, 1e-6)
		Expect.near(done.seam, 0, 1e-6, "the fuse is spent")
		-- The flare is warm, never white.
		local c = PumpkinVisual.LOOKS.burst.lightColor
		Expect.truthy(c[3] < 160, "warm, not white")
		-- Reduced Motion: no squash; Reduced Flash: a softer flare.
		Expect.equal(PumpkinVisual.burstFrame(0.07, false, true).scaleY, 1)
		Expect.truthy(
			PumpkinVisual.burstFrame(0.07, true, false).light
				< PumpkinVisual.burstFrame(0.07, false, false).light
		)
	end,

	["a reset returns the presentation to normal with a respawn beat, never a pop"] = function()
		-- After the burst the server publishes stage 0: back to NORMAL.
		Expect.equal(PumpkinVisual.stateFor(0, false), "normal")
		local start = PumpkinVisual.spawnFrame(0, false, false)
		Expect.truthy(start.lift > 0, "it settles in from above, not out of nothing")
		Expect.truthy(start.light > 0, "a candle flare")
		local landing = PumpkinVisual.spawnFrame(0.2, false, false)
		Expect.truthy(math.abs(landing.stemFlick) > 0.05, "the stem curl flicks")
		local done = PumpkinVisual.spawnFrame(PumpkinVisual.SPAWN_SECONDS, false, false)
		Expect.near(done.lift, 0, 1e-6)
		Expect.near(done.scaleY, 1, 1e-6)
		Expect.near(done.scaleXZ, 1, 1e-6)
		Expect.near(done.light, 0, 1e-6)
		Expect.near(done.stemFlick, 0, 0.01)
		-- Reduced Motion keeps only the flare.
		local reduced = PumpkinVisual.spawnFrame(0.1, false, true)
		Expect.equal(reduced.lift, 0)
		Expect.equal(reduced.stemFlick, 0)
		Expect.truthy(reduced.light > 0)
		-- And the pose starts upright.
		Expect.truthy(PumpkinVisual.isUpright(PumpkinVisual.newPose(1.2)))
	end,

	["held, the visual takes the carrier's facing and never tumbles"] = function()
		local pose = PumpkinVisual.newPose(0)
		pose.spin, pose.spinRate, pose.wobble = 2, 5, 0.3
		PumpkinVisual.stepPose(
			pose,
			{ held = true, grounded = false, vx = 20, vz = 0, heldYaw = 1.1 },
			1 / 60
		)
		Expect.equal(pose.yaw, 1.1)
		Expect.equal(pose.spin, 0)
		Expect.equal(pose.wobble, 0)
	end,

	["thrown, it tumbles harder the harder it was thrown, then rights itself on the ground"] = function()
		local quick = run(PumpkinVisual.newPose(0), loose(false, 0, -12), 0.5)
		local heavy = run(PumpkinVisual.newPose(0), loose(false, 0, -40), 0.5)
		Expect.truthy(heavy.spin > quick.spin, "a heavy throw spins more")
		Expect.truthy(heavy.spinRate <= PumpkinVisual.MAX_SPIN)
		-- It lands and slows: it settles upright (stem up), ahead of its roll, with a wobble.
		local landed = run(heavy, loose(true, 0, -2), 0.05)
		Expect.truthy(
			math.abs(landed.wobbleRate) > 0 or math.abs(landed.wobble) > 0,
			"a landing wobble"
		)
		local settled = run(landed, loose(true, 0, 0), 3)
		Expect.truthy(PumpkinVisual.isUpright(settled), "upright again")
		-- Rolling fast along the ground it keeps rolling (no settling mid-roll).
		local rolling = run(PumpkinVisual.newPose(0), loose(true, 0, -12), 0.5)
		Expect.truthy(rolling.spin > 1, "rolls along the ground")
		-- It rolls along the way it travels.
		Expect.near(rolling.heading, math.atan2(0, 12), 1e-6)
	end,

	["a forced drop or a gentle release falls upright without a pop"] = function()
		-- A drop (no horizontal speed) doesn't tumble; it lands and stays upright.
		local pose = run(PumpkinVisual.newPose(0.4), loose(false, 0, 0), 0.6)
		Expect.near(pose.spin, 0, 1e-6)
		pose = run(pose, loose(true, 0, 0), 2)
		Expect.truthy(PumpkinVisual.isUpright(pose))
		Expect.near(pose.yaw, 0.4, 1e-6, "it keeps its facing")
	end,

	["the release handoff eases from the held point onto the body, and always lands"] = function()
		for _, reduced in { false, true } do
			local duration = if reduced
				then PumpkinVisual.RELEASE_BLEND_REDUCED_SECONDS
				else PumpkinVisual.RELEASE_BLEND_SECONDS
			Expect.near(PumpkinVisual.releaseWeight(0, reduced), 0, 1e-9)
			Expect.near(PumpkinVisual.releaseWeight(duration, reduced), 1, 1e-9)
			Expect.equal(PumpkinVisual.releaseWeight(duration * 4, reduced), 1)
			local last = -1
			for step = 0, 20 do
				local w = PumpkinVisual.releaseWeight(duration * step / 20, reduced)
				Expect.truthy(w >= last and w >= 0 and w <= 1, "monotonic in [0, 1]")
				last = w
			end
		end
		-- The pop is hidden, not slowed: within the 0.06 to 0.12 s window, and shorter when reduced.
		Expect.truthy(PumpkinVisual.RELEASE_BLEND_SECONDS >= 0.06)
		Expect.truthy(PumpkinVisual.RELEASE_BLEND_SECONDS <= 0.12)
		Expect.truthy(
			PumpkinVisual.RELEASE_BLEND_REDUCED_SECONDS < PumpkinVisual.RELEASE_BLEND_SECONDS
		)
		-- The first frame after a release is no longer the whole jump (60 Hz).
		Expect.truthy(PumpkinVisual.releaseWeight(1 / 60, false) < 0.5)
		-- A throw's 2.3-stud jump blends; a teleport does not.
		Expect.truthy(PumpkinVisual.releaseBlends(2.3))
		Expect.truthy(not PumpkinVisual.releaseBlends(60))
	end,
}
