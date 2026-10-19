--!strict
-- The Capture HUD's rects (docs/modes/TEAM_MODE_HUD_REQUIREMENTS.md §3, §6), in canvas pixels, over
-- the same safe-area rules as UX/UiLayout. The strip is [MY TEAM][clock][THEIR TEAM] top-centre
-- (my side always left), the pumpkin state pair sits under the two team plates, the state plate
-- (Last Stand / Sudden Death) under the clock, the prompt bottom-centre (on a phone above the
-- thumb buttons' row, left of them), the objective feed right under the Settings seal (hidden on a
-- phone), the rules card mid-screen. The actions and the Settings seal are the Keep HUD's own
-- (UiLayout.hud). Pure: nothing follows anything per frame.
--
-- The shoulder camera frames the carrier left of centre, so the held pumpkin rises through the
-- centre column under the strip: the centre column below the clock is kept clear and the slips that
-- would sit in it (state plate, banner) move right of centre while the local player carries
-- (`carry*`), exactly as UiLayout.hud does for the Keep slips.

local UiLayout = require(script.Parent.UiLayout)

local CaptureLayout = {}

export type Rect = UiLayout.Rect

export type Layout = {
	mine: Rect, -- my team plate (symbol, name, captures)
	clock: Rect,
	theirs: Rect,
	cardMine: Rect, -- the pumpkin state pair, under each team plate
	cardTheirs: Rect,
	plate: Rect, -- Last Stand / Sudden Death
	banner: Rect, -- capture / return / overtime banners (top-centre, ≤ 2 s)
	carryPlate: Rect, -- the same two, right of centre while carrying
	carryBanner: Rect,
	prompt: Rect, -- contextual prompt
	feed: Rect, -- objective feed (2 lines); w = 0 where it is hidden by default (phones)
	rules: Rect, -- the round-start rules card
	seal: Rect, -- the Settings seal (the Keep HUD's)
}

CaptureLayout.TEAM_W = 190
CaptureLayout.CLOCK_W = 150
CaptureLayout.PLATE_W = 420
CaptureLayout.PLATE_H = 84

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

-- Lays the Capture HUD out on `c`. `buttonScale` is the player's touch button size setting.
function CaptureLayout.hud(c: UiLayout.Canvas, buttonScale: number?): Layout
	local hud = UiLayout.hud(c, buttonScale)
	local mx = UiLayout.margins(c)
	local stripY = hud.you.y
	local teamW, clockW, gap = CaptureLayout.TEAM_W, CaptureLayout.CLOCK_W, 10
	local total = 2 * teamW + clockW + 2 * gap
	local x0 = (c.w - total) / 2
	local mine = rect(x0, stripY, teamW, 74)
	local clock = rect(x0 + teamW + gap, stripY + 3, clockW, 68)
	local theirs = rect(x0 + teamW + clockW + 2 * gap, stripY, teamW, 74)
	local rowY = stripY + 74 + 8
	-- Touch targets are not needed (nothing here is pressed), but P1 text stays readable.
	local cardH = math.max(60, 44 / c.s)
	local cardMine = rect(mine.x, rowY, teamW, cardH)
	local cardTheirs = rect(theirs.x, rowY, teamW, cardH)

	local belowY = rowY + cardH + 8
	-- Slips stay left of the right-thumb buttons on a phone.
	local slipRight = c.w - mx
	if hud.touch then
		for _, r in hud.touch do
			slipRight = math.min(slipRight, r.x - 12)
		end
	end
	local slipW = math.max(160, math.min(CaptureLayout.PLATE_W, slipRight - mx))
	local slipX = math.max(mx, math.min((c.w - slipW) / 2, slipRight - slipW))
	local plate = rect(slipX, belowY, slipW, CaptureLayout.PLATE_H)
	local banner = rect(slipX, belowY, slipW, 56)
	local carryX = c.w / 2 + UiLayout.CARRY_SLIP_GAP
	local carryW = math.max(140, math.min(300, slipRight - carryX))
	local carryPlate = rect(carryX, belowY, carryW, CaptureLayout.PLATE_H)
	local carryBanner = rect(carryX, belowY, carryW, 56)

	-- The prompt. Bottom-centre on a keyboard or gamepad, kept left of the action row; on a phone
	-- left of the right-thumb buttons and right of the thumbstick zone.
	local promptH = 56
	local promptRect: Rect
	if hud.touch then
		local leftmost = c.w
		local bottom = 0
		for _, r in hud.touch do
			leftmost = math.min(leftmost, r.x)
			bottom = math.max(bottom, r.y + r.h)
		end
		local left = math.max(mx, c.w * 0.4)
		local w = math.max(160, math.min(440, leftmost - 12 - left))
		promptRect =
			rect(math.max(mx, math.min(left, leftmost - 12 - w)), bottom - promptH, w, promptH)
	else
		local row = hud.actionRow :: { Rect }
		local right = row[1].x - 12
		local w = math.min(440, right - mx)
		local x = math.max(mx, math.min((c.w - w) / 2, right - w))
		promptRect = rect(x, row[1].y + row[1].h - promptH, w, promptH)
	end

	-- The feed: right, under the Settings seal. Phones hide it by default (the world markers and the
	-- banners already carry it).
	local feedW = if c.touch then 0 else 300
	local feed = rect(c.w - mx - 300, hud.seal.y + hud.seal.h + 8, feedW, 56)

	-- The rules card fills the free band between the pair row and the prompt (never over either);
	-- the screen shows as many of its lines as the height holds.
	local rulesW = math.min(560, slipRight - mx)
	local rulesTop = belowY + 8
	local rulesH = math.max(44, math.min(140, promptRect.y - 8 - rulesTop))
	local rules = rect(
		math.max(mx, math.min((c.w - rulesW) / 2, slipRight - rulesW)),
		rulesTop,
		rulesW,
		rulesH
	)

	return {
		mine = mine,
		clock = clock,
		theirs = theirs,
		cardMine = cardMine,
		cardTheirs = cardTheirs,
		plate = plate,
		banner = banner,
		carryPlate = carryPlate,
		carryBanner = carryBanner,
		prompt = promptRect,
		feed = feed,
		rules = rules,
		seal = hud.seal,
	}
end

-- Where a banner sits: under the state plate while one shows (when that fits above the prompt),
-- else in the plate's place. On a short phone the banner takes the plate's place for its two
-- seconds instead of stacking.
function CaptureLayout.bannerRect(layout: Layout, carrying: boolean, plateOn: boolean): Rect
	local plate = if carrying then layout.carryPlate else layout.plate
	local banner = if carrying then layout.carryBanner else layout.banner
	local stacked = { x = banner.x, y = plate.y + plate.h + 8, w = banner.w, h = banner.h }
	if not plateOn or stacked.y + stacked.h > layout.prompt.y - 4 then
		return banner
	end
	return stacked
end

-- True when a banner fits UNDER the state plate without touching the prompt.
function CaptureLayout.stackFits(layout: Layout, carrying: boolean): boolean
	local plate = if carrying then layout.carryPlate else layout.plate
	return CaptureLayout.bannerRect(layout, carrying, true).y > plate.y
end

-- The items the layout validation checks (UiLayout.problems): the permanent HUD pieces plus the
-- Keep HUD's own seal and actions. The transient slips (plate, banner, rules card, feed) are
-- listed in `slipItems` because they never show together with everything else.
function CaptureLayout.items(c: UiLayout.Canvas, layout: Layout): { UiLayout.Item }
	local hud = UiLayout.hud(c)
	local items: { UiLayout.Item } = {
		{ name = "my team", rect = layout.mine },
		{ name = "clock", rect = layout.clock },
		{ name = "their team", rect = layout.theirs },
		{ name = "my pumpkin", rect = layout.cardMine },
		{ name = "their pumpkin", rect = layout.cardTheirs },
		{ name = "prompt", rect = layout.prompt },
		{ name = "settings seal", rect = layout.seal, touch = true },
	}
	local row = hud.actionRow
	if row then
		for index, r in row do
			table.insert(items, { name = "action " .. index, rect = r })
		end
	end
	local touch = hud.touch
	if touch then
		for name, r in touch do
			table.insert(items, { name = name, rect = r, touch = true, minPoints = 58 })
		end
	end
	return items
end

-- The slips that show one at a time (the state plate with a banner under it when that fits, the
-- rules card, the feed), each checked against the permanent items.
function CaptureLayout.slipItems(layout: Layout, carrying: boolean): { { UiLayout.Item } }
	local plate = if carrying then layout.carryPlate else layout.plate
	local groups: { { UiLayout.Item } } = {
		{ { name = "state plate", rect = plate } },
		{ { name = "banner", rect = CaptureLayout.bannerRect(layout, carrying, false) } },
	}
	if CaptureLayout.stackFits(layout, carrying) then
		table.insert(groups, {
			{ name = "state plate", rect = plate },
			{
				name = "banner under plate",
				rect = CaptureLayout.bannerRect(layout, carrying, true),
			},
		})
	end
	table.insert(groups, { { name = "rules card", rect = layout.rules } })
	table.insert(groups, { { name = "feed", rect = layout.feed } })
	return groups
end

return table.freeze(CaptureLayout)
