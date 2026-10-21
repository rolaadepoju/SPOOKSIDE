--!strict
-- DEV ONLY: `/spk test-pass-xp`, `test-pass-xp-max`, `test-pass-premium` and `test-pass-reset`
-- (Systems/DevInspectorSystem) for QA of the Battle Pass book (docs/launch/PASS_REWARD_PROOF.md).
-- They act on the speaker's own profile and on the RUNNING pass only (the QA window opened by
-- `/spk test-pass`, Platform/DevPassWindow); no command takes an argument, so chat can never name a
-- user, a pass, a tier or an amount.
--
--   test-pass-xp       Pass XP is raised to exactly the next tier's threshold (one tier per use)
--   test-pass-xp-max   Pass XP is raised to the final tier's threshold (never lowered)
--   test-pass-premium  records Premium ownership through Seasons/PassCatalog.grantPremium, the
--                      function a real receipt runs (Platform/PurchaseEntitlements), with the DEV
--                      receipt key `dev:<userId>:<passId>`: idempotent, no MarketplaceService, no
--                      Robux. Premium rows already earned become claimable (once each).
--   test-pass-reset    clears the pass progress, claims and Premium for that pass: XP 0, claim marks,
--                      Premium false, the pass's `bp:<season>:` ledger keys, its History record and
--                      the DEV receipt, so the whole flow can be replayed. Items already granted into
--                      the inventory stay owned (free Coins on tiers 5, 10, ... are paid again if
--                      claimed again: dev scope only).
--
-- Only `BattlePass` (and its ledger keys) change: account XP, levels, Mastery, Ranked rating, Coins,
-- stats and history are untouched. Refused unless:
--   * a live server of the private RolaWorks dev universe 10770745836, profiles in exactly the
--     `dev` scope, and the speaker on DevTestProfile.DEVELOPERS; or
--   * Studio with session-memory profiles (nothing is durable there).
-- And only while a pass is running on this server (`def`). The change goes through the owned
-- session (port update) and a durable commit, and is written to the server log.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local BattlePass = require(Shared.Seasons.BattlePass)
local PassCatalog = require(Shared.Seasons.PassCatalog)
local DevTestProfile = require(script.Parent.DevTestProfile)

export type Action = "xp" | "max" | "premium" | "reset"

export type Deps = {
	studio: boolean,
	gameId: number,
	storeName: string, -- ProfileService.adapterName()
	port: DevTestProfile.Port,
	log: (line: string) -> (),
	def: PassCatalog.Definition?, -- the pass running on this server (nil: none)
	now: number,
}

export type Result = {
	ok: boolean,
	code: string, -- changed | unchanged | commitFailed | a REASONS key
	message: string, -- the full server-log line
	summary: string, -- short text for the developer's screen
	xpBefore: number?,
	xpAfter: number?,
	tierAfter: number?,
}

local DevPassProfile = {}

DevPassProfile.COMMANDS = table.freeze({
	["test-pass-xp"] = "xp",
	["test-pass-xp-max"] = "max",
	["test-pass-premium"] = "premium",
	["test-pass-reset"] = "reset",
} :: { [string]: Action })

DevPassProfile.REASONS = table.freeze({
	studioDurable = "in Studio only with session-memory profiles",
	wrongUniverse = "not available in this experience",
	wrongStore = "this server does not use the dev profile scope",
	notAllowListed = "not allowed for this account",
	profileNotReady = "your profile is still loading",
	readOnly = "your profile is read-only on this server",
	notWritable = "this server does not own your profile",
	noPass = "no pass is running here (run /spk test-pass first)",
})

-- Why the command may not run for `userId` here; nil when it may. Same rules as Mastery.
function DevPassProfile.refusal(deps: Deps, userId: number): string?
	if deps.studio then
		return if deps.storeName == "memory" then nil else "studioDurable"
	end
	if deps.gameId ~= DevTestProfile.UNIVERSE_ID then
		return "wrongUniverse"
	end
	if deps.storeName ~= DevTestProfile.STORE_NAME then
		return "wrongStore"
	end
	if DevTestProfile.DEVELOPERS[userId] ~= true then
		return "notAllowListed"
	end
	return nil
end

-- The DEV receipt key premium is recorded under (the real path prefixes it with `purchase:`).
function DevPassProfile.receiptKey(userId: number, def: PassCatalog.Definition): string
	return string.format("dev:%d:%s", userId, def.id)
end

-- The Pass XP `action` sets from `xp`, or nil when it changes nothing.
function DevPassProfile.targetXp(pass: BattlePass.Pass, xp: number, action: Action): number?
	local tiers = pass.tiers
	if action == "max" then
		local last = tiers[#tiers]
		return if last and xp < last.xp then last.xp else nil
	end
	local next = tiers[BattlePass.tierFor(pass, xp) + 1]
	return if next then next.xp else nil
end

local function currentXp(profile: any, pass: BattlePass.Pass): number
	return if profile.BattlePass.SeasonId == pass.seasonId then profile.BattlePass.XP else 0
end

-- Applies `action`; returns whether anything changed. Touches BattlePass and its ledger keys only.
function DevPassProfile.apply(
	profile: any,
	def: PassCatalog.Definition,
	userId: number,
	action: Action,
	now: number
): boolean
	local pass = PassCatalog.build(def)
	if action == "xp" or action == "max" then
		local xp = currentXp(profile, pass)
		local target = DevPassProfile.targetXp(pass, xp, action)
		if target == nil then
			return false
		end
		BattlePass.addXp(profile, pass, target - xp)
		return true
	elseif action == "premium" then
		return not PassCatalog.grantPremium(
			profile,
			def,
			DevPassProfile.receiptKey(userId, def),
			nil,
			now
		).replay
	end
	-- reset
	local data = profile.BattlePass
	local changed = false
	if data.SeasonId == def.seasonKey then
		changed = data.XP ~= 0
			or data.Premium
			or next(data.ClaimedFree) ~= nil
			or next(data.ClaimedPremium) ~= nil
		data.XP = 0
		data.Premium = false
		data.ClaimedFree = {}
		data.ClaimedPremium = {}
	end
	if data.History[def.seasonKey] ~= nil then
		data.History[def.seasonKey] = nil
		changed = true
	end
	local prefix = "bp:" .. def.seasonKey .. ":"
	local receipt = "purchase:" .. DevPassProfile.receiptKey(userId, def)
	for key in table.clone(profile.Entitlements) :: { [string]: any } do
		if string.sub(key, 1, #prefix) == prefix or key == receipt then
			profile.Entitlements[key] = nil
			changed = true
		end
	end
	return changed
end

local COMMAND_NAMES: { [Action]: string } = {
	xp = "test-pass-xp",
	max = "test-pass-xp-max",
	premium = "test-pass-premium",
	reset = "test-pass-reset",
}

local function describe(profile: any, def: PassCatalog.Definition): string
	local progress = BattlePass.progress(profile, PassCatalog.build(def))
	return string.format(
		"%s tier %d (%d Pass XP), Premium %s",
		string.upper(def.displayName),
		progress.tier,
		progress.xp,
		if progress.premiumOwned then "owned" else "not owned"
	)
end

function DevPassProfile.run(deps: Deps, userId: number, action: Action): Result
	local command = COMMAND_NAMES[action]
	local function finish(
		ok: boolean,
		code: string,
		message: string,
		summary: string,
		before: number?,
		after: number?,
		tier: number?
	): Result
		local line = string.format("[DevTest] %s for %d: %s", command, userId, message)
		deps.log(line)
		return {
			ok = ok,
			code = code,
			message = line,
			summary = summary,
			xpBefore = before,
			xpAfter = after,
			tierAfter = tier,
		}
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			"PASS REFUSED: " .. DevPassProfile.REASONS[code] .. ". Nothing changed."
		)
	end
	local refused = DevPassProfile.refusal(deps, userId)
	if refused then
		return refuse(refused)
	end
	local def = deps.def
	if def == nil then
		return refuse("noPass")
	end
	local profile, readOnly = deps.port.get(userId)
	if profile == nil then
		return refuse("profileNotReady")
	end
	if readOnly then
		return refuse("readOnly")
	end
	local pass = PassCatalog.build(def)
	local before = currentXp(profile, pass)
	local changed = false
	local updated = deps.port.update(userId, function(live)
		changed = DevPassProfile.apply(live, def, userId, action, deps.now)
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	local after = currentXp(profile, pass)
	local tier = BattlePass.tierFor(pass, after)
	local change = if changed
		then string.format(
			"BattlePass %s (%s): Pass XP %d -> %d, tier %d; only the pass changed",
			def.seasonKey,
			action,
			before,
			after,
			tier
		)
		else string.format("BattlePass %s (%s): nothing changed", def.seasonKey, action)
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			change .. "; NOT saved yet, run the command again",
			"PASS NOT SAVED YET. Run /spk " .. command .. " again.",
			before,
			after,
			tier
		)
	end
	local summary
	if action == "reset" then
		summary = "PASS RESET: " .. describe(profile, def) .. " — REOPEN THE PASS BOOK"
	elseif not changed then
		summary = "PASS UNCHANGED: " .. describe(profile, def) .. "."
	else
		summary = "PASS: " .. describe(profile, def) .. " — REOPEN THE PASS BOOK"
	end
	return finish(
		true,
		if changed then "changed" else "unchanged",
		change .. "; saved (durable)",
		summary,
		before,
		after,
		tier
	)
end

return table.freeze(DevPassProfile)
