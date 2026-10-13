--!strict
-- Player reports and live events.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local EventCatalog = require(Shared.LiveOps.EventCatalog)
local LiveConfig = require(Shared.Flags.LiveConfig)
local ReportPolicy = require(Shared.Moderation.ReportPolicy)

local EVENTS: { EventCatalog.EventDef } = {
	{
		id = "harvest_moon",
		displayName = "Harvest Moon",
		startsAt = 100,
		endsAt = 200,
		bonus = { xp = 0.25, coins = 0.5 },
	},
	{
		id = "anniversary",
		displayName = "Anniversary",
		startsAt = 150,
		endsAt = 300,
		bonus = { xp = 0.9 },
	},
}

return {
	["reports: server-observed context, cooldown, daily cap, no self or strangers"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		hub.join(2)
		Expect.truthy(
			hub.request(
				1,
				"report.submit",
				{ targetUserId = 2, category = "harassment", note = "  said\nmean things  " }
			).ok
		)
		local report = hub.ctx.reports.submitted[1]
		Expect.equal(report.note, "said mean things")
		Expect.equal(report.placeRole, "Hub")
		Expect.equal(report.jobId, "job-hub-1")
		Expect.equal(
			hub.request(1, "report.submit", { targetUserId = 2, category = "harassment" }).code,
			"REPORT_INVALID"
		)
		Expect.equal(
			hub.request(1, "report.submit", { targetUserId = 1, category = "cheating" }).code,
			"REPORT_INVALID"
		)
		Expect.equal(
			hub.request(1, "report.submit", { targetUserId = 404, category = "cheating" }).code,
			"REPORT_INVALID"
		)
		Expect.equal(
			hub.request(1, "report.submit", { targetUserId = 2, category = "vibes" }).code,
			"REPORT_INVALID"
		)
		-- Daily cap, independent of the request rate limit.
		local ledger = ReportPolicy.newLedger()
		for target = 10, 10 + ReportPolicy.DAILY_CAP - 1 do
			ReportPolicy.record(ledger, 1, target, "other", 0)
		end
		Expect.equal(ReportPolicy.check(ledger, 1, 99, "other", true, 10), "dailyCap")
		Expect.equal(ReportPolicy.check(ledger, 1, 99, "other", true, 86400), nil)
		hub.ctx.reports.down = true
		Expect.equal(
			hub.request(1, "report.submit", { targetUserId = 2, category = "cheating" }).code,
			"SERVICE_UNAVAILABLE"
		)
	end,

	["events: active only inside the window AND switched on in live config"] = function()
		Expect.deepEqual(EventCatalog.validate(EVENTS), {})
		local off = LiveConfig.default()
		Expect.equal(#EventCatalog.active(EVENTS, off, 150), 0)
		local on = LiveConfig.resolve(nil, nil, { "harvest_moon", "anniversary" })
		Expect.equal(#EventCatalog.active(EVENTS, on, 150), 2)
		Expect.equal(#EventCatalog.active(EVENTS, on, 250), 1)
		Expect.equal(#EventCatalog.active(EVENTS, on, 400), 0)
		Expect.equal(#EventCatalog.EVENTS, 0) -- nothing scheduled by default
	end,

	["event bonuses cap, never touch Custom, and cannot name RP"] = function()
		local on = LiveConfig.resolve(nil, nil, { "harvest_moon", "anniversary" })
		local active = EventCatalog.active(EVENTS, on, 150)
		Expect.equal(EventCatalog.multiplier(active, "Casual", "xp"), 2) -- 0.25 + 0.9 capped at +100 %
		Expect.equal(EventCatalog.multiplier(active, "Casual", "coins"), 1.5)
		Expect.equal(EventCatalog.multiplier(active, "Custom", "xp"), 1)
		Expect.equal(EventCatalog.multiplier(active, "Ranked", "rp"), 1)
		Expect.equal(
			#EventCatalog.validate(
				{ { id = "bad", displayName = "", startsAt = 0, endsAt = 1, bonus = { rp = 0.5 } } } :: any
			),
			1
		)
		Expect.equal(
			#EventCatalog.validate(
				{ { id = "big", displayName = "", startsAt = 0, endsAt = 1, bonus = { xp = 5 } } } :: any
			),
			1
		)
		Expect.equal(#EventCatalog.validate({
			{
				id = "m",
				displayName = "",
				startsAt = 0,
				endsAt = 1,
				featuredModes = { "nope" },
			},
		} :: any), 1)
	end,
}
