--!strict
-- The ONE place the Monster Collection clips are registered: the three Coin animation cosmetics every monster sells and THE
-- MONSTER TRUNK rolls (docs/design/CRATE_FAMILY.md "Monster Trunk content"). assets/skin_manifests/collection_clips_upload.json lists
-- every file and its uploaded Animation id; tools/tests/ui-static-checks.mjs proves each id below equals the manifest's assetId.
-- Same shape and roles as Catalog/MasteryArt.CLIPS (and read by the same players):
--
--   `<monster>_idle_coin`   social idle  the idle loop of the player's own Hub social body
--   `<monster>_ready_coin`  READY anim   the READY clip of the hero preview (Monster Select, Locker)
--   `<monster>_pose_coin`   result pose  the podium figure and the Locker / Monster Select result pose
--
-- Authored in background Blender (tools/blender/<monster>/collection_animations.py, tools/blender/collection/collection_common.py),
-- built to KeyframeSequences by tools/roblox/build-monster-clips.mjs and uploaded as RolaWorks Animations. A row is FINAL in the
-- catalog exactly when its well-formed id is registered here (CollectionArt.finished): an empty id means "not uploaded yet", plays
-- nothing, and keeps the item out of the shop and every crate. Never invent an id. Pure data, no engine and no requires.

export type ClipRole = "idle" | "ready" | "result"
export type ClipArt = {
	monster: string, -- the rig the clip is authored for
	role: ClipRole,
	id: string, -- "rbxassetid://<digits>" once uploaded; "" until then
	seconds: number, -- authored length
	loop: boolean, -- every Collection clip loops (the pose loops as a hold)
}

-- The catalog kind of each role and the suffix of its item id (`<monster>_<suffix>`).
local KIND_OF_ROLE: { [string]: string } = {
	idle = "socialIdle",
	ready = "readyAnim",
	result = "resultPose",
}
local SUFFIX_OF_ROLE: { [string]: string } = {
	idle = "idle_coin",
	ready = "ready_coin",
	result = "pose_coin",
}

local CLIPS: { [string]: ClipArt } = {
	werewolf_idle_coin = {
		monster = "werewolf",
		role = "idle",
		id = "rbxassetid://105441876396031",
		seconds = 3.6,
		loop = true,
	},
	werewolf_ready_coin = {
		monster = "werewolf",
		role = "ready",
		id = "rbxassetid://97147538928986",
		seconds = 1.8,
		loop = true,
	},
	werewolf_pose_coin = {
		monster = "werewolf",
		role = "result",
		id = "rbxassetid://140515395297591",
		seconds = 2,
		loop = true,
	},
	witch_idle_coin = {
		monster = "witch",
		role = "idle",
		id = "rbxassetid://129657476582836",
		seconds = 3.6,
		loop = true,
	},
	witch_ready_coin = {
		monster = "witch",
		role = "ready",
		id = "rbxassetid://100470955496908",
		seconds = 2,
		loop = true,
	},
	witch_pose_coin = {
		monster = "witch",
		role = "result",
		id = "rbxassetid://71608977758808",
		seconds = 2,
		loop = true,
	},
	ghost_idle_coin = {
		monster = "ghost",
		role = "idle",
		id = "rbxassetid://110057300782033",
		seconds = 3.6,
		loop = true,
	},
	ghost_ready_coin = {
		monster = "ghost",
		role = "ready",
		id = "rbxassetid://107194684836661",
		seconds = 1.8,
		loop = true,
	},
	ghost_pose_coin = {
		monster = "ghost",
		role = "result",
		id = "rbxassetid://91727077294381",
		seconds = 2,
		loop = true,
	},
	skeleton_idle_coin = {
		monster = "skeleton",
		role = "idle",
		id = "rbxassetid://120068935888398",
		seconds = 3.6,
		loop = true,
	},
	skeleton_ready_coin = {
		monster = "skeleton",
		role = "ready",
		id = "rbxassetid://87983578921856",
		seconds = 2,
		loop = true,
	},
	skeleton_pose_coin = {
		monster = "skeleton",
		role = "result",
		id = "rbxassetid://121200679240395",
		seconds = 2,
		loop = true,
	},
	vampire_idle_coin = {
		monster = "vampire",
		role = "idle",
		id = "rbxassetid://130419138093638",
		seconds = 3.8,
		loop = true,
	},
	vampire_ready_coin = {
		monster = "vampire",
		role = "ready",
		id = "rbxassetid://130772952503123",
		seconds = 2,
		loop = true,
	},
	vampire_pose_coin = {
		monster = "vampire",
		role = "result",
		id = "rbxassetid://96438885148492",
		seconds = 2,
		loop = true,
	},
	mummy_idle_coin = {
		monster = "mummy",
		role = "idle",
		id = "rbxassetid://73066445986285",
		seconds = 3.87,
		loop = true,
	},
	mummy_ready_coin = {
		monster = "mummy",
		role = "ready",
		id = "rbxassetid://86202620005525",
		seconds = 1.8,
		loop = true,
	},
	mummy_pose_coin = {
		monster = "mummy",
		role = "result",
		id = "rbxassetid://111404361923245",
		seconds = 2,
		loop = true,
	},
	patchwork_idle_coin = {
		monster = "patchwork",
		role = "idle",
		id = "rbxassetid://105278501753818",
		seconds = 3.53,
		loop = true,
	},
	patchwork_ready_coin = {
		monster = "patchwork",
		role = "ready",
		id = "rbxassetid://78211252839623",
		seconds = 1.8,
		loop = true,
	},
	patchwork_pose_coin = {
		monster = "patchwork",
		role = "result",
		id = "rbxassetid://99609302376759",
		seconds = 2,
		loop = true,
	},
	scarecrow_idle_coin = {
		monster = "scarecrow",
		role = "idle",
		id = "rbxassetid://122921274536971",
		seconds = 3.87,
		loop = true,
	},
	scarecrow_ready_coin = {
		monster = "scarecrow",
		role = "ready",
		id = "rbxassetid://103381840672209",
		seconds = 1.8,
		loop = true,
	},
	scarecrow_pose_coin = {
		monster = "scarecrow",
		role = "result",
		id = "rbxassetid://72625581026948",
		seconds = 2,
		loop = true,
	},
	gargoyle_idle_coin = {
		monster = "gargoyle",
		role = "idle",
		id = "rbxassetid://127167504740678",
		seconds = 3.6,
		loop = true,
	},
	gargoyle_ready_coin = {
		monster = "gargoyle",
		role = "ready",
		id = "rbxassetid://85922820350060",
		seconds = 1.8,
		loop = true,
	},
	gargoyle_pose_coin = {
		monster = "gargoyle",
		role = "result",
		id = "rbxassetid://91380754022711",
		seconds = 2,
		loop = true,
	},
	slime_idle_coin = {
		monster = "slime",
		role = "idle",
		id = "rbxassetid://84017152311503",
		seconds = 3.67,
		loop = true,
	},
	slime_ready_coin = {
		monster = "slime",
		role = "ready",
		id = "rbxassetid://137932214801422",
		seconds = 1.8,
		loop = true,
	},
	slime_pose_coin = {
		monster = "slime",
		role = "result",
		id = "rbxassetid://82817981064080",
		seconds = 2,
		loop = true,
	},
}

local CollectionArt = {}

CollectionArt.CLIPS = table.freeze(CLIPS)
CollectionArt.KIND_OF_ROLE = table.freeze(KIND_OF_ROLE)
CollectionArt.SUFFIX_OF_ROLE = table.freeze(SUFFIX_OF_ROLE)
local ROLES: { ClipRole } = { "idle", "ready", "result" }
CollectionArt.ROLES = table.freeze(ROLES)

-- A well-formed Animation asset id (never an arbitrary string).
function CollectionArt.validId(id: string): boolean
	return string.match(id, "^rbxassetid://%d+$") ~= nil
		and string.match(id, "^rbxassetid://0+$") == nil
end

-- The item id of `monsterId`'s clip for `role`.
function CollectionArt.itemId(monsterId: string, role: ClipRole): string
	return monsterId .. "_" .. SUFFIX_OF_ROLE[role]
end

function CollectionArt.clip(itemId: string): ClipArt?
	return CLIPS[itemId]
end

-- The clip only when it has a real, well-formed id (nil = nothing to play yet).
function CollectionArt.playableClip(itemId: string): ClipArt?
	local clip = CLIPS[itemId]
	if clip and CollectionArt.validId(clip.id) then
		return clip
	end
	return nil
end

-- Whether the registry holds everything the item needs: a well-formed clip id.
function CollectionArt.finished(itemId: string): boolean
	return CollectionArt.playableClip(itemId) ~= nil
end

-- The playable clip of `itemId` on `monsterId`'s rig for `role`, or nil (unknown item, another monster's rig, another role
-- or not uploaded yet).
function CollectionArt.forRole(itemId: string, monsterId: string, role: string): ClipArt?
	local clip = CollectionArt.playableClip(itemId)
	if clip and clip.monster == monsterId and clip.role == role then
		return clip
	end
	return nil
end

-- The ids still missing, for the lead's checklist.
function CollectionArt.pending(): { string }
	local out = {}
	for id in CLIPS do
		if not CollectionArt.finished(id) then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

return table.freeze(CollectionArt)
