--!strict
-- The First Knock's durable state (docs/tutorial/THE_FIRST_KNOCK.md). Pure rules over
-- ProfileSchema.Onboarding, used by the server only (routing, the tutorial place, dev tools) and
-- tested headless:
--
--   needsTutorial      TutorialVersionCompleted is below the current tutorial version.
--   chooseFirstMonster the Monster Hall pick: the starter. It becomes owned (Meta/MonsterRoster:
--                      the only launch monster a new player owns after the tutorial; the rest
--                      unlock at Levels 2-4) and is equipped (starter attack, default skin).
--   completeAndReward  one mutation that marks the tutorial complete and pays the welcome reward
--                      exactly once (ledger key `tutorial:v<version>`). Safe to repeat: a replay
--                      after a double request, a reconnect or a failed transfer pays nothing.
--
-- Completing the First Knock also completes the Beginner TutorialFlow (`Tutorial.Completed`), so a
-- first-time player is not taught the same basics again and Ranked's tutorial requirement is met.

local Shared = script.Parent.Parent
local Loadout = require(Shared.Catalog.Loadout)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardClaim = require(Shared.Entitlements.RewardClaim)
local RewardLedger = require(Shared.Profile.RewardLedger)

type Profile = ProfileSchema.Profile

local Onboarding = {}

-- Raise to offer a revised tutorial; completed players keep their history (they stay complete
-- at the old version, so a raise would route them through again only if that is intended).
Onboarding.CURRENT_TUTORIAL_VERSION = 1
local REWARD_SOURCE: RewardLedger.Source = "tutorial"
Onboarding.REWARD_SOURCE = REWARD_SOURCE

function Onboarding.rewardKey(version: number): string
	return "tutorial:v" .. tostring(version)
end

Onboarding.REWARD_KEY = Onboarding.rewardKey(Onboarding.CURRENT_TUTORIAL_VERSION)

function Onboarding.isComplete(profile: Profile): boolean
	return profile.Onboarding.TutorialVersionCompleted >= Onboarding.CURRENT_TUTORIAL_VERSION
end

function Onboarding.needsTutorial(profile: Profile): boolean
	return not Onboarding.isComplete(profile)
end

-- True once this version's reward is paid (or waived for a grandfathered profile, which is marked
-- claimed by migration without a ledger entry).
function Onboarding.rewardClaimed(profile: Profile, version: number?): boolean
	local v = version or Onboarding.CURRENT_TUTORIAL_VERSION
	return profile.Onboarding.TutorialRewardVersionClaimed >= v
		or RewardLedger.has(profile, Onboarding.rewardKey(v))
end

export type FirstPick = {
	ok: boolean,
	reason: string?, -- "unknownMonster" | "monsterUnavailable" | "alreadyComplete"
	loadout: Loadout.Loadout?,
}

-- The Monster Hall choice: the starter. Validates against the live launch roster and feature
-- flags, makes it the player's owned starter (MonsterRoster.grantStarter: a pick from an earlier,
-- unfinished run is replaced; a monster owned any other way is never taken) and equips its starter
-- attack and default skin. Refused once the tutorial is complete, so a completed player cannot
-- re-pick (or pick up another monster) through the tutorial.
function Onboarding.chooseFirstMonster(
	profile: Profile,
	monsterId: unknown,
	disabled: Loadout.DisabledFlags?
): FirstPick
	if Onboarding.isComplete(profile) then
		return { ok = false, reason = "alreadyComplete" }
	end
	if typeof(monsterId) ~= "string" or #monsterId == 0 or #monsterId > 64 then
		return { ok = false, reason = "unknownMonster" }
	end
	if not MonsterCatalog.get(monsterId) then
		return { ok = false, reason = "unknownMonster" }
	end
	local loadout = Loadout.defaultFor(monsterId, disabled)
	if not loadout or not MonsterRoster.isLaunch(monsterId) then
		return { ok = false, reason = "monsterUnavailable" }
	end
	MonsterRoster.grantStarter(profile, loadout.monster)
	profile.Loadout.Monster = loadout.monster
	profile.Loadout.Attack = loadout.attack
	profile.Loadout.Skin = loadout.skin
	profile.Onboarding.FirstMonsterChoice = loadout.monster
	return { ok = true, loadout = loadout }
end

export type Completion = {
	ok: boolean,
	reason: string?, -- "invalidReward"
	newlyCompleted: boolean, -- false when it was already complete (a replay)
	rewardPaid: boolean, -- true only the one time the reward is granted
	rewards: RewardLedger.Rewards?,
	claim: RewardClaim.ClaimResult?,
}

-- Marks the current tutorial version complete and pays `rewards` once. Call only after the server
-- has observed the final test; the caller commits the profile before showing the reward or moving
-- the player. Idempotent: every later call returns newlyCompleted = false, rewardPaid = false.
function Onboarding.completeAndReward(
	profile: Profile,
	rewards: RewardLedger.Rewards,
	now: number
): Completion
	local version = Onboarding.CURRENT_TUTORIAL_VERSION
	local onboarding = profile.Onboarding
	local newlyCompleted = onboarding.TutorialVersionCompleted < version
	local claim: RewardClaim.ClaimResult? = nil
	local rewardPaid = false
	if not Onboarding.rewardClaimed(profile, version) then
		local result =
			RewardClaim.grant(profile, Onboarding.rewardKey(version), REWARD_SOURCE, rewards, now)
		if not result.ok and result.reason == "invalidReward" then
			-- Fail closed: nothing is marked, so a fixed config can still pay later.
			return {
				ok = false,
				reason = "invalidReward",
				newlyCompleted = false,
				rewardPaid = false,
				claim = result,
			}
		end
		claim = result
		rewardPaid = result.ok
	end
	if newlyCompleted then
		onboarding.TutorialVersionCompleted = version
		onboarding.CompletedAt = now
	end
	onboarding.TutorialRewardVersionClaimed =
		math.max(onboarding.TutorialRewardVersionClaimed, version)
	-- The First Knock teaches the Beginner TutorialFlow's basics: one tutorial, never two.
	profile.Tutorial.Completed = true
	return {
		ok = true,
		newlyCompleted = newlyCompleted,
		rewardPaid = rewardPaid,
		rewards = if rewardPaid then rewards else nil,
		claim = claim,
	}
end

-- PRIVATE DEV ONLY (/spk tutorial-reset): makes the profile tutorial-incomplete again so the First
-- Knock can be replayed. Removes the ledger key too, so a replay pays again on the dev profile;
-- Coins and XP already paid are not taken back. Returns a description of what changed.
function Onboarding.devReset(profile: Profile): { string }
	local fields: { [string]: any } = profile.Onboarding :: any
	local changed = {}
	local function set(field: string, value: any)
		local current = fields[field]
		if current ~= value then
			table.insert(
				changed,
				string.format("%s %s→%s", field, tostring(current), tostring(value))
			)
			fields[field] = value
		end
	end
	set("TutorialVersionCompleted", 0)
	set("TutorialRewardVersionClaimed", 0)
	set("FirstMonsterChoice", nil)
	set("CompletedAt", 0)
	set("Grandfathered", false)
	local key = Onboarding.rewardKey(Onboarding.CURRENT_TUTORIAL_VERSION)
	if profile.Entitlements[key] then
		profile.Entitlements[key] = nil
		table.insert(changed, "ledger " .. key .. " removed")
	end
	return changed
end

-- PRIVATE DEV ONLY (/spk tutorial-complete): marks the tutorial complete WITHOUT paying the reward
-- (for routing tests). The reward version stays as it was.
function Onboarding.devComplete(profile: Profile, now: number): boolean
	if Onboarding.isComplete(profile) then
		return false
	end
	profile.Onboarding.TutorialVersionCompleted = Onboarding.CURRENT_TUTORIAL_VERSION
	profile.Onboarding.CompletedAt = now
	return true
end

export type Status = {
	versionCompleted: number,
	rewardVersionClaimed: number,
	firstMonster: string?,
	grandfathered: boolean,
	needsTutorial: boolean,
}

function Onboarding.status(profile: Profile): Status
	local onboarding = profile.Onboarding
	return {
		versionCompleted = onboarding.TutorialVersionCompleted,
		rewardVersionClaimed = onboarding.TutorialRewardVersionClaimed,
		firstMonster = onboarding.FirstMonsterChoice,
		grandfathered = onboarding.Grandfathered,
		needsTutorial = Onboarding.needsTutorial(profile),
	}
end

return table.freeze(Onboarding)
