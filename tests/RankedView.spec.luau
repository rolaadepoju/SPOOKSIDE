--!strict
-- The Ranked view models (UX/RankedView): the Hub's Ranked tab and the results rank slip.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)
local RankedMath = require(Shared.Ranked.RankedMath)
local RankedView = require(Shared.UX.RankedView)

local function hub(overrides: { [string]: any }?): { [string]: any }
	local ranked: { [string]: any } = {
		eligible = true,
		failed = {},
		level = { current = 12, target = 10 },
		casualMatches = { current = 10, target = 10 },
		standing = {
			rank = "Unranked",
			peakRank = "Unranked",
			placementsPlayed = 2,
			placementsTotal = 5,
			placed = false,
			matches = 2,
			wins = 1,
			topFinishes = 2,
			seasonId = "S1",
			seasonName = "Haunted Harvest",
		},
		queue = { state = "idle" },
	}
	for key, value in overrides or {} do
		ranked[key] = value
	end
	return {
		ranked = ranked,
		actions = {
			["ranked.queue"] = { enabled = ranked.eligible == true, code = nil },
			["ranked.cancel"] = { enabled = false, code = "QUEUE_NOT_JOINED" },
		},
	}
end

return {
	["every rung has its uploaded badge; Unranked keeps the ink badge"] = function()
		for _, rung in RankedMath.LADDER do
			Expect.truthy(RankedView.BADGES[rung.key] ~= nil, rung.key)
		end
		Expect.truthy(RankedView.BADGES.rank_unranked ~= nil)
		local count = 0
		for _ in RankedView.BADGES do
			count += 1
		end
		Expect.equal(count, #RankedMath.LADDER + 1, "one entry per rung, plus Unranked")
		local gold = RankedView.badge("Gold II")
		Expect.equal(gold.label, "GOLD II")
		Expect.equal(gold.short, "G2")
		Expect.equal(gold.key, "rank_gold_2")
		Expect.equal(gold.image, "rbxassetid://" .. RankedView.BADGES.rank_gold_2)
		for _, rung in RankedMath.LADDER do
			Expect.truthy(RankedView.BADGES[rung.key] > 0, rung.key .. " is uploaded")
		end
		Expect.equal(RankedView.BADGES.rank_unranked, 0, "no Unranked art: the ink ? stays")
		Expect.equal(RankedView.badge("Gold III").short, "G3", "III is the entry division")
		Expect.equal(RankedView.badge("Gold III").key, "rank_gold_3")
		Expect.equal(RankedView.badge("Master").short, "M")
		Expect.equal(RankedView.badge("Nightmare").short, "N")
		local legend = RankedView.badge("Spookside Legend")
		Expect.equal(legend.short, "L")
		Expect.equal(legend.key, "rank_spookside_legend")
		Expect.equal(legend.label, "SPOOKSIDE LEGEND")
		Expect.equal(legend.tier, "Spookside Legend")
		Expect.equal(RankedView.badge("Unranked").key, "rank_unranked")
		Expect.equal(RankedView.badge("Unranked").short, "?")
		for _, gone in { "Haunted", "Crowned" } do
			Expect.equal(RankedView.badge(gone).rank, "Unranked", "old ladder names are not ranks")
		end
	end,

	["an uploaded id turns the ink badge into the art"] = function()
		local ids = table.clone(RankedView.BADGES)
		ids.rank_gold_2 = 12345
		ids.rank_gold_3 = 0
		Expect.equal(RankedView.badge("Gold II", ids).image, "rbxassetid://12345")
		Expect.equal(
			RankedView.badge("Gold III", ids).image,
			nil,
			"an id-0 rung stays an ink badge"
		)
	end,

	["locked: the checklist and no queue"] = function()
		local view = RankedView.hub(hub({ eligible = false, failed = { "level" } }))
		Expect.truthy(view.locked)
		Expect.truthy(#view.checklist > 0)
		Expect.falsy(view.action.enabled)
	end,

	["unranked: placements n / 5 and QUEUE"] = function()
		local view = RankedView.hub(hub())
		Expect.falsy(view.locked)
		Expect.equal(view.badge.label, "UNRANKED")
		Expect.equal(view.placements, "Placements 2 / 5")
		Expect.equal(view.progress, nil)
		Expect.equal(view.season, "Season: Haunted Harvest")
		Expect.equal(view.action.intent, "ranked.queue")
		Expect.truthy(view.action.enabled)
		Expect.equal(view.record, "2 matches · 1 win · 2 top 3")
	end,

	["placed: progress through the division"] = function()
		local view = RankedView.hub(hub({
			standing = {
				rank = "Gold II",
				placed = true,
				placementsPlayed = 5,
				placementsTotal = 5,
				progress = { into = 12, span = 50, fraction = 0.24 },
				nextRank = "Gold III",
				matches = 0,
			},
		}))
		Expect.equal(view.badge.label, "GOLD II")
		Expect.equal(view.placements, nil)
		Expect.equal(view.progress, 0.24)
		Expect.equal(view.progressText, "12 / 50 to GOLD III")
	end,

	["searching: CANCEL with the time in queue; a push overrides a stale snapshot"] = function()
		local view = RankedView.hub(hub({ queue = { state = "searching", since = 1000 } }))
		Expect.truthy(view.searching)
		Expect.equal(view.action.intent, "ranked.cancel")
		Expect.truthy(view.action.enabled)
		Expect.equal(RankedView.elapsed(view.since, 1067), "In queue 1:07")
		local pushed = RankedView.hub(hub(), { state = "searching", since = 500 })
		Expect.truthy(pushed.searching)
		local found = RankedView.hub(hub(), { state = "matchFound" })
		Expect.truthy(found.matched)
		Expect.falsy(found.action.enabled)
	end,

	["results slip: delta, place and the rank moment"] = function()
		Expect.equal(RankedView.result({ ranked = nil }), nil)
		local promoted = RankedView.result({
			ranked = {
				rated = true,
				delta = 16,
				placement = 1,
				lobbySize = 8,
				newRank = "Gold III",
				oldRank = "Gold II",
				change = "promoted",
				inPlacements = false,
			},
		}) :: RankedView.Result
		Expect.equal(promoted.delta, "+16")
		Expect.equal(promoted.placement, "1st of 8")
		Expect.equal(promoted.stamp, "Promoted")
		Expect.equal(promoted.badge.label, "GOLD III")
		local placement = RankedView.result({
			ranked = {
				rated = true,
				delta = -9,
				placement = 6,
				lobbySize = 8,
				newRank = "Unranked",
				inPlacements = true,
				placementsPlayed = 3,
				placementsTotal = 5,
			},
		}) :: RankedView.Result
		Expect.equal(placement.delta, "−9")
		Expect.equal(placement.line, "Placement 3 / 5")
		Expect.equal(placement.stamp, nil)
		local placed = RankedView.result({
			ranked = { rated = true, delta = 30, newRank = "Platinum I", change = "placed" },
		}) :: RankedView.Result
		Expect.equal(placed.stamp, "Ranked!")
		local unrated = RankedView.result({
			ranked = { rated = false, delta = 0, newRank = "Unranked" },
		}) :: RankedView.Result
		Expect.equal(unrated.delta, "±0")
		Expect.equal(unrated.line, "Not rated: fewer than 4 players. Rank unchanged.")
		Expect.equal(unrated.stamp, "Not rated")
	end,
}
