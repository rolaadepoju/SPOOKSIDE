--!strict
-- Stats views, leaderboard page caching, server-side playtime accrual and clock boundaries.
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

	["playtime accrues only for active players, never AFK, never in a Custom"] = function()
		local hub = Fakes.platform()
		local active = hub.join(1)
		local idle = hub.join(2)
		PlatformRuntime.noteActivity(hub.server, 1)
		hub.ctx.clock.advance(2)
		PlatformRuntime.tick(hub.server)
		Expect.equal(active.PlaytimeRewards.Seconds, 2)
		Expect.equal(idle.PlaytimeRewards.Seconds, 0)
		hub.ctx.clock.advance(LiveConfig.default().settings.playtime.afkSeconds)
		PlatformRuntime.tick(hub.server)
		Expect.equal(active.PlaytimeRewards.Seconds, 2) -- went AFK
		Expect.truthy(hub.request(1, "query.state", {}).ok) -- menu pings are not activity
		hub.ctx.clock.advance(2)
		PlatformRuntime.tick(hub.server)
		Expect.equal(active.PlaytimeRewards.Seconds, 2)
		PlatformRuntime.noteActivity(hub.server, 1) -- moving again
		hub.ctx.clock.advance(2)
		PlatformRuntime.tick(hub.server)
		Expect.equal(active.PlaytimeRewards.Seconds, 4)

		local match = Fakes.platform({ role = "Match" })
		local player = match.join(3)
		match.server.match = { entry = { matchType = "Custom" } } :: any
		PlatformRuntime.noteActivity(match.server, 3)
		match.ctx.clock.advance(2)
		PlatformRuntime.accruePlaytime(match.server)
		Expect.equal(player.PlaytimeRewards.Seconds, 0)
	end,

	["daily and playtime boundaries sit exactly on UTC midnight"] = function()
		local config = LiveConfig.resolve({ dailyRewards = true, playtimeRewards = true }, nil, nil)
		local profile = ProfileSchema.default()
		local lastSecond = 20000 * DAY - 1
		Expect.truthy(DailyRewards.claim(profile, config, lastSecond).ok)
		Expect.falsy(DailyRewards.claim(profile, config, lastSecond).ok)
		Expect.truthy(DailyRewards.claim(profile, config, lastSecond + 1).ok) -- 00:00:00 next day
		local p = ProfileSchema.default()
		PlaytimeRewards.accrue(p, 60, { place = "Hub" }, false, lastSecond)
		Expect.equal(p.PlaytimeRewards.Seconds, 60)
		PlaytimeRewards.accrue(p, 30, { place = "Hub" }, false, lastSecond + 1)
		Expect.equal(p.PlaytimeRewards.Seconds, 30) -- fresh bucket at midnight
	end,
}
