--!strict
-- Profile versioning (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §4). On load the server
-- runs `load(raw)`: every migration from the stored version up, then `reconcile`, which fills any
-- field missing from the default without touching existing values. A profile from a NEWER schema
-- than this server knows is returned read-only, so a staged rollout can never downgrade data.
--
-- Migration n turns a version n-1 profile into version n. Migrations are pure and tested.

local ProfileSchema = require(script.Parent.ProfileSchema)

type Raw = { [string]: any }

local ProfileMigrations = {}

-- Index n = migration from version n-1 to n. Version 1 is the first schema; the scaffold's
-- pre-schema shape `{ version, coins }` (src/shared/Types.luau before 2026-10-12) counts as 0.
local MIGRATIONS: { (Raw) -> Raw } = {
	[1] = function(old: Raw): Raw
		local profile: Raw = ProfileSchema.default() :: any
		local coins = old.coins
		if typeof(coins) == "number" and coins >= 0 then
			profile.Wallet.Coins = math.floor(coins)
		end
		return profile
	end,
	-- Version 2 adds Onboarding (the First Knock tutorial). Every profile that existed before the
	-- tutorial shipped is grandfathered: marked complete at tutorial and reward version 1 so
	-- existing players are never sent back through it. Nothing is paid: the tutorial reward is
	-- granted only by completing the tutorial (Onboarding.completeAndReward), never by migration.
	-- A genuinely new profile never runs this step (it is created at the current version).
	[2] = function(old: Raw): Raw
		old.Onboarding = {
			TutorialVersionCompleted = 1,
			TutorialRewardVersionClaimed = 1,
			FirstMonsterChoice = nil,
			CompletedAt = 0,
			Grandfathered = true,
		}
		return old
	end,
	-- Version 3 adds Roster: new players now own one starter and unlock the rest of the launch
	-- roster by level (Meta/MonsterRoster). Every profile from before that played all four, so it
	-- is grandfathered: it owns the four launch monsters (as they were on 2026-10-15; this list is
	-- history and never follows later catalog changes) and never loses access. Nothing else moves:
	-- no Coins, no XP, no other inventory. Only the step runs on stored profiles; a new profile is
	-- created at the current version with an empty roster.
	[3] = function(old: Raw): Raw
		local inventory = if typeof(old.Inventory) == "table" then old.Inventory else {}
		old.Inventory = inventory
		local monsters = if typeof(inventory.Monsters) == "table" then inventory.Monsters else {}
		inventory.Monsters = monsters
		local unlocked = {}
		for _, monster in { "werewolf", "witch", "ghost", "skeleton" } do
			monsters[monster] = true
			unlocked[monster] = "legacy"
		end
		old.Roster = { Unlocked = unlocked, Grandfathered = true }
		return old
	end,
	-- Version 4 adds Store (launch store: per-monster equipped cosmetics, Mastery claims, receipts,
	-- crate history). Purely additive: ownership of the original four, Coins and every other field
	-- are untouched. An existing partial Store is kept and only its missing parts are filled.
	[4] = function(old: Raw): Raw
		local store = if typeof(old.Store) == "table" then old.Store else {}
		for key, value in ProfileSchema.newStore() :: any do
			if store[key] == nil then
				store[key] = value
			end
		end
		old.Store = store
		return old
	end,
	-- Version 5 adds FirstOfDay (Meta/FirstOfDay: the first Keep / first top finish of the UTC
	-- day). Purely additive and self-contained: day 0 with nothing earned, so the next official
	-- match decides today's bonuses as usual. Nothing is paid by the migration, and an existing
	-- partial record keeps its values. (Retention lane: renumber on merge if another lane also
	-- adds a step; the step itself does not depend on its index.)
	[5] = function(old: Raw): Raw
		local record = if typeof(old.FirstOfDay) == "table" then old.FirstOfDay else {}
		for key, value in ProfileSchema.newFirstOfDay() :: any do
			if record[key] == nil then
				record[key] = value
			end
		end
		old.FirstOfDay = record
		return old
	end,
}

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function versionOf(raw: Raw): number
	local version = raw.Version or raw.version
	return if typeof(version) == "number" then math.floor(version) else 0
end

-- Fills fields missing from `target` with copies of `template` values. Existing values win, and
-- keys only present in `target` (catalog-keyed maps) are kept.
function ProfileMigrations.reconcile(target: Raw, template: Raw): Raw
	for key, value in template do
		local current = target[key]
		if current == nil then
			target[key] = deepCopy(value)
		elseif typeof(current) == "table" and typeof(value) == "table" then
			ProfileMigrations.reconcile(current, value)
		end
	end
	return target
end

-- Fields whose stored type disagrees with the default's (a table where a number belongs, a string
-- domain...). Reconcile never overwrites existing values, so a damaged field would survive load
-- and break every reader; the persistence layer refuses such a profile instead of "repairing" it
-- by overwriting real data. Catalog-keyed maps are empty in the default, so they are not checked.
function ProfileMigrations.shapeProblems(profile: Raw): { string }
	local problems = {}
	local function walk(target: Raw, template: Raw, path: string)
		for key, expected in template do
			local actual = target[key]
			if actual ~= nil and typeof(actual) ~= typeof(expected) then
				table.insert(
					problems,
					string.format(
						"%s%s: %s, expected %s",
						path,
						key,
						typeof(actual),
						typeof(expected)
					)
				)
			elseif typeof(actual) == "table" then
				walk(actual, expected, path .. key .. ".")
			end
		end
	end
	walk(profile, ProfileSchema.default() :: any, "")
	return problems
end

export type LoadResult = {
	profile: ProfileSchema.Profile,
	readOnly: boolean, -- true when the stored version is newer than this server knows
	migratedFrom: number,
}

function ProfileMigrations.load(raw: unknown): LoadResult
	if typeof(raw) ~= "table" then
		return { profile = ProfileSchema.default(), readOnly = false, migratedFrom = -1 }
	end
	local data: Raw = deepCopy(raw)
	local from = versionOf(data)
	if from > ProfileSchema.VERSION then
		return { profile = data :: any, readOnly = true, migratedFrom = from }
	end
	for version = from + 1, ProfileSchema.VERSION do
		local migrate = MIGRATIONS[version]
		assert(migrate, "missing profile migration to version " .. version)
		data = migrate(data)
		data.Version = version
	end
	ProfileMigrations.reconcile(data, ProfileSchema.default() :: any)
	return { profile = data :: any, readOnly = false, migratedFrom = from }
end

ProfileMigrations.COUNT = #MIGRATIONS

return table.freeze(ProfileMigrations)
