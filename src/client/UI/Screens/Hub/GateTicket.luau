--!strict
-- The Gate Ticket (FINAL_PASS_V1_1 §3, CURRENT-GAME state sheet): one crooked candle ticket,
-- bottom-right, that IS this Hub server's Current Game. Kicker (mode · map), the big word (what
-- pressing does), the status line (dot + words, never colour alone) and the stub stamp. The face
-- comes from UX/GateTicketView; this module only draws it. EXPORTED ART REQUIRED: the bites,
-- perforation and crooked edge are TEMP shapes from Ink/Shapes until the 9-slice exists.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UX = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX")
local GateTicketView = require(UX:WaitForChild("GateTicketView"))
local Lettering = require(UX:WaitForChild("Lettering"))
local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Motion = require(Ink.Motion)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)
local Focus = require(Ink.Focus)
local Glyphs = require(Ink.Glyphs)
local Controls = require(Ink.Controls)
local Feel = require(Ink.Feel)

local GateTicket = {}

local P = Theme.palette

local DOTS: { [GateTicketView.Dot]: Color3 } = {
	soon = P.amberInk,
	live = P.mossInk,
	muted = P.inkMuted,
	rest = P.roseInk,
	ok = P.mossInk,
}

export type Ticket = {
	holder: Frame,
	button: TextButton,
	render: (GateTicketView.Ticket, string) -> (),
	place: ({ x: number, y: number, w: number, h: number }) -> (),
	stamp: () -> (),
}

function GateTicket.new(
	parent: Instance,
	stubFraction: number,
	onPress: () -> (),
	onLeave: (() -> ())?,
	onWatch: (() -> ())?
): Ticket
	local shape = Shapes.new({
		kind = "gateTicket",
		material = "candle",
		parent = parent,
		name = "GateTicket",
		plate = "l",
		stubFraction = stubFraction,
		-- No tilt: a rotated object stops clipping, and the bites are notches clipped into the
		-- paper. The off-true plate and the hand-cut layer keep it crooked.
		tilt = 0,
	})
	local holder = shape.holder
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1 - stubFraction, 1)
	body.Parent = shape.content
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.074, 0) -- 40 of 540, the bite included
	pad.PaddingRight = UDim.new(0, 12)
	pad.PaddingTop = UDim.new(0.11, 0)
	pad.PaddingBottom = UDim.new(0.11, 0)
	pad.Parent = body

	local kickerRow = Instance.new("Frame")
	kickerRow.Name = "Kicker"
	kickerRow.BackgroundTransparency = 1
	kickerRow.Size = UDim2.fromScale(1, 0.16)
	kickerRow.Parent = body
	local kickerIcon = Icons.new("pumpkin", 14, kickerRow)
	kickerIcon.AnchorPoint = Vector2.new(0, 0.5)
	kickerIcon.Position = UDim2.fromScale(0, 0.5)
	local kicker = Type.label({
		parent = kickerRow,
		text = "",
		role = Theme.type.kicker,
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, -20, 1, 0),
		position = UDim2.fromOffset(20, 0),
		scaled = true,
	})

	local wordRow = Instance.new("Frame")
	wordRow.Name = "WordRow"
	wordRow.BackgroundTransparency = 1
	wordRow.Size = UDim2.fromScale(1, 0.46)
	wordRow.Position = UDim2.fromScale(0, 0.18)
	wordRow.Parent = body
	local glyph = Glyphs.cap(wordRow, "confirm", 30, true, false)
	glyph.holder.AnchorPoint = Vector2.new(0, 0.5)
	glyph.holder.Position = UDim2.fromScale(0, 0.5)
	local word = Type.label({
		parent = wordRow,
		text = "PLAY",
		role = Theme.type.hero,
		color = Theme.text.onCandle,
		box = UDim2.fromScale(1, 1),
		scaled = true,
		name = "Word",
	})
	-- The word in SPOOKSIDE lettering (PLAY, READY, JOIN NOW, YOU'RE IN) once its image is
	-- uploaded: a pale cut-paper face with its ink outline on the candle, held to the word's
	-- aspect and left-aligned like the text. The label stays the fallback (and the semantic word)
	-- for words not drawn (NEXT GAME, QUEUED, STEP IN) and while an image is pending.
	local wordArt = Instance.new("ImageLabel")
	wordArt.Name = "WordLettering"
	wordArt.BackgroundTransparency = 1
	wordArt.ScaleType = Enum.ScaleType.Fit
	wordArt.ImageColor3 = Theme.surface.paperRaised
	wordArt.Visible = false
	wordArt.Parent = wordRow
	local wordAspect = Instance.new("UIAspectRatioConstraint")
	wordAspect.Parent = wordArt
	local function placeWord(mode: Glyphs.Mode)
		-- Controller players see the A glyph before the word (HUB-SELECTED-controller).
		local shown = mode == "gamepad"
		glyph.set(mode)
		glyph.holder.Visible = shown
		word.Position = UDim2.fromOffset(if shown then 40 else 0, 0)
		word.Size = UDim2.new(1, if shown then -40 else 0, 1, 0)
		-- The image's own padding (about a quarter of a cap) sits outside the row's box.
		wordArt.Position = UDim2.new(0, if shown then 30 else -10, -0.2, 0)
		wordArt.Size = UDim2.new(1, if shown then -30 else 10, 1.4, 0)
	end
	local stopGlyph = Glyphs.watch(placeWord)
	holder.Destroying:Connect(stopGlyph)

	-- "Next: <Mode> · <Map>": what the Hub's rotation plays after this round (the server decides;
	-- this only prints it). Between the word and the status line; empty when none is named.
	local nextRow = Instance.new("Frame")
	nextRow.Name = "Next"
	nextRow.BackgroundTransparency = 1
	nextRow.Size = UDim2.fromScale(1, 0.14)
	nextRow.Position = UDim2.fromScale(0, 0.65)
	nextRow.Parent = body
	local nextText = Type.label({
		parent = nextRow,
		text = "",
		role = Theme.type.kicker,
		color = Theme.text.onPaperSecondary,
		box = UDim2.fromScale(1, 1),
		scaled = true,
		name = "NextText",
	})

	local statusRow = Instance.new("Frame")
	statusRow.Name = "Status"
	statusRow.BackgroundTransparency = 1
	statusRow.Size = UDim2.fromScale(1, 0.2)
	statusRow.Position = UDim2.fromScale(0, 0.8)
	statusRow.Parent = body
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.BorderSizePixel = 0
	dot.Size = UDim2.fromOffset(12, 12)
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.Position = UDim2.fromScale(0, 0.5)
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = dot
	local dotEdge = Instance.new("UIStroke")
	dotEdge.Color = Theme.line.ink
	dotEdge.Thickness = 1.5
	dotEdge.Parent = dot
	dot.Parent = statusRow
	local status = Type.label({
		parent = statusRow,
		text = "",
		role = Theme.type.compact,
		size = 17,
		color = Theme.text.onPaper,
		box = UDim2.new(1, -20, 1, 0),
		position = UDim2.fromOffset(20, 0),
		scaled = true,
		name = "StatusText",
	})
	status.FontFace = Theme.font.uiBold
	-- A sibling above the ticket's own press area (which covers the whole ticket), over the right
	-- end of the status line.
	local leaveChip = Controls.button({
		parent = holder,
		text = "Leave",
		style = "quiet",
		small = true,
		size = UDim2.new(0, 132, 0.24, 0),
		position = UDim2.new(1 - stubFraction, -16, 0.84, 0),
		anchor = Vector2.new(1, 0.5),
		name = "Leave",
		onClick = function()
			if onLeave then
				onLeave()
			end
		end,
	})
	leaveChip.holder.ZIndex = 9
	leaveChip.button.ZIndex = 10
	leaveChip.holder.Visible = false
	-- WATCH shares the Leave chip's place: the server offers it only while nothing else needs it
	-- (a live round this player is not in), so the two never show together.
	local watchChip = Controls.button({
		parent = holder,
		text = "Watch",
		style = "quiet",
		small = true,
		size = UDim2.new(0, 132, 0.24, 0),
		position = UDim2.new(1 - stubFraction, -16, 0.84, 0),
		anchor = Vector2.new(1, 0.5),
		name = "Watch",
		onClick = function()
			if onWatch then
				onWatch()
			end
		end,
	})
	watchChip.holder.ZIndex = 9
	watchChip.button.ZIndex = 10
	watchChip.holder.Visible = false

	local stub = Instance.new("Frame")
	stub.Name = "Stub"
	stub.BackgroundTransparency = 1
	stub.Size = UDim2.fromScale(stubFraction, 1)
	stub.Position = UDim2.fromScale(1 - stubFraction, 0)
	stub.Parent = shape.content
	local curl = Icons.new("curl", 40, stub, Theme.text.onPaper)
	curl.AnchorPoint = Vector2.new(0.5, 0.5)
	curl.Position = UDim2.fromScale(0.5, 0.34)
	local check = Icons.new("check", 34, stub)
	check.AnchorPoint = Vector2.new(0.5, 0.5)
	check.Position = UDim2.fromScale(0.5, 0.34)
	check.Visible = false
	local stubStamp = Instance.new("Frame")
	stubStamp.Name = "StubStamp"
	stubStamp.BackgroundTransparency = 1
	stubStamp.AnchorPoint = Vector2.new(0.5, 0.5)
	stubStamp.Position = UDim2.fromScale(0.5, 0.7)
	stubStamp.Size = UDim2.fromScale(0.74, 0.2)
	stubStamp.Rotation = -6
	stubStamp:SetAttribute("TempArt", "stamp")
	local stampEdge = Instance.new("UIStroke")
	stampEdge.Color = Theme.line.ink
	stampEdge.Thickness = 2.5
	stampEdge.Parent = stubStamp
	stubStamp.Parent = stub
	local stubText = Type.label({
		parent = stubStamp,
		text = "",
		role = Theme.type.kicker,
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 1),
		scaled = true,
	})

	local hit = Instance.new("TextButton")
	hit.Name = "Press"
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 8
	hit.Parent = holder
	Focus.prepare(hit)
	-- PLAY / READY / JOIN NOW: the shared Ink feel (lift, thicker edge, candle glow, squash).
	Feel.wire({ hit = hit, holder = holder, shape = shape })
	-- Only while the ticket is on screen and nothing covers it (the INACTIVE CONTRACT: a book, the
	-- shop or the mode card over the Hub leaves no live PLAY behind it).
	Controls.onActivated(hit, onPress)

	local lastWord = ""
	local function render(ticket: GateTicketView.Ticket, kickerText: string)
		kicker.Text = kickerText
		if ticket.word ~= lastWord then
			lastWord = ticket.word
			word.Text = ticket.word
			local entry = Lettering.forWord(ticket.word)
			local image = entry and Lettering.image(entry.name)
			if entry and image then
				wordArt.Image = image
				wordAspect.AspectRatio = entry.w / entry.h
			end
			wordArt.Visible = image ~= nil
			word.Visible = image == nil
			Motion.stamp(if image then wordArt else word)
		end
		status.Text = ticket.status
		nextText.Text = ticket.nextLine or ""
		nextRow.Visible = ticket.nextLine ~= nil
		local leaving = ticket.leave ~= nil and onLeave ~= nil
		leaveChip.holder.Visible = leaving
		if ticket.leave then
			leaveChip.setText(ticket.leave)
		end
		local watching = ticket.watch ~= nil and onWatch ~= nil
		watchChip.holder.Visible = watching
		if ticket.watch then
			watchChip.setText(ticket.watch)
		end
		status.Size = UDim2.new(1, if leaving or watching then -168 else -20, 1, 0)
		dot.BackgroundColor3 = DOTS[ticket.dot]
		stubText.Text = string.upper(ticket.stub)
		check.Visible = ticket.check
		curl.Visible = not ticket.check
		shape.setMaterial(if ticket.material == "candle" then "candle" else "paperShade")
	end

	return {
		holder = holder,
		button = hit,
		render = render,
		place = function(rect)
			holder.AnchorPoint = Vector2.zero
			holder.Position = UDim2.fromOffset(rect.x, rect.y)
			holder.Size = UDim2.fromOffset(rect.w, rect.h)
		end,
		stamp = function()
			Motion.stamp(holder, 0) -- level: a rotated ticket stops clipping its bites
		end,
	}
end

return GateTicket
