--!strict
-- Settling a match for a player whose profile this server does not own: they left the match and
-- are already playing on another server (a Ranked abandoner sitting in the Hub is the common
-- case), their profile is from a newer schema, or this server could not write it. The Match
-- server cannot write that profile, so it sends the frozen result to the player's inbox
-- (ProfileService.sendMessage); the owning server applies it on its next autosave, or the next
-- server to load the profile applies it on load. Match/PlayerSettlement decides when to relay.
--
-- Exactly once: the message id is `settle:<MatchId>` (a duplicate delivery is a no-op), the owner
-- removes it in the same atomic write that stores its effects, and settlement plus the post-match
-- step are idempotent by their ledger keys (`match:<id>:base`, `:progress`, `ranked:<id>:rp`,
-- `match:<id>:challenges`, `:playtime`, `:boards`), so a replayed or re-delivered message never
-- pays, charges or counts twice.
--
-- The body carries what MatchSettlement needs and nothing a client wrote: the server-built
-- result, the player facts eligibility used (level, graduated), the lobby MMRs for Ranked math
-- and the match server's live reward modifiers (so the consuming server pays what the match
-- server would have). Only servers can write an inbox; even so the owner re-validates everything
-- (MatchResult.freeze, the message id against the MatchId, the player against the entries,
-- modifiers clamped to RewardModifiers' bounds) before anything is applied.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local MembershipBonus = require(Shared.Entitlements.MembershipBonus)
local RewardModifiers = require(Shared.LiveOps.RewardModifiers)
local BattlePass = require(Shared.Seasons.BattlePass)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local SettlementRelay = {}

SettlementRelay.KIND = "matchSettlement"
-- Body layout version. A newer body is left in the inbox for a server that knows it.
SettlementRelay.VERSION = 1

export type Body = {
	v: number,
	result: { [string]: any },
	player: { level: number, graduated: boolean },
	mmr: { { number } }?, -- { userId, mmr } pairs (DataStore JSON has no sparse numeric keys)
	modifiers: MatchSettlement.Modifiers?,
	-- The group/Premium facts the match server verified (MembershipBonus.encode); absent: none.
	member: { g: boolean, p: boolean }?,
	at: number,
}

export type Decoded = {
	result: MatchResult.Result,
	player: Eligibility.PlayerContext,
	ranked: MatchSettlement.RankedContext?,
	modifiers: MatchSettlement.Modifiers?,
	membership: MembershipBonus.Membership?,
}

export type Dependencies = {
	pass: () -> BattlePass.Pass?, -- the running pass when the season and flag are live
	-- The post-settlement step (Platform/PostMatch) on the owning server.
	after: (
		result: MatchResult.Result,
		userId: number,
		grants: Eligibility.Grants,
		summary: MatchSettlement.Summary
	) -> (),
	now: () -> number,
	-- Fallback for bodies without modifiers: the owning server's live reward modifiers.
	modifiers: ((result: MatchResult.Result) -> MatchSettlement.Modifiers)?,
	-- Whether the owning server pays the first-of-the-day bonuses (flag `firstOfDayBonus`).
	firstOfDay: (() -> boolean)?,
	-- False while the owning server cannot run the post-match step yet (its platform layer is
	-- still starting). The message is then left in the inbox and retried, never half-applied.
	ready: (() -> boolean)?,
	-- Optional observer for logs and specs: "applied" | "dropped:<why>".
	observe: ((userId: number, messageId: string, outcome: string) -> ())?,
}

local function plain(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in value do
		out[key] = plain(inner)
	end
	return out
end

function SettlementRelay.messageId(matchId: string): string
	return "settle:" .. matchId
end

function SettlementRelay.encode(
	result: MatchResult.Result,
	player: Eligibility.PlayerContext,
	ranked: MatchSettlement.RankedContext?,
	now: number,
	modifiers: MatchSettlement.Modifiers?,
	membership: MembershipBonus.Membership?
): Body
	local mmrPairs: { { number } }? = nil
	if ranked then
		local list = {}
		for userId, mmr in ranked.mmrByUser do
			table.insert(list, { userId, mmr })
		end
		table.sort(list, function(a, b)
			return a[1] < b[1]
		end)
		mmrPairs = list
	end
	return {
		v = SettlementRelay.VERSION,
		result = plain(result),
		player = { level = player.level, graduated = player.graduated },
		mmr = mmrPairs,
		modifiers = if modifiers
			then {
				xp = modifiers.xp,
				coins = modifiers.coins,
				mastery = modifiers.mastery,
				passXp = modifiers.passXp,
			}
			else nil,
		member = MembershipBonus.encode(membership),
		at = now,
	}
end

local function decodeModifiers(raw: any): MatchSettlement.Modifiers?
	if typeof(raw) ~= "table" then
		return nil
	end
	local out = {}
	for _, key in { "xp", "coins", "mastery", "passXp" } do
		local value = raw[key]
		if typeof(value) ~= "number" or value ~= value then
			return nil
		end
		out[key] = math.clamp(value, RewardModifiers.MIN, RewardModifiers.MAX)
	end
	return out :: any
end

-- Rebuilds and re-validates a stored body. Returns nil and why for anything unusable; why is
-- "newerVersion" for a body this server is too old to read.
function SettlementRelay.decode(body: any): (Decoded?, string?)
	if typeof(body) ~= "table" or typeof(body.result) ~= "table" then
		return nil, "malformed"
	end
	local version = if body.v == nil then 1 else body.v
	if typeof(version) ~= "number" then
		return nil, "malformed"
	end
	if version > SettlementRelay.VERSION then
		return nil, "newerVersion"
	end
	local player = body.player
	if
		typeof(player) ~= "table"
		or typeof(player.level) ~= "number"
		or typeof(player.graduated) ~= "boolean"
	then
		return nil, "malformedPlayer"
	end
	local raw = plain(body.result)
	if typeof(raw.entries) ~= "table" then
		return nil, "malformedEntries"
	end
	for _, entry in raw.entries do
		if typeof(entry) ~= "table" then
			return nil, "malformedEntries"
		end
		if typeof(entry.modeStats) ~= "table" then
			entry.modeStats = {}
		end
	end
	local ok, frozen = pcall(MatchResult.freeze, raw)
	if not ok then
		return nil, "invalidResult"
	end
	local ranked: MatchSettlement.RankedContext? = nil
	if typeof(body.mmr) == "table" then
		local byUser = {}
		for _, pair in body.mmr do
			if
				typeof(pair) == "table"
				and typeof(pair[1]) == "number"
				and typeof(pair[2]) == "number"
			then
				byUser[pair[1]] = pair[2]
			end
		end
		ranked = { mmrByUser = byUser }
	end
	return {
		result = frozen,
		player = { level = player.level, graduated = player.graduated },
		ranked = ranked,
		modifiers = decodeModifiers(body.modifiers),
		membership = MembershipBonus.decode(body.member),
	},
		nil
end

-- The inbox handler the owning server registers (ProfileSystem). Unusable messages are consumed
-- without effect (logged); a newer body, or a server whose post-match step is not ready, raises so
-- the message stays in the inbox for a later attempt.
function SettlementRelay.handler(deps: Dependencies)
	local function observe(userId: number, messageId: string, outcome: string)
		if deps.observe then
			deps.observe(userId, messageId, outcome)
		end
		if outcome ~= "applied" then
			warn(string.format("[Settlement] %s for %d %s", messageId, userId, outcome))
		end
	end
	return function(profile: ProfileSchema.Profile, body: any, userId: number, messageId: string?)
		local id = messageId or "?"
		local decoded, why = SettlementRelay.decode(body)
		if not decoded then
			if why == "newerVersion" then
				error("settlement message from a newer server")
			end
			observe(userId, id, "dropped:" .. tostring(why))
			return
		end
		local result = decoded.result
		if messageId and messageId ~= SettlementRelay.messageId(result.matchId) then
			observe(userId, id, "dropped:matchIdMismatch")
			return
		end
		if not MatchResult.entryFor(result, userId) then
			observe(userId, id, "dropped:notInMatch")
			return
		end
		if deps.ready and not deps.ready() then
			error("post-match step not ready")
		end
		-- Level and graduation only move forward: settle with the most advanced of what the match
		-- server saw and what this owner holds, so a stale or placeholder snapshot can never open
		-- Beginner rewards to a graduated player.
		local player: Eligibility.PlayerContext = {
			level = math.max(decoded.player.level, profile.Progression.Level),
			graduated = decoded.player.graduated or profile.Beginner.Graduated,
		}
		local modifiers = decoded.modifiers
			or (if deps.modifiers then deps.modifiers(result) else nil)
		local summary =
			MatchSettlement.settle(profile, result, userId, player, decoded.ranked, deps.now(), {
				pass = deps.pass(),
				modifiers = modifiers,
				firstOfDay = if deps.firstOfDay then deps.firstOfDay() else nil,
				membership = decoded.membership,
			})
		-- PostMatch is idempotent per match, so it runs even on a replay (a crash may have
		-- landed between settlement and the platform step).
		deps.after(result, userId, summary.grants, summary)
		observe(userId, id, "applied")
	end
end

-- Sends a frozen result to a player this server does not own. `send` is ProfileService.sendMessage.
-- Only frozen, server-built results can be sent, and only for a player who is in them.
function SettlementRelay.relay(
	send: (number, string, string, any) -> (boolean, string),
	result: MatchResult.Result,
	userId: number,
	player: Eligibility.PlayerContext,
	ranked: MatchSettlement.RankedContext?,
	now: number,
	modifiers: MatchSettlement.Modifiers?,
	membership: MembershipBonus.Membership?
): (boolean, string)
	assert(table.isfrozen(result), "relay only frozen match results")
	assert(MatchResult.entryFor(result, userId), "player not in this match")
	return send(
		userId,
		SettlementRelay.messageId(result.matchId),
		SettlementRelay.KIND,
		SettlementRelay.encode(result, player, ranked, now, modifiers, membership)
	)
end

return table.freeze(SettlementRelay)
