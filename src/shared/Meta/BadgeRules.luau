--!strict
-- Which Roblox badges a profile has EARNED (Catalog/BadgeCatalog, docs/architecture/BADGES.md).
-- Pure and engine-free: the server's Platform/BadgeAwarder asks it after a settlement, a
-- graduation, a purchase or a Hub arrival, then awards the keys it names through BadgeService.
--
-- Two kinds of rule:
--   * STATE rules read the profile alone (graduated, Account Level, a completed Mastery track,
--     owning all ten monsters), so a missed moment is caught at the next check;
--   * EVENT rules need the moment (a Hub arrival, a settled round). `settlementEvent` builds that
--     event from the frozen MatchResult only for an OFFICIAL, finished, actively played public
--     round: Custom, solo practice and abandoned or passive players produce no event, so a match
--     badge can never come from them.
--
-- The profile keeps `Store.Badges[key]`: absent = not earned, 0 = EARNED, award not yet confirmed
-- (retried at every check, also when the badge id is not configured yet), > 0 = confirmed awarded
-- (server time). Earning is idempotent: `markEarned` never overwrites, `confirm` only upgrades.

local Shared = script.Parent.Parent
local BadgeCatalog = require(Shared.Catalog.BadgeCatalog)
local Eligibility = require(Shared.Match.Eligibility)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local MatchResult = require(Shared.Match.MatchResult)
local MonsterMastery = require(script.Parent.MonsterMastery)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RewardRules = require(Shared.Match.RewardRules)

-- The moment a check runs for. Every field is set by the server from authoritative data.
export type Event = {
	hubArrival: boolean?, -- the profile is on a Hub server now
	keepRound: boolean?, -- played a finished official Keep the Pumpkin round
	won: boolean?, -- won an official public round (Keep first place / the winning Capture team)
	captured: boolean?, -- a credited capture in an official Capture the Pumpkin round
}

local KEEP = "keep_the_pumpkin"
local CAPTURE = "capture_the_pumpkin"

local BadgeRules = {}

-- The profile's earned/confirmed map (created on demand for a profile object that predates it).
local function ledger(profile: ProfileSchema.Profile): { [string]: number }
	local store = profile.Store
	if not store.Badges then
		store.Badges = {}
	end
	return store.Badges
end

-- True once the badge was earned (confirmed or pending).
function BadgeRules.isEarned(profile: ProfileSchema.Profile, key: string): boolean
	return ledger(profile)[key] ~= nil
end

-- True once the award was confirmed.
function BadgeRules.isConfirmed(profile: ProfileSchema.Profile, key: string): boolean
	local at = ledger(profile)[key]
	return at ~= nil and at > 0
end

-- Earned but not yet confirmed: the keys the awarder must (re)try, in catalog order.
function BadgeRules.pending(profile: ProfileSchema.Profile): { string }
	local keys = {}
	local book = ledger(profile)
	for _, badge in BadgeCatalog.LIST do
		if book[badge.key] == 0 then
			table.insert(keys, badge.key)
		end
	end
	return keys
end

-- Records `key` as earned (pending). Idempotent: returns false when it was already recorded.
function BadgeRules.markEarned(profile: ProfileSchema.Profile, key: string): boolean
	if BadgeCatalog.get(key) == nil then
		return false
	end
	local book = ledger(profile)
	if book[key] ~= nil then
		return false
	end
	book[key] = 0
	return true
end

-- Records the confirmed award at server time `now` (> 0). Idempotent; never downgrades.
function BadgeRules.confirm(profile: ProfileSchema.Profile, key: string, now: number): boolean
	if BadgeCatalog.get(key) == nil then
		return false
	end
	local book = ledger(profile)
	local at = book[key]
	if at ~= nil and at > 0 then
		return false
	end
	book[key] = math.max(now, 1)
	return true
end

local function masteredAny(profile: ProfileSchema.Profile): boolean
	for monsterId, track in profile.MonsterMastery do
		if MonsterMastery.hasTrack(monsterId) and track.Level >= MonsterMastery.MAX_LEVEL then
			return true
		end
	end
	return false
end

local function ownsAllTen(profile: ProfileSchema.Profile): boolean
	local ids = LaunchCatalog.monsterIds()
	if #ids == 0 then
		return false
	end
	for _, id in ids do
		if profile.Inventory.Monsters[id] ~= true then
			return false
		end
	end
	return true
end

-- The first-Hub-arrival rule: the player has been through the tutorial (or skipped it), so this
-- is the town after The First Knock / THE YARD.
local function pastTutorial(profile: ProfileSchema.Profile): boolean
	return profile.Onboarding.TutorialVersionCompleted > 0 or profile.Tutorial.Completed
end

-- Whether `key`'s rule holds for the profile at `event` (ignores what is already recorded).
function BadgeRules.holds(profile: ProfileSchema.Profile, key: string, event: Event?): boolean
	local at: Event = event or {}
	if key == "welcome" then
		return at.hubArrival == true and pastTutorial(profile)
	elseif key == "first_keep" then
		return at.keepRound == true
	elseif key == "first_win" then
		return at.won == true
	elseif key == "first_capture" then
		return at.captured == true
	elseif key == "yard_graduate" then
		return profile.Beginner.Graduated
	elseif key == "level_ten" then
		return profile.Progression.Level >= BadgeCatalog.LEVEL_TEN
	elseif key == "first_mastery" then
		return masteredAny(profile)
	elseif key == "all_ten" then
		return ownsAllTen(profile)
	end
	return false
end

-- The badge keys newly earned at `event` (not yet recorded), in catalog order. Read only.
function BadgeRules.earned(profile: ProfileSchema.Profile, event: Event?): { string }
	local keys = {}
	local book = ledger(profile)
	for _, badge in BadgeCatalog.LIST do
		if book[badge.key] == nil and BadgeRules.holds(profile, badge.key, event) then
			table.insert(keys, badge.key)
		end
	end
	return keys
end

-- The match event for one settled player, or nil when nothing here can earn a match badge:
-- not an official public round (Custom), not a finished and actively played entry, or an
-- uncontested practice round. `grants` is the settlement's Match/Eligibility answer.
function BadgeRules.settlementEvent(
	result: MatchResult.Result,
	userId: number,
	grants: Eligibility.Grants
): Event?
	if not RewardRules.isOfficial(result.matchType) or grants.practice then
		return nil
	end
	local entry = MatchResult.entryFor(result, userId)
	if not entry or not entry.finished or entry.participation ~= "active" then
		return nil
	end
	local event: Event = {}
	if result.mode == KEEP then
		event.keepRound = true
		event.won = entry.placement == 1
	elseif result.mode == CAPTURE then
		local outcome = result.teamOutcome
		event.won = outcome ~= nil
			and outcome.kind == "win"
			and outcome.team ~= nil
			and outcome.team == entry.team
		event.captured = (entry.modeStats.captures or 0) > 0
	end
	return event
end

BadgeRules.KEEP_MODE = KEEP
BadgeRules.CAPTURE_MODE = CAPTURE

return table.freeze(BadgeRules)
