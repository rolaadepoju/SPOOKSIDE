--!strict
-- UX/IdentityDisplayView: the pure layout of the Curiosity Shop's PHYSICAL identity merchandise
-- (hanging title / nameplate tags, banner placards, badge seals) and of the bundle hero. Proves
-- which shop-kit piece stands for each kind, that premium rows get distinct trim (layers and a pinned
-- seal, not only a colour), that the words on a face are the real ones, that every real catalog
-- identity item and both launch bundles lay out, and that the camera frames what it is asked to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local IdentityStyles = require(Shared.Catalog.IdentityStyles)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local IdentityDisplayView = require(Shared.UX.IdentityDisplayView)
local ShopSceneView = require(Shared.UX.ShopSceneView)
local UiLayout = require(Shared.UX.UiLayout)

type Piece = IdentityDisplayView.Piece
type Layout = IdentityDisplayView.Layout

local KNOWN_SOURCES: { [string]: boolean } = { [""] = true }
for _, name in IdentityDisplayView.SOURCES do
	KNOWN_SOURCES[name] = true
end
for name in IdentityDisplayView.TAGS do
	KNOWN_SOURCES[name] = true
end

local function item(id: string): LaunchCatalog.Item
	return LaunchCatalog.DEFAULT.byId[id] :: LaunchCatalog.Item
end

local function pieceOf(id: string, owned: boolean?): Piece
	return IdentityDisplayView.pieceOfItem(item(id) :: any, owned)
end

local function find(layout: Layout, id: string): IdentityDisplayView.Part?
	for _, p in layout.parts do
		if p.id == id then
			return p
		end
	end
	return nil
end

local function count(layout: Layout, piece: string): number
	local n = 0
	for _, p in layout.parts do
		if p.piece == piece then
			n += 1
		end
	end
	return n
end

local function sane(layout: Layout, label: string)
	local seen: { [string]: boolean } = {}
	for _, p in layout.parts do
		Expect.truthy(KNOWN_SOURCES[p.source], label .. ": " .. p.id .. " uses an unknown mesh")
		Expect.truthy(p.w > 0 and p.h > 0 and p.t > 0, label .. ": " .. p.id .. " has a size")
		Expect.truthy(
			p.w == p.w and p.u == p.u and p.v == p.v,
			label .. ": " .. p.id .. " is a number"
		)
		Expect.falsy(seen[p.id], label .. ": duplicate part " .. p.id)
		seen[p.id] = true
		if p.face then
			Expect.truthy(p.face.canvasW >= 8 and p.face.canvasH >= 8, label .. " canvas")
		end
	end
end

return {
	["premium means Robux or bundle-only, never Coins, crate or earned"] = function()
		Expect.truthy(IdentityDisplayView.premium({ "ROBUX" }))
		Expect.truthy(IdentityDisplayView.premium({ "BUNDLE" }))
		Expect.falsy(IdentityDisplayView.premium({ "COINS", "CRATE" }))
		Expect.falsy(IdentityDisplayView.premium({ "PASS" }))
		Expect.falsy(IdentityDisplayView.premium(nil))
		Expect.truthy(pieceOf("banner_candlelight_patron").premium)
		Expect.falsy(pieceOf("title_gravedigger").premium)
		local row = IdentityDisplayView.pieceOfRow({
			id = "x",
			kind = "title",
			name = "X",
			previewRef = "style:whisper",
			acquire = "PREMIUM",
			owned = false,
			monsterId = "",
		})
		Expect.truthy(row.premium)
		Expect.equal(row.styleKey, "whisper")
		Expect.equal(row.monsterId, nil)
	end,

	["a title hangs on a tag from the rail with its own text and ink"] = function()
		local layout =
			IdentityDisplayView.single(pieceOf("title_pumpkin_whisperer"), "Rola") :: Layout
		sane(layout, "title")
		local tag = find(layout, "title_pumpkin_whisperer") :: IdentityDisplayView.Part
		Expect.equal(tag.piece, "tag")
		Expect.equal(tag.source, "SHOP_TagRail_Tag4")
		local face = tag.face :: IdentityDisplayView.Face
		Expect.equal(face.role, "title")
		Expect.equal(face.text, "Pumpkin Whisperer")
		Expect.truthy(face.italic, "a whisper title is a margin note")
		Expect.equal(count(layout, "rail"), 1)
		local rail = find(layout, "title_pumpkin_whisperer:rail") :: IdentityDisplayView.Part
		Expect.near(rail.scale, tag.scale, 0.0001, "the rail is the kit's own, at the tag's scale")
		Expect.truthy(rail.w > tag.w * 3, "the rail runs off both sides of the tag")
		Expect.equal(count(layout, "seal"), 0, "a Coin title has no wax seal")
		Expect.falsy(layout.warm)
		Expect.near(tag.h / tag.w, 1.06 / 2.0, 0.001, "the tag keeps its proportions")
	end,

	["a nameplate is the viewer's own name on a tag shaped by its recipe"] = function()
		local seen: { [string]: boolean } = {}
		for id, row in LaunchCatalog.DEFAULT.byId do
			if row.kind == "nameplate" then
				local piece = pieceOf(id)
				local layout = IdentityDisplayView.single(piece, "Wren") :: Layout
				sane(layout, id)
				local tag = find(layout, id) :: IdentityDisplayView.Part
				Expect.equal((tag.face :: IdentityDisplayView.Face).text, "Wren", id)
				Expect.equal((tag.face :: IdentityDisplayView.Face).role, "nameplate")
				seen[tag.source] = true
			end
		end
		local kinds = 0
		for _ in seen do
			kinds += 1
		end
		Expect.truthy(kinds >= 3, "the plate shapes pick different tags")
		Expect.equal(
			(
				(IdentityDisplayView.single(
					pieceOf("nameplate_ink_stain"),
					""
				) :: Layout).parts[2].face :: IdentityDisplayView.Face
			).text,
			"Keeper",
			"an empty name falls back"
		)
	end,

	["a banner is the ticket as a placard pinned to the rod, with a mock profile card"] = function()
		local layout = IdentityDisplayView.single(pieceOf("banner_lantern_row"), "Wren") :: Layout
		sane(layout, "banner")
		local board = find(layout, "banner_lantern_row") :: IdentityDisplayView.Part
		Expect.equal(board.piece, "ticket")
		Expect.equal(board.source, "SHOP_Ticket")
		local face = board.face :: IdentityDisplayView.Face
		Expect.equal(face.role, "banner")
		Expect.equal(face.text, "Wren")
		Expect.equal(face.sub, "YOUR PROFILE")
		Expect.equal(face.styleKey, "lantern_row")
		Expect.equal(count(layout, "tag"), 2, "two pins")
		Expect.near(board.w / board.h, 5.6 / 2.1, 0.01)
	end,

	["a badge is a collectible card with the wax seal on its seal stub"] = function()
		local layout = IdentityDisplayView.single(pieceOf("badge_crooked_key"), "Wren") :: Layout
		sane(layout, "badge")
		local card = find(layout, "badge_crooked_key") :: IdentityDisplayView.Part
		local seal = find(layout, "badge_crooked_key:seal") :: IdentityDisplayView.Part
		Expect.equal(card.source, "SHOP_Ticket")
		Expect.equal(seal.source, "SHOP_WaxSeal")
		Expect.truthy(seal.u > card.u, "the seal sits on the viewer's right stub")
		Expect.truthy(seal.d < card.d, "the seal is pressed on the front of the card")
		local face = seal.face :: IdentityDisplayView.Face
		Expect.equal(face.role, "badge")
		Expect.equal(face.mark, "key")
		Expect.equal(face.ink, "silver")
		Expect.equal((card.face :: IdentityDisplayView.Face).sub, "BADGE")
	end,

	["premium rows get a second layer, a pinned wax seal and a warm light"] = function()
		for _, id in
			{
				"title_candlelight_patron",
				"nameplate_candlelight_patron",
				"banner_candlelight_patron",
				"badge_candlelight_patron",
			}
		do
			local layout = IdentityDisplayView.single(pieceOf(id), "Wren") :: Layout
			sane(layout, id)
			Expect.truthy(layout.warm, id .. " is lit warm")
			Expect.truthy(find(layout, id .. ":back") ~= nil, id .. " has a second layer behind")
			Expect.truthy(find(layout, id .. ":seal") ~= nil, id .. " has a seal")
		end
		local plain = IdentityDisplayView.single(pieceOf("banner_lantern_row"), "Wren") :: Layout
		Expect.equal(find(plain, "banner_lantern_row:back"), nil)
		Expect.equal(find(plain, "banner_lantern_row:seal"), nil)
		-- The backing layer is behind the front one.
		local layout = IdentityDisplayView.single(pieceOf("title_candlelight_patron"), "") :: Layout
		local back = find(layout, "title_candlelight_patron:back") :: IdentityDisplayView.Part
		local front = find(layout, "title_candlelight_patron") :: IdentityDisplayView.Part
		Expect.truthy(back.d > front.d)
		Expect.truthy(back.w > front.w)
	end,

	["every identity item in the catalog lays out"] = function()
		local total = 0
		for id, row in LaunchCatalog.DEFAULT.byId do
			if IdentityDisplayView.isIdentityKind(row.kind) then
				total += 1
				local layout = IdentityDisplayView.single(pieceOf(id), "Wren")
				Expect.truthy(layout ~= nil, id)
				sane(layout :: Layout, id)
				local shot = IdentityDisplayView.shot(layout :: Layout, id, 1.6)
				Expect.truthy(shot.distance > 1 and shot.distance < 80, id .. " frames")
				Expect.truthy(shot.distance == shot.distance)
			end
		end
		Expect.truthy(total > 40, "the whole identity catalog was exercised")
		-- A skin and an emote are not merchandise on a tag.
		Expect.equal(IdentityDisplayView.single(pieceOf("vampire_skin_premium"), "Wren"), nil)
		Expect.falsy(IdentityDisplayView.isIdentityKind("skin"))
	end,

	["every recipe key a display tints with is a style key or a fixed palette key"] = function()
		for key in IdentityStyles.NAMEPLATES do
			local layout = IdentityDisplayView.single({
				id = "nameplate_" .. key,
				kind = "nameplate",
				name = key,
				styleKey = key,
				premium = false,
				owned = false,
			}, "Wren") :: Layout
			sane(layout, key)
		end
		for key in IdentityStyles.BADGES do
			local layout = IdentityDisplayView.single({
				id = "badge_" .. key,
				kind = "badge",
				name = key,
				styleKey = key,
				premium = false,
				owned = false,
			}, "Wren") :: Layout
			sane(layout, key)
		end
		for key in IdentityStyles.BANNERS do
			local layout = IdentityDisplayView.single({
				id = "banner_" .. key,
				kind = "banner",
				name = key,
				styleKey = key,
				premium = false,
				owned = false,
			}, "Wren") :: Layout
			sane(layout, key)
		end
	end,

	["the tags hang a little crooked, the same way every time"] = function()
		Expect.equal(
			IdentityDisplayView.lean("title_gravedigger"),
			IdentityDisplayView.lean("title_gravedigger")
		)
		for _, id in { "a", "title_night_owl", "banner_tea_stain", "badge_paper_moth" } do
			local lean = IdentityDisplayView.lean(id)
			Expect.truthy(lean >= -3 and lean <= 3, id)
		end
	end,

	-- Bundles -------------------------------------------------------------------------------------
	["Candlelight Collection lays out as banner behind, tags beside, seal in front, a card each"] = function()
		local bundle = BundleCatalog.get("candlelight_patron") :: BundleCatalog.Bundle
		local pieces: { Piece } = {}
		for _, id in bundle.items do
			table.insert(pieces, pieceOf(id, id == "title_candlelight_patron"))
		end
		local layout = IdentityDisplayView.bundle(pieces, "Wren", nil)
		sane(layout, "patron")
		Expect.equal(layout.figure, nil, "no monster in this bundle")
		Expect.truthy(layout.warm)
		Expect.equal(count(layout, "stage"), 1)
		local cards = 0
		for _, p in layout.parts do
			if string.sub(p.id, -5) == ":card" then
				cards += 1
				local face = p.face :: IdentityDisplayView.Face
				Expect.equal(face.role, "card")
				local owned = p.id == "title_candlelight_patron:card"
				Expect.equal(face.stamp, if owned then "OWNED" else nil, p.id)
			end
		end
		Expect.equal(cards, #bundle.items)
		local banner = find(layout, "banner_candlelight_patron") :: IdentityDisplayView.Part
		local title = find(layout, "title_candlelight_patron") :: IdentityDisplayView.Part
		local plate = find(layout, "nameplate_candlelight_patron") :: IdentityDisplayView.Part
		local seal = find(layout, "badge_candlelight_patron:seal") :: IdentityDisplayView.Part
		Expect.truthy(title.u > banner.u and plate.u < banner.u, "tags flank the banner")
		Expect.truthy(seal.d < banner.d, "the seal is in front of the banner")
		Expect.equal(layout.targets.badge_candlelight_patron, "badge_candlelight_patron:seal")
		for _, id in bundle.items do
			Expect.truthy(layout.targets[id] ~= nil, id .. " can be focused")
		end
	end,

	["Vampire Spotlight stands the skin's monster in the middle with the title beside"] = function()
		local bundle = BundleCatalog.get("vampire_spotlight") :: BundleCatalog.Bundle
		local pieces: { Piece } = {}
		for _, id in bundle.items do
			table.insert(pieces, pieceOf(id))
		end
		local layout = IdentityDisplayView.bundle(pieces, "Wren", { w = 10.6, ground = 1.06 })
		sane(layout, "spotlight")
		local figure = layout.figure :: IdentityDisplayView.Figure
		Expect.equal(figure.u, 0)
		Expect.near(figure.height, 3.4, 0.001)
		Expect.truthy(
			find(layout, "banner_spotlight_curtain_call") ~= nil,
			"the house frame hangs behind"
		)
		local title = find(layout, "title_spotlight_curtain_call") :: IdentityDisplayView.Part
		Expect.truthy(title.u > 1.2, "the title hangs beside the monster, not over it")
		Expect.equal(layout.targets.vampire_skin_premium, "figure")
		Expect.equal(layout.targets.vampire_emote_coin, "figure")
		local cards = 0
		for _, p in layout.parts do
			if string.sub(p.id, -5) == ":card" then
				cards += 1
			end
		end
		Expect.equal(cards, #bundle.items, "a card for every included piece")
		Expect.near(layout.stage.ground, 1.06 * (7.6 / 10.6), 0.001)
	end,

	["every bundle stage carries its packaging: a closed gift box, its lid and a parcel, on the floor"] = function()
		for _, bundleId in { "candlelight_patron", "vampire_spotlight" } do
			local bundle = BundleCatalog.get(bundleId) :: BundleCatalog.Bundle
			local pieces: { Piece } = {}
			for _, id in bundle.items do
				table.insert(pieces, pieceOf(id))
			end
			local layout = IdentityDisplayView.bundle(pieces, "Wren", { w = 10.6, ground = 1.06 })
			sane(layout, bundleId)
			local box = find(layout, "package") :: IdentityDisplayView.Part
			local lid = find(layout, "package:lid") :: IdentityDisplayView.Part
			local parcel = find(layout, "package:parcel") :: IdentityDisplayView.Part
			Expect.equal(box.source, "SHOP_Bundle_Box")
			Expect.equal(lid.source, "SHOP_Bundle_Box_Lid")
			Expect.equal(parcel.source, "SHOP_Parcel")
			-- the lid sits on the box, the box and parcel on the floor, nothing pulls the camera
			Expect.truthy(lid.v > box.v and lid.v - lid.h / 2 <= box.v + box.h / 2 + 0.05)
			Expect.near(box.v - box.h / 2, layout.stage.ground, 0.01)
			Expect.near(parcel.v - parcel.h / 2, layout.stage.ground, 0.01)
			Expect.falsy(box.frame or lid.frame or parcel.frame)
			Expect.equal(box.focusId, nil, "packaging is not a bundle piece")
		end
	end,

	["the place cards stand in front of the stage's velvet rope, on the floor"] = function()
		for _, bundleId in { "candlelight_patron", "vampire_spotlight" } do
			local bundle = BundleCatalog.get(bundleId) :: BundleCatalog.Bundle
			local pieces: { Piece } = {}
			for _, id in bundle.items do
				table.insert(pieces, pieceOf(id))
			end
			local stage = { w = 10.6, ground = 1.06 }
			local layout = IdentityDisplayView.bundle(pieces, "Wren", stage)
			local scale = layout.stage.scale
			local cards = 0
			for _, p in layout.parts do
				if string.sub(p.id, -5) == ":card" then
					cards += 1
					Expect.truthy(
						p.d < -IdentityDisplayView.ROPE_FRONT * scale - p.t,
						p.id .. " is in front of the rope"
					)
					Expect.truthy(p.v - p.h / 2 >= 0, p.id .. " does not sink through the floor")
					Expect.truthy(p.v - p.h / 2 < 0.1, p.id .. " stands on the floor")
				end
			end
			Expect.equal(cards, #bundle.items, bundleId)
		end
	end,

	["focus steps through the whole bundle then each piece, and wraps"] = function()
		local pieces = { pieceOf("title_candlelight_patron"), pieceOf("badge_candlelight_patron") }
		local list = IdentityDisplayView.focusList(pieces)
		Expect.equal(#list, 3)
		Expect.equal(list[1].id, nil)
		Expect.equal(list[1].label, "WHOLE BUNDLE")
		Expect.equal(list[2].id, "title_candlelight_patron")
		Expect.equal(IdentityDisplayView.stepFocus(1, 1, 3), 2)
		Expect.equal(IdentityDisplayView.stepFocus(3, 1, 3), 1)
		Expect.equal(IdentityDisplayView.stepFocus(1, -1, 3), 3)
		Expect.equal(IdentityDisplayView.stepFocus(2, -1, 3), 1)
		Expect.equal(IdentityDisplayView.stepFocus(1, 1, 0), 1)
	end,

	["the camera frames the focused prop and the whole arrangement inside the view"] = function()
		local bundle = BundleCatalog.get("candlelight_patron") :: BundleCatalog.Bundle
		local pieces: { Piece } = {}
		for _, id in bundle.items do
			table.insert(pieces, pieceOf(id))
		end
		local layout = IdentityDisplayView.bundle(pieces, "Wren", nil)
		local whole = IdentityDisplayView.shot(layout, nil, 1.8)
		local tanHalf = math.tan(math.rad(whole.fov / 2))
		for _, p in layout.parts do
			if p.frame then
				local halfH = whole.distance * tanHalf
				local halfW = halfH * 1.8
				Expect.truthy(
					math.abs(p.v - whole.v) <= halfH + 0.01
						and math.abs(p.u - whole.u) <= halfW + 0.01,
					p.id .. " centre is inside the whole shot"
				)
			end
		end
		-- A focused piece is a closer shot than the whole bundle.
		for _, id in bundle.items do
			local part = IdentityDisplayView.focusPart(layout, id) :: string
			local close = IdentityDisplayView.shot(layout, part, 1.8)
			Expect.truthy(close.distance < whole.distance, id .. " zooms in")
		end
		Expect.equal(IdentityDisplayView.focusPart(layout, nil), nil)
		-- A narrower view stands back; a taller one does not.
		local narrow = IdentityDisplayView.shot(layout, nil, 0.9)
		Expect.truthy(narrow.distance > whole.distance)
	end,

	["a strip over the bottom of the view lifts the picture above it"] = function()
		local layout = IdentityDisplayView.single(pieceOf("title_night_owl"), "Wren") :: Layout
		local bare = IdentityDisplayView.shot(layout, "title_night_owl", 1.2, 0)
		local barred = IdentityDisplayView.shot(layout, "title_night_owl", 1.2, 0.3)
		Expect.near(barred.u, bare.u, 0.0001)
		Expect.truthy(barred.v < bare.v, "the camera looks lower, so the picture rides higher")
		Expect.truthy(barred.distance >= bare.distance)
		-- The picture's lower edge still clears the strip.
		local tanHalf = math.tan(math.rad(barred.fov / 2))
		local tag = find(layout, "title_night_owl") :: IdentityDisplayView.Part
		local halfView = barred.distance * tanHalf
		local bottomOfPicture = tag.v - tag.h / 2
		local stripTop = barred.v - halfView + 0.3 * 2 * halfView
		Expect.truthy(bottomOfPicture >= stripTop - 0.01, "above the strip")
	end,

	["the showcase has room on every device and never meets the controls"] = function()
		local view = ShopSceneView.build(nil, nil)
		for _, device in UiLayout.DEVICES do
			local c = UiLayout.canvasFor(device, 1)
			local l = ShopSceneView.layout(c, view)
			local full = ShopSceneView.showcaseRect(l)
			Expect.truthy(full.w * c.s >= 300, device.name .. " is wide enough")
			Expect.truthy(full.h * c.s >= 120, device.name .. " is tall enough")
			Expect.deepEqual(
				ShopSceneView.layoutProblems(c, l, "wardrobe"),
				{},
				device.name .. " wardrobe layout"
			)
			Expect.truthy(full.x + full.w <= l.slip.x, device.name .. " stays left of the slip")
			Expect.truthy(full.y >= l.subRail.y + l.subRail.h, device.name .. " is under the rail")
			Expect.truthy(full.y + full.h <= l.wardrobe.y, device.name .. " is above the wardrobe")
		end
	end,

	["a face straight ahead projects to the centre of the viewport"] = function()
		local x, y = IdentityDisplayView.project({ x = 0, y = 0, z = -10 }, 34, 800, 400)
		Expect.near(x :: number, 400, 0.001)
		Expect.near(y :: number, 200, 0.001)
		-- Up is toward the top of the screen, right toward the right.
		local rx, ry = IdentityDisplayView.project({ x = 1, y = 1, z = -10 }, 34, 800, 400)
		Expect.truthy((rx :: number) > 400 and (ry :: number) < 200)
	end,

	["the projection honours the field of view and the aspect"] = function()
		-- The top edge of a 90 degree view at unit depth is y = 1 (the screen's top).
		local _, top = IdentityDisplayView.project({ x = 0, y = 5, z = -5 }, 90, 800, 400)
		Expect.near(top :: number, 0, 0.001)
		-- A 2:1 view shows twice as much width as height: x = 2 at unit depth is the right edge.
		local right = IdentityDisplayView.project({ x = 10, y = 0, z = -5 }, 90, 800, 400)
		Expect.near(right :: number, 800, 0.001)
		-- A narrower field of view magnifies.
		local wide = IdentityDisplayView.project({ x = 1, y = 0, z = -10 }, 60, 800, 400)
		local tight = IdentityDisplayView.project({ x = 1, y = 0, z = -10 }, 30, 800, 400)
		Expect.truthy((tight :: number) > (wide :: number))
	end,

	["a point behind the camera does not project and hides its face"] = function()
		Expect.equal(IdentityDisplayView.project({ x = 0, y = 0, z = 3 }, 34, 800, 400), nil)
		local a = { x = -1, y = 1, z = -10 }
		local b = { x = 1, y = 1, z = -10 }
		local c = { x = -1, y = -1, z = -10 }
		local d = { x = 1, y = -1, z = -10 }
		Expect.truthy(IdentityDisplayView.faceRect(a, b, c, d, 34, 800, 400) ~= nil)
		local behind = { x = 1, y = -1, z = 2 }
		Expect.equal(IdentityDisplayView.faceRect(a, b, c, behind, 34, 800, 400), nil)
	end,

	["a face rectangle is centred, sized by distance and carries the roll"] = function()
		local function face(z: number, dropRight: number): IdentityDisplayView.Rect
			return IdentityDisplayView.faceRect(
				{ x = -2, y = 1, z = z },
				{ x = 2, y = 1 - dropRight, z = z },
				{ x = -2, y = -1, z = z },
				{ x = 2, y = -1 - dropRight, z = z },
				40,
				900,
				450
			) :: IdentityDisplayView.Rect
		end
		local near = face(-10, 0)
		Expect.near(near.x, 450, 0.001)
		Expect.near(near.y, 225, 0.001)
		Expect.near(near.w / near.h, 2, 0.001)
		Expect.near(near.rotation, 0, 0.001)
		Expect.near(face(-20, 0).w, near.w / 2, 0.01)
		-- A rolled face (right edge lower on screen) turns clockwise.
		Expect.truthy(face(-10, 1).rotation > 0)
		-- Pixels per world unit follow the height: a narrower view at the same height keeps the size.
		local square = IdentityDisplayView.faceRect(
			{ x = -2, y = 1, z = -10 },
			{ x = 2, y = 1, z = -10 },
			{ x = -2, y = -1, z = -10 },
			{ x = 2, y = -1, z = -10 },
			40,
			450,
			450
		) :: IdentityDisplayView.Rect
		Expect.near(square.h, near.h, 0.001)
		Expect.near(square.w, near.w, 0.001)
	end,

	["a single prop is capped well inside the showcase on every device"] = function()
		local view = ShopSceneView.build(nil, nil)
		local ids = { "title_night_owl", "title_candlelight_patron" }
		for id, row in LaunchCatalog.DEFAULT.byId do
			if row.kind == "banner" and #ids < 6 then
				table.insert(ids, id)
			end
		end
		for _, device in UiLayout.DEVICES do
			local c = UiLayout.canvasFor(device, 1)
			local rect = ShopSceneView.showcaseRect(ShopSceneView.layout(c, view))
			local aspect = rect.w / rect.h
			for _, id in ids do
				local row = LaunchCatalog.DEFAULT.byId[id]
				if row == nil or not IdentityDisplayView.isIdentityKind(row.kind) then
					continue
				end
				local layout = IdentityDisplayView.single(pieceOf(id), "Wren") :: Layout
				local shot = IdentityDisplayView.shot(layout, id, aspect, 0)
				local tanHalf = math.tan(math.rad(shot.fov / 2))
				local p = find(layout, id) :: IdentityDisplayView.Part
				local shareW = p.w / (2 * shot.distance * tanHalf * aspect)
				local shareH = p.h / (2 * shot.distance * tanHalf)
				Expect.truthy(
					shareW <= IdentityDisplayView.SINGLE_FILL_W + 0.03,
					id .. " on " .. device.name .. " is too wide: " .. tostring(shareW)
				)
				Expect.truthy(
					shareH <= IdentityDisplayView.SINGLE_FILL_H + 0.03,
					id .. " on " .. device.name .. " is too tall: " .. tostring(shareH)
				)
			end
		end
	end,

	["every shipped bundle whole shot keeps every framed corner in view and above the bar"] = function()
		for _, bundle in BundleCatalog.BUNDLES do
			local pieces: { Piece } = {}
			for _, id in bundle.items do
				table.insert(pieces, pieceOf(id))
			end
			local layout = IdentityDisplayView.bundle(pieces, "Wren", nil)
			for _, case in { { 1.6, 0.15 }, { 1.8, 0.12 }, { 1.2, 0.2 }, { 2.1, 0.15 } } do
				local aspect, inset = case[1], case[2]
				local shot = IdentityDisplayView.shot(layout, nil, aspect, inset)
				local loX, hiX, loY, hiY = IdentityDisplayView.viewExtent(shot, layout, aspect)
				local label = string.format("%s at %.1f / %.2f", bundle.id, aspect, inset)
				Expect.truthy(loX ~= nil and hiX ~= nil and loY ~= nil and hiY ~= nil, label)
				Expect.truthy(
					(loX :: number) >= -1 and (hiX :: number) <= 1,
					label .. ": inside the sides"
				)
				Expect.truthy((hiY :: number) <= 1, label .. ": below the top")
				Expect.truthy(
					(loY :: number) >= -1 + 2 * inset,
					label .. ": the place cards clear the bar"
				)
			end
		end
	end,
}
