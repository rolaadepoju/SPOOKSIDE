--!strict
-- What a map must declare to host a mode (the objective half of the map contract,
-- docs/architecture/MODES_AND_MATCH_FLOW.md §8). The server reads tagged markers from the map
-- (an engine adapter, like Spawning/SpawnMarkers) into this plain shape and validates it before a
-- match starts, so a map missing a base or a team's spawns fails loudly instead of mid-match.

local ModeCatalog = require(script.Parent.ModeCatalog)

export type MarkerKind =
	"spawn" -- team spawns (FFA spawns are Spawning/SpawnMarkers' concern)
	| "base" -- Capture: where a team scores
	| "homePumpkin" -- Capture: where a team's pumpkin rests
	| "hoardBank" -- Hoard: a team's bank
	| "pumpkinSpawn" -- Hoard: a loose-pumpkin spawn source

export type Marker = {
	kind: MarkerKind,
	team: number?, -- 1..teamCount for team-owned markers
	id: string,
}

-- Requirements per mode id. Team-owned kinds are required once (or `min` times) per team.
type Rule = { kind: MarkerKind, perTeam: boolean, min: number }

local REQUIREMENTS: { [string]: { Rule } } = {
	capture_the_pumpkin = {
		{ kind = "spawn", perTeam = true, min = 8 },
		{ kind = "base", perTeam = true, min = 1 },
		{ kind = "homePumpkin", perTeam = true, min = 1 },
	},
	pumpkin_hoard = {
		{ kind = "spawn", perTeam = true, min = 4 },
		{ kind = "hoardBank", perTeam = true, min = 1 },
		{ kind = "pumpkinSpawn", perTeam = false, min = 6 },
	},
}

local MapObjectives = {}

MapObjectives.REQUIREMENTS = REQUIREMENTS

-- Problems with `markers` for `modeId`; empty when the map can host it. Modes without
-- requirements (Keep the Pumpkin uses FFA spawns and a pumpkin home) always pass here.
function MapObjectives.validate(modeId: string, markers: { Marker }, teamCount: number?): { string }
	local problems = {}
	local mode = ModeCatalog.get(modeId)
	if not mode then
		return { "unknown mode " .. modeId }
	end
	local teams = teamCount or mode.teamCount
	local ids: { [string]: boolean } = {}
	for _, marker in markers do
		if ids[marker.id] then
			table.insert(problems, "duplicate marker id " .. marker.id)
		end
		ids[marker.id] = true
		if marker.team and (marker.team < 1 or marker.team > teams) then
			table.insert(
				problems,
				string.format("%s: team %d outside 1-%d", marker.id, marker.team, teams)
			)
		end
	end
	local rules: { Rule } = REQUIREMENTS[modeId] or {}
	for _, rule in rules do
		if rule.perTeam then
			for team = 1, teams do
				local count = 0
				for _, marker in markers do
					if marker.kind == rule.kind and marker.team == team then
						count += 1
					end
				end
				if count < rule.min then
					table.insert(
						problems,
						string.format(
							"team %d needs %d %s (has %d)",
							team,
							rule.min,
							rule.kind,
							count
						)
					)
				end
			end
		else
			local count = 0
			for _, marker in markers do
				if marker.kind == rule.kind then
					count += 1
				end
			end
			if count < rule.min then
				table.insert(
					problems,
					string.format("needs %d %s (has %d)", rule.min, rule.kind, count)
				)
			end
		end
	end
	return problems
end

return table.freeze(MapObjectives)
