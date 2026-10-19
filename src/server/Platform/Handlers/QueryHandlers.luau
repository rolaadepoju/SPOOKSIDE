--!strict
-- query.* intents: read-only view models built from server state. They never include ledger
-- keys, MMR, access codes or other players' private data.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local BattlePass = require(Shared.Seasons.BattlePass)
local ChallengeService = require(Shared.Challenges.ChallengeService)
local DailyRewards = require(Shared.Meta.DailyRewards)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local LeaderboardPolicy = require(Shared.Leaderboards.LeaderboardPolicy)
local RankedMath = require(Shared.Ranked.RankedMath)
local LiveConfig = require(Shared.Flags.LiveConfig)
local Onboarding = require(Shared.Meta.Onboarding)
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local MonsterMastery = require(Shared.Meta.MonsterMastery)
local ProfileCard = require(Shared.Meta.ProfileCard)
local StatsViews = require(Shared.Meta.StatsViews)
local PageCache = require(script.Parent.Parent.PageCache)
local RankedEligibility = require(Shared.Routing.RankedEligibility)
local RankedSummary = require(Shared.Ranked.RankedSummary)
local PartyHandlers = require(script.Parent.PartyHandlers)
local PlatformServer = require(script.Parent.Parent.PlatformServer)

type Server = PlatformServer.Server

local QueryHandlers = {}

QueryHandlers.PAGE_SIZE = 25
QueryHandlers.FRIENDS_LIMIT = 100

-- Deep copy, so read-only views (which may roll challenge periods) never touch the real profile.
function QueryHandlers.copy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = QueryHandlers.copy(v)
	end
	return out
end

function QueryHandlers.state(server: Server, userId: number): ErrorCodes.Result
	local profile, readOnly = server.ctx.profiles.get(userId)
	if not profile then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	local now = server.ctx.clock.now()
	local facts = PlayerRouting.factsFromProfile(profile, readOnly)
	local eligibility = RankedEligibility.check(profile, readOnly, server.live)
	local pass = server.env.currentPass
	return ErrorCodes.ok({
		place = server.role,
		level = profile.Progression.Level,
		xp = profile.Progression.XP,
		coins = profile.Wallet.Coins,
		graduation = PlayerRouting.graduationStatus(facts),
		onboarding = Onboarding.snapshot(profile, readOnly, server.live),
		ranked = {
			eligible = eligibility.eligible,
			failed = eligibility.failed,
			level = eligibility.level,
			casualMatches = eligibility.casualMatches,
			rank = profile.Ranked.Rank,
			standing = RankedSummary.forProfile(profile, server.env.seasonId),
			queued = server.queued[userId] ~= nil,
		},
		party = PartyHandlers.view(PartyRegistry.partyOf(server.parties, userId)),
		daily = DailyRewards.status(profile, server.live, now),
		challenges = ChallengeService.view(QueryHandlers.copy(profile), userId, now),
		battlePass = if pass then BattlePass.progress(profile, pass) else nil,
		config = LiveConfig.clientView(server.live),
		readOnly = readOnly,
	})
end

function QueryHandlers.routes(): { [string]: any }
	return {
		["query.state"] = {
			bucket = "query",
			handler = QueryHandlers.state,
		},
		["query.profile"] = {
			bucket = "query",
			handler = function(server: Server, userId: number, payload)
				local target = payload.targetUserId
				-- Only players on this server (their profile is loaded here); the owner sees more.
				local profile = if server.ctx.players.isHere(target)
					then server.ctx.profiles.get(target)
					else nil
				if not profile then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				local catalog = server.env.cosmetics
				local card = if target == userId
					then ProfileCard.self(profile, catalog)
					else ProfileCard.public(profile, catalog)
				-- Mastery candles lit across every monster: a number other players may see on the
				-- Social book's card (the card itself carries only the top three levels).
				local candles = 0
				for _, track in profile.MonsterMastery do
					candles += math.max(0, MonsterMastery.candlesFor(track.XP))
				end
				return ErrorCodes.ok({ card = card, candles = candles })
			end,
		},
		["query.stats"] = {
			bucket = "query",
			handler = function(server: Server, userId: number, payload)
				local profile = server.ctx.profiles.get(userId)
				if not profile then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				return ErrorCodes.ok({
					stats = StatsViews.view(profile, payload.ecosystem),
					history = StatsViews.history(profile, payload.historyLimit),
				})
			end,
		},
		["query.leaderboard"] = {
			bucket = "query",
			handler = function(server: Server, userId: number, payload)
				local key = LeaderboardPolicy.queryKey({
					boardId = payload.boardId,
					window = payload.window,
					scope = payload.scope,
					modeId = payload.modeId,
					seasonId = payload.seasonId,
				}, server.ctx.clock.now())
				if not key then
					return ErrorCodes.fail("REQUEST_INVALID")
				end
				local rows: { { userId: number, value: number } } = {}
				if payload.scope == "friends" then
					local okFriends, friends = server.ctx.friends.list(userId)
					if not okFriends then
						return ErrorCodes.fail("SERVICE_UNAVAILABLE")
					end
					local ids = { userId }
					for index = 1, math.min(#friends, QueryHandlers.FRIENDS_LIMIT) do
						table.insert(ids, friends[index])
					end
					local okScores, scores = server.ctx.leaderboards.scores(key, ids)
					if not okScores then
						return ErrorCodes.fail("SERVICE_UNAVAILABLE")
					end
					for id, value in scores do
						table.insert(rows, { userId = id, value = value })
					end
					table.sort(rows, function(a, b)
						if a.value ~= b.value then
							return a.value > b.value
						end
						return a.userId < b.userId
					end)
				else
					local now = server.ctx.clock.now()
					local cacheKey = key .. "#" .. (payload.page or 1)
					local cached = PageCache.get(server.pages, cacheKey, now)
					if cached then
						rows = cached
					else
						local okRead, page = server.ctx.leaderboards.read(
							key,
							QueryHandlers.PAGE_SIZE,
							payload.page or 1
						)
						if not okRead then
							return ErrorCodes.fail("SERVICE_UNAVAILABLE")
						end
						rows = page
						PageCache.put(server.pages, cacheKey, page, now)
					end
				end
				-- The Ranked rating is private (never sent to another player): its board answers each row's
				-- visible rank name, in the board's order, with no number.
				if payload.boardId == "ranked_rating" then
					local shown = {}
					for _, row in rows do
						table.insert(shown, {
							userId = row.userId,
							rank = RankedMath.rankFor(row.value),
						})
					end
					return ErrorCodes.ok({ rows = shown, page = payload.page or 1, ranked = true })
				end
				return ErrorCodes.ok({ rows = rows, page = payload.page or 1 })
			end,
		},
	}
end

return table.freeze(QueryHandlers)
