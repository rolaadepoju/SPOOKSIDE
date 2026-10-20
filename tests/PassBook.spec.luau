--!strict
-- The Battle Pass book (UX/PassBookView over the Hub's `battlePass` section): states, previews,
-- the premium plate, Claim All, the season policy, and the server section it reads
-- (Platform/HubState.passBook). Nothing here sells or grants; it checks that nothing is invented.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fixtures = require(script.Parent.Fixtures)
local Fakes = require(script.Parent.Fakes)

local HubState = require(Platform.HubState)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local PassBookView = require(Shared.UX.PassBookView)
local PassCatalog = require(Shared.Seasons.PassCatalog)

local MM = PassCatalog.MIDNIGHT_MAIL

local function finishedCatalog(): LaunchCatalog.Catalog
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		if LaunchCatalog.has(item, "PASS") and item.art ~= "FINAL" then
			item.art = "FINAL"
			if item.kind == "skin" then
				item.previewRef = "SS_Test_" .. item.id .. "_FBX"
			end
		end
	end
	return LaunchCatalog.new(def)
end

-- A hand-written hub section: tiers 1..6, the player at tier `tier`.
local function section(over: { [string]: any }?): { [string]: any }
	local base: { [string]: any } = {
		id = "midnight_mail",
		name = "Midnight Mail",
		seasonId = "pass_mm1",
		tier = 3,
		xp = 3 * 2400 + 600,
		nextTierXp = 4 * 2400,
		premiumOwned = false,
		claimedFree = {},
		claimedPremium = {},
		tiers = {
			{
				tier = 1,
				xp = 2400,
				free = { item = "badge_mm_opening_postmark" },
				premium = { item = "mm_skin_dead_letter_clerk" },
			},
			{ tier = 2, xp = 4800, premium = { item = "title_mm_postmarked" } },
			{
				tier = 3,
				xp = 7200,
				free = { item = "title_mm_pen_pal" },
				premium = { item = "banner_mm_airmail_border" },
			},
			{ tier = 4, xp = 9600, premium = { pending = true } },
			{
				tier = 5,
				xp = 12000,
				free = { coins = 100 },
				premium = { item = "mm_emote_lick_and_stamp" },
			},
			{
				tier = 6,
				xp = 14400,
				free = { pending = true },
				premium = { item = "mm_pose_signed_receipt" },
			},
		},
	}
	for key, value in over or {} do
		base[key] = value
	end
	return { battlePass = base }
end

local function cellOf(
	view: PassBookView.View,
	tier: number,
	track: PassBookView.Track
): PassBookView.Cell
	return PassBookView.find(view, { tier = tier, track = track }) :: PassBookView.Cell
end

return {
	["no pass: the book is unavailable and the Rewards entry is nil"] = function()
		Expect.falsy(PassBookView.build({}, nil).available)
		Expect.falsy(PassBookView.build(nil, nil).available)
		Expect.falsy(PassBookView.build({ battlePass = {} }, nil).available)
		Expect.equal(PassBookView.entry({}), nil)
	end,

	["states: claimed, claimable, locked, premium-locked and art-coming are distinct"] = function()
		local view = PassBookView.build(
			section({ claimedFree = { 1 } }),
			nil,
			{ catalog = finishedCatalog() }
		)
		Expect.truthy(view.available)
		Expect.equal(cellOf(view, 1, "free").state, "claimed")
		Expect.equal(cellOf(view, 3, "free").state, "claimable")
		Expect.equal(cellOf(view, 5, "free").state, "locked", "tier 5 is not reached")
		Expect.equal(cellOf(view, 1, "premium").state, "premiumLocked")
		Expect.equal(cellOf(view, 4, "premium").state, "pending")
		Expect.equal(cellOf(view, 4, "premium").title, PassBookView.ART_COMING)
		Expect.equal(cellOf(view, 6, "free").state, "pending")
		Expect.equal(PassBookView.find(view, { tier = 2, track = "free" }), nil, "no reward there")
		Expect.equal(view.tier, 3)
	end,

	["an unfinished row never has a claim, even when the tier is reached"] = function()
		local view = PassBookView.build(
			section({ tier = 6, xp = 6 * 2400, premiumOwned = true }),
			nil,
			{ catalog = finishedCatalog() }
		)
		Expect.falsy(cellOf(view, 4, "premium").canClaim)
		Expect.falsy(cellOf(view, 6, "free").canClaim)
		for _, claim in view.claims do
			local found = cellOf(view, claim.tier, claim.track)
			Expect.truthy(found.canClaim)
			Expect.truthy(found.state == "claimable")
		end
		-- An item the server names but this catalog does not know is not pretended into existence.
		local ghost = PassBookView.build(
			section({ tiers = { { tier = 1, xp = 1, free = { item = "no_such_item" } } }, tier = 1 }),
			nil
		)
		Expect.equal(cellOf(ghost, 1, "free").state, "pending")
		Expect.equal(#ghost.claims, 0)
	end,

	["coins-only tiers claim; a coin tier with an unfinished item still claims the Coins"] = function()
		local view = PassBookView.build(
			section({
				tier = 5,
				xp = 5 * 2400,
				tiers = {
					{ tier = 5, xp = 12000, free = { coins = 100 } },
					{ tier = 30, xp = 72000, free = { coins = 100, pending = true } },
				},
			}),
			nil
		)
		local coins = cellOf(view, 5, "free")
		Expect.equal(coins.state, "claimable")
		Expect.equal(coins.title, "100 Coins")
		Expect.equal(coins.preview, "coins")
		Expect.equal(cellOf(view, 30, "free").state, "locked")
	end,

	["previews: identity items use the identity kit, skins and emotes the hero preview"] = function()
		local view = PassBookView.build(section(), nil, { catalog = finishedCatalog() })
		local title = cellOf(view, 3, "free")
		Expect.equal(title.preview, "identity")
		Expect.equal(title.identityKind, "title")
		Expect.equal(title.kindLabel, "Title")
		local banner = cellOf(view, 3, "premium")
		Expect.equal(banner.identityKind, "banner")
		local skin = cellOf(view, 1, "premium")
		Expect.equal(skin.preview, "skin")
		Expect.equal(skin.monsterId, "witch")
		Expect.equal(skin.title, "Dead Letter Clerk")
		Expect.equal(cellOf(view, 5, "premium").preview, "emote")
		local pose = cellOf(view, 6, "premium")
		Expect.equal(pose.preview, "anim")
		Expect.equal(pose.clipRole, "result")
	end,

	["premium: owned from the hub or the store; BUY only with a product; WAITING until confirmed"] = function()
		local store = { pass = { premiumRobux = 399, premiumOwned = false, productId = 4242 } }
		local buy = PassBookView.build(section(), store).premium
		Expect.equal(buy.state, "buy")
		Expect.truthy(buy.canBuy)
		Expect.equal(buy.priceText, "399")
		local waiting = PassBookView.build(section(), store, { waiting = true }).premium
		Expect.equal(waiting.state, "waiting")
		Expect.falsy(waiting.canBuy)
		-- Confirmed only by the server's answer.
		Expect.equal(
			PassBookView.build(section(), { pass = { premiumOwned = true, productId = 4242 } }).premium.state,
			"owned"
		)
		Expect.equal(
			PassBookView.build(section({ premiumOwned = true }), nil).premium.state,
			"owned"
		)
		-- No product, no store answer yet, or a price of nothing: never a BUY.
		for _, shut in
			{
				{ pass = { premiumRobux = 399, productId = 0, premiumOwned = false } },
				{ pass = { premiumRobux = 0, productId = 4242 } },
				{},
			}
		do
			local plate = PassBookView.build(section(), shut).premium
			Expect.equal(plate.state, "notOnSale")
			Expect.falsy(plate.canBuy)
			Expect.equal(plate.label, "Not on sale yet")
		end
		Expect.equal(PassBookView.build(section(), nil).premium.state, "notOnSale")
	end,

	["premium rewards unlock their claim once owned"] = function()
		local locked = PassBookView.build(section(), nil, { catalog = finishedCatalog() })
		Expect.equal(cellOf(locked, 1, "premium").state, "premiumLocked")
		local owned = PassBookView.build(
			section({ premiumOwned = true }),
			nil,
			{ catalog = finishedCatalog() }
		)
		Expect.equal(cellOf(owned, 1, "premium").state, "claimable")
		Expect.equal(cellOf(owned, 5, "premium").state, "locked")
	end,

	["Claim All lists claimable cells in tier order; the label needs more than one"] = function()
		local view = PassBookView.build(
			section({ premiumOwned = true }),
			nil,
			{ catalog = finishedCatalog() }
		)
		local order = {}
		for _, claim in view.claims do
			table.insert(order, claim.tier .. claim.track)
		end
		Expect.equal(table.concat(order, ","), "1free,1premium,2premium,3free,3premium")
		Expect.equal(view.claimAllLabel, "Claim all (5)")
		Expect.equal((view.selected :: PassBookView.Claim).tier, 1)
		local one = PassBookView.build(
			section({ claimedFree = { 1, 3 }, claimedPremium = { 1, 2, 3 }, premiumOwned = true }),
			nil,
			{ catalog = finishedCatalog() }
		)
		Expect.equal(#one.claims, 0)
		Expect.equal(one.claimAllLabel, nil)
	end,

	["Claim All is capped per press under the reward bucket; the label says so"] = function()
		local tiers = {}
		for tier = 1, 14 do
			table.insert(tiers, { tier = tier, xp = tier, free = { coins = 10 } })
		end
		local view = PassBookView.build(section({ tier = 14, xp = 14, tiers = tiers }), nil)
		Expect.equal(#view.claims, 14)
		Expect.equal(#view.batch, PassBookView.CLAIM_BATCH)
		Expect.equal(view.claimAllLabel, "Claim next 10 (of 14)")
		Expect.equal(view.batch[1].tier, 1)
	end,

	["the premium plate says it is checking the shop until the catalog answer arrives"] = function()
		local loading = PassBookView.build(section(), nil, { loading = true }).premium
		Expect.equal(loading.state, "loading")
		Expect.falsy(loading.canBuy)
		-- Owned wins over loading; waiting wins over loading.
		Expect.equal(
			PassBookView.build(section({ premiumOwned = true }), nil, { loading = true }).premium.state,
			"owned"
		)
		Expect.equal(
			PassBookView.build(section(), nil, { loading = true, waiting = true }).premium.state,
			"waiting"
		)
	end,

	["runClaims stops at the first failure and reports what landed"] = function()
		local claims: { PassBookView.Claim } = {
			{ tier = 1, track = "free" },
			{ tier = 2, track = "premium" },
			{ tier = 3, track = "free" },
		}
		local sent = {}
		local summary = PassBookView.runClaims(claims, function(claim)
			table.insert(sent, claim.tier)
			if claim.tier == 2 then
				return false, "REWARD_NOT_ELIGIBLE"
			end
			return true, nil
		end)
		Expect.equal(#sent, 2, "tier 3 is never attempted")
		Expect.equal(#summary.landed, 1)
		Expect.equal((summary.failed :: PassBookView.Claim).tier, 2)
		Expect.equal(summary.skipped, 1)
		Expect.equal(
			PassBookView.summaryText(summary),
			"Claimed 1 reward, then stopped. Not ready to claim yet."
		)
		local all = PassBookView.runClaims(claims, function()
			return true, nil
		end)
		Expect.equal(PassBookView.summaryText(all), "Claimed 3 rewards.")
		local none = PassBookView.runClaims(claims, function()
			return false, "RATE_LIMITED"
		end)
		Expect.equal(PassBookView.summaryText(none), "One sec…")
		Expect.equal(#none.landed, 0)
		Expect.equal(none.skipped, 2)
		Expect.equal(
			PassBookView.summaryText(PassBookView.runClaims({}, function()
				return true, nil
			end)),
			"Nothing to claim yet."
		)
	end,

	["landed lines name the rewards"] = function()
		local view = PassBookView.build(section(), nil, { catalog = finishedCatalog() })
		local lines = PassBookView.landedLines(view, { { tier = 3, track = "free" } })
		Expect.equal(lines[1], "Tier 3, Pen Pal")
	end,

	["progress: tier, the tube toward the next tier and the next reward; complete at the top"] = function()
		local view = PassBookView.build(section(), nil, { catalog = finishedCatalog() })
		Expect.equal(view.progressText, "600 / 2,400 XP to tier 4")
		Expect.near(view.fraction, 0.25, 0.0001)
		Expect.equal(view.maxTier, 6)
		Expect.falsy(view.complete)
		Expect.truthy(view.nextText ~= nil)
		local done = PassBookView.build(
			section({ tier = 6, xp = 14400, nextTierXp = false }),
			nil,
			{ catalog = finishedCatalog() }
		)
		Expect.truthy(done.complete)
		Expect.equal(done.progressText, "Pass complete")
		Expect.equal(done.fraction, 1)
	end,

	["policy: no exclusivity promise, no countdown; dates only when the server gives them"] = function()
		local view = PassBookView.build(section(), nil)
		Expect.equal(view.window, nil)
		Expect.falsy(string.find(string.lower(view.policy), "forever and ever", 1, true))
		Expect.truthy(string.find(view.policy, "not promised to stay exclusive", 1, true))
		Expect.truthy(string.find(view.policy, "never changes a match", 1, true))
		local dated =
			PassBookView.build(section({ startsAt = 1760000000, endsAt = 1766000000 }), nil)
		Expect.equal(dated.window, "Runs 09 Oct 2025 to 17 Dec 2025 (UTC)")
		-- A backwards or half window is no window.
		Expect.equal(PassBookView.build(section({ startsAt = 5, endsAt = 3 }), nil).window, nil)
		Expect.equal(PassBookView.build(section({ startsAt = 1760000000 }), nil).window, nil)
	end,

	["the Rewards entry names the tier and the rewards ready, nothing urgent"] = function()
		local entry = PassBookView.entry(section({ tier = 1, xp = 2400 }), nil)
		Expect.truthy(entry ~= nil)
		local e = entry :: PassBookView.Entry
		Expect.equal(e.title, "Midnight Mail")
		Expect.truthy(string.find(e.line, "Tier 1 of 6", 1, true))
		Expect.equal(e.button, "Open pass")
	end,

	["the server section: grants only what a claim pays, pending rows named nowhere"] = function()
		local finished = finishedCatalog()
		local env = Fakes.platform().server.env
		env.passDef = MM
		env.currentPass = PassCatalog.build(MM, finished)
		local hub = Fakes.platform({ flags = { battlePass = true }, env = env })
		hub.join(1)
		local state = HubState.build(hub.server, 1) :: any
		local bp = state.battlePass
		Expect.equal(bp.id, "midnight_mail")
		Expect.equal(bp.name, "Midnight Mail")
		Expect.equal(#bp.tiers, 30)
		Expect.equal(bp.tiers[1].free.item, "badge_mm_opening_postmark")
		Expect.equal(bp.tiers[1].premium.item, "mm_skin_dead_letter_clerk")
		Expect.equal(bp.tiers[5].free.coins, 100)
		Expect.equal(bp.tiers[5].free.item, nil)
		Expect.equal(bp.tiers[2].free, nil, "no free row on tier 2")
		Expect.deepEqual(bp.claimedFree, {})
		Expect.equal(bp.startsAt, nil, "no dates unless the live config gives them")
		-- The view the book builds from it agrees.
		local view = PassBookView.build(state, nil, { catalog = finished })
		Expect.equal(view.maxTier, 30)
		-- An unfinished row (art taken back to PLANNED) is pending: no item name reaches the client.
		local env2 = Fakes.platform().server.env
		env2.passDef = MM
		env2.currentPass =
			PassCatalog.build(MM, Fixtures.withUnfinished("mm_skin_dead_letter_clerk"))
		local hub2 = Fakes.platform({ flags = { battlePass = true }, env = env2 })
		hub2.join(1)
		local bare = (HubState.build(hub2.server, 1) :: any).battlePass
		Expect.equal(bare.tiers[1].premium.item, nil)
		Expect.equal(bare.tiers[1].premium.pending, true)
		Expect.equal(bare.tiers[5].free.coins, 100)
		local bareView = PassBookView.build({ battlePass = bare }, nil)
		Expect.equal(cellOf(bareView, 1, "premium").state, "pending")
		Expect.equal(cellOf(bareView, 1, "premium").title, "Art coming")
	end,

	["the server section marks claimed tiers per track"] = function()
		local finished = finishedCatalog()
		local env = Fakes.platform().server.env
		env.passDef = MM
		env.currentPass = PassCatalog.build(MM, finished)
		local hub = Fakes.platform({ flags = { battlePass = true }, env = env })
		local profile = hub.join(1, function(p)
			p.BattlePass.SeasonId = MM.seasonKey
			p.BattlePass.XP = 2 * 2400
			p.BattlePass.ClaimedFree["1"] = true
			p.BattlePass.ClaimedFree["2"] = true
		end)
		Expect.truthy(profile ~= nil)
		local bp = (HubState.build(hub.server, 1) :: any).battlePass
		Expect.deepEqual(bp.claimedFree, { 1, 2 })
		Expect.deepEqual(bp.claimedPremium, {})
		Expect.equal(bp.tier, 2)
	end,
}
