--!strict
-- Pure mapping from an internal, already validated analytics event (AnalyticsEvents) to zero or
-- one Roblox AnalyticsService call descriptor. Engine-free so it is headless-testable; the server
-- (Server/Analytics/AnalyticsService) turns a descriptor into the engine call.
--
-- Descriptors never carry personal data in their fields: `userId` is only used to find the Player
-- the engine call needs (the Player argument is what associates the event with a user). Fields are
-- low-cardinality catalog ids and enums. CustomField03 is reserved for the environment dimension
-- (dev vs production) that the server adds, so an event carries at most two fields of its own.
--
-- VERIFIED LIMITS, Roblox Creator docs, checked 2026-10-19:
--   https://create.roblox.com/docs/production/analytics/event-types  (limits table)
--   https://create.roblox.com/docs/production/analytics/custom-fields
--   https://create.roblox.com/docs/production/analytics/economy-events
--   https://create.roblox.com/docs/reference/engine/classes/AnalyticsService
-- The docs do NOT state a maximum length for event, field or SKU names; MAX_NAME_LENGTH and
-- MAX_FIELD_LENGTH are this project's own conservative caps, not Roblox numbers.

export type Fields = { string }

export type Descriptor =
	{ kind: "custom", userId: number, eventName: string, value: number, fields: Fields }
	| {
		kind: "economy",
		userId: number,
		flow: "Source" | "Sink",
		currency: string,
		amount: number,
		endingBalance: number,
		transactionType: string,
		itemSku: string,
		fields: Fields,
	}
	| { kind: "onboarding", userId: number, step: number, stepName: string, fields: Fields }
	| {
		kind: "funnel",
		userId: number,
		funnelName: string,
		funnelSessionId: string,
		step: number,
		stepName: string,
		fields: Fields,
	}

local RobloxAnalyticsMap = {}

-- Roblox limits (documented).
RobloxAnalyticsMap.MAX_CUSTOM_FIELDS = 3 -- per event; Enum.AnalyticsCustomFieldKeys.CustomField01..03
RobloxAnalyticsMap.MAX_CUSTOM_EVENT_NAMES = 100 -- unique custom event names per game
RobloxAnalyticsMap.MAX_ECONOMY_CURRENCIES = 10
RobloxAnalyticsMap.MAX_ECONOMY_TRANSACTION_TYPES = 20 -- beyond this, grouped as "Other"
RobloxAnalyticsMap.MAX_ECONOMY_SKUS = 100 -- beyond this, grouped as "Other"
RobloxAnalyticsMap.MAX_FUNNELS = 10
RobloxAnalyticsMap.MAX_FUNNEL_STEPS = 100
RobloxAnalyticsMap.MAX_FIELD_VALUE_COMBINATIONS = 8000 -- across all custom fields, then "Other"
RobloxAnalyticsMap.RATE_BASE_PER_MINUTE = 120 -- global limit: 120 + 20 x CCU requests per minute
RobloxAnalyticsMap.RATE_PER_CCU_PER_MINUTE = 20
-- Project caps (not documented by Roblox).
RobloxAnalyticsMap.MAX_NAME_LENGTH = 40
RobloxAnalyticsMap.MAX_FIELD_LENGTH = 40
RobloxAnalyticsMap.MAX_FIELDS_OWN = 2 -- CustomField03 is the environment dimension

RobloxAnalyticsMap.CURRENCY = "Coins"

-- LogCustomEvent allowlist. `fields` names payload keys (at most MAX_FIELDS_OWN) and `value` an
-- optional numeric payload key (default value 1).
local CUSTOM: { [string]: { fields: { string }?, value: string? } } = {
	tutorial_started = { fields = { "platform" } },
	tutorial_step = { fields = { "step" } }, -- legacy step ids; First Knock stages are onboarding
	beginner_graduated = { fields = { "level" } },
	badge_awarded = { fields = { "badge" } },
	session_exit = { fields = { "place" }, value = "seconds" },
	queue_joined = { fields = { "queue" } },
	queue_matched = { fields = { "queue" }, value = "waitSeconds" },
	queue_left = { fields = { "queue", "reason" }, value = "waitSeconds" },
	match_joined = { fields = { "matchType", "mode" } },
	match_abandoned = { fields = { "matchType", "phase" } },
	friend_join = {},
	store_visit = { fields = { "kind" } },
	store_preview = { fields = { "kind" } },
	pass_view = { fields = { "kind" } },
	promo_open = { fields = { "kind" } },
	promo_attempt = { fields = { "kind" } },
	promo_success = { fields = { "kind" } },
	promo_invalid = { fields = { "kind" } },
	promo_already_redeemed = { fields = { "kind" } },
	promo_not_active = { fields = { "kind" } },
	promo_expired = { fields = { "kind" } },
	promo_failed = { fields = { "kind" } },
	crate_view = { fields = { "kind" } },
	crate_pick = { fields = { "kind" } },
	gamepass_view = { fields = { "kind" } },
	gamepass_prompt = { fields = { "kind" } },
	gamepass_owned = { fields = { "kind" } },
	player_match_result = { fields = { "monster", "participation" } },
	match_rewards = { fields = { "matchType", "participation" }, value = "xp" },
	reconnect_attempt = { fields = { "matchType" } },
	reconnect_result = { fields = { "success", "reason" } },
	loadout_saved = { fields = { "monster", "attack" } },
	loadout_locked = { fields = { "monster", "attack" } },
	monster_unlocked = { fields = { "monster", "source" } },
	roster_completed = {},
	store_mastery_claimed = { fields = { "monster" } },
	ranked_rating_change = { fields = { "rank" } },
	rank_changed = { fields = { "newRank" } },
	reward_claimed = { fields = { "source" } },
	reward_denied = { fields = { "source", "reason" } },
	challenge_completed = { fields = { "period", "challengeId" } },
	battle_pass_progress = { fields = { "seasonId" }, value = "tier" },
	hub_entered = { fields = { "graduation", "platform" } },
	hub_play_pressed = { fields = { "outcome", "ok" } },
	teleport_failed = { fields = { "purpose" } },
	purchase_granted = { fields = { "productKind" } },
	custom_created = { fields = { "mode", "map" } },
	custom_rematch = { fields = { "mode", "map" }, value = "round" },
	level_up = { value = "toLevel" },
	mastery_level_up = { fields = { "monster" }, value = "toLevel" },
	attack_unlocked = { fields = { "monster", "attackId" } },
	client_performance = { fields = { "platform", "qualityTier" }, value = "fps" },
}

-- Economy Source: reward source -> Enum.AnalyticsEconomyTransactionType name.
local EARNED_TRANSACTION: { [string]: string } = {
	match = "Gameplay",
	challenge = "Gameplay",
	mastery = "Gameplay",
	unlock = "Gameplay",
	milestone = "Gameplay",
	battlePass = "Gameplay",
	rankedSeason = "Gameplay",
	group = "Gameplay",
	premium = "Gameplay",
	code = "Gameplay",
	creator = "Gameplay",
	event = "Gameplay",
	anniversary = "Gameplay",
	dailyReward = "TimedReward",
	playtime = "TimedReward",
	tutorial = "Onboarding",
	purchase = "IAP",
	shop = "Shop",
}

-- First Knock tutorial stages in order (Tutorial/FirstKnockFlow). Onboarding step = index; the
-- completion event is the step after the last stage.
local ONBOARDING_STAGES = {
	"ARRIVAL",
	"KNOCK",
	"DASH",
	"GRAB",
	"THROW_QUICK",
	"THROW_HEAVY",
	"LIT_FUSE",
	"MONSTER_CHOICE",
	"MONSTER_ATTACK",
	"FINAL_TEST",
	"REWARD",
	"GATE_OPEN",
	"COMPLETE",
}
local ONBOARDING_STEP: { [string]: number } = {}
for index, stage in ONBOARDING_STAGES do
	ONBOARDING_STEP[stage] = index
end
RobloxAnalyticsMap.ONBOARDING_COMPLETE_STEP = #ONBOARDING_STAGES + 1

-- Events that are deliberately NOT delivered as custom events or handled specially, with the
-- reason. The spec requires every declared event to be classified.
local UNMAPPED: { [string]: string } = {
	match_started = "match-level event with no player to associate; per-player events cover it",
	match_completed = "match-level event with no player to associate; per-player events cover it",
	teleport_started = "server-level event with no player to associate",
	match_settlement_routed = "operational relay health with free-text detail; kept in server logs",
}
RobloxAnalyticsMap.UNMAPPED = table.freeze(UNMAPPED)

-- Events delivered through a non-custom route.
RobloxAnalyticsMap.SPECIAL = table.freeze({
	tutorial_complete = "onboarding",
	economy_earned = "economy",
	economy_spent = "economy",
	store_purchase = "economy",
})

-- Keeps only characters that are safe and bounded in an analytics label.
local function clean(value: any, limit: number): string
	local text = if typeof(value) == "boolean"
		then (if value then "yes" else "no")
		else tostring(value)
	text = string.gsub(text, "[^%w_%-%.:]", "_")
	if #text == 0 then
		return "none"
	end
	return string.sub(text, 1, limit)
end

local function finite(value: any): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return value
end

local function userIdOf(payload: { [string]: any }): number?
	local userId = payload.userId
	if typeof(userId) == "number" and userId > 0 then
		return userId
	end
	return nil
end

local function customFields(spec: { string }?, payload: { [string]: any }): Fields
	local out: Fields = {}
	local list: { string } = spec or {}
	for index, key in list do
		if index > RobloxAnalyticsMap.MAX_FIELDS_OWN then
			break
		end
		local value = payload[key]
		out[index] =
			clean(if value == nil then "none" else value, RobloxAnalyticsMap.MAX_FIELD_LENGTH)
	end
	return out
end

-- The wallet balance after the transaction when the emitter supplies it (optional `balance`).
local function ending(payload: { [string]: any }): number
	local balance = payload.balance
	if typeof(balance) == "number" and balance >= 0 then
		return math.floor(balance)
	end
	return 0 -- unknown; see docs/testing/ANALYTICS_DELIVERY.md
end

-- Returns a descriptor, or nil plus a reason ("unmapped", "no_player", "no_coins", ...).
function RobloxAnalyticsMap.map(name: string, payload: { [string]: any }): (Descriptor?, string?)
	local userId = userIdOf(payload)
	if name == "tutorial_step" and typeof(payload.step) == "string" then
		local stage = string.match(payload.step, "^firstKnock:(.+)$")
		if stage then
			local step = ONBOARDING_STEP[stage]
			if not userId then
				return nil, "no_player"
			end
			if not step then
				return nil, "unknown_stage"
			end
			return {
				kind = "onboarding",
				userId = userId,
				step = step,
				stepName = clean(stage, RobloxAnalyticsMap.MAX_NAME_LENGTH),
				fields = {},
			},
				nil
		end
	end
	if name == "tutorial_complete" then
		if not userId then
			return nil, "no_player"
		end
		return {
			kind = "onboarding",
			userId = userId,
			step = RobloxAnalyticsMap.ONBOARDING_COMPLETE_STEP,
			stepName = "TUTORIAL_COMPLETE",
			fields = {},
		},
			nil
	end
	if name == "economy_earned" or name == "economy_spent" or name == "store_purchase" then
		if not userId then
			return nil, "no_player"
		end
		local coins = math.floor(finite(payload.coins))
		if coins <= 0 then
			return nil, "no_coins"
		end
		if name == "economy_earned" then
			local source = payload.source
			local transaction = if typeof(source) == "string"
				then EARNED_TRANSACTION[source]
				else nil
			if not transaction then
				return nil, "unknown_source"
			end
			return {
				kind = "economy",
				userId = userId,
				flow = "Source",
				currency = RobloxAnalyticsMap.CURRENCY,
				amount = coins,
				endingBalance = ending(payload),
				transactionType = transaction,
				itemSku = clean(source, RobloxAnalyticsMap.MAX_NAME_LENGTH),
				fields = {},
			},
				nil
		end
		local sku = if name == "store_purchase"
			then clean(tostring(payload.kind) .. ":" .. tostring(payload.id), 40)
			else clean(tostring(payload.sink) .. ":" .. tostring(payload.itemId), 40)
		return {
			kind = "economy",
			userId = userId,
			flow = "Sink",
			currency = RobloxAnalyticsMap.CURRENCY,
			amount = coins,
			endingBalance = ending(payload),
			transactionType = "Shop",
			itemSku = sku,
			fields = {},
		},
			nil
	end
	local spec = CUSTOM[name]
	if not spec then
		return nil, "unmapped"
	end
	if not userId then
		return nil, "no_player"
	end
	local value = 1
	if spec.value then
		value = math.floor(finite(payload[spec.value]))
	end
	return {
		kind = "custom",
		userId = userId,
		eventName = name,
		value = value,
		fields = customFields(spec.fields, payload),
	},
		nil
end

function RobloxAnalyticsMap.customEventNames(): { string }
	local out = {}
	for name in CUSTOM do
		table.insert(out, name)
	end
	table.sort(out)
	return out
end

function RobloxAnalyticsMap.isCustom(name: string): boolean
	return CUSTOM[name] ~= nil
end

-- All economy transaction types and SKU prefixes this map can produce (for the cardinality spec).
function RobloxAnalyticsMap.transactionTypes(): { string }
	local seen: { [string]: boolean } = { Shop = true }
	for _, transaction in EARNED_TRANSACTION do
		seen[transaction] = true
	end
	local out = {}
	for transaction in seen do
		table.insert(out, transaction)
	end
	table.sort(out)
	return out
end

return table.freeze(RobloxAnalyticsMap)
