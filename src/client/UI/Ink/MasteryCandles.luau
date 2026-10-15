--!strict
-- The Mastery candle shrine (Midnight Paper & Ink): one monster's ten Mastery candles standing on
-- a crooked shelf, never a bar and never "Level N" text (docs/architecture/ECONOMY.md §6). The
-- data is always a UX/MasteryView track or moment built from the server's numbers.
--
--   UNLIT      a dull wax stub with a dark wick
--   WICK GLOW  the current candle: its wick ember glows and its wax warms from the bottom up as
--              the monster gets closer (the warmth is the progress, inside the candle itself)
--   LIT        bone wax, a flame, a soft warm halo
--   MILESTONE  candles 5 and 10 stand taller with a candle collar stamped V / X and a larger
--              flame and halo; all ten lit puts the MASTERED seal on the shelf
--
-- The candle-lit moment (`play`) runs MasteryView.beats: the wick sparks, the flame catches
-- (CANDLE_FLARE), warm light spreads, the candle gives a small monster-specific reaction (Werewolf
-- hop, Witch hex-flicker, Ghost drift, Skeleton rattle) and a short "CANDLE X LIT" stamp
-- lands. Candle 10 adds a ripple through all ten flames and the seal. Reduced Motion: the final
-- state and the line appear at once (no spark, reaction or ripple); Reduced Flash: no spark or
-- flare. One-shot tweens only (no per-frame work).
--
-- TEMP_ART: drawn from UI primitives (every candle carries TempArt). FINAL_ART_REQUIRED: the
-- exported candle prints (wax body, drips, flame, collar) replace the frames, not the states.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MasteryView = require(Shared:WaitForChild("UX"):WaitForChild("MasteryView"))

local Ink = script.Parent
local Theme = require(Ink.Parent.Theme)
local Shapes = require(Ink.Shapes)
local Pieces = require(Ink.Pieces)
local Motion = require(Ink.Motion)
local Type = require(Ink.Type)
local AudioPlayer = require(Ink.Parent.Parent.Presentation.Audio.AudioPlayer)

local MasteryCandles = {}

local P = Theme.palette

-- Authored silhouette of the row: each candle's wax height (share of the tallest) and lean, so
-- the shelf reads crooked and hand-set, never ten equal bars. Milestones (5, 10) stand tallest.
local HEIGHT = { 0.62, 0.72, 0.56, 0.7, 0.88, 0.64, 0.58, 0.74, 0.66, 1 }
local LEAN = { -2.2, 1.4, -0.8, 2, 0, -1.6, 1, -2.4, 1.6, 0 }
local DRIP = { 0.3, 0.7, 0.45, 0.2, 0.62, 0.38, 0.8, 0.28, 0.55, 0.4 }
local ROMAN: { [number]: string } = { [5] = "V", [10] = "X" }

local function round(target: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = target
end

local function edge(target: GuiObject, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = target
end

local function frame(
	parent: Instance,
	name: string,
	color: Color3,
	size: UDim2,
	position: UDim2,
	anchor: Vector2?,
	z: number?
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Size = size
	f.Position = position
	f.AnchorPoint = anchor or Vector2.zero
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

local function info(seconds: number, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	return TweenInfo.new(
		seconds,
		style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out
	)
end

-- Plays a one-shot tween unless Reduced Motion is on (then the goal applies at once).
local function tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?
)
	Motion.tween(instance, seconds, goal, style)
end

type Candle = {
	index: number,
	slot: Frame, -- leans; the reaction moves it
	wax: Frame,
	warm: Frame,
	wick: Frame,
	ember: Frame,
	flame: Frame,
	core: Frame,
	halo: Frame,
	milestone: boolean,
	setState: (MasteryView.CandleState, number) -> (),
}

export type Options = {
	parent: Instance,
	width: number, -- canvas px
	height: number,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
	lineSize: number?, -- the moment's stamp text size (callers pass a readable size)
}

export type Shrine = {
	holder: Frame,
	set: (track: MasteryView.Track) -> (),
	play: (moment: MasteryView.Moment) -> number, -- seconds the moment takes
	destroy: () -> (),
}

-- A wax candle in its slot. `maxWax` is the tallest wax in px; the slot spans the shelf's
-- candle area.
local function buildCandle(
	parent: Frame,
	index: number,
	slotX: number,
	slotW: number,
	baseY: number,
	maxWax: number,
	waxW: number
): Candle
	local milestone = MasteryView.isMilestone(index)
	local waxH = math.floor(maxWax * HEIGHT[index])
	local flameW = math.floor(waxW * (if milestone then 1.15 else 0.95))
	local flameH = math.floor(flameW * 1.55)
	local wickH = math.max(4, math.floor(waxW * 0.38))
	local slotH = waxH + wickH + flameH + 4
	local slot = Instance.new("Frame")
	slot.Name = "Candle" .. index
	slot.BackgroundTransparency = 1
	slot.AnchorPoint = Vector2.new(0.5, 1)
	slot.Position = UDim2.fromOffset(slotX + slotW / 2, baseY)
	slot.Size = UDim2.fromOffset(slotW, slotH)
	slot.Rotation = LEAN[index]
	slot.ZIndex = 3
	slot:SetAttribute("TempArt", "masteryCandle: FINAL_ART_REQUIRED")
	slot.Parent = parent

	-- Warm light behind the flame (lit only).
	local haloD = math.floor(waxW * (if milestone then 4.2 else 3.2))
	local halo = frame(
		slot,
		"Halo",
		P.candleBright,
		UDim2.fromOffset(haloD, haloD),
		UDim2.new(0.5, 0, 1, -(waxH + wickH + flameH * 0.45)),
		Vector2.new(0.5, 0.5),
		1
	)
	halo.BackgroundTransparency = 1
	round(halo, UDim.new(1, 0))

	local wax = frame(
		slot,
		"Wax",
		P.paperShade,
		UDim2.fromOffset(waxW, waxH),
		UDim2.fromScale(0.5, 1),
		Vector2.new(0.5, 1),
		3
	)
	wax.ClipsDescendants = true
	round(wax, UDim.new(0, math.max(3, math.floor(waxW * 0.22))))
	edge(wax, Theme.line.ink, 2)
	-- The warmth rising inside the wax as the glowing candle nears its threshold.
	local warm = frame(
		wax,
		"Warm",
		P.candle,
		UDim2.fromScale(1, 0),
		UDim2.fromScale(0, 1),
		Vector2.new(0, 1),
		3
	)
	warm.BackgroundTransparency = 0.25
	-- A drip down one side (physical wax, never a clean bar).
	local drip = frame(
		slot,
		"Drip",
		P.bone,
		UDim2.fromOffset(math.max(3, math.floor(waxW * 0.24)), math.floor(waxH * DRIP[index] * 0.5)),
		UDim2.new(0.5, math.floor(waxW * (if index % 2 == 0 then 0.18 else -0.42)), 1, -waxH + 1),
		Vector2.zero,
		4
	)
	round(drip, UDim.new(1, 0))
	if milestone then
		-- A candle-coloured collar stamped with the milestone's numeral.
		local collar = frame(
			slot,
			"Collar",
			P.candle,
			UDim2.fromOffset(waxW + 6, math.max(8, math.floor(waxH * 0.2))),
			UDim2.new(0.5, 0, 1, -math.floor(waxH * 0.32)),
			Vector2.new(0.5, 0.5),
			5
		)
		round(collar, UDim.new(0, 3))
		edge(collar, Theme.line.ink, 2)
		Type.label({
			parent = collar,
			text = ROMAN[index] or "",
			role = Theme.type.stamp,
			size = math.max(10, math.floor(waxH * 0.18)),
			color = Theme.text.onCandle,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 1),
			zIndex = 6,
		})
	end
	local wick = frame(
		slot,
		"Wick",
		Theme.line.ink,
		UDim2.fromOffset(3, wickH),
		UDim2.new(0.5, 0, 1, -waxH),
		Vector2.new(0.5, 1),
		4
	)
	local ember = frame(
		slot,
		"Ember",
		P.amber,
		UDim2.fromOffset(math.max(5, math.floor(waxW * 0.34)), math.max(5, math.floor(waxW * 0.34))),
		UDim2.new(0.5, 0, 1, -(waxH + wickH)),
		Vector2.new(0.5, 0.5),
		5
	)
	round(ember, UDim.new(1, 0))
	ember.Visible = false
	-- The flame: an outer teardrop (round body + a turned tip) and a warm core.
	local flame = Instance.new("Frame")
	flame.Name = "Flame"
	flame.BackgroundTransparency = 1
	flame.AnchorPoint = Vector2.new(0.5, 1)
	flame.Position = UDim2.new(0.5, 0, 1, -(waxH + wickH - 2))
	flame.Size = UDim2.fromOffset(flameW, flameH)
	flame.ZIndex = 5
	flame.Visible = false
	flame.Parent = slot
	local body = frame(
		flame,
		"Body",
		P.candleBright,
		UDim2.fromScale(1, 0.66),
		UDim2.fromScale(0.5, 1),
		Vector2.new(0.5, 1),
		5
	)
	round(body, UDim.new(1, 0))
	local tip = frame(
		flame,
		"Tip",
		P.candleBright,
		UDim2.fromScale(0.62, 0.42),
		UDim2.fromScale(0.5, 0.36),
		Vector2.new(0.5, 0.5),
		5
	)
	tip.Rotation = 45
	round(tip, UDim.new(0.2, 0))
	local core = frame(
		flame,
		"Core",
		P.candle,
		UDim2.fromScale(0.46, 0.36),
		UDim2.fromScale(0.5, 0.94),
		Vector2.new(0.5, 1),
		6
	)
	round(core, UDim.new(1, 0))

	local candle: Candle
	candle = {
		index = index,
		slot = slot,
		wax = wax,
		warm = warm,
		wick = wick,
		ember = ember,
		flame = flame,
		core = core,
		halo = halo,
		milestone = milestone,
		setState = function(state: MasteryView.CandleState, progress: number)
			local lit = state == "lit"
			wax.BackgroundColor3 = if lit then P.bone else P.paperShade
			drip.Visible = lit
			warm.Size =
				UDim2.fromScale(1, if state == "glow" then math.clamp(progress, 0, 1) else 0)
			ember.Visible = state == "glow"
			ember.BackgroundTransparency = if state == "glow" then 0.55 - 0.5 * progress else 1
			flame.Visible = lit
			body.BackgroundColor3 = P.candleBright
			tip.BackgroundColor3 = P.candleBright
			halo.BackgroundTransparency = if lit then (if milestone then 0.78 else 0.86) else 1
			wick.BackgroundColor3 = if lit then Theme.line.ink else P.inkMuted
		end,
	}
	return candle
end

-- The shrine for one monster. Call `set(track)` for a state, `play(moment)` for the postmatch
-- candle-lit moment (starting from `moment.before`).
function MasteryCandles.shrine(o: Options): Shrine
	local w, h = o.width, o.height
	local holder = Instance.new("Frame")
	holder.Name = o.name or "MasteryCandles"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(w, h)
	holder.Position = o.position or UDim2.new()
	holder.AnchorPoint = o.anchor or Vector2.zero
	holder.LayoutOrder = o.order or 0
	holder:SetAttribute("TempArt", "masteryShrine: FINAL_ART_REQUIRED")
	holder.Parent = o.parent

	-- The crooked shelf the candles stand on (a hand-cut night plank on its ink plate).
	local shelfH = math.clamp(math.floor(h * 0.11), 8, 18)
	Shapes.new({
		kind = "plaque",
		material = "nightRaised",
		parent = holder,
		size = UDim2.fromOffset(w - 8, shelfH),
		position = UDim2.new(0.5, 0, 1, -6),
		anchor = Vector2.new(0.5, 1),
		name = "Shelf",
		plate = "m",
		tilt = -0.7,
		zIndex = 2,
	})
	-- Warm light pooled on the wall behind the row: it grows with the candles lit.
	local pool = frame(
		holder,
		"WarmLight",
		P.candleDeep,
		UDim2.fromScale(1, 0.7),
		UDim2.new(0.5, 0, 1, -shelfH),
		Vector2.new(0.5, 1),
		1
	)
	pool.BackgroundTransparency = 1
	round(pool, UDim.new(0.5, 0))
	local falloff = Instance.new("UIGradient")
	falloff.Rotation = 90
	falloff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	falloff.Parent = pool

	local pad = math.floor(w * 0.035)
	local slotW = (w - 2 * pad) / MasteryView.CANDLES
	local waxW = math.clamp(math.floor(slotW * 0.42), 6, 28)
	local flameRoom = math.floor(waxW * 1.15 * 1.55) + math.max(4, math.floor(waxW * 0.38)) + 6
	local baseY = h - shelfH - 6 + 2
	local maxWax = math.max(12, baseY - flameRoom - math.floor(h * 0.04))
	local candles: { Candle } = {}
	for index = 1, MasteryView.CANDLES do
		candles[index] =
			buildCandle(holder, index, pad + (index - 1) * slotW, slotW, baseY, maxWax, waxW)
	end

	local seal: Frame? = nil
	local line: Frame? = nil
	local alive = true

	local function showSeal(on: boolean)
		if on and not seal then
			seal = Pieces.stamp({
				parent = holder,
				text = "Mastered",
				tone = "candle",
				size = o.lineSize or 22,
				icon = "flame",
				tilt = 5,
				position = UDim2.new(1, -4, 1, -shelfH - 8),
				anchor = Vector2.new(1, 1),
				name = "MasteredSeal",
			})
			if seal then
				seal.ZIndex = 8
			end
		elseif not on and seal then
			seal:Destroy()
			seal = nil
		end
	end

	local function warmthFor(lit: number)
		pool.BackgroundTransparency = 1 - math.clamp(lit / MasteryView.CANDLES, 0, 1) * 0.55
	end

	local function set(track: MasteryView.Track)
		for index, candle in candles do
			local state = track.candles[index]
			candle.setState(state.state, state.progress)
			candle.slot.Rotation = LEAN[index]
		end
		warmthFor(track.lit)
		showSeal(track.mastered)
	end

	-- A small, monster-specific reaction on the candle that just caught (never under Reduced Motion).
	local function react(candle: Candle, monster: string)
		if Motion.reduced() then
			return
		end
		local slot = candle.slot
		local rest = slot.Position
		local lean = LEAN[candle.index]
		if monster == "werewolf" then
			-- A pounce: the candle hops and lands.
			TweenService:Create(slot, info(0.12), { Position = rest - UDim2.fromOffset(0, 9) })
				:Play()
			task.delay(0.12, function()
				TweenService:Create(
					slot,
					info(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = rest }
				):Play()
			end)
		elseif monster == "witch" then
			-- A hex-flicker: the flame burns teal for a breath, then settles to candlelight.
			for _, part in candle.flame:GetChildren() do
				if part:IsA("Frame") and part.Name ~= "Core" then
					part.BackgroundColor3 = P.teal
					TweenService:Create(
						part,
						info(0.5, Enum.EasingStyle.Sine),
						{ BackgroundColor3 = P.candleBright }
					):Play()
				end
			end
		elseif monster == "ghost" then
			-- A drift: the flame slides aside, faint, and glides home.
			local flame = candle.flame
			local home = flame.Position
			flame.Position = home + UDim2.fromOffset(8, -2)
			TweenService
				:Create(flame, info(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
					Position = home,
				})
				:Play()
		elseif monster == "skeleton" then
			-- A rattle: two quick knocks either side.
			task.spawn(function()
				for _, turn in { lean + 5, lean - 5, lean + 3, lean } do
					if not alive then
						return
					end
					TweenService:Create(slot, info(0.05), { Rotation = turn }):Play()
					task.wait(0.05)
				end
			end)
		end
	end

	local function spark(candle: Candle)
		local ember = candle.ember
		ember.Visible = true
		ember.BackgroundColor3 = P.candleBright
		ember.BackgroundTransparency = 0
		local scale = Motion.scaleOf(ember)
		scale.Scale = 0.3
		TweenService:Create(scale, info(0.1), { Scale = 1.7 }):Play()
		task.delay(0.1, function()
			TweenService:Create(scale, info(0.1), { Scale = 1 }):Play()
		end)
	end

	local function catch(candle: Candle)
		-- The candle catches: its ignition cue (the tenth gets the stronger one); silent until approved.
		AudioPlayer.play(
			if candle.index >= MasteryView.CANDLES then "Mastery_CandleTen" else "Mastery_CandleLit"
		)
		candle.setState("lit", 1)
		candle.ember.Visible = false
		Motion.candleFlare(candle.flame) -- none with Reduced Motion or Reduced Flash
	end

	local function spread(candle: Candle)
		local target = if candle.milestone then 0.78 else 0.86
		candle.halo.BackgroundTransparency = 1
		Motion.fade(candle.halo, { BackgroundTransparency = target }, 0.5)
	end

	local function stampLine(text: string)
		if line then
			line:Destroy()
		end
		line = Pieces.stamp({
			parent = holder,
			text = text,
			tone = "candle",
			size = o.lineSize or 22,
			tilt = -4,
			-- Just above the shelf's top-right corner, clear of the flames (callers keep that row
			-- free: the postmatch band's kicker stops at 60% of the width).
			position = UDim2.new(1, -4, 0, 2),
			anchor = Vector2.new(1, 1),
			name = "LitLine",
		})
		if line then
			line.ZIndex = 9
		end
	end

	local function play(moment: MasteryView.Moment): number
		set(moment.before)
		local reduced = Motion.reduced()
		local beats = MasteryView.beats(moment, reduced, Motion.flashAllowed())
		local lit = 0
		local last = 0
		for _, beat in beats do
			last = math.max(last, beat.at)
			task.delay(beat.at, function()
				if not alive or not holder.Parent then
					return
				end
				local candle = if beat.candle then candles[beat.candle] else nil
				if beat.kind == "warm" and candle then
					local done = table.find(moment.newlyLit, candle.index) ~= nil
					local target = if done then 1 else moment.after.candles[candle.index].progress
					candle.ember.Visible = true
					tween(
						candle.warm,
						MasteryView.BEAT.warm,
						{ Size = UDim2.fromScale(1, target) },
						Enum.EasingStyle.Quint
					)
				elseif beat.kind == "spark" and candle then
					spark(candle)
				elseif beat.kind == "flame" and candle then
					catch(candle)
					lit += 1
					warmthFor(moment.before.lit + lit)
				elseif beat.kind == "halo" and candle then
					spread(candle)
				elseif beat.kind == "react" and candle then
					react(candle, moment.monster)
				elseif beat.kind == "glow" and candle then
					local progress = moment.after.progress
					candle.setState("glow", 0)
					tween(
						candle.warm,
						MasteryView.BEAT.warm,
						{ Size = UDim2.fromScale(1, progress) },
						Enum.EasingStyle.Quint
					)
				elseif beat.kind == "ripple" then
					for index, each in candles do
						Motion.candleFlare(each.flame, (index - 1) * 0.06)
					end
				elseif beat.kind == "seal" then
					showSeal(true)
				elseif beat.kind == "line" and moment.line then
					stampLine(moment.line)
				end
			end)
		end
		return last + 0.6
	end

	return {
		holder = holder,
		set = set,
		play = play,
		destroy = function()
			alive = false
			holder:Destroy()
		end,
	}
end

export type Pips = { holder: Frame, set: (MasteryView.Pips?) -> () }

-- Monster Select's subtle indicator: ten tiny candles (a flame on each lit one, the milestones a
-- little taller). Hidden until the server's snapshot has arrived.
function MasteryCandles.pips(parent: Instance, width: number, height: number): Pips
	local holder = Instance.new("Frame")
	holder.Name = "MasteryPips"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(width, height)
	holder.Visible = false
	holder:SetAttribute("TempArt", "masteryPips: FINAL_ART_REQUIRED")
	holder.Parent = parent
	local step = width / MasteryView.CANDLES
	local stubW = math.max(4, math.floor(step * 0.34))
	local wax: { Frame } = {}
	local flames: { Frame } = {}
	for index = 1, MasteryView.CANDLES do
		local tall = MasteryView.isMilestone(index)
		local waxH = math.floor(height * (if tall then 0.62 else 0.46))
		local stub = frame(
			holder,
			"Pip" .. index,
			P.paperShade,
			UDim2.fromOffset(stubW, waxH),
			UDim2.new(0, math.floor((index - 0.5) * step), 1, 0),
			Vector2.new(0.5, 1),
			2
		)
		stub.Rotation = LEAN[index] * 0.6
		round(stub, UDim.new(0, 2))
		edge(stub, Theme.line.ink, 1.5)
		local flame = frame(
			holder,
			"PipFlame" .. index,
			P.candleBright,
			UDim2.fromOffset(stubW, math.floor(height * 0.34)),
			UDim2.new(0, math.floor((index - 0.5) * step), 1, -waxH - 1),
			Vector2.new(0.5, 1),
			3
		)
		round(flame, UDim.new(1, 0))
		flame.Visible = false
		wax[index] = stub
		flames[index] = flame
	end
	return {
		holder = holder,
		set = function(pips: MasteryView.Pips?)
			holder.Visible = pips ~= nil
			if not pips then
				return
			end
			for index = 1, MasteryView.CANDLES do
				local lit = index <= pips.lit
				wax[index].BackgroundColor3 = if lit then P.bone else P.paperShade
				wax[index].BackgroundTransparency = if lit then 0 else 0.25
				flames[index].Visible = lit
			end
		end,
	}
end

return table.freeze(MasteryCandles)
