--!strict
-- Pumpkin Hoard contract (docs/architecture/MODES_AND_MATCH_FLOW.md §5). 16 players; the working
-- format is 4 teams of 4 (UNRESOLVED), so nothing here assumes 4: team count and size come from
-- the mode config and TeamAssignment. Bank accounting is Modes/HoardLedger. TUNABLE values.

export type MultiTeamConfig = {
	teamCount: number,
	teamSize: number,
}

return table.freeze({
	FORMAT = table.freeze({ teamCount = 4, teamSize = 4 } :: MultiTeamConfig),
	MATCH_DURATION = 480,
	SCORE_TARGET = 40, -- banked pumpkins (team) to win early
	PUMPKINS_ACTIVE = 6, -- loose pumpkins on the map at once
	RESPAWN_TIME = 8, -- seconds before a spawn source refills
	MAX_CARRY = 1, -- the carry system holds one pumpkin per actor
	STEAL_PER_RAID = 1, -- pumpkins taken from an enemy bank per successful raid
	BANK_RADIUS = 8,
	DEPOSIT_PLAYER_SCORE = 1,
	STEAL_PLAYER_SCORE = 2,
	RECOVERY_PLAYER_SCORE = 1,
})
