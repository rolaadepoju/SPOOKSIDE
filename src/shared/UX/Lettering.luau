--!strict
-- SPOOKSIDE display lettering (docs/ui/CUSTOM_FONT_FEASIBILITY.md): the image fallback for a
-- custom display typeface, which Roblox cannot load at runtime. Each hero word is a pre-drawn
-- image (tools/ui-art/lettering.mjs → assets/ui/lettering/, manifest lettering.json). Faces are
-- white; a caller tints them with ImageColor3.
--
-- The single registry for those images. All 15 are uploaded under RolaWorks (2026-10-15, verified:
-- name, Image type, group creator, preload) but not wired into any screen yet; an entry whose id is
-- 0 answers nil from `image`, so a caller keeps its TEMP_FONT text (Shared/UX/Typography DISPLAY).
-- `node tools/ui-art/lettering.mjs --check` keeps the names here in step with the manifest; set an
-- id here and in lettering.json together.

export type Entry = {
	name: string,
	text: string, -- what the image says (the TextLabel fallback and the accessible label)
	id: number, -- 0 = pending upload; sizes (source pixels, 2x art) are in lettering.json
}

local Lettering = {}

local ENTRIES: { Entry } = {
	{ name = "logo_spookside", text = "SPOOKSIDE", id = 132800388998823 },
	{ name = "button_play", text = "PLAY", id = 134806521230666 },
	{ name = "button_ready", text = "READY", id = 73829762895344 },
	{ name = "button_play_next", text = "PLAY NEXT", id = 121441576818648 },
	{ name = "result_top_keepers", text = "TOP KEEPERS", id = 140022497773489 },
	{ name = "result_the_bell", text = "THE BELL!", id = 94691052042905 },
	{ name = "result_through_the_gate", text = "THROUGH THE GATE", id = 138127270556320 },
	{ name = "monster_werewolf", text = "WEREWOLF", id = 121924864215392 },
	{ name = "monster_witch", text = "WITCH", id = 89757304106104 },
	{ name = "monster_ghost", text = "GHOST", id = 76996773760549 },
	{ name = "monster_skeleton", text = "SKELETON", id = 77881922716233 },
	{ name = "stamp_mastered", text = "MASTERED", id = 130397981838045 },
	{ name = "stamp_unlocked", text = "UNLOCKED", id = 96052383823268 },
	{ name = "stamp_locked", text = "LOCKED", id = 111837766230609 },
	{ name = "stamp_new", text = "NEW", id = 89674445444144 },
}

local byName: { [string]: Entry } = {}
for _, entry in ENTRIES do
	table.freeze(entry)
	byName[entry.name] = entry
end
table.freeze(ENTRIES)

Lettering.ENTRIES = ENTRIES

function Lettering.get(name: string): Entry?
	return byName[name]
end

-- The uploaded image for `name`, or nil while it is pending upload (or unknown): the caller then
-- shows `text` in the TEMP display font.
function Lettering.image(name: string): string?
	local entry = byName[name]
	if not entry or entry.id == 0 then
		return nil
	end
	return "rbxassetid://" .. tostring(entry.id)
end

-- The registry entry for a launch monster's name lettering (`monster_<id>`), if there is one.
function Lettering.forMonster(monsterId: string): Entry?
	return byName["monster_" .. monsterId]
end

return table.freeze(Lettering)
