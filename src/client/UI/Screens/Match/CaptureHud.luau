--!strict
-- The Capture the Pumpkin HUD (docs/modes/TEAM_MODE_HUD_REQUIREMENTS.md §3, §7; rules
-- docs/modes/CAPTURE_DESIGN.md). It answers what the player needs RIGHT NOW and nothing else:
--
--   * the score strip: my team (left, always), the clock, their team: each team plate carries the
--     team's BADGE (symbol + pattern, round for us, diamond for them), its word, its captures and
--     three pips that fill up (3 captures wins; the pips are outline vs solid, never hue alone);
--   * the pumpkin state pair under the plates: my pumpkin and theirs, each with a shape glyph, a
--     word (HOME, HOME · LOCKED, STOLEN, LOOSE, RETURNING), who has it, and, while it is away, its
--     wax CANDLE burning down (a number only in its last 10 s);
--   * the state plate under the clock while LAST STAND or SUDDEN DEATH runs: word, rule, role, bar;
--   * ONE contextual prompt (pending capture, "your pumpkin was stolen", the first carries' hint);
--   * banners for steals, captures, returns and overtime (top-centre, 2 s, non-blocking), a 2-line
--     objective feed (hidden on phones), and the rules card at round start.
--
-- The actions (Grab/Throw, Attack, Dash with their cooldown dials), the Settings seal and the touch
-- buttons are the Keep HUD's own: this screen mounts KeepHud with its score strip, objective plaque
-- and tips switched off and adds the Capture pieces on top, so there is one set of action code and
-- the Keep HUD itself is untouched.
--
-- Event-driven plus a 4 Hz tick for the clock and the Candle only (no per-frame UI work). Reduced
-- Motion: banners and the rules card appear without the stamp; nothing flashes. Words are
-- PLACEHOLDER copy; the layout is UX/CaptureLayout over the device safe area. Presentation only:
-- every number comes from the server's `Capture` snapshot and events (UX/CaptureHudView).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local CaptureHudView = require(UX:WaitForChild("CaptureHudView"))
local CaptureLayout = require(UX:WaitForChild("CaptureLayout"))
local CaptureTeamView = require(UX:WaitForChild("CaptureTeamView"))
local SettingsView = require(UX:WaitForChild("SettingsView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)
local Motion = require(Ink.Motion)
local Objective = UI.Parent:WaitForChild("Presentation"):WaitForChild("Objective")
local CaptureClient = require(Objective:WaitForChild("CaptureClient"))
local TeamMark = require(Objective:WaitForChild("TeamMark"))
local KeepHud = require(script.Parent:WaitForChild("KeepHud"))

local CaptureHud = {}

export type Mounted = KeepHud.Mounted

local counts: { [string]: number } = {} -- the session's tip tally (rules card, carry prompt)

local TICK = 0.25

type TeamPlate = {
	shape: Shapes.Shape,
	word: TextLabel,
	score: TextLabel,
	pips: { Frame },
	badge: Frame?,
	badgeTeam: number,
	lastScore: number,
}

type Card = {
	shape: Shapes.Shape,
	glyph: GuiObject?,
	glyphName: string,
	label: TextLabel,
	detail: TextLabel,
	candle: TeamMark.Candle,
	crack: Frame,
	state: string,
}

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "A monster"
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function teamPlate(parent: Instance, name: string): TeamPlate
	local shape = Pieces.plaque(parent, UDim2.fromOffset(CaptureLayout.TEAM_W, 74), nil, nil, name)
	local word = Type.label({
		parent = shape.content,
		text = "",
		role = Theme.type.hudLabel,
		size = 13,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, -62, 0, 18),
		position = UDim2.fromOffset(58, 3),
		name = "Team",
	})
	local score = Type.label({
		parent = shape.content,
		text = "0",
		role = Theme.type.hudNumber,
		color = Theme.text.onNight,
		box = UDim2.fromOffset(46, 44),
		position = UDim2.fromOffset(58, 20),
		scaled = true,
		shadow = true,
		name = "Score",
	})
	local pips = {}
	for index = 1, CaptureHudView.TARGET do
		local pip = Instance.new("Frame")
		pip.Name = "Pip" .. index
		pip.BorderSizePixel = 0
		pip.AnchorPoint = Vector2.new(0, 0.5)
		pip.Position = UDim2.fromOffset(108 + (index - 1) * 17, 44)
		pip.Size = UDim2.fromOffset(14, 14)
		pip.Parent = shape.content
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = pip
		-- Outline vs solid, never hue alone: an empty pip is hollow.
		pip:SetAttribute("TempArt", "capturePip")
		local edge = Instance.new("UIStroke")
		edge.Color = Theme.text.onNight
		edge.Thickness = 1.5
		edge.Parent = pip
		pips[index] = pip
	end
	return {
		shape = shape,
		word = word,
		score = score,
		pips = pips,
		badge = nil,
		badgeTeam = 0,
		lastScore = -1,
	}
end

local function paintPlate(
	plate: TeamPlate,
	view: CaptureHudView.Plate,
	relation: CaptureTeamView.Relation,
	mine: boolean
)
	if plate.badgeTeam ~= view.team then
		plate.badgeTeam = view.team
		if plate.badge then
			plate.badge:Destroy()
		end
		local badge = TeamMark.badge({
			parent = plate.shape.content,
			team = view.team,
			relation = relation,
			size = 46,
			pattern = true,
			name = "Badge",
		})
		badge.AnchorPoint = Vector2.new(0, 0.5)
		badge.Position = UDim2.new(0, 4, 0.5, 0)
		plate.badge = badge
	end
	setText(plate.word, if mine then view.word .. " · YOU" else view.word)
	if plate.score.Text ~= tostring(view.score) then
		plate.score.Text = tostring(view.score)
		if view.score > plate.lastScore and plate.lastScore >= 0 then
			Motion.squash(plate.shape.holder) -- a capture: a tiny squash, never a flash
		end
	end
	plate.lastScore = view.score
	for index, pip in plate.pips do
		pip.BackgroundColor3 = Theme.text.onNight
		pip.BackgroundTransparency = if view.pips[index] then 0 else 1
	end
end

local function pumpkinCard(parent: Instance, name: string): Card
	local shape = Pieces.plaque(parent, UDim2.fromOffset(CaptureLayout.TEAM_W, 60), nil, nil, name)
	local label = Type.label({
		parent = shape.content,
		text = "",
		role = Theme.type.hudLabel,
		size = 14,
		color = Theme.text.onNight,
		box = UDim2.new(1, -100, 0, 20),
		position = UDim2.fromOffset(38, 3),
		scaled = true,
		name = "State",
	})
	local detail = Type.label({
		parent = shape.content,
		text = "",
		role = Theme.type.caption,
		size = 13,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, -100, 0, 18),
		position = UDim2.fromOffset(38, 25),
		scaled = true,
		name = "Detail",
	})
	local candle = TeamMark.candle(shape.content, 30)
	candle.holder.AnchorPoint = Vector2.new(1, 0.5)
	candle.holder.Position = UDim2.new(1, -4, 0.5, 0)
	candle.holder.Visible = false
	local crack = TeamMark.crack(shape.content, 26)
	crack.AnchorPoint = Vector2.new(1, 0.5)
	crack.Position = UDim2.new(1, -62, 0.5, 0)
	crack.Visible = false
	return {
		shape = shape,
		glyph = nil,
		glyphName = "",
		label = label,
		detail = detail,
		candle = candle,
		crack = crack,
		state = "",
	}
end

local function paintCard(card: Card, view: CaptureHudView.Card)
	if card.glyphName ~= view.glyph then
		card.glyphName = view.glyph
		if card.glyph then
			card.glyph:Destroy()
		end
		local glyph = Icons.new(view.glyph :: any, 24, card.shape.content, Theme.text.onNight)
		glyph.AnchorPoint = Vector2.new(0, 0.5)
		glyph.Position = UDim2.new(0, 6, 0.5, 0)
		card.glyph = glyph
	end
	setText(card.label, view.label)
	local detail = view.detail
	if not detail and view.looseSeconds then
		detail = string.format("Returns in %d", math.ceil(view.looseSeconds))
	end
	setText(card.detail, detail or "")
	local candle = view.candle
	if candle then
		card.candle.holder.Visible = true
		card.candle.setWax(candle.fraction)
		card.candle.setNumber(candle.number)
		card.candle.setGutter(candle.guttering, false)
	else
		card.candle.holder.Visible = false
	end
	card.crack.Visible = view.cracked and view.youCarry
	-- The edge, as a secondary cue to the words: yours-and-away reads danger, the pumpkin you carry
	-- takes the objective colour, anything else the quiet moon line.
	local key = if view.youCarry
		then "carry"
		elseif view.side == "mine" and view.away then "away"
		else "rest"
	if key ~= card.state then
		card.state = key
		card.shape.setEdge(
			if key == "carry"
				then Theme.accent.objective
				elseif key == "away" then Theme.state.danger
				else Theme.line.moon,
			2
		)
	end
end

function CaptureHud.mount(
	root: Frame,
	folder: Folder,
	openSettings: () -> (),
	_options: KeepHud.Options?
): Mounted
	-- The Keep HUD supplies the actions, the Settings seal and the touch buttons; its Keep-only
	-- pieces (strip, objective, tips) are off.
	local keep = KeepHud.mount(root, folder, openSettings, { tips = false })
	if keep.setSections then
		keep.setSections(false, false)
	end

	CaptureClient.start()
	local frame = Instance.new("Frame")
	frame.Name = "CaptureHud"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	local alive = true
	local cleanups: { () -> () } = {}

	local mine = teamPlate(frame, "MyTeam")
	mine.shape.holder.Rotation = -1
	mine.shape.setEdge(Theme.state.focus, 2) -- the candle edge: this is you
	local theirs = teamPlate(frame, "TheirTeam")
	theirs.shape.holder.Rotation = 0.8
	local timer =
		Pieces.plaque(frame, UDim2.fromOffset(CaptureLayout.CLOCK_W, 68), nil, nil, "Clock")
	timer.holder.Rotation = 0.6
	local clock = Type.label({
		parent = timer.content,
		text = "",
		role = Theme.type.timer,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -8, 1, -8),
		position = UDim2.fromOffset(4, 4),
		scaled = true,
		shadow = true,
		name = "Clock",
	})
	local cardMine = pumpkinCard(frame, "MyPumpkin")
	cardMine.shape.holder.Rotation = -0.6
	local cardTheirs = pumpkinCard(frame, "TheirPumpkin")
	cardTheirs.shape.holder.Rotation = 0.6

	-- The state plate (Last Stand / Sudden Death): bell, word, rule, role, remaining-time bar.
	local plate = Pieces.plaque(
		frame,
		UDim2.fromOffset(CaptureLayout.PLATE_W, CaptureLayout.PLATE_H),
		nil,
		nil,
		"StatePlate",
		true
	)
	plate.holder.Visible = false
	Icons.new("bell", 30, plate.content, Theme.state.focus).Position = UDim2.fromOffset(2, 4)
	local plateWord = Type.label({
		parent = plate.content,
		text = "",
		role = Theme.type.screen,
		size = 24,
		color = Theme.state.focus,
		box = UDim2.new(1, -44, 0, 28),
		position = UDim2.fromOffset(40, 0),
		scaled = true,
		shadow = true,
		name = "Word",
	})
	local plateRule = Type.label({
		parent = plate.content,
		text = "",
		role = Theme.type.caption,
		size = 15,
		color = Theme.text.onNight,
		box = UDim2.new(1, -44, 0, 18),
		position = UDim2.fromOffset(40, 28),
		scaled = true,
		name = "Rule",
	})
	local plateRole = Type.label({
		parent = plate.content,
		text = "",
		role = Theme.type.caption,
		size = 14,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, -44, 0, 18),
		position = UDim2.fromOffset(40, 46),
		scaled = true,
		name = "Role",
	})
	local barBack = Instance.new("Frame")
	barBack.Name = "Bar"
	barBack.BackgroundColor3 = Theme.line.moon
	barBack.BorderSizePixel = 0
	barBack.AnchorPoint = Vector2.new(0, 1)
	barBack.Position = UDim2.fromScale(0, 1)
	barBack.Size = UDim2.new(1, 0, 0, 4)
	barBack.Parent = plate.content
	local barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.BackgroundColor3 = Theme.state.focus
	barFill.BorderSizePixel = 0
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.Parent = barBack

	-- The prompt: one at a time, a paper tag.
	local prompt = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = frame,
		size = UDim2.fromOffset(440, 56),
		name = "Prompt",
		plate = "s",
		padding = 8,
	})
	prompt.holder.Visible = false
	local promptText = Type.label({
		parent = prompt.content,
		text = "",
		role = Theme.type.caption,
		size = 17,
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 0.55),
		scaled = true,
		name = "Text",
	})
	promptText.FontFace = Theme.font.uiBold
	local promptDetail = Type.label({
		parent = prompt.content,
		text = "",
		role = Theme.type.caption,
		size = 13,
		color = Theme.text.onPaperSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 0.4),
		position = UDim2.fromScale(0, 0.58),
		scaled = true,
		name = "Detail",
	})

	-- Banners (capture, steal, return, overtime): a paper tag with the team's badge and the line.
	local banner = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = frame,
		size = UDim2.fromOffset(CaptureLayout.PLATE_W, 56),
		name = "Banner",
		plate = "s",
		padding = 8,
	})
	banner.holder.Visible = false
	local bannerText = Type.label({
		parent = banner.content,
		text = "",
		role = Theme.type.section,
		size = 20,
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -52, 0.58, 0),
		position = UDim2.fromOffset(48, 0),
		scaled = true,
		name = "Text",
	})
	local bannerDetail = Type.label({
		parent = banner.content,
		text = "",
		role = Theme.type.caption,
		size = 13,
		color = Theme.text.onPaperSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -52, 0.38, 0),
		position = UDim2.new(0, 48, 0.6, 0),
		scaled = true,
		name = "Detail",
	})
	local bannerBadge: Frame? = nil
	local bannerTeam = 0

	-- The feed: the last two objective lines.
	local feed = Instance.new("Frame")
	feed.Name = "Feed"
	feed.BackgroundTransparency = 1
	feed.Parent = frame
	local feedLines: { TextLabel } = {}
	for index = 1, CaptureHudView.FEED_LINES do
		feedLines[index] = Type.label({
			parent = feed,
			text = "",
			role = Theme.type.caption,
			size = 15,
			color = Theme.text.onNight,
			align = Enum.TextXAlignment.Right,
			box = UDim2.new(1, 0, 0, 24),
			position = UDim2.fromOffset(0, (index - 1) * 26),
			shadow = true,
			name = "Line" .. index,
		})
	end
	local feedLog: { { text: string, tone: string, untilAt: number } } = {}

	-- The rules card at round start.
	local rules = Shapes.new({
		kind = "panel",
		material = "paperRaised",
		parent = frame,
		size = UDim2.fromOffset(560, 140),
		name = "RulesCard",
		plate = "s",
		padding = 14,
	})
	rules.holder.Visible = false
	Type.label({
		parent = rules.content,
		text = CaptureHudView.RULES.headline,
		role = Theme.type.section,
		size = 22,
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 30),
		scaled = true,
		name = "Headline",
	})
	local ruleLabels: { TextLabel } = {}
	for index, line in CaptureHudView.RULES.lines do
		ruleLabels[index] = Type.label({
			parent = rules.content,
			text = line,
			role = Theme.type.caption,
			size = 16,
			color = Theme.text.onPaperSecondary,
			align = Enum.TextXAlignment.Center,
			box = UDim2.new(1, 0, 0, 24),
			position = UDim2.fromOffset(0, 34 + (index - 1) * 26),
			scaled = true,
			name = "Rule" .. index,
		})
	end

	-- Layout ---------------------------------------------------------------------------------------
	local layout: CaptureLayout.Layout? = nil
	local carrying = false
	local plateOn = false

	local function placeSlips()
		local current = layout
		if not current then
			return
		end
		Kit.place(plate.holder, if carrying then current.carryPlate else current.plate)
		Kit.place(banner.holder, CaptureLayout.bannerRect(current, carrying, plateOn))
	end
	Kit.layout(root, frame, function(canvas)
		local size = SettingsView.BUTTON_SCALE[Session.settings().MobileButtonSize or "default"]
			or 1
		local laid = CaptureLayout.hud(canvas, size)
		layout = laid
		Kit.place(mine.shape.holder, laid.mine)
		Kit.place(theirs.shape.holder, laid.theirs)
		Kit.place(timer.holder, laid.clock)
		Kit.place(cardMine.shape.holder, laid.cardMine)
		Kit.place(cardTheirs.shape.holder, laid.cardTheirs)
		Kit.place(prompt.holder, laid.prompt)
		Kit.place(rules.holder, laid.rules)
		-- As many rule lines as the card's height holds (a phone keeps the first one or two).
		local fit = math.clamp(math.floor((laid.rules.h - 56) / 26), 0, #ruleLabels)
		for index, label in ruleLabels do
			label.Visible = index <= fit
		end
		feed.Position = UDim2.fromOffset(laid.feed.x, laid.feed.y)
		feed.Size = UDim2.fromOffset(laid.feed.w, laid.feed.h)
		feed.Visible = laid.feed.w > 0
		placeSlips()
	end)

	-- Beats ----------------------------------------------------------------------------------------
	local bannerToken = 0
	local function showBanner(beat: CaptureHudView.Beat)
		bannerToken += 1
		local mineToken = bannerToken
		bannerText.Text = beat.text
		bannerDetail.Text = beat.detail or ""
		local team = beat.team
		if bannerBadge and bannerTeam ~= team then
			bannerBadge:Destroy()
			bannerBadge = nil
		end
		if team and CaptureTeamView.isTeam(team) and not bannerBadge then
			bannerTeam = team
			local made = TeamMark.badge({
				parent = banner.content,
				team = team,
				relation = CaptureTeamView.relation(CaptureClient.myTeam(), team),
				size = 38,
				pattern = true,
				name = "Badge",
			})
			made.AnchorPoint = Vector2.new(0, 0.5)
			made.Position = UDim2.new(0, 2, 0.5, 0)
			bannerBadge = made
		end
		banner.setEdge(
			if beat.tone == "bad"
				then Theme.state.dangerInk
				elseif beat.tone == "good" then Theme.state.successInk
				else Theme.line.ink,
			3
		)
		banner.holder.Visible = true
		rules.holder.Visible = false -- a beat has started: the round-start card steps aside
		Motion.stamp(banner.holder)
		task.delay(CaptureHudView.BANNER_SECONDS, function()
			if alive and mineToken == bannerToken and banner.holder.Parent then
				banner.holder.Visible = false
			end
		end)
	end

	local function repaintFeed()
		local now = os.clock()
		for index = #feedLog, 1, -1 do
			if feedLog[index].untilAt < now then
				table.remove(feedLog, index)
			end
		end
		for index, label in feedLines do
			local row = feedLog[#feedLog - (index - 1)]
			label.Text = if row then row.text else ""
		end
	end

	local function onEvent(event: { [string]: any })
		if not alive then
			return
		end
		local beat = CaptureHudView.describe(event, {
			myTeam = CaptureClient.myTeam(),
			myUserId = Session.player.UserId,
			nameOf = nameOf,
		})
		if not beat then
			return
		end
		table.insert(feedLog, {
			text = beat.text,
			tone = beat.tone :: string,
			untilAt = os.clock() + CaptureHudView.FEED_SECONDS,
		})
		while #feedLog > CaptureHudView.FEED_LINES do
			table.remove(feedLog, 1)
		end
		repaintFeed()
		if beat.banner then
			showBanner(beat)
		end
	end
	table.insert(cleanups, CaptureClient.onEvent(onEvent))

	-- Live numbers ----------------------------------------------------------------------------------
	local promptKind = "" -- the prompt kind the view wants now
	local promptHidden = false -- a carry hint past its first CARRY_PROMPT_LIMIT showings
	local promptShownAt = 0
	local function update()
		if not alive then
			return
		end
		local myTeam = CaptureClient.myTeam()
		local hud = CaptureHudView.build(CaptureClient.snapshot(), myTeam, CaptureClient.clock(), {
			myTeam = myTeam,
			myUserId = Session.player.UserId,
			nameOf = nameOf,
		})
		paintPlate(mine, hud.mine, "ally", true)
		paintPlate(theirs, hud.theirs, "enemy", false)
		setText(clock, hud.phase.timer)
		clock.TextColor3 = if hud.phase.final then Theme.state.warning else Theme.text.onNight
		paintCard(cardMine, hud.cards.mine)
		paintCard(cardTheirs, hud.cards.theirs)

		-- The state plate (Last Stand / Sudden Death).
		local phase = hud.phase
		local wantPlate = phase.word ~= nil
		if wantPlate ~= plateOn or carrying ~= hud.carrying then
			plateOn = wantPlate
			carrying = hud.carrying
			plate.holder.Visible = wantPlate
			placeSlips()
		end
		if wantPlate then
			setText(plateWord, phase.word or "")
			setText(plateRule, phase.rule or "")
			setText(plateRole, phase.role or "")
			barFill.Size = UDim2.fromScale(phase.bar or 0, 1)
		end

		-- The one prompt: pending and stolen stay while true; the carry hint shows for the first
		-- carries of a session, a few seconds each.
		local want = hud.prompt
		local kind = if want then want.kind else ""
		local now = os.clock()
		if kind ~= promptKind then
			promptKind = kind
			promptShownAt = now
			promptHidden = want ~= nil
				and want.kind == "carry"
				and not CaptureHudView.carryPrompt(counts)
			if want and not promptHidden then
				setText(promptText, want.text)
				setText(promptDetail, want.detail or "")
				prompt.holder.Visible = true
				Motion.stamp(prompt.holder)
			else
				prompt.holder.Visible = false
			end
		elseif want and prompt.holder.Visible then
			-- Same prompt: keep its words current (who has your pumpkin); a carry hint times out.
			setText(promptText, want.text)
			setText(promptDetail, want.detail or "")
			if want.kind == "carry" and now - promptShownAt > CaptureHudView.PROMPT_SECONDS then
				prompt.holder.Visible = false
			end
		end
		repaintFeed()
	end

	local rulesCard = CaptureHudView.rulesCard(counts)
	if rulesCard then
		rules.holder.Visible = true
		Motion.stamp(rules.holder)
		task.delay(CaptureHudView.RULES_SECONDS, function()
			if alive and rules.holder.Parent then
				rules.holder.Visible = false
			end
		end)
	end

	table.insert(cleanups, CaptureClient.onChanged(update))
	task.spawn(function()
		while alive do
			update()
			task.wait(TICK)
		end
	end)

	return {
		frame = frame,
		destroy = function()
			alive = false
			for _, cleanup in cleanups do
				cleanup()
			end
			frame:Destroy()
			keep.destroy()
		end,
		enableChoice = nil,
		setSections = nil,
	}
end

-- True while the match folder says this round is Capture the Pumpkin.
function CaptureHud.isCapture(folder: Instance): boolean
	return folder:GetAttribute("Mode") == CaptureClient.MODE_ID
end

return CaptureHud
