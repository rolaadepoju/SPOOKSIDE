--!strict
-- Player feedback (docs/platform/PLAYER_FEEDBACK_SYSTEM.md): what a player may send and what the
-- server attaches. Pure, so every rule is headless-tested.
--
-- Trust model. The client sends a category id and a message, plus two approved hints the server
-- cannot observe itself: its input type and coarse platform (fixed enums, labelled "reported by
-- client" wherever they are shown). Everything else in a report (who sent it, level, place, role,
-- environment, build, Hub participation, mode, map, phase, time, report id) is filled in by the
-- server from its own state; a client can neither name another player nor override any of it.
-- Reports never carry a raw profile, DataStore keys, lease or session ids, tokens, other players'
-- data or chat history.
--
-- Spam. One submission per COOLDOWN_SECONDS per player and at most SESSION_CAP per server session;
-- an attempt counts once it is valid, whether or not delivery then succeeds. Reports never grant
-- Coins, XP, Mastery, items or cosmetics.
--
-- Untrusted text. The message is trimmed, control and invisible format characters (zero-width,
-- bidi overrides) are dropped, line breaks are capped,
-- and anything Discord would treat as a mention (@everyone, @here, <@id>, <@&role>, <#channel>) is
-- broken with a zero-width space. The relay forbids every mention as well (allowed_mentions), so
-- this is defence in depth.

local FeedbackPolicy = {}

-- Category ids the client may send → the label a developer reads. The id is the contract; the
-- player-facing words live in the UI.
FeedbackPolicy.CATEGORIES = table.freeze({
	bug = "Bug",
	suggestion = "Suggestion",
	feature = "Feature Idea",
	balance = "Balance",
	uiux = "UI / UX",
	other = "Other",
})
FeedbackPolicy.CATEGORY_IDS =
	table.freeze({ "bug", "suggestion", "feature", "balance", "uiux", "other" })

FeedbackPolicy.MAX_CHARACTERS = 750 -- TUNABLE
FeedbackPolicy.MIN_CHARACTERS = 3 -- after trimming; "ok" is not a report
FeedbackPolicy.MAX_LINE_BREAKS = 20
FeedbackPolicy.COOLDOWN_SECONDS = 45 -- TUNABLE (30–60): one report per player per this long
FeedbackPolicy.SESSION_CAP = 12 -- TUNABLE: reports per player per server session
FeedbackPolicy.REPORT_ID_PREFIX = "SPK-FB-"

local ZERO_WIDTH_SPACE = "\u{200B}"
-- Unambiguous characters for report ids (no 0/O, 1/I/L).
local ID_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

export type Ledger = { [number]: { last: number, count: number } }

export type Context = {
	userId: number,
	username: string,
	displayName: string,
	level: number?,
	build: string,
	placeId: number,
	placeRole: string,
	environment: string, -- "private-test" | "production" | "studio"
	jobId: string?,
	casualState: string?,
	modeId: string?,
	mapId: string?,
	phase: string?,
	submittedAt: number, -- UTC seconds
}

-- Untrusted, client-reported hints (enums only).
export type Hints = {
	input: string?, -- "keyboard" | "gamepad" | "touch"
	platform: string?, -- "desktop" | "console" | "mobile"
}

FeedbackPolicy.INPUTS = table.freeze({ "keyboard", "gamepad", "touch" })
FeedbackPolicy.PLATFORMS = table.freeze({ "desktop", "console", "mobile" })
local ALLOWED_KEYS: { [string]: boolean } =
	{ category = true, message = true, input = true, platform = true }

export type Report = {
	reportId: string,
	category: string, -- a CATEGORIES id
	categoryLabel: string,
	message: string, -- sanitised
	context: Context, -- server-filled, trusted
	hints: Hints, -- client-reported, untrusted
}

function FeedbackPolicy.newLedger(): Ledger
	return {}
end

-- Breaks every Discord mention: @everyone, @here, user/role/channel mentions.
function FeedbackPolicy.neutralizeMentions(text: string): string
	local out = string.gsub(text, "@", "@" .. ZERO_WIDTH_SPACE)
	out = string.gsub(out, "<([@#])", "<" .. ZERO_WIDTH_SPACE .. "%1")
	return out
end

-- Invisible format characters a player could type to pad a message past the minimum, hide text or
-- reorder how a developer reads it: soft hyphen, zero-width spaces and joiners, bidi marks,
-- embeddings, overrides and isolates, word joiners and the BOM. The relay does not count
-- zero-width spaces, so a message made only of them used to pass here and then fail delivery.
local function isInvisible(codepoint: number): boolean
	return codepoint == 0x00AD
		or (codepoint >= 0x200B and codepoint <= 0x200F)
		or (codepoint >= 0x202A and codepoint <= 0x202E)
		or (codepoint >= 0x2060 and codepoint <= 0x2064)
		or (codepoint >= 0x2066 and codepoint <= 0x2069)
		or codepoint == 0xFEFF
end

local function stripInvisible(text: string): string
	-- Every invisible character above starts with lead byte 0xC2, 0xE2 or 0xEF.
	if not string.find(text, "[\194\226\239]") then
		return text
	end
	local kept = {}
	for _, codepoint in utf8.codes(text) do
		if not isInvisible(codepoint) then
			table.insert(kept, utf8.char(codepoint))
		end
	end
	return table.concat(kept)
end

-- The player's message made safe to show a developer, or nil with a reason code when it cannot be
-- a report (wrong type, empty, too long once trimmed).
function FeedbackPolicy.sanitize(message: unknown): (string?, string?)
	if typeof(message) ~= "string" or utf8.len(message :: string) == nil then
		return nil, "FEEDBACK_INVALID"
	end
	local text = message :: string
	text = string.gsub(text, "\r\n?", "\n")
	-- Drop control characters except line breaks and tabs (tabs become spaces).
	text = string.gsub(text, "\t", " ")
	text = string.gsub(text, "[%z\1-\8\11-\31\127]", "")
	text = stripInvisible(text)
	-- Trim and cap blank lines.
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	text = string.gsub(text, "\n\n\n+", "\n\n")
	local breaks = 0
	text = string.gsub(text, "\n", function()
		breaks += 1
		return if breaks > FeedbackPolicy.MAX_LINE_BREAKS then " " else "\n"
	end)
	local length = utf8.len(text) or 0
	if length < FeedbackPolicy.MIN_CHARACTERS then
		return nil, "FEEDBACK_EMPTY"
	end
	if length > FeedbackPolicy.MAX_CHARACTERS then
		return nil, "FEEDBACK_TOO_LONG"
	end
	return FeedbackPolicy.neutralizeMentions(text), nil
end

-- A category id the client may send, or nil.
function FeedbackPolicy.category(value: unknown): string?
	if typeof(value) == "string" and FeedbackPolicy.CATEGORIES[value :: string] then
		return value :: string
	end
	return nil
end

-- Whether `userId` may submit now: nil, or the reason code (cooldown, session cap).
function FeedbackPolicy.blocked(ledger: Ledger, userId: number, now: number): string?
	local entry = ledger[userId]
	if not entry then
		return nil
	end
	if entry.count >= FeedbackPolicy.SESSION_CAP then
		return "FEEDBACK_LIMIT"
	end
	if now - entry.last < FeedbackPolicy.COOLDOWN_SECONDS then
		return "FEEDBACK_COOLDOWN"
	end
	return nil
end

-- Records a valid attempt (delivered or not): the cooldown and the cap count it.
function FeedbackPolicy.record(ledger: Ledger, userId: number, now: number)
	local entry = ledger[userId]
	if entry then
		entry.last = now
		entry.count += 1
	else
		ledger[userId] = { last = now, count = 1 }
	end
end

-- Seconds until `userId` may submit again (0 when they may).
function FeedbackPolicy.retryIn(ledger: Ledger, userId: number, now: number): number
	local entry = ledger[userId]
	if not entry then
		return 0
	end
	return math.max(0, math.ceil(entry.last + FeedbackPolicy.COOLDOWN_SECONDS - now))
end

-- A short, non-sensitive report id ("SPK-FB-A7K2Q9"): random, never a storage key.
function FeedbackPolicy.reportId(random: { NextInteger: (any, number, number) -> number }): string
	local chars = table.create(6)
	for index = 1, 6 do
		local at = random:NextInteger(1, #ID_ALPHABET)
		chars[index] = string.sub(ID_ALPHABET, at, at)
	end
	return FeedbackPolicy.REPORT_ID_PREFIX .. table.concat(chars)
end

local function hint(value: unknown, allowed: { string }): (boolean, string?)
	if value == nil then
		return true, nil
	end
	if typeof(value) == "string" and table.find(allowed, value :: string) then
		return true, value :: string
	end
	return false, nil
end

-- Validates a client submission and builds the report from the server's own context. The payload
-- may hold only `category`, `message` and the two hints; anything else is refused, so a client
-- cannot supply trusted metadata. Returns the report, or nil and a reason code.
function FeedbackPolicy.build(
	payload: unknown,
	context: Context,
	reportId: string
): (Report?, string?)
	if typeof(payload) ~= "table" then
		return nil, "FEEDBACK_INVALID"
	end
	for key in payload :: { [any]: any } do
		if typeof(key) ~= "string" or not ALLOWED_KEYS[key] then
			return nil, "FEEDBACK_INVALID"
		end
	end
	local raw = payload :: { [string]: any }
	local inputOk, input = hint(raw.input, FeedbackPolicy.INPUTS)
	local platformOk, platform = hint(raw.platform, FeedbackPolicy.PLATFORMS)
	if not inputOk or not platformOk then
		return nil, "FEEDBACK_INVALID"
	end
	local category = FeedbackPolicy.category(raw.category)
	if not category then
		return nil, "FEEDBACK_INVALID"
	end
	local message, why = FeedbackPolicy.sanitize(raw.message)
	if not message then
		return nil, why
	end
	return {
		reportId = reportId,
		category = category,
		categoryLabel = FeedbackPolicy.CATEGORIES[category],
		message = message,
		context = table.freeze(table.clone(context)) :: any,
		hints = { input = input, platform = platform },
	},
		nil
end

return table.freeze(FeedbackPolicy)
