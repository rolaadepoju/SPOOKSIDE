--!strict
-- The ONE place the Midnight Mail pass art is registered (assets/skin_manifests/pass_skins_upload.json and
-- pass_clips_upload.json list every file to upload; this table is where the lead records the result).
--
--   SKINS[itemId]  the MonsterSkins template the fitted skin wears. The art is AUTHORED (Blender) and not uploaded: set
--                  `final = true` ONLY after the template is assembled from the uploaded Images / FBX and sits in
--                  assets/skins/<template>.rbxmx (the static UI check refuses a final skin without that file). The catalog row
--                  is then FINAL with previewRef = template; until then it is AUTHORED and CosmeticReadiness says not finished.
--   CLIPS[itemId]  the Animation the emote / READY animation / result pose plays. Paste the Animation id Studio gave
--                  ("rbxassetid://<digits>") into `id`; an empty id means "not uploaded yet" and the catalog row stays PLANNED.
--                  Never invent an id. Emote clips are picked up by Presentation/EmoteClips (the Hub emote wheel); READY and
--                  result-pose clips are read by the same registry through PassArt.clip when their equip hooks land.
--
-- Pure data, no engine and no requires (the catalog reads it while it is built), so a template name is written out here and the
-- specs prove it equals SkinTemplates.templateName(itemId).

export type SkinArt = { monster: string, template: string, final: boolean }
export type ClipRole = "emote" | "ready" | "result"
export type ClipArt = {
	monster: string, -- the rig the clip is authored for
	role: ClipRole,
	id: string, -- "rbxassetid://<digits>" once uploaded; "" until then
	seconds: number, -- authored length (emotes stop early if the player moves)
	loop: boolean, -- the authored loop flag (READY and result poses loop; emotes play once)
}

local SKINS: { [string]: SkinArt } = {
	mm_skin_dead_letter_clerk = {
		monster = "witch",
		template = "SS_Mm_Skin_Dead_Letter_Clerk_FBX",
		final = true,
	},
	mm_skin_parcel_post = {
		monster = "skeleton",
		template = "SS_Mm_Skin_Parcel_Post_FBX",
		final = true,
	},
	mm_skin_lost_letter = {
		monster = "ghost",
		template = "SS_Mm_Skin_Lost_Letter_FBX",
		final = true,
	},
	mm_skin_night_courier = {
		monster = "werewolf",
		template = "SS_Mm_Skin_Night_Courier_FBX",
		final = true,
	},
	mm_skin_special_handling = {
		monster = "vampire",
		template = "SS_Mm_Skin_Special_Handling_FBX",
		final = true,
	},
	mm_skin_airmail = { monster = "mummy", template = "SS_Mm_Skin_Airmail_FBX", final = true },
	mm_skin_postage_paid = {
		monster = "werewolf",
		template = "SS_Mm_Skin_Postage_Paid_FBX",
		final = true,
	},
}

local CLIPS: { [string]: ClipArt } = {
	-- emotes (played once; Action)
	mm_emote_lick_and_stamp = {
		monster = "witch",
		role = "emote",
		id = "rbxassetid://113191329852443",
		seconds = 4.2,
		loop = false,
	},
	mm_emote_return_to_sender = {
		monster = "skeleton",
		role = "emote",
		id = "rbxassetid://90866973561605",
		seconds = 4.93,
		loop = false,
	},
	mm_emote_couriers_courtesy = {
		monster = "werewolf",
		role = "emote",
		id = "rbxassetid://79483935881133",
		seconds = 3.87,
		loop = false,
	},
	mm_emote_special_delivery = {
		monster = "ghost",
		role = "emote",
		id = "rbxassetid://106318555400989",
		seconds = 3.67,
		loop = false,
	},
	-- READY animations (loop; Action2)
	mm_ready_night_sorting = {
		monster = "skeleton",
		role = "ready",
		id = "rbxassetid://130935623379228",
		seconds = 2.0,
		loop = true,
	},
	mm_ready_final_delivery = {
		monster = "werewolf",
		role = "ready",
		id = "rbxassetid://93615508342053",
		seconds = 2.0,
		loop = true,
	},
	-- result poses (loop as a hold; Action2)
	mm_pose_signed_receipt = {
		monster = "witch",
		role = "result",
		id = "rbxassetid://123890305074305",
		seconds = 2.2,
		loop = true,
	},
	mm_pose_signed_sealed = {
		monster = "ghost",
		role = "result",
		id = "rbxassetid://85046174362384",
		seconds = 2.4,
		loop = true,
	},
	mm_pose_parcel_presented = {
		monster = "skeleton",
		role = "result",
		id = "rbxassetid://123473956123953",
		seconds = 2.0,
		loop = true,
	},
}

local PassArt = {}

PassArt.SKINS = table.freeze(SKINS)
PassArt.CLIPS = table.freeze(CLIPS)

-- A well-formed Animation asset id (never an arbitrary string).
function PassArt.validId(id: string): boolean
	return string.match(id, "^rbxassetid://%d+$") ~= nil
		and string.match(id, "^rbxassetid://0+$") == nil
end

function PassArt.skin(itemId: string): SkinArt?
	return SKINS[itemId]
end

function PassArt.clip(itemId: string): ClipArt?
	return CLIPS[itemId]
end

-- The clip only when it has a real, well-formed id (nil = nothing to play yet).
function PassArt.playableClip(itemId: string): ClipArt?
	local clip = CLIPS[itemId]
	if clip and PassArt.validId(clip.id) then
		return clip
	end
	return nil
end

-- Whether the registry holds everything the item needs: a final skin template, or a well-formed clip id.
function PassArt.finished(itemId: string): boolean
	local skin = SKINS[itemId]
	if skin then
		return skin.final
	end
	return PassArt.playableClip(itemId) ~= nil
end

-- Every item id the registry covers, sorted (the specs check each is a real PASS item of the same monster).
function PassArt.itemIds(): { string }
	local out = {}
	for id in SKINS do
		table.insert(out, id)
	end
	for id in CLIPS do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

-- The ids still missing, for the lead's checklist (`skin` / `clip`).
function PassArt.pending(): { string }
	local out = {}
	for _, id in PassArt.itemIds() do
		if not PassArt.finished(id) then
			table.insert(out, id)
		end
	end
	return out
end

return table.freeze(PassArt)
