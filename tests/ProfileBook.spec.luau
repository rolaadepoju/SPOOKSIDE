--!strict
-- The Profile book (UX/ProfileBookView): three spreads built only from the server's numbers, no
-- invented stat or title, honest empty states, bookmark stepping that stops at the covers, and a
-- layout whose bookmarks and close seal fit every validation device at touch size.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local ProfileBookView = require(Shared.UX.ProfileBookView)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local SliceFocusMaps = require(Shared.UX.SliceFocusMaps)
local UiLayout = require(Shared.UX.UiLayout)

local PLAYER = { displayName = "Rola", name = "rola_w" }

local function hubState(): { [string]: any }
	return {
		profile = {
			level = 7,
			xp = 260,
			xpToNext = 520,
			coins = 1240,
			card = {
				title = "some_title_id",
				favoriteMonster = "witch",
				career = { matches = 31, wins = 4, top3 = 12, possessionHours = 0.42 },
				recent = {
					{
						mode = "keep_the_pumpkin",
						map = "crooked_suburb",
						placement = 1,
						monster = "witch",
						matchType = "casual",
						at = 0,
					},
					{
						mode = "keep_the_pumpkin",
						map = "crooked_suburb",
						placement = 12,
						monster = "ghost",
						matchType = "casual",
						at = 0,
					},
				},
			},
		},
		locker = { roster = { equipped = "werewolf" }, loadout = { Monster = "ghost" } },
		mastery = { { monster = "werewolf", xp = 0 }, { monster = "witch", level = 4 } },
	}
end

return {
	["the keeper spread is who you are, from the server only"] = function()
		local book = ProfileBookView.build(hubState(), PLAYER)
		Expect.equal(book.loading, false)
		local keeper = book.keeper :: ProfileBookView.Keeper
		Expect.equal(keeper.name, "Rola")
		Expect.equal(keeper.handle, "@rola_w")
		Expect.equal(keeper.level, 7)
		Expect.equal(keeper.xpFraction, 0.5)
		Expect.equal(keeper.xpText, "260 / 520 XP")
		Expect.equal(keeper.coins, 1240)
		Expect.equal(keeper.monster, "werewolf", "the roster's equipped monster wins")
		Expect.equal(keeper.favorite, "Most played: Witch")
		Expect.equal((keeper :: any).title, nil, "no designed titles: never shown")
		local same = ProfileBookView.build(hubState(), { displayName = "rola_w", name = "rola_w" })
		Expect.equal((same.keeper :: ProfileBookView.Keeper).handle, nil)
	end,

	["the record spread keeps only tracked stats and real haunts"] = function()
		local record = ProfileBookView.build(hubState(), PLAYER).record
		local labels = {}
		for _, stat in record.stats do
			labels[stat.label] = stat.value
		end
		Expect.equal(labels.Matches, "31")
		Expect.equal(labels.Wins, "4")
		Expect.equal(labels["Top 3"], "12")
		Expect.equal(labels["Pumpkin held"], "25 min")
		Expect.equal(labels.Steals, nil)
		Expect.equal(#record.stats, 4)
		Expect.equal(#record.haunts, 2)
		Expect.equal(record.haunts[1].place, "1st")
		Expect.equal(record.haunts[1].top3, true)
		Expect.equal(record.haunts[1].line, "Keep the Pumpkin · The Crooked Suburb")
		Expect.equal(record.haunts[1].monster, "Witch")
		Expect.equal(record.haunts[2].place, "12th")
		Expect.equal(record.haunts[2].top3, false)
		Expect.equal(record.empty, nil)
	end,

	["the collection headline: roster of ten, candles of one hundred"] = function()
		local fresh = ProfileBookView.build({
			profile = { level = 1, xp = 0, xpToNext = 100, coins = 0, card = { career = {} } },
		}, PLAYER).collection
		Expect.equal(fresh.rosterText, "0 / 10")
		Expect.equal(fresh.candleText, "0 / 100")
		Expect.equal(fresh.rosterTotal, 10)
		Expect.equal(fresh.candleTotal, 100)

		local roster = {}
		for _, def in MonsterCatalog.playable() do
			table.insert(roster, def.id)
		end
		local state = hubState()
		state.locker = { roster = { equipped = "werewolf", owned = roster } }
		local all = ProfileBookView.build(state, PLAYER).collection
		Expect.equal(all.owned, 10)
		Expect.equal(all.rosterText, "10 / 10", "the whole launch roster")

		-- Unknown, teaser and repeated ids never count.
		state.locker = { roster = { owned = { "witch", "witch", "coming_soon_5", "nope", 7 } } }
		Expect.equal(ProfileBookView.build(state, PLAYER).collection.owned, 1)
	end,

	["candles sum across monsters and cap at ten per monster"] = function()
		local state = hubState()
		state.mastery = {
			{ monster = "werewolf", xp = 99999999 },
			{ monster = "witch", xp = 99999999 },
			{ monster = "ghost", level = 3 },
		}
		local book = ProfileBookView.build(state, PLAYER)
		Expect.equal(book.collection.lit, 22, "10 + 10 + 2 candles")
		Expect.equal(book.collection.candleText, "22 / 100")
		for _, row in book.candles.rows do
			Expect.truthy(row.lit <= 10, "ten candles at most per monster")
		end
		Expect.equal(book.candles.lit, 22)
	end,

	["the candles spread lists the built monsters against the ten-monster total"] = function()
		local candles = ProfileBookView.build(hubState(), PLAYER).candles
		Expect.equal(#candles.rows, 10)
		Expect.equal(candles.total, 100)
		local byId = {}
		for _, row in candles.rows do
			byId[row.monster] = row
		end
		Expect.equal(byId.witch.lit, 3, "an older view's level 4 = three candles")
		Expect.equal(byId.werewolf.lit, 0)
		Expect.equal(byId.skeleton.lit, 0, "never played: unlit, not missing")
		Expect.equal(candles.lit, 3)
		Expect.equal(candles.text, "3 of 100 candles lit")
	end,

	["no data: loading, and the record says it has not started"] = function()
		local book = ProfileBookView.build(nil, PLAYER)
		Expect.equal(book.loading, true)
		Expect.equal(book.keeper, nil)
		Expect.equal(#book.record.stats, 0)
		Expect.truthy(book.record.empty)
		local fresh = ProfileBookView.build({
			profile = { level = 1, xp = 0, xpToNext = 100, coins = 0, card = { career = {} } },
		}, PLAYER)
		Expect.equal(fresh.record.stats[1].value, "0")
		Expect.equal(fresh.record.empty, "No haunts yet. Press PLAY and it starts here.")
		Expect.equal((fresh.keeper :: ProfileBookView.Keeper).monster, nil)
	end,

	["ordinals and bookmark steps"] = function()
		Expect.equal(ProfileBookView.ordinal(1), "1st")
		Expect.equal(ProfileBookView.ordinal(2), "2nd")
		Expect.equal(ProfileBookView.ordinal(3), "3rd")
		Expect.equal(ProfileBookView.ordinal(11), "11th")
		Expect.equal(ProfileBookView.ordinal(13), "13th")
		Expect.equal(ProfileBookView.ordinal(22), "22nd")
		Expect.equal(ProfileBookView.step("keeper", 1), "record")
		Expect.equal(ProfileBookView.step("candles", 1), "candles", "a book does not wrap")
		Expect.equal(ProfileBookView.step("keeper", -1), "keeper")
		Expect.equal(ProfileBookView.step("candles", -1), "record")
		Expect.truthy(SliceFocusMaps.get("HUB-PROFILE"), "the book has a focus contract")
	end,

	["the book fits every device: bookmarks and close at touch size, inside, apart"] = function()
		for _, device in UiLayout.DEVICES do
			for _, setting in { 0.8, 1, 1.4 } do
				local canvas = UiLayout.canvasFor(device, setting)
				local layout = ProfileBookView.layout(canvas)
				local where = string.format("%s @%.1f", device.name, setting)
				local problems = UiLayout.problems(canvas, ProfileBookView.items(layout), true)
				Expect.equal(#problems, 0, where .. ": " .. table.concat(problems, "; "))
				local book = layout.book
				Expect.truthy(book.x >= 0 and book.x + book.w <= canvas.w + 0.5, where .. " width")
				Expect.truthy(book.y >= 0 and book.y + book.h <= canvas.h + 0.5, where .. " height")
				Expect.truthy(book.h >= 300, where .. " pages tall enough")
			end
		end
	end,

	["the Keeper page carries the equipped identity from the card, plain when absent"] = function()
		local plain = ProfileBookView.build(hubState(), PLAYER)
		local keeper = plain.keeper :: ProfileBookView.Keeper
		Expect.deepEqual(keeper.identity, {})

		local state = hubState()
		state.profile.card.identity = {
			title = { id = "title_gravedigger", name = "Gravedigger" },
			nameplate = { id = "nameplate_moth_wing", name = "Moth Wing", style = "moth_wing" },
			banner = { id = "banner_tea_stain", name = "Tea Stain", style = "tea_stain" },
			badge = { id = "badge_paper_moth", name = "Paper Moth", style = "paper_moth" },
		}
		local dressed = (ProfileBookView.build(state, PLAYER).keeper :: ProfileBookView.Keeper).identity
		Expect.equal((dressed.title :: any).name, "Gravedigger")
		Expect.equal((dressed.nameplate :: any).style, "moth_wing")
		Expect.equal((dressed.banner :: any).style, "tea_stain")
		Expect.equal((dressed.badge :: any).id, "badge_paper_moth")

		-- A damaged payload is a plain card, never an error.
		state.profile.card.identity = { title = "nope", banner = { id = 4 }, badge = 7 }
		Expect.deepEqual((ProfileBookView.build(state, PLAYER).keeper :: any).identity, {})
		state.profile.card.identity = "broken"
		Expect.deepEqual((ProfileBookView.build(state, PLAYER).keeper :: any).identity, {})
	end,

	["Ranked: placements until the fifth, then the server's rank, peak and finished seasons"] = function()
		local ProfileSchema = require(Shared.Profile.ProfileSchema)
		local ProfileCard = require(Shared.Meta.ProfileCard)
		local RankedSummary = require(Shared.Ranked.RankedSummary)
		local RankedSeasonRollover = require(Shared.Seasons.RankedSeasonRollover)
		local CosmeticCatalog = require(Shared.Catalog.CosmeticCatalog)
		local profile = ProfileSchema.default()
		profile.Ranked.SeasonId = "S1"
		-- The book reads exactly what the server sends (query.hub `ranked.standing`, the card).
		local function book(): any
			local state = hubState()
			state.profile.card = ProfileCard.self(profile, CosmeticCatalog.DEFAULT)
			state.ranked = { standing = RankedSummary.forProfile(profile, profile.Ranked.SeasonId) }
			return ProfileBookView.build(state, PLAYER)
		end
		for _, played in { 0, 1, 4 } do
			profile.Ranked.PlacementsPlayed = played
			profile.Ranked.MMR = 1210 -- a hidden rating is never shown before placement
			local view = book()
			Expect.equal(view.ranked.label, string.format("UNRANKED — Placements %d/5", played))
			Expect.equal(view.keeper.rank, view.ranked.label)
			Expect.falsy(view.ranked.placed)
			Expect.equal(view.ranked.badge.key, "rank_unranked")
		end
		-- The fifth qualifying placement: the real rank and its badge (as the server derives it).
		profile.Ranked.PlacementsPlayed = 5
		profile.Ranked.MMR = 1160 -- Platinum III on the ladder
		local placed = book()
		Expect.truthy(placed.ranked.placed)
		Expect.equal(placed.ranked.label, "PLATINUM III")
		Expect.equal(placed.ranked.badge.key, "rank_platinum_3")
		Expect.equal(placed.ranked.season, "Season: Haunted Harvest")
		-- Promotion and demotion follow the server's rating; the season peak stays.
		profile.Ranked.MMR = 1300
		profile.Ranked.PeakRank = "Diamond III"
		Expect.equal(book().ranked.label, "DIAMOND III")
		profile.Ranked.MMR = 1160
		local demoted = book()
		Expect.equal(demoted.ranked.label, "PLATINUM III")
		Expect.equal(demoted.ranked.peak, "Season peak: DIAMOND III")
		Expect.equal(demoted.ranked.empty, "No finished seasons yet.")
		-- A season rollover (no production date moves): history, then placements again.
		Expect.truthy(RankedSeasonRollover.rollover(profile, "S2"))
		local next = book()
		Expect.equal(next.ranked.label, "UNRANKED — Placements 0/5")
		Expect.deepEqual(next.ranked.history, { "Haunted Harvest · peak DIAMOND III" })
		-- Another player's card carries the rank and past peaks, never a rating or placements.
		local public = ProfileCard.public(profile, CosmeticCatalog.DEFAULT) :: any
		Expect.equal(public.placementsPlayed, nil)
		Expect.equal(public.coins, nil)
		for _, season in public.rankedHistory do
			Expect.equal(season.FinalRating, nil)
			Expect.equal((season :: any).finalRating, nil)
		end
		-- An older snapshot without `ranked.standing` falls back to the card's own facts.
		local legacy = hubState()
		legacy.profile.card.rank = "Unranked"
		legacy.profile.card.placementsPlayed = 2
		Expect.equal(
			ProfileBookView.build(legacy, PLAYER).ranked.label,
			"UNRANKED — Placements 2/5"
		)
	end,
}
