--!strict
-- The clip table of the Hub emotes: catalog emote item id -> the uploaded Animation asset that plays
-- on the social body of the monster that owns it (Controllers/EmoteController). Pure data, no engine.
--
-- The server decides WHAT plays (emote.play: owned, equipped, social, rate-limited, then the social
-- body's `emt` attribute); the client only maps the item id to a clip. An item with no entry, or an
-- entry whose id is still empty, simply plays nothing (the server action still succeeds).
--
-- CLIP IDS ARE THE LEAD'S STEP. A KeyframeSequence cannot play by itself: open the built .rbxmx in
-- Studio, publish it as an Animation under RolaWorks and paste the resulting asset id below. Nothing
-- here is ever invented; an empty string means "not uploaded yet".
--
--   vampire_emote_coin  "Cape Flourish"  assets/skins_draft/anims/SS_Vampire_Emote_CapeFlourish.rbxmx
--                       built by tools/roblox/build-vampire-clips.mjs from the Blender action
--                       (tools/blender/vampire/build_emote_cape_flourish.py): 2.6 s, once, in place,
--                       Action priority, ends on the Idle pose. Markers: CapeFlare, BowStart, EarsPerk.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MasteryArt = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"):WaitForChild("MasteryArt")
)
local CollectionArt = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"):WaitForChild("CollectionArt")
)
local PassArt = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"):WaitForChild("PassArt")
)

export type Clip = {
	monster: string, -- the monster whose rig the clip is authored for
	id: string, -- "rbxassetid://<digits>" once uploaded; "" until then
	seconds: number, -- authored length (the client stops early if the player moves)
}

local CLIPS: { [string]: Clip } = {
	vampire_emote_coin = {
		monster = "vampire",
		-- RolaWorks Animation (assets/skin_manifests/vampire_assets.json), uploaded and verified 2026-10-16.
		id = "rbxassetid://103637463038748",
		seconds = 2.6,
	},
	werewolf_emote_coin = {
		monster = "werewolf",
		-- SS_Werewolf_Emote_MoonwardHowl, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://92036252971493",
		seconds = 3.4,
	},
	witch_emote_coin = {
		monster = "witch",
		-- SS_Witch_Emote_HatTipFlourish, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://117279654851044",
		seconds = 3.4,
	},
	ghost_emote_coin = {
		monster = "ghost",
		-- SS_Ghost_Emote_AlmostScaryBow, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://129562055928662",
		seconds = 3.53,
	},
	skeleton_emote_coin = {
		monster = "skeleton",
		-- SS_Skeleton_Emote_BoneRattleDance, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://72208806451110",
		seconds = 3.73,
	},
	mummy_emote_coin = {
		monster = "mummy",
		-- SS_Mummy_Emote_UnwindWave, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://74480240531238",
		seconds = 3.4,
	},
	patchwork_emote_coin = {
		monster = "patchwork",
		-- SS_Patchwork_Emote_ProudBow, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://130740655709955",
		seconds = 2.93,
	},
	scarecrow_emote_coin = {
		monster = "scarecrow",
		-- SS_Scarecrow_Emote_CrowCourtesy, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://102245354166388",
		seconds = 3.27,
	},
	gargoyle_emote_coin = {
		monster = "gargoyle",
		-- SS_Gargoyle_Emote_GrumpySalute, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://118963140567179",
		seconds = 2.6,
	},
	slime_emote_coin = {
		monster = "slime",
		-- SS_Slime_Emote_JellyWobble, RolaWorks Animation uploaded 2026-10-20 (presentation_clips_upload.json)
		id = "rbxassetid://113314348727767",
		seconds = 3,
	},
}

-- The Midnight Mail pass emotes: their ids are recorded in ONE place, Catalog/PassArt.CLIPS (assets/skin_manifests/
-- pass_clips_upload.json lists the files); an empty id plays nothing, like an unuploaded clip here.
for itemId, art in PassArt.CLIPS do
	if art.role == "emote" then
		CLIPS[itemId] = { monster = art.monster, id = art.id, seconds = art.seconds }
	end
end

-- The Monster Mastery candle-2 emotes: the same single registry, Catalog/MasteryArt.CLIPS (assets/skin_manifests/
-- mastery_clips_upload.json). Only the emote role belongs on the wheel; the other three roles are read by role below.
for itemId, art in MasteryArt.CLIPS do
	if art.role == "emote" then
		CLIPS[itemId] = { monster = art.monster, id = art.id, seconds = art.seconds }
	end
end

local EmoteClips = {}

-- A well-formed Animation asset id (never an arbitrary string).
function EmoteClips.validId(id: string): boolean
	return string.match(id, "^rbxassetid://%d+$") ~= nil
end

-- The playable clip for an emote item id on `monsterId`'s body, or nil (unknown item, another
-- monster's emote, or not uploaded yet).
function EmoteClips.get(itemId: string, monsterId: string): Clip?
	local clip = CLIPS[itemId]
	if not clip or clip.monster ~= monsterId or not EmoteClips.validId(clip.id) then
		return nil
	end
	return clip
end

-- The playable pass clip for ANY pass animation (emote, READY animation, result pose) on `monsterId`'s rig, or nil (unknown
-- item, another monster's rig, or not uploaded yet). READY and result-pose playback hooks read it by role.
function EmoteClips.passClip(itemId: string, monsterId: string, role: PassArt.ClipRole): Clip?
	local art = PassArt.playableClip(itemId)
	if not art or art.monster ~= monsterId or art.role ~= role then
		return nil
	end
	return { monster = art.monster, id = art.id, seconds = art.seconds }
end

-- The playable clip of ANY registered animation cosmetic (a pass piece, or a Monster Mastery rung) for `role` on
-- `monsterId`'s rig: "ready", "result" and "idle" are read by the READY / result-pose / social-idle players, "emote" by the
-- wheel. nil: unknown item, another monster's rig, another role, or not uploaded yet (the monster's own clip plays).
function EmoteClips.roleClip(itemId: string?, monsterId: string, role: MasteryArt.ClipRole): Clip?
	if typeof(itemId) ~= "string" then
		return nil
	end
	local mastery = MasteryArt.forRole(itemId, monsterId, role)
	if mastery then
		return { monster = mastery.monster, id = mastery.id, seconds = mastery.seconds }
	end
	-- The Monster Collection clips (Coin social idle, READY animation, result pose; Catalog/CollectionArt).
	local collection = CollectionArt.forRole(itemId, monsterId, role)
	if collection then
		return { monster = collection.monster, id = collection.id, seconds = collection.seconds }
	end
	if role == "idle" then
		return nil
	end
	return EmoteClips.passClip(itemId, monsterId, role)
end

-- Every item id the table knows (the specs check each one is a real catalog emote).
function EmoteClips.items(): { string }
	local out = {}
	for itemId in CLIPS do
		table.insert(out, itemId)
	end
	table.sort(out)
	return out
end

-- The table itself, for the specs.
EmoteClips.CLIPS = table.freeze(CLIPS)

return table.freeze(EmoteClips)
