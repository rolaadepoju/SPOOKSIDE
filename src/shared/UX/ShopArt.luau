--!strict
-- The Curiosity Shop's authored 2D art registry: the Coin-pack cards, renders and icons drawn in
-- art/launch/monetization/coin_packs/ (docs: art/launch/monetization/README.md). This is the ONE
-- place a shop image id is written, like Ink/Art for the UI textures and Shared/Audio/SoundRegistry
-- for sound.
--
--   TEMP        none of these PNGs is uploaded yet, so every id is 0 and the shop keeps its TEMP look
--               (the 3D tray and the paper slip, no picture). `image` answers nil for an id of 0:
--               nothing renders a broken image, nothing is guessed.
--   Upload      the lead uploads each file under RolaWorks (Creator Hub > Assets > Images), then
--               pastes the Image id (the decal's asset id) into `id` below. `ShopArt.pending()`
--               lists exactly the files still to upload; tools/tests/ui-static-checks.mjs checks
--               that every listed file exists and that nothing else names a shop image id.
--   Prices      the art carries NO price, no Coins-per-Robux, no label: those are live text.
--   Only here   the shop screen and Presentation/Shop never name an rbxassetid; they ask this module.

local ShopArt = {}

export type Kind = "icon" | "card" | "render"
export type Entry = { file: string, id: number }

local DIR = "art/launch/monetization/coin_packs/"

-- id 0 = not uploaded yet. The `file` paths are relative to the repository root.
local COIN_PACKS: { [string]: { [string]: Entry } } = {
	POCKET = {
		icon = { file = DIR .. "icons/pocket_128.png", id = 122378856830934 },
		card = { file = DIR .. "pocket_card.png", id = 70635262516260 },
		render = { file = DIR .. "pocket_render.png", id = 79364205217024 },
	},
	POUCH = {
		icon = { file = DIR .. "icons/pouch_128.png", id = 118820811883121 },
		card = { file = DIR .. "pouch_card.png", id = 105420685952139 },
		render = { file = DIR .. "pouch_render.png", id = 84065790644379 },
	},
	STASH = {
		icon = { file = DIR .. "icons/stash_128.png", id = 80725011268037 },
		card = { file = DIR .. "stash_card.png", id = 97623042831170 },
		render = { file = DIR .. "stash_render.png", id = 101843858966588 },
	},
	HAUL = {
		icon = { file = DIR .. "icons/haul_128.png", id = 85117843198800 },
		card = { file = DIR .. "haul_card.png", id = 74091240510427 },
		render = { file = DIR .. "haul_render.png", id = 102342288179961 },
	},
	VAULT = {
		icon = { file = DIR .. "icons/vault_128.png", id = 126151970343181 },
		card = { file = DIR .. "vault_card.png", id = 125596630664991 },
		render = { file = DIR .. "vault_render.png", id = 75038973801453 },
	},
}

ShopArt.PACK_ORDER = table.freeze({ "POCKET", "POUCH", "STASH", "HAUL", "VAULT" })
ShopArt.KINDS = table.freeze({ "icon", "card", "render" })
ShopArt.COIN_PACKS = COIN_PACKS

local function entryOf(packId: string, kind: string): Entry?
	local pack = COIN_PACKS[packId]
	return if pack then pack[kind] else nil
end

-- The image content string for a pack's art, or nil while that file is not uploaded (id 0) or the
-- pack/kind is unknown. The caller keeps its TEMP look on nil.
function ShopArt.image(packId: string, kind: Kind): string?
	local entry = entryOf(packId, kind)
	if entry and entry.id > 0 then
		return "rbxassetid://" .. tostring(math.floor(entry.id))
	end
	return nil
end

-- The files still to upload, in pack order (repository-relative paths).
function ShopArt.pending(): { string }
	local out: { string } = {}
	for _, packId in ShopArt.PACK_ORDER do
		for _, kind in ShopArt.KINDS do
			local entry = entryOf(packId, kind)
			if entry and entry.id == 0 then
				table.insert(out, entry.file)
			end
		end
	end
	return out
end

-- Every listed file, uploaded or not (the static check proves each exists on disk).
function ShopArt.files(): { string }
	local out: { string } = {}
	for _, packId in ShopArt.PACK_ORDER do
		for _, kind in ShopArt.KINDS do
			local entry = entryOf(packId, kind)
			if entry then
				table.insert(out, entry.file)
			end
		end
	end
	return out
end

-- Problems with the table: a missing pack/kind, a bad id, a file listed twice.
function ShopArt.validate(): { string }
	local problems = {}
	local seenFiles: { [string]: boolean } = {}
	for _, packId in ShopArt.PACK_ORDER do
		for _, kind in ShopArt.KINDS do
			local entry = entryOf(packId, kind)
			if not entry then
				table.insert(problems, packId .. "." .. kind .. ": missing")
				continue
			end
			if entry.id < 0 or entry.id ~= math.floor(entry.id) then
				table.insert(problems, packId .. "." .. kind .. ": bad id")
			end
			if seenFiles[entry.file] then
				table.insert(problems, entry.file .. ": listed twice")
			end
			seenFiles[entry.file] = true
		end
	end
	return problems
end

for _, pack in COIN_PACKS do
	for _, entry in pack do
		table.freeze(entry)
	end
	table.freeze(pack)
end
table.freeze(COIN_PACKS)

return table.freeze(ShopArt)
