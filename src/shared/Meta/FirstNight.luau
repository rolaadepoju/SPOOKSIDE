--!strict
-- FIRST NIGHT, the founder identity reward. Earned, never sold: a player who reaches Level 2 at
-- any time before `launchAt` + 60 days owns it for good (pre-launch private testers count). It is
-- a title and badge on the profile; it pays no Coins and confers no power. There is no purchase,
-- crate, promo or code path: the only writer is `grantIfEarned`, called by the server from the
-- same two places that pay level milestones (Platform/PostMatch after a settled match and
-- Platform/Handlers/RewardHandlers after a claim that levelled the account).
--
-- Persistence: one profile Entitlements entry under `founder:first_night` (the reward ledger
-- shape, schema-safe, permanent: only `match:` scoped keys are ever compacted). Exactly once: the
-- key is its own idempotency guard. The window is judged at the moment the Level 2 is seen. A
-- profile that reached Level 2 inside the window but is only looked at after it closed still
-- earns it when its Level 2 milestone was paid inside the window (the ledger records when).
--
-- Config: Economy/RetentionRewardConfig FIRST_NIGHT (`launchAt` is the OWNER's public-launch
-- moment).

local Shared = script.Parent.Parent
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local RetentionRewardConfig = require(Shared.Economy.RetentionRewardConfig)

local CONFIG = RetentionRewardConfig.FIRST_NIGHT

export type Status = {
	earned: boolean,
	open: boolean, -- the window is still running: a Level 2 reached now would earn it
	closesAt: number, -- UTC seconds the window ends
	level: number, -- the level that earns it
	title: string,
}

local FirstNight = {}

FirstNight.KEY = CONFIG.key

local DAY = 86400

-- The owner's public-launch moment. The code default is 0 (not set); the server applies the live
-- config value (`firstNight.launchAt`) with configureLaunch. Unset means the window is open.
local launchAt: number = CONFIG.launchAt

-- Sets the public-launch moment (UTC seconds; 0 or nil = not set). Called by the server from live
-- config, and by specs that pin a window.
function FirstNight.configureLaunch(at: number?)
	launchAt = if typeof(at) == "number" and at > 0 then math.floor(at) else 0
end

function FirstNight.launchAt(): number?
	return if launchAt > 0 then launchAt else nil
end

-- The moment the window ends (UTC seconds): launchAt + windowDays; math.huge while the launch
-- moment is not set.
function FirstNight.closesAt(): number
	if launchAt <= 0 then
		return math.huge
	end
	return launchAt + CONFIG.windowDays * DAY
end

-- A Level 2 reached at `now` is inside the window. The window has no start: testers before the
-- public launch count.
function FirstNight.windowOpen(now: number): boolean
	return now < FirstNight.closesAt()
end

function FirstNight.earned(profile: ProfileSchema.Profile): boolean
	return profile.Entitlements[CONFIG.key] ~= nil
end

-- When this profile's earning level was first paid (the account-level milestone entry the ledger
-- keeps), or nil. `milestone:level_<n>` is Meta/Milestones' key for the level ladder.
local function levelReachedAt(profile: ProfileSchema.Profile): number?
	local entry = profile.Entitlements["milestone:level_" .. CONFIG.level]
	return if entry then entry.At else nil
end

-- Grants First Night once when the profile has reached the level inside the window. Returns true
-- only when it was granted by this call. Safe to call after every settlement and claim.
function FirstNight.grantIfEarned(profile: ProfileSchema.Profile, now: number): boolean
	if FirstNight.earned(profile) or profile.Progression.Level < CONFIG.level then
		return false
	end
	local reachedAt = if FirstNight.windowOpen(now) then now else levelReachedAt(profile)
	if reachedAt == nil or not FirstNight.windowOpen(reachedAt) then
		return false
	end
	profile.Entitlements[CONFIG.key] = {
		Source = "milestone",
		At = now,
		Summary = CONFIG.title,
	}
	return true
end

function FirstNight.status(profile: ProfileSchema.Profile, now: number): Status
	return {
		earned = FirstNight.earned(profile),
		open = FirstNight.windowOpen(now),
		closesAt = FirstNight.closesAt(),
		level = CONFIG.level,
		title = CONFIG.title,
	}
end

-- Problems with the config (a misconfigured window must never ship).
function FirstNight.validate(): { string }
	local problems = {}
	if CONFIG.launchAt < 0 or CONFIG.launchAt ~= math.floor(CONFIG.launchAt) then
		table.insert(problems, "FIRST_NIGHT.launchAt must be 0 (not set) or a UTC epoch second")
	end
	if CONFIG.windowDays <= 0 or CONFIG.windowDays ~= math.floor(CONFIG.windowDays) then
		table.insert(problems, "FIRST_NIGHT.windowDays must be a positive whole number")
	end
	if CONFIG.level < 2 then
		table.insert(problems, "FIRST_NIGHT.level must be at least 2")
	end
	if not string.match(CONFIG.key, "^founder:[%w_]+$") or #CONFIG.key > 128 then
		table.insert(problems, "FIRST_NIGHT.key must be founder:<name>")
	end
	return problems
end

return table.freeze(FirstNight)
