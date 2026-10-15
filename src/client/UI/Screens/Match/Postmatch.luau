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
	Kit.backdrop(frame, Theme.alpha.scrimResults)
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
	-- 2nd left, 1st centre (1.6× taller), 3rd right: uneven, crooked, a contact shadow each. The
	-- columns sit side by side from their real footprints (the widest part is the name ribbon and
	-- its tails), centred as a group, so two or three stands never collide and a 2-player podium
	-- stays centred (Studio review: the winner's ribbon overlapped 2nd place's). The stage is at
	-- least 1200 wide and grows for a shared first, then scales to the canvas.
	local STAGE_W, GAP, TAILS = 1200, 30, 26
	local function columnWidth(slot: PostmatchView.Slot): number
		return if slot.rank == 1 then 380 else 280
	end
	local function ribbonExtra(slot: PostmatchView.Slot): number
		return if slot.rank == 1 then 50 else 0
	end
	local centres: { [number]: number } = {}
	local stageW = STAGE_W
	do
		local order: { PostmatchView.Slot } = {}
		for _, placement in { 2, 1, 3 } do
			for _, slot in slots do
				if slot.placement == placement then
					table.insert(order, slot)
				end
			end
		end
		local total = 0
		for index, slot in order do
			total += columnWidth(slot) + ribbonExtra(slot) + TAILS + (if index > 1 then GAP else 0)
		end
		stageW = math.max(STAGE_W, total)
		local x = (stageW - total) / 2
		for index, slot in order do
			local foot = columnWidth(slot) + ribbonExtra(slot) + TAILS
			x += if index > 1 then GAP else 0
			centres[slot.placement] = x + foot / 2
			x += foot
		end
	end
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.BackgroundTransparency = 1
	stage.AnchorPoint = Vector2.new(0.5, 1)
	stage.Position = UDim2.new(0.5, 0, 1, -120)
	stage.Size = UDim2.fromOffset(stageW, 640)
	stage.Parent = frame
	local fit = Instance.new("UIScale")
	fit.Parent = stage
	Kit.layout(root, frame, function(canvas)
		fit.Scale = math.min(1, (canvas.h - 240) / 640, (canvas.w - 32) / stageW)
	end)
	type Reveal = {
		column: Frame,
		ribbon: Frame,
		portrait: GuiObject,
		flames: { Frame },
		halo: Frame?,
		curl: GuiObject?,
		monster: string,
		rank: number,
		tilt: number,
	}
	local reveals: { [number]: Reveal } = {}
	for _, slot in slots do
		local column = Instance.new("Frame")
		column.Name = "Place" .. slot.placement
		column.BackgroundTransparency = 1
		column.AnchorPoint = Vector2.new(0.5, 1)
		column.Position = UDim2.new(0, centres[slot.placement] or stageW / 2, 1, 0)
		-- Short dark plinths (not paper blocks): the monsters, not the stand, carry the podium.
		local plinthH = math.floor(112 * slot.scale)
		column.Size = UDim2.fromOffset(columnWidth(slot), 640)
		column.Parent = stage
		-- TEMP plinth: the approved plinths are a Blender stage. EXPORTED/AUTHORED ART REQUIRED.
		local plinth = Shapes.new({
			kind = "panel",
			material = "nightRaised",
			parent = column,
			size = UDim2.new(1, -60, 0, plinthH),
			position = UDim2.new(0.5, 0, 1, -40),
			anchor = Vector2.new(0.5, 1),
			name = "Plinth",
			plate = "night",
			tilt = ({ 0, -1.5, 1.5 })[slot.placement],
		})
		plinth.holder:SetAttribute(
			"TempArt",
			"plinth: TEMP_ART, FINAL_BLENDER_ASSET_REQUIRED (crooked monster-award stage)"
		)
		-- TEMP storybook pedestal: a wider cap the monster stands on (the name ribbon is the foot),
		-- so the stand reads as a crooked little podium, never a block.
		for _, part in
			{
				{ name = "PlinthCap", inset = -36, height = 18, y = -40 - plinthH + 9 },
			}
		do
			local slab = Instance.new("Frame")
			slab.Name = part.name
			slab.BorderSizePixel = 0
			slab.BackgroundColor3 = if part.name == "PlinthCap" and slot.rank == 1
				then Theme.surface.candle
				else Theme.surface.nightRaised
			slab.AnchorPoint = Vector2.new(0.5, 1)
			slab.Position = UDim2.new(0.5, 0, 1, part.y)
			slab.Size = UDim2.new(1, part.inset, 0, part.height)
			slab.Rotation = ({ 0, -1.5, 1.5 })[slot.placement] or 0
			slab.ZIndex = 2
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0, 9)
			round.Parent = slab
			local edge = Instance.new("UIStroke")
			edge.Color = Theme.line.ink
			edge.Thickness = 2
			edge.Parent = slab
			slab:SetAttribute("TempArt", "plinth: EXPORTED/AUTHORED ART REQUIRED")
			slab.Parent = column
		end
		Type.label({
			parent = plinth.content,
			text = slot.plinth,
			role = Theme.type.display,
			size = math.floor(plinthH * 0.6),
			color = if slot.rank == 1 then Theme.state.focus else Theme.text.onNightSecondary,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 1),
			scaled = true,
		})
		local flames: { Frame } = {}
		if slot.rank == 1 then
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
				flame.Visible = false -- lit in BEAT 4
				flame.Parent = candle
				table.insert(flames, flame)
			end
		end
		local portrait = Pieces.portrait(
			column,
			slot.monster,
			UDim2.new(1, 0, 0, math.floor(260 * slot.scale)),
			20
		)
		portrait.AnchorPoint = Vector2.new(0.5, 1)
		portrait.Position = UDim2.new(0.5, 0, 1, -40 - plinthH + 6)
		portrait.ZIndex = 4 -- the monster stands on the pedestal cap
		-- The rest pose stands in for each monster's result pose (Werewolf clawed stance, Witch
		-- flourish, Ghost stretch, Skeleton rattle-and-reform).
		portrait:SetAttribute("TempArt", "CUSTOM_RESULT_ANIMATION_REQUIRED")
		local halo: Frame? = nil
		local curl: GuiObject? = nil
		if slot.rank == 1 then
			-- A restrained candle halo and one Curl that sweeps once (TEMP_ART; the Blender stage
			-- carries the final light).
			local glow = Instance.new("Frame")
			glow.Name = "WinnerHalo"
			glow.BackgroundTransparency = 1
			glow.AnchorPoint = Vector2.new(0.5, 0.5)
			glow.Position = UDim2.new(0.5, 0, 1, -40 - plinthH - math.floor(130 * slot.scale))
			glow.Size = UDim2.fromOffset(math.floor(250 * slot.scale), math.floor(250 * slot.scale))
			glow.ZIndex = 1
			glow:SetAttribute("TempArt", "winnerHalo: FINAL_ART_REQUIRED")
			-- Three stacked rings, densest at the centre, so the light falls off instead of reading
			-- as one flat disc (Studio review). Each fades to its GlowTarget in BEAT 4.
			for index, extent in { 1, 0.74, 0.5 } do
				local ring = Instance.new("Frame")
				ring.Name = "Glow" .. index
				ring.BorderSizePixel = 0
				ring.BackgroundColor3 = Theme.palette.candleBright
				ring.BackgroundTransparency = 1
				ring.AnchorPoint = Vector2.new(0.5, 0.5)
				ring.Position = UDim2.fromScale(0.5, 0.5)
				ring.Size = UDim2.fromScale(extent, extent)
				ring.ZIndex = 1
				ring:SetAttribute("GlowTarget", 0.94 - (index - 1) * 0.02)
				local round = Instance.new("UICorner")
				round.CornerRadius = UDim.new(1, 0)
				round.Parent = ring
				ring.Parent = glow
			end
			glow.Parent = column
			halo = glow
			local sweep = Icons.new("curl", math.floor(150 * slot.scale), column, Theme.state.focus)
			sweep.AnchorPoint = Vector2.new(0.5, 0.5)
			sweep.Position = glow.Position
			sweep.ZIndex = 2
			sweep.Visible = false
			curl = sweep
		end
		local ribbon = Shapes.new({
			kind = "ribbon",
			material = if slot.isMe then "candle" else "paperRaised",
			parent = column,
			size = UDim2.new(1, ribbonExtra(slot), 0, if slot.rank == 1 then 62 else 52),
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
			size = if slot.rank == 1 then 24 else 19,
			color = Theme.text.onPaper,
			box = UDim2.fromScale(0.68, 1),
			scaled = true,
		}).Text = slot.name
			.. (if slot.isMe then "  · YOU" else "")
			.. (if slot.tied then "  · TIED" else "") -- an equal final score is shared, never hidden
		Type.label({
			parent = ribbon.content,
			text = slot.score,
			role = Theme.type.score,
			size = if slot.rank == 1 then 32 else 24,
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Right,
			box = UDim2.fromScale(0.32, 1),
			position = UDim2.fromScale(0.68, 0),
			scaled = true,
		})
		column.Visible = false
		ribbon.holder.Visible = false
		reveals[slot.placement] = {
			column = column,
			ribbon = ribbon.holder,
			portrait = portrait,
			flames = flames,
			halo = halo,
			curl = curl,
			monster = slot.monster,
			rank = slot.rank,
			tilt = ({ -1, 1, -1.5 })[slot.placement] or 0,
		}
	end
	-- The reveal in beats (Reduced Motion: everything at once, no glow sweep):
	--   BEAT 1  the stage wakes: the results scrim deepens, the title is already up
	--   BEAT 2  3rd: its stand rises with weight (WOOD_HEAVY), the ribbon stamps in (INK_SNAP)
	--   BEAT 3  2nd: the same, risen further and a beat stronger
	--   BEAT 4  1st: rises highest, the candles flare one by one (CANDLE_FLARE), a restrained halo
	--           and one Curl sweep, the ribbon lands last with weight
	-- A Ghost glides into its place (GHOST_GLIDE) instead of riding the stand. Camera moves and
	-- monster result poses are FINAL_ANIMATION_REQUIRED (presentation layer, not UI).
	-- BEAT 1: the stage wakes: the world dims a step further around the podium.
	local scrim = frame:FindFirstChild("Scrim")
	if scrim and scrim:IsA("Frame") and not Motion.reduced() then
		local rest = scrim.BackgroundTransparency
		scrim.BackgroundTransparency = 1
		Motion.fade(scrim, { BackgroundTransparency = math.max(0, rest - 0.1) }, 0.45)
	end
	local START: { [number]: number } = { [3] = 0.35, [2] = 1.05, [1] = 1.85 }
	local RISE: { [number]: number } = { [3] = 60, [2] = 80, [1] = 120 }
	for _, placement in PostmatchView.REVEAL_ORDER do
		local parts = reveals[placement]
		if not parts then
			continue
		end
		local delay = if Motion.reduced() then 0 else START[parts.rank] or START[placement]
		parts.column.Visible = true
		Motion.woodHeavy(parts.column, delay, function()
			if not alive then
				return
			end
			parts.ribbon.Visible = true
			Motion.stamp(parts.ribbon, parts.tilt)
			if parts.rank == 1 then
				for index, flame in parts.flames do
					flame.Visible = true
					Motion.candleFlare(flame, (index - 1) * 0.14)
				end
				local halo = parts.halo
				if halo and not Motion.reduced() then
					for _, ring in halo:GetChildren() do
						local target = ring:GetAttribute("GlowTarget")
						if ring:IsA("Frame") and typeof(target) == "number" then
							Motion.fade(ring, { BackgroundTransparency = target }, 0.5)
						end
					end
				end
				local curl = parts.curl
				if curl and not Motion.reduced() then
					curl.Visible = true
					curl.Rotation = -40
					Motion.tween(curl, 1.1, { Rotation = 320 }, Enum.EasingStyle.Sine)
					task.delay(0.8, function()
						if curl.Parent then
							curl.Visible = false
						end
					end)
				end
			end
		end, RISE[parts.rank] or RISE[placement])
		if parts.monster == "ghost" then
			Motion.ghostGlide(parts.portrait, Vector2.new(-70, -12), delay + 0.3)
		end
	end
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
		-- The candle row is a soft slip, not a hard bar (the ledger itself stays clean).
		local soft = Instance.new("UICorner")
		soft.CornerRadius = UDim.new(0, 10)
		soft.Parent = line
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

-- Rewards: each kind is its own haunted prize artifact (TEMP_ART; FINAL_ART_REQUIRED for the
-- exported prints), never the same white card with a different icon:
--   xp       a taped receipt slip with a torn perforation, the lantern printed on it
--   coins    a copper token with a patina face and a paper tag on a string
--   mastery  a doorway card with the monster's live portrait and a candle tag across it
--   passXp   a rosette with ribbon tails over a banner
-- Each lands with PAPER_SETTLE in turn; its amount counts up once it has landed.
local SLIP_LEAN: { [string]: number } = { xp = -3, coins = 2.5, mastery = -1.5, passXp = 3 }

local function round(target: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = target
end

local function inkEdge(target: GuiObject, thickness: number)
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.line.ink
	edge.Thickness = thickness
	edge.Parent = target
end

-- An amount printed as ink over a candle misprint (offset 3,2), on its own invisible slot so the
-- ink always draws above the misprint. Returns the slot and the text setter.
local function printedAmount(
	parent: Instance,
	size: number,
	box: UDim2,
	position: UDim2,
	anchor: Vector2?
): (TextLabel, (string) -> ())
	local slot = Type.label({
		parent = parent,
		text = "+0",
		role = Theme.type.score,
		size = size,
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = box,
		position = position,
		anchor = anchor,
		name = "Amount",
	})
	slot.TextTransparency = 1
	slot.ZIndex = 6
	local misprint = slot:Clone()
	misprint.Name = "Misprint"
	misprint.TextTransparency = 0
	misprint.TextColor3 = Theme.state.focus
	misprint.AnchorPoint = Vector2.zero
	misprint.Position = UDim2.fromOffset(3, 2)
	misprint.Size = UDim2.fromScale(1, 1)
	misprint.ZIndex = 7
	misprint.Parent = slot
	local ink = misprint:Clone()
	ink.Name = "Ink"
	ink.TextColor3 = Theme.text.onPaper
	ink.Position = UDim2.new()
	ink.ZIndex = 8
	ink.Parent = slot
	return slot, function(text: string)
		misprint.Text = text
		ink.Text = text
	end
end

local function caption(parent: Instance, text: string, position: UDim2, color: Color3?)
	local label = Type.label({
		parent = parent,
		text = text,
		role = Theme.type.hudLabel,
		color = color or Theme.text.onPaperSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 18),
		position = position,
		anchor = Vector2.new(0.5, 0),
	})
	label.ZIndex = 6
	return label
end

local function tape(parent: Instance, position: UDim2, rotation: number)
	local strip = Instance.new("Frame")
	strip.Name = "Tape"
	strip.BorderSizePixel = 0
	strip.BackgroundColor3 = Theme.surface.paperShade
	strip.BackgroundTransparency = 0.12
	strip.Size = UDim2.fromOffset(62, 22)
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = position
	strip.Rotation = rotation
	strip.ZIndex = 9
	strip:SetAttribute("TempArt", "tape")
	strip.Parent = parent
end

-- The artifact for one reward line inside its 220×250 slot. Returns the object that settles and
-- the setter its count-up drives.
local function rewardArtifact(
	slot: Frame,
	kind: string,
	label: string,
	monsterId: string?
): (GuiObject, TextLabel, (string) -> ())
	if kind == "coins" then
		-- A copper token: rim, patina face, the amount stamped in the middle, a paper tag below.
		local token = Instance.new("Frame")
		token.Name = "CoinToken"
		token.BackgroundTransparency = 1
		token.AnchorPoint = Vector2.new(0.5, 0)
		token.Position = UDim2.new(0.5, 0, 0, 18)
		token.Size = UDim2.fromOffset(176, 226)
		token:SetAttribute("TempArt", "coinToken: FINAL_ART_REQUIRED")
		token.Parent = slot
		local shadow = Instance.new("Frame")
		shadow.Name = "Plate"
		shadow.BorderSizePixel = 0
		shadow.BackgroundColor3 = Theme.palette.nightLine
		shadow.Size = UDim2.fromOffset(170, 170)
		shadow.Position = UDim2.fromOffset(7, 9)
		round(shadow, UDim.new(1, 0))
		shadow.Parent = token
		local rim = Instance.new("Frame")
		rim.Name = "Rim"
		rim.BorderSizePixel = 0
		rim.BackgroundColor3 = Theme.palette.candleDeep
		rim.Size = UDim2.fromOffset(170, 170)
		rim.Position = UDim2.fromOffset(3, 3)
		round(rim, UDim.new(1, 0))
		inkEdge(rim, 3)
		rim.Parent = token
		local face = Instance.new("Frame")
		face.Name = "Face"
		face.BorderSizePixel = 0
		face.BackgroundColor3 = Theme.palette.teal
		face.AnchorPoint = Vector2.new(0.5, 0.5)
		face.Position = UDim2.fromScale(0.5, 0.5)
		face.Size = UDim2.fromOffset(128, 128)
		round(face, UDim.new(1, 0))
		inkEdge(face, 2)
		face.Parent = rim
		local amountSlot, set = printedAmount(
			face,
			40,
			UDim2.fromScale(1, 0.5),
			UDim2.fromScale(0.5, 0.5),
			Vector2.new(0.5, 0.5)
		)
		-- The paper tag on its string.
		local string_ = Instance.new("Frame")
		string_.Name = "String"
		string_.BorderSizePixel = 0
		string_.BackgroundColor3 = Theme.line.ink
		string_.Size = UDim2.fromOffset(2, 22)
		string_.Position = UDim2.fromOffset(87, 168)
		string_.Parent = token
		local tag = Shapes.new({
			kind = "tag",
			material = "paperRaised",
			parent = token,
			size = UDim2.fromOffset(112, 34),
			position = UDim2.fromOffset(32, 188),
			name = "CoinTag",
			plate = "s",
		})
		caption(tag.content, label, UDim2.new(0.56, 0, 0.5, -9))
		return token, amountSlot, set
	elseif kind == "mastery" then
		-- A doorway card: the monster in its arch, a candle tag pinned across the bottom.
		local holder = Instance.new("Frame")
		holder.Name = "MasteryDoor"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.fromScale(0.5, 0)
		holder.Size = UDim2.fromOffset(170, 250)
		holder:SetAttribute("TempArt", "masteryDoor: FINAL_ART_REQUIRED")
		holder.Parent = slot
		Pieces.doorway({
			parent = holder,
			monsterId = monsterId or "werewolf",
			name = label,
			size = UDim2.fromOffset(160, 236),
			position = UDim2.fromOffset(5, 0),
		})
		local tag = Shapes.new({
			kind = "ticket",
			material = "candle",
			parent = holder,
			size = UDim2.fromOffset(150, 46),
			position = UDim2.new(0.5, 0, 0, 120),
			anchor = Vector2.new(0.5, 0),
			name = "MasteryTag",
			plate = "s",
			zIndex = 6,
		})
		local amountSlot, set = printedAmount(
			tag.content,
			30,
			UDim2.fromScale(1, 1),
			UDim2.fromScale(0.5, 0.5),
			Vector2.new(0.5, 0.5)
		)
		return holder, amountSlot, set
	elseif kind == "passXp" then
		-- A rosette over a banner with forked tails.
		local holder = Instance.new("Frame")
		holder.Name = "PassRosette"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.new(0.5, 0, 0, 10)
		holder.Size = UDim2.fromOffset(206, 230)
		holder:SetAttribute("TempArt", "passRosette: FINAL_ART_REQUIRED")
		holder.Parent = slot
		for _, side in { -1, 1 } do
			local tail = Instance.new("Frame")
			tail.Name = "RosetteTail"
			tail.BorderSizePixel = 0
			tail.BackgroundColor3 = Theme.palette.blueInk
			tail.AnchorPoint = Vector2.new(0.5, 0)
			tail.Position = UDim2.new(0.5, side * 22, 0, 70)
			tail.Size = UDim2.fromOffset(30, 92)
			tail.Rotation = side * 14
			inkEdge(tail, 2)
			tail.Parent = holder
		end
		local rosette = Instance.new("Frame")
		rosette.Name = "Rosette"
		rosette.BorderSizePixel = 0
		rosette.BackgroundColor3 = Theme.palette.blue
		rosette.AnchorPoint = Vector2.new(0.5, 0)
		rosette.Position = UDim2.fromScale(0.5, 0)
		rosette.Size = UDim2.fromOffset(112, 112)
		round(rosette, UDim.new(1, 0))
		inkEdge(rosette, 3)
		rosette.ZIndex = 2
		rosette.Parent = holder
		local inner = Instance.new("Frame")
		inner.BorderSizePixel = 0
		inner.BackgroundColor3 = Theme.surface.paperRaised
		inner.AnchorPoint = Vector2.new(0.5, 0.5)
		inner.Position = UDim2.fromScale(0.5, 0.5)
		inner.Size = UDim2.fromOffset(74, 74)
		round(inner, UDim.new(1, 0))
		inkEdge(inner, 2)
		inner.ZIndex = 3
		inner.Parent = rosette
		local mark = Icons.new("rewards", 44, inner, Theme.text.onPaper)
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(0.5, 0.5)
		local banner = Shapes.new({
			kind = "ribbon",
			material = "paperRaised",
			parent = holder,
			size = UDim2.fromOffset(176, 56),
			position = UDim2.new(0.5, 0, 0, 132),
			anchor = Vector2.new(0.5, 0),
			name = "PassBanner",
			plate = "s",
			zIndex = 4,
		})
		local amountSlot, set = printedAmount(
			banner.content,
			32,
			UDim2.fromScale(1, 1),
			UDim2.fromScale(0.5, 0.5),
			Vector2.new(0.5, 0.5)
		)
		caption(holder, label, UDim2.new(0.5, 0, 0, 196), Theme.text.onNightSecondary)
		return holder, amountSlot, set
	end
	-- xp (and anything new): a taped receipt slip with a torn perforation along its top.
	local slip = Shapes.new({
		kind = "slip",
		material = "paper",
		parent = slot,
		size = UDim2.fromOffset(190, 240),
		position = UDim2.new(0.5, 0, 0, 6),
		anchor = Vector2.new(0.5, 0),
		name = "XpSlip",
		plate = "m",
		padding = 14,
	})
	slip.holder:SetAttribute("TempArt", "xpSlip: FINAL_ART_REQUIRED")
	for index = 1, 9 do
		local hole = Instance.new("Frame")
		hole.Name = "Tear"
		hole.BorderSizePixel = 0
		hole.BackgroundColor3 = Theme.palette.nightLine
		hole.AnchorPoint = Vector2.new(0.5, 0.5)
		hole.Position = UDim2.new((index - 0.5) / 9, 0, 0, 16)
		hole.Size = UDim2.fromOffset(7, 7)
		hole.ZIndex = 5
		round(hole, UDim.new(1, 0))
		hole.Parent = slip.holder
	end
	tape(slip.holder, UDim2.fromOffset(8, 6), -32)
	local icon =
		Icons.new(if kind == "xp" then "xp" else "rewards", 78, slip.content, Theme.text.onPaper)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 26)
	local amountSlot, set = printedAmount(
		slip.content,
		38,
		UDim2.new(1, 0, 0, 46),
		UDim2.new(0.5, 0, 0, 118),
		Vector2.new(0.5, 0)
	)
	caption(slip.content, label, UDim2.new(0.5, 0, 0, 170))
	return slip.holder, amountSlot, set
end

function Postmatch.rewards(root: Frame, folder: Folder, ctx: ChoiceContext): Mounted
	local frame = layer(root, "Rewards")
	local alive = true
	local shape = sheet(frame, root, 1060, 600)
	local fullHeight = shape.holder.Size.Y.Offset
	local content = shape.content
	local kicker = Type.label({
		parent = content,
		text = "",
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(0.7, 0, 0, 18),
	})
	local titleLabel = Type.label({
		parent = content,
		text = "Nice haunting!",
		role = Theme.type.title,
		size = 52,
		color = Theme.text.onNight,
		box = UDim2.new(0.7, 0, 0, 60),
		position = UDim2.fromOffset(0, 20),
		scaled = true,
	})
	local marginNote = Type.label({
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
	tiles.AnchorPoint = Vector2.new(0.5, 0)
	tiles.Position = UDim2.new(0.5, 0, 0, 104)
	tiles.Size = UDim2.new(1, 0, 0, 280)
	tiles.Parent = content
	-- The prize row shrinks (never below 0.4) when a short screen cannot hold it above the footer.
	local tileScale = Instance.new("UIScale")
	tileScale.Parent = tiles
	-- Centred, so the prize row sits balanced on the sheet whatever the count (Studio review: a
	-- left-aligned row pushed the XP slip's tape onto the sheet edge).
	Pieces.list(tiles, 24, true, Enum.HorizontalAlignment.Center).VerticalAlignment =
		Enum.VerticalAlignment.Top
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
		local results = Session.json(folder, "Results")
		local myMonster: string? = nil
		for _, row in (results and results.board) or {} do
			if typeof(row) == "table" and row.userId == Session.player.UserId then
				myMonster = row.monster
			end
		end
		for index, tile in view.tiles do
			local slot = Instance.new("Frame")
			slot.Name = tile.kind
			slot.BackgroundTransparency = 1
			slot.Size = UDim2.fromOffset(220, 250)
			slot.LayoutOrder = index
			slot.Parent = tiles
			local artifact, amountSlot, set = rewardArtifact(slot, tile.kind, tile.label, myMonster)
			set("+0")
			local target = tile.amount
			Motion.paperSettle(artifact, SLIP_LEAN[tile.kind] or 0, (index - 1) * 0.2, function()
				Motion.count(amountSlot, 0, target, function(n: number)
					local text = string.format("+%d", math.floor(n + 0.5))
					set(text)
					return text
				end)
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
		titleLabel.Text = view.title
		marginNote.Text = view.marginNote or ""
		marginNote.Visible = view.marginNote ~= nil
		-- The sheet closes up around what is there: no empty tile row, no empty notes band. Its
		-- height comes from the content (padding, title, the row, notes, footer), and on a short
		-- screen the row scales to fit between the title and the footer (Studio review, phone: the
		-- prizes ran under the buttons when the sheet was the full height minus a fixed amount).
		local hasTiles = #view.tiles > 0
		local notesBand = if #view.notes > 0 then 84 else 0
		local fixed = 2 * 28 + 104 + 16 + 60 + notesBand
		local fit = if hasTiles then math.clamp((fullHeight - fixed) / 280, 0.4, 1) else 1
		tileScale.Scale = fit
		notes.Position =
			UDim2.fromOffset(0, if hasTiles then 104 + math.floor(280 * fit) + 12 else 110)
		local height = if hasTiles
			then fixed + math.floor(280 * fit)
			else math.min(fullHeight, 2 * 28 + 110 + notesBand + 16 + 60)
		shape.holder.Size = UDim2.fromOffset(shape.holder.Size.X.Offset, height)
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
