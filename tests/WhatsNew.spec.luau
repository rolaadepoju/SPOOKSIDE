--!strict
-- What's New (Onboarding/WhatsNew, UX/WhatsNewView, query.hub arrival.whatsNew, hub.whatsNewSeen):
-- offered once on the Yard and the Hub, never before the First Knock or the graduation welcome,
-- the dismissal persists and is versioned by id, and the Yard version leads nowhere it should not.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local WhatsNew = require(Shared.Onboarding.WhatsNew)
local WhatsNewView = require(Shared.UX.WhatsNewView)

local ID = WhatsNew.CURRENT_ID

local function arrival(platform: any, userId: number): any
	return platform.request(userId, "query.hub").data.arrival.whatsNew
end

local function graduate(p: any)
	p.Progression.Level = 6
	p.Beginner.Graduated = true
end

return {
	["Hub: offered once to a graduate; the dismissal is remembered across joins"] = function()
		local hub = Fakes.platform()
		local profile: any = hub.join(1, graduate)
		local offer = arrival(hub, 1)
		Expect.truthy(offer.show)
		Expect.truthy(offer.available)
		Expect.equal(offer.id, ID)
		Expect.truthy(hub.request(1, "hub.whatsNewSeen", { id = ID }).ok)
		Expect.equal(typeof(profile.Onboarding.AnnouncementsSeen[ID]), "number")
		Expect.equal(arrival(hub, 1).show, false, "not again")
		Expect.truthy(arrival(hub, 1).available, "still reopenable")
		Expect.truthy(hub.request(1, "hub.whatsNewSeen", { id = ID }).ok, "idempotent")
		-- A rejoin reads the saved profile: still dismissed.
		local again = Fakes.platform()
		again.join(1, function(p)
			graduate(p)
			p.Onboarding.AnnouncementsSeen = table.clone(profile.Onboarding.AnnouncementsSeen)
		end)
		Expect.equal(arrival(again, 1).show, false)
	end,

	["Hub: not before the graduation welcome is done"] = function()
		local hub = Fakes.platform()
		hub.join(2, function(p)
			p.Progression.Level = 5
			p.Beginner.Graduated = false
		end)
		Expect.equal(arrival(hub, 2).show, false)
	end,

	["Yard: offered after the First Knock; never before it"] = function()
		local yard = Fakes.platform({ role = "Beginner" })
		yard.join(3, function(p)
			p.Progression.Level = 2
		end)
		Expect.truthy(arrival(yard, 3).show, "the Yard after the tutorial")
		Expect.truthy(yard.request(3, "hub.whatsNewSeen", { id = ID }).ok)
		Expect.equal(arrival(yard, 3).show, false)
		local fresh = Fakes.platform({ role = "Beginner" })
		fresh.ctx.profiles.addNew(4) -- the First Knock not played yet
		local facts = WhatsNew.factsFromProfile(fresh.ctx.profiles.get(4), "Beginner", false)
		Expect.falsy(WhatsNew.eligible(facts), "never during the tutorial or the starter pick")
	end,

	["never on the Tutorial, Router or Match places"] = function()
		for _, role in { "Tutorial", "Router", "Match" } do
			local facts = {
				role = role,
				readOnly = false,
				tutorialDone = true,
				graduated = true,
				seen = false,
			}
			Expect.falsy(WhatsNew.eligible(facts), role)
		end
	end,

	["a read-only profile is not offered it and records nothing"] = function()
		local hub = Fakes.platform()
		local profile: any = hub.join(5, graduate)
		hub.ctx.profiles.readOnly[5] = true
		Expect.equal(arrival(hub, 5).show, false)
		Expect.equal(hub.request(5, "hub.whatsNewSeen", { id = ID }).code, "NOT_AVAILABLE_HERE")
		Expect.equal(profile.Onboarding.AnnouncementsSeen, nil)
	end,

	["an old or unknown id changes nothing; a later id keeps earlier dismissals"] = function()
		local hub = Fakes.platform()
		local profile: any = hub.join(6, graduate)
		Expect.equal(
			hub.request(6, "hub.whatsNewSeen", { id = "something_else" }).code,
			"NOT_AVAILABLE_HERE"
		)
		Expect.equal(profile.Onboarding.AnnouncementsSeen, nil)
		profile.Onboarding.AnnouncementsSeen = { older_announcement = 100 }
		Expect.truthy(WhatsNew.markSeen(profile, ID, 200))
		Expect.equal(profile.Onboarding.AnnouncementsSeen.older_announcement, 100)
		Expect.equal(profile.Onboarding.AnnouncementsSeen[ID], 200)
		Expect.falsy(WhatsNew.markSeen(profile, ID, 300), "once")
	end,

	["Hub content: the launch cards, real prices, premium never sold as power"] = function()
		local state = {
			battlePass = { tiers = {}, endsAt = 1796140800 },
			store = { preview = true },
		}
		local view = WhatsNewView.build(state, 1796140800 - 40 * 86400 - 16 * 3600, "hub")
		local ids = {}
		for _, card in view.cards do
			table.insert(ids, card.id)
		end
		Expect.deepEqual(
			ids,
			{ "season", "capture", "lasttrain", "trunk", "style", "mastery", "ranked" }
		)
		local season = view.cards[1]
		Expect.equal(season.title, "Midnight Mail")
		Expect.truthy(season.hero)
		Expect.equal(
			season.extra,
			"Season ends in 40d 16h · Ends December 1 at 10 AM CST",
			"the same countdown as the Pass Book"
		)
		Expect.truthy(string.find(season.line, "399 Robux", 1, true))
		Expect.truthy(string.find(season.line, "never faster progress or power", 1, true))
		Expect.equal((season.button :: any).target, "pass")
		Expect.equal(view.cards[4].kicker, "350 Coins")
		Expect.equal((view.cards[4].button :: any).target, "store")
		Expect.equal(view.primary, "Play")
	end,

	["Hub doors appear only where the Hub view opens them"] = function()
		local view = WhatsNewView.build({}, 0, "hub")
		Expect.equal(view.cards[1].button, nil, "no running pass, no pass door")
		Expect.equal(view.cards[4].button, nil, "no store flag, no Shop door")
		Expect.equal(view.cards[1].extra, WhatsNewView.SEASON_END_TEXT)
	end,

	["Yard content: shorter, PLAY first, no Shop, Ranked or pass door"] = function()
		local state =
			{ battlePass = { tiers = {}, endsAt = 1796140800 }, store = { preview = true } }
		local view = WhatsNewView.build(state, 1796140800 - 86400, "yard")
		Expect.equal(#view.cards, 3)
		for _, card in view.cards do
			Expect.equal(card.button, nil, card.id .. " has no door from the Yard")
			Expect.falsy(card.id == "ranked" or card.id == "trunk", card.id)
		end
		Expect.equal(view.primary, "Play")
	end,
}
