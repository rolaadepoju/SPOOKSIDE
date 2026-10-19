--!strict
-- Stats views, leaderboard page caching, settlement-credited playtime and clock boundaries.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local DailyRewards = require(Shared.Meta.DailyRewards)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PlatformRuntime = require(Platform.PlatformRuntime)
local PostMatch = require(Platform.PostMatch)
local PlaytimeRewards = require(Shared.Meta.PlaytimeRewards)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local StatsViews = require(Shared.Meta.StatsViews)

local DAY = 86400
local PLAYER = { level = 10, graduated = true }

return {
	["stats views keep ecosystems apart and label mode counters"] = function()
		local profile = ProfileSchema.default()
		local result = MatchResult.freeze(Fixtures.result("Casual", {
			Fixtures.entry(1, { score = 45, possession = 7200, modeStats = { captures = 2 } }),
			Fixtures.entry(2),
		}, { mode = "capture_the_pumpkin" }))
		MatchSettlement.settle(profile, result, 1, PLAYER, nil, 0)
		local career = StatsViews.view(profile, "Career")
		Expect.equal(career.matches, 1)
		Expect.equal(career.possessionHours, 2)
		Expect.equal(career.modes[1].counters[1].key, "captures")
		Expect.equal(career.modes[1].counters[1].value, 2)
		Expect.equal(StatsViews.view(profile, "Ranked").matches, 0)
		Expect.equal(StatsViews.history(profile)[1].matchType, "Casual")
		local hub = Fakes.platform()
		hub.join(1)
		Expect.truthy(hub.request(1, "query.stats", { ecosystem = "Career" }).ok)
		Expect.equal(
			hub.request(1, "query.stats", { ecosystem = "Custom" }).code,
			"REQUEST_INVALID"
		)
	end,

	["leaderboard pages are cached briefly, then refreshed"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		hub.ctx.leaderboards.write("lb:career_wins:allTime:all", 7, 3, "add")
		local query = { boardId = "career_wins", window = "allTime", scope = "global" }
		Expect.equal(hub.request(1, "query.leaderboard", query).data.rows[1].userId, 7)
		hub.ctx.leaderboards.down = true
		Expect.truthy(hub.request(1, "query.leaderboard", query).ok) -- served from cache
		hub.ctx.clock.advance(31)
		Expect.equal(hub.request(1, "query.leaderboard", query).code, "SERVICE_UNAVAILABLE")
	end,

	["post-match credits playtime from active official play only, once per match"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(1)
		local idler = hub.join(2)
		local result = MatchResult.freeze(Fixtures.result("Casual", {
			Fixtures.entry(1, { score = 30, possession = 30, grabs = 2, steals = 1 }),
			Fixtures.entry(2, { participation = "passive", participated = false }),
			-- a second active finisher: a contested round (solo practice is specced on its own)
			Fixtures.entry(3, { score = 10, possession = 10, grabs = 1 }),
		}))
		local summary = MatchSettlement.settle(profile, result, 1, PLAYER, nil, 0)
		Expect.equal(PostMatch.apply(hub.server, result, 1, summary.grants).playtimeSeconds, 240)
		Expect.equal(PostMatch.apply(hub.server, result, 1, summary.grants).playtimeSeconds, 0)
		local idle = MatchSettlement.settle(idler, result, 2, PLAYER, nil, 0)
		Expect.equal(PostMatch.apply(hub.server, result, 2, idle.grants).playtimeSeconds, 0)
		-- Time on a server (Hub, an idle match) adds nothing by itself.
		hub.ctx.clock.advance(3600)
		PlatformRuntime.tick(hub.server)
		Expect.equal(idler.PlaytimeRewards.Seconds, 0)
	end,

	["daily and playtime boundaries sit exactly on UTC midnight"] = function()
		local config = LiveConfig.resolve({ dailyRewards = true, playtimeRewards = true }, nil, nil)
		local profile = ProfileSchema.default()
		local lastSecond = 20000 * DAY - 1
		Expect.truthy(DailyRewards.claim(profile, config, lastSecond).ok)
		Expect.falsy(DailyRewards.claim(profile, config, lastSecond).ok)
		Expect.truthy(DailyRewards.claim(profile, config, lastSecond + 1).ok) -- 00:00:00 next day
		local p = ProfileSchema.default()
		PlaytimeRewards.roll(p, lastSecond)
		p.PlaytimeRewards.Seconds = 60
		PlaytimeRewards.roll(p, lastSecond)
		Expect.equal(p.PlaytimeRewards.Seconds, 60)
		PlaytimeRewards.roll(p, lastSecond + 1)
		Expect.equal(p.PlaytimeRewards.Seconds, 0) -- fresh bucket at midnight
	end,
}
