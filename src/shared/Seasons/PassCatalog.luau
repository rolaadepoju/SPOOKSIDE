--!strict
-- The Battle Passes that exist, each an IMMUTABLE manifest (owner launch directive 2026-10-19).
-- Identities are explicit and never shared with Ranked:
--   pass id + version   "midnight_mail" v1: the content and product a receipt is bound to
--   seasonKey           "pass_mm1": what profile.BattlePass.SeasonId and the bp:<key>:… ledger
--                       keys use (Ranked keeps its own season ids, e.g. "S1")
--   productKey          Economy/ProductIds' key for the premium product in each universe
-- A receipt grants the pass its product maps to, never "whatever pass is current".
--
-- Dates are the OWNER's: live config `battlePass.startsAt` / `.endsAt` (UTC seconds; 0 = not
-- scheduled, so no pass runs and nothing can expire). There is no placeholder launch date here.
-- Selling premium additionally needs every premium row FINISHED (Catalog/CosmeticReadiness) and a
-- real product id: until then the premium track is visible as a preview but cannot be bought.
--
-- Return policy (documented for players): pass rewards are not promised to be exclusive forever;
-- a later reissue is announced honestly and never counterfeits earned competitive prestige.

local Shared = script.Parent.Parent
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local PassConfig = require(Shared.Economy.PassConfig)
local RewardLedger = require(Shared.Profile.RewardLedger)
local BattlePass = require(script.Parent.BattlePass)
local PassBuilder = require(script.Parent.PassBuilder)

export type Row = { free: string?, premium: string? } -- catalog item ids

export type Definition = {
	id: string,
	version: number,
	seasonKey: string,
	displayName: string,
	productKey: string,
	premiumRobux: number, -- the concept price; the live price is the product's (Creator Hub)
	rows: { [number]: Row },
	completionTitle: string?, -- granted with the last free tier
}

export type Window = { startsAt: number, endsAt: number }

local PassCatalog = {}

-- MIDNIGHT MAIL (pass content identity; docs/content/BATTLE_PASS_CONTENT_PLAN.md). Free Coins on
-- tiers 5..30 come from PassConfig.FREE_TRACK_COINS (100 every 5th tier).
PassCatalog.MIDNIGHT_MAIL = table.freeze({
	id = "midnight_mail",
	version = 1,
	seasonKey = "pass_mm1",
	displayName = "Midnight Mail",
	productKey = "pass_midnight_mail_v1",
	premiumRobux = 399,
	completionTitle = "title_mm_mail_carrier",
	rows = table.freeze({
		[1] = { premium = "mm_skin_dead_letter_clerk", free = "badge_mm_opening_postmark" },
		[2] = { premium = "title_mm_postmarked" },
		[3] = { premium = "banner_mm_airmail_border", free = "title_mm_pen_pal" },
		[4] = { premium = "badge_mm_wax_seal" },
		[5] = { premium = "mm_emote_lick_and_stamp" },
		[6] = { premium = "banner_mm_sorting_office", free = "badge_mm_mailroom" },
		[7] = { premium = "badge_mm_moth_dispatch" },
		[8] = { premium = "mm_pose_signed_receipt", free = "banner_mm_dead_letter_drawer" },
		[9] = { premium = "title_mm_first_class" },
		[10] = { premium = "mm_skin_parcel_post" },
		[11] = { premium = "nameplate_mm_twine_knot", free = "badge_mm_night_route" },
		[12] = { premium = "banner_mm_moth_mail", free = "mm_emote_special_delivery" },
		[13] = { premium = "mm_emote_return_to_sender" },
		[14] = { premium = "title_mm_wrong_address", free = "title_mm_letter_opener" },
		[15] = { premium = "banner_mm_wax_and_wick" },
		[16] = { premium = "mm_skin_special_handling", free = "mm_skin_postage_paid" },
		[17] = { premium = "badge_mm_crooked_parcel" },
		[18] = { premium = "mm_ready_night_sorting", free = "banner_mm_postmark" },
		[19] = { premium = "title_mm_express_post" },
		[20] = { premium = "mm_skin_lost_letter" },
		[21] = { premium = "badge_mm_sealed_envelope", free = "badge_mm_returned_letter" },
		[22] = { premium = "banner_mm_midnight_route" },
		[23] = { premium = "mm_emote_couriers_courtesy", free = "title_mm_night_post" },
		[24] = { premium = "mm_pose_signed_sealed", free = "mm_pose_parcel_presented" },
		[25] = { premium = "nameplate_mm_moth_mail" },
		[26] = { premium = "mm_skin_airmail" },
		[27] = { premium = "banner_mm_lantern_dispatch", free = "banner_mm_paper_border" },
		[28] = { premium = "mm_ready_final_delivery" },
		[29] = { premium = "title_mm_night_service", free = "banner_mm_midnight_mail" },
		[30] = { premium = "mm_skin_night_courier", free = "title_mm_mail_carrier" },
	} :: { [number]: Row }),
} :: Definition)

PassCatalog.PASSES = table.freeze({ PassCatalog.MIDNIGHT_MAIL })

function PassCatalog.get(id: string): Definition?
	for _, def in PassCatalog.PASSES do
		if def.id == id then
			return def
		end
	end
	return nil
end

function PassCatalog.bySeasonKey(seasonKey: string): Definition?
	for _, def in PassCatalog.PASSES do
		if def.seasonKey == seasonKey then
			return def
		end
	end
	return nil
end

-- Problems with a pass manifest against the catalog: every row names a real PASS item, premium
-- has a reward on every tier, no item is used twice, the tier count matches PassConfig.
function PassCatalog.validate(def: Definition, catalog: LaunchCatalog.Catalog?): { string }
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local problems = {}
	local used: { [string]: boolean } = {}
	for tier = 1, PassConfig.TIERS do
		local row = def.rows[tier]
		if not row or not row.premium then
			table.insert(problems, string.format("tier %d has no premium reward", tier))
		end
		for _, id in { row and row.free, row and row.premium } do
			if id == nil then
				continue
			end
			local item = items[id]
			if not item then
				table.insert(problems, string.format("tier %d: unknown item %s", tier, id))
			elseif not LaunchCatalog.has(item, "PASS") then
				table.insert(problems, string.format("tier %d: %s is not a pass item", tier, id))
			end
			if used[id] then
				table.insert(problems, string.format("tier %d: %s used twice", tier, id))
			end
			used[id] = true
		end
	end
	for tier in def.rows do
		if tier < 1 or tier > PassConfig.TIERS then
			table.insert(problems, "row outside the pass: " .. tostring(tier))
		end
	end
	return problems
end

-- The premium rows that are not finished yet (art, clips). Empty = the track is real.
function PassCatalog.unfinishedPremium(def: Definition, catalog: LaunchCatalog.Catalog?): { string }
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local missing = {}
	for tier = 1, PassConfig.TIERS do
		local row = def.rows[tier]
		local item = if row and row.premium then items[row.premium] else nil
		if not item or not CosmeticReadiness.isFinished(item) then
			table.insert(missing, row and row.premium or ("tier " .. tier))
		end
	end
	return missing
end

-- Whether the premium track may be SOLD: every premium row finished and a product configured.
function PassCatalog.premiumSellable(
	def: Definition,
	productId: number,
	catalog: LaunchCatalog.Catalog?
): boolean
	return productId > 0 and #PassCatalog.unfinishedPremium(def, catalog) == 0
end

-- The tier rewards (cosmetic ids, plus the Free track's Coins from PassConfig). A row whose item
-- is not finished grants nothing yet: an unfinished reward is never given as an invisible id.
function PassCatalog.build(
	def: Definition,
	catalog: LaunchCatalog.Catalog?,
	window: Window?
): BattlePass.Pass
	local items = (catalog or LaunchCatalog.DEFAULT).byId
	local function rewardFor(id: string?): RewardLedger.Rewards?
		if not id then
			return nil
		end
		local item = items[id]
		if not item or not CosmeticReadiness.isFinished(item) then
			return nil
		end
		return { cosmetics = { id } }
	end
	local pass = PassBuilder.build(def.seasonKey, def.seasonKey, function(tier, track)
		local row = def.rows[tier]
		if not row then
			return nil
		end
		return rewardFor(if track == "premium" then row.premium else row.free)
	end)
	if window then
		pass.startsAt = window.startsAt
		pass.endsAt = window.endsAt
	end
	return pass
end

-- The owner-set window from live config values (0 = not scheduled).
function PassCatalog.window(startsAt: number?, endsAt: number?): Window?
	local s, e = startsAt or 0, endsAt or 0
	if s <= 0 or e <= s then
		return nil
	end
	return { startsAt = s, endsAt = e }
end

-- Running at `now`: inside the window. Sales close at `endsAt - closeSalesSeconds` so a prompt is
-- never opened for a pass that ends before its receipt arrives (delayed receipts still grant).
function PassCatalog.running(window: Window?, now: number): boolean
	return window ~= nil and now >= window.startsAt and now < window.endsAt
end

function PassCatalog.salesOpen(window: Window?, now: number, closeSalesSeconds: number): boolean
	return window ~= nil and now >= window.startsAt and now < window.endsAt - closeSalesSeconds
end

-- SEASON END POLICY: earned, unclaimed rewards of a finished pass are granted automatically
-- (durable: the same bp:<key>:<tier>:<track> ledger keys a manual claim uses, so a later claim
-- or a repeated archive is a no-op). Unreached tiers are never granted. Premium rows only when
-- the profile owned premium for that pass. Returns the claim keys granted now.
function PassCatalog.archiveEarned(
	profile: any,
	def: Definition,
	catalog: LaunchCatalog.Catalog?,
	now: number
): { string }
	local current = profile.BattlePass
	local data = if current.SeasonId == def.seasonKey
		then current
		else current.History[def.seasonKey]
	if data == nil then
		return {}
	end
	local pass = PassCatalog.build(def, catalog)
	local reached = BattlePass.tierFor(pass, data.XP)
	local granted = {}
	for tierNumber = 1, reached do
		local tier = pass.tiers[tierNumber]
		for _, track: BattlePass.Track in { "free" :: BattlePass.Track, "premium" } do
			local rewards = if track == "premium" then tier.premium else tier.free
			if not rewards or (track == "premium" and not data.Premium) then
				continue
			end
			local claimed = if track == "premium" then data.ClaimedPremium else data.ClaimedFree
			if claimed[tostring(tierNumber)] then
				continue
			end
			local key = BattlePass.claimKey(def.seasonKey, tierNumber, track)
			if RewardLedger.grant(profile, key, "battlePass", rewards, now) then
				claimed[tostring(tierNumber)] = true
				table.insert(granted, key)
			end
		end
	end
	return granted
end

-- Moves a profile onto `def`'s pass. The finished pass's earned, unclaimed rewards are granted
-- first (archiveEarned), then its record is kept in History, then the new pass starts fresh.
-- Returns true when it rolled over.
function PassCatalog.rollover(
	profile: any,
	def: Definition,
	catalog: LaunchCatalog.Catalog?,
	now: number
): boolean
	local data = profile.BattlePass
	local previous = if data.SeasonId then PassCatalog.bySeasonKey(data.SeasonId) else nil
	local rolled = data.SeasonId ~= def.seasonKey
	if rolled and previous then
		PassCatalog.archiveEarned(profile, previous, catalog, now)
	end
	-- ensureSeason keeps the finished pass's record in History.
	BattlePass.ensureSeason(profile, PassCatalog.build(def, catalog))
	-- Earlier passes whose rollover happened elsewhere (a settlement's ensureSeason): archive their
	-- earned rewards now. Idempotent: claimed tiers are marked.
	for seasonKey in data.History do
		local older = PassCatalog.bySeasonKey(seasonKey)
		if older then
			PassCatalog.archiveEarned(profile, older, catalog, now)
		end
	end
	return rolled
end

export type PremiumGrant = { ok: boolean, replay: boolean, archived: { string } }

-- End the configured pass without starting another one. History preserves the final XP,
-- premium entitlement and claim marks; the active fields are cleared only after archiving.
function PassCatalog.finish(
	profile: any,
	def: Definition,
	catalog: LaunchCatalog.Catalog?,
	now: number
): { string }
	local granted = PassCatalog.archiveEarned(profile, def, catalog, now)
	local data = profile.BattlePass
	if data.SeasonId == def.seasonKey then
		data.History[def.seasonKey] = {
			XP = data.XP,
			Premium = data.Premium,
			ClaimedFree = data.ClaimedFree,
			ClaimedPremium = data.ClaimedPremium,
		}
		data.SeasonId = nil
		data.XP, data.Premium = 0, false
		data.ClaimedFree, data.ClaimedPremium = {}, {}
	end
	return granted
end

function PassCatalog.needsNormalization(
	profile: any,
	def: Definition,
	window: Window,
	now: number
): boolean
	local data = profile.BattlePass
	if PassCatalog.running(window, now) then
		return data.SeasonId ~= def.seasonKey
	end
	if now < window.endsAt then
		return false
	end
	if data.SeasonId == def.seasonKey then
		return true
	end
	local history = data.History[def.seasonKey]
	if history then
		local pass = PassCatalog.build(def)
		for tier = 1, BattlePass.tierFor(pass, history.XP) do
			local row = pass.tiers[tier]
			if
				(row.free and not history.ClaimedFree[tostring(tier)])
				or (history.Premium and row.premium and not history.ClaimedPremium[tostring(tier)])
			then
				return true
			end
		end
	end
	return false
end

function PassCatalog.normalize(profile: any, def: Definition, window: Window, now: number)
	if PassCatalog.running(window, now) then
		PassCatalog.rollover(profile, def, nil, now)
	elseif now >= window.endsAt then
		PassCatalog.finish(profile, def, nil, now)
	end
end

-- Records premium ownership of THIS pass for a purchase (the product's own pass, never the current
-- one). Exactly once per receipt (the purchase:<receipt> key) and per pass (bp:<key>:premium). A
-- receipt for a pass that already ended still grants: the premium rewards the player had earned on
-- it are archived at once. Premium never adds Pass XP.
function PassCatalog.grantPremium(
	profile: any,
	def: Definition,
	receiptKey: string,
	catalog: LaunchCatalog.Catalog?,
	now: number,
	ended: boolean?
): PremiumGrant
	if not RewardLedger.grant(profile, "purchase:" .. receiptKey, "purchase", {}, now) then
		return { ok = true, replay = true, archived = {} }
	end
	RewardLedger.grant(profile, "bp:" .. def.seasonKey .. ":premium", "battlePass", {}, now)
	local data = profile.BattlePass
	if ended and data.SeasonId == def.seasonKey then
		PassCatalog.finish(profile, def, catalog, now)
	end
	if data.SeasonId == nil and data.History[def.seasonKey] == nil and not ended then
		BattlePass.ensureSeason(profile, PassCatalog.build(def, catalog))
	end
	if data.SeasonId == def.seasonKey then
		data.Premium = true
		return { ok = true, replay = false, archived = {} }
	end
	local record = data.History[def.seasonKey]
	if record == nil then
		-- Bought for a pass this profile never played: ownership is recorded; nothing was earned.
		record = { XP = 0, Premium = true, ClaimedFree = {}, ClaimedPremium = {} }
		data.History[def.seasonKey] = record
	end
	record.Premium = true
	return {
		ok = true,
		replay = false,
		archived = PassCatalog.archiveEarned(profile, def, catalog, now),
	}
end

return table.freeze(PassCatalog)
