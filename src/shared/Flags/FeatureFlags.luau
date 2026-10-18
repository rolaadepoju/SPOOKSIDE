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
	battlePass = false, -- not built yet
	-- The daily login reward (Meta/DailyRewards, claim-next): one tile in the Rewards book.
	dailyRewards = true,
	-- The Curiosity Shop PROTOTYPE shell (docs/architecture/STORE_PROTOTYPE.md): a read-only
	-- preview of cosmetics. It sells nothing and has no purchase path; OFF until the owner asks.
	storePreview = false,
	-- The LAUNCH STORE (docs/architecture/LAUNCH_STORE.md): server-authoritative Coin purchases of
	-- monsters 5-10 and cosmetics, equip, Mastery claims and crates. OFF by default: no store
	-- intent answers while it is off, and nothing is player-visible.
	launchStore = false,
	-- Real Robux receipts for the launch store (Platform/LaunchReceipts). OFF: ProcessReceipt for
	-- coin packs is never bound and no product exists (every productId is 0).
	launchReceipts = false,
	-- Reward sources (policy in src/shared/Meta and Entitlements). Retention (launch): challenges
	-- (3 daily + 3 weekly), playtime milestones (active official match time only, credited at
	-- settlement) and the first-of-the-day Keep / top-finish bonuses are ON and shown in the
	-- Rewards book (Screens/Hub/RetentionPanel). Premium, group and promo stay off until wired.
	playtimeRewards = true,
	challenges = true,
	firstOfDayBonus = true,
	premiumRewards = false,
	groupRewards = false,
	promoRewards = false,
	-- Modes
	mode_keep_the_pumpkin = true,
	mode_capture_the_pumpkin = false, -- planned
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
