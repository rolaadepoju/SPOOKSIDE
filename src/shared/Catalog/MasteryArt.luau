--!strict
-- The ONE place the Monster Mastery clips are registered (assets/skin_manifests/mastery_clips_upload.json lists every file and
-- its uploaded Animation id; tools/tests/ui-static-checks.mjs proves each id below equals the manifest's assetId). Same shape and
-- role as Catalog/PassArt.CLIPS, for the four animated rungs of the Mastery ladder (LaunchCatalog LADDER):
--
--   candle 2  `<monster>_emote_mastery`  emote       played by the Hub emote wheel (Presentation/EmoteClips, EmoteController)
--   candle 5  `<monster>_pose_mastery`   result pose the podium figure and the Locker / Monster Select result pose
--   candle 6  `<monster>_idle_mastery`   social idle the idle loop of the player's own Hub social body
--   candle 9  `<monster>_ready_mastery`  READY anim  the READY clip of the hero preview (Monster Select, Locker)
--   candle 10 `<monster>_pose_mastered`  result pose the MASTERED pose (same players as candle 5)
--
-- A rung is FINAL in the catalog exactly when its well-formed id is registered here (MasteryArt.finished). Every row is an
-- RolaWorks Animation, uploaded 2026-10-20. Never invent an id: an empty id means "not uploaded yet" and plays nothing.
-- Pure data, no engine and no requires (the catalog reads it while it is built).

export type ClipRole = "emote" | "result" | "idle" | "ready"
export type ClipArt = {
	monster: string, -- the rig the clip is authored for
	role: ClipRole,
	id: string, -- "rbxassetid://<digits>" once uploaded; "" until then
	seconds: number, -- authored length (an emote stops early if the player moves)
	loop: boolean, -- the authored loop flag (everything but the emote loops)
}

-- The catalog kind each role belongs to, and the suffix of the item id.
local KIND_OF_ROLE: { [string]: string } = {
	emote = "emote",
	result = "resultPose",
	idle = "socialIdle",
	ready = "readyAnim",
}
local ROLE_OF_KIND: { [string]: ClipRole } = {
	emote = "emote",
	resultPose = "result",
	socialIdle = "idle",
	readyAnim = "ready",
}

-- The Player attributes the server publishes the player's verified equipped social idle / READY animation / result pose under
-- (Meta/CosmeticLook.clipsOf); the clients read the same names to find which registered clip to play.
local CLIP_ATTRIBUTES: { [string]: string } = {
	socialIdle = "ss_idle",
	readyAnim = "ss_ready",
	resultPose = "ss_pose",
}

local CLIPS: { [string]: ClipArt } = {
	-- emotes (candle 2; played once; Action)
	werewolf_emote_mastery = {
		monster = "werewolf",
		role = "emote",
		id = "rbxassetid://127407858650405",
		seconds = 4,
		loop = false,
	},
	witch_emote_mastery = {
		monster = "witch",
		role = "emote",
		id = "rbxassetid://130574582329043",
		seconds = 4.13,
		loop = false,
	},
	ghost_emote_mastery = {
		monster = "ghost",
		role = "emote",
		id = "rbxassetid://82129716397649",
		seconds = 4.13,
		loop = false,
	},
	skeleton_emote_mastery = {
		monster = "skeleton",
		role = "emote",
		id = "rbxassetid://103791632748144",
		seconds = 4.4,
		loop = false,
	},
	vampire_emote_mastery = {
		monster = "vampire",
		role = "emote",
		id = "rbxassetid://136811726501982",
		seconds = 4.13,
		loop = false,
	},
	mummy_emote_mastery = {
		monster = "mummy",
		role = "emote",
		id = "rbxassetid://134803446659567",
		seconds = 4.13,
		loop = false,
	},
	patchwork_emote_mastery = {
		monster = "patchwork",
		role = "emote",
		id = "rbxassetid://135091859389101",
		seconds = 3.8,
		loop = false,
	},
	scarecrow_emote_mastery = {
		monster = "scarecrow",
		role = "emote",
		id = "rbxassetid://85075166623711",
		seconds = 4.07,
		loop = false,
	},
	gargoyle_emote_mastery = {
		monster = "gargoyle",
		role = "emote",
		id = "rbxassetid://138556105622693",
		seconds = 3.9,
		loop = false,
	},
	slime_emote_mastery = {
		monster = "slime",
		role = "emote",
		id = "rbxassetid://125453310655013",
		seconds = 3.53,
		loop = false,
	},
	-- result poses (candle 5; loop as a hold; Action2)
	werewolf_pose_mastery = {
		monster = "werewolf",
		role = "result",
		id = "rbxassetid://123834180646359",
		seconds = 2,
		loop = true,
	},
	witch_pose_mastery = {
		monster = "witch",
		role = "result",
		id = "rbxassetid://79770497962470",
		seconds = 2,
		loop = true,
	},
	ghost_pose_mastery = {
		monster = "ghost",
		role = "result",
		id = "rbxassetid://91739114219371",
		seconds = 2,
		loop = true,
	},
	skeleton_pose_mastery = {
		monster = "skeleton",
		role = "result",
		id = "rbxassetid://132714879834503",
		seconds = 2,
		loop = true,
	},
	vampire_pose_mastery = {
		monster = "vampire",
		role = "result",
		id = "rbxassetid://73348029955647",
		seconds = 2,
		loop = true,
	},
	mummy_pose_mastery = {
		monster = "mummy",
		role = "result",
		id = "rbxassetid://85346552691405",
		seconds = 2,
		loop = true,
	},
	patchwork_pose_mastery = {
		monster = "patchwork",
		role = "result",
		id = "rbxassetid://90831536368076",
		seconds = 2,
		loop = true,
	},
	scarecrow_pose_mastery = {
		monster = "scarecrow",
		role = "result",
		id = "rbxassetid://121366625048346",
		seconds = 2,
		loop = true,
	},
	gargoyle_pose_mastery = {
		monster = "gargoyle",
		role = "result",
		id = "rbxassetid://91332076222553",
		seconds = 2,
		loop = true,
	},
	slime_pose_mastery = {
		monster = "slime",
		role = "result",
		id = "rbxassetid://104882719311343",
		seconds = 2,
		loop = true,
	},
	-- social idles (candle 6; a calm lobby loop; Idle)
	werewolf_idle_mastery = {
		monster = "werewolf",
		role = "idle",
		id = "rbxassetid://90561631031355",
		seconds = 3.2,
		loop = true,
	},
	witch_idle_mastery = {
		monster = "witch",
		role = "idle",
		id = "rbxassetid://76959694460542",
		seconds = 3.4,
		loop = true,
	},
	ghost_idle_mastery = {
		monster = "ghost",
		role = "idle",
		id = "rbxassetid://129004508556621",
		seconds = 3.4,
		loop = true,
	},
	skeleton_idle_mastery = {
		monster = "skeleton",
		role = "idle",
		id = "rbxassetid://88523373322455",
		seconds = 3.4,
		loop = true,
	},
	vampire_idle_mastery = {
		monster = "vampire",
		role = "idle",
		id = "rbxassetid://109648586187751",
		seconds = 3.8,
		loop = true,
	},
	mummy_idle_mastery = {
		monster = "mummy",
		role = "idle",
		id = "rbxassetid://105757275059915",
		seconds = 3.6,
		loop = true,
	},
	patchwork_idle_mastery = {
		monster = "patchwork",
		role = "idle",
		id = "rbxassetid://73761659318061",
		seconds = 3.4,
		loop = true,
	},
	scarecrow_idle_mastery = {
		monster = "scarecrow",
		role = "idle",
		id = "rbxassetid://98371368876047",
		seconds = 3.6,
		loop = true,
	},
	gargoyle_idle_mastery = {
		monster = "gargoyle",
		role = "idle",
		id = "rbxassetid://128412123748722",
		seconds = 3.8,
		loop = true,
	},
	slime_idle_mastery = {
		monster = "slime",
		role = "idle",
		id = "rbxassetid://140475975356450",
		seconds = 3.6,
		loop = true,
	},
	-- READY animations (candle 9; loop; Action2)
	werewolf_ready_mastery = {
		monster = "werewolf",
		role = "ready",
		id = "rbxassetid://127340972298918",
		seconds = 1.8,
		loop = true,
	},
	witch_ready_mastery = {
		monster = "witch",
		role = "ready",
		id = "rbxassetid://104295725800567",
		seconds = 1.8,
		loop = true,
	},
	ghost_ready_mastery = {
		monster = "ghost",
		role = "ready",
		id = "rbxassetid://85832340191328",
		seconds = 1.6,
		loop = true,
	},
	skeleton_ready_mastery = {
		monster = "skeleton",
		role = "ready",
		id = "rbxassetid://108393000404264",
		seconds = 1.7,
		loop = true,
	},
	vampire_ready_mastery = {
		monster = "vampire",
		role = "ready",
		id = "rbxassetid://89687796936928",
		seconds = 1.6,
		loop = true,
	},
	mummy_ready_mastery = {
		monster = "mummy",
		role = "ready",
		id = "rbxassetid://95168709424640",
		seconds = 1.6,
		loop = true,
	},
	patchwork_ready_mastery = {
		monster = "patchwork",
		role = "ready",
		id = "rbxassetid://74305724098701",
		seconds = 1.6,
		loop = true,
	},
	scarecrow_ready_mastery = {
		monster = "scarecrow",
		role = "ready",
		id = "rbxassetid://138533100353264",
		seconds = 1.7,
		loop = true,
	},
	gargoyle_ready_mastery = {
		monster = "gargoyle",
		role = "ready",
		id = "rbxassetid://126662850096510",
		seconds = 1.6,
		loop = true,
	},
	slime_ready_mastery = {
		monster = "slime",
		role = "ready",
		id = "rbxassetid://84248810161716",
		seconds = 1.6,
		loop = true,
	},
	-- candle 10 `<monster>_pose_mastered`: the MASTERED result pose (uploaded 2026-10-20)
	werewolf_pose_mastered = {
		monster = "werewolf",
		role = "result",
		id = "rbxassetid://106444734253452",
		seconds = 2,
		loop = true,
	},
	witch_pose_mastered = {
		monster = "witch",
		role = "result",
		id = "rbxassetid://101984386968669",
		seconds = 2,
		loop = true,
	},
	ghost_pose_mastered = {
		monster = "ghost",
		role = "result",
		id = "rbxassetid://124222540799776",
		seconds = 2,
		loop = true,
	},
	skeleton_pose_mastered = {
		monster = "skeleton",
		role = "result",
		id = "rbxassetid://129797358324776",
		seconds = 2,
		loop = true,
	},
	vampire_pose_mastered = {
		monster = "vampire",
		role = "result",
		id = "rbxassetid://112092292567599",
		seconds = 2,
		loop = true,
	},
	mummy_pose_mastered = {
		monster = "mummy",
		role = "result",
		id = "rbxassetid://97325542875213",
		seconds = 2,
		loop = true,
	},
	patchwork_pose_mastered = {
		monster = "patchwork",
		role = "result",
		id = "rbxassetid://111109517739264",
		seconds = 2,
		loop = true,
	},
	scarecrow_pose_mastered = {
		monster = "scarecrow",
		role = "result",
		id = "rbxassetid://79472904266476",
		seconds = 2,
		loop = true,
	},
	gargoyle_pose_mastered = {
		monster = "gargoyle",
		role = "result",
		id = "rbxassetid://84031858193398",
		seconds = 2,
		loop = true,
	},
	slime_pose_mastered = {
		monster = "slime",
		role = "result",
		id = "rbxassetid://140150497371886",
		seconds = 2,
		loop = true,
	},
}

local MasteryArt = {}

MasteryArt.CLIPS = table.freeze(CLIPS)
MasteryArt.CLIP_ATTRIBUTES = table.freeze(CLIP_ATTRIBUTES)
MasteryArt.KIND_OF_ROLE = table.freeze(KIND_OF_ROLE)
MasteryArt.ROLE_OF_KIND = table.freeze(ROLE_OF_KIND)

-- A well-formed Animation asset id (never an arbitrary string).
function MasteryArt.validId(id: string): boolean
	return string.match(id, "^rbxassetid://%d+$") ~= nil
		and string.match(id, "^rbxassetid://0+$") == nil
end

function MasteryArt.clip(itemId: string): ClipArt?
	return CLIPS[itemId]
end

-- The clip only when it has a real, well-formed id (nil = nothing to play yet).
function MasteryArt.playableClip(itemId: string): ClipArt?
	local clip = CLIPS[itemId]
	if clip and MasteryArt.validId(clip.id) then
		return clip
	end
	return nil
end

-- Whether the registry holds everything the rung needs: a well-formed clip id.
function MasteryArt.finished(itemId: string): boolean
	return MasteryArt.playableClip(itemId) ~= nil
end

-- The playable clip of `itemId` on `monsterId`'s rig for `role`, or nil (unknown item, another monster's rig, another role
-- or not uploaded yet).
function MasteryArt.forRole(itemId: string, monsterId: string, role: ClipRole): ClipArt?
	local clip = MasteryArt.playableClip(itemId)
	if clip and clip.monster == monsterId and clip.role == role then
		return clip
	end
	return nil
end

-- Every item id the registry covers, sorted.
function MasteryArt.itemIds(): { string }
	local out = {}
	for id in CLIPS do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

-- The ids still missing, for the lead's checklist.
function MasteryArt.pending(): { string }
	local out = {}
	for _, id in MasteryArt.itemIds() do
		if not MasteryArt.finished(id) then
			table.insert(out, id)
		end
	end
	return out
end

return table.freeze(MasteryArt)
