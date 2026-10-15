--!strict
-- Which score sounds the live board asks for (MatchState.Scores, the server's ranked rows
-- { u = actor id, s = score }, published about every 0.5 s, and the Carrier attribute). Pure: the
-- client (Audio/GameAudio) reads each publish and plays the named cues (Audio/SoundRegistry).
--
--   the local carrier's score passes a whole point         Keep_ScoreTick (hard rate limit)
--   the local player becomes the single leader              Keep_LeaderTaken
--   the local player was the leader and someone passes them Keep_LeaderLost
--   any other change of the single leader                   UI_LeaderChange
--
-- A tie at the top is nobody's lead: it never plays, and the lead only "changes" when one player
-- is strictly ahead and is not the last single leader, so two players trading the top row on equal
-- scores stay quiet. The first read is a baseline (joining mid-match plays nothing).

export type Row = { u: number, s: number }

export type State = {
	leader: number, -- the last single leader (0 = none yet)
	mine: number, -- the local player's whole points at the last read
}

local ScoreAudioCues = {}

-- The single leader of `rows` (0 when empty, scoreless or tied at the top).
function ScoreAudioCues.leaderOf(rows: { Row }): number
	local first, second = rows[1], rows[2]
	if typeof(first) ~= "table" or typeof(first.s) ~= "number" or first.s <= 0 then
		return 0
	end
	if typeof(second) == "table" and typeof(second.s) == "number" and second.s >= first.s then
		return 0
	end
	return if typeof(first.u) == "number" then first.u else 0
end

local function mineOf(rows: { Row }, me: number): number
	for _, row in rows do
		if typeof(row) == "table" and row.u == me and typeof(row.s) == "number" then
			return math.floor(row.s)
		end
	end
	return 0
end

-- The baseline from the first read.
function ScoreAudioCues.start(rows: { Row }, me: number): State
	return { leader = ScoreAudioCues.leaderOf(rows), mine = mineOf(rows, me) }
end

-- The cues for a new publish; updates `state`.
function ScoreAudioCues.update(state: State, rows: { Row }, me: number, carrier: number): { string }
	local out = {}
	if #rows == 0 then -- a new round cleared the board
		state.leader = 0
		state.mine = 0
		return out
	end
	local mine = mineOf(rows, me)
	if carrier == me and me ~= 0 and mine > state.mine then
		table.insert(out, "Keep_ScoreTick")
	end
	state.mine = mine
	local leader = ScoreAudioCues.leaderOf(rows)
	if leader ~= 0 and leader ~= state.leader then
		if leader == me then
			table.insert(out, "Keep_LeaderTaken")
		elseif state.leader == me and me ~= 0 then
			table.insert(out, "Keep_LeaderLost")
		else
			table.insert(out, "UI_LeaderChange")
		end
		state.leader = leader
	end
	return out
end

return table.freeze(ScoreAudioCues)
