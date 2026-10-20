--!strict
-- Profile schema v4 (the launch store's Store block, docs/architecture/LAUNCH_STORE.md): legacy
-- profiles migrate without loss and a save/load round trip keeps every store field.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local LEGACY = { "werewolf", "witch", "ghost", "skeleton" }

local function keys(set: { [string]: boolean }): { string }
	local out = {}
	for id, on in set do
		if on then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

local function sorted(list: { string }): { string }
	local out = table.clone(list)
	table.sort(out)
	return out
end

return {
	["schema is v4 and a new profile carries an empty Store"] = function()
		Expect.truthy(ProfileSchema.VERSION >= 4, "the Store arrived in v4")
		Expect.equal(ProfileMigrations.COUNT, ProfileSchema.VERSION)
		local profile = ProfileSchema.default()
		Expect.deepEqual(profile.Store, {
			Equipped = {},
			ProfileEquipped = {},
			MasteryClaims = {},
			Receipts = {},
			Crate = { Opened = 0, LastAt = 0, Recent = {} },
			Presets = {}, -- Wardrobe+ presets (additive, no version bump)
			Showcase = {}, -- profile showcase (additive, no version bump)
			Badges = {}, -- Roblox badges earned/confirmed (additive, no version bump)
		})
		Expect.deepEqual(ProfileMigrations.shapeProblems(profile :: any), {})
	end,

	["a v3 profile migrates to v4 keeping the original four, Coins and everything else"] = function()
		local old: any = ProfileSchema.default()
		old.Version = 3
		old.Store = nil
		old.Wallet.Coins = 777
		old.Progression.Level = 6
		for _, id in LEGACY do
			old.Inventory.Monsters[id] = true
			old.Roster.Unlocked[id] = "legacy"
		end
		old.Inventory.Cosmetics.some_title = true
		old.Loadout.Cosmetics.Title = "some_title"
		old.Entitlements["purchase:abc"] = { Source = "purchase", At = 5, Summary = "x" }
		local loaded = ProfileMigrations.load(old)
		local profile: any = loaded.profile
		Expect.equal(loaded.migratedFrom, 3)
		Expect.equal(profile.Version, ProfileSchema.VERSION)
		Expect.equal(profile.Wallet.Coins, 777)
		Expect.equal(profile.Progression.Level, 6)
		Expect.deepEqual(keys(profile.Inventory.Monsters), sorted(LEGACY))
		Expect.truthy(profile.Inventory.Cosmetics.some_title)
		Expect.equal(profile.Loadout.Cosmetics.Title, "some_title")
		Expect.equal(profile.Entitlements["purchase:abc"].Source, "purchase")
		Expect.equal(profile.Store.Crate.Opened, 0)
		Expect.deepEqual(ProfileMigrations.shapeProblems(profile), {})
	end,

	["legacy profiles from every older version arrive at v4 with the four and their Coins"] = function()
		for _, raw in
			{
				{ version = 0, coins = 40 },
				{ Version = 1, Wallet = { Coins = 40, Currencies = {} } },
				{ Version = 2, Wallet = { Coins = 40, Currencies = {} } },
			} :: { any }
		do
			local profile: any = ProfileMigrations.load(raw).profile
			Expect.equal(profile.Version, ProfileSchema.VERSION)
			Expect.equal(profile.Wallet.Coins, 40)
			Expect.deepEqual(keys(profile.Inventory.Monsters), sorted(LEGACY))
			Expect.deepEqual(profile.Store.Receipts, {})
		end
	end,

	["a partial Store keeps what it has and fills the rest"] = function()
		local old: any = ProfileSchema.default()
		old.Version = 3
		old.Store =
			{ Receipts = { ["robux:1"] = { Result = "granted", At = 1, Kind = "coinPack" } } }
		local profile: any = ProfileMigrations.load(old).profile
		Expect.equal(profile.Store.Receipts["robux:1"].Result, "granted")
		Expect.deepEqual(profile.Store.Equipped, {})
		Expect.equal(profile.Store.Crate.Opened, 0)
	end,

	["every store field round-trips through a save and a load"] = function()
		local profile: any = ProfileSchema.default()
		profile.Store.Equipped.vampire = { skin = "vampire_ink", socialIdle = "vampire_idle" }
		profile.Store.ProfileEquipped.title = "title_a"
		profile.Store.MasteryClaims.vampire = { ["3"] = true }
		profile.Store.Receipts["req:a"] =
			{ Result = "granted", At = 9, Kind = "monster", Ref = "vampire" }
		profile.Store.Crate = { Opened = 2, LastAt = 9, Recent = { "x", "y" } }
		profile.Inventory.Monsters.vampire = true
		profile.Inventory.Cosmetics.title_a = true
		local loaded = ProfileMigrations.load(profile)
		Expect.falsy(loaded.readOnly)
		Expect.equal(loaded.migratedFrom, ProfileSchema.VERSION)
		Expect.deepEqual((loaded.profile :: any).Store, profile.Store)
		Expect.truthy((loaded.profile :: any).Inventory.Monsters.vampire)
		Expect.truthy((loaded.profile :: any).Inventory.Cosmetics.title_a)
	end,
}
