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
}

-- The Midnight Mail pass emotes: their ids are recorded in ONE place, Catalog/PassArt.CLIPS (assets/skin_manifests/
-- pass_clips_upload.json lists the files); an empty id plays nothing, like an unuploaded clip here.
for itemId, art in PassArt.CLIPS do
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
