--!strict
-- Loadout validation (docs/architecture/MONSTER_AND_ATTACK_EXPANSION.md §5). Pure: the server
-- passes in what the player owns and which feature flags are off, so this module never reads
-- player data or services and can be tested headless.
--
-- The server is the only caller that matters. A client may run it to grey out choices, but its
-- answer is never trusted.

local AttackCatalog = require(script.Parent.AttackCatalog)
local MonsterCatalog = require(script.Parent.MonsterCatalog)
local SkinCatalog = require(script.Parent.SkinCatalog)

export type Loadout = {
	monster: string,
	attack: string,
	skin: string,
}

-- What the player owns. Starter attacks and starter skins are owned implicitly. `monsters` is the
-- player's monster set (Profile Inventory.Monsters, Meta/MonsterRoster): when it is given, only
-- those monsters may be played; when it is nil (catalog checks, display dummies, harnesses)
-- monster ownership is not checked.
export type Ownership = {
	attacks: { [string]: boolean },
	skins: { [string]: boolean },
	-- Attacks lent by an active Attack Trial (FUTURE); same shape as `attacks`.
	trials: { [string]: boolean }?,
	monsters: { [string]: boolean }?,
}

-- Feature flags that are switched OFF (server-controlled). Absent means enabled.
export type DisabledFlags = { [string]: boolean }

export type Rejection =
	"unknownMonster"
	| "monsterUnavailable"
	| "monsterNotOwned"
	| "unknownAttack"
	| "attackNotForMonster"
	| "attackUnavailable"
	| "attackNotOwned"
	| "unknownSkin"
	| "skinNotForMonster"
	| "skinUnavailable"
	| "skinNotOwned"

local Loadout = {}

local function flagOff(flag: string?, disabled: DisabledFlags?): boolean
	return flag ~= nil and disabled ~= nil and disabled[flag] == true
end

function Loadout.ownsAttack(attackId: string, ownership: Ownership): boolean
	local def = AttackCatalog.get(attackId)
	if not def then
		return false
	end
	if def.unlock.kind == "starter" or ownership.attacks[attackId] == true then
		return true
	end
	local trials = ownership.trials
	return def.trial and trials ~= nil and trials[attackId] == true
end

function Loadout.ownsSkin(skinId: string, ownership: Ownership): boolean
	local def = SkinCatalog.get(skinId)
	return def ~= nil and (def.starter or ownership.skins[skinId] == true)
end

function Loadout.monsterAvailable(monsterId: string, disabled: DisabledFlags?): boolean
	local def = MonsterCatalog.get(monsterId)
	return def ~= nil
		and MonsterCatalog.isPlayable(monsterId)
		and not flagOff(def.featureFlag, disabled)
end

-- True when `ownership` allows playing `monsterId` (always, when it carries no monster set).
function Loadout.ownsMonster(monsterId: string, ownership: Ownership): boolean
	local monsters = ownership.monsters
	return monsters == nil or monsters[monsterId] == true
end

-- Checks one loadout. Returns nil when valid, otherwise the first reason it is not.
function Loadout.check(loadout: Loadout, ownership: Ownership, disabled: DisabledFlags?): Rejection?
	local monster = MonsterCatalog.get(loadout.monster)
	if not monster then
		return "unknownMonster"
	elseif
		not MonsterCatalog.isPlayable(monster.id) -- live, and any dev-only gate open here
		or flagOff(monster.featureFlag, disabled)
	then
		return "monsterUnavailable"
	elseif not Loadout.ownsMonster(monster.id, ownership) then
		return "monsterNotOwned"
	end

	local attack = AttackCatalog.get(loadout.attack)
	if not attack then
		return "unknownAttack"
	elseif attack.monster ~= monster.id or not MonsterCatalog.hasAttack(monster, attack.id) then
		return "attackNotForMonster"
	elseif attack.status ~= "live" or flagOff(attack.featureFlag, disabled) then
		return "attackUnavailable"
	elseif not Loadout.ownsAttack(attack.id, ownership) then
		return "attackNotOwned"
	end

	local skin = SkinCatalog.get(loadout.skin)
	if not skin then
		return "unknownSkin"
	elseif skin.monster ~= monster.id then
		return "skinNotForMonster"
	elseif skin.status ~= "live" or flagOff(skin.featureFlag, disabled) then
		return "skinUnavailable"
	elseif not Loadout.ownsSkin(skin.id, ownership) then
		return "skinNotOwned"
	end
	return nil
end

-- The safe default for a monster: its starter attack and default skin. Nil if the monster
-- cannot be played right now.
function Loadout.defaultFor(monsterId: string, disabled: DisabledFlags?): Loadout?
	local monster = MonsterCatalog.get(monsterId)
	if not monster or not Loadout.monsterAvailable(monsterId, disabled) then
		return nil
	end
	local attack, skin = monster.starterAttack, monster.defaultSkin
	if not attack or not skin then
		return nil
	end
	local candidate = { monster = monster.id, attack = attack, skin = skin }
	local starterOnly: Ownership = { attacks = {}, skins = {} }
	return if Loadout.check(candidate, starterOnly, disabled) == nil then candidate else nil
end

-- The first playable monster's default: the last-resort loadout when nothing else is valid.
function Loadout.globalDefault(disabled: DisabledFlags?): Loadout?
	for _, monster in MonsterCatalog.playable() do
		local candidate = Loadout.defaultFor(monster.id, disabled)
		if candidate then
			return candidate
		end
	end
	return nil
end

-- Resolves what a player actually plays with, in order: the requested loadout, the last valid
-- loadout, the requested monster's default, the last monster's default, the first owned monster's
-- default, then the global default. With a monster set every step is an owned monster; the global
-- default is then only a loaner for a player who owns no playable monster yet (before The First
-- Knock's pick), so a body always has one. Also returns why the request was rejected, if it was.
function Loadout.resolve(
	requested: Loadout?,
	lastValid: Loadout?,
	ownership: Ownership,
	disabled: DisabledFlags?
): (Loadout?, Rejection?)
	local rejection: Rejection? = nil
	if requested then
		rejection = Loadout.check(requested, ownership, disabled)
		if rejection == nil then
			return requested, nil
		end
	end
	if lastValid and Loadout.check(lastValid, ownership, disabled) == nil then
		return lastValid, rejection
	end
	local function ownedDefault(monsterId: string?): Loadout?
		if not monsterId or not Loadout.ownsMonster(monsterId, ownership) then
			return nil
		end
		return Loadout.defaultFor(monsterId, disabled)
	end
	local fallback = ownedDefault(if requested then requested.monster else nil)
		or ownedDefault(if lastValid then lastValid.monster else nil)
	if not fallback then
		for _, monster in MonsterCatalog.playable() do
			fallback = ownedDefault(monster.id)
			if fallback then
				break
			end
		end
	end
	return fallback or Loadout.globalDefault(disabled), rejection
end

-- Strict shape check for untrusted remote payloads, before any lookup.
function Loadout.parse(payload: unknown): Loadout?
	if typeof(payload) ~= "table" then
		return nil
	end
	local t = payload :: { [any]: any }
	local monster, attack, skin = t.monster, t.attack, t.skin
	if typeof(monster) ~= "string" or typeof(attack) ~= "string" or typeof(skin) ~= "string" then
		return nil
	end
	if #monster > 64 or #attack > 64 or #skin > 64 then
		return nil
	end
	return { monster = monster, attack = attack, skin = skin }
end

return table.freeze(Loadout)
