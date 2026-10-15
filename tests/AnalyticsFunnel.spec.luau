--!strict
-- The closed-playtest funnel (docs/testing/ANALYTICS_EVENTS.md): the small emits added at existing
-- server decision points (StarterChosen at tutorial completion, AllMonstersOwned, HubPlayPressed,
-- same-server CasualJoined and the Beginner flag on match_rewards) fire once, from server state
-- only, and match their contracts. Fakes.analytics fails a spec on any contract break.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local Fixtures = require(script.Parent.Fixtures)

local Shared = ReplicatedStorage.Shared
local AnalyticsEvents = require(Shared.Analytics.AnalyticsEvents)
local EconomyAnalytics = require(Shared.Analytics.EconomyAnalytics)
local MatchResult = require(Shared.Match.MatchResult)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local Onboarding = require(Shared.Onboarding.Onboarding)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local HubCasualSession = require(Server.Platform.HubCasualSession)
local RosterHandlers = require(Server.Platform.Handlers.RosterHandlers)
local TutorialSessions = require(Server.Tutorial.TutorialSessions)

local function eventsNamed(analytics: any, name: string): { { [string]: any } }
	local out = {}
	for _, event in analytics.events do
		if event.name == name then
			table.insert(out, event.payload)
		end
	end
	return out
end

local function newcomer(starter: string, level: number): any
	local profile: any = ProfileSchema.default()
	Expect.truthy(Onboarding.chooseFirstMonster(profile, starter).ok)
	profile.Progression.Level = level
	return profile
end

local function round(phase: string): HubCasualSession.Round
	return {
		matchId = "hub-round-7",
		modeId = "keep_the_pumpkin",
		mapId = "crooked_suburb",
		phase = phase :: any,
		endsAt = nil,
		liveLeft = if phase == "Live" then 200 else nil,
		joinInProgress = true,
		joinCutoff = 30,
		participants = 2,
		capacity = 16,
		minPlayers = 1,
		ready = {},
		settled = false,
	}
end

-- The First Knock to its final test, with `monster` picked.
local function finishTutorial(p: any, userId: number, monster: string)
	local session = TutorialSessions.start(p.server, userId)
	assert(session, "a session starts for a first-timer")
	local lessons = {
		"Arrived",
		"Knocked",
		"DashedThrough",
		"Grabbed",
		"QuickThrow",
		"HeavyThrow",
		"FuseBurst",
	}
	for _, event in lessons do
		assert(TutorialSessions.record(p.server, userId, event :: any).accepted, event)
	end
	assert(TutorialSessions.pick(p.server, userId, monster).ok, "pick")
	assert(TutorialSessions.record(p.server, userId, "AttackUsed" :: any).accepted, "attack")
	local final = TutorialSessions.record(p.server, userId, "BellRang" :: any, { score = 14 })
	assert(final.accepted, "final test")
end

return {
	["StarterChosen: one starter unlock, announced only once the completion is durable"] = function()
		local p = Fakes.platform({ role = "Tutorial", placeId = 104 })
		p.joinNew(1)
		finishTutorial(p, 1, "ghost")
		Expect.equal(p.ctx.analytics.count("monster_unlocked"), 0, "nothing before the commit")
		Expect.equal(TutorialSessions.complete(p.server, 1), "committed")
		for _ = 1, 3 do
			TutorialSessions.complete(p.server, 1)
		end
		local unlocks = eventsNamed(p.ctx.analytics, "monster_unlocked")
		Expect.equal(#unlocks, 1, "once, however often completion is asked")
		Expect.equal(unlocks[1].monster, "ghost")
		Expect.equal(unlocks[1].source, "starter")
		Expect.equal(p.ctx.analytics.count("tutorial_started"), 1)
		Expect.equal(p.ctx.analytics.count("tutorial_complete"), 1)
	end,

	["AllMonstersOwned: roster_completed fires with the grant that empties the locked list"] = function()
		local analytics = Fakes.analytics()
		-- Level 2 choice: monsters remain locked, so only the unlock is announced.
		local early = newcomer("ghost", 2)
		local choice = MonsterRoster.choose(early, "witch")
		Expect.truthy(choice.ok)
		RosterHandlers.announce(analytics, 1, early, choice.grants)
		Expect.equal(analytics.count("monster_unlocked"), 1)
		Expect.equal(analytics.count("roster_completed"), 0)
		-- Graduation level: the automatic sync owns the rest; the roster is complete.
		local late = newcomer("ghost", 5)
		local granted = MonsterRoster.sync(late)
		Expect.truthy(#granted > 0)
		RosterHandlers.announce(analytics, 2, late, granted)
		local done = eventsNamed(analytics, "roster_completed")
		Expect.equal(#done, 1)
		Expect.equal(done[1].userId, 2)
		Expect.equal(done[1].monsters, #MonsterRoster.launch())
		-- A sync with nothing new never repeats it.
		RosterHandlers.announce(analytics, 2, late, MonsterRoster.sync(late))
		Expect.equal(analytics.count("roster_completed"), 1)
	end,

	["HubPlayPressed: the Hub's PLAY records what it decided, never a destination"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		local result = hub.request(1, "casual.join", {})
		Expect.truthy(result.ok, tostring(result.code))
		local pressed = eventsNamed(hub.ctx.analytics, "hub_play_pressed")
		Expect.equal(#pressed, 1)
		Expect.equal(pressed[1].userId, 1)
		Expect.equal(pressed[1].ok, true)
		Expect.equal(pressed[1].outcome, result.data.state)
		Expect.equal(hub.ctx.analytics.count("teleport_started"), 0, "same server")
	end,

	["CasualJoined: an enrollment on a Hub reads as a Casual match_joined"] = function()
		local session = HubCasualSession.new()
		local open = HubCasualSession.play(session, 1, round("Loadout"))
		local enroll = open.moves[1]
		Expect.equal(enroll.kind, "enroll")
		local payload = HubCasualSession.joinedEvent(session, enroll) :: { [string]: any }
		Expect.deepEqual(AnalyticsEvents.validate("match_joined", payload), {})
		Expect.equal(payload.matchId, "hub-round-7")
		Expect.equal(payload.matchType, "Casual")
		Expect.equal(payload.joinInProgress, false)
		local late = HubCasualSession.play(session, 2, round("Live"))
		local joiner = HubCasualSession.joinedEvent(session, late.moves[1]) :: { [string]: any }
		Expect.equal(joiner.joinInProgress, true)
		Expect.equal(HubCasualSession.joinedEvent(session, late.moves[2]), nil, "not an enroll")
		Expect.equal(HubCasualSession.joinedEvent(session, { userId = 9, kind = "enroll" }), nil)
	end,

	["BeginnerRoundComplete: match_rewards carries the Beginner flag only for Yard rounds"] = function()
		local function settle(beginner: boolean): { [string]: any }
			local result = MatchResult.freeze(Fixtures.result("Casual", {
				Fixtures.entry(1, { grabs = 2, possession = 20, score = 20 }),
				Fixtures.entry(2, { grabs = 1 }),
			}, {
				matchId = if beginner then "m-yard-0001" else "m-hub-0001",
				beginner = beginner,
			}))
			local profile = ProfileSchema.default()
			local summary =
				MatchSettlement.settle(profile, result, 1, { level = 2, graduated = false }, nil, 0)
			local events = EconomyAnalytics.forSettlement(result, 1, summary)
			Expect.equal(events[1].name, "match_rewards")
			Expect.deepEqual(AnalyticsEvents.validate("match_rewards", events[1].payload), {})
			return events[1].payload
		end
		Expect.equal(settle(true).beginner, true)
		Expect.equal(settle(false).beginner, nil)
	end,

	["the funnel events carry no personal data beyond the UserId"] = function()
		for _, name in { "roster_completed", "hub_play_pressed" } do
			local contract = AnalyticsEvents.EVENTS[name]
			Expect.truthy(contract, name)
			for field in contract.fields do
				Expect.falsy(
					string.find(string.lower(field), "name") or string.find(field, "chat"),
					name .. "." .. field
				)
			end
		end
	end,
}
