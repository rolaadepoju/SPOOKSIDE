--!strict
-- Solo / practice rounds (owner decision 2026-10-18): a lone Casual player may start Keep the
-- Pumpkin after a short wait, but a round only rewards when it was CONTESTED (two active
-- finishers). Uncontested rounds are practice and grant nothing, except Yard onboarding: Account
-- XP toward graduation, capped at Level 5, and nothing else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local Eligibility = require(Shared.Match.Eligibility)
local GateTicketView = require(Shared.UX.GateTicketView)
local MatchLifecycle = require(Shared.Match.MatchLifecycle)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PostMatch = require(Platform.PostMatch)
local PostmatchView = require(Shared.UX.PostmatchView)
local Progression = require(Shared.Profile.Progression)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local ResultsViews = require(Shared.UX.ResultsViews)

local GRADUATE = { level = 8, graduated = true }
local YARD_L2 = { level = 2, graduated = false }

local ACTIVE = { score = 30, possession = 30, grabs = 2 }

local function facts(players: number, soloStart: boolean?): MatchLifecycle.Facts
	return {
		players = players,
		minPlayers = 2,
		allLoaded = true,
		scoreTargetReached = false,
		soloStart = soloStart,
	}
end

local function frozen(entries: { MatchResult.Entry }, overrides: { [string]: any }?)
	return MatchResult.freeze(Fixtures.result("Casual", entries, overrides))
end

local function grantsFor(result: MatchResult.Result, userId: number, player: any)
	return Eligibility.evaluate(result, MatchResult.entryFor(result, userId) :: any, player)
end

local function nothing(grants: Eligibility.Grants, label: string)
	for _, key in
		{
			"coins",
			"mastery",
			"battlePassXp",
			"challenges",
			"careerStats",
			"casualStats",
			"rankedStats",
			"rp",
			"leaderboards",
			"history",
		}
	do
		Expect.falsy((grants :: any)[key], label .. ": " .. key)
	end
end

return {
	["a lone Casual player starts after the solo wait; two players start at once"] = function()
		local alone = MatchLifecycle.new("Casual", 0)
		MatchLifecycle.advance(alone, 0, facts(1, true))
		Expect.equal(alone.phase, "Waiting")
		Expect.equal(alone.phaseEndsAt, MatchLifecycle.SOLO_WAIT_SECONDS, "the published countdown")
		MatchLifecycle.advance(alone, MatchLifecycle.SOLO_WAIT_SECONDS - 0.1, facts(1, true))
		Expect.equal(alone.phase, "Waiting")
		MatchLifecycle.advance(alone, MatchLifecycle.SOLO_WAIT_SECONDS, facts(1, true))
		Expect.equal(alone.phase, "Loadout")
		-- Alone in Loadout: the round goes on, never back to Waiting.
		MatchLifecycle.advance(alone, MatchLifecycle.SOLO_WAIT_SECONDS + 1, facts(1, true))
		Expect.equal(alone.phase, "Loadout")

		local pair = MatchLifecycle.new("Casual", 0)
		MatchLifecycle.advance(pair, 0, facts(2, true))
		Expect.equal(pair.phase, "Loadout", "the mode minimum still starts at once")
	end,

	["the solo clock restarts when the lone player leaves"] = function()
		local state = MatchLifecycle.new("Casual", 0)
		MatchLifecycle.advance(state, 0, facts(1, true))
		MatchLifecycle.advance(state, 15, facts(0, true))
		Expect.equal(state.phase, "Waiting")
		Expect.equal(state.phaseEndsAt, math.huge)
		MatchLifecycle.advance(state, 16, facts(1, true))
		MatchLifecycle.advance(state, 25, facts(1, true))
		Expect.equal(state.phase, "Waiting", "a new 20 s from 16, not the old clock")
		MatchLifecycle.advance(state, 16 + MatchLifecycle.SOLO_WAIT_SECONDS, facts(1, true))
		Expect.equal(state.phase, "Loadout")
	end,

	["no solo start without the fact, for Ranked or for a Custom"] = function()
		local plain = MatchLifecycle.new("Casual", 0)
		MatchLifecycle.advance(plain, 60, facts(1, nil))
		Expect.equal(plain.phase, "Waiting")
		local custom = MatchLifecycle.new("Custom", 0)
		MatchLifecycle.advance(custom, 60, facts(1, true))
		Expect.equal(custom.phase, "Waiting", "a Custom waits for its host")
		local ranked = MatchLifecycle.new("Ranked", 0)
		MatchLifecycle.advance(ranked, 1, facts(1, true))
		Expect.equal(ranked.phase, "Waiting", "Ranked keeps its roster minimum")
	end,

	["contested means two ACTIVE finishers: an idle or late alt never counts"] = function()
		Expect.falsy(Eligibility.contested(frozen({ Fixtures.entry(1, ACTIVE) })))
		Expect.falsy(
			Eligibility.contested(frozen({
				Fixtures.entry(1, ACTIVE),
				Fixtures.entry(2, { participation = "passive", participated = false }),
			})),
			"an alt that stood still"
		)
		Expect.falsy(
			Eligibility.contested(frozen({
				Fixtures.entry(1, ACTIVE),
				Fixtures.entry(
					2,
					{ participation = "absent", participated = false, playedSeconds = 5 }
				),
			})),
			"an alt that joined in the last seconds"
		)
		Expect.falsy(
			Eligibility.contested(frozen({
				Fixtures.entry(1, ACTIVE),
				Fixtures.entry(2, { score = 10, grabs = 1, finished = false }),
			})),
			"a second player who left early"
		)
		Expect.truthy(Eligibility.contested(frozen({
			Fixtures.entry(1, ACTIVE),
			Fixtures.entry(2, { score = 10, grabs = 1 }),
		})))
	end,

	["an uncontested Hub round is practice: zero on every channel"] = function()
		local result = frozen({ Fixtures.entry(1, ACTIVE) })
		local grants = grantsFor(result, 1, GRADUATE)
		Expect.truthy(grants.practice)
		Expect.falsy(grants.onboarding)
		Expect.falsy(grants.official)
		Expect.falsy(grants.xp)
		nothing(grants, "hub practice")
		local profile = ProfileSchema.default()
		local summary =
			MatchSettlement.settle(profile, result, 1, GRADUATE, nil, 1, { firstOfDay = true })
		Expect.equal(profile.Progression.LifetimeXP, 0)
		Expect.equal(profile.Wallet.Coins, 0)
		Expect.equal(summary.firstOfDay, nil)
		local view = ResultsViews.forPlayer(result, 1, "local", summary)
		Expect.truthy(view.practice)
		local slip = PostmatchView.rewards(view, result.matchId)
		Expect.equal(slip.title, PostmatchView.PRACTICE_TITLE)
		Expect.equal(slip.marginNote, PostmatchView.PRACTICE_NOTE)
	end,

	["the same round contested by a real second player rewards both"] = function()
		local result = frozen({
			Fixtures.entry(1, ACTIVE),
			Fixtures.entry(2, { score = 10, possession = 10, grabs = 1 }),
		})
		for _, userId in { 1, 2 } do
			local grants = grantsFor(result, userId, GRADUATE)
			Expect.falsy(grants.practice)
			Expect.truthy(grants.xp and grants.coins and grants.mastery)
		end
	end,

	["Yard onboarding: XP toward graduation only, nothing else"] = function()
		local result = frozen({ Fixtures.entry(1, ACTIVE) }, { beginner = true })
		local grants = grantsFor(result, 1, YARD_L2)
		Expect.truthy(grants.practice and grants.onboarding)
		Expect.truthy(grants.official and grants.xp)
		nothing(grants, "yard onboarding")
		local profile = ProfileSchema.default()
		profile.Progression.Level = 2
		local summary =
			MatchSettlement.settle(profile, result, 1, YARD_L2, nil, 1, { firstOfDay = true })
		Expect.truthy(profile.Progression.LifetimeXP > 0, "the Yard track moved")
		Expect.equal(profile.Wallet.Coins, 0)
		Expect.equal(summary.firstOfDay, nil, "no first-of-day bonus")
		Expect.equal(summary.mastery, nil)
		local rewards = summary.rewards :: any
		Expect.equal(rewards.coins, 0)
		Expect.equal(rewards.masteryXp, 0)
		local view = ResultsViews.forPlayer(result, 1, "local", summary)
		Expect.truthy(view.practice and view.onboarding)
		Expect.equal(
			PostmatchView.rewards(view, result.matchId).marginNote,
			PostmatchView.ONBOARDING_NOTE
		)
	end,

	["Yard onboarding XP stops exactly at Level 5"] = function()
		local result = frozen(
			{ Fixtures.entry(1, { score = 90, possession = 200, grabs = 9, steals = 4 }) },
			{ beginner = true }
		)
		local profile = ProfileSchema.default()
		profile.Progression.Level = 4
		profile.Progression.XP = Progression.xpToNext(4) - 5 -- 5 XP short of graduation
		local player = { level = 4, graduated = false }
		MatchSettlement.settle(profile, result, 1, player, nil, 1)
		Expect.equal(profile.Progression.Level, 5)
		Expect.equal(profile.Progression.XP, 0, "not one XP past the graduation level")
		Expect.equal(MatchSettlement.xpToGraduation(profile), 0)
	end,

	["from Level 5 on, uncontested rounds are pure practice (Yard and Hub)"] = function()
		local yard = frozen({ Fixtures.entry(1, ACTIVE) }, { beginner = true })
		local pending = grantsFor(yard, 1, { level = 5, graduated = false })
		Expect.truthy(pending.practice)
		Expect.falsy(pending.onboarding)
		Expect.falsy(pending.xp)
		local graduated = grantsFor(yard, 1, { level = 6, graduated = true })
		Expect.falsy(graduated.xp)
		Expect.falsy(graduated.coins)
	end,

	["Yard onboarding pays no level milestones or playtime in the post-match step"] = function()
		local yard = Fakes.platform({ role = "Beginner" })
		local profile = yard.join(1, function(p)
			p.Progression.Level = 4
			p.Progression.XP = Progression.xpToNext(4) - 5
		end)
		local result = frozen({ Fixtures.entry(1, ACTIVE) }, { beginner = true })
		local summary =
			MatchSettlement.settle(profile, result, 1, { level = 4, graduated = false }, nil, 0)
		Expect.equal(profile.Progression.Level, 5, "graduation reached through practice")
		local outcome = PostMatch.apply(yard.server, result, 1, summary.grants)
		Expect.deepEqual(outcome.milestones, {}, "milestone Coins wait for a rewarded round")
		Expect.equal(outcome.playtimeSeconds, 0)
		Expect.equal(yard.server.ctx.profiles.get(1).Wallet.Coins, 0)
	end,

	["the ticket counts down to a solo start"] = function()
		local ticket = GateTicketView.build({
			state = "queued",
			phase = "Waiting",
			soloStart = true,
			endsAt = 120,
			participants = 1,
			minPlayers = 2,
			primary = "ALREADY_ENROLLED",
		}, nil, 100)
		Expect.equal(ticket.status, "Starting in 0:20 · anyone can still join")
	end,
}
