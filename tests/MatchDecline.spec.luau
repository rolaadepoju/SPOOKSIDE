--!strict
-- A Match server that cannot run its reserved match closes itself (review P0-2), refused arrivals
-- are sent home until they leave (P1-3), and the Match server enforces the join-in-progress floor
-- itself (P1-1): a late Casual joiner who could no longer earn is refused even if a Hub sent them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local Participation = require(Shared.Match.Participation)
local CasualStore = require(Platform.CasualStore)
local MatchAdmission = require(Platform.MatchAdmission)
local MatchDirectory = require(Platform.MatchDirectory)
local PlatformRuntime = require(Platform.PlatformRuntime)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local SliceViews = require(Shared.UX.SliceViews)

local LIVE = LiveConfig.withEnvironment(LiveConfig.default(), Fakes.TEST_ENVIRONMENT)

-- A Hub reserves a Casual match for player 1; the Match server identifies itself and admits them.
local function reservedMatch()
	local clock = Fakes.clock()
	local stores = Fakes.stores(clock)
	local hub = Fakes.platform({ clock = clock, stores = stores, live = LIVE, jobId = "hub-1" })
	hub.join(1)
	Expect.truthy(hub.request(1, "casual.join", {}).ok)
	local matchId = hub.ctx.teleport.calls[1].data.matchId
	local match = Fakes.platform({
		clock = clock,
		stores = stores,
		role = "Match",
		jobId = "match-1",
		live = LIVE,
	})
	local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
	match.server.match = state
	match.ctx.players.join(1)
	Expect.truthy(MatchAdmission.arrive(match.ctx, state, 1, LIVE).admit)
	PlatformRuntime.tick(match.server) -- the listing goes up
	return hub, match, state, matchId, clock
end

return {
	["a declined match closes its listing and entry, sends everyone home and admits nobody"] = function()
		local hub, match, state, matchId = reservedMatch()
		local _, before = CasualStore.snapshot(hub.ctx)
		Expect.equal(#before, 1, "listed while it looked healthy")

		Expect.truthy(PlatformRuntime.declineMatch(match.server, "reserved map could not be built"))
		Expect.equal(state.phase, "Closed")
		Expect.equal(state.declined, "reserved map could not be built")
		local _, after = CasualStore.snapshot(hub.ctx)
		Expect.equal(#after, 0, "no Hub sends anyone here again")
		Expect.truthy((MatchDirectory.byMatchId(hub.ctx, matchId) :: any).closed)
		local home = match.ctx.teleport.calls[#match.ctx.teleport.calls]
		Expect.equal(home.target.placeId, 102, "the present player goes back to the Hub")
		Expect.equal(home.data.purpose, "results")
		Expect.equal(home.data.refusal, "MATCH_DECLINED", "the Hub can say why")
		Expect.equal(next(state.present), nil)

		match.ctx.players.join(2)
		local late = MatchAdmission.arrive(match.ctx, state, 2, LIVE)
		Expect.falsy(late.admit)
		Expect.equal(late.reason, "declined")
		Expect.falsy(PlatformRuntime.declineMatch(match.server, "again"), "idempotent")
		Expect.equal(state.declined, "reserved map could not be built")
	end,

	["a shutdown closes the entry and listing; a restart under the same id never replays it"] = function()
		local hub, match, state, matchId = reservedMatch()
		PlatformRuntime.closeForShutdown(match.server)
		Expect.equal(state.phase, "Closed")
		Expect.truthy(state.closing, "MatchService's phase sync stops writing over it")
		PlatformRuntime.tick(match.server)
		local _, listed = CasualStore.snapshot(hub.ctx)
		Expect.equal(#listed, 0, "no Hub sends anyone here again")
		Expect.truthy((MatchDirectory.byMatchId(hub.ctx, matchId) :: any).closed)
		local restarted = Fakes.platform({
			clock = match.ctx.clock,
			stores = match.ctx.stores,
			role = "Match",
			jobId = "match-2",
			live = LIVE,
		})
		Expect.equal(
			MatchAdmission.identify(restarted.ctx, "psid-1", LIVE),
			nil,
			"the same reserved id finds a closed entry"
		)
		PlatformRuntime.closeForShutdown(match.server) -- idempotent
	end,

	["a decline before the entry is known is applied the moment it is"] = function()
		local match = Fakes.platform({ role = "Match", live = LIVE })
		Expect.truthy(PlatformRuntime.declineMatch(match.server, "no map"))
		Expect.equal(match.server.declined, "no map")
		Expect.falsy(PlatformRuntime.declineMatch(match.server, "other"))
	end,

	["a refused arrival is sent home again on every tick until they leave"] = function()
		local _, match, _, _, clock = reservedMatch()
		match.ctx.players.join(5)
		match.ctx.teleport.fail = true
		PlatformRuntime.refuse(match.server, 5)
		local tries = #match.ctx.teleport.calls
		clock.advance(5)
		PlatformRuntime.tick(match.server)
		Expect.truthy(#match.ctx.teleport.calls > tries, "retried after the teleport gave up")
		match.ctx.players.leave(5)
		PlatformRuntime.tick(match.server)
		Expect.equal(match.server.refused[5], nil, "forgotten once they left")
	end,

	["the Match server refuses a Casual joiner too late to earn, but keeps reconnects"] = function()
		local _, match, state = reservedMatch()
		local floor = Participation.thresholdSeconds(MatchLifecycle.DEFAULT_DURATIONS.Live)
		state.phase = "Live"
		state.liveEndsAt = match.ctx.clock.now() + floor - 1
		match.ctx.players.join(7)
		local late = MatchAdmission.arrive(match.ctx, state, 7, LIVE)
		Expect.falsy(late.admit)
		Expect.equal(late.reason, "joinCutoff")
		PlatformRuntime.refuse(match.server, 7, late.reason)
		local home = match.ctx.teleport.calls[#match.ctx.teleport.calls]
		Expect.equal(home.data.refusal, "MATCH_ENDING", "sent home with a reason, never silently")
		Expect.equal(match.server.refused[7], "MATCH_ENDING", "retries keep the same reason")
		-- The original player reconnecting reclaims their slot whatever the time.
		MatchAdmission.leave(match.ctx, state, 1, LIVE)
		local back = MatchAdmission.arrive(match.ctx, state, 1, LIVE)
		Expect.truthy(back.admit)
		Expect.truthy(back.reconnect)
		-- With enough time left a joiner is welcome.
		state.liveEndsAt = match.ctx.clock.now() + floor + 30
		match.ctx.players.join(8)
		Expect.truthy(MatchAdmission.arrive(match.ctx, state, 8, LIVE).admit)
	end,

	["every refusal sends home a known code with its own player copy"] = function()
		local fallback = SliceViews.errorText(nil)
		for reason, code in PlatformRuntime.REFUSAL_CODES do
			Expect.truthy(ErrorCodes.isCode(code), reason .. " → " .. code)
			Expect.truthy(SliceViews.errorText(code) ~= fallback, code .. " has its own copy")
		end
	end,
}
