--!strict
-- Client-facing result codes for platform requests (party, queue, Customs, rewards, teleports).
-- Every server answer to a client intent is `{ ok, code?, data? }`; `code` is one of these stable
-- strings, which the Figma screen states key off (docs/ux/SCREEN_STATE_CONTRACTS.md). Codes say
-- WHAT went wrong in player terms and never carry internals (access codes, MMR, stack traces).
--
-- Domain modules keep their own reason strings; `fromReason` maps them here in one place.

export type Code = string

export type Result = {
	ok: boolean,
	code: Code?,
	data: any?,
}

local CODES = {
	-- Generic
	"REQUEST_INVALID",
	"RATE_LIMITED",
	"FEATURE_DISABLED",
	"SERVICE_UNAVAILABLE",
	"NOT_AVAILABLE_HERE",
	"PROFILE_NOT_READY",
	"BUSY",
	"MAINTENANCE",
	"MATCH_IN_PROGRESS",
	"GRADUATION_NOT_PENDING",
	"GRADUATION_IN_PROGRESS", -- the Yard: a Level 5 graduate is on their way to the town
	"INTERNAL",
	-- Queue / matchmaking
	"QUEUE_NOT_ELIGIBLE",
	"QUEUE_ALREADY_JOINED",
	"QUEUE_NOT_JOINED",
	"QUEUE_PARTY_NOT_ALLOWED",
	"QUEUE_PARTY_TOO_LARGE",
	"QUEUE_MODE_UNAVAILABLE",
	"MATCH_FULL",
	"MATCH_ENDING",
	"MATCH_NOT_JOINABLE",
	"MATCH_UNAVAILABLE",
	"MATCH_DECLINED", -- that Match server could not run its match; PLAY again finds another
	"CASUAL_IN_MATCH", -- the Hub's Casual round is live for this player; Return waits for its end
	"WATCH_UNAVAILABLE", -- nothing to watch right now (no live round, nobody in it)
	-- Customs
	"CUSTOM_CODE_INVALID",
	"CUSTOM_NOT_FOUND",
	"CUSTOM_EXPIRED",
	"CUSTOM_CLOSED",
	"CUSTOM_PRIVATE",
	"CUSTOM_FULL",
	"CUSTOM_IN_PROGRESS",
	"CUSTOM_CONFIG_INVALID",
	"CUSTOM_HOST_LIMIT",
	"CUSTOM_NO_SPECTATORS",
	"CUSTOM_NOT_HOST", -- only the lobby's host may change settings or START
	"CUSTOM_STARTED", -- the lobby already started (settings and START are lobby-only)
	"CUSTOM_NEED_PLAYERS", -- START needs more players here
	"CUSTOM_LIMIT_TOO_LOW", -- a player limit below the players already in the lobby
	"CUSTOM_BUSY", -- a settings change is still being applied; try again in a moment
	"CUSTOM_NOT_RESULTS", -- play again is only on a round's results
	-- Party
	"PARTY_NOT_LEADER",
	"PARTY_NOT_MEMBER",
	"PARTY_FULL",
	"PARTY_BUSY",
	"PARTY_INVITE_DUPLICATE",
	"PARTY_INVITE_MISSING",
	"PARTY_INVITE_EXPIRED",
	"PARTY_ALREADY_IN_PARTY",
	"PARTY_SELF",
	"PARTY_TARGET_UNAVAILABLE",
	-- Join Friend (Shared/Platform/FriendJoin)
	"FRIEND_JOIN_LOCKED",
	"FRIEND_NOT_FRIENDS",
	"FRIEND_NOT_IN_HUB",
	"FRIEND_SAME_SERVER",
	"FRIEND_JOIN_BUSY",
	-- Teleport / reconnect
	"TELEPORT_FAILED",
	"TELEPORT_IN_PROGRESS",
	"RECONNECT_EXPIRED",
	"RECONNECT_NOT_FOUND",
	"RECONNECT_DENIED",
	-- Rewards / entitlements
	"REWARD_ALREADY_CLAIMED",
	"REWARD_NOT_ELIGIBLE",
	"REWARD_NOT_READY",
	"REWARD_UNKNOWN",
	"REWARD_VERIFYING",
	"PREMIUM_REQUIRED",
	"GROUP_NOT_CONFIGURED",
	"GROUP_NOT_MEMBER",
	"PROMO_CODE_INVALID",
	"PROMO_CODE_NOT_ACTIVE",
	"PROMO_CODE_EXPIRED",
	"SEASON_MISMATCH",
	"UNLOCK_NOT_ELIGIBLE",
	"INSUFFICIENT_COINS",
	"ALREADY_OWNED",
	"COSMETIC_NOT_OWNED",
	"COSMETIC_INVALID",
	"COSMETIC_NOT_EQUIPPED", -- an emote that is owned but not in one of the monster's emote slots
	"MONSTER_NOT_OWNED", -- a loadout names a monster the player has not unlocked
	"ROSTER_NO_CHOICE", -- roster.choose with no unlock choice open (or a monster not on offer)
	-- Launch store (Meta/LaunchStore, docs/architecture/LAUNCH_STORE.md)
	"NOT_FOR_SALE",
	"LEVEL_LOCKED",
	"MASTERY_NOT_EARNED",
	"RANDOM_ITEMS_RESTRICTED", -- paid random items are off for this player: buy items directly
	"CRATE_NOTHING_TO_ROLL", -- every crate item is already owned; nothing is charged
	"CRATE_ODDS_CHANGED", -- the odds shown are stale; nothing is charged, the odds are re-shown
	"CRATE_UNAVAILABLE", -- a Monster Trunk below its minimum pool for that monster; nothing is charged
	-- Game Passes (Catalog/GamePassCatalog): a convenience slot beyond the player's limit
	"PASS_REQUIRED", -- needs the pass that unlocks it (Wardrobe+, Emote Wheel+, Showcase+)
	"PRESET_EMPTY", -- applying a preset slot nothing was saved in
	"SHOWCASE_INVALID", -- a showcase entry that is unknown, not owned or not mastered
	-- Moderation
	"REPORT_INVALID",
	-- Player feedback (Platform/FeedbackPolicy)
	"FEEDBACK_INVALID",
	"FEEDBACK_EMPTY",
	"FEEDBACK_TOO_LONG",
	"FEEDBACK_COOLDOWN",
	"FEEDBACK_LIMIT",
	"FEEDBACK_UNAVAILABLE",
}

local set: { [string]: boolean } = {}
for _, code in CODES do
	set[code] = true
end

-- Domain reason → client code. Keyed by domain so equal reason strings in two domains can map
-- differently. Unknown reasons fall back to the domain default, never to the raw reason.
local MAP: { [string]: { [string]: Code } } = {
	casual = {
		full = "MATCH_FULL",
		noRoomForParty = "MATCH_FULL",
		ending = "MATCH_ENDING",
		joinCutoff = "MATCH_ENDING",
		notJoinable = "MATCH_NOT_JOINABLE",
		stale = "MATCH_NOT_JOINABLE",
		notCasual = "MATCH_NOT_JOINABLE",
		contentDisabled = "MATCH_UNAVAILABLE",
		modeMismatch = "MATCH_NOT_JOINABLE",
		noPlayableMap = "MATCH_UNAVAILABLE",
		modeUnavailable = "QUEUE_MODE_UNAVAILABLE",
	},
	ranked = {
		ineligible = "QUEUE_NOT_ELIGIBLE",
		alreadyQueued = "QUEUE_ALREADY_JOINED",
		partyNotAllowed = "QUEUE_PARTY_NOT_ALLOWED",
		partyTooLarge = "QUEUE_PARTY_TOO_LARGE",
		modeNotRanked = "QUEUE_MODE_UNAVAILABLE",
		badRequest = "REQUEST_INVALID",
		notQueued = "QUEUE_NOT_JOINED",
	},
	custom = {
		invalidCode = "CUSTOM_CODE_INVALID",
		notFound = "CUSTOM_NOT_FOUND",
		expired = "CUSTOM_EXPIRED",
		closed = "CUSTOM_CLOSED",
		friendsOnly = "CUSTOM_PRIVATE",
		full = "CUSTOM_FULL",
		inProgress = "CUSTOM_IN_PROGRESS",
		invalidConfig = "CUSTOM_CONFIG_INVALID",
		hostLimit = "CUSTOM_HOST_LIMIT",
		codeTaken = "BUSY",
		spectatorsDisabled = "CUSTOM_NO_SPECTATORS",
		notHost = "CUSTOM_NOT_HOST",
		notLobby = "CUSTOM_STARTED",
		needPlayers = "CUSTOM_NEED_PLAYERS",
		belowPresent = "CUSTOM_LIMIT_TOO_LOW",
		invalidSettings = "REQUEST_INVALID",
		busy = "CUSTOM_BUSY",
		notResults = "CUSTOM_NOT_RESULTS",
	},
	party = {
		partiesDisabled = "FEATURE_DISABLED",
		self = "PARTY_SELF",
		notLeader = "PARTY_NOT_LEADER",
		notMember = "PARTY_NOT_MEMBER",
		alreadyMember = "PARTY_ALREADY_IN_PARTY",
		alreadyInParty = "PARTY_ALREADY_IN_PARTY",
		duplicateInvite = "PARTY_INVITE_DUPLICATE",
		noInvite = "PARTY_INVITE_MISSING",
		inviteExpired = "PARTY_INVITE_EXPIRED",
		partyFull = "PARTY_FULL",
		partyBusy = "PARTY_BUSY",
		noParty = "PARTY_NOT_MEMBER",
		partyNotAllowed = "QUEUE_PARTY_NOT_ALLOWED",
		partyTooLarge = "QUEUE_PARTY_TOO_LARGE",
		noRoom = "MATCH_FULL",
		modeNotRanked = "QUEUE_MODE_UNAVAILABLE",
		unknownMode = "QUEUE_MODE_UNAVAILABLE",
	},
	reconnect = {
		noSession = "RECONNECT_NOT_FOUND",
		notSlotOwner = "RECONNECT_DENIED",
		alreadyConnected = "RECONNECT_DENIED",
		windowExpired = "RECONNECT_EXPIRED",
		abandoned = "RECONNECT_EXPIRED",
		matchClosed = "RECONNECT_EXPIRED",
		rejoinDisabled = "RECONNECT_DENIED",
	},
	reward = {
		disabled = "FEATURE_DISABLED",
		alreadyClaimed = "REWARD_ALREADY_CLAIMED",
		invalidReward = "INTERNAL",
		unknownMilestone = "REWARD_UNKNOWN",
		unknownReward = "REWARD_UNKNOWN",
		unknownChallenge = "REWARD_UNKNOWN",
		unknownTier = "REWARD_UNKNOWN",
		unknownMonster = "REWARD_UNKNOWN",
		notReached = "REWARD_NOT_READY",
		tierLocked = "REWARD_NOT_READY",
		levelLocked = "REWARD_NOT_READY",
		incomplete = "REWARD_NOT_READY",
		noReward = "REWARD_UNKNOWN",
		notActive = "REWARD_NOT_ELIGIBLE",
		notMember = "REWARD_NOT_ELIGIBLE",
		reverify = "REWARD_VERIFYING",
		groupNotConfigured = "GROUP_NOT_CONFIGURED",
		outsideWindow = "REWARD_NOT_ELIGIBLE",
		eventInactive = "REWARD_NOT_ELIGIBLE",
		levelTooLow = "REWARD_NOT_ELIGIBLE",
		notGroupMember = "GROUP_NOT_MEMBER",
		rankNotReached = "REWARD_NOT_ELIGIBLE",
		invalidCode = "PROMO_CODE_INVALID",
		codeNotActive = "PROMO_CODE_NOT_ACTIVE",
		codeExpired = "PROMO_CODE_EXPIRED",
		premiumRequired = "PREMIUM_REQUIRED",
		wrongSeason = "SEASON_MISMATCH",
		attackNotForMonster = "REWARD_NOT_ELIGIBLE",
	},
}

MAP.unlock = {
	unknownAttack = "UNLOCK_NOT_ELIGIBLE",
	unavailable = "UNLOCK_NOT_ELIGIBLE",
	alreadyOwned = "ALREADY_OWNED",
	notPurchasable = "UNLOCK_NOT_ELIGIBLE",
	masteryTooLow = "UNLOCK_NOT_ELIGIBLE",
	insufficientCoins = "INSUFFICIENT_COINS",
}
MAP.report = {
	self = "REPORT_INVALID",
	badCategory = "REPORT_INVALID",
	notObserved = "REPORT_INVALID",
	duplicate = "REPORT_INVALID",
	dailyCap = "RATE_LIMITED",
}
MAP.roster = {
	unknownMonster = "REQUEST_INVALID",
	noChoicePending = "ROSTER_NO_CHOICE",
	notOffered = "ROSTER_NO_CHOICE",
	alreadyOwned = "ALREADY_OWNED",
}
MAP.store = {
	NOT_FOR_SALE = "NOT_FOR_SALE",
	LEVEL_LOCKED = "LEVEL_LOCKED",
	OWNED = "ALREADY_OWNED",
	INSUFFICIENT_COINS = "INSUFFICIENT_COINS",
	MONSTER_NOT_OWNED = "MONSTER_NOT_OWNED",
	MASTERY_NOT_EARNED = "MASTERY_NOT_EARNED",
	NOT_OWNED = "COSMETIC_NOT_OWNED",
	ALREADY_CLAIMED = "REWARD_ALREADY_CLAIMED",
	UNKNOWN_SLOT = "COSMETIC_INVALID",
	UNKNOWN_ITEM = "COSMETIC_INVALID",
	WRONG_SLOT = "COSMETIC_INVALID",
	SLOT_LOCKED = "PASS_REQUIRED",
	REQUEST_REUSED = "REQUEST_INVALID",
	INVALID = "REQUEST_INVALID",
	RANDOM_ITEMS_RESTRICTED = "RANDOM_ITEMS_RESTRICTED",
	NOTHING_TO_ROLL = "CRATE_NOTHING_TO_ROLL",
	ODDS_CHANGED = "CRATE_ODDS_CHANGED",
	CRATE_UNAVAILABLE = "CRATE_UNAVAILABLE",
}
MAP.emote = {
	UNKNOWN_ITEM = "COSMETIC_INVALID",
	NOT_EMOTE = "COSMETIC_INVALID",
	NO_MONSTER = "COSMETIC_INVALID",
	WRONG_MONSTER = "COSMETIC_INVALID",
	INCOMPATIBLE = "COSMETIC_INVALID",
	MONSTER_NOT_OWNED = "MONSTER_NOT_OWNED",
	NOT_OWNED = "COSMETIC_NOT_OWNED",
	NOT_EQUIPPED = "COSMETIC_NOT_EQUIPPED",
}
MAP.loadout = {
	monsterNotOwned = "MONSTER_NOT_OWNED",
}
MAP.preset = {
	INVALID = "REQUEST_INVALID",
	SLOT_LOCKED = "PASS_REQUIRED",
	NO_MONSTER = "MONSTER_NOT_OWNED",
	EMPTY = "PRESET_EMPTY",
}
MAP.showcase = {
	INVALID = "REQUEST_INVALID",
	TOO_MANY = "PASS_REQUIRED",
	DUPLICATE = "SHOWCASE_INVALID",
	NOT_OWNED = "SHOWCASE_INVALID",
	NOT_MASTERED = "SHOWCASE_INVALID",
	UNKNOWN = "SHOWCASE_INVALID",
}
MAP.locker = {
	unknownSlot = "COSMETIC_INVALID",
	unknownCosmetic = "COSMETIC_INVALID",
	wrongSlot = "COSMETIC_INVALID",
	incompatible = "COSMETIC_INVALID",
	unavailable = "COSMETIC_INVALID",
	notOwned = "COSMETIC_NOT_OWNED",
}

local DEFAULTS: { [string]: Code } = {
	casual = "MATCH_NOT_JOINABLE",
	ranked = "QUEUE_NOT_ELIGIBLE",
	custom = "CUSTOM_NOT_FOUND",
	party = "PARTY_NOT_MEMBER",
	reconnect = "RECONNECT_DENIED",
	reward = "REWARD_NOT_ELIGIBLE",
	unlock = "UNLOCK_NOT_ELIGIBLE",
	locker = "COSMETIC_INVALID",
	report = "REPORT_INVALID",
	roster = "ROSTER_NO_CHOICE",
	loadout = "REQUEST_INVALID",
	store = "REQUEST_INVALID",
	emote = "COSMETIC_INVALID",
	preset = "REQUEST_INVALID",
	showcase = "REQUEST_INVALID",
}

local ErrorCodes = {}

ErrorCodes.CODES = table.freeze(CODES)

function ErrorCodes.isCode(value: unknown): boolean
	return typeof(value) == "string" and set[value] == true
end

function ErrorCodes.fromReason(domain: string, reason: string?): Code
	local byDomain = MAP[domain]
	local code = byDomain and reason and byDomain[reason]
	return code or DEFAULTS[domain] or "INTERNAL"
end

function ErrorCodes.ok(data: any?): Result
	return { ok = true, data = data }
end

function ErrorCodes.fail(code: Code): Result
	assert(set[code], "unknown error code " .. tostring(code))
	return { ok = false, code = code }
end

function ErrorCodes.failReason(domain: string, reason: string?): Result
	return ErrorCodes.fail(ErrorCodes.fromReason(domain, reason))
end

-- Every mapped code must exist (checked by the specs).
function ErrorCodes.mappedCodes(): { Code }
	local list = {}
	for _, byDomain in MAP do
		for _, code in byDomain do
			table.insert(list, code)
		end
	end
	for _, code in DEFAULTS do
		table.insert(list, code)
	end
	return list
end

return table.freeze(ErrorCodes)
