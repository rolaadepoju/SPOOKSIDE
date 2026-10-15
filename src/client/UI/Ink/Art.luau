--!strict
-- The one runtime registry of SPOOKSIDE's authored UI textures (Midnight Paper & Ink). The PNGs are
-- drawn by tools/ui-art/generate.mjs into assets/ui/, listed with their 9-slice margins in
-- assets/ui/ui_art.json. Uploaded 2026-10-15 (Studio image upload, creator: the developer account
-- that owns RolaWorks). An id of 0 means pending: that caller keeps its TEMP Ink rendering
-- (Ink/Shapes frames, Ink/Icons frame glyphs, the Focus stroke mat).
--
-- To ship a texture: upload the PNG, put its id in assets/ui/ui_art.json AND here (same name, same
-- slice; tools/tests/ui-static-checks.mjs rule 12 fails if the two disagree). Nothing else changes:
-- Shapes, Icons, Focus, Feel, Motion and ActionCooldown ask this module and switch to the image the
-- moment an id is non-zero. No other module may name an rbxassetid for UI art.
--
-- Tints: "material" faces are drawn white and take the material colour through ImageColor3;
-- "plate" silhouettes take ink or scrim; "baked" textures carry their own colours.

local Art = {}

export type Name =
	"frame_panel_torn"
	| "frame_panel_plate"
	| "frame_sheet_night"
	| "button_plate_rest"
	| "button_plate_hover"
	| "button_plate_press"
	| "button_plate_disabled"
	| "button_plate_shadow"
	| "tab_index"
	| "tab_index_plate"
	| "slip_torn"
	| "stamp_frame"
	| "seal_wax"
	| "dial_candle_ring"
	| "focus_mat"
	| "glow_soft"
	| "overlay_paper_grain"
	| "wipe_ink"
	| "icon_locker"
	| "icon_rewards"
	| "icon_profile"
	| "icon_ranked"
	| "icon_settings"
	| "icon_grab"
	| "icon_dash"
	| "icon_flame"
	| "icon_candle"
	| "icon_bell"
	| "icon_lock"
	| "icon_check"
	| "icon_close"
	| "icon_back"
	| "reward_coin_icon"
	| "reward_coin_hero"
	| "reward_xp_icon"
	| "reward_xp_hero"
	| "reward_board"

export type Entry = { id: number, sliceCenter: Rect?, sliceScale: number }

-- id, then the 9-slice centre in source pixels (left, top, right, bottom) and the slice scale.
local function entry(
	id: number,
	left: number?,
	top: number?,
	right: number?,
	bottom: number?,
	scale: number?
): Entry
	return table.freeze({
		id = id,
		sliceCenter = if left
			then Rect.new(left, top :: number, right :: number, bottom :: number)
			else nil,
		sliceScale = scale or 1,
	})
end

-- Mirrors assets/ui/ui_art.json (one line per texture; rule 12 reads these lines).
local ENTRIES: { [string]: Entry } = {
	frame_panel_torn = entry(94174113076288, 48, 48, 208, 208, 0.5),
	frame_panel_plate = entry(82015307347697, 48, 48, 208, 208, 0.5),
	frame_sheet_night = entry(83356566160965, 48, 48, 208, 208, 0.5),
	button_plate_rest = entry(98792989992072, 36, 36, 156, 92, 0.5),
	button_plate_hover = entry(116419570916641, 36, 36, 156, 92, 0.5),
	button_plate_press = entry(87079864879841, 36, 36, 156, 92, 0.5),
	button_plate_disabled = entry(83412327577322, 36, 36, 156, 92, 0.5),
	button_plate_shadow = entry(118704352251678, 36, 36, 156, 92, 0.5),
	tab_index = entry(107172711905724, 28, 30, 132, 84, 0.5),
	tab_index_plate = entry(122189846330706, 28, 30, 132, 84, 0.5),
	slip_torn = entry(133938262159597, 40, 36, 216, 92, 0.5),
	stamp_frame = entry(81553895924988, 28, 28, 164, 68, 0.5),
	seal_wax = entry(116024592660850),
	dial_candle_ring = entry(82372436729024),
	focus_mat = entry(80160622196603, 56, 56, 168, 104, 0.5),
	glow_soft = entry(99902538189242),
	overlay_paper_grain = entry(80053469450171),
	wipe_ink = entry(74582644811430),
	icon_locker = entry(114006945910772),
	icon_rewards = entry(79300812806778),
	icon_profile = entry(96061327150059),
	icon_ranked = entry(92438572051789),
	icon_settings = entry(75470034618349),
	icon_grab = entry(114413011559539),
	icon_dash = entry(128665462350775),
	icon_flame = entry(80774994396146),
	icon_candle = entry(119171548508398),
	icon_bell = entry(88625871919029),
	icon_lock = entry(102055678660886),
	icon_check = entry(136505688455743),
	icon_close = entry(119353536389762),
	icon_back = entry(139886373610364),
	-- Rendered prints (tools/blender/ui/build_reward_art.py, assets/ui/rewards/): uploaded under RolaWorks 2026-10-15.
	reward_coin_icon = entry(72738010784373),
	reward_coin_hero = entry(119529820583854),
	reward_xp_icon = entry(99281630924821),
	reward_xp_hero = entry(91446918911942),
	reward_board = entry(76903579765616, 200, 160, 824, 400, 0.5),
}

-- The paper grain overlay tiles at this canvas size (the manifest's `tile`).
Art.GRAIN_TILE = 128

function Art.entry(name: Name | string): Entry?
	return ENTRIES[name]
end

-- True once the texture is uploaded (its id is set).
function Art.ready(name: Name | string): boolean
	local found = ENTRIES[name]
	return found ~= nil and found.id > 0
end

-- The texture's content id, or nil while it is pending upload (callers keep their TEMP look).
function Art.image(name: Name | string): string?
	local found = ENTRIES[name]
	if found and found.id > 0 then
		return "rbxassetid://" .. tostring(found.id)
	end
	return nil
end

-- Points an ImageLabel or ImageButton at a texture (slice and all). Returns false when pending.
function Art.apply(target: ImageLabel | ImageButton, name: Name | string): boolean
	local image = Art.image(name)
	if not image then
		return false
	end
	local found = ENTRIES[name]
	-- ImageLabel and ImageButton share these properties (no common class declares them).
	local picture = target :: any
	picture.Image = image
	if found.sliceCenter then
		picture.ScaleType = Enum.ScaleType.Slice
		picture.SliceCenter = found.sliceCenter
		picture.SliceScale = found.sliceScale
	else
		picture.ScaleType = Enum.ScaleType.Stretch
	end
	return true
end

-- A new ImageLabel showing the texture, or nil while it is pending upload.
function Art.label(name: Name | string, parent: Instance?): ImageLabel?
	if not Art.ready(name) then
		return nil
	end
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	Art.apply(label, name)
	if parent then
		label.Parent = parent
	end
	return label
end

-- The paper grain over a paper face (tiled, ink-coloured, low alpha). Nothing while pending: the
-- TEMP faces stay flat rather than fake a grain from frames.
function Art.grain(face: GuiObject): ImageLabel?
	local label = Art.label("overlay_paper_grain")
	if not label then
		return nil
	end
	label.Name = "Grain"
	label.ScaleType = Enum.ScaleType.Tile
	label.TileSize = UDim2.fromOffset(Art.GRAIN_TILE, Art.GRAIN_TILE)
	label.ZIndex = face.ZIndex
	label.Parent = face
	return label
end

-- Every texture still pending upload (the runtime validation record lists these).
function Art.pending(): { string }
	local names = {}
	for name, found in ENTRIES do
		if found.id <= 0 then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

return table.freeze(Art)
