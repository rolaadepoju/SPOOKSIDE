--!strict
-- The Midnight Mail pass art registry (Catalog/PassArt, the ONE place the lead records uploaded art) and what the pass does
-- once every id has landed: every tier resolves to a real grantable reward, a pass item is never sold or rolled, and
-- preview / claim / ownership / late premium / archive behave on the real 30-tier manifest. The ids do not exist yet, so
-- the "landed" world is a copy of the seed with the registry's fitted pieces marked FINAL (the registry itself is frozen and
-- stays empty); every date here is an isolated QA date, never a real public season timer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Presentation = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Presentation
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local BattlePass = require(Shared.Seasons.BattlePass)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local Crate = require(Shared.Meta.Crate)
local EmoteClips = require(Presentation.EmoteClips)
local HubState = require(Platform.HubState)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local LiveConfig = require(Shared.Flags.LiveConfig)
local PassArt = require(Shared.Catalog.PassArt)
local PassBookView = require(Shared.UX.PassBookView)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local PassConfig = require(Shared.Economy.PassConfig)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local SkinTemplates = require(Shared.Catalog.SkinTemplates)

local MM = PassCatalog.MIDNIGHT_MAIL
local CONFIG = LiveConfig.resolve({ battlePass = true }, nil, nil)
local FITTED_KINDS = { skin = "skin", emote = "emote", readyAnim = "ready", resultPose = "result" }

-- The pass items that need Blender art or clips (skins, emotes, READY animations, result poses).
local function fittedItems(): { LaunchCatalog.Item }
	local out = {}
	for _, item in LaunchCatalog.DEFAULT.items do
		if LaunchCatalog.has(item, "PASS") and FITTED_KINDS[item.kind] then
			table.insert(out, item)
		end
	end
	return out
end

-- The catalog as it will be once every registry entry carries its art: the seed with the fitted pieces FINAL.
local function landedCatalog(): LaunchCatalog.Catalog
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		if PassArt.skin(item.id) or PassArt.clip(item.id) then
			item.art = "FINAL"
		end
	end
	return LaunchCatalog.new(def) -- asserts the whole catalog (FINAL skins resolve a template, no asset ids)
end

local function passItemIds(): { string }
	local ids = {}
	for _, row in MM.rows do
		for _, id in { row.free, row.premium } do
			if id then
				table.insert(ids, id)
			end
		end
	end
	table.sort(ids)
	return ids
end

return {
	["the registry covers exactly the sixteen fitted pass pieces, each the right kind and monster"] = function()
		local fitted = fittedItems()
		Expect.equal(#fitted, 16)
		local want = {}
		for _, item in fitted do
			table.insert(want, item.id)
			local role = FITTED_KINDS[item.kind]
			if item.kind == "skin" then
				local skin = PassArt.skin(item.id)
				Expect.truthy(skin ~= nil, item.id)
				Expect.equal((skin :: PassArt.SkinArt).monster, item.monsterId, item.id)
				Expect.equal(PassArt.clip(item.id), nil, item.id .. " is a skin, not a clip")
			else
				local clip = PassArt.clip(item.id)
				Expect.truthy(clip ~= nil, item.id)
				Expect.equal((clip :: PassArt.ClipArt).monster, item.monsterId, item.id)
				Expect.equal((clip :: PassArt.ClipArt).role, role, item.id)
				Expect.equal(PassArt.skin(item.id), nil, item.id .. " is a clip, not a skin")
			end
		end
		table.sort(want)
		Expect.deepEqual(PassArt.itemIds(), want)
	end,

	["skin templates follow the SkinTemplates rule and are unique; clips are authored with a real length and loop rule"] = function()
		local seen: { [string]: string } = {}
		for itemId, skin in PassArt.SKINS do
			Expect.equal(skin.template, SkinTemplates.templateName(itemId), itemId)
			Expect.truthy(string.match(skin.template, "^SS_[%w_]+_FBX$") ~= nil, itemId)
			Expect.falsy(seen[skin.template], skin.template .. " used twice")
			seen[skin.template] = itemId
		end
		for itemId, clip in PassArt.CLIPS do
			Expect.truthy(clip.seconds > 1 and clip.seconds < 8, itemId)
			Expect.equal(
				clip.loop,
				clip.role ~= "emote",
				itemId .. ": READY and result poses loop, emotes play once"
			)
			-- Never an invented id: empty (not uploaded) or a well-formed Animation id.
			Expect.truthy(clip.id == "" or PassArt.validId(clip.id), itemId)
		end
		Expect.falsy(PassArt.validId("rbxassetid://"))
		Expect.falsy(PassArt.validId("rbxassetid://0"))
		Expect.falsy(PassArt.validId("12345"))
		Expect.falsy(PassArt.validId("rbxassetid://12a"))
		Expect.truthy(PassArt.validId("rbxassetid://123456789"))
	end,

	["the registry and the catalog agree: an item is FINAL exactly when its art is registered"] = function()
		for _, item in fittedItems() do
			local registered = PassArt.finished(item.id)
			Expect.equal(CosmeticReadiness.isFinished(item), registered, item.id)
			if item.kind == "skin" then
				Expect.equal(item.art, if registered then "FINAL" else "AUTHORED", item.id)
			else
				Expect.equal(item.art, if registered then "FINAL" else "PLANNED", item.id)
			end
		end
		local pending = PassArt.pending()
		for _, id in pending do
			Expect.falsy(PassArt.finished(id), id)
		end
		-- Identity items (titles, banners, badges, nameplates) are already finished: the pass is waiting on art only.
		for _, item in LaunchCatalog.DEFAULT.items do
			if LaunchCatalog.has(item, "PASS") and not FITTED_KINDS[item.kind] then
				Expect.truthy(CosmeticReadiness.isFinished(item), item.id)
			end
		end
		-- Unfinished fitted pieces are exactly the unfinished premium rows plus the unfinished free rows.
		local unfinished = {}
		for _, item in fittedItems() do
			if not CosmeticReadiness.isFinished(item) then
				table.insert(unfinished, item.id)
			end
		end
		table.sort(unfinished)
		Expect.deepEqual(pending, unfinished)
	end,

	["emote clips reach the Hub emote wheel through the registry; an empty id plays nothing"] = function()
		for itemId, art in PassArt.CLIPS do
			if art.role == "emote" then
				Expect.truthy(EmoteClips.CLIPS[itemId] ~= nil, itemId)
				Expect.equal(EmoteClips.CLIPS[itemId].monster, art.monster, itemId)
				Expect.equal(EmoteClips.CLIPS[itemId].id, art.id, itemId)
			else
				Expect.equal(
					EmoteClips.CLIPS[itemId],
					nil,
					itemId .. " is READY / result: not an emote wheel clip"
				)
			end
			Expect.equal(
				EmoteClips.passClip(itemId, art.monster, art.role) ~= nil,
				PassArt.playableClip(itemId) ~= nil,
				itemId
			)
			Expect.equal(
				EmoteClips.passClip(itemId, "vampire", art.role),
				nil,
				"another rig never resolves"
			)
		end
		Expect.equal(
			EmoteClips.get("mm_emote_lick_and_stamp", "witch") ~= nil,
			PassArt.playableClip("mm_emote_lick_and_stamp") ~= nil,
			"plays only once an id is registered"
		)
		Expect.equal(
			EmoteClips.get("mm_emote_lick_and_stamp", "ghost"),
			nil,
			"another monster's rig never plays it"
		)
	end,

	["once the ids land every tier resolves to a real, finished, grantable reward"] = function()
		local catalog = landedCatalog()
		Expect.deepEqual(PassCatalog.validate(MM, catalog), {})
		Expect.deepEqual(PassCatalog.unfinishedPremium(MM, catalog), {})
		Expect.truthy(PassCatalog.premiumSellable(MM, 123456, catalog))
		Expect.falsy(PassCatalog.premiumSellable(MM, 0, catalog), "still needs a real product")
		local pass = PassCatalog.build(MM, catalog)
		Expect.equal(#pass.tiers, PassConfig.TIERS)
		for tierNumber = 1, PassConfig.TIERS do
			local tier = pass.tiers[tierNumber]
			local row = MM.rows[tierNumber]
			Expect.truthy(tier.premium ~= nil, "premium reward on tier " .. tierNumber)
			Expect.deepEqual((tier.premium :: any).cosmetics, { row.premium })
			if row.free then
				Expect.deepEqual((tier.free :: any).cosmetics, { row.free })
			end
			if tierNumber % 5 == 0 then
				Expect.equal(
					(tier.free :: any).coins,
					PassConfig.FREE_TRACK_COINS.coins,
					"free Coins every fifth tier"
				)
			end
			for _, rewards in { tier.free, tier.premium } do
				for _, id in rewards and (rewards :: any).cosmetics or {} do
					local item = catalog.byId[id]
					Expect.truthy(
						item ~= nil
							and LaunchCatalog.has(item, "PASS")
							and CosmeticReadiness.isFinished(item),
						id
					)
				end
			end
		end
	end,

	["claiming every tier grants and owns every pass item exactly once"] = function()
		local catalog = landedCatalog()
		local pass = PassCatalog.build(MM, catalog)
		local profile = ProfileSchema.default()
		BattlePass.ensureSeason(profile, pass)
		profile.BattlePass.XP = 1000000
		Expect.equal(
			BattlePass.claim(profile, pass, 1, "premium", CONFIG, 100).reason,
			"premiumRequired"
		)
		profile.BattlePass.Premium = true
		local claims, coins = 0, 0
		for tierNumber, tier in pass.tiers do
			for _, track: BattlePass.Track in { "free" :: BattlePass.Track, "premium" } do
				local rewards = if track == "premium" then tier.premium else tier.free
				if not rewards then
					continue
				end
				local result =
					BattlePass.claim(profile, pass, tierNumber, track, CONFIG, 100 + tierNumber)
				Expect.truthy(result.ok, tierNumber .. track)
				Expect.equal(
					BattlePass.claim(profile, pass, tierNumber, track, CONFIG, 999).reason,
					"alreadyClaimed"
				)
				claims += 1
				coins += (rewards :: any).coins or 0
			end
		end
		Expect.equal(profile.Wallet.Coins, coins, "free Coins paid once")
		local ids = passItemIds()
		local freeRows = 0
		for _, row in MM.rows do
			if row.free then
				freeRows += 1
			end
		end
		Expect.equal(
			#ids,
			PassConfig.TIERS + freeRows,
			"every premium row plus every free item row, no id twice"
		)
		for _, id in ids do
			Expect.truthy(LaunchStore.ownsItem(profile, id), id)
		end
		local owned = 0
		for id in profile.Inventory.Cosmetics do
			if catalog.byId[id] and LaunchCatalog.has(catalog.byId[id], "PASS") then
				owned += 1
			end
		end
		Expect.equal(owned, #ids)
		Expect.truthy(claims >= 30)
	end,

	["a pass item is never sold for Coins and never enters a crate, finished or not"] = function()
		for _, catalog in { LaunchCatalog.DEFAULT, landedCatalog() } do
			local profile = ProfileSchema.default()
			profile.Wallet.Coins = 1000000
			for _, monster in catalog.monsters do
				profile.Inventory.Monsters[monster.id] = true
			end
			local facts = Crate.factsFrom(profile)
			local unowned, owned = Crate.pools(facts, catalog)
			for _, pool in { unowned, owned } do
				for _, item in pool do
					Expect.falsy(LaunchCatalog.has(item, "PASS"), item.id .. " rolled from a crate")
				end
			end
			local shelf = {}
			for _, row in (LaunchStore.view(profile, catalog) :: any).items do
				shelf[row.id] = row
			end
			local n = 0
			for _, item in catalog.items do
				if not LaunchCatalog.has(item, "PASS") then
					continue
				end
				n += 1
				Expect.falsy(Crate.isEligible(facts, item), item.id)
				Expect.equal(LaunchStore.coinPrice(item), nil, item.id)
				Expect.equal(shelf[item.id].coins, nil, item.id)
				Expect.falsy(shelf[item.id].canBuy, item.id)
				Expect.falsy(item.crateEligible, item.id)
				Expect.equal(
					LaunchStore.buyCosmetic(profile, catalog, "req-" .. item.id, item.id, 1).reason,
					"NOT_FOR_SALE",
					item.id
				)
				Expect.falsy(profile.Inventory.Cosmetics[item.id], item.id)
			end
			Expect.equal(
				n,
				#passItemIds(),
				"every pass item was checked, none outside the manifest"
			)
			Expect.equal(profile.Wallet.Coins, 1000000, "nothing was spent")
		end
		-- The catalog refuses to even describe a pass item that is priced or rolled.
		local def = LaunchCatalog.seed()
		for _, item in def.items do
			if item.id == "mm_skin_airmail" then
				item.crateEligible = true
				item.acquisition = { "PASS", "CRATE" }
			end
		end
		Expect.truthy(#LaunchCatalog.validate(def) > 0)
	end,

	["preview and claim states on the real manifest once the art lands: nothing pending, every cell previews"] = function()
		local catalog = landedCatalog()
		local env = Fakes.platform().server.env
		env.passDef = MM
		env.currentPass = PassCatalog.build(MM, catalog)
		local hub = Fakes.platform({ flags = { battlePass = true }, env = env })
		hub.join(1, function(p)
			p.BattlePass.SeasonId = MM.seasonKey
			p.BattlePass.XP = 1000000
			p.BattlePass.Premium = true
		end)
		local state = HubState.build(hub.server, 1) :: any
		local view = PassBookView.build(state, nil, { catalog = catalog })
		Expect.equal(view.maxTier, PassConfig.TIERS)
		local skins, emotes, anims = 0, 0, 0
		for tierNumber = 1, PassConfig.TIERS do
			local cell = PassBookView.find(view, { tier = tierNumber, track = "premium" })
			Expect.truthy(cell ~= nil, "premium cell " .. tierNumber)
			local c = cell :: PassBookView.Cell
			Expect.truthy(c.state == "claimable", tierNumber .. " " .. c.state)
			Expect.falsy(c.state == "pending")
			if c.preview == "skin" then
				skins += 1
			elseif c.preview == "emote" then
				emotes += 1
			elseif c.preview == "anim" then
				anims += 1
			end
		end
		Expect.equal(skins, 6, "six premium skins")
		Expect.equal(emotes, 3, "three premium emotes")
		Expect.equal(
			anims,
			4,
			"two premium READY animations and two premium result poses (the third pose is free)"
		)
	end,

	["QA-dated lifecycle: late premium, archive and rollover grant every earned reward once"] = function()
		-- Isolated QA dates (1970s epoch seconds): never a real season timer, never the First Night date.
		local qaStart = 500000
		local qaEnd = qaStart + 56 * 86400
		Expect.equal(PassCatalog.window(0, 0), nil, "no date set: no pass runs")
		local live = LiveConfig.default()
		-- Season 1 (owner decision 2026-10-21): Midnight Mail runs until 1 Dec 2026 10:00 CST.
		Expect.equal(live.settings.battlePass.passId, "midnight_mail")
		Expect.equal(live.settings.battlePass.endsAt, 1796140800, "2026-12-01T16:00:00Z")
		Expect.equal(
			os.date("!%Y-%m-%dT%H:%M:%SZ", live.settings.battlePass.endsAt),
			"2026-12-01T16:00:00Z",
			"10:00 CST (UTC-6) on 1 December, not CDT"
		)
		Expect.truthy(live.settings.battlePass.startsAt > 0)
		Expect.truthy(live.settings.battlePass.startsAt < live.settings.battlePass.endsAt)
		Expect.equal(
			live.settings.firstNight.launchAt,
			0,
			"First Night waits for the public launch, not the pass"
		)
		local window = PassCatalog.window(qaStart, qaEnd)
		Expect.falsy(
			PassCatalog.running(window, qaStart - 10),
			"preview before the start: nothing runs"
		)
		Expect.falsy(PassCatalog.salesOpen(window, qaStart - 10, 3600))
		Expect.truthy(PassCatalog.running(window, qaStart + 1))
		Expect.truthy(PassCatalog.salesOpen(window, qaStart + 1, 3600))
		Expect.falsy(PassCatalog.salesOpen(window, qaEnd - 60, 3600))

		local catalog = landedCatalog()
		local pass = PassCatalog.build(MM, catalog)
		local profile = ProfileSchema.default()
		BattlePass.ensureSeason(profile, pass)
		profile.BattlePass.XP = 1000000 -- played to the top as a free player
		-- free claims land while the pass runs; premium rows stay locked
		for tierNumber, tier in pass.tiers do
			if tier.free then
				Expect.truthy(
					BattlePass.claim(
						profile,
						pass,
						tierNumber,
						"free",
						CONFIG,
						qaStart + tierNumber
					).ok
				)
			end
			Expect.equal(
				BattlePass.claim(profile, pass, tierNumber, "premium", CONFIG, qaStart + tierNumber).ok,
				false
			)
		end
		Expect.falsy(LaunchStore.ownsItem(profile, "mm_skin_dead_letter_clerk"))
		Expect.truthy(
			LaunchStore.ownsItem(profile, "mm_skin_postage_paid"),
			"the free Postage Paid skin was claimed"
		)
		-- the pass ends and a later one starts: the finished pass is archived (nothing premium earned: not owned)
		local nextPass = table.clone(MM) :: any
		nextPass.id, nextPass.seasonKey = "qa_next", "pass_qa_next"
		Expect.truthy(PassCatalog.rollover(profile, nextPass, catalog, qaEnd + 1))
		Expect.falsy(LaunchStore.ownsItem(profile, "mm_skin_night_courier"))
		-- a delayed premium receipt for the finished pass arrives after the rollover: every earned premium reward is granted
		local late = PassCatalog.grantPremium(profile, MM, "qa-receipt", catalog, qaEnd + 100)
		Expect.truthy(late.ok and not late.replay)
		Expect.equal(#late.archived, PassConfig.TIERS, "all thirty premium rows, once")
		for _, row in MM.rows do
			Expect.truthy(LaunchStore.ownsItem(profile, row.premium :: string), row.premium)
		end
		Expect.truthy(
			PassCatalog.grantPremium(profile, MM, "qa-receipt", catalog, qaEnd + 200).replay,
			"a re-delivered receipt is a no-op"
		)
		Expect.deepEqual(
			PassCatalog.archiveEarned(profile, MM, catalog, qaEnd + 300),
			{},
			"archive is idempotent"
		)
		Expect.falsy(profile.BattlePass.Premium, "never the next pass's premium")
	end,
}
