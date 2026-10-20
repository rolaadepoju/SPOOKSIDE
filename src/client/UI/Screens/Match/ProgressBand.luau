--!strict
-- The postmatch progress band under the haul: ACCOUNT progress on the left (level hex, XP tube,
-- the XP this match added) and the monster played's MASTERY on the right (the Candle Moon shrine's
-- candle row, Ink/MasteryStage, warming by the Mastery XP this match added), split by an inked rule
-- so the two never read as one bar. When this match lit a candle and the 3D kit is imported, the
-- band opens the candle moment over the sheet (Screens/Match/MasteryMoment); without the kit the 2D
-- row plays it in place. No Pass XP, no Battle Pass.
--
-- Built only from THIS match's saved result (SpkData.Rewards: UX/ResultsViews.forPlayer `account`
-- and `mastery`, both written by settlement) through UX/PostmatchView.account and
-- UX/MasteryView.postmatch: the client never adds anything up, and a re-render of the same result
-- shows the same thing. Mounted by Screens/Match/Postmatch (one hook in the rewards sheet), which
-- positions the band and reserves the height `render` returns. Not on the live Keep HUD.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local MasteryView = require(UX:WaitForChild("MasteryView"))
local NextGoalView = require(UX:WaitForChild("NextGoalView"))
local PostmatchView = require(UX:WaitForChild("PostmatchView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Ink = UI:WaitForChild("Ink")
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Motion = require(Ink.Motion)
local MasteryStage = require(Ink.MasteryStage)
local MasteryMoment = require(script.Parent.MasteryMoment)

local ProgressBand = {}

ProgressBand.SHRINE_H = 118
ProgressBand.FILL_H = 12 -- the next-candle fill's row under the candle row
ProgressBand.ACCOUNT_SHARE = 0.3 -- the account column's share of the band
ProgressBand.START_DELAY = 0.9 -- seconds: after the haul's prizes have landed

-- Per band: which render is current (a delayed start from an older render does nothing) and the
-- candle moment it opened (closed by the next render and when the band goes).
type BandState = { token: number, closeMoment: (() -> ())? }
local states: { [Frame]: BandState } = setmetatable({}, { __mode = "k" }) :: any

local function stateOf(band: Frame): BandState
	local state = states[band]
	if not state then
		state = { token = 0, closeMoment = nil }
		states[band] = state
	end
	return state :: BandState
end

local function closeMoment(state: BandState)
	local close = state.closeMoment
	state.closeMoment = nil
	if close then
		close()
	end
end

-- A blank band frame for the rewards sheet (the caller parents and positions it).
function ProgressBand.new(parent: Instance): Frame
	local band = Instance.new("Frame")
	band.Name = "ProgressBand"
	band.BackgroundTransparency = 1
	band.Size = UDim2.fromScale(1, 0)
	band.Visible = false
	band.Parent = parent
	-- Leaving the sheet ends whatever this band started.
	band.Destroying:Once(function()
		local state = stateOf(band)
		state.token += 1
		closeMoment(state)
	end)
	return band
end

-- Fills `band` from this match's saved result. Returns the height it needs (canvas px), 0 when
-- there is nothing to show (not saved yet, a Custom, nothing paid). `fixedWidth` (canvas px) is
-- the band's width when the caller lays it beside something else (a phone's rewards sheet);
-- otherwise the band spans its parent.
function ProgressBand.render(
	band: Frame,
	root: GuiObject,
	result: any,
	matchId: string?,
	fixedWidth: number?
): number
	-- A re-render replaces the last one: its delayed start is void and its moment closes.
	local state = stateOf(band)
	state.token += 1
	local token = state.token
	closeMoment(state)
	for _, child in band:GetChildren() do
		child:Destroy()
	end
	local account = PostmatchView.account(result, matchId)
	local moment = MasteryView.postmatch(result, matchId)
	if not account and not moment then
		band.Visible = false
		band.Size = UDim2.fromScale(1, 0)
		return 0
	end
	local s = Kit.canvas(root).s
	local function px(size: number): number
		return UiLayout.readablePx(size, s)
	end
	local width = fixedWidth or band.AbsoluteSize.X / math.max(s, 0.01)
	if width < 300 then
		width = 960
	end
	local kickerPx, linePx = px(14), px(17)
	local kickerH = math.ceil(kickerPx * 1.35)
	local lineH = math.ceil(linePx * 1.4)
	-- `height` is the two columns; the NEXT note (one line, the same pick as the Hub's Next goal
	-- strip) sits under both, and the next-candle fill under the candle row.
	local goal = NextGoalView.fromResult(result, matchId)
	local fillH = if moment and moment.after.current then ProgressBand.FILL_H else 0
	local nextH = if goal then lineH + 6 else 0
	local height = kickerH + 6 + ProgressBand.SHRINE_H + fillH + 6 + lineH
	local fullHeight = height + nextH
	band.Size = if fixedWidth
		then UDim2.fromOffset(fixedWidth, fullHeight)
		else UDim2.new(1, 0, 0, fullHeight)
	band.Visible = true
	if goal then
		Type.label({
			parent = band,
			text = "NEXT: " .. goal.text,
			role = Theme.type.compact,
			size = linePx,
			color = Theme.state.focus,
			box = UDim2.fromOffset(width, lineH),
			position = UDim2.fromOffset(0, height + 6),
			name = "Next",
		})
	end
	local delay = if Motion.reduced() then 0 else ProgressBand.START_DELAY

	local accountW = if moment then math.floor(width * ProgressBand.ACCOUNT_SHARE) else width
	-- ACCOUNT -----------------------------------------------------------------------------------
	if account then
		local column = Instance.new("Frame")
		column.Name = "Account"
		column.BackgroundTransparency = 1
		column.Size = UDim2.fromOffset(accountW - 24, height)
		column.Parent = band
		Type.label({
			parent = column,
			text = "Account",
			role = Theme.type.kicker,
			size = kickerPx,
			color = Theme.accent.xp,
			box = UDim2.fromOffset(accountW - 24, kickerH),
			name = "Kicker",
		})
		local hexSize = math.max(48, px(22) * 2)
		local hex = Pieces.levelHex(column, account.level, hexSize)
		hex.Position = UDim2.fromOffset(0, kickerH + 10)
		Type.label({
			parent = column,
			text = account.levelText,
			role = Theme.type.section,
			size = px(20),
			color = if account.levelUp then Theme.state.focus else Theme.text.onNight,
			box = UDim2.fromOffset(accountW - 24 - hexSize - 12, hexSize),
			position = UDim2.fromOffset(hexSize + 12, kickerH + 10),
			name = "Level",
		})
		local tubeY = kickerH + 10 + hexSize + 14
		local tube, setTube = Pieces.tube(
			column,
			UDim2.fromOffset(accountW - 24, math.max(10, px(8))),
			Theme.accent.xp
		)
		tube.Position = UDim2.fromOffset(0, tubeY)
		-- From where this match started inside the level (0 after a level-up) to where it ended.
		setTube(account.startFraction)
		task.delay(delay, function()
			if state.token == token and band.Parent then
				setTube(account.fraction)
			end
		end)
		Type.label({
			parent = column,
			text = account.addedText,
			role = Theme.type.compact,
			size = linePx,
			color = Theme.text.onNightSecondary,
			box = UDim2.fromOffset(accountW - 24, lineH),
			position = UDim2.fromOffset(0, height - lineH),
			name = "Added",
		})
	end
	if not moment then
		return fullHeight
	end
	local mastery = moment :: MasteryView.Moment

	-- The inked rule between the two kinds of progress.
	if account then
		local rule = Instance.new("Frame")
		rule.Name = "Rule"
		rule.BorderSizePixel = 0
		rule.BackgroundColor3 = Theme.line.moon
		rule.BackgroundTransparency = 0.2
		rule.Position = UDim2.fromOffset(accountW - 8, 4)
		rule.Size = UDim2.fromOffset(2, height - 8)
		rule.Rotation = 1.2
		rule:SetAttribute("TempArt", "inkRule")
		rule.Parent = band
	end

	-- MASTERY -----------------------------------------------------------------------------------
	local columnX = if account then accountW + 12 else 0
	local columnW = width - columnX
	local column = Instance.new("Frame")
	column.Name = "Mastery"
	column.BackgroundTransparency = 1
	column.Position = UDim2.fromOffset(columnX, 0)
	column.Size = UDim2.fromOffset(columnW, height)
	column.Parent = band
	Type.label({
		parent = column,
		text = mastery.heading,
		role = Theme.type.kicker,
		size = kickerPx,
		color = Theme.state.focus,
		box = UDim2.fromOffset(columnW * 0.6, kickerH),
		name = "Kicker",
	})
	local shrine = MasteryStage.new({
		parent = column,
		width = columnW,
		height = ProgressBand.SHRINE_H,
		position = UDim2.fromOffset(0, kickerH + 6),
		monster = mastery.monster,
		framing = "row",
		labels = false,
		interactive = false,
		name = "Shrine",
		px = px,
	})
	shrine.set(mastery.before)
	-- The next-candle fill: a thin tube under the row, from where the candle stood before this match
	-- to where it stands now (it fills once, with the row; nothing runs per frame).
	if fillH > 0 then
		local fill, setFill =
			Pieces.tube(column, UDim2.fromOffset(columnW, math.max(6, px(6))), Theme.state.focus)
		fill.Name = "NextCandleFill"
		fill.Position = UDim2.fromOffset(0, kickerH + 6 + ProgressBand.SHRINE_H + 4)
		setFill(mastery.before.progress)
		task.delay(delay, function()
			if state.token == token and band.Parent then
				setFill(mastery.after.progress)
			end
		end)
	end
	local caption = Type.label({
		parent = column,
		text = mastery.addedText,
		role = Theme.type.compact,
		size = linePx,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromOffset(columnW, lineH),
		position = UDim2.fromOffset(0, height - lineH),
		name = "Added",
	})
	local function current(): boolean
		return state.token == token and band.Parent ~= nil and shrine.holder.Parent ~= nil
	end
	task.delay(delay, function()
		if not current() then
			return
		end
		local function settled()
			if caption.Parent then
				local after = mastery.after
				caption.Text = mastery.addedText
					.. "  ·  "
					.. (if after.nextText then after.nextText else after.litText)
			end
		end
		if shrine.threeD and #mastery.newlyLit > 0 then
			-- A new candle: the moment over the sheet, then the row shows where it ended.
			local close: (() -> ())? = nil
			close = MasteryMoment.open(root, mastery, function()
				if state.closeMoment == close then
					state.closeMoment = nil
				end
				if current() then
					shrine.set(mastery.after)
					settled()
				end
			end)
			state.closeMoment = close
			return
		end
		local seconds = shrine.play(mastery)
		task.delay(if Motion.reduced() then 0 else seconds, settled)
	end)
	return fullHeight
end

return ProgressBand
