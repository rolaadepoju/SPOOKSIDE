--!strict
-- The launch roster: which launch monsters a player owns and how the rest unlock
-- (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §2.1; the numbers are
-- Economy/RosterUnlockConfig). Pure rules over the profile. Only the server writes; clients get
-- `view` (PlayerGui.SpkData.Roster and query.hub's locker) and never decide anything.
--
--   owns          Inventory.Monsters is the one ownership set; Catalog/Loadout checks it for every
--                 loadout (Monster Select, the Locker, the match lock)
--   grantStarter  The First Knock's Monster Hall pick: the starter is the only launch monster
--                 owned after the tutorial
--   pending       the choice the player owes now: the starter (they own no launch monster: only
--                 outside The First Knock, e.g. a test place) or the Level 2 / Level 3 choice
--                 among the launch monsters still locked
--   choose        settles that choice: one offered monster, recorded once
--   sync          the automatic unlocks: the last launch monster at Level 4, the whole roster at
--                 Level 5 (graduation). Idempotent
--   view          what the screens show: owned, locked, "Unlocks at Level N", the open choice
--
-- Every unlock is recorded in Roster.Unlocked with its source, so a milestone pays out once and a
-- replay changes nothing. Nothing here touches the Wallet: launch monsters cost no Coins and no
-- Robux. Nothing ever removes a monster, except a starter re-picked during an unfinished First
-- Knock (grantStarter), which the player never left the tutorial with. When a choice is made does
-- not matter: a pending choice is derived from the level and the record, so it survives any
-- disconnect, and the server decides when it may be made (never during a round's play).

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local Loadout = require(Shared.Catalog.Loadout)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)

type Profile = ProfileSchema.Profile

export type PendingKind = "starter" | "choice"

-- The choice a player owes. `key` is the Roster.Unlocked source it is recorded under ("starter",
-- "level2", "level3"); `level` the account level it belongs to; `options` the launch monsters on
-- offer (catalog order).
export type Pending = {
	kind: PendingKind,
	key: string,
	level: number,
	options: { string },
}

export type Grant = { monster: string, source: string }

export type ChoiceResult = {
	ok: boolean,
	-- "unknownMonster" | "noChoicePending" | "alreadyOwned" | "notOffered"
	reason: string?,
	monster: string?,
	source: string?,
	grants: { Grant }, -- the choice first, then anything it completed (the Level 4 monster)
}

export type MonsterView = {
	id: string,
	owned: boolean,
	launch: boolean, -- part of the launch roster (unlocks by level, never sold)
	source: string?, -- how it was unlocked (owned launch monsters)
	unlockLevel: number?, -- locked launch monsters: the level it can unlock at
	choosable: boolean, -- on offer in the open choice
}

export type PendingView = {
	kind: PendingKind,
	key: string,
	level: number,
	options: { string },
	available: boolean, -- false while the player's round is in play: finish it first
}

export type View = {
	v: number,
	level: number,
	equipped: string?, -- the saved (Locker) monster, when owned
	owned: { string }, -- owned playable monsters, catalog order
	monsters: { MonsterView }, -- every playable monster, catalog order
	pending: PendingView?,
}

local MonsterRoster = {}

MonsterRoster.CONFIG = RosterUnlockConfig
MonsterRoster.VIEW_VERSION = 1
MonsterRoster.STARTER = "starter"
MonsterRoster.LEGACY = "legacy"

-- The launch roster in catalog order (only ids the catalog knows).
local LAUNCH: { string } = {}
for _, def in MonsterCatalog.all() do
	if table.find(RosterUnlockConfig.LAUNCH, def.id) then
		table.insert(LAUNCH, def.id)
	end
end
table.freeze(LAUNCH)

function MonsterRoster.launch(): { string }
	return LAUNCH
end

function MonsterRoster.isLaunch(monsterId: string): boolean
	return table.find(LAUNCH, monsterId) ~= nil
end

-- The Roster.Unlocked source for an account level's milestone.
function MonsterRoster.levelKey(level: number): string
	return "level" .. tostring(level)
end

function MonsterRoster.owns(profile: Profile, monsterId: string): boolean
	return profile.Inventory.Monsters[monsterId] == true
end

-- Launch monsters the player does not own yet, catalog order.
function MonsterRoster.locked(profile: Profile): { string }
	local list = {}
	for _, id in LAUNCH do
		if not MonsterRoster.owns(profile, id) then
			table.insert(list, id)
		end
	end
	return list
end

local function claimed(profile: Profile, key: string): boolean
	for _, source in profile.Roster.Unlocked do
		if source == key then
			return true
		end
	end
	return false
end

local function grant(profile: Profile, monsterId: string, source: string): Grant
	profile.Inventory.Monsters[monsterId] = true
	if profile.Roster.Unlocked[monsterId] == nil then
		profile.Roster.Unlocked[monsterId] = source
	end
	return { monster = monsterId, source = source }
end

-- Wears a monster with its starter attack and default skin (the first monster a player owns).
local function equip(profile: Profile, monsterId: string)
	local loadout = Loadout.defaultFor(monsterId)
	if loadout then
		profile.Loadout.Monster = loadout.monster
		profile.Loadout.Attack = loadout.attack
		profile.Loadout.Skin = loadout.skin
	end
end

-- The choice the player owes right now, or nil. At graduation the roster completes by itself
-- (sync), so no choice is ever owed from then on.
function MonsterRoster.pending(profile: Profile): Pending?
	local locked = MonsterRoster.locked(profile)
	local level = profile.Progression.Level
	if #locked == 0 or level >= RosterUnlockConfig.COMPLETE_LEVEL then
		return nil
	end
	if #locked == #LAUNCH then
		return { kind = "starter", key = MonsterRoster.STARTER, level = 1, options = locked }
	end
	if #locked < 2 then
		return nil -- the last one unlocks by itself at the final level
	end
	for _, at in RosterUnlockConfig.CHOICE_LEVELS do
		local key = MonsterRoster.levelKey(at)
		if at <= level and not claimed(profile, key) then
			return { kind = "choice", key = key, level = at, options = locked }
		end
	end
	return nil
end

-- The automatic unlocks the profile is due (nothing is changed). The final launch monster at the
-- final level once it is the only one left; every launch monster at graduation.
function MonsterRoster.due(profile: Profile): { Grant }
	local locked = MonsterRoster.locked(profile)
	local level = profile.Progression.Level
	local due = {}
	if #locked == 0 then
		return due
	end
	if level >= RosterUnlockConfig.COMPLETE_LEVEL then
		local source = MonsterRoster.levelKey(RosterUnlockConfig.COMPLETE_LEVEL)
		for _, id in locked do
			table.insert(due, { monster = id, source = source })
		end
	elseif level >= RosterUnlockConfig.FINAL_LEVEL and #locked == 1 and #LAUNCH > 1 then
		table.insert(
			due,
			{ monster = locked[1], source = MonsterRoster.levelKey(RosterUnlockConfig.FINAL_LEVEL) }
		)
	end
	return due
end

function MonsterRoster.needsSync(profile: Profile): boolean
	return #MonsterRoster.due(profile) > 0
end

-- Applies the automatic unlocks. Returns what it granted (empty when nothing was due).
function MonsterRoster.sync(profile: Profile): { Grant }
	local granted = {}
	for _, item in MonsterRoster.due(profile) do
		table.insert(granted, grant(profile, item.monster, item.source))
	end
	return granted
end

-- Settles the pending choice with `monsterId` (untrusted). The starter is also worn at once (it is
-- the player's only monster); a later choice is unlocked, never forced on. Anything the choice
-- completes (the final launch monster at the final level) is granted in the same call.
function MonsterRoster.choose(profile: Profile, monsterId: unknown): ChoiceResult
	if typeof(monsterId) ~= "string" or #monsterId == 0 or #monsterId > 64 then
		return { ok = false, reason = "unknownMonster", grants = {} }
	end
	local pending = MonsterRoster.pending(profile)
	if not pending then
		return { ok = false, reason = "noChoicePending", grants = {} }
	end
	if not table.find(pending.options, monsterId) then
		local reason = if MonsterRoster.owns(profile, monsterId)
			then "alreadyOwned"
			elseif MonsterCatalog.get(monsterId) == nil then "unknownMonster"
			else "notOffered"
		return { ok = false, reason = reason, grants = {} }
	end
	local grants = { grant(profile, monsterId, pending.key) }
	if pending.kind == "starter" then
		equip(profile, monsterId)
	end
	for _, extra in MonsterRoster.sync(profile) do
		table.insert(grants, extra)
	end
	return { ok = true, monster = monsterId, source = pending.key, grants = grants }
end

-- The First Knock's Monster Hall pick (Onboarding.chooseFirstMonster validates it is live and the
-- tutorial is not complete). The starter becomes owned; a starter recorded by an earlier,
-- unfinished run of the tutorial is replaced, so the tutorial always leaves exactly one. Monsters
-- owned for any other reason (legacy, level unlocks) are never touched.
function MonsterRoster.grantStarter(profile: Profile, monsterId: string): { Grant }
	local unlocked = profile.Roster.Unlocked
	for other, source in table.clone(unlocked) do
		if source == MonsterRoster.STARTER and other ~= monsterId then
			unlocked[other] = nil
			profile.Inventory.Monsters[other] = nil
		end
	end
	if MonsterRoster.owns(profile, monsterId) then
		return {}
	end
	return { grant(profile, monsterId, MonsterRoster.STARTER) }
end

-- The level at which a locked launch monster can unlock: the open choice's level when it is on
-- offer now (at or below the player's level), else the next milestone that can still unlock it.
-- Nil for owned monsters and for monsters outside the launch roster.
function MonsterRoster.unlockLevel(profile: Profile, monsterId: string): number?
	if MonsterRoster.owns(profile, monsterId) or not MonsterRoster.isLaunch(monsterId) then
		return nil
	end
	local pending = MonsterRoster.pending(profile)
	if pending and table.find(pending.options, monsterId) then
		return pending.level
	end
	local level = profile.Progression.Level
	local lockedCount = #MonsterRoster.locked(profile)
	if lockedCount >= 2 then
		for _, at in RosterUnlockConfig.CHOICE_LEVELS do
			if at > level and not claimed(profile, MonsterRoster.levelKey(at)) then
				return at
			end
		end
	elseif lockedCount == 1 then
		return RosterUnlockConfig.FINAL_LEVEL
	end
	return RosterUnlockConfig.COMPLETE_LEVEL
end

-- The player's roster for their own screens. `blocked`: their round is in play, so the open
-- choice waits until it ends.
function MonsterRoster.view(profile: Profile, blocked: boolean?): View
	local pending = MonsterRoster.pending(profile)
	local owned = {}
	local monsters = {}
	for _, def in MonsterCatalog.playable() do
		local isOwned = MonsterRoster.owns(profile, def.id)
		if isOwned then
			table.insert(owned, def.id)
		end
		table.insert(monsters, {
			id = def.id,
			owned = isOwned,
			launch = MonsterRoster.isLaunch(def.id),
			source = if isOwned then profile.Roster.Unlocked[def.id] else nil,
			unlockLevel = MonsterRoster.unlockLevel(profile, def.id),
			choosable = pending ~= nil and table.find(pending.options, def.id) ~= nil,
		})
	end
	local saved = profile.Loadout.Monster
	return {
		v = MonsterRoster.VIEW_VERSION,
		level = profile.Progression.Level,
		-- A saved monster that is not playable here (dev-gated) is not shown as equipped.
		equipped = if saved
				and MonsterRoster.owns(profile, saved)
				and MonsterCatalog.isPlayable(saved)
			then saved
			else nil,
		owned = owned,
		monsters = monsters,
		pending = if pending
			then {
				kind = pending.kind,
				key = pending.key,
				level = pending.level,
				options = table.clone(pending.options),
				available = blocked ~= true,
			}
			else nil,
	}
end

return table.freeze(MonsterRoster)
