--!strict
-- Analytics event contracts (PRODUCT_BLUEPRINT.md §15). Gameplay and services emit events by
-- name with a typed payload; this registry is the single list of what exists and what each event
-- carries, so dashboards never depend on ad-hoc strings. Events are emitted by the server from
-- authoritative data only. No personal data beyond the Roblox UserId.

export type FieldType = "number" | "string" | "boolean"

export type Contract = {
	fields: { [string]: FieldType }, -- required fields
	optional: { [string]: FieldType }?,
}

-- (Literal field types are checked by the specs; the table is cast once here.)
local EVENTS: { [string]: Contract } = {
	tutorial_step = { fields = { userId = "number", step = "string" } },
	tutorial_complete = { fields = { userId = "number", seconds = "number" } },
	-- A Roblox badge confirmed awarded (Platform/BadgeAwarder): the catalog key only, once each.
	badge_awarded = { fields = { userId = "number", badge = "string" } },
	beginner_graduated = { fields = { userId = "number", level = "number", matches = "number" } },
	session_exit = { fields = { userId = "number", place = "string", seconds = "number" } },
	queue_joined = { fields = { userId = "number", queue = "string" } },
	queue_matched = { fields = { userId = "number", queue = "string", waitSeconds = "number" } },
	match_started = {
		fields = {
			matchId = "string",
			matchType = "string",
			mode = "string",
			map = "string",
			players = "number",
		},
	},
	match_completed = {
		fields = {
			matchId = "string",
			matchType = "string",
			mode = "string",
			map = "string",
			players = "number",
			seconds = "number",
			completion = "string",
		},
	},
	player_match_result = {
		fields = {
			matchId = "string",
			userId = "number",
			monster = "string",
			attack = "string",
			placement = "number",
			score = "number",
			possession = "number",
			participation = "string",
		},
		optional = { ratingDelta = "number", platform = "string" },
	},
	loadout_saved = { fields = { userId = "number", monster = "string", attack = "string" } },
	-- A launch monster unlocked (Meta/MonsterRoster): source "starter", "level2"…"level5", once each.
	monster_unlocked = {
		fields = { userId = "number", monster = "string", source = "string", level = "number" },
	},
	-- The unlock that left no launch monster locked (AllMonstersOwned). Once per account in
	-- practice: an unlock never repeats and nothing removes a level-unlocked monster.
	roster_completed = { fields = { userId = "number", level = "number", monsters = "number" } },
	-- Launch store (Platform/Handlers/StoreHandlers): a Coin purchase or crate opening, once per grant.
	store_purchase = {
		fields = { userId = "number", kind = "string", id = "string", coins = "number" },
		optional = { balance = "number" }, -- Coins after the spend (Roblox economy endingBalance)
	},
	store_mastery_claimed = {
		fields = { userId = "number", monster = "string", candle = "number", items = "number" },
	},
	loadout_locked = {
		fields = { matchId = "string", userId = "number", monster = "string", attack = "string" },
	},
	-- One rated Ranked result applied to a profile (Ranked/RankedMath): the hidden rating delta and
	-- the visible rank after it ("Unranked" during placements).
	ranked_rating_change = {
		fields = {
			userId = "number",
			seasonId = "string",
			ratingDelta = "number",
			rank = "string",
			placements = "number",
		},
	},
	reward_claimed = { fields = { userId = "number", key = "string", source = "string" } },
	battle_pass_progress = { fields = { userId = "number", seasonId = "string", tier = "number" } },
	-- Platform and meta lanes (docs/architecture/PLATFORM_AND_META_SERVICES.md §Analytics).
	-- `platform` is a device category ("pc" | "mobile" | "tablet" | "console"); it is reported by
	-- the client and used for breakdowns only, never for a gameplay or reward decision.
	tutorial_started = { fields = { userId = "number" }, optional = { platform = "string" } },
	queue_left = {
		fields = { userId = "number", queue = "string", waitSeconds = "number", reason = "string" },
	},
	match_joined = {
		fields = {
			matchId = "string",
			userId = "number",
			matchType = "string",
			joinInProgress = "boolean",
		},
		optional = { partySize = "number", platform = "string", mode = "string" },
	},
	-- Client UX reports (Handlers/UxReportHandlers): allowlisted, low-cardinality `kind`.
	store_visit = { fields = { userId = "number", kind = "string" } },
	store_preview = { fields = { userId = "number", kind = "string" } },
	pass_view = { fields = { userId = "number", kind = "string" } },
	-- Promo codes (Handlers/RewardHandlers reward.promo; the Codes panel's open is a UX report).
	-- `kind` is a controlled code id (Platform/PromoCampaigns.ANALYTICS_IDS) or "unknown"; the
	-- typed text is never recorded.
	promo_open = { fields = { userId = "number", kind = "string" } },
	promo_attempt = { fields = { userId = "number", kind = "string" } },
	promo_success = { fields = { userId = "number", kind = "string" } },
	promo_invalid = { fields = { userId = "number", kind = "string" } },
	promo_already_redeemed = { fields = { userId = "number", kind = "string" } },
	promo_not_active = { fields = { userId = "number", kind = "string" } },
	promo_expired = { fields = { userId = "number", kind = "string" } },
	promo_failed = { fields = { userId = "number", kind = "string" } },
	-- Game Passes (Catalog/GamePassCatalog; the Battle Pass is `pass_view`). `kind` is the pass
	-- id only (night_patron, wardrobe_plus, emote_wheel_plus, showcase_plus): low cardinality.
	-- view / prompt are client UX reports (Handlers/UxReportHandlers allowlist); owned is the
	-- server's own fact, once per player and pass per server session (Platform/GamePassService).
	crate_view = { fields = { userId = "number", kind = "string" } },
	crate_pick = { fields = { userId = "number", kind = "string" } },
	gamepass_view = { fields = { userId = "number", kind = "string" } },
	gamepass_prompt = { fields = { userId = "number", kind = "string" } },
	gamepass_owned = { fields = { userId = "number", kind = "string" } },
	-- Join Friend (Platform/Handlers/SocialHandlers): a teleport to a friend's Hub started.
	friend_join = { fields = { userId = "number" } },
	match_abandoned = {
		fields = { matchId = "string", userId = "number", matchType = "string", phase = "string" },
	},
	-- Where one player's settlement went (Match/PlayerSettlement): local | relayed | pending |
	-- skipped | failed. Relay health for persistence monitoring.
	match_settlement_routed = {
		fields = { matchId = "string", userId = "number", route = "string", detail = "string" },
	},
	reconnect_attempt = { fields = { matchId = "string", userId = "number", matchType = "string" } },
	reconnect_result = {
		fields = { matchId = "string", userId = "number", success = "boolean" },
		optional = { reason = "string" },
	},
	rank_changed = {
		fields = { userId = "number", seasonId = "string", oldRank = "string", newRank = "string" },
	},
	challenge_completed = {
		fields = { userId = "number", challengeId = "string", period = "string" },
	},
	hub_entered = {
		fields = { userId = "number", graduation = "boolean" },
		optional = { platform = "string" },
	},
	-- The Hub's PLAY (casual.join on a Hub server) and what it decided: the Casual state it left
	-- the player in ("loadout" | "queued" | "playing" | …) or the refusal code. Same server.
	hub_play_pressed = {
		fields = { userId = "number", ok = "boolean", outcome = "string" },
		optional = { reason = "string" },
	},
	teleport_started = { fields = { purpose = "string", players = "number" } },
	teleport_failed = { fields = { userId = "number", purpose = "string", attempts = "number" } },
	purchase_granted = { fields = { userId = "number", productKind = "string" } },
	custom_created = {
		fields = { userId = "number", mode = "string", map = "string", maxPlayers = "number" },
	},
	-- A Custom session plays on from its results (custom.rematch): the host reopening the lobby,
	-- or a guest staying. `round` is the round just played (1, 2, …).
	custom_rematch = {
		fields = {
			userId = "number",
			host = "boolean",
			round = "number",
			mode = "string",
			map = "string",
		},
	},
	-- Economy balancing (docs/architecture/ECONOMY.md §14). `economyVersion` is
	-- Economy/EconomyConfig.VERSION, so telemetry from different tunings is never mixed.
	match_rewards = {
		fields = {
			matchId = "string",
			userId = "number",
			matchType = "string",
			placement = "number",
			participation = "string", -- active | passive | absent (AFK classification)
			xp = "number",
			coins = "number",
			baseXp = "number",
			placementXp = "number",
			objectiveXp = "number",
			engagement = "number",
			timeFactor = "number",
			economyVersion = "string",
		},
		optional = {
			masteryXp = "number",
			passXp = "number",
			monster = "string",
			xpModifier = "number", -- live scale x event bonus, present when not 1
			coinModifier = "number",
			beginner = "boolean", -- true for a Beginner (Yard) round, absent otherwise
		},
	},
	economy_earned = {
		fields = {
			userId = "number",
			source = "string",
			xp = "number",
			coins = "number",
			economyVersion = "string",
		},
		optional = { passXp = "number", key = "string", balance = "number" },
	},
	economy_spent = {
		fields = {
			userId = "number",
			sink = "string",
			coins = "number",
			itemId = "string",
			economyVersion = "string",
		},
		optional = { balance = "number" }, -- Coins after the spend
	},
	level_up = { fields = { userId = "number", fromLevel = "number", toLevel = "number" } },
	mastery_level_up = {
		fields = {
			userId = "number",
			monster = "string",
			fromLevel = "number",
			toLevel = "number",
		},
		optional = { candles = "number" }, -- candles lit after the grant (toLevel - 1, 0..10)
	},
	attack_unlocked = {
		fields = {
			userId = "number",
			attackId = "string",
			monster = "string",
			coins = "number",
			masteryLevel = "number",
		},
	},
	reward_denied = { fields = { userId = "number", source = "string", reason = "string" } },
	client_performance = {
		fields = { userId = "number", platform = "string", qualityTier = "string", fps = "number" },
		optional = { memoryMb = "number" },
	},
} :: any
for _, contract in EVENTS do
	table.freeze(contract.fields)
	if contract.optional then
		table.freeze(contract.optional)
	end
	table.freeze(contract)
end
table.freeze(EVENTS)

local AnalyticsEvents = {}

AnalyticsEvents.EVENTS = EVENTS

-- Returns the problems with an event (unknown name, missing or mistyped fields, unknown fields);
-- empty when it matches its contract.
function AnalyticsEvents.validate(name: string, payload: { [string]: any }): { string }
	local problems = {}
	local contract = EVENTS[name]
	if not contract then
		return { "unknown event " .. name }
	end
	for field, kind in contract.fields do
		if typeof(payload[field]) ~= kind then
			table.insert(problems, string.format("%s: %s must be a %s", name, field, kind))
		end
	end
	local optional = contract.optional or {}
	for field, value in payload do
		if contract.fields[field] then
			continue -- checked above
		end
		local kind = optional[field]
		if not kind then
			table.insert(problems, string.format("%s: unknown field %s", name, tostring(field)))
		elseif typeof(value) ~= kind then
			table.insert(
				problems,
				string.format("%s: %s must be a %s", name, tostring(field), kind)
			)
		end
	end
	return problems
end

return table.freeze(AnalyticsEvents)
