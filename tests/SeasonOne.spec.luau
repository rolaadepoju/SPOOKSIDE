--!strict
-- Season 1: Midnight Mail in the shipped config (owner decision 2026-10-21). It runs from its
-- activation build to 2026-12-01T16:00:00Z (10:00 CST), the Hub carries that one end time, and
-- the countdown is read from it against server time. First Night stays tied to the public launch.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local HubState = require(Platform.HubState)
local LiveConfig = require(Shared.Flags.LiveConfig)
local PassBookView = require(Shared.UX.PassBookView)
local PassConfig = require(Shared.Economy.PassConfig)

local END = 1796140800 -- 2026-12-01T16:00:00Z

local function hubAt(now: number)
	local hub = Fakes.platform({
		live = LiveConfig.withEnvironment(LiveConfig.default(), Fakes.TEST_ENVIRONMENT),
		clock = Fakes.clock(now),
	})
	hub.join(1)
	return hub, HubState.build(hub.server, 1) :: any
end

return {
	["the countdown: days and hours, then hours and minutes, then minutes, then nothing"] = function()
		Expect.equal(
			PassBookView.countdown(END, END - (40 * 86400 + 16 * 3600 + 59)),
			"Season ends in 40d 16h"
		)
		Expect.equal(PassBookView.countdown(END, END - (86400 + 60)), "Season ends in 1d 0h")
		Expect.equal(
			PassBookView.countdown(END, END - (5 * 3600 + 12 * 60)),
			"Season ends in 5h 12m"
		)
		Expect.equal(PassBookView.countdown(END, END - 12 * 60), "Season ends in 12m")
		Expect.equal(PassBookView.countdown(END, END - 30), "Season ends in under a minute")
		Expect.equal(PassBookView.countdown(END, END), nil)
		Expect.equal(PassBookView.countdown(nil, END), nil)
		Expect.equal(PassBookView.countdown(0, END), nil)
	end,

	["in season the Hub carries Midnight Mail, 30 tiers and the one end time"] = function()
		local now = END - 40 * 86400
		local _, state = hubAt(now)
		local bp = state.battlePass
		Expect.truthy(bp ~= nil, "the pass runs")
		Expect.equal(bp.id, "midnight_mail")
		Expect.equal(#bp.tiers, PassConfig.TIERS)
		Expect.equal(PassConfig.TIERS, 30)
		Expect.equal(bp.endsAt, END)
		local view = PassBookView.build(state, nil)
		Expect.truthy(view.available)
		Expect.equal(view.endsAt, END)
		Expect.equal(PassBookView.countdown(view.endsAt, now), "Season ends in 40d 0h")
		local entry = PassBookView.entry(state, nil, now) :: PassBookView.Entry
		Expect.equal(entry.countdown, "Season ends in 40d 0h", "Rewards door: the same countdown")
		Expect.equal(PassBookView.entry(state, nil).countdown, nil, "no time, no countdown")
	end,

	["at the end the pass stops running (no second season system)"] = function()
		local _, state = hubAt(END)
		Expect.equal(state.battlePass, nil)
		Expect.equal(PassBookView.entry(state, nil, END), nil)
	end,

	["premium stays locked without a receipt; the shipped price is 399"] = function()
		local _, state = hubAt(END - 86400)
		Expect.falsy(state.battlePass.premium, "no premium entitlement by default")
		local PassCatalog = require(Shared.Seasons.PassCatalog)
		Expect.equal(PassCatalog.MIDNIGHT_MAIL.premiumRobux, 399)
	end,

	["First Night still waits for the public launch"] = function()
		Expect.equal(LiveConfig.default().settings.firstNight.launchAt, 0)
	end,
}
