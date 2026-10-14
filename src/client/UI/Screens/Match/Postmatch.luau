--!strict
-- The postmatch sequence (FINAL_PASS_V1_1 §4): Top 3 → Scoreboard → Rewards → the choice, from the
-- server's frozen board (MatchState.Results) and this player's own settled result
-- (SpkData.Rewards). Pure view models in UX/PostmatchView; reading them never settles anything.
--
--   Top 3      ribbons over TEMP plinths (the plinths are a 3D stage: EXPORTED/AUTHORED ART
--              REQUIRED), live portraits, reveal 3rd → 2nd → 1st, the winner 1.6×, skippable,
--              auto-continue after 6 s with visible progress.
--   Scoreboard a night ledger, one candle YOU row, Held, Steals and Score from the board (real
--              columns only).
--   Rewards    "Nice haunting!" with taped paper tiles carrying the settled amounts only.
--   Choice     under the rewards once the server accepts it: PLAY NEXT / BACK TO TOWN (Hub, same
--              server), PLAY AGAIN / BACK TO SPOOKSIDE (Match server).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local UX = Shared:WaitForChild("UX")
local PostmatchView = require(UX:WaitForChild("PostmatchView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)
local Focus = require(Ink.Focus)
local Motion = require(Ink.Motion)

local Postmatch = {}

export type Mounted = { frame: Frame, destroy: () -> (), enableChoice: (() -> ())? }

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "A monster"
end

local function modeName(): string
	local view = Session.data("CurrentGame")
	local mode = typeof(view) == "table" and view.modeId and ModeCatalog.get(view.modeId)
	return if mode then mode.displayName else "Keep the Pumpkin"
end

local function layer(root: Frame, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	local scrim = Instance.new("Frame")
	scrim.Name = "Scrim"
	scrim.BorderSizePixel = 0
	scrim.BackgroundColor3 = Theme.surface.scrim
	scrim.BackgroundTransparency = Theme.alpha.scrimResults
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.Parent = frame
	return frame
end

local function sheet(frame: Frame, root: Frame, width: number, height: number): Shapes.Shape
	local canvas = Kit.canvas(root)
	local shape = Shapes.new({
		kind = "sheet",
		material = "night",
		parent = frame,
		size = UDim2.fromOffset(math.min(width, canvas.w - 32), math.min(height, canvas.h - 24)),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "Sheet",
		plate = "night",
		padding = 28,
	})
	shape.setFill(Theme.surface.night, Theme.alpha.nightSheet)
	Motion.enter(shape.holder, Vector2.new(0, 24), Theme.motion.panelIn)
	return shape
end

-- Top 3 ------------------------------------------------------------------------------------------

function Postmatch.top3(root: Frame, folder: Folder, onSkip: () -> ()): Mounted
	local frame = layer(root, "Top3")
	local results = Session.json(folder, "Results")
	local slots = PostmatchView.top3(results, Session.player.UserId, nameOf)
	local board = PostmatchView.scoreboard(results, Session.player.UserId, nameOf)
	local alive = true
	Type.label({
		parent = frame,
		text = modeName(),
		role = Theme.type.kicker,
		color = Theme.state.focus,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, 20),
		position = UDim2.new(0.5, 0, 0, 24),
		anchor = Vector2.new(0.5, 0),
		shadow = true,
	})
	Type.label({
		parent = frame,
		text = "Top Keepers",
		role = Theme.type.display,
		size = 64,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, 72),
		position = UDim2.new(0.5, 0, 0, 46),
		anchor = Vector2.new(0.5, 0),
		scaled = true,
		shadow = true,
	})
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.BackgroundTransparency = 1
	stage.AnchorPoint = Vector2.new(0.5, 1)
	stage.Position = UDim2.new(0.5, 0, 1, -120)
	stage.Size = UDim2.fromOffset(1200, 640)
	stage.Parent = frame
	local fit = Instance.new("UIScale")
	fit.Parent = stage
	Kit.layout(root, frame, function(canvas)
		fit.Scale = math.min(1, (canvas.h - 240) / 640, (canvas.w - 32) / 1200)
	end)
	-- 2nd left, 1st centre (1.6× taller), 3rd right: uneven, crooked, a contact shadow each.
	local X: { [number]: number } = { [1] = 0.5, [2] = 0.2, [3] = 0.8 }
	local reveals: { [number]: Frame } = {}
	for _, slot in slots do
		local column = Instance.new("Frame")
		column.Name = "Place" .. slot.placement
		column.BackgroundTransparency = 1
		column.AnchorPoint = Vector2.new(0.5, 1)
		column.Position = UDim2.fromScale(X[slot.placement], 1)
		local plinthH = math.floor(170 * slot.scale)
		column.Size = UDim2.fromOffset(if slot.placement == 1 then 380 else 280, 640)
		column.Parent = stage
		-- TEMP plinth: the approved plinths are a Blender stage. EXPORTED/AUTHORED ART REQUIRED.
		local plinth = Shapes.new({
			kind = "panel",
			material = if slot.placement == 1 then "paperRaised" else "paperShade",
			parent = column,
			size = UDim2.new(1, -20, 0, plinthH),
			position = UDim2.new(0.5, 0, 1, -40),
			anchor = Vector2.new(0.5, 1),
			name = "Plinth",
			plate = "m",
			tilt = ({ 0, -1.5, 1.5 })[slot.placement],
		})
		plinth.holder:SetAttribute("TempArt", "plinth: EXPORTED/AUTHORED ART REQUIRED")
		Type.label({
			parent = plinth.content,
			text = tostring(slot.placement),
			role = Theme.type.display,
			size = math.floor(plinthH * 0.6),
			color = if slot.placement == 1 then Theme.state.focus else Theme.text.onPaper,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 1),
			scaled = true,
		})
		if slot.placement == 1 then
			-- Two candles on the winner's plinth (TEMP shapes; candle halo is exported art).
			for _, x in { 0.12, 0.88 } do
				local candle = Instance.new("Frame")
				candle.Name = "Candle"
				candle.BorderSizePixel = 0
				candle.BackgroundColor3 = Theme.palette.bone
				candle.AnchorPoint = Vector2.new(0.5, 1)
				candle.Position = UDim2.new(x, 0, 1, -40 - plinthH)
				candle.Size = UDim2.fromOffset(10, 34)
				candle:SetAttribute("TempArt", "candle")
				candle.Parent = column
				local flame = Instance.new("Frame")
				flame.BorderSizePixel = 0
				flame.BackgroundColor3 = Theme.palette.candleBright
				flame.AnchorPoint = Vector2.new(0.5, 1)
				flame.Position = UDim2.fromScale(0.5, 0)
				flame.Size = UDim2.fromOffset(10, 14)
				local round = Instance.new("UICorner")
				round.CornerRadius = UDim.new(1, 0)
				round.Parent = flame
				flame.Parent = candle
			end
		end
		local portrait = Pieces.portrait(
			column,
			slot.monster,
			UDim2.new(1, 0, 0, math.floor(260 * slot.scale)),
			200
		)
		portrait.AnchorPoint = Vector2.new(0.5, 1)
		portrait.Position = UDim2.new(0.5, 0, 1, -40 - plinthH + 6)
		local ribbon = Shapes.new({
			kind = "ribbon",
			material = if slot.isMe then "candle" else "paperRaised",
			parent = column,
			size = UDim2.new(
				1,
				if slot.placement == 1 then 50 else 20,
				0,
				if slot.placement == 1 then 62 else 52
			),
			position = UDim2.fromScale(0.5, 1),
			anchor = Vector2.new(0.5, 1),
			name = "Ribbon",
			plate = "s",
			padding = 10,
			tilt = ({ -1, 1, -1.5 })[slot.placement],
		})
		Type.label({
			parent = ribbon.content,
			text = slot.name .. (if slot.isMe then "  · YOU" else ""),
			role = Theme.type.section,
			size = if slot.placement == 1 then 24 else 19,
			color = Theme.text.onPaper,
			box = UDim2.fromScale(0.68, 1),
			scaled = true,
		}).Text = slot.name
			.. (if slot.isMe then "  · YOU" else "")
		Type.label({
			parent = ribbon.content,
			text = slot.score,
			role = Theme.type.score,
			size = if slot.placement == 1 then 32 else 24,
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Right,
			box = UDim2.fromScale(0.32, 1),
			position = UDim2.fromScale(0.68, 0),
			scaled = true,
		})
		column.Visible = false
		reveals[slot.placement] = column
	end
	-- Reveal 3rd → 2nd → 1st (Reduced Motion: all at once).
	task.spawn(function()
		for _, placement in PostmatchView.REVEAL_ORDER do
			local column = reveals[placement]
			if column and alive then
				column.Visible = true
				Motion.stamp(column)
				if not Motion.reduced() then
					task.wait(0.45)
				end
			end
		end
	end)
	-- Footer: where I placed, CONTINUE (skip), the auto-continue progress.
	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0.5, 1)
	footer.Position = UDim2.new(0.5, 0, 1, -24)
	footer.Size = UDim2.fromOffset(820, 64)
	footer.Parent = frame
	Pieces.list(footer, 20, true, Enum.HorizontalAlignment.Center)
	if board.header then
		local placed = Type.label({
			parent = footer,
			text = board.header,
			role = Theme.type.body,
			color = Theme.text.onNight,
			box = UDim2.fromScale(0, 1),
			order = 1,
			shadow = true,
		})
		placed.AutomaticSize = Enum.AutomaticSize.X
		placed.FontFace = Theme.font.uiBold
	end
	local continue = Controls.button({
		parent = footer,
		text = "Continue",
		style = "candle",
		glyph = "confirm",
		size = UDim2.fromOffset(240, 56),
		order = 2,
		onClick = onSkip,
	})
	local _, setProgress = Pieces.tube(footer, UDim2.fromOffset(120, 8), Theme.state.focus, 3)
	local started = os.clock()
	task.spawn(function()
		while alive do
			local fraction = (os.clock() - started) / PostmatchView.TOP3_AUTO_SECONDS
			setProgress(math.min(1, fraction))
			if fraction >= 1 then
				onSkip()
				return
			end
			task.wait(0.25)
		end
	end)
	local start = Focus.apply("PM-10", { continue = continue.button })
	Kit.openModal("results", onSkip, frame)
	if start then
		Focus.start(start)
	end
	return {
		frame = frame,
		destroy = function()
			alive = false
			Kit.closeModal("results")
			frame:Destroy()
		end,
	}
end

-- Scoreboard ---------------------------------------------------------------------------------------

function Postmatch.scoreboard(root: Frame, folder: Folder, onSkip: () -> ()): Mounted
	local frame = layer(root, "Scoreboard")
	local board =
		PostmatchView.scoreboard(Session.json(folder, "Results"), Session.player.UserId, nameOf)
	local shape = sheet(frame, root, 1000, 760)
	local content = shape.content
	Type.label({
		parent = content,
		text = modeName(),
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(0.6, 0, 0, 18),
	})
	Type.label({
		parent = content,
		text = "Scoreboard",
		role = Theme.type.screen,
		color = Theme.text.onNight,
		box = UDim2.new(0.6, 0, 0, 36),
		position = UDim2.fromOffset(0, 18),
	})
	if board.header then
		Type.label({
			parent = content,
			text = board.header,
			role = Theme.type.body,
			color = Theme.text.onNight,
			align = Enum.TextXAlignment.Right,
			box = UDim2.new(0.4, 0, 0, 36),
			position = UDim2.new(0.6, 0, 0, 12),
		}).FontFace =
			Theme.font.uiBold
	end
	-- Columns: # · PLAYER · MONSTER · HELD · STEALS · SCORE (Steals only when the board has them).
	local withSteals = board.rows[1] ~= nil and board.rows[1].steals ~= nil
	local COLUMNS = {
		{ key = "place", label = "#", x = 0, w = 0.07, align = Enum.TextXAlignment.Center },
		{
			key = "name",
			label = "Player",
			x = 0.09,
			w = if withSteals then 0.34 else 0.4,
			align = Enum.TextXAlignment.Left,
		},
		{
			key = "monster",
			label = "Monster",
			x = if withSteals then 0.44 else 0.5,
			w = 0.18,
			align = Enum.TextXAlignment.Left,
		},
		{
			key = "held",
			label = "Held",
			x = if withSteals then 0.62 else 0.7,
			w = 0.12,
			align = Enum.TextXAlignment.Right,
		},
	}
	if withSteals then
		table.insert(COLUMNS, {
			key = "steals",
			label = "Steals",
			x = 0.75,
			w = 0.1,
			align = Enum.TextXAlignment.Right,
		})
	end
	table.insert(
		COLUMNS,
		{ key = "score", label = "Score", x = 0.86, w = 0.13, align = Enum.TextXAlignment.Right }
	)
	local head = Instance.new("Frame")
	head.Name = "Columns"
	head.BackgroundTransparency = 1
	head.Position = UDim2.fromOffset(0, 66)
	head.Size = UDim2.new(1, -12, 0, 22)
	head.Parent = content
	for _, column in COLUMNS do
		Type.label({
			parent = head,
			text = column.label,
			role = Theme.type.hudLabel,
			size = 12,
			color = Theme.text.onNightSecondary,
			align = column.align,
			box = UDim2.fromScale(column.w, 1),
			position = UDim2.fromScale(column.x, 0),
		})
	end
	local rows = Instance.new("ScrollingFrame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.Position = UDim2.fromOffset(0, 92)
	rows.Size = UDim2.new(1, 0, 1, -92 - 72)
	rows.CanvasSize = UDim2.new()
	rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rows.ScrollingDirection = Enum.ScrollingDirection.Y
	rows.ScrollBarThickness = 6
	rows.ScrollBarImageColor3 = Theme.text.onNightSecondary
	rows.Selectable = false
	rows.Parent = content
	Pieces.list(rows, 2, false).VerticalAlignment = Enum.VerticalAlignment.Top
	local ownRow: Frame? = nil
	for index, row in board.rows do
		local line = Instance.new("Frame")
		line.Name = "Row" .. index
		line.BorderSizePixel = 0
		line.BackgroundColor3 = Theme.surface.candle
		line.BackgroundTransparency = if row.isMe then 0 else 1
		line.Size = UDim2.new(1, -12, 0, 42)
		line.LayoutOrder = index
		line.Parent = rows
		local ink = if row.isMe then Theme.text.onCandle else Theme.text.onNight
		local alpha = if row.left then Theme.alpha.left else 0
		local values: { [string]: string } = {
			place = row.place,
			name = row.name,
			monster = row.monster .. (if row.left then " · Left" else ""),
			held = row.held,
			steals = row.steals or "",
			score = row.score,
		}
		for _, column in COLUMNS do
			local isPodium = column.key == "place" and row.podium
			local label = Type.label({
				parent = line,
				text = values[column.key],
				role = if column.key == "score"
					then Theme.type.score
					elseif isPodium then Theme.type.rank
					else Theme.type.body,
				size = if column.key == "score"
					then 22
					elseif column.key == "monster" then 16
					else 19,
				color = if isPodium and not row.isMe then Theme.state.focus else ink,
				align = column.align,
				box = UDim2.fromScale(column.w, 1),
				position = UDim2.fromScale(column.x, 0),
			})
			label.TextTransparency = alpha
			if column.key == "name" and row.isMe then
				label.Text = row.name .. "  · YOU"
				label.FontFace = Theme.font.uiHeavy
			end
		end
		if not row.isMe then
			local divider = Instance.new("Frame")
			divider.BorderSizePixel = 0
			divider.BackgroundColor3 = Theme.line.moon
			divider.BackgroundTransparency = Theme.alpha.moonLine
			divider.Size = UDim2.new(1, 0, 0, 1)
			divider.Position = UDim2.fromScale(0, 1)
			divider.Parent = line
		else
			line.Selectable = true
			Focus.prepare(line)
			ownRow = line
		end
	end
	Type.label({
		parent = content,
		text = "Held = total time holding the pumpkin",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(0.6, 0, 0, 56),
		position = UDim2.new(0, 0, 1, -56),
	})
	local continue = Controls.button({
		parent = content,
		text = "Continue",
		style = "candle",
		glyph = "confirm",
		size = UDim2.fromOffset(220, 56),
		position = UDim2.fromScale(1, 1),
		anchor = Vector2.new(1, 1),
		onClick = onSkip,
	})
	local start = Focus.apply("PM-20", { ownRow = ownRow, continue = continue.button })
	Kit.openModal("results", nil, frame)
	if start then
		Focus.start(start)
	end
	return {
		frame = frame,
		destroy = function()
			Kit.closeModal("results")
			frame:Destroy()
		end,
	}
end

-- Rewards and the choice ---------------------------------------------------------------------------

export type ChoiceContext = {
	role: string,
	countdown: () -> string, -- "Back in town in 0:25" (the server's deadline)
	sent: ((action: string) -> ())?, -- a Match server's choice leaves it (its travel card)
}

local TILE_ICONS: { [string]: Icons.Name } =
	{ xp = "xp", coins = "coin", mastery = "flame", passXp = "rewards" }

function Postmatch.rewards(root: Frame, folder: Folder, ctx: ChoiceContext): Mounted
	local frame = layer(root, "Rewards")
	local alive = true
	local shape = sheet(frame, root, 1060, 600)
	local content = shape.content
	local kicker = Type.label({
		parent = content,
		text = "",
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(0.7, 0, 0, 18),
	})
	Type.label({
		parent = content,
		text = "Nice haunting!",
		role = Theme.type.title,
		size = 52,
		color = Theme.text.onNight,
		box = UDim2.new(0.7, 0, 0, 60),
		position = UDim2.fromOffset(0, 20),
		scaled = true,
	})
	Type.label({
		parent = content,
		text = "Here's your haul.",
		role = Theme.type.note,
		color = Theme.state.focus,
		align = Enum.TextXAlignment.Right,
		box = UDim2.new(0.3, 0, 0, 40),
		position = UDim2.new(0.7, 0, 0, 20),
		name = "MarginNote",
	})
	local tiles = Instance.new("Frame")
	tiles.Name = "Tiles"
	tiles.BackgroundTransparency = 1
	tiles.Position = UDim2.fromOffset(0, 104)
	tiles.Size = UDim2.new(1, 0, 0, 280)
	tiles.Parent = content
	Pieces.list(tiles, 24, true).VerticalAlignment = Enum.VerticalAlignment.Top
	local notes = Type.label({
		parent = content,
		text = "",
		role = Theme.type.body,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.fromScale(1, 0),
		position = UDim2.fromOffset(0, 396),
		name = "Notes",
	})
	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	footer.Size = UDim2.new(1, 0, 0, 60)
	footer.Parent = content
	local countdown = Type.label({
		parent = footer,
		text = "",
		role = Theme.type.compact,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromScale(0.45, 1),
		name = "Countdown",
	})
	local buttons = Instance.new("Frame")
	buttons.Name = "Choice"
	buttons.BackgroundTransparency = 1
	buttons.AnchorPoint = Vector2.new(1, 0)
	buttons.Position = UDim2.fromScale(1, 0)
	buttons.Size = UDim2.fromScale(0.55, 1)
	buttons.Visible = false
	buttons.Parent = footer
	Pieces.list(buttons, 16, true, Enum.HorizontalAlignment.Right)

	local shownKey: string? = nil
	local function render()
		local raw = Session.rawData("Rewards")
		if raw == shownKey then
			return
		end
		shownKey = raw
		local view = PostmatchView.rewards(
			Session.data("Rewards"),
			folder:GetAttribute("MatchId") :: any,
			modeName()
		)
		kicker.Text = view.kicker or string.upper(modeName())
		for _, child in tiles:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		for index, tile in view.tiles do
			local card = Shapes.new({
				kind = "panel",
				material = "paperRaised",
				parent = tiles,
				size = UDim2.fromOffset(220, 250),
				name = tile.kind,
				plate = "s",
				padding = 16,
				order = index,
				tilt = ({ -1, 0.8, -0.6, 1.2 })[index] or 0,
			})
			local tape = Instance.new("Frame")
			tape.Name = "Tape"
			tape.BorderSizePixel = 0
			tape.BackgroundColor3 = Theme.surface.paperShade
			tape.BackgroundTransparency = 0.15
			tape.Size = UDim2.fromOffset(58, 22)
			tape.AnchorPoint = Vector2.new(0.5, 0.5)
			tape.Position = UDim2.fromScale(0.5, 0)
			tape.Rotation = -3
			tape.ZIndex = 6
			tape:SetAttribute("TempArt", "tape")
			tape.Parent = card.holder
			local watermark = Instance.new("CanvasGroup")
			watermark.Name = "CurlWatermark"
			watermark.BackgroundTransparency = 1
			watermark.GroupTransparency = 0.94
			watermark.Size = UDim2.fromOffset(64, 64)
			watermark.AnchorPoint = Vector2.new(1, 1)
			watermark.Position = UDim2.fromScale(1, 1)
			watermark.Parent = card.content
			Icons.new("curl", 64, watermark, Theme.text.onPaper)
			Pieces.list(card.content, 8, false, Enum.HorizontalAlignment.Center)
			Icons.new(TILE_ICONS[tile.kind] or "rewards", 84, card.content, Theme.text.onPaper).LayoutOrder =
				1
			local amount = Type.label({
				parent = card.content,
				text = "+0",
				role = Theme.type.score,
				size = 34,
				color = Theme.text.onPaper,
				align = Enum.TextXAlignment.Center,
				order = 2,
				name = "Amount",
			})
			-- The candle misprint under the amount (offset 3,2), legibility first.
			local misprint = amount:Clone()
			misprint.Name = "Misprint"
			misprint.TextColor3 = Theme.state.focus
			misprint.Position = UDim2.fromOffset(3, 2)
			misprint.ZIndex = amount.ZIndex - 1
			misprint.Parent = amount
			Type.label({
				parent = card.content,
				text = tile.label,
				role = Theme.type.hudLabel,
				color = Theme.text.onPaperSecondary,
				align = Enum.TextXAlignment.Center,
				order = 3,
			})
			Motion.count(amount, 0, tile.amount, function(n: number)
				local text = string.format("+%d", math.floor(n + 0.5))
				misprint.Text = text
				return text
			end)
		end
		if view.levelUp then
			Pieces.stamp({
				parent = tiles,
				text = "Level " .. view.levelUp,
				tone = "candle",
				size = 30,
				tilt = 6,
			}).LayoutOrder =
				99
		end
		notes.Text = table.concat(view.notes, "\n")
	end
	render()
	local choiceStart: GuiObject? = nil

	local function enableChoice()
		if buttons.Visible then
			return
		end
		local choice = PostmatchView.choice(ctx.role)
		if not choice then
			return
		end
		local spec = choice :: PostmatchView.Choice
		buttons.Visible = true
		local function send(action: string)
			local intent = if action == "PLAY_NEXT" then "casual.playAgain" else "hub.return"
			local result = Session.request(intent, {})
			if not result.ok then
				countdown.Text = SliceViews.errorText(result.code)
			elseif ctx.sent then
				ctx.sent(action)
			end
		end
		local secondary = Controls.button({
			parent = buttons,
			text = spec.secondaryLabel,
			style = "paper",
			glyph = "back",
			small = true,
			size = UDim2.fromOffset(250, 56),
			order = 1,
			name = "Secondary",
			onClick = function()
				send(spec.secondary) -- RETURN_SOCIAL → hub.return (CurrentGame.INTENTS)
			end,
		})
		local primary = Controls.button({
			parent = buttons,
			text = spec.primaryLabel,
			style = "candle",
			glyph = "confirm",
			size = UDim2.fromOffset(250, 56),
			order = 2,
			name = "Primary",
			onClick = function()
				send(spec.primary) -- PLAY_NEXT → casual.playAgain (CurrentGame.INTENTS)
			end,
		})
		choiceStart =
			Focus.apply("PM-40", { primary = primary.button, secondary = secondary.button })
		Kit.openModal("results", function()
			Focus.start(secondary.button)
		end, frame)
		if choiceStart then
			Focus.start(choiceStart)
		end
	end

	task.spawn(function()
		while alive do
			render()
			countdown.Text = ctx.countdown()
			task.wait(0.5)
		end
	end)
	return {
		frame = frame,
		destroy = function()
			alive = false
			Kit.closeModal("results")
			frame:Destroy()
		end,
		enableChoice = enableChoice,
	}
end

return Postmatch
