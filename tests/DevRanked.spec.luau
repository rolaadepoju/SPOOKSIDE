--!strict
-- DEV ONLY Ranked live-test path: the private dev universe's `devRankedMinPlayers` (a Ranked lobby
-- of one, a reserved match that starts with one) is ignored everywhere else; `/spk
-- test-ranked-ready` only writes where the dev tools may; and a match under the rated minimum
-- settles cleanly as UNRATED (no rating change, no placement used), exactly once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage.Shared
local Server = ServerScriptService.Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RankedEligibility = require(Shared.Routing.RankedEligibility)
local RankedMath = require(Shared.Ranked.RankedMath)
local RankedQueue = require(Shared.Matchmaking.RankedQueue)
local RankedRoster = require(Shared.Matchmaking.RankedRoster)
local RankedView = require(Shared.UX.RankedView)
local ResultsViews = require(Shared.UX.ResultsViews)
local DevCommands = require(Server.Dev.DevCommands)
local DevRankedProfile = require(Server.Profile.DevRankedProfile)
local DevTestProfile = require(Server.Profile.DevTestProfile)
local MatchAdmission = require(Server.Platform.MatchAdmission)
local PlaceConfig = require(Server.Platform.Roblox.PlaceConfig)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)
local PlatformRuntime = require(Server.Platform.PlatformRuntime)

local DEV_UNIVERSE = 10770745836
local PROD_UNIVERSE = 10771775715
local DEVELOPER = 1400765970
local BASE = LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil)

local function withEnv(entry: { [string]: any }): LiveConfig.Config
	return LiveConfig.withEnvironment(BASE, PlaceDirectory.matchEnvironment(entry :: any))
end

local DEV = withEnv({ name = "private-dev", places = {}, devRankedMinPlayers = 1 })
local PROD_WITH_KEY = withEnv({ name = "production", places = {}, devRankedMinPlayers = 1 })

local function solo(queue: RankedQueue.Queue, userId: number, at: number)
	local eligibility = { eligible = true, failed = {} }
	RankedQueue.enqueue(queue, {
		userId = userId,
		members = { userId },
		modeId = "keep_the_pumpkin",
		mmr = 1000,
		eligibility = { [userId] = eligibility } :: any,
	}, at)
end

local function port(profile: any, readOnly: boolean?)
	local self: any = { commits = 0 }
	self.get = function(_userId: number)
		return profile, readOnly == true
	end
	self.update = function(_userId: number, mutate: (any) -> any)
		if readOnly then
			return false, nil
		end
		return true, mutate(profile)
	end
	self.commit = function(_userId: number)
		self.commits += 1
		return true
	end
	return self
end

return {
	["PlaceConfig: the private dev universe declares devRankedMinPlayers; production never"] = function()
		local dev = PlaceDirectory.environmentFor(PlaceConfig, DEV_UNIVERSE) :: any
		local prod = PlaceDirectory.environmentFor(PlaceConfig, PROD_UNIVERSE) :: any
		Expect.equal(dev.devRankedMinPlayers, 1)
		Expect.equal(prod.devRankedMinPlayers, nil)
		Expect.equal(
			(PlaceDirectory.matchEnvironment(dev) :: any).devRankedMinPlayers,
			1,
			"honoured in private dev"
		)
		Expect.equal((PlaceDirectory.matchEnvironment(prod) :: any).devRankedMinPlayers, nil)
	end,

	["devRankedMinPlayers is ignored outside private dev"] = function()
		for _, name in { "production", "staging", "PRIVATE-DEV" } do
			local env = PlaceDirectory.matchEnvironment({
				name = name,
				places = {},
				devRankedMinPlayers = 1,
			} :: any) :: any
			Expect.equal(env.devRankedMinPlayers, nil, name)
		end
		-- Even a hand-built environment that names it outside private dev changes nothing.
		local forged = LiveConfig.withEnvironment(
			BASE,
			{ name = "production", devRankedMinPlayers = 1 } :: any
		)
		Expect.equal(RankedQueue.lobbyMin(forged), BASE.settings.ranked.lobbyMin)
		Expect.equal(RankedQueue.lobbyMin(PROD_WITH_KEY), BASE.settings.ranked.lobbyMin)
		local queue = RankedQueue.new()
		solo(queue, 1, 0)
		Expect.equal(#RankedQueue.formMatches(queue, "keep_the_pumpkin", forged, 10000), 0)
		Expect.equal(#RankedQueue.formMatches(queue, "keep_the_pumpkin", BASE, 10000), 0)
	end,

	["private dev: a lobby of one forms after a short wait and starts with one"] = function()
		local minimum, wait = RankedQueue.lobbyMin(DEV)
		Expect.equal(minimum, 1)
		Expect.equal(wait, RankedQueue.DEV_FILL_SECONDS)
		local queue = RankedQueue.new()
		solo(queue, 7, 100)
		Expect.equal(
			#RankedQueue.formMatches(queue, "keep_the_pumpkin", DEV, 100 + wait - 1),
			0,
			"not before the wait"
		)
		local formed = RankedQueue.formMatches(queue, "keep_the_pumpkin", DEV, 100 + wait)
		Expect.equal(#formed, 1)
		Expect.deepEqual(formed[1].players, { 7 })
		local reserved =
			RankedQueue.reserve(formed[1], "m-dev-solo-01", "crooked_suburb", "S1", DEV)
		Expect.equal(reserved.minPlayersToStart, 1)
		local roster = RankedRoster.new(reserved, 0)
		RankedRoster.arrive(roster, 7, 1)
		Expect.equal(RankedRoster.startDecision(roster, 1), "start")
	end,

	["private dev end to end: Hub queue → reserved Match server whose roster starts with one"] = function()
		local clock = Fakes.clock()
		local stores = Fakes.stores(clock)
		local reservations = Fakes.reservations()
		local hub = Fakes.platform({
			clock = clock,
			stores = stores,
			reservations = reservations,
			jobId = "hub-dev",
			idPrefix = "hub-dev-",
		})
		hub.server.live = DEV
		hub.join(1, Fakes.rankedReady)
		Expect.truthy(hub.request(1, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		clock.advance(RankedQueue.DEV_FILL_SECONDS)
		PlatformRuntime.tick(hub.server)
		Expect.equal(#hub.ctx.teleport.calls, 1, "one developer travels alone")
		local match = Fakes.platform({
			clock = clock,
			stores = stores,
			reservations = reservations,
			jobId = "match-dev",
			idPrefix = "match-dev-",
			role = "Match",
		})
		local state = MatchAdmission.identify(match.ctx, "psid-1", DEV) :: MatchAdmission.State
		local roster = state.roster :: RankedRoster.Roster
		Expect.equal(roster.config.minPlayersToStart, 1)
		Expect.truthy(MatchAdmission.arrive(match.ctx, state, 1, DEV).admit)
		Expect.equal(RankedRoster.startDecision(roster, clock.now()), "start")
		-- The same queue in production rules never forms a lobby of one.
		local prodHub = Fakes.platform({ jobId = "hub-prod", idPrefix = "hub-prod-" })
		prodHub.server.live = PROD_WITH_KEY
		prodHub.join(2, Fakes.rankedReady)
		Expect.truthy(prodHub.request(2, "ranked.queue", { modeId = "keep_the_pumpkin" }).ok)
		for _ = 1, 12 do
			prodHub.ctx.clock.advance(10)
			PlatformRuntime.tick(prodHub.server)
		end
		Expect.equal(#prodHub.ctx.teleport.calls, 0)
	end,

	["a match under the rated minimum is UNRATED: no rating, no placement, exactly once"] = function()
		for _, size in { 1, 2, RankedMath.CONFIG.MIN_LOBBY - 1 } do
			local entries = {}
			for userId = 1, size do
				table.insert(entries, Fixtures.entry(userId, { score = 50 - userId }))
			end
			local result = MatchResult.freeze(
				Fixtures.result("Ranked", entries, { matchId = "m-unrated-" .. size .. "-0001" })
			)
			local profile = ProfileSchema.default()
			profile.Ranked.PlacementsPlayed = 2
			local summary = MatchSettlement.settle(
				profile,
				result,
				1,
				{ level = 12, graduated = true },
				{ mmrByUser = {} },
				1
			)
			local line = summary.ranked :: MatchSettlement.RankedLine
			Expect.falsy(line.rated, "size " .. size)
			Expect.equal(line.reason, "smallLobby")
			Expect.equal(line.delta, 0)
			Expect.equal(profile.Ranked.MMR, 1000)
			Expect.equal(profile.Ranked.PlacementsPlayed, 2, "not a placement")
			Expect.equal(profile.Ranked.Matches, 0)
			Expect.equal(profile.Ranked.Rank, "Unranked")
			Expect.equal(profile.Ranked.SeasonId, "S1")
			Expect.equal(profile.MatchHistory[1].RatingDelta, 0)
			-- Exactly once: a replay applies nothing.
			local again = MatchSettlement.settle(
				profile,
				result,
				1,
				{ level = 12, graduated = true },
				{ mmrByUser = {} },
				2
			)
			Expect.truthy(again.alreadySettled)
			Expect.equal(again.ranked, nil)
			-- The results slip says so plainly.
			local view = ResultsViews.forPlayer(result, 1, "local", summary)
			local slip = RankedView.result(view :: any) :: RankedView.Result
			Expect.equal(slip.stamp, "Not rated")
			Expect.equal(slip.line, "Not rated: fewer than 4 players. Rank unchanged.")
			Expect.equal(slip.delta, "±0")
		end
	end,

	["/spk test-ranked-ready parses as one word and is refused in production"] = function()
		Expect.deepEqual(DevCommands.parse("/spk test-ranked-ready"), { kind = "rankedReady" })
		Expect.deepEqual(
			DevCommands.parse("/spk test-ranked-ready 1"),
			{ kind = "help", problem = "malformed" }
		)
		local profile = ProfileSchema.default()
		local target = port(profile)
		local result = DevRankedProfile.run({
			studio = false,
			gameId = PROD_UNIVERSE,
			storeName = "datastore:" .. "x",
			port = target,
			log = function() end,
		}, DEVELOPER)
		Expect.falsy(result.ok)
		Expect.equal(result.code, "wrongUniverse")
		Expect.equal(profile.Progression.Level, 1, "nothing changed")
		Expect.equal(target.commits, 0)
		-- Private dev but not the dev scope, or not an allow-listed account: refused too.
		Expect.equal(
			DevRankedProfile.run({
				studio = false,
				gameId = DEV_UNIVERSE,
				storeName = "datastore:other",
				port = target,
				log = function() end,
			}, DEVELOPER).code,
			"wrongStore"
		)
		Expect.equal(
			DevRankedProfile.run({
				studio = false,
				gameId = DEV_UNIVERSE,
				storeName = DevTestProfile.STORE_NAME,
				port = target,
				log = function() end,
			}, 42).code,
			"notAllowListed"
		)
		Expect.equal(
			DevRankedProfile.run({
				studio = true,
				gameId = 0,
				storeName = DevTestProfile.STORE_NAME,
				port = target,
				log = function() end,
			}, DEVELOPER).code,
			"studioDurable"
		)
	end,

	["/spk test-ranked-ready opens the queue for the speaker (dev scope or Studio memory)"] = function()
		for _, deps in
			{
				{ studio = false, gameId = DEV_UNIVERSE, storeName = DevTestProfile.STORE_NAME },
				{ studio = true, gameId = 0, storeName = "memory" },
			}
		do
			local profile = ProfileSchema.default()
			Expect.falsy(RankedEligibility.check(profile, false, BASE).eligible)
			local target = port(profile)
			local result = DevRankedProfile.run({
				studio = deps.studio,
				gameId = deps.gameId,
				storeName = deps.storeName,
				port = target,
				live = BASE,
				log = function() end,
			}, DEVELOPER)
			Expect.truthy(result.ok, result.message)
			Expect.equal(result.code, "ready")
			Expect.truthy(RankedEligibility.check(profile, false, BASE).eligible)
			Expect.equal(profile.Ranked.MMR, 1000, "the rating is untouched")
			Expect.equal(profile.Ranked.PlacementsPlayed, 0)
			Expect.equal(target.commits, 1)
			local again = DevRankedProfile.run({
				studio = deps.studio,
				gameId = deps.gameId,
				storeName = deps.storeName,
				port = target,
				live = BASE,
				log = function() end,
			}, DEVELOPER)
			Expect.equal(again.code, "alreadyReady")
		end
	end,
}
