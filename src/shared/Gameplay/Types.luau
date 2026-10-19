--!strict
-- Types shared by the gameplay simulation modules.

export type Actor = {
	id: number,
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	player: Player?,
	dash: InputAction?,
	heavyDash: InputAction?,
	grab: InputAction?,
	ability: InputAction?,
	monsterKeys: { InputAction },
	resetKey: InputAction?,
	joints: { AnimationConstraint },
	limbs: { BasePart },
	limbCollide: { [BasePart]: boolean },
	carryAttachment: Attachment,
	spawnCFrame: CFrame,
	moving: boolean,
}

export type Objective = {
	-- Stable id ("pumpkin", "pumpkin_team1", ...) and owner team (0 = shared, Keep the Pumpkin).
	-- Specs may build one without them (a shared pumpkin).
	id: string?,
	ownerTeam: number?,
	part: BasePart,
	carry: RigidConstraint,
	home: CFrame,
}

-- Map- and harness-specific facts the simulation is started with.
export type World = {
	floorY: number,
	oobDepth: number,
	-- Where an actor first spawns. Production passes a SpawnResolver-backed function (MapWorld).
	spawnFor: (id: number) -> CFrame,
	-- Where an actor respawns after out of bounds; nil reuses its first spawn point.
	respawnFor: ((id: number) -> CFrame)?,
	-- Name of the per-player InputContext the simulation reads.
	inputContext: string,
	-- Test-only monster switch keys ("Monster1".."MonsterN"), in this order.
	debugMonsterKeys: { string }?,
}

-- Why the holder lost the pumpkin (mirrors Pumpkin/PossessionTracker.ReleaseReason).
export type ReleaseReason = "throw" | "forcedDrop" | "burst" | "selfDrop" | "reset"

return {}
