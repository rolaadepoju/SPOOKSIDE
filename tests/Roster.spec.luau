--!strict
-- The launch roster (Meta/MonsterRoster, Economy/RosterUnlockConfig, profile v3): new players own
-- one starter and unlock the rest by level, legacy profiles keep all four, nothing costs Coins or
-- Robux, a pending choice survives a reconnect, no unlock happens twice, and only owned monsters
-- reach a match loadout or the Locker. Also the roster.choose intent's round gate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local AccountProgression = require(Shared.Economy.AccountProgression)
local EconomyConfig = require(Shared.Economy.EconomyConfig)
local Loadout = require(Shared.Catalog.Loadout)
local LoadoutRequest = require(Shared.Match.LoadoutRequest)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local Onboarding = require(Shared.Onboarding.Onboarding)
local ProfileMigrations = require(Shared.Profile.ProfileMigrations)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)
local RosterView = require(Shared.UX.RosterView)
local TutorialRewardConfig = require(Shared.Economy.TutorialRewardConfig)
local FirstKnockView = require(Shared.UX.FirstKnockView)

local LAUNCH = { "werewolf", "witch", "ghost", "skeleton" }

local function owned(profile: any): { string }
	local list = {}
	for _, id in LAUNCH do
		if profile.Inventory.Monsters[id] then
			table.insert(list, id)
		end
	end
	return list
end

-- A new player who picked `starter` in The First Knock, at `level`.
local function newcomer(starter: string, level: number?): any
	local profile: any = ProfileSchema.default()
	Expect.truthy(Onboarding.chooseFirstMonster(profile, starter).ok)
	profile.Progression.Level = level or 1
	return profile
end

local function loadout(monster: string): Loadout.Loadout
	return (Loadout.defaultFor(monster) :: any) :: Loadout.Loadout
end

-- A stored copy of the profile, loaded the way a server loads it after a rejoin.
local function reload(profile: any): any
	local stored = ProfileMigrations.load(profile)
	Expect.falsy(stored.readOnly)
	return stored.profile
end

return {
	["profile v4: a brand-new player owns no monster; the launch roster is the four"] = function()
		Expect.truthy(ProfileSchema.VERSION >= 4, "the roster arrived in v3")
		Expect.equal(ProfileMigrations.COUNT, ProfileSchema.VERSION)
		local profile = ProfileSchema.default()
		Expect.deepEqual(owned(profile), {})
		Expect.deepEqual(profile.Roster, { Unlocked = {}, Grandfathered = false })
		Expect.deepEqual(MonsterRoster.launch(), LAUNCH)
		Expect.deepEqual(RosterUnlockConfig.LAUNCH, LAUNCH)
	end,

	["new owns 1: The First Knock's starter is the only launch monster owned"] = function()
		local profile = newcomer("ghost")
		Expect.deepEqual(owned(profile), { "ghost" })
		Expect.equal(profile.Roster.Unlocked.ghost, "starter")
		Expect.equal(profile.Loadout.Monster, "ghost")
		Expect.equal(MonsterRoster.pending(profile), nil, "nothing to choose at Level 1")
		-- A re-pick in a restarted (unfinished) tutorial run moves the starter: still exactly one.
		Expect.truthy(Onboarding.chooseFirstMonster(profile, "witch").ok)
		Expect.deepEqual(owned(profile), { "witch" })
		Expect.equal(profile.Roster.Unlocked.ghost, nil)
		-- Completed: the tutorial can never hand out another one.
		Onboarding.completeAndReward(profile, TutorialRewardConfig.WELCOME, 10)
		Expect.equal(Onboarding.chooseFirstMonster(profile, "skeleton").reason, "alreadyComplete")
		Expect.deepEqual(owned(profile), { "witch" })
	end,

	["legacy owns 4: every older profile is grandfathered and loses nothing"] = function()
		for _, raw in
			{
				{ version = 0, coins = 40 },
				{ Version = 1, Wallet = { Coins = 40, Currencies = {} } },
				{
					Version = 2,
					Wallet = { Coins = 40, Currencies = {} },
					Inventory = { Monsters = {}, Attacks = {}, Skins = {}, Cosmetics = {} },
					Loadout = {
						Monster = "skeleton",
						Attack = "rattle_apart",
						Skin = "skeleton_default",
					},
				},
			} :: { any }
		do
			local loaded = ProfileMigrations.load(raw)
			local profile: any = loaded.profile
			Expect.equal(profile.Version, ProfileSchema.VERSION)
			Expect.deepEqual(owned(profile), LAUNCH, "all four")
			Expect.truthy(profile.Roster.Grandfathered)
			for _, id in LAUNCH do
				Expect.equal(profile.Roster.Unlocked[id], "legacy")
			end
			Expect.equal(profile.Wallet.Coins, 40, "no Coins moved")
			Expect.equal(MonsterRoster.pending(profile), nil, "never asked to choose")
			Expect.deepEqual(MonsterRoster.sync(profile), {}, "nothing left to unlock")
			-- A tutorial replay (dev reset) never takes a legacy monster away.
			Onboarding.devReset(profile)
			Expect.truthy(Onboarding.chooseFirstMonster(profile, "ghost").ok)
			Expect.deepEqual(owned(profile), LAUNCH)
		end
		-- A profile from a newer schema stays read-only and untouched.
		local newer = ProfileMigrations.load({
			Version = ProfileSchema.VERSION + 1,
			Inventory = { Monsters = {} },
		})
		Expect.truthy(newer.readOnly)
	end,

	["Level 2 choose one of 3, Level 3 choose one of 2, Level 4 the last by itself, Level 5 all four"] = function()
		local profile = newcomer("ghost", 2)
		local first = MonsterRoster.pending(profile) :: MonsterRoster.Pending
		Expect.equal(first.kind, "choice")
		Expect.equal(first.key, "level2")
		Expect.deepEqual(first.options, { "werewolf", "witch", "skeleton" })
		Expect.equal(MonsterRoster.choose(profile, "ghost").reason, "alreadyOwned")
		Expect.equal(MonsterRoster.choose(profile, "dragon").reason, "unknownMonster")
		Expect.equal(MonsterRoster.choose(profile, "coming_soon_5").reason, "notOffered")
		local chosen = MonsterRoster.choose(profile, "witch")
		Expect.truthy(chosen.ok)
		Expect.deepEqual(chosen.grants, { { monster = "witch", source = "level2" } })
		Expect.deepEqual(owned(profile), { "witch", "ghost" })
		Expect.equal(profile.Loadout.Monster, "ghost", "a later unlock is never forced on")
		Expect.equal(MonsterRoster.pending(profile), nil, "one choice per level")

		profile.Progression.Level = 3
		local second = MonsterRoster.pending(profile) :: MonsterRoster.Pending
		Expect.equal(second.key, "level3")
		Expect.deepEqual(second.options, { "werewolf", "skeleton" })
		Expect.truthy(MonsterRoster.choose(profile, "skeleton").ok)
		Expect.deepEqual(owned(profile), { "witch", "ghost", "skeleton" })
		Expect.equal(MonsterRoster.pending(profile), nil, "the last one is never a choice")
		Expect.falsy(MonsterRoster.needsSync(profile), "not before Level 4")

		profile.Progression.Level = 4
		Expect.truthy(MonsterRoster.needsSync(profile))
		Expect.deepEqual(
			MonsterRoster.sync(profile),
			{ { monster = "werewolf", source = "level4" } }
		)
		Expect.deepEqual(owned(profile), LAUNCH)

		-- Level 5 owns all four even when choices were never made.
		local skipped = newcomer("witch", 5)
		Expect.equal(MonsterRoster.pending(skipped), nil, "graduation completes the roster")
		Expect.equal(#MonsterRoster.sync(skipped), 3)
		Expect.deepEqual(owned(skipped), LAUNCH)
		for _, id in { "werewolf", "ghost", "skeleton" } do
			Expect.equal(skipped.Roster.Unlocked[id], "level5")
		end
	end,

	["a player past several levels makes the choices in order; the last one follows at once"] = function()
		local profile = newcomer("werewolf", 4)
		Expect.equal((MonsterRoster.pending(profile) :: any).key, "level2")
		Expect.falsy(MonsterRoster.needsSync(profile), "two choices are still open")
		Expect.truthy(MonsterRoster.choose(profile, "ghost").ok)
		Expect.equal((MonsterRoster.pending(profile) :: any).key, "level3")
		local result = MonsterRoster.choose(profile, "witch")
		Expect.truthy(result.ok)
		Expect.deepEqual(result.grants, {
			{ monster = "witch", source = "level3" },
			{ monster = "skeleton", source = "level4" },
		})
		Expect.deepEqual(owned(profile), LAUNCH)
	end,

	["the pending choice survives a reconnect, and no unlock ever happens twice"] = function()
		local profile = newcomer("skeleton", 2)
		local before = MonsterRoster.pending(profile)
		local rejoined = reload(profile)
		Expect.deepEqual(MonsterRoster.pending(rejoined), before, "same choice after a rejoin")
		Expect.truthy(MonsterRoster.choose(rejoined, "ghost").ok)
		Expect.equal(MonsterRoster.choose(rejoined, "witch").reason, "noChoicePending")
		local again = reload(rejoined)
		Expect.equal(MonsterRoster.pending(again), nil)
		Expect.deepEqual(owned(again), { "ghost", "skeleton" })
		-- The automatic unlocks are idempotent.
		again.Progression.Level = 5
		Expect.equal(#MonsterRoster.sync(again), 2)
		Expect.deepEqual(MonsterRoster.sync(again), {})
		local sources = {}
		for _, source in again.Roster.Unlocked do
			sources[source] = (sources[source] or 0) + 1
		end
		Expect.deepEqual(sources, { starter = 1, level2 = 1, level5 = 2 })
	end,

	["the launch four cost no Coins and no Robux"] = function()
		Expect.equal(RosterUnlockConfig.COINS, 0)
		Expect.equal(RosterUnlockConfig.ROBUX, 0)
		Expect.deepEqual(EconomyConfig.validate(), {})
		local profile = newcomer("ghost", 4)
		profile.Wallet.Coins = 75
		local wallet = table.clone(profile.Wallet)
		MonsterRoster.choose(profile, "witch")
		MonsterRoster.choose(profile, "skeleton")
		MonsterRoster.sync(profile)
		Expect.deepEqual(owned(profile), LAUNCH)
		Expect.deepEqual(profile.Wallet, wallet, "the Wallet never moves")
		local free = table.clone(RosterUnlockConfig) :: any
		free.COINS = 50
		local domains = table.clone(EconomyConfig.DOMAINS) :: any
		domains.RosterUnlockConfig = free
		Expect.truthy(#EconomyConfig.validate(domains) > 0, "a price is a config problem")
	end,

	["the welcome XP is about a third of Level 1 → 2 and never reaches Level 2"] = function()
		local xp = TutorialRewardConfig.WELCOME.xp :: number
		local level1 = AccountProgression.LEVEL_TABLE[1]
		Expect.equal(xp, 100)
		Expect.truthy(xp < level1)
		Expect.near(xp / level1, 1 / 3, 0.01)
		local profile = ProfileSchema.default()
		Onboarding.completeAndReward(profile, TutorialRewardConfig.WELCOME, 10)
		Expect.equal(profile.Progression.Level, 1, "the welcome alone stays at Level 1")
	end,

	["an unowned monster is rejected in the match loadout; resolve never plays one"] = function()
		local profile = newcomer("ghost", 1)
		local ownership = AttackUnlocks.ownership(profile)
		local witch = loadout("witch")
		Expect.equal(Loadout.check(witch, ownership), "monsterNotOwned")
		local accepted, rejection = LoadoutRequest.validate(witch, "Loadout", false, ownership)
		Expect.equal(accepted, nil)
		Expect.equal(rejection, "monsterNotOwned")
		local _, joining = LoadoutRequest.validate(witch, "Live", true, ownership)
		Expect.equal(joining, "monsterNotOwned", "join in progress too")
		Expect.truthy(LoadoutRequest.validate(loadout("ghost"), "Loadout", false, ownership))
		-- The lock falls back to an owned monster, never to the request.
		local resolved = Loadout.resolve(witch, nil, ownership) :: Loadout.Loadout
		Expect.equal(resolved.monster, "ghost")
		local saved = Loadout.resolve(nil, loadout("skeleton"), ownership) :: Loadout.Loadout
		Expect.equal(saved.monster, "ghost", "an old saved pick of a locked monster")
		-- Owning nothing yet (before the starter) the body still gets a loaner.
		local none = AttackUnlocks.ownership(ProfileSchema.default())
		Expect.truthy(Loadout.resolve(nil, nil, none))
	end,

	["the roster view says when each locked monster unlocks"] = function()
		local profile = newcomer("ghost", 1)
		local view = MonsterRoster.view(profile, false)
		Expect.deepEqual(view.owned, { "ghost" })
		Expect.equal(view.equipped, "ghost")
		Expect.equal(RosterView.lockLine(view, "witch"), "Unlocks at Level 2")
		Expect.equal(RosterView.lockLine(view, "ghost"), nil)
		profile.Progression.Level = 2
		MonsterRoster.choose(profile, "witch")
		view = MonsterRoster.view(profile, false)
		Expect.equal(RosterView.lockLine(view, "skeleton"), "Unlocks at Level 3")
		profile.Progression.Level = 3
		MonsterRoster.choose(profile, "skeleton")
		view = MonsterRoster.view(profile, false)
		Expect.equal(RosterView.lockLine(view, "werewolf"), "Unlocks at Level 4")
		-- An open choice: ready now, or after the round in play.
		local open = newcomer("ghost", 2)
		Expect.equal(
			RosterView.lockLine(MonsterRoster.view(open, false), "witch"),
			"Ready to unlock"
		)
		local blocked = MonsterRoster.view(open, true)
		Expect.falsy((blocked.pending :: any).available)
		Expect.equal(RosterView.lockLine(blocked, "witch"), RosterView.AFTER_ROUND)
		local screen = RosterView.choice(MonsterRoster.view(open, false)) :: RosterView.ChoiceScreen
		Expect.equal(screen.kicker, "Level 2")
		Expect.equal(#screen.options, 3)
		Expect.equal(RosterView.confirmText(screen.kind, "Witch"), "Unlock Witch")
		local starter = RosterView.choice(MonsterRoster.view(ProfileSchema.default() :: any, false))
		Expect.equal((starter :: any).kind, "starter")
		Expect.equal(RosterView.joinedText({ "witch" }), "Witch joins you!")
	end,

	["roster.choose: the server picks the open choice, refuses during play, never charges"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		local profile = beginner.join(1, function(p)
			p.Inventory.Monsters = { ghost = true }
			p.Roster = { Unlocked = { ghost = "starter" }, Grandfathered = false }
			p.Progression.Level = 2
			p.Wallet.Coins = 10
		end)
		beginner.server.localPhase = "Live"
		Expect.equal(
			beginner.request(1, "roster.choose", { monster = "witch" }).code,
			"MATCH_IN_PROGRESS",
			"a player who levels mid-round finishes it first"
		)
		Expect.equal(profile.Inventory.Monsters.witch, nil)
		beginner.server.localPhase = "Closed"
		Expect.equal(
			beginner.request(1, "roster.choose", { monster = "ghost" }).code,
			"ALREADY_OWNED"
		)
		Expect.equal(
			beginner.request(1, "roster.choose", { monster = "coming_soon_6" }).code,
			"ROSTER_NO_CHOICE"
		)
		local commits = beginner.ctx.profiles.commits
		local result = beginner.request(1, "roster.choose", { monster = "witch" })
		Expect.truthy(result.ok, tostring(result.code))
		Expect.equal(result.data.source, "level2")
		Expect.truthy(profile.Inventory.Monsters.witch)
		Expect.equal(profile.Wallet.Coins, 10)
		Expect.equal(beginner.ctx.profiles.commits, commits + 1, "saved at once")
		Expect.equal(beginner.ctx.analytics.count("monster_unlocked"), 1)
		Expect.equal(
			beginner.request(1, "roster.choose", { monster = "skeleton" }).code,
			"ROSTER_NO_CHOICE",
			"no second unlock at Level 2"
		)
		Expect.equal(
			beginner.request(1, "roster.choose", { monster = "x", extra = 1 }).code,
			"REQUEST_INVALID"
		)
		-- Not on a Tutorial or Match place: The First Knock has its own pick.
		local tutorial = Fakes.platform({ role = "Tutorial" })
		tutorial.joinNew(2)
		Expect.equal(
			tutorial.request(2, "roster.choose", { monster = "witch" }).code,
			"NOT_AVAILABLE_HERE"
		)
	end,

	["The First Knock asks once before the permanent starter pick"] = function()
		Expect.equal(FirstKnockView.confirmTitle("Ghost"), "START WITH GHOST?")
		Expect.equal(FirstKnockView.CONFIRM_LINE, "You'll unlock the others as you grow.")
		Expect.equal(FirstKnockView.CONFIRM_YES, "Yes — this one")
		Expect.equal(FirstKnockView.CONFIRM_NO, "Look again")
		Expect.falsy(string.find(FirstKnockView.rewardNote(true), "Every monster"))
	end,

	["roster.choose on a Hub waits while the player's round is in play"] = function()
		local hub = Fakes.platform({ role = "Hub" })
		hub.join(1, function(p)
			p.Inventory.Monsters = { ghost = true }
			p.Roster = { Unlocked = { ghost = "starter" }, Grandfathered = false }
			p.Progression.Level = 3
		end)
		local playing: any = {
			view = function()
				return { state = "playing" }
			end,
		}
		hub.server.casualHost = playing
		Expect.equal(
			hub.request(1, "roster.choose", { monster = "witch" }).code,
			"MATCH_IN_PROGRESS"
		)
		hub.server.casualHost = Fakes.casualHost()
		Expect.truthy(hub.request(1, "roster.choose", { monster = "witch" }).ok)
		local state = hub.request(1, "query.hub").data
		Expect.equal(state.locker.roster.pending.key, "level3")
		Expect.truthy(state.actions["roster.choose"].enabled)
	end,
}
