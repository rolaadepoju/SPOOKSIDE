--!strict
-- Settling a match for a player whose profile this server does not own: they left the match and
-- are already playing on another server (a Ranked abandoner sitting in the Hub is the common
-- case). The Match server cannot write that profile, so it sends the frozen result to the
-- player's inbox (ProfileService.sendMessage); the owning server applies it on its next autosave,
-- or the next server to load the profile applies it on load. Settlement stays idempotent by its
-- ledger keys (`match:<id>:base`, `:progress`, `ranked:<id>:rp`), so a replayed or duplicated
-- message never pays twice.
--
-- The body carries what MatchSettlement needs and nothing a client wrote: the server-built result,
-- the player facts eligibility used (level, graduated) and the lobby MMRs for Ranked math. It is
-- re-validated (MatchResult.freeze) before it is applied.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Eligibility = require(Shared.Match.Eligibility)
local MatchResult = require(Shared.Match.MatchResult)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local BattlePass = require(Shared.Seasons.BattlePass)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local SettlementRelay = {}

SettlementRelay.KIND = "matchSettlement"

export type Body = {
	result: { [string]: any },
	player: { level: number, graduated: boolean },
	mmr: { { number } }?, -- { userId, mmr } pairs (DataStore JSON has no sparse numeric keys)
	at: number,
}

export type Dependencies = {
	pass: () -> BattlePass.Pass?, -- the running pass when the season and flag are live
	-- The platform's post-settlement step (Platform/PostMatch.apply) on the owning server.
	after: (
		result: MatchResult.Result,
		userId: number,
		grants: Eligibility.Grants,
		summary: MatchSettlement.Summary
	) -> (),
	now: () -> number,
	-- The owning server's live reward modifiers for this match (LiveOps/RewardModifiers).
	modifiers: ((result: MatchResult.Result) -> MatchSettlement.Modifiers)?,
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
	now: number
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
		result = plain(result),
		player = { level = player.level, graduated = player.graduated },
		mmr = mmrPairs,
		at = now,
	}
end

-- Rebuilds and re-validates a stored body. Returns nil (and why) for anything malformed.
function SettlementRelay.decode(body: any): (
	MatchResult.Result?,
	Eligibility.PlayerContext?,
	MatchSettlement.RankedContext?,
	string?
)
	if typeof(body) ~= "table" or typeof(body.result) ~= "table" then
		return nil, nil, nil, "malformed"
	end
	local player = body.player
	if
		typeof(player) ~= "table"
		or typeof(player.level) ~= "number"
		or typeof(player.graduated) ~= "boolean"
	then
		return nil, nil, nil, "malformedPlayer"
	end
	local raw = plain(body.result)
	if typeof(raw.entries) ~= "table" then
		return nil, nil, nil, "malformedEntries"
	end
	for _, entry in raw.entries do
		if typeof(entry) ~= "table" then
			return nil, nil, nil, "malformedEntries"
		end
		if typeof(entry.modeStats) ~= "table" then
			entry.modeStats = {}
		end
	end
	local ok, frozen = pcall(MatchResult.freeze, raw)
	if not ok then
		return nil, nil, nil, "invalidResult"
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
	return frozen, { level = player.level, graduated = player.graduated }, ranked, nil
end

-- The inbox handler the owning server registers (ProfileSystem).
function SettlementRelay.handler(deps: Dependencies)
	return function(profile: ProfileSchema.Profile, body: any, userId: number)
		local result, player, ranked, why = SettlementRelay.decode(body)
		if not result or not player then
			error("unusable settlement message: " .. tostring(why))
		end
		local summary =
			MatchSettlement.settle(profile, result, userId, player, ranked, deps.now(), {
				pass = deps.pass(),
				modifiers = if deps.modifiers then deps.modifiers(result) else nil,
			})
		-- PostMatch is idempotent per match, so it runs even on a replay (a crash may have
		-- landed between settlement and the platform step).
		deps.after(result, userId, summary.grants, summary)
	end
end

-- Sends a frozen result to a player this server does not own. `send` is ProfileService.sendMessage.
function SettlementRelay.relay(
	send: (number, string, string, any) -> (boolean, string),
	result: MatchResult.Result,
	userId: number,
	player: Eligibility.PlayerContext,
	ranked: MatchSettlement.RankedContext?,
	now: number
): (boolean, string)
	assert(table.isfrozen(result), "relay only frozen match results")
	assert(MatchResult.entryFor(result, userId), "player not in this match")
	return send(
		userId,
		SettlementRelay.messageId(result.matchId),
		SettlementRelay.KIND,
		SettlementRelay.encode(result, player, ranked, now)
	)
end

return table.freeze(SettlementRelay)
