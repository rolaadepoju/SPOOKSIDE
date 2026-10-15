--!strict
-- Unlocking Monster Attacks (PRODUCT_BLUEPRINT.md §6, §11). Attacks are sidegrades. An "earned"
-- attack needs its Monster Mastery level AND its Coin price; the grant and the Coin debit are one
-- Meta/CoinSpend transaction on the server's profile, recorded under the ledger key
-- `unlock:attack:<attackId>` (a replay is refused, never double-charged). There is no Robux,
-- Premium, group or promo path to an attack: those sources cannot grant attacks at all
-- (Entitlements/RewardClaim), and "event" attacks only come from their event.

local Shared = script.Parent.Parent
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local AttackEconomy = require(Shared.Economy.AttackEconomy)
local Loadout = require(Shared.Catalog.Loadout)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardLedger = require(Shared.Profile.RewardLedger)
local CoinSpend = require(script.Parent.CoinSpend)
local MonsterMastery = require(script.Parent.MonsterMastery)

export type Rejection =
	"unknownAttack"
	| "unavailable"
	| "alreadyOwned"
	| "notPurchasable"
	| "masteryTooLow"
	| "insufficientCoins"
	| "invalidPrice"

export type Requirement = {
	attackId: string,
	masteryLevel: number,
	currentMastery: number,
	coins: number,
	owned: boolean,
	purchasable: boolean,
}

-- Where attack definitions come from (the real AttackCatalog unless a spec injects fixtures).
export type Lookup = (attackId: string) -> AttackCatalog.AttackDef?

local AttackUnlocks = {}

local function defaultLookup(attackId: string): AttackCatalog.AttackDef?
	return AttackCatalog.get(attackId)
end

function AttackUnlocks.key(attackId: string): string
	return "unlock:attack:" .. attackId
end

function AttackUnlocks.requirement(
	profile: ProfileSchema.Profile,
	attackId: string,
	lookup: Lookup?
): Requirement?
	local find: Lookup = lookup or defaultLookup
	local def = find(attackId)
	if not def then
		return nil
	end
	local track = profile.MonsterMastery[def.monster]
	return {
		attackId = attackId,
		masteryLevel = def.unlock.mastery or 1,
		currentMastery = if track then MonsterMastery.levelFor(track.XP) else 1,
		coins = def.unlock.coins or 0,
		owned = def.unlock.kind == "starter" or profile.Inventory.Attacks[attackId] == true,
		purchasable = def.unlock.kind == "earned",
	}
end

function AttackUnlocks.unlock(
	profile: ProfileSchema.Profile,
	attackId: string,
	disabled: { [string]: boolean }?,
	now: number,
	lookup: Lookup?
): Rejection?
	local find: Lookup = lookup or defaultLookup
	local def = find(attackId)
	if not def then
		return "unknownAttack"
	end
	if def.status ~= "live" or (def.featureFlag and disabled and disabled[def.featureFlag]) then
		return "unavailable"
	end
	local need = AttackUnlocks.requirement(profile, attackId, lookup) :: Requirement
	if need.owned or RewardLedger.has(profile, AttackUnlocks.key(attackId)) then
		return "alreadyOwned"
	end
	if not need.purchasable then
		return "notPurchasable"
	end
	if need.currentMastery < need.masteryLevel then
		return "masteryTooLow"
	end
	-- One transaction: validate, grant, debit. Nothing yields in between.
	local rejection = CoinSpend.spend(
		profile,
		AttackUnlocks.key(attackId),
		"unlock",
		need.coins,
		{ attacks = { attackId } },
		now,
		true
	)
	if rejection == nil then
		return nil
	elseif rejection == "alreadyOwned" then
		return "alreadyOwned"
	elseif rejection == "insufficientCoins" then
		return "insufficientCoins"
	elseif rejection == "invalidPrice" then
		return "invalidPrice"
	end
	return "unavailable"
end

-- The Economy/AttackEconomy band an unlock rule sits on exactly, or nil.
function AttackUnlocks.bandOf(unlock: AttackCatalog.UnlockRule): string?
	for name, band in AttackEconomy.BANDS do
		if band.mastery == unlock.mastery and band.coins == unlock.coins then
			return name
		end
	end
	return nil
end

-- Problems with one attack's unlock rule: starters are free and ungated, earned attacks sit on a
-- price band with a Mastery gate, event attacks name their source and cost no Coins.
function AttackUnlocks.pricingProblems(def: AttackCatalog.AttackDef): { string }
	local problems = {}
	local unlock = def.unlock
	if unlock.kind == "starter" then
		if (unlock.coins or 0) ~= 0 or (unlock.mastery or 1) > 1 then
			table.insert(problems, def.id .. ": starter attacks are free and ungated")
		end
	elseif unlock.kind == "earned" then
		if (unlock.mastery or 0) < AttackEconomy.MIN_MASTERY then
			table.insert(problems, def.id .. ": earned attacks need a Mastery gate")
		end
		if AttackUnlocks.bandOf(unlock) == nil then
			table.insert(problems, def.id .. ": unlock is not on an attack price band")
		end
	elseif unlock.kind == "event" then
		if typeof(unlock.source) ~= "string" or (unlock.coins or 0) ~= 0 then
			table.insert(problems, def.id .. ": event attacks name a source and cost no Coins")
		end
	end
	return problems
end

-- Ownership for Loadout checks: owned monsters (Meta/MonsterRoster), attacks and skins, including
-- attacks lent by an active Attack Trial (FUTURE: the trial set comes from a server-side trial
-- state, never from the client).
function AttackUnlocks.ownership(
	profile: ProfileSchema.Profile,
	trials: { [string]: boolean }?
): Loadout.Ownership
	local lent: { [string]: boolean } = {}
	local given: { [string]: boolean } = trials or {}
	for attackId, active in given do
		local def = AttackCatalog.get(attackId)
		if active and def and def.trial then
			lent[attackId] = true
		end
	end
	return {
		attacks = profile.Inventory.Attacks,
		skins = profile.Inventory.Skins,
		trials = lent,
		monsters = profile.Inventory.Monsters,
	}
end

return table.freeze(AttackUnlocks)
