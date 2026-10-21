--!strict
-- The client→server platform intents and their payload schemas. A client sends
-- `PlatformRequest:InvokeServer(intent, payload)`; the server parses the payload here FIRST
-- (types, lengths, ranges, no extra authority), then rate-limits, then rebuilds every fact it
-- needs from its own state. Payloads never carry XP, Coins, RP, level, placement, membership,
-- ownership, place ids, access codes or match ids the server did not issue.

export type Intent =
	"party.invite"
	| "ux.report"
	| "social.friends"
	| "social.joinFriend"
	| "party.accept"
	| "party.decline"
	| "party.leave"
	| "party.kick"
	| "party.transfer"
	| "casual.join"
	| "casual.watch"
	| "ranked.queue"
	| "ranked.cancel"
	| "ranked.playAgain"
	| "custom.create"
	| "custom.join"
	| "custom.leave"
	| "custom.options"
	| "custom.lobby"
	| "custom.settings"
	| "custom.start"
	| "custom.rematch"
	| "hub.return"
	| "reward.daily"
	| "reward.playtime"
	| "reward.premium"
	| "reward.group"
	| "reward.promo"
	| "reward.battlePass"
	| "reward.challenge"
	| "unlock.attack"
	| "locker.equip"
	| "query.state"
	| "query.leaderboard"
	| "query.profile"
	| "query.stats"
	| "report.submit"
	| "feedback.submit"
	| "query.hub"
	| "query.beginner"
	| "graduation.complete"
	| "hub.pointerSeen"
	| "hub.whatsNewSeen"
	| "beginner.next"
	| "loadout.save"
	| "roster.choose"
	| "store.catalog"
	| "store.buyMonster"
	| "store.buyCosmetic"
	| "store.equip"
	| "store.claimMastery"
	| "store.openCrate"
	| "emote.play"
	| "pass.status"
	| "preset.save"
	| "preset.apply"
	| "showcase.set"
	| "settings.update"
	| "casual.playAgain"
	| "tutorial.introSeen"
	| "tutorial.skip"
	| "tutorial.pickMonster"
	| "tutorial.leave"

type FieldKind = "id" | "userId" | "code" | "int" | "enum" | "table" | "text" | "bool"

type Field = {
	kind: FieldKind,
	optional: boolean?,
	max: number?, -- string length or integer maximum
	min: number?,
	values: { string }?, -- enum
}

local SCHEMAS: { [string]: { [string]: Field } } = {
	["party.invite"] = { targetUserId = { kind = "userId" } },
	-- Join Friend: the client names a friend, never a place, server or code.
	["social.friends"] = {},
	["social.joinFriend"] = { friendUserId = { kind = "userId" } },
	["party.accept"] = { partyId = { kind = "id", max = 96 } },
	["party.decline"] = { partyId = { kind = "id", max = 96 } },
	["party.leave"] = {},
	["party.kick"] = { targetUserId = { kind = "userId" } },
	["party.transfer"] = { targetUserId = { kind = "userId" } },
	["casual.join"] = { modeId = { kind = "id", max = 64, optional = true } },
	-- Watch the Hub's live round from the plaza: no payload, the server re-derives everything.
	["casual.watch"] = {},
	["ranked.queue"] = { modeId = { kind = "id", max = 64 } },
	["ranked.cancel"] = {},
	["ranked.playAgain"] = {},
	["custom.create"] = { config = { kind = "table" } },
	["custom.join"] = {
		code = { kind = "code", max = 16 },
		spectate = { kind = "bool", optional = true },
	},
	["custom.leave"] = {},
	-- Custom Matches (docs/modes/CUSTOM_MATCHES.md). `options`: what CREATE may pick here (maps the
	-- Match place runs, length presets). On the Custom's Match server: `lobby` is the snapshot;
	-- `settings` and `start` are the host's (the server decides who the host is, never the client).
	["custom.options"] = {},
	["custom.lobby"] = {},
	["custom.settings"] = {
		maxPlayers = { kind = "int", min = 2, max = 16, optional = true },
		duration = { kind = "enum", values = { "short", "standard", "long" }, optional = true },
		modeId = { kind = "id", max = 64, optional = true },
		mapId = { kind = "id", max = 64, optional = true },
	},
	["custom.start"] = {},
	-- The results' PLAY AGAIN / CHANGE MODE / CHANGE MAP: the host reopens the lobby, a guest stays.
	["custom.rematch"] = {},
	["hub.return"] = {},
	["reward.daily"] = {},
	["reward.playtime"] = { milestoneId = { kind = "id", max = 32 } },
	["reward.premium"] = { kind = { kind = "enum", values = { "monthly", "welcome" } } },
	["reward.group"] = { rewardId = { kind = "id", max = 32 } },
	["reward.promo"] = { code = { kind = "code", max = 32 } },
	["reward.battlePass"] = {
		tier = { kind = "int", min = 1, max = 500 },
		track = { kind = "enum", values = { "free", "premium" } },
	},
	["reward.challenge"] = { challengeId = { kind = "id", max = 32 } },
	["unlock.attack"] = { attackId = { kind = "id", max = 64 } },
	["locker.equip"] = {
		slot = { kind = "id", max = 80 },
		cosmeticId = { kind = "id", max = 64, optional = true }, -- nil clears the slot
	},
	-- Telemetry only (Handlers/UxReportHandlers allowlists both values).
	["ux.report"] = { event = { kind = "id", max = 32 }, value = { kind = "id", max = 32 } },
	["query.state"] = {},
	["query.leaderboard"] = {
		boardId = { kind = "id", max = 48 },
		window = { kind = "enum", values = { "allTime", "daily", "weekly", "season" } },
		scope = { kind = "enum", values = { "global", "friends" } },
		modeId = { kind = "id", max = 64, optional = true },
		seasonId = { kind = "id", max = 16, optional = true },
		page = { kind = "int", min = 1, max = 50, optional = true },
	},
	["query.profile"] = { targetUserId = { kind = "userId" } },
	["query.stats"] = {
		ecosystem = { kind = "enum", values = { "Career", "Casual", "Ranked" } },
		historyLimit = { kind = "int", min = 0, max = 20, optional = true },
	},
	["query.hub"] = {},
	["query.beginner"] = {},
	["graduation.complete"] = {},
	-- The Hub first-visit pointer was finished or skipped (Onboarding/HubPointer). Records the
	-- current revision once; the client never says which revision or whether it was shown.
	["hub.pointerSeen"] = {},
	-- What's New was dismissed (Onboarding/WhatsNew). The id is checked against the server's
	-- current announcement; any other id changes nothing.
	["hub.whatsNewSeen"] = { id = { kind = "id", max = 64 } },
	["beginner.next"] = {},
	-- Saves the preferred (equipped) monster, attack and skin outside a round (the Hub Locker).
	-- Validated against the catalog, ownership (only owned monsters) and flags; refused while the
	-- player's own round runs; a match locks it at its next lock.
	["loadout.save"] = {
		monster = { kind = "id", max = 64 },
		attack = { kind = "id", max = 64 },
		skin = { kind = "id", max = 64 },
	},
	-- The launch roster's open unlock choice (Meta/MonsterRoster): the starter when the player owns
	-- none, or the Level 2 / Level 3 pick. The server decides which choice is open and what is on
	-- offer; the client names one monster. Never costs anything; refused while their round plays.
	["roster.choose"] = { monster = { kind = "id", max = 64 } },
	-- The launch store (Platform/Handlers/StoreHandlers, flag launchStore, OFF). Requests name WHAT
	-- (an item, a slot) and carry a client-chosen request id for exactly-once; never a price, a
	-- balance or an ownership claim. Prices, levels and ownership come from the server.
	["store.catalog"] = {},
	["store.buyMonster"] = {
		requestId = { kind = "id", max = 64 },
		monsterId = { kind = "id", max = 64 },
	},
	["store.buyCosmetic"] = {
		requestId = { kind = "id", max = 64 },
		itemId = { kind = "id", max = 64 },
	},
	["store.equip"] = {
		slot = { kind = "id", max = 32 },
		itemId = { kind = "id", max = 64, optional = true },
		monsterId = { kind = "id", max = 64, optional = true },
	},
	["store.openCrate"] = {
		requestId = { kind = "id", max = 64 },
		-- The Crate.odds snapshot the odds slip showed (the server refuses CRATE_ODDS_CHANGED if
		-- anything in it moved, and when it is missing).
		oddsSnapshot = { kind = "id", max = 64, optional = true },
		-- Which crate of the lineup (Meta/Crate.LINEUP) and, for the Monster Trunk, the OWNED monster it
		-- is aimed at. Both are checked by the server (an unknown or retired crate, or a monster the
		-- player does not own, is refused before any charge); the snapshot names them too.
		crateType = { kind = "id", max = 32, optional = true },
		monsterId = { kind = "id", max = 64, optional = true },
	},
	-- A Hub emote (Platform/Handlers/StoreHandlers.emote, Meta/CosmeticLook.checkEmote): names ONE
	-- catalog item and nothing else. Which monster plays it, whether it is owned and equipped, and
	-- whether the player is social right now are all the server's own facts; never the client's.
	["emote.play"] = { itemId = { kind = "id", max = 64 } },
	-- Game Passes (Platform/Handlers/PassHandlers, Catalog/GamePassCatalog). `pass.status` asks the
	-- server to re-read ownership from Roblox (after the purchase prompt closed) and answers the
	-- passes view. Presets and the showcase name slots/entries only: the slot limits come from
	-- the server's own ownership check, never from the payload.
	["pass.status"] = {},
	["preset.save"] = { index = { kind = "int", min = 1, max = 8 } },
	["preset.apply"] = { index = { kind = "int", min = 1, max = 8 } },
	["showcase.set"] = { slots = { kind = "table" } },
	["store.claimMastery"] = {
		monsterId = { kind = "id", max = 64 },
		candle = { kind = "int", min = 1, max = 10 },
	},
	-- Comfort, audio and accessibility settings (Input/ControlSettings: clamped, unknown keys
	-- dropped, stored keys this server does not know are kept).
	["settings.update"] = { settings = { kind = "table" } },
	-- After a Casual match: back to the Hub, which starts the next Current Game on arrival.
	["casual.playAgain"] = {},
	-- The client finished (or skipped) the reveal beat. Can only ever complete the tutorial's
	-- intro stage (F-10); every other stage needs server-observed play.
	["tutorial.introSeen"] = {},
	-- Players already past the Beginner levels (graduated or Level 5+) may mark the First Haunt
	-- done without playing it (FTUE_AND_BEGINNER §1, TutorialFlow.canSkip); never first-timers.
	["tutorial.skip"] = {},
	-- The First Knock (Tutorial place only): the Monster Hall choice. Accepted only while the
	-- server's tutorial stage is the monster choice; validated against the live launch roster.
	["tutorial.pickMonster"] = { monster = { kind = "id", max = 64 } },
	-- The First Knock: walk through the open gate again after a failed transfer ("Try again").
	-- Refused until the server has committed the tutorial completion.
	["tutorial.leave"] = {},
	["report.submit"] = {
		targetUserId = { kind = "userId" },
		category = { kind = "id", max = 32 },
		note = { kind = "text", max = 200, optional = true },
	},
	-- Player feedback to the development team (Platform/FeedbackPolicy: at most 750 characters;
	-- the byte limit here only bounds the request). Input and platform are untrusted hints.
	["feedback.submit"] = {
		category = {
			kind = "enum",
			values = { "bug", "suggestion", "feature", "balance", "uiux", "other" },
		},
		message = { kind = "text", max = 3000 },
		input = { kind = "enum", values = { "keyboard", "gamepad", "touch" }, optional = true },
		platform = { kind = "enum", values = { "desktop", "console", "mobile" }, optional = true },
	},
}

local Intents = {}

Intents.SCHEMAS = SCHEMAS
Intents.MAX_KEYS = 8

function Intents.isIntent(value: unknown): boolean
	return typeof(value) == "string" and SCHEMAS[value] ~= nil
end

local function validField(field: Field, value: any): boolean
	local kind = field.kind
	if kind == "id" then
		-- Catalog/party ids: letters, digits, _ - : only.
		return typeof(value) == "string"
			and #value > 0
			and #value <= (field.max or 64)
			and string.match(value, "^[%w_%-:]+$") ~= nil
	elseif kind == "code" then
		-- Human-typed codes: printable ASCII, normalized later by the owning domain.
		return typeof(value) == "string"
			and #value > 0
			and #value <= (field.max or 32)
			and string.match(value, "^[%w%s%-_]+$") ~= nil
	elseif kind == "text" then
		return typeof(value) == "string" and #value <= (field.max or 200) and utf8.len(value) ~= nil
	elseif kind == "userId" then
		return typeof(value) == "number"
			and value == value
			and value >= 1
			and value <= 2 ^ 53
			and math.floor(value) == value
	elseif kind == "int" then
		return typeof(value) == "number"
			and value == value
			and math.floor(value) == value
			and value >= (field.min or -math.huge)
			and value <= (field.max or math.huge)
	elseif kind == "enum" then
		return typeof(value) == "string" and table.find(field.values or {}, value) ~= nil
	elseif kind == "table" then
		return typeof(value) == "table"
	elseif kind == "bool" then
		return typeof(value) == "boolean"
	end
	return false
end

-- Returns the cleaned payload (only schema keys), or nil when the intent or payload is invalid.
-- A missing payload counts as `{}`.
function Intents.parse(intent: unknown, payload: unknown): { [string]: any }?
	if not Intents.isIntent(intent) then
		return nil
	end
	local schema = SCHEMAS[intent :: string]
	local given: { [any]: any }
	if payload == nil then
		given = {}
	elseif typeof(payload) == "table" then
		given = payload :: any
	else
		return nil
	end
	local count = 0
	for key in given do
		count += 1
		if count > Intents.MAX_KEYS or typeof(key) ~= "string" or schema[key] == nil then
			return nil -- unknown keys are an error, not silently ignored: they are someone probing
		end
	end
	local clean: { [string]: any } = {}
	for name, field in schema do
		local value = given[name]
		if value == nil then
			if not field.optional then
				return nil
			end
		elseif not validField(field, value) then
			return nil
		else
			clean[name] = value
		end
	end
	return clean
end

return table.freeze(Intents)
