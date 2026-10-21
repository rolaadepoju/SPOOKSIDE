--!strict
-- The postmatch sequence (FINAL_PASS_V1_1 §4): Top 3 → Scoreboard → Rewards → the choice, from the
-- server's frozen board (MatchState.Results) and this player's own settled result
-- (SpkData.Rewards). Pure view models in UX/PostmatchView; reading them never settles anything.
--
--   Top 3      ribbons on the 3D stage (Presentation/Cinematic/Top3StagePresenter: the Blender
--              Top3Kit or its TEMP stand-in, the monsters posed on the plinths), each ribbon and
--              printed rank on its plinth's medallion; without the stage (it could not be built)
--              the TEMP 2D plinths and live portraits. Reveal 3rd → 2nd → 1st, the winner 1.6×,
--              skippable, auto-continue after 6 s with visible progress.
--   Scoreboard a night ledger, one candle YOU row, Held, Steals and Score from the board (real
--              columns only).
--   Rewards    "Nice haunting!" with taped paper tiles carrying the settled amounts only; with no
--              prizes, a torn paper haul slip carries the notes (a saved empty haul: an inked
--              empty hand and a NO HAUL stamp).
--   Choice     under the rewards once the server accepts it: PLAY NEXT / BACK TO TOWN (Hub, same
--              server), PLAY NEXT / BACK TO THE YARD (the Yard; only BACK TO THE YARD after a
--              round that earned a progression moment), PLAY AGAIN / BACK TO SPOOKSIDE (Match).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local UX = Shared:WaitForChild("UX")
local CaptureResultsView = require(UX:WaitForChild("CaptureResultsView"))
local CaptureTeamView = require(UX:WaitForChild("CaptureTeamView"))
local IdentityView = require(UX:WaitForChild("IdentityView"))
local PostmatchView = require(UX:WaitForChild("PostmatchView"))
local RewardSceneView = require(UX:WaitForChild("RewardSceneView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Art = require(Ink.Art)
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)
local Focus = require(Ink.Focus)
local Motion = require(Ink.Motion)
local RewardArtifacts = require(Ink.RewardArtifacts)
local ProgressBand = require(script.Parent.ProgressBand) -- MASTERY HOOK
local RankedResult = require(script.Parent.RankedResult) -- RANKED HOOK
local Top3StagePresenter = require(
	UI.Parent
		:WaitForChild("Presentation")
		:WaitForChild("Cinematic")
		:WaitForChild("Top3StagePresenter")
)
local Top3StageView = require(UX:WaitForChild("Top3StageView"))
local TeamMark = require(
	UI.Parent:WaitForChild("Presentation"):WaitForChild("Objective"):WaitForChild("TeamMark")
)
local AudioPlayer = require(
	UI.Parent:WaitForChild("Presentation"):WaitForChild("Audio"):WaitForChild("AudioPlayer")
)

local Postmatch = {}

-- The sound each reward slip makes as its amount starts counting up (Shared/Audio/SoundRegistry).
local GAIN_SOUND: { [string]: string } = {
	coins = "Rewards_Coin",
	xp = "Rewards_XP",
	passXp = "Rewards_XP",
	mastery = "Rewards_Score",
}

export type Mounted = { frame: Frame, destroy: () -> (), enableChoice: (() -> ())? }

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "A monster"
end

-- The equipped title a player wears (server-written Player attribute, Platform/IdentityFlair), shown
-- small under their name. nil when they wear none or already left.
local function titleOf(userId: number): string?
	local player = Players:GetPlayerByUserId(userId)
	local title = if player then player:GetAttribute(IdentityView.ATTR.title) else nil
	return if typeof(title) == "string" and title ~= "" then title else nil
end

-- The round's mode: the replicated MatchState (every server, every round of a Custom session),
-- else the Hub's Current Game view.
local function modeName(folder: Folder?): string
	local id = if folder then folder:GetAttribute("Mode") else nil
	if typeof(id) ~= "string" then
		local view = Session.data("CurrentGame")
		id = if typeof(view) == "table" then view.modeId else nil
	end
	local mode = if typeof(id) == "string" then ModeCatalog.get(id) else nil
	return if mode then mode.displayName else "Keep the Pumpkin"
end

-- The Capture the Pumpkin view of the published result: the honest team outcome banner (WIN names
-- the team the rules named, a DRAW names nobody), the team scores and each player's counters. For
-- Keep the Pumpkin it reports isCapture = false and everything below stays as it was.
local function captureView(folder: Folder, results: any): CaptureResultsView.View
	local snapshot = Session.json(folder, "Capture")
	local team = CaptureTeamView.teamOf(Session.player:GetAttribute("SS_Team"))
	local view = CaptureResultsView.build(results, snapshot, team)
	if team == 0 and view.isCapture then
		-- No team attribute any more: this player's own board row knows which team they were on.
		local mine = view.stats[Session.player.UserId]
		if mine and CaptureTeamView.isTeam(mine.team) then
			view = CaptureResultsView.build(results, snapshot, mine.team)
		end
	end
	return view
end

-- The kicker over a Capture result: "MOON WINS  ·  MOON 2 – 1 BONE" or "DRAW  ·  MOON 2 – 2 BONE".
local function captureKicker(view: CaptureResultsView.View): string?
	local banner = view.banner
	if not banner then
		return nil
	end
	local score = view.score
	return if score then banner.word .. "  ·  " .. score.text else banner.word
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

local function sheet(
	frame: Frame,
	root: Frame,
	width: number,
	height: number,
	panel: Motion.Panel
): Shapes.Shape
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
	Motion.panelIn(shape.holder, panel)
	return shape
end

-- Top 3 ------------------------------------------------------------------------------------------

function Postmatch.top3(root: Frame, folder: Folder, onSkip: () -> ()): Mounted
	local frame = layer(root, "Top3")
	-- The 3D stage when the presenter can build it (Podium, this player in the round).
	local staged = Top3StagePresenter.ensure()
	local veil = frame:FindFirstChild("Scrim")
	if staged and veil and veil:IsA("Frame") then
		veil.BackgroundTransparency = Theme.alpha.scrimStage
	end
	local results = Session.json(folder, "Results")
	local slots = PostmatchView.top3(results, Session.player.UserId, nameOf)
	local board = PostmatchView.scoreboard(results, Session.player.UserId, nameOf)
	local capture = captureView(folder, results)
	local alive = true
	Type.label({
		parent = frame,
		text = captureKicker(capture) or modeName(folder),
		role = Theme.type.kicker,
		color = Theme.state.focus,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, 20),
		position = UDim2.new(0.5, 0, 0, 24),
		anchor = Vector2.new(0.5, 0),
		shadow = true,
	})
	-- A phone frames the stage larger, so the title shrinks there to clear the winner's head.
	local compactTitle = staged ~= nil and Kit.compact(root)
	-- SPOOKSIDE lettering (its cap height is 53% of the image, so the box matches the 64/44 text).
	Type.lettering("result_top_keepers", {
		parent = frame,
		text = "Top Keepers",
		role = Theme.type.display,
		size = if compactTitle then 44 else 64,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(900, if compactTitle then 56 else 80),
		position = UDim2.new(0.5, 0, 0, 52), -- clear of the kicker (the lettering fills its box)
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
		portrait: GuiObject?,
		flames: { Frame },
		halo: Frame?,
		curl: GuiObject?,
		monster: string,
		rank: number,
		tilt: number,
	}
	local reveals: { [number]: Reveal } = {}
	local function ribbonFor(column: Frame, slot: PostmatchView.Slot): Shapes.Shape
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
		local nameLabel = Type.label({
			parent = ribbon.content,
			text = slot.name .. (if slot.isMe then "  · YOU" else ""),
			role = Theme.type.section,
			size = if slot.rank == 1 then 24 else 19,
			color = Theme.text.onPaper,
			box = UDim2.fromScale(0.68, 1),
			scaled = true,
		})
		nameLabel.Text = slot.name
			.. (if slot.isMe then "  · YOU" else "")
			.. (if slot.tied then "  · TIED" else "") -- an equal final score is shared, never hidden
		local wornTitle = titleOf(slot.userId)
		if wornTitle then
			-- A small line under the name; the name keeps the upper part of the ribbon.
			nameLabel.Size = UDim2.fromScale(0.68, 0.64)
			Type.label({
				parent = ribbon.content,
				text = wornTitle,
				role = Theme.type.caption,
				size = 12,
				color = Theme.text.onPaperSecondary,
				box = UDim2.fromScale(0.68, 0.34),
				position = UDim2.fromScale(0, 0.64),
				scaled = true,
				name = "Title",
			})
		end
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
		return ribbon
	end
	-- Stage mode: one column per plinth, placed on its medallion on screen (below), carrying the
	-- printed shared rank and the ribbon; the stage and the posed monsters are the presenter's.
	local stagedColumns: { [number]: Frame } = {}
	local COLUMN_H, COLUMN_ANCHOR_Y = 150, 0.3
	local COLUMN_BELOW_ANCHOR = COLUMN_H * (1 - COLUMN_ANCHOR_Y) -- ribbon bottom below the medallion
	local FOOTER_CLEAR = 24 + 64 + 10 -- the footer's inset and height, plus a gap
	for _, slot in slots do
		if not staged then
			continue
		end
		local column = Instance.new("Frame")
		column.Name = "Place" .. slot.placement
		column.BackgroundTransparency = 1
		column.AnchorPoint = Vector2.new(0.5, COLUMN_ANCHOR_Y)
		column.Size = UDim2.fromOffset(columnWidth(slot) + ribbonExtra(slot), COLUMN_H)
		column.Parent = frame
		local fitColumn = Instance.new("UIScale")
		fitColumn.Parent = column
		Type.label({
			parent = column,
			text = slot.plinth,
			role = Theme.type.display,
			size = if slot.rank == 1 then 56 else 44,
			color = if slot.rank == 1 then Theme.state.focus else Theme.text.onNight,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromOffset(140, 64),
			position = UDim2.new(0.5, 0, 0, 8),
			anchor = Vector2.new(0.5, 0),
			scaled = true,
			shadow = true,
		})
		local ribbon = ribbonFor(column, slot)
		column.Visible = false
		ribbon.holder.Visible = false
		stagedColumns[slot.placement] = column
		reveals[slot.placement] = {
			column = column,
			ribbon = ribbon.holder,
			portrait = nil,
			flames = {},
			halo = nil,
			curl = nil,
			monster = slot.monster,
			rank = slot.rank,
			tilt = ({ -1, 1, -1.5 })[slot.placement] or 0,
		}
	end
	if staged then
		-- Each column on its plinth's medallion (re-placed on every resize); ribbons shrink when
		-- the plinths stand close on a small screen so neighbours never overlap.
		Kit.layout(root, frame, function(canvas)
			local origin = frame.AbsolutePosition
			local xs: { number } = {}
			for placement, column in stagedColumns do
				local point = staged.anchor(placement)
				if point then
					local x = (point.X - origin.X) / canvas.s
					column.Position = UDim2.fromOffset(x, (point.Y - origin.Y) / canvas.s)
					table.insert(xs, x)
				end
			end
			table.sort(xs)
			local gap = math.huge
			for index = 2, #xs do
				gap = math.min(gap, xs[index] - xs[index - 1])
			end
			local shrink = if gap < math.huge then math.clamp(gap / 400, 0.5, 1) else 1
			-- On a short screen the medallions project into the footer band: lift a column until its
			-- ribbon clears the footer (phone review: CONTINUE sat on the winner's ribbon).
			local lowest = canvas.h - FOOTER_CLEAR - COLUMN_BELOW_ANCHOR * shrink
			for _, column in stagedColumns do
				local scale = column:FindFirstChildOfClass("UIScale")
				if scale then
					scale.Scale = shrink
				end
				local at = column.Position
				if at.Y.Offset > lowest then
					column.Position = UDim2.fromOffset(at.X.Offset, lowest)
				end
			end
		end)
	end
	for _, slot in slots do
		if staged then
			continue
		end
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
		local ribbon = ribbonFor(column, slot)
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
	local START: { [number]: number } = Top3StageView.REVEAL_SECONDS -- the stage's figures share them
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
		local portrait = parts.portrait
		if parts.monster == "ghost" and portrait then
			Motion.ghostGlide(portrait, Vector2.new(-70, -12), delay + 0.3)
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
	-- Capture: the team result leads; the individual placement line would read as the team's.
	local headerText = if capture.banner then capture.banner.line else board.header
	if headerText then
		local placed = Type.label({
			parent = footer,
			text = headerText,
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
	local scoreResults = Session.json(folder, "Results")
	local board = PostmatchView.scoreboard(scoreResults, Session.player.UserId, nameOf)
	local capture = captureView(folder, scoreResults)
	-- As tall as its rows (padding, title, column heads, 44 per row, footer), so a one-player round
	-- is not a mostly empty sheet; a full 16-player board scrolls inside the 760 cap.
	local wanted = math.clamp(2 * 28 + 92 + #board.rows * 44 + 72, 340, 760)
	local shape = sheet(frame, root, 1000, wanted, "scoreboard")
	local content = shape.content
	Type.label({
		parent = content,
		text = captureKicker(capture) or modeName(folder),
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
	local scoreHeader = if capture.banner then capture.banner.line else board.header
	if scoreHeader then
		Type.label({
			parent = content,
			text = scoreHeader,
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
		-- The candle row is a torn candle-paper slip (slip_torn), not a hard bar (the ledger itself
		-- stays clean). Until that texture is uploaded, a soft rounded TEMP slip.
		local candleSlip = if row.isMe then Art.label("slip_torn") else nil
		if candleSlip then
			line.BackgroundTransparency = 1
			candleSlip.Name = "CandleSlip"
			candleSlip.ImageColor3 = Theme.surface.candle
			candleSlip.AnchorPoint = Vector2.new(0.5, 0.5)
			candleSlip.Position = UDim2.fromScale(0.5, 0.5)
			candleSlip.Size = UDim2.fromScale(1, 1) -- the ledger scroller clips anything past the row
			candleSlip.ZIndex = 1
			candleSlip.Parent = line
		else
			local soft = Instance.new("UICorner")
			soft.CornerRadius = UDim.new(0, 10)
			soft.Parent = line
		end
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
				zIndex = 2, -- over the candle slip
			})
			label.TextTransparency = alpha
			if column.key == "name" and row.isMe then
				label.Text = row.name .. "  · YOU"
				label.FontFace = Theme.font.uiHeavy
			end
			-- Capture: the team badge (round for the player's team, a diamond for the other) sits
			-- before the name; the small line under the name carries the team and counters.
			local stats = if capture.isCapture and column.key == "name"
				then capture.stats[row.userId]
				else nil
			local shift = 0
			if stats and CaptureTeamView.isTeam(stats.team) then
				shift = 30
				local mark = TeamMark.badge({
					parent = line,
					team = stats.team,
					relation = CaptureTeamView.relation(
						capture.score and capture.score.mineTeam or 0,
						stats.team
					),
					size = 26,
					pattern = false,
					name = "TeamBadge",
				})
				mark.AnchorPoint = Vector2.new(0, 0.5)
				mark.Position = UDim2.fromScale(column.x, 0.5)
				mark.ZIndex = 2
				label.Position = UDim2.new(column.x, shift, 0, 0)
				label.Size = UDim2.new(column.w, -shift, 1, 0)
			end
			local statLine = if stats
				then (
					CaptureTeamView.tagText(stats.team, "neutral")
					.. " · "
					.. (CaptureResultsView.statLine(stats) or "")
				)
				else nil
			local wornTitle = if column.key == "name"
				then (statLine or titleOf(row.userId))
				else nil
			if wornTitle then
				-- The equipped title (Capture: the team and counters), small, under the name.
				label.Size = UDim2.new(column.w, -shift, 0.62, 0)
				label.Position = UDim2.new(column.x, shift, 0.02, 0)
				local titleLine = Type.label({
					parent = line,
					text = wornTitle,
					role = Theme.type.caption,
					size = 12,
					color = if row.isMe then Theme.text.onCandle else Theme.text.onNightSecondary,
					align = column.align,
					box = UDim2.new(column.w, -shift, 0.34, 0),
					position = UDim2.new(column.x, shift, 0.62, 0),
					scaled = true,
					zIndex = 2,
					name = "Title",
				})
				titleLine.TextTransparency = alpha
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
			Motion.dismiss(
				frame,
				shape.holder,
				"scoreboard",
				frame:FindFirstChild("Scrim") :: Frame?
			)
		end,
	}
end

-- Rewards and the choice ---------------------------------------------------------------------------

export type ChoiceContext = {
	role: string,
	countdown: () -> string, -- "Back in town in 0:25" (the server's deadline)
	sent: ((action: string) -> ())?, -- a Match server's choice leaves it (its travel card)
	-- A Custom session's results (Screens/MatchScreens, from the "customLobby" pushes): whether
	-- this player hosts, and the intent each Custom action sends after it is accepted.
	custom: (() -> { isHost: boolean })?,
	onCustom: ((action: string) -> ())?,
}

-- Rewards: each kind is its own haunted prize artifact (Ink/RewardArtifacts, shared with The
-- First Knock's welcome reward). Each lands with PAPER_SETTLE in turn; its amount counts up once
-- it has landed.
local SLIP_LEAN: { [string]: number } = { xp = -3, coins = 2.5, mastery = -1.5, passXp = 3 }

-- The haul slip's slot in the prize row (it takes the row's place when there are no prizes).
local HAUL_SLIP_H = 156
local HAUL_SLIP_LEAN = -1.2

-- No prizes to lay out: a torn paper slip pinned where the haul would be, carrying the sheet's
-- notes in a hand-written line. A saved empty haul gets an inked empty hand and, once the slip has
-- landed, a NO HAUL rubber stamp; while the haul is still saving (or any other note) the slip holds
-- a candle and no stamp. Built from Ink/Shapes (slip_torn) and Ink/Pieces (stamp_frame) only.
local function haulSlip(row: Frame, view: PostmatchView.Rewards)
	local slot = Instance.new("Frame")
	slot.Name = "HaulSlip"
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.fromOffset(600, HAUL_SLIP_H)
	slot.LayoutOrder = 1
	slot.Parent = row
	local slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = slot,
		size = UDim2.fromOffset(540, 118),
		position = UDim2.new(0.5, 0, 0.5, 10),
		anchor = Vector2.new(0.5, 0.5),
		name = "Slip",
		plate = "m",
		padding = 14,
		tilt = HAUL_SLIP_LEAN,
	})
	local icon =
		Icons.new(if view.emptyHaul then "grab" else "candle", 60, slip.content, Theme.text.onPaper)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 8, 0.5, 0)
	icon.Rotation = if view.emptyHaul then -10 else 0
	Type.label({
		parent = slip.content,
		text = table.concat(view.notes, "\n"),
		role = Theme.type.note,
		size = 26,
		color = Theme.text.onPaper,
		wrap = true,
		box = UDim2.new(1, -96, 1, 0),
		position = UDim2.fromOffset(88, 0),
		name = "Line",
	})
	local holder = slip.holder
	Motion.paperSettle(holder, HAUL_SLIP_LEAN, 0.18, function()
		if view.emptyHaul and holder.Parent then
			Pieces.stamp({
				parent = holder,
				text = "No haul",
				tone = "ink",
				size = 28,
				tilt = -9,
				position = UDim2.new(1, -10, 0, -4),
				anchor = Vector2.new(1, 0.5),
				name = "NoHaulStamp",
			}).ZIndex =
				6 -- over the slip's face and line (siblings sort by ZIndex)
		end
		-- Once pinned, the slip sways a touch like the prizes (off under Reduced Motion).
		task.delay(0.3, function()
			if holder.Parent then
				Motion.sway(holder, HAUL_SLIP_LEAN, 0.5, 2.8)
			end
		end)
	end)
end

-- Rewards on a compact (phone) canvas: the prize row's share of the sheet beside the band, the gap
-- between them, and the row's natural width (three 220 slots, two 24 gaps).
local SIDE_ROW_SHARE, SIDE_GAP, ROW_W = 0.42, 20, 3 * 220 + 2 * 24
-- The prize row's top on the sheet: the prize board's candles stand in the band above it.
local ROW_Y = 124

-- One prize arrives by its scene beat (UX/RewardSceneView): the XP tag lands (PAPER_SETTLE), the
-- Coin stamps down (INK_SNAP), the Mastery artifact appears; its amount counts up once it is down,
-- then it sways a touch on the board (off under Reduced Motion).
local function arrive(
	artifact: GuiObject,
	beat: RewardSceneView.Beat,
	lean: number,
	resolve: () -> (),
	swayAt: number
)
	local function settled()
		resolve()
		task.delay(0.3, function()
			if artifact.Parent then
				Motion.sway(artifact, lean, 0.6, swayAt)
			end
		end)
	end
	if beat.motion ~= "stamp" or Motion.reduced() then
		-- MASTERY HOOK: "appear" lands like paper until the Mastery presentation gives the
		-- mastery artifact its own entrance.
		Motion.paperSettle(artifact, lean, beat.at, settled)
		return
	end
	artifact.Visible = false
	task.delay(beat.at, function()
		if not artifact.Parent then
			return
		end
		artifact.Visible = true
		Motion.stamp(artifact, lean)
		task.delay(0.2, settled)
	end)
end

function Postmatch.rewards(root: Frame, folder: Folder, ctx: ChoiceContext): Mounted
	local frame = layer(root, "Rewards")
	local alive = true
	local shape = sheet(frame, root, 1060, 600, "rewards")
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
	-- The dark crooked prize board under the row (sized around it in render; behind the prizes).
	local board = RewardArtifacts.board(content)
	board.ZIndex = 0
	local sceneEndsAt = 0 -- os.clock() when the scene's choice beat comes (CONTINUE / PLAY NEXT)
	local tiles = Instance.new("Frame")
	tiles.Name = "Tiles"
	tiles.BackgroundTransparency = 1
	tiles.AnchorPoint = Vector2.new(0.5, 0)
	tiles.Position = UDim2.new(0.5, 0, 0, ROW_Y)
	tiles.Size = UDim2.new(1, 0, 0, 280)
	tiles.Parent = content
	-- The prize row shrinks (never below 0.4) when a short screen cannot hold it above the footer.
	local tileScale = Instance.new("UIScale")
	tileScale.Parent = tiles
	-- Centred, so the prize row sits balanced on the sheet whatever the count (Studio review: a
	-- left-aligned row pushed the XP slip's tape onto the sheet edge).
	Pieces.list(tiles, 24, true, Enum.HorizontalAlignment.Center).VerticalAlignment =
		Enum.VerticalAlignment.Top
	local band = ProgressBand.new(content) -- MASTERY HOOK: Account | Mastery progress under the haul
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
	-- A Custom session's choice has up to four buttons: two rows (the countdown and the host's
	-- CHANGE MODE / CHANGE MAP above, BACK and PLAY AGAIN below), so nothing runs off a phone.
	local customRows = ctx.custom ~= nil
	local footerH = if customRows then 116 else 60
	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	footer.Size = UDim2.new(1, 0, 0, footerH)
	footer.Parent = content
	local countdown = Type.label({
		parent = footer,
		text = "",
		role = Theme.type.compact,
		color = Theme.text.onNightSecondary,
		box = if customRows then UDim2.new(0.45, 0, 0, 52) else UDim2.fromScale(0.45, 1),
		wrap = customRows,
		name = "Countdown",
	})
	local buttons = Instance.new("Frame")
	buttons.Name = "Choice"
	buttons.BackgroundTransparency = 1
	buttons.AnchorPoint = if customRows then Vector2.new(1, 1) else Vector2.new(1, 0)
	buttons.Position = if customRows then UDim2.fromScale(1, 1) else UDim2.fromScale(1, 0)
	buttons.Size = if customRows then UDim2.new(1, 0, 0, 56) else UDim2.fromScale(0.55, 1)
	buttons.Visible = false
	buttons.Parent = footer
	Pieces.list(buttons, 16, true, Enum.HorizontalAlignment.Right)
	local extras = Instance.new("Frame")
	extras.Name = "ChoiceExtras"
	extras.BackgroundTransparency = 1
	extras.AnchorPoint = Vector2.new(1, 0)
	extras.Position = UDim2.fromScale(1, 0)
	extras.Size = UDim2.new(0.55, 0, 0, 52)
	extras.Visible = false
	extras.Parent = footer
	Pieces.list(extras, 12, true, Enum.HorizontalAlignment.Right)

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
			modeName(folder)
		)
		kicker.Text = view.kicker or string.upper(modeName(folder))
		for _, child in tiles:GetChildren() do
			-- Keep the row's layout and its fit scale (phone review: clearing the UIScale too left
			-- the prizes full size while the progress band moved up for the shrunk row).
			if not (child:IsA("UIListLayout") or child == tileScale) then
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
		-- The prize scene (UX/RewardSceneView): the board settles, the XP tag lands, the Level
		-- stamp follows it, the Coin stamps down, the Mastery artifact appears; each amount counts
		-- up once its prize is down, and the choice waits for the scene's end (≤ 4 s).
		local ordered = RewardSceneView.order(view.tiles)
		local kinds = {}
		for _, tile in ordered do
			table.insert(kinds, tile.kind)
		end
		local plan = RewardSceneView.sequence(kinds, Motion.reduced(), view.levelUp ~= nil)
		sceneEndsAt = os.clock() + plan.total
		local arrivals = {}
		for index, tile in ordered do
			local slot = Instance.new("Frame")
			slot.Name = tile.kind
			slot.BackgroundTransparency = 1
			slot.Size = UDim2.fromOffset(RewardSceneView.SLOT_W, 250)
			slot.LayoutOrder = index * 2
			slot.Parent = tiles
			local artifact, amountSlot, set =
				RewardArtifacts.new(slot, tile.kind, tile.label, myMonster)
			set("+0")
			local target = tile.amount
			arrivals[index] = {
				artifact = artifact,
				lean = SLIP_LEAN[tile.kind] or 0,
				resolve = function()
					-- The prize's sound lands with it (AUDIO HOOK).
					local gain = GAIN_SOUND[tile.kind]
					if gain and target > 0 then
						AudioPlayer.play(gain)
					end
					Motion.count(amountSlot, 0, target, function(n: number)
						local text = string.format("+%d", math.floor(n + 0.5))
						set(text)
						return text
					end)
				end,
			}
		end
		local levelStamp: GuiObject? = nil
		if view.levelUp then
			local stamp = Pieces.stamp({
				parent = tiles,
				text = "Level " .. view.levelUp,
				tone = "candle",
				size = 30,
				tilt = 6,
			})
			-- Right after the XP tag (its slot is LayoutOrder 2), else at the end of the row.
			stamp.LayoutOrder = if ordered[1] and ordered[1].kind == "xp" then 3 else 99
			Motion.scaleOf(stamp).Scale = if plan.total > 0 then 0.01 else 1 -- keeps its place
			levelStamp = stamp
		end
		local boardShown = #view.tiles > 0
		board.Visible = boardShown
		local function playScene()
			for _, beat in plan.beats do
				if beat.step == "board" and boardShown then
					Motion.woodHeavy(board, beat.at, nil, 24)
				elseif beat.step == "prize" and beat.index then
					local entry = arrivals[beat.index]
					arrive(entry.artifact, beat, entry.lean, entry.resolve, 2.6 + beat.index * 0.35)
				elseif beat.step == "level" and levelStamp then
					local stamp = levelStamp
					task.delay(beat.at, function()
						if stamp.Parent then
							AudioPlayer.play("Rewards_LevelUp") -- masks the stamp's own sound
							Motion.stamp(stamp, stamp.Rotation)
						end
					end)
				end
			end
		end
		local hasTiles = #view.tiles > 0
		if not hasTiles then
			-- No prizes: the notes go on the inked haul slip instead of a bare line on the sheet.
			haulSlip(tiles, view)
		end
		notes.Text = if hasTiles then table.concat(view.notes, "\n") else ""
		notes.Visible = hasTiles
		titleLabel.Text = view.title
		marginNote.Text = view.marginNote or ""
		-- RANKED HOOK: a Ranked result shows its rank slip where the margin note sits.
		local rankSlip = RankedResult.render(content, Session.data("Rewards"))
		marginNote.Visible = view.marginNote ~= nil and rankSlip == nil
		-- The sheet closes up around what is there: no empty tile row, no empty notes band. Its
		-- height comes from the content (padding, title, the row, notes, footer), and on a short
		-- screen the row scales to fit between the title and the footer (Studio review, phone: the
		-- prizes ran under the buttons when the sheet was the full height minus a fixed amount).
		-- MASTERY HOOK: the band's height (0 when there is nothing to show) joins the sheet.
		-- A phone's sheet is short and wide: the prizes and the band sit side by side there, or
		-- the band leaves the prize row at its 0.4 floor (iPhone review: tiny prizes, "MASTE").
		local canvas = Kit.canvas(root)
		local contentW = shape.holder.Size.X.Offset - 2 * 28
		local side = hasTiles and Kit.compact(root)
		local sideRowW = SIDE_ROW_SHARE * contentW
		local bandH = ProgressBand.render(
			band,
			root,
			Session.data("Rewards"),
			folder:GetAttribute("MatchId") :: any,
			if side then contentW - sideRowW - SIDE_GAP else nil
		)
		side = side and bandH > 0
		tiles.AnchorPoint = if side then Vector2.new(0, 0) else Vector2.new(0.5, 0)
		tiles.Position = if side then UDim2.fromOffset(0, ROW_Y) else UDim2.new(0.5, 0, 0, ROW_Y)
		-- At its natural width: the UIScale (fit <= sideRowW / ROW_W) brings it inside the column.
		tiles.Size = if side then UDim2.fromOffset(ROW_W, 280) else UDim2.new(1, 0, 0, 280)
		-- The row is the prizes (280) or the haul slip (HAUL_SLIP_H); both scale to fit alike.
		local room = math.min(fullHeight + bandH, canvas.h - 24)
		local rowH = if hasTiles then 280 else HAUL_SLIP_H
		local notesBand = if hasTiles and #view.notes > 0 then 84 else 0
		local fixed = 2 * 28 + ROW_Y + 16 + footerH + notesBand + if side then 0 else bandH
		local fit = math.clamp((room - fixed) / rowH, 0.4, 1)
		if side then
			-- Beside the band: the row is as tall as the band allows, and as wide as its column.
			fit = math.clamp(math.min(fit, sideRowW / ROW_W), 0.4, 1)
		end
		tileScale.Scale = fit
		local below = ROW_Y + math.floor(rowH * fit) + 12
		band.Position = if side
			then UDim2.fromOffset(sideRowW + SIDE_GAP, ROW_Y)
			else UDim2.fromOffset(0, below)
		local blockH = if side
			then math.max(math.floor(rowH * fit), bandH)
			else math.floor(rowH * fit)
		notes.Position = UDim2.fromOffset(0, if side then ROW_Y + blockH + 12 else below + bandH)
		local height = fixed + blockH
		shape.holder.Size = UDim2.fromOffset(shape.holder.Size.X.Offset, height)
		-- The board around the (scaled) row, whichever layout: its slots are centred in the row.
		local rowFrameW = if side then ROW_W else contentW
		local rect = RewardSceneView.board(
			if side then 0 else contentW * (1 - fit) / 2,
			ROW_Y,
			rowFrameW,
			rowH,
			#view.tiles,
			fit,
			true
		)
		board.Position = UDim2.fromOffset(rect.x, rect.y)
		board.Size = UDim2.fromOffset(rect.w, rect.h)
		playScene()
	end
	render()
	local choiceStart: GuiObject? = nil

	local function enableChoice()
		if buttons.Visible then
			return
		end
		-- CONTINUE / PLAY NEXT come in once the prize scene has played (it never holds them back
		-- more than the scene's 4 s; Reduced Motion: at once).
		local wait = sceneEndsAt - os.clock()
		if wait > 0 then
			task.delay(wait, function()
				if alive then
					enableChoice()
				end
			end)
			return
		end
		local custom = ctx.custom
		local choice = if custom
			then PostmatchView.customChoice(custom().isHost)
			else PostmatchView.choice(ctx.role, Session.data("CurrentGame"))
		if not choice then
			return
		end
		local spec = choice :: PostmatchView.Choice
		buttons.Visible = true
		local onlyWay = spec.secondary == nil -- the Yard's progression moment: one way on
		local actions = PostmatchView.CUSTOM_ACTIONS
		local function intentFor(action: string): string
			if action == actions.leave then
				return "custom.leave"
			elseif
				action == actions.playAgain
				or action == actions.changeMode
				or action == actions.changeMap
			then
				return "custom.rematch"
			end
			return if action == "PLAY_NEXT" then "casual.playAgain" else "hub.return"
		end
		local function send(action: string)
			local result = Session.request(intentFor(action), {})
			if not result.ok then
				countdown.Text = SliceViews.errorText(result.code)
				return
			end
			if action == "PLAY_NEXT" or action == actions.playAgain then
				AudioPlayer.play("Match_PlayNext") -- the server took the Play Again
			end
			if custom and action ~= actions.leave then
				if ctx.onCustom then
					ctx.onCustom(action) -- the lobby reopens on this server: no travel
				end
				return
			end
			if ctx.sent then
				ctx.sent(if custom then "RETURN_SOCIAL" else action)
			end
		end
		extras.Visible = spec.extra ~= nil
		local extraButtons: { GuiObject } = {}
		for index, extra in spec.extra or {} do
			local button = Controls.button({
				parent = extras,
				text = extra.label,
				style = "paper",
				small = true,
				size = UDim2.fromOffset(180, 48),
				order = index,
				name = "Extra" .. index,
				onClick = function()
					send(extra.action)
				end,
			})
			table.insert(extraButtons, button.button)
		end
		local secondary = if onlyWay
			then nil
			else Controls.button({
				parent = buttons,
				text = spec.secondaryLabel or "",
				style = "paper",
				glyph = "back",
				small = true,
				size = UDim2.fromOffset(250, 56),
				order = 1,
				name = "Secondary",
				onClick = function()
					send(spec.secondary :: string) -- RETURN_SOCIAL → hub.return
				end,
			})
		local primary = Controls.button({
			parent = buttons,
			text = spec.primaryLabel,
			style = "candle",
			glyph = "confirm",
			lettering = not onlyWay, -- PLAY NEXT in SPOOKSIDE lettering once uploaded (UI agent)
			size = UDim2.fromOffset(250, 56),
			order = 2,
			name = "Primary",
			onClick = function()
				send(spec.primary) -- PLAY_NEXT → casual.playAgain, RETURN_SOCIAL → hub.return
			end,
		})
		choiceStart = Focus.apply("PM-40", {
			primary = primary.button,
			secondary = if secondary then secondary.button else nil,
		}) or primary.button
		-- A controller reaches the host's extra row above (and back down to PLAY AGAIN).
		for index, button in extraButtons do
			button.NextSelectionDown = primary.button
			button.NextSelectionLeft = extraButtons[index - 1]
			button.NextSelectionRight = extraButtons[index + 1]
		end
		if extraButtons[1] then
			primary.button.NextSelectionUp = extraButtons[#extraButtons]
			if secondary then
				secondary.button.NextSelectionUp = extraButtons[1]
			end
		end
		local back = if secondary then secondary.button else primary.button
		Kit.openModal("results", function()
			Focus.start(back)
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
			Motion.dismiss(frame, shape.holder, "rewards", frame:FindFirstChild("Scrim") :: Frame?)
		end,
		enableChoice = enableChoice,
	}
end

return Postmatch
