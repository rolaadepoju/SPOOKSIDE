--!strict
-- The Hub first-visit pointer after graduation (Onboarding/HubPointer, UX/HubPointerView,
-- query.hub arrival.hubPointer, hub.pointerSeen, profile migration 8): who is offered it, that it
-- is recorded once and never again, that already-graduated players are never shown it, the
-- sequence (next, skip, finish), when the card may be on screen and where it stands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local HubPointer = require(Shared.Onboarding.HubPointer)
local HubPointerView = require(Shared.UX.HubPointerView)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local UiLayout = require(Shared.UX.UiLayout)

local function facts(overrides: { [string]: any }?): HubPointer.Facts
	local f: any = { role = "Hub", graduated = true, readOnly = false, seenVersion = 0 }
	for key, value in overrides or {} do
		f[key] = value
	end
	return f
end

local function level(profile: any, value: number, graduated: boolean)
	profile.Progression.Level = value
	profile.Beginner.Graduated = graduated
end

-- A profile as schema version 7 stored it (no HubPointerVersionSeen).
local function storedV7(graduated: boolean, lvl: number): any
	local p: any = ProfileSchema.default()
	p.Version = 7
	p.Onboarding.HubPointerVersionSeen = nil
	p.Beginner =
		{ Graduated = graduated, GraduatedAt = if graduated then 50 else 0, MatchesPlayed = 4 }
	p.Progression.Level = lvl
	return p
end

local function canvas(w: number, h: number, touch: boolean): UiLayout.Canvas
	return {
		w = w,
		h = h,
		s = 1,
		touch = touch,
		tv = false,
		originX = 0,
		originY = 0,
		deviceW = w,
		deviceH = h,
	}
end

return {
	["eligibility: a graduated, writable Hub player who has not seen it"] = function()
		Expect.truthy(HubPointer.eligible(facts()))
		Expect.falsy(HubPointer.eligible(facts({ graduated = false })), "graduation not done yet")
		Expect.falsy(HubPointer.eligible(facts({ role = "Beginner" })), "never in the Yard")
		Expect.falsy(HubPointer.eligible(facts({ role = "Match" })), "never on a Match server")
		Expect.falsy(HubPointer.eligible(facts({ readOnly = true })), "could not be saved")
		Expect.falsy(HubPointer.eligible(facts({ seenVersion = HubPointer.CURRENT_VERSION })))
		Expect.falsy(HubPointer.eligible(facts({ seenVersion = HubPointer.CURRENT_VERSION + 3 })))
	end,

	["markSeen records the revision once and never twice"] = function()
		local profile = ProfileSchema.default()
		profile.Beginner.Graduated = true
		Expect.truthy(HubPointer.offer(profile, "Hub", false).show)
		Expect.truthy(HubPointer.markSeen(profile), "first call writes")
		Expect.equal(profile.Onboarding.HubPointerVersionSeen, HubPointer.CURRENT_VERSION)
		Expect.falsy(HubPointer.markSeen(profile), "second call writes nothing")
		Expect.falsy(HubPointer.offer(profile, "Hub", false).show, "not offered again")
		-- A later revision never lowers a higher saved value.
		profile.Onboarding.HubPointerVersionSeen = 9
		Expect.falsy(HubPointer.markSeen(profile))
		Expect.equal(profile.Onboarding.HubPointerVersionSeen, 9)
	end,

	["a new profile starts unseen; the default is a plain number"] = function()
		local profile = ProfileSchema.default()
		Expect.equal(profile.Onboarding.HubPointerVersionSeen, 0)
		Expect.equal(profile.Version, ProfileSchema.VERSION)
		Expect.equal(ProfileSchema.VERSION, ProfileMigrations.COUNT)
	end,

	["migration 8: already graduated players are marked seen, the rest start unseen"] = function()
		local graduated = ProfileMigrations.load(storedV7(true, 9))
		Expect.equal(graduated.migratedFrom, 7)
		Expect.equal(graduated.profile.Version, ProfileSchema.VERSION)
		Expect.equal(graduated.profile.Onboarding.HubPointerVersionSeen, 1)
		Expect.falsy(HubPointer.offer(graduated.profile, "Hub", false).show, "never shown")

		local beginner = ProfileMigrations.load(storedV7(false, 2))
		Expect.equal(beginner.profile.Onboarding.HubPointerVersionSeen, 0)

		-- Level 5 with the graduation sequence still pending: sees the welcome, then the pointer.
		local pending = ProfileMigrations.load(storedV7(false, 5))
		Expect.equal(pending.profile.Onboarding.HubPointerVersionSeen, 0)
		Expect.falsy(HubPointer.offer(pending.profile, "Hub", false).show, "not before the welcome")
		pending.profile.Beginner.Graduated = true
		Expect.truthy(HubPointer.offer(pending.profile, "Hub", false).show, "after the welcome")
		Expect.deepEqual(ProfileMigrations.shapeProblems(pending.profile), {})
	end,

	["migration 8 is idempotent and keeps an existing value"] = function()
		local once = ProfileMigrations.load(storedV7(true, 9))
		local again = ProfileMigrations.load(once.profile)
		Expect.equal(again.migratedFrom, ProfileSchema.VERSION)
		Expect.deepEqual(again.profile, once.profile)
		local raw = storedV7(false, 3)
		raw.Onboarding.HubPointerVersionSeen = 1
		Expect.equal(ProfileMigrations.load(raw).profile.Onboarding.HubPointerVersionSeen, 1)
		-- A damaged Onboarding is rebuilt rather than crashing the load.
		local damaged = storedV7(true, 9)
		damaged.Onboarding = nil
		Expect.equal(ProfileMigrations.load(damaged).profile.Onboarding.HubPointerVersionSeen, 1)
	end,

	["sequence: three steps, Next walks them, Got it completes"] = function()
		local steps = HubPointerView.STEPS
		Expect.equal(#steps, 3)
		Expect.equal(steps[1].id, "play")
		Expect.equal(steps[2].id, "locker")
		Expect.equal(steps[3].id, "rewards")
		local state = HubPointerView.start()
		Expect.equal(state.index, 1)
		Expect.equal(state.finished, nil)
		Expect.equal(HubPointerView.buttonLabel(state), "Next")
		state = HubPointerView.advance(state)
		Expect.equal(state.index, 2)
		Expect.equal(HubPointerView.progressLabel(state), "2 of 3")
		Expect.equal(state.finished, nil)
		state = HubPointerView.advance(state)
		Expect.equal(HubPointerView.buttonLabel(state), "Got it")
		Expect.truthy(HubPointerView.isLast(state))
		state = HubPointerView.advance(state)
		Expect.equal(state.finished, "completed")
		-- Finished stays finished, whatever is pressed after.
		Expect.equal(HubPointerView.advance(state).finished, "completed")
		Expect.equal(HubPointerView.skip(state).finished, "completed")
	end,

	["sequence: Skip ends it from any step and keeps how it ended"] = function()
		for stepsIn = 0, 2 do
			local state = HubPointerView.start()
			for _ = 1, stepsIn do
				state = HubPointerView.advance(state)
			end
			local skipped = HubPointerView.skip(state)
			Expect.equal(skipped.finished, "skipped", "from step " .. (stepsIn + 1))
			Expect.equal(HubPointerView.advance(skipped).finished, "skipped")
		end
	end,

	["every step is short, calm and says what it points at"] = function()
		for _, step in HubPointerView.STEPS do
			Expect.truthy(#step.title > 0 and #step.title <= 20, step.id .. " title")
			Expect.truthy(#step.line > 0 and #step.line <= 90, step.id .. " line")
			Expect.truthy(#step.targets >= 1, step.id .. " targets")
			Expect.falsy(string.find(step.line, "%d"), "no numbers: " .. step.line)
			Expect.falsy(string.find(step.line, "!"), "calm: " .. step.line)
			Expect.falsy(string.find(string.lower(step.line), "beginner"), "internal word")
		end
		Expect.equal(HubPointerView.STEPS[1].targets[1], "play")
	end,

	["the card is on screen only on the Hub, offered, unfinished and with nothing open"] = function()
		local function visible(overrides: { [string]: any }?): boolean
			local f: any = { offered = true, finished = false, hubChrome = true, modalOpen = false }
			for key, value in overrides or {} do
				f[key] = value
			end
			return HubPointerView.visible(f)
		end
		Expect.truthy(visible())
		Expect.falsy(visible({ offered = false }))
		Expect.falsy(visible({ finished = true }), "never again after it ended")
		Expect.falsy(visible({ hubChrome = false }), "never in a round")
		Expect.falsy(visible({ modalOpen = true }), "waits while a book or the shop is open")
	end,

	["the card stands clear of the HUD on PC, phone and a small phone"] = function()
		for _, size in
			{
				{ 1920, 1080, false },
				{ 1280, 720, false },
				{ 844, 390, true },
				{ 667, 375, true },
			}
		do
			local c = canvas(size[1], size[2], size[3])
			local layout = UiLayout.hub(c, 4)
			local avoid = { layout.corner, layout.seal, layout.rewards, layout.ticket }
			for _, tab in layout.tabs do
				table.insert(avoid, { x = tab.x, y = tab.y, w = tab.w, h = tab.h + 12 })
			end
			local rect = HubPointerView.cardRect(c, avoid)
			local label = size[1] .. "x" .. size[2]
			Expect.truthy(rect.x >= 0 and rect.x + rect.w <= c.w, label .. " inside horizontally")
			Expect.truthy(rect.y >= 0 and rect.y + rect.h <= c.h, label .. " inside vertically")
			for _, blocked in avoid do
				Expect.falsy(UiLayout.overlaps(rect, blocked), label .. " clear of the HUD")
			end
		end
		-- Nowhere free: it takes the centre rather than failing.
		local c = canvas(800, 450, false)
		local rect = HubPointerView.cardRect(c, { { x = 0, y = 0, w = 800, h = 450 } })
		Expect.truthy(rect.w > 0 and rect.h > 0)
	end,

	["query.hub offers it once after the graduation welcome; hub.pointerSeen records it"] = function()
		local hub = Fakes.platform()
		hub.join(1, function(p)
			level(p, 5, false)
		end)
		local pending = hub.request(1, "query.hub").data.arrival
		Expect.truthy(pending.graduationPending)
		Expect.equal(pending.hubPointer.show, false, "not before the welcome is done")
		Expect.equal(hub.request(1, "hub.pointerSeen").code, "NOT_AVAILABLE_HERE")
		Expect.truthy(hub.request(1, "graduation.complete").ok)
		local offered = hub.request(1, "query.hub").data.arrival.hubPointer
		Expect.truthy(offered.show)
		Expect.equal(offered.version, HubPointer.CURRENT_VERSION)
		Expect.truthy(hub.request(1, "hub.pointerSeen").ok)
		Expect.equal(
			hub.ctx.profiles.get(1).Onboarding.HubPointerVersionSeen,
			HubPointer.CURRENT_VERSION
		)
		Expect.equal(
			hub.request(1, "query.hub").data.arrival.hubPointer.show,
			false,
			"never offered again"
		)
		hub.ctx.clock.advance(5)
		Expect.equal(hub.request(1, "hub.pointerSeen").code, "NOT_AVAILABLE_HERE", "idempotent")
	end,

	["players already graduated before it shipped are never offered it"] = function()
		local hub = Fakes.platform()
		hub.join(2, function(p)
			level(p, 8, true)
			p.Onboarding.HubPointerVersionSeen = 1 -- what migration 8 wrote for them
		end)
		Expect.equal(hub.request(2, "query.hub").data.arrival.hubPointer.show, false)
		Expect.equal(hub.request(2, "hub.pointerSeen").code, "NOT_AVAILABLE_HERE")
	end,

	["Hub only: the Yard is never offered it and cannot record it"] = function()
		local yard = Fakes.platform({ role = "Beginner" })
		yard.join(3, function(p)
			level(p, 2, false)
		end)
		Expect.equal(yard.request(3, "query.hub").data.arrival.hubPointer.show, false)
		Expect.equal(yard.request(3, "hub.pointerSeen").code, "NOT_AVAILABLE_HERE")
	end,

	["a read-only profile is not offered it and records nothing"] = function()
		local hub = Fakes.platform()
		local profile: any = hub.join(4, function(p)
			level(p, 6, true)
		end)
		hub.ctx.profiles.readOnly[4] = true
		Expect.equal(hub.request(4, "query.hub").data.arrival.hubPointer.show, false)
		Expect.equal(hub.request(4, "hub.pointerSeen").code, "NOT_AVAILABLE_HERE")
		Expect.equal(profile.Onboarding.HubPointerVersionSeen, 0)
	end,

	["hub.pointerSeen takes no client data"] = function()
		local hub = Fakes.platform()
		hub.join(5, function(p)
			level(p, 6, true)
		end)
		Expect.equal(
			hub.request(5, "hub.pointerSeen", { version = 99 }).code,
			"REQUEST_INVALID",
			"a client cannot name a revision"
		)
		Expect.equal(hub.ctx.profiles.get(5).Onboarding.HubPointerVersionSeen, 0)
	end,
}
