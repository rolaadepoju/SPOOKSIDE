--!strict
-- Milestones, profile cards and the post-match platform step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local Milestones = require(Shared.Meta.Milestones)
local PostMatch = require(Platform.PostMatch)
local ProfileCard = require(Shared.Meta.ProfileCard)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local LIST: { Milestone } = {
	{ id = "wins_1", metric = "career.Wins", threshold = 1, rewards = { coins = 25 } },
	{
		id = "pumpkin_hour",
		metric = "career.PossessionSeconds",
		threshold = 3600,
		rewards = { coins = 100 },
	},
	{ id = "mastery_3", metric = "mastery.best", threshold = 3, rewards = { coins = 50 } },
	{
		id = "captures_10",
		metric = "mode.capture_the_pumpkin.captures",
		threshold = 10,
		rewards = { coins = 50 },
	},
} :: any
type Milestone = Milestones.Milestone

local PLAYER = { level = 10, graduated = true }

local function settled(matchType: string, id: string)
	return MatchResult.freeze(Fixtures.result(matchType, {
		Fixtures.entry(1, { score = 45, possession = 45 }),
		Fixtures.entry(2, { score = 5 }),
	}, { matchId = id }))
end

return {
	["milestones grant once from server stats, never from Custom"] = function()
		Expect.deepEqual(Milestones.validate(LIST), {})
		Expect.equal(
			#Milestones.validate(
				{ { id = "x", metric = "client.says", threshold = 1, rewards = {} } } :: any
			),
			1
		)
		local profile = ProfileSchema.default()
		Expect.deepEqual(Milestones.grantReached(profile, LIST, 0), {})
		profile.CareerStats.Wins = 1
		profile.CareerStats.PerMode.capture_the_pumpkin = { captures = 12 }
		Expect.deepEqual(Milestones.grantReached(profile, LIST, 0), { "wins_1", "captures_10" })
		Expect.deepEqual(Milestones.grantReached(profile, LIST, 1), {})
		Expect.equal(profile.Wallet.Coins, 75)
		Expect.equal(profile.Entitlements["milestone:wins_1"].Source, "milestone")
		local progress = Milestones.progress(profile, LIST)
		Expect.truthy(progress[1].granted)
		Expect.equal(progress[2].value, 0)
	end,

	["public profile cards hide private data; the owner sees wallet and RP"] = function()
		local catalog = CosmeticCatalog.new({
			{
				id = "title_rookie",
				category = "Title",
				displayName = "Rookie",
				status = "live",
				sources = {},
				starter = true,
			},
		})
		local profile = ProfileSchema.default()
		profile.Loadout.Cosmetics.Title = "title_rookie"
		profile.Wallet.Coins = 900
		profile.Ranked.MMR = 1777
		profile.CareerStats.PossessionSeconds = 7200
		profile.CareerStats.PerMonster.ghost = { Seconds = 500, Matches = 3, Wins = 1 }
		profile.CareerStats.PerMonster.witch = { Seconds = 100, Matches = 1, Wins = 0 }
		local public = ProfileCard.public(profile, catalog) :: any
		Expect.equal(public.title, "title_rookie")
		Expect.equal(public.favoriteMonster, "ghost")
		Expect.equal(public.career.possessionHours, 2)
		Expect.equal(public.coins, nil)
		Expect.equal(public.rp, nil)
		Expect.equal(public.mmr, nil)
		local own = ProfileCard.self(profile, catalog)
		Expect.equal(own.coins, 900)
		Expect.equal(own.mmr, nil)
	end,

	["query.profile: others get the public card, players elsewhere are not readable"] = function()
		local hub = Fakes.platform()
		hub.join(1, function(p)
			p.Wallet.Coins = 50
		end)
		hub.join(2)
		Expect.equal(hub.request(2, "query.profile", { targetUserId = 1 }).data.card.coins, nil)
		Expect.equal(hub.request(1, "query.profile", { targetUserId = 1 }).data.card.coins, 50)
		Expect.equal(
			hub.request(1, "query.profile", { targetUserId = 999 }).code,
			"PROFILE_NOT_READY"
		)
	end,

	["post-match: challenges, mastery, milestones and boards once; Custom does nothing"] = function()
		local env = Fakes.platform().server.env
		env.milestones = LIST
		local hub = Fakes.platform({ env = env })
		local profile = hub.join(1)
		local casual = settled("Casual", "m-post-0001")
		local summary = MatchSettlement.settle(profile, casual, 1, PLAYER, nil, 0)
		local outcome = PostMatch.apply(hub.server, casual, 1, summary.grants)
		Expect.deepEqual(outcome.milestones, { "wins_1" })
		Expect.truthy(outcome.leaderboardWrites > 0)
		Expect.equal(outcome.masteryLevel, 1)
		local again = PostMatch.apply(hub.server, casual, 1, summary.grants)
		Expect.deepEqual(again.milestones, {})
		Expect.deepEqual(again.challengesCompleted, {})

		local custom = settled("Custom", "m-post-0002")
		local customGrants =
			Eligibility.evaluate(custom, MatchResult.entryFor(custom, 1) :: any, PLAYER)
		local none = PostMatch.apply(hub.server, custom, 1, customGrants)
		Expect.deepEqual(none.milestones, {})
		Expect.equal(none.leaderboardWrites, 0)
	end,
}
