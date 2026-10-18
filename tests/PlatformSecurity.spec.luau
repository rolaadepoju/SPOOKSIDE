--!strict
-- Adversarial regressions: what a malicious client (or a forged teleport) might try.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)
local Fakes = require(script.Parent.Fakes)

local ArrivalRouter = require(Platform.ArrivalRouter)
local CustomStore = require(Platform.CustomStore)
local Eligibility = require(Shared.Match.Eligibility)
local LeaderboardWriter = require(Platform.LeaderboardWriter)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchAdmission = require(Platform.MatchAdmission)
local MatchResult = require(Shared.Match.MatchResult)
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local PartyTravel = require(Platform.PartyTravel)
local PlatformRuntime = require(Platform.PlatformRuntime)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local LIVE = LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil)

local function shared()
	local clock = Fakes.clock()
	return { clock = clock, stores = Fakes.stores(clock), reservations = Fakes.reservations() }
end

local function on(backend: any, jobId: string, role: string?)
	return Fakes.platform({
		clock = backend.clock,
		stores = backend.stores,
		reservations = backend.reservations,
		jobId = jobId,
		idPrefix = jobId .. "-",
		role = role,
	})
end

return {
	["no intent accepts authoritative values (XP, Coins, RP, level, membership, ownership, places)"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		local forged = {
			{ "reward.daily", { coins = 99999 } },
			{ "reward.premium", { kind = "monthly", premium = true } },
			{ "reward.group", { rewardId = "founding", member = true, rank = 255 } },
			{ "reward.battlePass", { tier = 1, track = "premium", premiumOwned = true } },
			{ "ranked.queue", { modeId = "keep_the_pumpkin", level = 50, mmr = 9999 } },
			{ "casual.join", { placeId = 1, accessCode = "X" } },
			{ "custom.join", { code = "KTP-7XQ4", accessCode = "ACCESS-1" } },
			{ "query.state", { userId = 2 } },
		}
		for _, case in forged do
			Expect.equal(hub.request(1, case[1], case[2]).code, "REQUEST_INVALID", case[1])
		end
		Expect.equal(hub.ctx.profiles.get(1).Wallet.Coins, 0)
	end,

	["a forged party id in teleport data cannot hijack a travelling party"] = function()
		local backend = shared()
		local origin = on(backend, "hub-a")
		origin.join(1)
		origin.join(2)
		local invite = origin.request(1, "party.invite", { targetUserId = 2 })
		origin.request(2, "party.accept", { partyId = invite.data.party.partyId })
		local party = PartyRegistry.partyOf(origin.server.parties, 1) :: PartyRegistry.Party
		PartyTravel.depart(origin.ctx, party)
		-- An outsider lands on another Hub claiming that party id.
		local elsewhere = on(backend, "hub-x")
		elsewhere.join(66)
		PlatformRuntime.playerAdded(elsewhere.server, 66, party.partyId)
		Expect.equal(PartyRegistry.partyOf(elsewhere.server.parties, 66), nil)
		-- The real members still rebuild it at the real destination.
		local destination = on(backend, "hub-b")
		destination.join(1)
		destination.join(2)
		PlatformRuntime.playerAdded(destination.server, 1, party.partyId)
		PlatformRuntime.playerAdded(destination.server, 2, party.partyId)
		local rebuilt = PartyRegistry.partyOf(destination.server.parties, 2) :: PartyRegistry.Party
		Expect.deepEqual(rebuilt.members, { 1, 2 })
		Expect.equal(rebuilt.leaderUserId, 1)
	end,

	["a Custom never admits more than its maxPlayers, even past the seat holds"] = function()
		local backend = shared()
		local hub = on(backend, "hub-a")
		hub.join(1)
		local created = hub.request(
			1,
			"custom.create",
			{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena", maxPlayers = 2 } }
		)
		local _, record = hub.ctx.stores.customs.get("c:" .. created.data.code)
		local match = on(backend, "match-1", "Match")
		local state =
			MatchAdmission.identify(match.ctx, record.privateServerId, LIVE) :: MatchAdmission.State
		Expect.truthy(MatchAdmission.arrive(match.ctx, state, 1, LIVE).admit)
		Expect.truthy(MatchAdmission.arrive(match.ctx, state, 2, LIVE).admit)
		Expect.falsy(MatchAdmission.arrive(match.ctx, state, 3, LIVE).admit) -- someone with the access code
	end,

	["Casual disconnects never yank a rejoining player back; the match book still lets them return"] = function()
		local backend = shared()
		local hub = on(backend, "hub-a")
		hub.join(1, Fakes.rankedReady)
		hub.dedicatedCasual(1, {})
		local match = on(backend, "match-1", "Match")
		local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
		MatchAdmission.arrive(match.ctx, state, 1, LIVE)
		state.phase = "Live"
		MatchAdmission.leave(match.ctx, state, 1, LIVE)
		local router = on(backend, "router-1", "Router")
		router.join(1, Fakes.rankedReady)
		Expect.equal(ArrivalRouter.decide(router.ctx, 1, "Router").purpose, "toHub")
		Expect.truthy(MatchAdmission.arrive(match.ctx, state, 1, LIVE).reconnect)
	end,

	["state queries never write to the profile"] = function()
		local hub = Fakes.platform()
		local profile = hub.join(1)
		profile.Challenges.Daily.PeriodId = "d1"
		profile.Challenges.Daily.Progress.x = 3
		Expect.truthy(hub.request(1, "query.state", {}).ok)
		Expect.equal(profile.Challenges.Daily.PeriodId, "d1")
		Expect.equal(profile.Challenges.Daily.Progress.x, 3)
		Expect.falsy(hub.ctx.profiles.dirty[1])
	end,

	["closing a Custom frees the host to create another"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		-- CREATE sends the host to their lobby; here that trip fails, so they are still in the Hub.
		hub.ctx.teleport.fail = true
		local first = hub.request(
			1,
			"custom.create",
			{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" } }
		)
		Expect.equal(
			hub.request(
				1,
				"custom.create",
				{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" } }
			).code,
			"CUSTOM_HOST_LIMIT"
		)
		CustomStore.heartbeat(hub.ctx, first.data.code, "closed", 0, nil, LIVE)
		hub.ctx.clock.advance(20) -- past the create rate limit
		Expect.truthy(
			hub.request(
				1,
				"custom.create",
				{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" } }
			).ok
		)
	end,

	["leaderboards: Custom results write nothing; official results write their ecosystems"] = function()
		local hub = Fakes.platform()
		local profile = ProfileSchema.default()
		local custom = MatchResult.freeze(
			Fixtures.result("Custom", { Fixtures.entry(1, { score = 45 }), Fixtures.entry(2) })
		)
		local player = { level = 10, graduated = true }
		local grants = Eligibility.evaluate(custom, MatchResult.entryFor(custom, 1) :: any, player)
		Expect.deepEqual(
			{ LeaderboardWriter.submit(hub.ctx, custom, 1, grants, profile) },
			{ 0, 0 }
		)
		local casual = MatchResult.freeze(
			Fixtures.result(
				"Casual",
				{ Fixtures.entry(1, { score = 45, possession = 45 }), Fixtures.entry(2) }
			)
		)
		local casualGrants =
			Eligibility.evaluate(casual, MatchResult.entryFor(casual, 1) :: any, player)
		local done, total = LeaderboardWriter.submit(hub.ctx, casual, 1, casualGrants, profile)
		Expect.truthy(total > 0)
		Expect.equal(done, total)
		Expect.equal(hub.ctx.leaderboards.boards["lb:career_wins:allTime:all"][1], 1)
	end,

	["nobody can reach a closed or unregistered match server"] = function()
		local backend = shared()
		local match = on(backend, "match-1", "Match")
		Expect.equal(MatchAdmission.identify(match.ctx, "", LIVE), nil)
		Expect.equal(MatchAdmission.identify(match.ctx, "psid-404", LIVE), nil)
	end,

	["Custom spectators fill seats above the player cap, never past 16, only when enabled"] = function()
		local backend = shared()
		local hub = on(backend, "hub-a")
		hub.join(1)
		local created = hub.request(1, "custom.create", {
			config = {
				modeId = "keep_the_pumpkin",
				mapId = "greybox_arena",
				maxPlayers = 2,
				spectatorsEnabled = true,
			},
		})
		local code = created.data.code
		for id = 20, 40 do
			hub.join(id)
		end
		Expect.truthy(hub.request(20, "custom.join", { code = code, spectate = true }).ok)
		local _, record = hub.ctx.stores.customs.get("c:" .. code)
		local match = on(backend, "match-1", "Match")
		local state =
			MatchAdmission.identify(match.ctx, record.privateServerId, LIVE) :: MatchAdmission.State
		Expect.falsy(MatchAdmission.arrive(match.ctx, state, 1, LIVE).spectator)
		Expect.falsy(MatchAdmission.arrive(match.ctx, state, 2, LIVE).spectator)
		local seated = 0
		for id = 20, 40 do
			local admission = MatchAdmission.arrive(match.ctx, state, id, LIVE)
			if admission.admit then
				Expect.truthy(admission.spectator)
				seated += 1
			end
		end
		Expect.equal(seated, 14) -- 2 players + 14 spectators = 16
		-- Without the option, spectating is refused at the code.
		hub.join(50)
		local plain = hub.request(
			50,
			"custom.create",
			{ config = { modeId = "keep_the_pumpkin", mapId = "greybox_arena" } }
		)
		hub.join(51)
		Expect.equal(
			hub.request(51, "custom.join", { code = plain.data.code, spectate = true }).code,
			"CUSTOM_NO_SPECTATORS"
		)
	end,
}
