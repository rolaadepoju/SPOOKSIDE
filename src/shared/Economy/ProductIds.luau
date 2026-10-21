--!strict
-- Every Roblox Developer Product id SPOOKSIDE sells through, PER UNIVERSE. Developer Products belong
-- to one experience (universe), so the same pack has a different id in the private dev universe and
-- in production. This file is the ONLY place a product id is written; Economy/CoinPacks (names,
-- Coins, Robux) and the premium cosmetics in Catalog/LaunchCatalog read their ids from here, for the
-- universe the game is running in (`game.GameId`, read on both server and client).
--
-- Rules:
--   * an id is copied from Creator Hub AFTER the product exists, never guessed. 0 = not configured:
--     that pack / item is not for sale in that universe (hidden in the shop, never mapped by
--     ProcessReceipt, so a receipt for it is "unknownProduct" -> NotProcessedYet, logged, never
--     granted);
--   * every universe lists the SAME keys (same packs, same premium items) with the same names,
--     Coins and Robux prices (those live in CoinPacks / LaunchCatalog, once);
--   * a universe not listed here sells nothing. Studio's unpublished places (GameId 0) and the
--     headless specs resolve to the PRIVATE DEV table, which is what they used before ids became
--     per-universe (a Studio test purchase never charges Robux).
--
-- A new product: create it in Creator Hub in EACH universe (fixed price, Managed Pricing off, the
-- Robux price exactly as in CoinPacks / LaunchCatalog), paste each id into its universe's table
-- below, and mirror the ids in assets/monetization/products.json (`environments`).

-- A Coin pack rung (Economy/CoinPacks.LADDER) and the same rung with its product id resolved.
export type Rung = { id: string, coins: number, robux: number }
export type Pack = { id: string, coins: number, robux: number, productId: number }

export type Table = {
	coinPacks: { [string]: number }, -- CoinPacks id -> Developer Product id (0 = not configured)
	cosmetics: { [string]: number }, -- LaunchCatalog item id (Robux premium) -> product id (0 = not configured)
	-- Seasons/PassCatalog productKey -> premium pass product (0 = not configured).
	passes: { [string]: number }?,
	-- Catalog/BundleCatalog productKey (one per bundle id + version) -> product (0 = not configured).
	bundles: { [string]: number }?,
	-- Catalog/GamePassCatalog productKey -> Roblox GAME PASS id (0 = not configured: not for sale,
	-- hidden, never prompted, never checked). A Game Pass is a permanent entitlement, NOT a
	-- Developer Product: it is never mapped by ProcessReceipt and its ownership is read with
	-- MarketplaceService:UserOwnsGamePassAsync (Entitlements/GamePassOwnership).
	gamePasses: { [string]: number }?,
}

local ProductIds = {}

-- "SPOOKSIDE DEV - Platform Test" (private, RolaWorks). Test infrastructure only.
ProductIds.PRIVATE_DEV = 10770745836
-- "SPOOKSIDE" (public production experience, RolaWorks).
ProductIds.PRODUCTION = 10771775715
-- The universe Studio's unpublished places (GameId 0) and the headless specs resolve to.
ProductIds.STUDIO_FALLBACK = ProductIds.PRIVATE_DEV
-- The server-only Platform/Roblox/PlaceConfig environment of each universe here. Resolution is
-- keyed on the same `game.GameId` PlaceConfig uses (this module also runs on the client, which
-- cannot read PlaceConfig); tests/LaunchMonetization.spec checks the two tables agree.
ProductIds.ENVIRONMENT_OF = table.freeze({
	[ProductIds.PRIVATE_DEV] = "private-dev",
	[ProductIds.PRODUCTION] = "production",
} :: { [number]: string })

local UNIVERSES: { [number]: Table } = {
	[ProductIds.PRIVATE_DEV] = {
		-- Created 2026-10-16 in the private dev universe, fixed prices, Managed Pricing off.
		coinPacks = {
			POCKET = 3718880151,
			POUCH = 3718880279,
			STASH = 3718880384,
			HAUL = 3718880495,
			VAULT = 3718880623,
		},
		-- Created 2026-10-18 by the lead (owner-approved), fixed price, Managed Pricing off.
		cosmetics = {
			vampire_skin_premium = 3719781743, -- "Curtain Call", R$149 (LaunchCatalog)
			werewolf_skin_premium = 3720221541, -- "Moonlit Inspector", R$149 (2026-10-20)
			witch_skin_premium = 3720221728, -- "Candlewick Archivist", R$149 (2026-10-20)
			ghost_skin_premium = 3720221853, -- "Bottled Moonlight", R$149 (2026-10-20)
			skeleton_skin_premium = 3720221991, -- "Crooked Clockwork Curator", R$149 (2026-10-20)
			mummy_skin_premium = 3720222121, -- "Midnight Bellhop", R$149 (2026-10-20)
			patchwork_skin_premium = 3720222235, -- "Stormcoat", R$149 (2026-10-20)
			scarecrow_skin_premium = 3720222344, -- "Harvest Host", R$149 (2026-10-20)
			gargoyle_skin_premium = 3720222465, -- "Bell-Tower Custodian", R$149 (2026-10-20)
			slime_skin_premium = 3720222579, -- "Glassy Night Parcel", R$149 (2026-10-20)
		},
		-- Created 2026-10-19 by the lead (owner-authorized), fixed price, Managed Pricing off.
		passes = {
			pass_midnight_mail_v1 = 3720171358, -- "Midnight Mail Premium Pass", R$399
		},
		bundles = {
			bundle_candlelight_patron_v1 = 3720171442, -- "Candlelight Collection" (renamed 2026-10-21), R$149
			bundle_vampire_spotlight_v1 = 3720171507, -- "Vampire Spotlight Bundle", R$199
		},
		-- Created 2026-10-20 by the lead (owner-authorized), fixed price, Managed Pricing off, icons
		-- from art/launch/gamepass. Never bought for testing.
		gamePasses = {
			night_patron = 2038235125, -- "Night Patron", R$249
			wardrobe_plus = 2038037064, -- "Wardrobe+", R$99
			emote_wheel_plus = 2041772482, -- "Emote Wheel+", R$99
			showcase_plus = 2042342400, -- "Showcase+", R$149
		},
	},
	[ProductIds.PRODUCTION] = {
		-- Created 2026-10-18 by the lead in the production universe (RolaWorks), same names and
		-- prices, Managed Pricing off, no icon yet.
		coinPacks = {
			POCKET = 3719636832, -- "Pocket of Coins", 300 Coins, R$49
			POUCH = 3719637086, -- "Pouch of Coins", 650 Coins, R$99
			STASH = 3719637302, -- "Stash of Coins", 1,750 Coins, R$249
			HAUL = 3719637499, -- "Haul of Coins", 3,750 Coins, R$499
			VAULT = 3719637643, -- "Vault of Coins", 8,000 Coins, R$999
		},
		-- Created 2026-10-18 by the lead (owner-approved), fixed price, Managed Pricing off.
		cosmetics = {
			vampire_skin_premium = 3719782134, -- "Curtain Call", R$149
			werewolf_skin_premium = 3720222709, -- "Moonlit Inspector", R$149 (2026-10-20)
			witch_skin_premium = 3720222786, -- "Candlewick Archivist", R$149 (2026-10-20)
			ghost_skin_premium = 3720222885, -- "Bottled Moonlight", R$149 (2026-10-20)
			skeleton_skin_premium = 3720223020, -- "Crooked Clockwork Curator", R$149 (2026-10-20)
			mummy_skin_premium = 3720223121, -- "Midnight Bellhop", R$149 (2026-10-20)
			patchwork_skin_premium = 3720223240, -- "Stormcoat", R$149 (2026-10-20)
			scarecrow_skin_premium = 3720223381, -- "Harvest Host", R$149 (2026-10-20)
			gargoyle_skin_premium = 3720223487, -- "Bell-Tower Custodian", R$149 (2026-10-20)
			slime_skin_premium = 3720223586, -- "Glassy Night Parcel", R$149 (2026-10-20)
		},
		-- Created 2026-10-19 by the lead (owner-authorized), fixed price, Managed Pricing off.
		passes = {
			pass_midnight_mail_v1 = 3720171610, -- "Midnight Mail Premium Pass", R$399
		},
		bundles = {
			bundle_candlelight_patron_v1 = 3720171659, -- "Candlelight Collection" (renamed 2026-10-21), R$149
			bundle_vampire_spotlight_v1 = 3720171753, -- "Vampire Spotlight Bundle", R$199
		},
		-- Created 2026-10-20 by the lead (owner-authorized), fixed price, Managed Pricing off, icons
		-- from art/launch/gamepass. Never bought for testing.
		gamePasses = {
			night_patron = 2042564377, -- "Night Patron", R$249
			wardrobe_plus = 2042696332, -- "Wardrobe+", R$99
			emote_wheel_plus = 2037863035, -- "Emote Wheel+", R$99
			showcase_plus = 2041892467, -- "Showcase+", R$149
		},
	},
}

local EMPTY: Table = { coinPacks = {}, cosmetics = {} }

ProductIds.UNIVERSES = UNIVERSES

-- The universe this place runs in (`game.GameId`; Studio's unpublished places report 0). Anything
-- that cannot be read (the headless specs have no engine) counts as 0.
function ProductIds.currentUniverse(): number
	local ok, id = pcall(function(): any
		return game.GameId
	end)
	if ok and typeof(id) == "number" and id == id and id >= 0 then
		return id
	end
	return 0
end

-- The id table for `universe`: its own, the private dev one for 0 (Studio / headless), or an empty
-- table (sells nothing) for any other universe.
function ProductIds.tableFor(universe: number): Table
	local own = UNIVERSES[universe]
	if own then
		return own
	end
	if universe == 0 then
		return UNIVERSES[ProductIds.STUDIO_FALLBACK]
	end
	return EMPTY
end

local function valid(id: any): number
	if typeof(id) == "number" and id == id and id > 0 and id == math.floor(id) then
		return id
	end
	return 0
end

-- The Coin pack's product id in `universe` (0 = not configured there).
function ProductIds.coinPack(universe: number, packId: string): number
	return valid(ProductIds.tableFor(universe).coinPacks[packId])
end

-- A pass's premium product id in `universe` (0 = not configured there).
function ProductIds.pass(universe: number, productKey: string): number
	local passes = ProductIds.tableFor(universe).passes
	return if passes then valid(passes[productKey]) else 0
end

-- A bundle (id + version) product id in `universe` (0 = not configured there).
function ProductIds.bundle(universe: number, productKey: string): number
	local bundles = ProductIds.tableFor(universe).bundles
	return if bundles then valid(bundles[productKey]) else 0
end

-- A Game Pass id in `universe` (0 = not configured there: not for sale, not checked).
function ProductIds.gamePass(universe: number, passKey: string): number
	local passes = ProductIds.tableFor(universe).gamePasses
	return if passes then valid(passes[passKey]) else 0
end

-- A premium cosmetic's product id in `universe` (0 = not configured there).
function ProductIds.cosmetic(universe: number, itemId: string): number
	return valid(ProductIds.tableFor(universe).cosmetics[itemId])
end

-- `ladder` with each rung's product id in `universe` (0 = not configured there).
function ProductIds.resolvePacks(ladder: { Rung }, universe: number): { Pack }
	local out: { Pack } = {}
	for _, rung in ladder do
		table.insert(out, {
			id = rung.id,
			coins = rung.coins,
			robux = rung.robux,
			productId = ProductIds.coinPack(universe, rung.id),
		})
	end
	return out
end

-- The packs that are for sale (a real product id) in a resolved list, in order.
function ProductIds.sellable(packs: { Pack }): { Pack }
	local out: { Pack } = {}
	for _, pack in packs do
		if pack.productId > 0 then
			table.insert(out, pack)
		end
	end
	return out
end

-- Problems with the table (specs and the boot log): every universe lists the same keys, ids are
-- whole positive numbers or 0, and no id is used twice anywhere.
function ProductIds.validate(): { string }
	local problems = {}
	local seen: { [number]: string } = {}
	local reference = UNIVERSES[ProductIds.PRIVATE_DEV]
	for universe, entry in UNIVERSES do
		for _, section in { "coinPacks", "cosmetics", "passes", "bundles", "gamePasses" } do
			local ids: { [string]: number } = (entry :: any)[section] or {}
			local ref: { [string]: number } = (reference :: any)[section] or {}
			for key in ref do
				if ids[key] == nil then
					table.insert(
						problems,
						string.format("%d %s: missing %s", universe, section, key)
					)
				end
			end
			for key, id in ids do
				if ref[key] == nil then
					table.insert(problems, string.format("%d %s: extra %s", universe, section, key))
				end
				if typeof(id) ~= "number" or id < 0 or id ~= math.floor(id) then
					table.insert(
						problems,
						string.format("%d %s.%s: bad id", universe, section, key)
					)
				elseif id > 0 then
					local where = string.format("%d %s.%s", universe, section, key)
					if seen[id] then
						table.insert(problems, where .. ": id shared with " .. seen[id])
					end
					seen[id] = where
				end
			end
		end
	end
	table.sort(problems)
	return problems
end

for _, entry in UNIVERSES do
	table.freeze(entry.coinPacks)
	table.freeze(entry.cosmetics)
	if entry.passes then
		table.freeze(entry.passes)
	end
	if entry.bundles then
		table.freeze(entry.bundles)
	end
	if entry.gamePasses then
		table.freeze(entry.gamePasses)
	end
	table.freeze(entry)
end
table.freeze(UNIVERSES)

return table.freeze(ProductIds)
