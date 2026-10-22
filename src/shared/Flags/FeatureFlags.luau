--!strict
-- Server-controlled feature flags (PRODUCT_BLUEPRINT.md §15). Every flag has a code default; the
-- server may override them at runtime (a future remote-config source), and clients only ever see
-- the resulting values. Catalog entries reference flags by name (`featureFlag`), so a monster,
-- attack, skin, mode or map can be switched off without a code change.
--
-- `Loadout.check` and `ModeCatalog.isPlayable` take the set of flags that are OFF; build it with
-- `FeatureFlags.disabledSet`.

local DevTestGate = require(script.Parent.DevTestGate)

export type Flags = { [string]: boolean }

local DEFAULTS: Flags = table.freeze({
	-- Product areas
	ranked = true,
	customs = true,
	joinInProgress = true,
	parties = true,
	-- The Midnight Mail pass (Seasons/PassCatalog): ON, but a pass runs only inside the owner's
	-- live-config window (battlePass.startsAt/endsAt; 0 = not scheduled), and premium sells only
	-- when every premium row is finished and a product exists.
	battlePass = true,
	-- The daily login reward (Meta/DailyRewards, claim-next): one tile in the Rewards book.
	dailyRewards = true,
	-- LAUNCH STORE (docs/architecture/LAUNCH_STORE.md), ON for the launch build (owner-approved
	-- 2026-10-18 for the private experiences). The platform only runs in a universe PlaceConfig
	-- lists, so Studio's unpublished places and unknown universes stay inert. Each is a live kill
	-- switch: the PlatformLiveConfig document can turn it off without a code change.
	-- `storePreview`: the Curiosity Shop's door (Screens/Hub/ShopV2, the player-facing shop).
	storePreview = true,
	-- `launchStore`: server-authoritative Coin purchases of monsters 5-10 and cosmetics, equip,
	-- Mastery claims and crates (Platform/Handlers/StoreHandlers).
	launchStore = true,
	-- `launchReceipts`: Robux receipts (Platform/ReceiptRouter) for the products configured for
	-- THIS universe in Economy/ProductIds; a universe whose ids are all 0 binds nothing and shows no
	-- Coins counter.
	launchReceipts = true,
	-- Reward sources (policy in src/shared/Meta and Entitlements). Retention (launch): challenges
	-- (3 daily + 3 weekly), playtime milestones (active official match time only, credited at
	-- settlement) and the first-of-the-day Keep / top-finish bonuses are ON and shown in the
	-- Rewards book (Screens/Hub/RetentionPanel). Premium and group extras are on (Membership section); promo stays off until wired.
	playtimeRewards = true,
	challenges = true,
	firstOfDayBonus = true,
	-- Round bonuses (Entitlements/MembershipBonus, launch directive 2026-10-19): RolaWorks group
	-- members +10% Coins, Roblox Premium +10% Account XP, from eligible public rewarded rounds.
	membershipBonus = true,
	-- Membership extras (a one-time group nameplate, a Premium profile accent; no Coins): ON, the
	-- Rewards book offers both claims (UX/RetentionView membership, Screens/Hub/RetentionPanel);
	-- the group claim still shows only once live config names the group (group.rolaworksGroupId).
	-- Promo codes: ON (owner decision 2026-10-21). The codes and their windows are server-only
	-- (Platform/PromoCampaigns); the Rewards book's Codes door redeems them (Screens/Hub/CodesPanel).
	premiumRewards = true,
	groupRewards = true,
	promoRewards = true,
	-- Modes
	mode_keep_the_pumpkin = true,
	mode_capture_the_pumpkin = true, -- live on Last Train (2026-10-19)
	ranked_capture_the_pumpkin = false, -- Capture in Ranked: off until a live team-Ranked test
	mode_pumpkin_hoard = false, -- planned
	-- Maintenance: no new queues, matches, Customs or teleports into matches (players already in
	-- a match finish it).
	maintenance = false,
	-- Gameplay kill switches (live tuning safety)
	litFuse = true,
	attackTrials = false, -- not built yet
	-- The Vampire pipeline-proof monster (Flags/DevTestGate): ON only in an unpublished Studio place
	-- that opts in (production-test.project.json). `resolve` forces it, so no live config, override
	-- or client can turn it on anywhere else.
	vampireTest = DevTestGate.vampireTest(),
	-- The Mummy stage-1 test gate (Flags/DevTestGate): the same rule over its own opt-in attribute.
	mummyTest = DevTestGate.mummyTest(),
	-- The launch-monster test gate (Patchwork, Slime, Scarecrow, Gargoyle): same rule, own attribute.
	launchMonsterTest = DevTestGate.launchMonsterTest(),
})

local FeatureFlags = {}

FeatureFlags.DEFAULTS = DEFAULTS

-- Applies server overrides to the defaults. Unknown names are allowed (catalog-defined flags such
-- as a single monster's), non-boolean values are ignored.
function FeatureFlags.resolve(overrides: { [string]: any }?): Flags
	local flags = table.clone(DEFAULTS)
	local given: { [string]: any } = overrides or {}
	for name, value in given do
		if typeof(name) == "string" and typeof(value) == "boolean" then
			flags[name] = value
		end
	end
	flags[DevTestGate.VAMPIRE_FLAG] = DevTestGate.vampireTest() -- dev gate: never overridable
	flags[DevTestGate.MUMMY_FLAG] = DevTestGate.mummyTest() -- dev gate: never overridable
	flags[DevTestGate.LAUNCH_FLAG] = DevTestGate.launchMonsterTest() -- dev gate: never overridable
	return table.freeze(flags)
end

-- A flag absent from both defaults and overrides counts as ON (catalog flags default to enabled).
function FeatureFlags.enabled(flags: Flags, name: string): boolean
	return flags[name] ~= false
end

-- The names switched OFF, in the shape Loadout and ModeCatalog take.
function FeatureFlags.disabledSet(flags: Flags): { [string]: boolean }
	local off = {}
	for name, value in flags do
		if value == false then
			off[name] = true
		end
	end
	return off
end

return table.freeze(FeatureFlags)
