--!strict
-- Where the runtime UI's major pieces sit, as plain rectangles (docs/ui/FINAL_PASS_V1_1.md §5):
-- the Hub corner, Settings seal, Gate Ticket and its tabs; the Keep HUD strip, objective plaque,
-- action row and the phone's right-thumb buttons; monster select's hero, attack card, rail and
-- READY. The client screens place their frames from these rects, and the headless specs check the
-- same rects on desktop, 16:10 laptop, tablet, phone and TV canvases at every UI scale: nothing
-- overlaps, nothing leaves the safe area, touch targets keep their minimum size, and nothing sits
-- on the Roblox thumbstick zone or Jump button.
--
-- Units: canvas pixels (the 1080p reference canvas, UI/Kit.screen) inside the safe area
-- (ScreenGui.ScreenInsets = CoreUISafeInsets). `s` converts canvas pixels to device points.

local UiLayout = {}

export type Rect = { x: number, y: number, w: number, h: number }

export type Canvas = {
	w: number, -- safe area width in canvas pixels
	h: number,
	s: number, -- canvas pixel → device point
	touch: boolean, -- touch is the preferred input (on-screen buttons, larger targets)
	tv: boolean, -- ten-foot interface (TV-safe margins)
	originX: number, -- the safe area's top-left in device points
	originY: number,
	deviceW: number, -- the full viewport in device points
	deviceH: number,
}

export type Device = {
	name: string,
	w: number, -- viewport in device points
	h: number,
	insets: { left: number, top: number, right: number, bottom: number }, -- CoreUISafeInsets
	touch: boolean,
	tv: boolean,
}

-- Touch minimums in device points (UI_TOKENS_V1 §2) and the canvas fit (UI/Kit.screen).
UiLayout.TOUCH_MIN = 44
UiLayout.TAB_TUCK = 12 -- tab pixels hidden under the ticket's top edge
UiLayout.TOUCH_GAP = 14 -- between the phone's action buttons (FINAL_PASS_V1_1 §5)
UiLayout.REFERENCE_HEIGHT = 1080
UiLayout.FIT_MIN = 0.6
UiLayout.FIT_MAX = 1.25
UiLayout.SCALE_MIN = 0.8 -- the player's UI size setting
UiLayout.SCALE_MAX = 1.4
-- The action row's cooldown dial around each 22 px icon (FINAL_PASS_V1_1 §5: "cooldown ring 36").
UiLayout.ACTION_DIAL = 36
-- Action row plaques (Grab/Throw, the attack's own name, Dash): key cap 28 (Shift is the widest
-- cap), the dial, the word in 15 px caps (RATTLE APART is the longest attack name).
UiLayout.ACTION_ROW_WIDTHS = table.freeze({ 165, 228, 180 })

-- The canvas scale for a viewport height and the player's UI size setting (UI/Kit.screen).
function UiLayout.scale(viewportHeight: number, setting: number?): number
	local fit =
		math.clamp(viewportHeight / UiLayout.REFERENCE_HEIGHT, UiLayout.FIT_MIN, UiLayout.FIT_MAX)
	return fit * math.clamp(setting or 1, UiLayout.SCALE_MIN, UiLayout.SCALE_MAX)
end

-- Meaningful text never renders under MIN_TEXT_POINTS device points (UI_TOKENS_V1: 13 pt). A
-- role's canvas size is kept where it is already readable and raised on small fits (a phone's 0.6
-- canvas turns a 14 px label into 8.4 pt, so it becomes 22 px).
UiLayout.MIN_TEXT_POINTS = 13

function UiLayout.readablePx(px: number, s: number): number
	return math.max(px, math.ceil(UiLayout.MIN_TEXT_POINTS / math.max(s, 0.01)))
end

function UiLayout.canvasFor(device: Device, setting: number?): Canvas
	local s = UiLayout.scale(device.h, setting)
	local i = device.insets
	return {
		w = (device.w - i.left - i.right) / s,
		h = (device.h - i.top - i.bottom) / s,
		s = s,
		touch = device.touch,
		tv = device.tv,
		originX = i.left,
		originY = i.top,
		deviceW = device.w,
		deviceH = device.h,
	}
end

-- Test and validation devices (landscape; points as Roblox reports them).
UiLayout.DEVICES = table.freeze({
	{
		name = "desktop 16:9",
		w = 1920,
		h = 1080,
		insets = { left = 0, top = 58, right = 0, bottom = 0 },
		touch = false,
		tv = false,
	},
	{
		name = "laptop 16:10",
		w = 1280,
		h = 800,
		insets = { left = 0, top = 58, right = 0, bottom = 0 },
		touch = false,
		tv = false,
	},
	{
		name = "laptop 1366",
		w = 1366,
		h = 768,
		insets = { left = 0, top = 58, right = 0, bottom = 0 },
		touch = false,
		tv = false,
	},
	{
		name = "ultrawide",
		w = 2560,
		h = 1080,
		insets = { left = 0, top = 58, right = 0, bottom = 0 },
		touch = false,
		tv = false,
	},
	{
		name = "tablet 4:3",
		w = 1024,
		h = 768,
		insets = { left = 0, top = 58, right = 0, bottom = 20 },
		touch = true,
		tv = false,
	},
	{
		name = "phone 19.5:9",
		w = 844,
		h = 390,
		insets = { left = 47, top = 44, right = 47, bottom = 21 },
		touch = true,
		tv = false,
	},
	{
		name = "phone small",
		w = 667,
		h = 375,
		insets = { left = 0, top = 44, right = 0, bottom = 0 },
		touch = true,
		tv = false,
	},
	{
		-- Studio Device Simulator, iPhone 17 Pro landscape (measured: safe area 749 × 323 under
		-- the 58 pt top bar; Jump at 654, 233, 70 pt).
		name = "phone studio iPhone 17 Pro",
		w = 749,
		h = 381,
		insets = { left = 0, top = 58, right = 0, bottom = 0 },
		touch = true,
		tv = false,
	},
	{
		name = "TV 1080p",
		w = 1920,
		h = 1080,
		insets = { left = 0, top = 58, right = 0, bottom = 0 },
		touch = false,
		tv = true,
	},
} :: { Device })

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

-- Safe margins (FINAL_PASS_V1_1 §5): desktop 32, phone 16 pt, TV title-safe 96×54.
function UiLayout.margins(c: Canvas): (number, number)
	if c.tv then
		return 96, 54
	elseif c.touch then
		local m = math.max(16 / c.s, 16)
		return m, m
	end
	return 32, 24
end

-- A size in canvas pixels that is at least `points` device points.
local function atLeast(canvasPx: number, points: number, c: Canvas): number
	return math.max(canvasPx, points / c.s)
end

-- The Roblox thumbstick zone and Jump button (touch only), in canvas pixels. Approximations of
-- the default TouchGui (dynamic thumbstick: the lower-left of the screen; Jump: 70 pt at
-- (w-95, h-90) on small screens, 120 pt at (w-170, h-210) otherwise). The TouchGui sits in the
-- same CoreUISafeInsets area as our screens, so w and h are the safe area, not the viewport:
-- Studio's iPhone 17 Pro showed Jump at safe y 233 (323 - 90) under the 58 pt top bar, where the
-- viewport formula (381 - 90) missed it and the Gate Ticket covered the button.
function UiLayout.reserved(c: Canvas): { [string]: Rect }
	if not c.touch then
		return {}
	end
	local small = math.min(c.deviceW, c.deviceH) <= 500
	local jumpSize = if small then 70 else 120
	local safeW, safeH = c.w * c.s, c.h * c.s
	local jumpX = safeW - (if small then 95 else 170)
	local jumpY = safeH - (if small then 90 else 210)
	local function toCanvas(x: number, y: number, w: number, h: number): Rect
		return rect(x / c.s, y / c.s, w / c.s, h / c.s)
	end
	return {
		thumbstick = toCanvas(0, safeH * 0.45, safeW * 0.4, safeH * 0.55),
		jump = toCanvas(jumpX, jumpY, jumpSize, jumpSize),
	}
end

export type Hub = {
	corner: Rect,
	seal: Rect, -- Settings
	rewards: Rect, -- the Rewards seal, right of Settings (clear of its caption)
	ticket: Rect,
	tabs: { Rect },
	hints: Rect, -- the controller hint bar (gamepad only; w = 0 when there is no room)
	goal: Rect, -- the "Next goal" strip under the corner (w = 0 when a seal or the ticket needs the room)
	stubFraction: number,
	compact: boolean,
}

-- The Hub (HUB-SELECTED-final): your corner top-left with the Settings and Rewards seals, the Gate
-- Ticket (PLAY) bottom-right with its four index tabs (Locker · Shop · Mastery · Profile) riding
-- on its top edge. `tabCount` is 4 in the Hub and in THE YARD; the row stays right-aligned and
-- its tabs share the room the ticket gives them, so a fifth would still fit (down to the phone).
function UiLayout.hub(c: Canvas, tabCount: number?): Hub
	local mx, my = UiLayout.margins(c)
	local compact = c.h < 760
	local cornerW, cornerH = 330, 72
	local corner = rect(mx, my, cornerW, cornerH)
	local sealSize = atLeast(52, UiLayout.TOUCH_MIN, c)
	local seal = rect(mx + cornerW + 12, my + (cornerH - sealSize) / 2, sealSize, sealSize)
	local ticketW = math.min(540, c.w * 0.5)
	local ticketH = math.max(120, ticketW * 170 / 540)
	local right = if c.tv then mx else mx + 12
	local bottom = if c.tv then my else math.max(my, 48 * (if compact then 0.5 else 1))
	local ticket = rect(c.w - right - ticketW, c.h - bottom - ticketH, ticketW, ticketH)
	if c.touch then
		-- Keep the ticket clear of the Jump button: lift it above when they would meet.
		local jump = UiLayout.reserved(c).jump
		if jump and UiLayout.overlaps(ticket, jump) then
			ticket.y = math.min(ticket.y, jump.y - ticketH - 8)
		end
	end
	local tabH = atLeast(50, UiLayout.TOUCH_MIN + 6, c)
	local gap = 6
	local count = tabCount or 4
	local tabW = math.min(117, (ticketW - 20 - (count - 1) * gap) / count)
	local tabs = {}
	local rowW = count * tabW + (count - 1) * gap
	local startX = ticket.x + ticketW - 20 - rowW
	for index = 1, count do
		-- The visible part of each tab; the client tucks 12 more pixels under the ticket's edge.
		tabs[index] = rect(startX + (index - 1) * (tabW + gap), ticket.y - tabH, tabW, tabH)
	end
	-- Controller hints (HUB-SELECTED-controller): bottom centre, clear of the ticket.
	local hintsW = math.min(560, ticket.x - 16 - mx)
	local hintsX = math.min((c.w - hintsW) / 2, ticket.x - 16 - hintsW)
	local hints = rect(hintsX, c.h - my - 44, if hintsW >= 360 then hintsW else 0, 44)
	-- The Rewards seal beside Settings; where the lifted ticket's tab row would meet it (a phone,
	-- the ticket held above the Jump button) it stands under Settings' caption instead.
	-- Failing that (the smallest phones at a large UI size) it stands under your corner.
	local caption = 24
	local thumbstick = UiLayout.reserved(c).thumbstick
	local candidates = {
		rect(seal.x + seal.w + 14, seal.y, sealSize, sealSize),
		rect(seal.x, seal.y + seal.h + caption + 2, sealSize, sealSize),
		rect(corner.x + 6, corner.y + corner.h + 8, sealSize, sealSize),
	}
	local rewards = candidates[1]
	local zone = if #tabs > 0
		then rect(tabs[1].x - 6, tabs[1].y - 6, tabs[1].w + 12, tabs[1].h + 6)
		else ticket
	for _, candidate in candidates do
		local withCaption =
			rect(candidate.x - 8, candidate.y, candidate.w + 16, candidate.h + caption)
		if
			not UiLayout.overlaps(withCaption, zone)
			and not UiLayout.overlaps(candidate, ticket)
			and not (thumbstick and UiLayout.overlaps(candidate, thumbstick))
		then
			rewards = candidate
			break
		end
	end
	-- The "Next goal" strip hangs under the corner, as wide as it, one line tall. It gives way
	-- (w = 0) wherever the Rewards seal's fallback spot, a thumbstick, the Jump button or the
	-- ticket's tab row would meet it.
	local goalH = 30
	local goal = rect(corner.x, corner.y + corner.h + 8, cornerW, goalH)
	local blockers: { Rect } = { ticket, zone }
	for _, name in { "thumbstick", "jump" } do
		local blocked = UiLayout.reserved(c)[name]
		if blocked then
			table.insert(blockers, blocked)
		end
	end
	for _, other in { seal, rewards } do
		table.insert(blockers, rect(other.x - 8, other.y, other.w + 16, other.h + caption))
	end
	for _, blocker in blockers do
		if UiLayout.overlaps(goal, blocker) then
			goal = rect(goal.x, goal.y, 0, goalH)
			break
		end
	end
	return {
		corner = corner,
		seal = seal,
		rewards = rewards,
		ticket = ticket,
		tabs = tabs,
		hints = hints,
		goal = goal,
		stubFraction = 0.26,
		compact = compact,
	}
end

-- PLAY's mode card (Screens/Hub/ModePicker): a small paper card that opens where the Gate Ticket
-- is (its right edge and bottom edge), so PLAY becomes the choice of how to play. `modes` is 1 to 3
-- rows (Casual alone in the Yard); each is touch-sized with room for the line under a locked mode.
-- Always inside the canvas, whatever the ticket's lift above the phone's Jump button.
UiLayout.PICKER_W = 360
function UiLayout.hubPicker(h: Hub, c: Canvas, modes: number): Rect
	local compact = c.h < 760
	local rowH = if compact then 56 else 64
	local gap = 8
	local pad = 16
	local titleH = 36
	local w = math.min(UiLayout.PICKER_W, c.w - 2 * pad)
	local height = math.min(pad * 2 + titleH + modes * rowH + (modes - 1) * gap, c.h - 2 * pad)
	local x = math.clamp(h.ticket.x + h.ticket.w - w, pad, c.w - pad - w)
	local y = math.clamp(h.ticket.y + h.ticket.h - height, pad, c.h - pad - height)
	return rect(x, y, w, height)
end

UiLayout.CARRY_SLIP_GAP = 12 -- the carrier's slips start this far right of the canvas centre

export type Hud = {
	you: Rect,
	timer: Rect,
	leader: Rect,
	objective: Rect,
	seal: Rect,
	tip: Rect,
	-- While the local player carries the pumpkin: the same two slips moved right of the screen
	-- centre. The shoulder camera (CameraConfig.SHOULDER_OFFSET) frames the carrier left of
	-- centre, so the held pumpkin rises through the centre column under the strip; these keep its
	-- top and stem clear. Pure layout, nothing follows the pumpkin per frame.
	carryObjective: Rect,
	carryTip: Rect,
	actionRow: { Rect }?, -- keyboard and gamepad: Grab, Attack, Dash plaques
	touch: { [string]: Rect }?, -- touch: GrabThrow, MonsterAttack, Dash buttons
}

-- The Keep HUD (KEEP-HUD-final): strip top-centre, objective under it, Settings seal top-right,
-- the action row bottom-right (keyboard/gamepad) or the right-thumb buttons (touch).
function UiLayout.hud(c: Canvas, buttonScale: number?): Hud
	local mx, my = UiLayout.margins(c)
	local stripY = if c.tv then my else math.max(my, 16)
	local youW, timerW, leaderW, gap = 150, 150, 220, 10
	local total = youW + timerW + leaderW + 2 * gap
	local x0 = (c.w - total) / 2
	local you = rect(x0, stripY, youW, 74)
	local timer = rect(x0 + youW + gap, stripY + 3, timerW, 68)
	local leader = rect(x0 + youW + timerW + 2 * gap, stripY, leaderW, 74)
	local objective = rect((c.w - 360) / 2, stripY + 74 + 8, 360, 40)
	local sealSize = atLeast(52, UiLayout.TOUCH_MIN, c)
	local seal = rect(c.w - mx - sealSize, stripY, sealSize, sealSize)
	local tip = rect((c.w - 420) / 2, objective.y + objective.h + 12, 420, 40)
	local carryX = c.w / 2 + UiLayout.CARRY_SLIP_GAP
	local carryObjective = rect(carryX, objective.y, math.min(300, c.w - mx - carryX), 40)
	local carryTip = rect(carryX, tip.y, math.min(300, c.w - mx - carryX), 40)
	if not c.touch then
		local widths = UiLayout.ACTION_ROW_WIDTHS
		local h = 44
		local rowW = widths[1] + widths[2] + widths[3] + 2 * gap
		local x = c.w - mx - rowW
		local y = c.h - math.max(my, 36) - h
		local row = {}
		for index, w in widths do
			row[index] = rect(x, y, w, h)
			x += w + gap
		end
		return {
			you = you,
			timer = timer,
			leader = leader,
			objective = objective,
			seal = seal,
			tip = tip,
			carryObjective = carryObjective,
			carryTip = carryTip,
			actionRow = row,
			touch = nil,
		}
	end
	-- Right thumb (FINAL_PASS_V1_1 §1): Grab biggest, Attack and Dash around it, Jump stays the
	-- Roblox button. The left thumb never leaves the stick.
	local jump = UiLayout.reserved(c).jump :: Rect
	-- Settings' touch button size scales them, never under the minimums (Grab 72, others 58 pt).
	local k = buttonScale or 1
	local grab = math.max(72, 88 * k) / c.s
	local attack = math.max(58, 64 * k) / c.s
	local dash = math.max(58, 58 * k) / c.s
	local spacing = UiLayout.TOUCH_GAP / c.s
	-- Bottom row ends at Jump's left edge: Dash, then Grab (biggest). Attack sits above Grab's
	-- right side, over Jump, kept inside the safe area.
	local bottom = math.min(jump.y + jump.h, c.h - my)
	local grabRect = rect(jump.x - spacing - grab, bottom - grab, grab, grab)
	local dashRect = rect(grabRect.x - spacing - dash, bottom - dash, dash, dash)
	local attackRect = rect(
		math.min(jump.x + jump.w / 2 - attack / 2, c.w - mx - attack),
		math.min(grabRect.y, jump.y) - spacing - attack,
		attack,
		attack
	)
	-- The carrier's tip stops short of the Attack button when they share a row on a small phone.
	if attackRect.y < carryTip.y + carryTip.h and attackRect.y + attackRect.h > carryTip.y then
		carryTip =
			rect(carryTip.x, carryTip.y, math.min(carryTip.w, attackRect.x - 8 - carryTip.x), 40)
	end
	return {
		you = you,
		timer = timer,
		leader = leader,
		objective = objective,
		seal = seal,
		tip = tip,
		carryObjective = carryObjective,
		carryTip = carryTip,
		actionRow = nil,
		touch = { GrabThrow = grabRect, MonsterAttack = attackRect, Dash = dashRect },
	}
end

-- The First Knock (Screens/TutorialScreens), over the Keep HUD's rects: one objective slip where
-- the HUD's tip line sits (its tips are off there), a CHOOSE button inside the slip at a Monster
-- Hall door, the arrival title, the welcome reward sheet and the gate notice.
export type FirstKnock = {
	slip: Rect, -- under the Keep strip and the objective plaque (the pumpkin is in play)
	choose: Rect,
	slipHigh: Rect, -- the top band, while no Keep strip or plaque shows
	chooseHigh: Rect,
	title: Rect,
	sheet: Rect,
	notice: Rect,
	noticeButton: Rect,
	lineSize: number, -- the slip's line, canvas pixels
}

UiLayout.FIRST_KNOCK_LINE_MIN_POINTS = 16 -- the objective line is never smaller than this

function UiLayout.firstKnock(c: Canvas): FirstKnock
	local mx, my = UiLayout.margins(c)
	local stripY = if c.tv then my else math.max(my, 16)
	local chooseW = atLeast(170, 120, c)
	local chooseH = atLeast(56, 48, c)
	local slipH = math.max(88, chooseH + 20)
	local hud = UiLayout.hud(c)
	-- A slip at `y`, centred, kept left of anything on its band on the right (the right-thumb
	-- buttons on a narrow phone, the settings seal at the top), with CHOOSE at its right end.
	local function slipAt(y: number, blockers: { Rect }): (Rect, Rect)
		local right = c.w - mx
		for _, r in blockers do
			if r.y < y + slipH and r.y + r.h > y then
				right = math.min(right, r.x - 16)
			end
		end
		local w = math.min(780, right - mx)
		local s = rect(math.max(mx, math.min((c.w - w) / 2, right - w)), y, w, slipH)
		return s, rect(s.x + s.w - chooseW - 12, s.y + (slipH - chooseH) / 2, chooseW, chooseH)
	end
	local blockers: { Rect } = { hud.seal }
	local touch = hud.touch
	if touch then
		for _, r in touch do
			table.insert(blockers, r)
		end
	end
	-- Below the strip and the objective plaque (stripY + 74 + 8 + 40), where the tip line sits.
	local slip, choose = slipAt(stripY + 134, blockers)
	-- With neither on screen it takes the top band: on a landscape phone the lower slot sits
	-- across the middle of the view (Studio, iPhone 17 Pro).
	local slipHigh, chooseHigh = slipAt(stripY, blockers)
	local titleW = math.min(1000, c.w - 2 * mx)
	local title = rect((c.w - titleW) / 2, math.max(slip.y + slip.h + 20, c.h * 0.26), titleW, 150)
	local sheetW = math.min(1040, c.w - 2 * mx)
	local sheetH = math.min(600, c.h - 2 * my)
	local sheet = rect((c.w - sheetW) / 2, (c.h - sheetH) / 2, sheetW, sheetH)
	local noticeW = math.min(760, c.w - 2 * mx)
	local buttonW, buttonH = atLeast(220, 120, c), atLeast(60, 48, c)
	local noticeH = 96 + buttonH
	local notice =
		rect((c.w - noticeW) / 2, math.min(c.h * 0.5, c.h - my - noticeH), noticeW, noticeH)
	local noticeButton = rect(
		notice.x + (notice.w - buttonW) / 2,
		notice.y + notice.h - buttonH - 14,
		buttonW,
		buttonH
	)
	return {
		slip = slip,
		choose = choose,
		slipHigh = slipHigh,
		chooseHigh = chooseHigh,
		title = title,
		sheet = sheet,
		notice = notice,
		noticeButton = noticeButton,
		lineSize = math.max(30, UiLayout.FIRST_KNOCK_LINE_MIN_POINTS / c.s),
	}
end

-- What shows together: the HUD's always-on pieces and the slip with CHOOSE. `high`: the slip in
-- the top band, with no objective plaque (arrival to the dash gate, the Monster Hall).
function UiLayout.firstKnockItems(f: FirstKnock, h: Hud, high: boolean?): { Item }
	local items: { Item } = {
		{ name = "settings seal", rect = h.seal, touch = true },
		{ name = "slip", rect = if high then f.slipHigh else f.slip },
	}
	if not high then
		table.insert(items, { name = "objective", rect = h.objective })
	end
	local row = h.actionRow
	if row then
		for index, r in row do
			table.insert(items, { name = "action " .. index, rect = r })
		end
	end
	local touch = h.touch
	if touch then
		for name, r in touch do
			table.insert(items, { name = name, rect = r, touch = true, minPoints = 58 })
		end
	end
	return items
end

export type Select = {
	back: Rect,
	title: Rect,
	timer: Rect,
	hero: Rect,
	name: Rect,
	attack: Rect,
	rail: { Rect },
	ready: Rect,
	perPage: number,
	compact: boolean,
}

-- Monster select (MONSTER-SELECT-final): hero left, name + one attack card right, the rail and a
-- big READY along the bottom right. `count` cards show per page (page dots beyond).
function UiLayout.monsterSelect(c: Canvas, count: number): Select
	local mx, my = UiLayout.margins(c)
	local compact = c.h < 760
	local seal = atLeast(52, UiLayout.TOUCH_MIN, c)
	local back = rect(mx, my, seal, seal)
	-- The title hides on short canvases (phones): the timer pill takes the top centre alone.
	local timer = rect((c.w - 300) / 2, my, 300, if compact then 52 else 60)
	local titleX = mx + seal + 16
	local titleW = math.min(420, timer.x - 16 - titleX)
	local title = rect(titleX, my, if compact or titleW < 220 then 0 else titleW, seal)
	local readyW = atLeast(if compact then 240 else 300, UiLayout.TOUCH_MIN * 3, c)
	local readyH = atLeast(if compact then 84 else 96, 56, c)
	-- Monster select is a blocking menu: the Roblox thumbstick and Jump are hidden while it is
	-- open (UI/Kit hides their TouchGui layer), so READY takes the bottom-right corner.
	local ready = rect(c.w - mx - readyW, c.h - my - readyH - 22, readyW, readyH)
	local top = my + math.max(timer.h, seal) + 16
	local heroW = math.min(c.w * (if compact then 0.36 else 0.42), 760)
	local hero = rect(mx, top, heroW, c.h - top - my)
	-- Rail cards keep the doorway's 0.69 aspect: as large as the design (128×186) when there is
	-- room, smaller to fit the roster between the hero and READY, never under 60 px / 44 pt wide;
	-- what still does not fit pages.
	local railGap = 12
	local railRight = ready.x - 16
	local railLeft = hero.x + hero.w + 12
	local maxH = math.min(186, c.h * (if compact then 0.26 else 0.32))
	local wanted = math.clamp(count, 1, 8)
	local fitW = (railRight - railLeft - (wanted - 1) * railGap) / wanted
	local minW = math.max(60, UiLayout.TOUCH_MIN / c.s)
	local cardW = math.clamp(fitW, minW, math.max(minW, maxH * 0.69))
	local cardH = cardW / 0.69
	local perPage = math.floor((railRight - railLeft + railGap) / (cardW + railGap))
	perPage = math.clamp(math.min(perPage, count), 1, 8)
	local rail = {}
	local railW = perPage * cardW + (perPage - 1) * railGap
	local x = railRight - railW
	local railY = c.h - my - cardH - 22
	for index = 1, perPage do
		rail[index] = rect(x + (index - 1) * (cardW + railGap), railY, cardW, cardH)
	end
	-- Name and the attack card share what is left above the rail.
	local rightX = hero.x + hero.w + 24
	local rightW = c.w - mx - rightX
	local room = railY - 12 - top
	local nameH = math.min(if compact then 110 else 150, room * 0.48)
	local attackH = math.min(if compact then 92 else 104, room - nameH - 12)
	local name = rect(rightX, top, rightW, nameH)
	local attack = rect(rightX, top + nameH + 12, math.min(rightW, 580), attackH)
	return {
		back = back,
		title = title,
		timer = timer,
		hero = hero,
		name = name,
		attack = attack,
		rail = rail,
		ready = ready,
		perPage = perPage,
		compact = compact,
	}
end

function UiLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function inside(r: Rect, c: Canvas): boolean
	local eps = 0.5
	return r.x >= -eps and r.y >= -eps and r.x + r.w <= c.w + eps and r.y + r.h <= c.h + eps
end

export type Item = { name: string, rect: Rect, touch: boolean?, minPoints: number? }

-- Problems with a set of laid-out items on a canvas: overlaps between them, items outside the
-- safe area, touch targets under their minimum, items on a reserved touch zone (unless the screen
-- is a menu that hides the Roblox touch controls: `menu`).
function UiLayout.problems(c: Canvas, items: { Item }, menu: boolean?): { string }
	local problems: { string } = {}
	for index, a in items do
		if not inside(a.rect, c) then
			table.insert(problems, a.name .. " leaves the safe area")
		end
		if c.touch and a.touch then
			local minimum = a.minPoints or UiLayout.TOUCH_MIN
			local wPt, hPt = a.rect.w * c.s, a.rect.h * c.s
			if wPt < minimum - 0.01 or hPt < minimum - 0.01 then
				table.insert(
					problems,
					string.format("%s is %.0f×%.0f pt, under %d pt", a.name, wPt, hPt, minimum)
				)
			end
		end
		for other = index + 1, #items do
			local b = items[other]
			if UiLayout.overlaps(a.rect, b.rect) then
				table.insert(problems, a.name .. " overlaps " .. b.name)
			end
		end
		local zones: { [string]: Rect } = if menu then {} else UiLayout.reserved(c)
		for zone, r in zones do
			-- Only controls compete with the thumbstick and Jump; art and text may sit over them.
			if a.touch and UiLayout.overlaps(a.rect, r) then
				table.insert(problems, a.name .. " sits on the " .. zone)
			end
		end
	end
	return problems
end

-- The items of each layout, as the specs and the runtime validation record check them.
function UiLayout.hubItems(h: Hub, c: Canvas): { Item }
	local items: { Item } = {
		{ name = "corner", rect = h.corner },
		{ name = "settings seal", rect = h.seal, touch = true },
		{ name = "rewards seal", rect = h.rewards, touch = true },
		{ name = "gate ticket", rect = h.ticket, touch = true, minPoints = 56 },
	}
	for index, tab in h.tabs do
		table.insert(items, { name = "tab " .. index, rect = tab, touch = true })
	end
	if h.goal.w > 0 then
		table.insert(items, { name = "next goal", rect = h.goal })
	end
	if h.hints.w > 0 and not c.touch then
		table.insert(items, { name = "controller hints", rect = h.hints })
	end
	return items
end

function UiLayout.hudItems(h: Hud): { Item }
	local items: { Item } = {
		{ name = "you", rect = h.you },
		{ name = "timer", rect = h.timer },
		{ name = "leader", rect = h.leader },
		{ name = "objective", rect = h.objective },
		{ name = "settings seal", rect = h.seal, touch = true },
	}
	local row = h.actionRow
	if row then
		for index, r in row do
			table.insert(items, { name = "action " .. index, rect = r })
		end
	end
	local touch = h.touch
	if touch then
		for name, r in touch do
			table.insert(items, { name = name, rect = r, touch = true, minPoints = 58 })
		end
	end
	return items
end

function UiLayout.selectItems(s: Select): { Item }
	local items: { Item } = {
		{ name = "back", rect = s.back, touch = true },
		{ name = "timer", rect = s.timer },
		{ name = "hero", rect = s.hero },
		{ name = "name", rect = s.name },
		{ name = "attack card", rect = s.attack },
		{ name = "ready", rect = s.ready, touch = true, minPoints = 56 },
	}
	if s.title.w > 0 then
		table.insert(items, { name = "title", rect = s.title })
	end
	for index, r in s.rail do
		table.insert(items, { name = "rail " .. index, rect = r, touch = true })
	end
	return items
end

return table.freeze(UiLayout)
