--!strict
-- The launch Roblox BADGES (Catalog/BadgeCatalog, Economy/BadgeIds, Meta/BadgeRules,
-- Platform/BadgeAwarder): a valid eight-badge catalog with ids per universe (all 0 = nothing
-- awarded), every rule including the Custom / solo-practice / passive exclusions, the idempotent
-- "earned" record, and the awarder behind a fake port (fail closed, retried, never spammed).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local AnalyticsEvents = require(Shared.Analytics.AnalyticsEvents)
local BadgeAwarder = require(Server.Platform.BadgeAwarder)
local BadgeCatalog = require(Shared.Catalog.BadgeCatalog)
local BadgeIds = require(Shared.Economy.BadgeIds)
local BadgeRules = require(Shared.Meta.BadgeRules)
local Eligibility = require(Shared.Match.Eligibility)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local PlatformRuntime = require(Server.Platform.PlatformRuntime)
local PostMatch = require(Server.Platform.PostMatch)
local ProductIds = require(Shared.Economy.ProductIds)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local PLAYER = { level = 12, graduated = true }
local EXPECTED_KEYS = {
	"welcome",
	"first_keep",
	"first_win",
	"first_capture",
	"yard_graduate",
	"level_ten",
	"first_mastery",
	"all_ten",
}

local function fresh(): any
	return ProfileSchema.default()
end

-- A settled round for `userId` (1) against a rival (2). `build` may adjust the entries/result.
local function round(matchType: string, mode: string, overrides: { [string]: any }?): any
	local mine = Fixtures.entry(1, { score = 50, team = 1 })
	local rival = Fixtures.entry(2, { score = 10, team = 2 })
	local result = Fixtures.result(matchType, { mine, rival }, { mode = mode })
	for key, value in overrides or {} do
		(result :: any)[key] = value
	end
	return result
end

local function grantsFor(result: any, userId: number): any
	local entry = nil
	for _, candidate in result.entries do
		if candidate.userId == userId then
			entry = candidate
		end
	end
	return Eligibility.evaluate(result, entry, PLAYER)
end

local function eventFor(result: any, userId: number): BadgeRules.Event?
	return BadgeRules.settlementEvent(result, userId, grantsFor(result, userId))
end

-- An awarder over fakes whose ids are 1000 + the catalog index (so every badge is "created").
local function awarderWith(options: { [string]: any }?)
	local opts = options or {}
	local clock = Fakes.clock()
	local profiles = Fakes.profiles(ProfileSchema)
	local analytics = Fakes.analytics()
	local port = Fakes.badges()
	local ids: { [string]: number } = {}
	for index, key in BadgeCatalog.keys() do
		ids[key] = if opts.unconfigured then 0 else 1000 + index
	end
	local awarder = BadgeAwarder.new(port, profiles, analytics, clock.now, function(key: string)
		return ids[key] or 0
	end)
	return awarder, profiles, analytics, port, clock, ids
end

return {
	-- ---- catalog and ids ------------------------------------------------------------------------

	["the catalog is exactly the eight launch badges, in order, within Roblox limits"] = function()
		Expect.deepEqual(BadgeCatalog.keys(), EXPECTED_KEYS)
		local names: { [string]: boolean } = {}
		for _, badge in BadgeCatalog.LIST do
			Expect.truthy(#badge.name > 0 and #badge.name <= BadgeCatalog.MAX_NAME, badge.key)
			Expect.truthy(
				#badge.description > 0 and #badge.description <= BadgeCatalog.MAX_DESCRIPTION,
				badge.key
			)
			Expect.falsy(names[badge.name], "unique name " .. badge.name)
			names[badge.name] = true
			Expect.equal(badge.art, badge.key .. "_512.png", badge.key)
		end
		Expect.equal(BadgeCatalog.get("welcome").name, "Welcome to Spookside")
		Expect.equal(BadgeCatalog.get("nope"), nil)
	end,

	["every universe lists exactly the catalog keys, and the committed ids are valid"] = function()
		for universe in BadgeIds.UNIVERSES do
			local ids = BadgeIds.tableFor(universe)
			for _, key in BadgeCatalog.keys() do
				Expect.equal(typeof(ids[key]), "number", key)
				Expect.truthy(ids[key] >= 0 and ids[key] == math.floor(ids[key]), key)
			end
			for key in ids do
				Expect.truthy(BadgeCatalog.get(key) ~= nil, "unknown key " .. key)
			end
		end
		Expect.truthy(BadgeIds.UNIVERSES[ProductIds.PRIVATE_DEV] ~= nil)
		Expect.truthy(BadgeIds.UNIVERSES[ProductIds.PRODUCTION] ~= nil)
		-- An unknown universe awards nothing; Studio (0) resolves to the dev table.
		Expect.equal(BadgeIds.badge(123, "welcome"), 0)
		Expect.equal(
			BadgeIds.badge(0, "welcome"),
			BadgeIds.badge(ProductIds.PRIVATE_DEV, "welcome")
		)
	end,

	["the level badge is the Ranked unlock level, and the match rules name real modes"] = function()
		Expect.equal(BadgeCatalog.LEVEL_TEN, LiveConfig.DEFAULTS.ranked.minLevel)
		Expect.truthy(ModeCatalog.get(BadgeRules.KEEP_MODE) ~= nil)
		Expect.truthy(ModeCatalog.get(BadgeRules.CAPTURE_MODE) ~= nil)
	end,

	["badge_awarded is a registered analytics event carrying only the badge key"] = function()
		Expect.deepEqual(
			AnalyticsEvents.validate("badge_awarded", { userId = 1, badge = "welcome" }),
			{}
		)
		Expect.equal(#AnalyticsEvents.validate("badge_awarded", { userId = 1 }), 1)
	end,

	-- ---- state rules ----------------------------------------------------------------------------

	["a fresh profile has earned nothing"] = function()
		Expect.deepEqual(BadgeRules.earned(fresh(), nil), {})
		Expect.deepEqual(BadgeRules.pending(fresh()), {})
	end,

	["yard_graduate: the graduation record"] = function()
		local profile = fresh()
		Expect.falsy(BadgeRules.holds(profile, "yard_graduate", nil))
		profile.Beginner.Graduated = true
		Expect.deepEqual(BadgeRules.earned(profile, nil), { "yard_graduate" })
	end,

	["level_ten: Account Level 10, not 9"] = function()
		local profile = fresh()
		profile.Progression.Level = 9
		Expect.falsy(BadgeRules.holds(profile, "level_ten", nil))
		profile.Progression.Level = 10
		Expect.truthy(BadgeRules.holds(profile, "level_ten", nil))
	end,

	["first_mastery: a completed Mastery track, not an almost-complete one"] = function()
		local profile = fresh()
		profile.MonsterMastery.werewolf =
			{ XP = 1, Level = MonsterMastery.MAX_LEVEL - 1, Claimed = {} }
		Expect.falsy(BadgeRules.holds(profile, "first_mastery", nil))
		profile.MonsterMastery.werewolf.Level = MonsterMastery.MAX_LEVEL
		Expect.truthy(BadgeRules.holds(profile, "first_mastery", nil))
		-- A stray track for a monster without a Mastery track never counts.
		local stray = fresh()
		stray.MonsterMastery.not_a_monster =
			{ XP = 1, Level = MonsterMastery.MAX_LEVEL, Claimed = {} }
		Expect.falsy(BadgeRules.holds(stray, "first_mastery", nil))
	end,

	["all_ten: owning every launch monster, nine is not enough"] = function()
		local profile = fresh()
		local ids = LaunchCatalog.monsterIds()
		Expect.equal(#ids, 10)
		for index, id in ids do
			if index < 10 then
				profile.Inventory.Monsters[id] = true
			end
		end
		Expect.falsy(BadgeRules.holds(profile, "all_ten", nil))
		profile.Inventory.Monsters[ids[10]] = true
		Expect.truthy(BadgeRules.holds(profile, "all_ten", nil))
	end,

	["welcome: only on a Hub arrival, and only after the tutorial"] = function()
		local profile = fresh()
		Expect.falsy(BadgeRules.holds(profile, "welcome", { hubArrival = true }), "no tutorial")
		Fixtures.onboarded(profile)
		Expect.falsy(BadgeRules.holds(profile, "welcome", nil), "not an arrival")
		Expect.falsy(BadgeRules.holds(profile, "welcome", { keepRound = true }))
		Expect.deepEqual(BadgeRules.earned(profile, { hubArrival = true }), { "welcome" })
	end,

	-- ---- match events ---------------------------------------------------------------------------

	["a contested Casual Keep round: First Keep, and Top of the Night for first place only"] = function()
		local result = round("Casual", "keep_the_pumpkin")
		local winner = eventFor(result, 1)
		Expect.truthy(winner and winner.keepRound and winner.won)
		local loser = eventFor(result, 2)
		Expect.truthy(loser and loser.keepRound)
		Expect.falsy(loser and loser.won)
		Expect.deepEqual(BadgeRules.earned(fresh(), loser), { "first_keep" })
		Expect.deepEqual(BadgeRules.earned(fresh(), winner), { "first_keep", "first_win" })
	end,

	["a Ranked round counts as a public round"] = function()
		local event = eventFor(round("Ranked", "keep_the_pumpkin"), 1)
		Expect.truthy(event and event.keepRound and event.won)
	end,

	["a Custom match earns no match badge, win or not"] = function()
		local result = round("Custom", "keep_the_pumpkin")
		Expect.equal(eventFor(result, 1), nil)
		local capture = round("Custom", "capture_the_pumpkin", {
			teamOutcome = { kind = "win", team = 1, scores = { 3, 0 } },
		})
		Expect.equal(eventFor(capture, 1), nil)
		-- Even handed a fully permissive grant, Custom produces no event.
		local all = grantsFor(round("Casual", "keep_the_pumpkin"), 1)
		Expect.equal(BadgeRules.settlementEvent(result, 1, all), nil)
	end,

	["solo practice (an uncontested Casual round) earns no match badge"] = function()
		local entry = Fixtures.entry(1, { score = 50, team = 0 })
		local result = Fixtures.result("Casual", { entry }, { mode = "keep_the_pumpkin" })
		Expect.truthy(grantsFor(result, 1).practice)
		Expect.equal(eventFor(result, 1), nil)
	end,

	["an abandoned or passive player earns no match badge"] = function()
		local left = Fixtures.entry(1, { score = 50, finished = false })
		local rival = Fixtures.entry(2, { score = 10 })
		local result = Fixtures.result("Casual", { left, rival }, { mode = "keep_the_pumpkin" })
		Expect.equal(eventFor(result, 1), nil)
		local idle = Fixtures.entry(1, { score = 50, participation = "insufficient" })
		local result2 = Fixtures.result("Casual", { idle, rival }, { mode = "keep_the_pumpkin" })
		Expect.equal(eventFor(result2, 1), nil)
		-- A player not in the result has no event at all.
		local any = round("Casual", "keep_the_pumpkin")
		Expect.equal(BadgeRules.settlementEvent(any, 99, grantsFor(any, 1)), nil)
	end,

	["Capture: the winning TEAM wins (a teammate placed second included); a draw wins nobody"] = function()
		local a = Fixtures.entry(1, { score = 50, team = 1, modeStats = { captures = 2 } })
		local mate = Fixtures.entry(3, { score = 5, team = 1 })
		local b = Fixtures.entry(2, { score = 60, team = 2 })
		local result = Fixtures.result("Casual", { a, mate, b }, {
			mode = "capture_the_pumpkin",
			teamOutcome = { kind = "win", team = 1, scores = { 2, 1 } },
		})
		local top = eventFor(result, 1)
		local teammate = eventFor(result, 3)
		local rival = eventFor(result, 2)
		Expect.truthy(top and top.won and top.captured)
		Expect.truthy(teammate and teammate.won)
		Expect.falsy(teammate and teammate.captured, "no credited capture")
		Expect.falsy(rival and rival.won, "the losing team")
		Expect.falsy(top and top.keepRound, "Capture is not a Keep round")
		Expect.deepEqual(BadgeRules.earned(fresh(), top), { "first_win", "first_capture" })
		local draw = Fixtures.result("Casual", { a, b }, {
			mode = "capture_the_pumpkin",
			teamOutcome = { kind = "draw", scores = { 1, 1 } },
		})
		local drawn = eventFor(draw, 1)
		Expect.falsy(drawn and drawn.won, "a draw wins nobody, even placed first")
	end,

	-- ---- the record -----------------------------------------------------------------------------

	["earning is idempotent: earned once, confirmed once, never downgraded"] = function()
		local profile = fresh()
		Expect.truthy(BadgeRules.markEarned(profile, "level_ten"))
		Expect.falsy(BadgeRules.markEarned(profile, "level_ten"))
		Expect.falsy(BadgeRules.markEarned(profile, "not_a_badge"))
		Expect.deepEqual(BadgeRules.pending(profile), { "level_ten" })
		profile.Progression.Level = 12
		Expect.deepEqual(BadgeRules.earned(profile, nil), {}, "already recorded")
		Expect.truthy(BadgeRules.confirm(profile, "level_ten", 500))
		Expect.falsy(BadgeRules.confirm(profile, "level_ten", 900))
		Expect.equal(profile.Store.Badges.level_ten, 500)
		Expect.falsy(BadgeRules.markEarned(profile, "level_ten"), "never back to pending")
		Expect.deepEqual(BadgeRules.pending(profile), {})
	end,

	["a profile saved before badges loads additively, no version bump"] = function()
		Expect.equal(ProfileSchema.VERSION, ProfileMigrations.COUNT)
		local old: any = ProfileSchema.default()
		old.Store.Badges = nil
		old.Wallet.Coins = 77
		local loaded = ProfileMigrations.load(old)
		local reloaded: any = loaded.profile
		Expect.equal(reloaded.Wallet.Coins, 77)
		Expect.deepEqual(reloaded.Store.Badges, {})
		Expect.deepEqual(ProfileMigrations.shapeProblems(reloaded), {})
	end,

	-- ---- the awarder ----------------------------------------------------------------------------

	["a badge is awarded once, recorded, and announced once with its key only"] = function()
		local awarder, profiles, analytics, port, _clock, ids = awarderWith()
		local profile = profiles.add(1, function(p)
			p.Beginner.Graduated = true
		end)
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), { "yard_graduate" }, "first")
		Expect.equal(#port.awards, 1)
		Expect.deepEqual(port.awards[1], { userId = 1, badgeId = ids.yard_graduate })
		Expect.truthy(profile.Store.Badges.yard_graduate > 0)
		Expect.equal(analytics.count("badge_awarded"), 1)
		Expect.deepEqual(analytics.events[#analytics.events].payload, {
			userId = 1,
			badge = "yard_graduate",
		})
		-- Later checks never repeat it, in the same session or after a reload of the record.
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, { hubArrival = false }), {})
		Expect.equal(#port.awards, 1)
		Expect.equal(analytics.count("badge_awarded"), 1)
		Expect.equal(port.calls, 2, "has + award once, nothing after the record")
	end,

	["badge ids of 0 award nothing and error nothing, then award once the id is pasted"] = function()
		local awarder, profiles, analytics, port, _clock, ids = awarderWith({ unconfigured = true })
		local profile = profiles.add(1, function(p)
			p.Progression.Level = 10
		end)
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.equal(port.calls, 0, "never asks Roblox about id 0")
		Expect.equal(profile.Store.Badges.level_ten, 0, "earned, pending")
		Expect.equal(analytics.count("badge_awarded"), 0)
		-- The owner creates the badge and pastes the id: the next check awards it.
		local real = 4242
		awarder.idOf = function(key: string): number
			return if key == "level_ten" then real else 0
		end
		ids.level_ten = real
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), { "level_ten" })
		Expect.truthy(profile.Store.Badges.level_ten > 0)
		Expect.equal(port.awards[1].badgeId, real)
	end,

	["no port, a read-only profile or a missing profile awards nothing"] = function()
		local awarder, profiles = awarderWith()
		awarder.port = nil
		local profile = profiles.add(1, function(p)
			p.Beginner.Graduated = true
		end)
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.equal(profile.Store.Badges.yard_graduate, 0, "earned, awaiting a port")
		local fine, profiles2, _analytics, port2 = awarderWith()
		profiles2.add(2, function(p)
			p.Beginner.Graduated = true
		end)
		profiles2.readOnly[2] = true
		Expect.deepEqual(BadgeAwarder.check(fine, 2, nil), {})
		Expect.deepEqual(BadgeAwarder.check(fine, 404, nil), {})
		Expect.equal(port2.calls, 0)
		Expect.equal(
			next(profiles2.loaded[2].Store.Badges),
			nil,
			"a read-only profile is untouched"
		)
	end,

	["a failed Roblox call fails closed, stays pending and retries after the backoff"] = function()
		local awarder, profiles, analytics, port, clock = awarderWith()
		local profile = profiles.add(1, function(p)
			p.Beginner.Graduated = true
		end)
		port.down = true
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.equal(profile.Store.Badges.yard_graduate, 0)
		Expect.equal(analytics.count("badge_awarded"), 0)
		local calls = port.calls
		-- Hammering it inside the backoff makes no new Roblox call.
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.equal(port.calls, calls)
		-- Still down after the backoff: one more attempt, still pending.
		clock.advance(BadgeAwarder.RETRY_SECONDS + 1)
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.truthy(port.calls > calls)
		-- Back up: the next opportunity awards it, once.
		port.down = false
		clock.advance(BadgeAwarder.RETRY_SECONDS + 1)
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), { "yard_graduate" }, "first")
		Expect.equal(#port.awards, 1)
		Expect.equal(analytics.count("badge_awarded"), 1)
	end,

	["a badge the player already holds is confirmed silently (no second award, no event)"] = function()
		local awarder, profiles, analytics, port, _clock, ids = awarderWith()
		local profile = profiles.add(1, function(p)
			p.Beginner.Graduated = true
		end)
		port.held[1] = { [ids.yard_graduate] = true } -- awarded earlier, the profile save was lost
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.truthy(profile.Store.Badges.yard_graduate > 0)
		Expect.equal(#port.awards, 0)
		Expect.equal(analytics.count("badge_awarded"), 0)
	end,

	["Roblox declining the award keeps it pending unless the player really has it"] = function()
		local awarder, profiles, analytics, port, clock = awarderWith()
		local profile = profiles.add(1, function(p)
			p.Beginner.Graduated = true
		end)
		port.declineAward = true
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), {})
		Expect.equal(profile.Store.Badges.yard_graduate, 0)
		Expect.equal(analytics.count("badge_awarded"), 0)
		port.declineAward = false
		clock.advance(BadgeAwarder.RETRY_SECONDS + 1)
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), { "yard_graduate" }, "first")
	end,

	["several badges earned at once are all awarded, each once, in catalog order"] = function()
		local awarder, profiles, analytics, port = awarderWith()
		profiles.add(1, function(p)
			p.Beginner.Graduated = true
			p.Progression.Level = 10
		end)
		Expect.deepEqual(BadgeAwarder.check(awarder, 1, nil), { "yard_graduate", "level_ten" })
		Expect.equal(#port.awards, 2)
		Expect.equal(analytics.count("badge_awarded"), 2)
	end,

	["forget drops a leaving player's retry state"] = function()
		local awarder, profiles, _analytics, port = awarderWith()
		profiles.add(1, function(p)
			p.Beginner.Graduated = true
		end)
		port.down = true
		BadgeAwarder.check(awarder, 1, nil)
		Expect.truthy(awarder.retryAt[1] ~= nil)
		BadgeAwarder.forget(awarder, 1)
		Expect.equal(awarder.retryAt[1], nil)
	end,

	-- ---- the server hooks -----------------------------------------------------------------------

	["the settlement hook: a contested Casual win earns First Keep and Top of the Night"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(1)
		hub.join(2)
		local result = round("Casual", "keep_the_pumpkin")
		PostMatch.apply(hub.server, result, 1, grantsFor(result, 1))
		Expect.truthy(
			profile.Store.Badges.first_keep ~= nil,
			"earned (confirmed once its id exists)"
		)
		Expect.truthy(profile.Store.Badges.first_win ~= nil)
		Expect.equal(profile.Store.Badges.first_capture, nil)
		-- The loser of the same round only earned First Keep.
		PostMatch.apply(hub.server, result, 2, grantsFor(result, 2))
		local other = hub.ctx.profiles.get(2)
		Expect.truthy(other.Store.Badges.first_keep ~= nil)
		Expect.equal(other.Store.Badges.first_win, nil)
	end,

	["the settlement hook: Custom and solo practice earn nothing"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(1)
		local custom = round("Custom", "keep_the_pumpkin")
		PostMatch.apply(hub.server, custom, 1, grantsFor(custom, 1))
		local solo = Fixtures.result(
			"Casual",
			{ Fixtures.entry(1, { score = 50 }) },
			{ mode = "keep_the_pumpkin" }
		)
		PostMatch.apply(hub.server, solo, 1, grantsFor(solo, 1))
		Expect.equal(next(profile.Store.Badges), nil)
	end,

	["the settlement hook awards through the port when the ids exist"] = function()
		local badges = Fakes.badges()
		local hub = Fakes.platform({ badges = badges })
		hub.server.badges.idOf = function(key: string): number
			return 7000 + #key
		end
		hub.join(1)
		hub.join(2)
		local result = round("Casual", "keep_the_pumpkin")
		PostMatch.apply(hub.server, result, 1, grantsFor(result, 1))
		Expect.equal(#badges.awards, 2)
		Expect.equal(hub.ctx.analytics.count("badge_awarded"), 2)
		PostMatch.apply(hub.server, result, 1, grantsFor(result, 1))
		Expect.equal(#badges.awards, 2, "a replayed settlement never repeats")
	end,

	["Hub arrival earns Welcome to Spookside; a returning player is not re-awarded"] = function()
		local badges = Fakes.badges()
		local hub = Fakes.platform({ badges = badges })
		hub.server.badges.idOf = function(key: string): number
			return if key == "welcome" then 555 else 0
		end
		local profile = hub.join(1, function(p)
			p.Progression.Level = 6
			p.Beginner.Graduated = true
		end)
		local function arrive()
			PlatformRuntime.arrive(hub.server, 1, function(seconds: number)
				hub.ctx.clock.advance(seconds)
			end)
		end
		arrive()
		Expect.truthy(profile.Store.Badges.welcome > 0)
		Expect.equal(#badges.awards, 1)
		arrive()
		Expect.equal(#badges.awards, 1)
		Expect.equal(hub.ctx.analytics.count("badge_awarded"), 1)
	end,

	["Hub arrival before the tutorial earns nothing"] = function()
		local hub = Fakes.platform()
		local profile = hub.joinNew(1)
		BadgeAwarder.check(hub.server.badges, 1, { hubArrival = true })
		Expect.equal(profile.Store.Badges.welcome, nil)
	end,

	["graduation earns Yard Graduate, once"] = function()
		local badges = Fakes.badges()
		local hub = Fakes.platform({ badges = badges })
		hub.server.badges.idOf = function(key: string): number
			return if key == "yard_graduate" then 556 else 0
		end
		local profile = hub.join(1, function(p)
			p.Progression.Level = 5
		end)
		Expect.truthy(hub.request(1, "graduation.complete").ok)
		Expect.truthy(profile.Store.Badges.yard_graduate > 0)
		Expect.falsy(hub.request(1, "graduation.complete").ok)
		Expect.equal(#badges.awards, 1)
	end,

	["buying the tenth monster earns Whole Crooked Crew"] = function()
		local badges = Fakes.badges()
		local hub = Fakes.platform({ badges = badges })
		hub.server.badges.idOf = function(key: string): number
			return if key == "all_ten" then 557 else 0
		end
		local ids = LaunchCatalog.monsterIds()
		local profile = hub.join(1, function(p)
			p.Progression.Level = 6
			p.Beginner.Graduated = true
			p.Wallet.Coins = 100000
			for index, id in ids do
				if index < 10 then
					p.Inventory.Monsters[id] = true
				end
			end
		end)
		Expect.falsy(profile.Store.Badges.all_ten)
		local bought =
			hub.request(1, "store.buyMonster", { requestId = "buy-last", monsterId = ids[10] })
		Expect.truthy(bought.ok, tostring(bought.code))
		Expect.truthy(profile.Store.Badges.all_ten > 0)
		Expect.equal(#badges.awards, 1)
	end,
}
