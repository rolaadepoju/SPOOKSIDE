--!strict
-- Data-driven registry of monster skins. A skin is purely visual: it never changes the shared
-- gameplay body, hitbox, carry point or any tunable (rig contract; PROJECT_STATE "Gameplay
-- neutrality"). Ids are saved in player data and are never renamed or reused.

export type SkinDef = {
	id: string,
	monster: string,
	displayName: string,
	-- Name of the prepared imported-skin template (spike: ReplicatedStorage.SpikeAssets.<name>).
	template: string,
	starter: boolean,
	status: "live" | "disabled",
	featureFlag: string?,
}

local definitions: { SkinDef } = {
	{
		id = "werewolf_default",
		monster = "werewolf",
		displayName = "Hunchback Hunter",
		template = "SS_Werewolf_Default_FBX",
		starter = true,
		status = "live",
	},
	{
		id = "witch_default",
		monster = "witch",
		displayName = "The Hat That Walks",
		template = "SS_Witch_Default_FBX",
		starter = true,
		status = "live",
	},
	{
		id = "ghost_default",
		monster = "ghost",
		displayName = "Taffy Phantom",
		template = "SS_Ghost_Default_FBX",
		starter = true,
		status = "live",
	},
	{
		id = "skeleton_default",
		monster = "skeleton",
		displayName = "Rattle Bruiser",
		template = "SS_Skeleton_Default_FBX",
		starter = true,
		status = "live",
	},
	-- DEV-ONLY (Flags/DevTestGate): the Vampire's draft template is mounted by
	-- production-test.project.json only, under this name. Move the file to assets/skins when the
	-- polished mesh is uploaded under RolaWorks.
	{
		id = "vampire_default",
		monster = "vampire",
		displayName = "The Velvet Flicker",
		template = "SS_Vampire_Default_FBX",
		starter = true,
		status = "live",
		featureFlag = "vampireTest",
	},
	-- DEV-ONLY (Flags/DevTestGate `launchMonsterTest`): the launch monsters' draft templates are
	-- mounted by production-test.project.json only, as SS_<Monster>_Default_FBX.
	{
		id = "patchwork_default",
		monster = "patchwork",
		displayName = "Old Stitch",
		template = "SS_Patchwork_Default_FBX",
		starter = true,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	{
		id = "slime_default",
		monster = "slime",
		displayName = "The Drippy Menace",
		template = "SS_Slime_Default_FBX",
		starter = true,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	{
		id = "scarecrow_default",
		monster = "scarecrow",
		displayName = "The Straw Stalker",
		template = "SS_Scarecrow_Default_FBX",
		starter = true,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	{
		id = "gargoyle_default",
		monster = "gargoyle",
		displayName = "The Rooftop Grump",
		template = "SS_Gargoyle_Default_FBX",
		starter = true,
		status = "live",
		featureFlag = "launchMonsterTest",
	},
	-- DEV-ONLY (Flags/DevTestGate `mummyTest`): the Mummy draft template, mounted by
	-- production-test.project.json only.
	{
		id = "mummy_default",
		monster = "mummy",
		displayName = "The Unwound",
		template = "SS_Mummy_Default_FBX",
		starter = true,
		status = "live",
		featureFlag = "mummyTest",
	},
}

local byId: { [string]: SkinDef } = {}
for _, def in definitions do
	assert(byId[def.id] == nil, "duplicate skin id " .. def.id)
	byId[def.id] = table.freeze(def)
end
table.freeze(definitions)

local SkinCatalog = {}

function SkinCatalog.get(id: string): SkinDef?
	return byId[id]
end

function SkinCatalog.all(): { SkinDef }
	return definitions
end

function SkinCatalog.forMonster(monsterId: string): { SkinDef }
	local list = {}
	for _, def in definitions do
		if def.monster == monsterId then
			table.insert(list, def)
		end
	end
	return list
end

return table.freeze(SkinCatalog)
