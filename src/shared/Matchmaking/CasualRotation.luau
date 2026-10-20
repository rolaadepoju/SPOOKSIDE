--!strict
-- The Hub's public Casual rotation scheduler (owner launch directive 2026-10-19). One local Casual
-- population per Hub server: no competing queues for Keep and Capture. Between rounds the host
-- asks for the next (mode, map) pair. Pure and deterministic.
--
-- Rules:
--   * only READY pairs (the map is built and can host the mode, the mode is playable, both flags
--     on): `ready(entry)` is the host's verified answer;
--   * a mode whose minimum players exceeds the expected population is skipped (Capture needs four
--     real eligible players, two per team); the fallback is always a Keep pair, and the reason is
--     returned so the HUD can say why ("Capture needs 4 players: Keep this round");
--   * avoid repeating the last map and the last mode when another ready pair allows it;
--   * otherwise deterministic order (the next entry after the last one played).

export type Entry = { modeId: string, mapId: string }

export type Choice = {
	entry: Entry,
	reason: "rotation" | "population" | "onlyChoice" | "fallback",
}

local CasualRotation = {}

CasualRotation.KEEP = "keep_the_pumpkin"

-- `entries`: the rotation in order. `last`: the pair just played (nil at server start).
-- `population`: players expected for the next round (present and enrolled or likely to PLAY).
-- `minPlayers(modeId)`: the mode's real minimum for public Casual.
function CasualRotation.next(
	entries: { Entry },
	last: Entry?,
	population: number,
	minPlayers: (modeId: string) -> number,
	ready: (entry: Entry) -> boolean
): Choice?
	local usable: { Entry } = {}
	local skippedForPopulation = false
	for _, entry in entries do
		if not ready(entry) then
			continue
		end
		if population < minPlayers(entry.modeId) then
			skippedForPopulation = true
			continue
		end
		table.insert(usable, entry)
	end
	if #usable == 0 then
		-- Nothing fits: any ready Keep pair (Keep starts solo; practice rules apply).
		for _, entry in entries do
			if entry.modeId == CasualRotation.KEEP and ready(entry) then
				return { entry = entry, reason = "fallback" }
			end
		end
		return nil
	end
	if #usable == 1 then
		return {
			entry = usable[1],
			reason = if skippedForPopulation then "population" else "onlyChoice",
		}
	end
	-- Start after the last pair in rotation order.
	local start = 1
	if last then
		for index, entry in usable do
			if entry.modeId == last.modeId and entry.mapId == last.mapId then
				start = index % #usable + 1
				break
			end
		end
	end
	local function score(entry: Entry): number
		local s = 0
		if last and entry.mapId == last.mapId then
			s += 2
		end
		if last and entry.modeId == last.modeId then
			s += 1
		end
		return s
	end
	local best: Entry? = nil
	local bestScore = math.huge
	for offset = 0, #usable - 1 do
		local entry = usable[(start - 1 + offset) % #usable + 1]
		local s = score(entry)
		if s < bestScore then
			best, bestScore = entry, s
		end
	end
	return {
		entry = best :: Entry,
		reason = if skippedForPopulation then "population" else "rotation",
	}
end

-- What plays AFTER the round now running, for the Gate Ticket's "Next:" line. Display only: the
-- host still decides when the round ends (HubCasualHost.prepareNext calls `next` with the same
-- inputs, so the preview and the real pick agree unless the population changes in between).
-- `running` is the round's own pair (nil between rounds). Once the host has prepared the next
-- pair, `playing` already names it (it differs from `running`), so that pair is the answer.
function CasualRotation.preview(
	entries: { Entry },
	playing: Entry?,
	running: Entry?,
	population: number,
	minPlayers: (modeId: string) -> number,
	ready: (entry: Entry) -> boolean
): Entry?
	if
		playing
		and running
		and (playing.modeId ~= running.modeId or playing.mapId ~= running.mapId)
	then
		return playing
	end
	local choice = CasualRotation.next(entries, playing, population, minPlayers, ready)
	return if choice then choice.entry else nil
end

return table.freeze(CasualRotation)
