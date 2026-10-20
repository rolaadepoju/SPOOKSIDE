--!strict
-- SPOOKSIDE display lettering (docs/ui/CUSTOM_FONT_FEASIBILITY.md): the image fallback for a
-- custom display typeface, which Roblox cannot load at runtime. Each hero word is a pre-drawn
-- image (tools/ui-art/lettering.mjs → assets/ui/lettering/, manifest lettering.json). Word faces
-- are white; a caller tints them with ImageColor3. Map signs (`baked`) carry their own colours.
--
-- The single registry for those images. Uploaded under RolaWorks (2026-10-15): the logo, TOP
-- KEEPERS, THE BELL!, THROUGH THE GATE, the four monster names and NEW. Re-cut on letterforms v2
-- (2026-10-15), so pending again: PLAY, READY, PLAY NEXT, MASTERED, UNLOCKED, LOCKED. New and
-- pending: JUMP IN, JOIN NOW, YOU'RE IN, EQUIPPED, PICKED and the Crooked Suburb map sign.
--
-- Wired: TOP KEEPERS (Postmatch), the monster names and READY / JUMP IN (Monster Select), the Gate
-- Ticket's word (PLAY, READY, JOIN NOW, YOU'RE IN), PLAY NEXT (results), the EQUIPPED / PICKED /
-- READY stamps (Ink/Pieces.stamp) and the map sign (Presentation/Cinematic/MapTitle). An entry
-- whose id is 0 answers nil from `image`, so a caller keeps its TEMP_FONT text
-- (Shared/UX/Typography DISPLAY); the text is always the semantic label.
-- `node tools/ui-art/lettering.mjs --check` keeps the names, sizes and ids here in step with the
-- manifest; set an id here and in lettering.json together.

export type Entry = {
	name: string,
	text: string, -- what the image says (the TextLabel fallback and the accessible label)
	id: number, -- 0 = pending upload
	w: number, -- source pixels (2x art), as in lettering.json: w / h is the image's aspect
	h: number,
	baked: boolean?, -- carries its own colours: never tint it
}

local Lettering = {}

local ENTRIES: { Entry } = {
	{ name = "logo_spookside", text = "SPOOKSIDE", id = 132800388998823, w = 972, h = 195 },
	{ name = "button_play", text = "PLAY", id = 129034932646206, w = 555, h = 225 },
	{ name = "button_ready", text = "READY", id = 90189030103048, w = 698, h = 225 },
	{ name = "button_play_next", text = "PLAY NEXT", id = 98290190668927, w = 855, h = 180 },
	{ name = "button_jump_in", text = "JUMP IN", id = 99815257495570, w = 796, h = 225 },
	{ name = "button_join_now", text = "JOIN NOW", id = 86225181747667, w = 900, h = 206 },
	{ name = "button_youre_in", text = "YOU'RE IN", id = 135581727418758, w = 889, h = 206 },
	{ name = "result_top_keepers", text = "TOP KEEPERS", id = 140022497773489, w = 1007, h = 173 },
	{ name = "result_the_bell", text = "THE BELL!", id = 94691052042905, w = 965, h = 225 },
	{
		name = "result_through_the_gate",
		text = "THROUGH THE GATE",
		id = 138127270556320,
		w = 1012,
		h = 120,
	},
	{ name = "monster_werewolf", text = "WEREWOLF", id = 121924864215392, w = 1016, h = 206 },
	{ name = "monster_witch", text = "WITCH", id = 89757304106104, w = 599, h = 206 },
	{ name = "monster_ghost", text = "GHOST", id = 76996773760549, w = 661, h = 206 },
	{ name = "monster_skeleton", text = "SKELETON", id = 77881922716233, w = 939, h = 206 },
	{ name = "stamp_mastered", text = "MASTERED", id = 139731435359758, w = 741, h = 158 },
	{ name = "stamp_unlocked", text = "UNLOCKED", id = 118386613311106, w = 737, h = 158 },
	{ name = "stamp_locked", text = "LOCKED", id = 81133064571410, w = 568, h = 158 },
	{ name = "stamp_new", text = "NEW", id = 89674445444144, w = 338, h = 158 },
	{ name = "stamp_equipped", text = "EQUIPPED", id = 87592355181834, w = 694, h = 158 },
	{ name = "stamp_picked", text = "PICKED", id = 133937590676145, w = 517, h = 158 },
	{
		name = "map_crooked_suburb",
		text = "THE CROOKED SUBURB",
		id = 140149712151460,
		w = 971,
		h = 246,
		baked = true,
	},
	{
		name = "map_last_train",
		text = "THE LAST TRAIN",
		id = 90203340745074,
		w = 711,
		h = 257,
		baked = true,
	},
}

local byName: { [string]: Entry } = {}
local byText: { [string]: Entry } = {}
for _, entry in ENTRIES do
	table.freeze(entry)
	byName[entry.name] = entry
	if not entry.baked and not byText[entry.text] then
		byText[entry.text] = entry
	end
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

-- The word lettering that says `text` in any case ("Ready" finds READY), if there is one. Map
-- signs are not words: ask `forMap`.
function Lettering.forWord(text: string): Entry?
	return byText[string.upper(text)]
end

-- A map's title sign (`map_<mapId>`), if one is drawn.
function Lettering.forMap(mapId: string): Entry?
	return byName["map_" .. mapId]
end

return table.freeze(Lettering)
