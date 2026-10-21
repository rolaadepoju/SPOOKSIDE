--!strict
-- The Mastery stage (Midnight Paper & Ink): the Candle Moon shrine scene with the few words that
-- support it. Used by the Locker's Mastery page (portrait framing, words and candle targets), the
-- postmatch progress band (row framing, no words) and the postmatch candle moment.
--
--   3D       Presentation/Mastery/MasteryShrinePresenter in a ViewportFrame over a moonlit night
--            backdrop, when ReplicatedStorage.MasteryKit is imported and complete
--   2D       otherwise Ink/MasteryCandles (the TEMP shelf), never an error
--   Words    only these, inside UX/MasteryShrineView.SAFE: MASTERY + the monster's name (top left),
--            "2 / 10 candles" + the way to the next candle (top right), MASTERED by the plaque;
--            the name is also lettered on the paper plaque when the plaque is big enough to read
--   Targets  ten invisible buttons over the candles (hover, tap, controller focus), each at least
--            44 px wide, with a restrained answer (the wax brightens, a faint glow) and a paper
--            tooltip ("Candle IV · 1,250 Mastery XP to go")
--   Moment   `play` runs UX/MasteryShrineView.ignition: the camera pushes to the candle, the wick
--            glows, a spark, the flame, warm light, the monster reacts, "CANDLE III LIT", the
--            camera settles, Continue. Candle X wakes the shrine and seals the plaque.
--            Reduced Motion: no push, settle, reaction or spark; ignition, fades, light and the
--            stamp stay. Reduced Flash: no spark or flare.
-- Never per frame: tweens and task.delay only, and everything stops when the holder goes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local MasteryView = require(UX:WaitForChild("MasteryView"))
local MasteryShrineView = require(UX:WaitForChild("MasteryShrineView"))

local Ink = script.Parent
local Theme = require(Ink.Parent.Theme)
local Shapes = require(Ink.Shapes)
local Pieces = require(Ink.Pieces)
local Motion = require(Ink.Motion)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local MasteryCandles = require(Ink.MasteryCandles)
local MasteryShrinePresenter = require(
	Ink.Parent.Parent
		:WaitForChild("Presentation")
		:WaitForChild("Mastery")
		:WaitForChild("MasteryShrinePresenter")
)

local MasteryStage = {}

local P = Theme.palette

export type Options = {
	parent: Instance,
	width: number, -- canvas px
	height: number,
	monster: string,
	skin: string?,
	framing: MasteryShrineView.FramingKind, -- "portrait" (Locker, the moment) or "row" (the band)
	labels: boolean,
	interactive: boolean,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
	zIndex: number?,
	px: ((number) -> number)?, -- readable text size (UX/UiLayout.readablePx over the canvas fit)
	scale: number?, -- canvas px -> screen px (hit targets stay >= 44 screen px)
}

export type Hooks = {
	onContinue: (() -> ())?, -- the Continue beat (the moment shows its button)
}

export type Stage = {
	holder: Frame,
	threeD: boolean,
	set: (track: MasteryView.Track) -> (),
	play: (moment: MasteryView.Moment, hooks: Hooks?) -> number,
	focusTarget: GuiObject?,
	-- A changed Reduced Motion / Reduced Flash setting (read once at `new` otherwise).
	setReduced: (reduced: boolean, flash: boolean) -> (),
	destroy: () -> (),
}

local function frame(parent: Instance, name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function zone(
	parent: Instance,
	name: string,
	box: { u0: number, v0: number, u1: number, v1: number },
	z: number
): Frame
	local f = frame(parent, name, z)
	f.Position = UDim2.fromScale(box.u0, box.v0)
	f.Size = UDim2.fromScale(box.u1 - box.u0, box.v1 - box.v0)
	return f
end

-- The moonlit night behind the scene: deep plum at the top falling to the moon-base blue, with a
-- faint teal breath behind the moon window.
local function backdrop(holder: Frame)
	holder.BackgroundTransparency = 0
	holder.BackgroundColor3 = P.plumDeep
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, P.plumDeep),
		ColorSequenceKeypoint.new(0.55, P.tealDeep),
		ColorSequenceKeypoint.new(1, P.moonBase),
	})
	gradient.Parent = holder
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = holder
end

function MasteryStage.new(o: Options): Stage
	local w, h = o.width, o.height
	local z = o.zIndex or 3
	local px = o.px or function(size: number): number
		return size
	end
	local holder = Instance.new("Frame")
	holder.Name = o.name or "MasteryStage"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromOffset(w, h)
	holder.Position = o.position or UDim2.new()
	holder.AnchorPoint = o.anchor or Vector2.zero
	holder.LayoutOrder = o.order or 0
	holder.ZIndex = z
	holder.Parent = o.parent
	local alive = true
	holder.Destroying:Once(function()
		alive = false
	end)

	local reduced, flash = Motion.reduced(), Motion.flashAllowed()
	local presenter = MasteryShrinePresenter.new({
		parent = holder,
		monster = o.monster,
		skin = o.skin,
		framing = o.framing,
		size = Vector2.new(w, h),
		reduced = reduced,
		flash = flash,
		zIndex = z + 1,
	})

	-- The 2D fallback: the TEMP candle shelf, under the words.
	-- Only the 3D scene clips (its rounded night backdrop): the 2D shelf's "CANDLE III LIT" line
	-- stands just above the shelf, which starts at the top of a band's stage.
	local flat: MasteryCandles.Shrine? = nil
	holder.ClipsDescendants = presenter ~= nil
	if presenter then
		backdrop(holder)
	else
		local top = if o.labels then math.floor(h * 0.3) else 0
		flat = MasteryCandles.shrine({
			parent = holder,
			width = w,
			height = h - top,
			position = UDim2.fromOffset(0, top),
			name = "Shrine",
			lineSize = px(18),
		});
		(flat :: MasteryCandles.Shrine).holder.ZIndex = z + 1
	end

	-- Words --------------------------------------------------------------------------------------
	local words = frame(holder, "Words", z + 4)
	local nameLabel: TextLabel? = nil
	local countLabel: TextLabel? = nil
	local nextLabel: TextLabel? = nil
	local setTube: ((number) -> ())? = nil
	local tubeHolder: Frame? = nil
	local masteredStamp: Frame? = nil
	local plaqueLabel: TextLabel? = nil
	if o.labels then
		local S = MasteryShrineView.SAFE
		local nameZone = zone(words, "NameZone", S.name, z + 4)
		local kickerPx, namePx, linePx = px(14), px(30), px(16)
		Type.label({
			parent = nameZone,
			text = "Mastery",
			role = Theme.type.kicker,
			size = kickerPx,
			color = Theme.state.focus,
			box = UDim2.new(1, 0, 0, math.ceil(kickerPx * 1.3)),
			name = "Kicker",
			shadow = true,
		}).ZIndex = z
			+ 5
		nameLabel = Type.label({
			parent = nameZone,
			text = "",
			role = Theme.type.title,
			size = namePx,
			color = Theme.text.onNight,
			box = UDim2.new(1, 0, 0, math.ceil(namePx * 1.25)),
			position = UDim2.fromOffset(0, math.ceil(kickerPx * 1.3)),
			scaled = true,
			name = "MonsterName",
			shadow = true,
		});
		(nameLabel :: TextLabel).ZIndex = z + 5
		local countZone = zone(words, "CountZone", S.count, z + 4)
		countLabel = Type.label({
			parent = countZone,
			text = "",
			role = Theme.type.section,
			size = px(18),
			color = Theme.text.onNight,
			align = Enum.TextXAlignment.Right,
			box = UDim2.new(1, 0, 0, math.ceil(px(18) * 1.35)),
			name = "Candles",
			shadow = true,
		});
		(countLabel :: TextLabel).ZIndex = z + 5
		local tubeY = math.ceil(px(18) * 1.35) + 4
		local tube, setter =
			Pieces.tube(countZone, UDim2.new(0.8, 0, 0, math.max(8, px(7))), Theme.state.focus)
		tube.AnchorPoint = Vector2.new(1, 0)
		tube.Position = UDim2.new(1, 0, 0, tubeY)
		tube.ZIndex = z + 5
		tubeHolder = tube
		setTube = setter
		nextLabel = Type.label({
			parent = countZone,
			text = "",
			role = Theme.type.compact,
			size = linePx,
			color = Theme.text.onNightSecondary,
			align = Enum.TextXAlignment.Right,
			-- Up to three lines: the XP to the next candle and what it grants (candle X grants two
			-- pieces, "Ghost Night-Gold + Ghost MASTERED Pose").
			box = UDim2.new(1, 0, 0, math.ceil(linePx * 1.35) * 3),
			position = UDim2.fromOffset(0, tubeY + math.max(8, px(7)) + 4),
			wrap = true,
			name = "NextCandle",
			shadow = true,
		});
		(nextLabel :: TextLabel).ZIndex = z + 5
		if presenter then
			plaqueLabel = Type.label({
				parent = words,
				text = "",
				role = Theme.type.title,
				size = px(16),
				color = Theme.text.onPaper,
				align = Enum.TextXAlignment.Center,
				box = UDim2.fromOffset(10, 10),
				anchor = Vector2.new(0.5, 0.5),
				scaled = true,
				name = "PlaqueName",
			});
			(plaqueLabel :: TextLabel).ZIndex = z + 2
		end
	end

	-- The name on the paper plaque, where the plaque lands in this view. Held hidden while the
	-- ignition's camera is pushed in (MasteryShrineView.plaqueHeld): it is placed for the resting
	-- view, and would float off the plaque during the push.
	local currentName = ""
	local plaqueHeld = false
	local function placePlaque()
		local label = plaqueLabel
		if not (label and presenter) then
			return
		end
		if plaqueHeld then
			label.Visible = false
			return
		end
		local cam = presenter.cameraNow()
		local aspect = presenter.aspect()
		local g = MasteryShrineView.GEOMETRY
		local half = g.plaqueSize[1] / 2 * 0.86
		local lu, lv, ok1 =
			MasteryShrineView.project(cam, aspect, { g.plaque[1] + half, g.plaque[2], g.plaque[3] })
		local ru, rv, ok2 =
			MasteryShrineView.project(cam, aspect, { g.plaque[1] - half, g.plaque[2], g.plaque[3] })
		local wPx = math.abs(ru - lu) * holder.AbsoluteSize.X
		local visible = ok1 and ok2 and wPx >= 60 and lv < 0.99 and rv < 0.99
		label.Visible = visible and currentName ~= ""
		if visible then
			local hPx = wPx / g.plaqueSize[1] * g.plaqueSize[2] * 0.62
			label.Position = UDim2.fromScale((lu + ru) / 2, (lv + rv) / 2)
			label.Size = UDim2.fromOffset(
				wPx / math.max(holder.AbsoluteSize.X / w, 0.01),
				hPx / math.max(holder.AbsoluteSize.Y / h, 0.01)
			)
			label.Rotation = -g.plaqueTilt
			label.Text = currentName
		end
	end

	-- Candle targets ----------------------------------------------------------------------------
	local targets: { TextButton } = {}
	local tooltip: Frame? = nil
	local tipLabel: TextLabel? = nil
	local lastTrack: MasteryView.Track? = nil
	local shownIndex: number? = nil
	-- Hides the tip for `index` (nil: whatever is shown). Leaving one candle after entering the
	-- next (mouse, or focus moving along the row) must not hide the newer one's tip.
	local function hideTip(index: number?)
		if index ~= nil and index ~= shownIndex then
			return
		end
		shownIndex = nil
		if tooltip then
			tooltip.Visible = false
		end
		if presenter then
			presenter.highlight(nil)
		end
	end
	local function showTip(index: number)
		local track = lastTrack
		local tip = tooltip
		local label = tipLabel
		if not (track and tip and label) then
			return
		end
		local text = MasteryShrineView.tooltip(track, index)
		if not text then
			return
		end
		label.Text = text
		local target = targets[index]
		local u = target.Position.X.Scale + target.Size.X.Scale / 2
		tip.Position = UDim2.new(math.clamp(u, 0.18, 0.82), 0, target.Position.Y.Scale, -6)
		tip.Visible = true
		shownIndex = index
		if presenter then
			presenter.highlight(index)
		end
	end
	local function placeTargets()
		if not presenter or #targets == 0 then
			return
		end
		local cam = presenter.cameraNow()
		local aspect = presenter.aspect()
		local screenW = math.max(holder.AbsoluteSize.X, 1)
		local boxes = MasteryShrineView.hitBoxes(cam, aspect, 22 / screenW)
		for i, box in boxes do
			local t = targets[i]
			t.Position = UDim2.fromScale(box.u0, math.clamp(box.v0, 0, 1))
			t.Size = UDim2.fromScale(
				box.u1 - box.u0,
				math.clamp(box.v1, 0, 1) - math.clamp(box.v0, 0, 1)
			)
		end
	end
	local focusTarget: GuiObject? = nil
	if o.interactive and presenter then
		local layer = frame(holder, "CandleTargets", z + 6)
		for index = 1, MasteryShrineView.CANDLES do
			local hit = Instance.new("TextButton")
			hit.Name = "Candle" .. MasteryShrineView.roman(index)
			hit.Text = ""
			hit.AutoButtonColor = false
			hit.BackgroundTransparency = 1
			hit.ZIndex = z + 6
			hit.Parent = layer
			Focus.prepare(hit)
			hit.MouseEnter:Connect(function()
				showTip(index)
			end)
			hit.MouseLeave:Connect(function()
				hideTip(index)
			end)
			hit.SelectionGained:Connect(function()
				showTip(index)
			end)
			hit.SelectionLost:Connect(function()
				hideTip(index)
			end)
			hit.Activated:Connect(function()
				showTip(index)
			end)
			targets[index] = hit
		end
		for index, hit in targets do
			hit.NextSelectionLeft = targets[index - 1]
			hit.NextSelectionRight = targets[index + 1]
		end
		focusTarget = targets[1]
		local tag = Shapes.new({
			kind = "slip",
			material = "paperRaised",
			parent = holder,
			size = UDim2.fromOffset(
				math.min(300, math.floor(w * 0.6)),
				math.ceil(px(15) * 1.5) + 12
			),
			anchor = Vector2.new(0.5, 1),
			name = "CandleTip",
			plate = "s",
			padding = 6,
			zIndex = z + 8,
		})
		tag.holder.Visible = false
		tipLabel = Type.label({
			parent = tag.content,
			text = "",
			role = Theme.type.caption,
			size = px(15),
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(1, 1),
			name = "Tip",
		});
		(tipLabel :: TextLabel).ZIndex = z + 9
		tooltip = tag.holder
	end

	local function layout()
		placeTargets()
		placePlaque()
	end
	if presenter then
		holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if alive then
				layout()
			end
		end)
	end

	local function showMastered(on: boolean)
		if on and not masteredStamp and o.labels then
			local box = MasteryShrineView.SAFE.mastered
			masteredStamp = Pieces.stamp({
				parent = words,
				text = MasteryShrineView.MASTERED,
				tone = "candle",
				size = px(20),
				icon = "flame",
				tilt = -4,
				position = UDim2.fromScale((box.u0 + box.u1) / 2, box.v0),
				anchor = Vector2.new(0.5, 1),
				name = "MasteredSeal",
			})
			if masteredStamp then
				masteredStamp.ZIndex = z + 7
			end
		elseif not on and masteredStamp then
			masteredStamp:Destroy()
			masteredStamp = nil
		end
	end

	local function setWords(track: MasteryView.Track)
		local labels = MasteryShrineView.labels(track)
		currentName = labels.name
		if nameLabel then
			nameLabel.Text = labels.name
		end
		if countLabel then
			countLabel.Text = labels.count
		end
		if nextLabel then
			nextLabel.Text = labels.next or ""
			nextLabel.Visible = labels.next ~= nil
		end
		if tubeHolder then
			tubeHolder.Visible = not track.mastered
		end
		if setTube then
			setTube(labels.progress)
		end
		showMastered(track.mastered)
		placePlaque()
	end

	local function set(track: MasteryView.Track)
		lastTrack = track
		if presenter then
			presenter.set(track)
		elseif flat then
			flat.set(track)
		end
		setWords(track)
		layout()
	end

	local litStamp: Frame? = nil
	local function stamp(text: string)
		if litStamp then
			litStamp:Destroy()
		end
		litStamp = Pieces.stamp({
			parent = words,
			text = text,
			tone = "candle",
			size = o.px and px(24) or 24,
			tilt = -5,
			position = UDim2.fromScale(0.5, 0.26),
			anchor = Vector2.new(0.5, 0.5),
			name = "LitStamp",
		})
		if litStamp then
			litStamp.ZIndex = z + 9
		end
	end

	local function play(moment: MasteryView.Moment, hooks: Hooks?): number
		-- The same settings the scene was built with (or last given), so the beats and the scene agree.
		local ignition = MasteryShrineView.ignition(moment, reduced, flash)
		if not presenter then
			setWords(moment.before)
			local seconds = if flat then flat.play(moment) else 0
			task.delay(seconds, function()
				if alive then
					lastTrack = moment.after
					setWords(moment.after)
					if hooks and hooks.onContinue then
						hooks.onContinue()
					end
				end
			end)
			return seconds
		end
		local shrine = presenter :: MasteryShrinePresenter.Shrine
		lastTrack = moment.before
		shrine.set(moment.before)
		setWords(moment.before)
		if not ignition then
			-- No new candle: the ember simply warms to where this match left it.
			task.delay(0.4, function()
				if alive then
					set(moment.after)
				end
			end)
			return 0.4
		end
		local run = ignition :: MasteryShrineView.Ignition
		for _, t in targets do
			t.Visible = false
		end
		hideTip(nil)
		for _, b in run.beats do
			task.delay(b.at, function()
				if not alive then
					return
				end
				shrine.beat(b, run, moment.after)
				local wasHeld = plaqueHeld
				plaqueHeld = MasteryShrineView.plaqueHeld(plaqueHeld, b.kind)
				if plaqueHeld and not wasHeld then
					placePlaque()
				end
				if b.kind == "settle" then
					-- Back on the plaque once the camera has eased home.
					task.delay(MasteryShrineView.IGNITION.settleCamera, function()
						if alive and plaqueHeld then
							plaqueHeld = false
							placePlaque()
						end
					end)
				end
				if b.kind == "stamp" then
					stamp(run.stamp)
				elseif b.kind == "seal" then
					showMastered(true)
				elseif b.kind == "continue" then
					lastTrack = moment.after
					setWords(moment.after)
					for _, t in targets do
						t.Visible = true
					end
					layout()
					if hooks and hooks.onContinue then
						hooks.onContinue()
					end
				end
			end)
		end
		return run.total
	end

	return {
		holder = holder,
		threeD = presenter ~= nil,
		set = set,
		play = play,
		focusTarget = focusTarget,
		setReduced = function(nowReduced: boolean, nowFlash: boolean)
			reduced, flash = nowReduced, nowFlash
			if presenter then
				presenter.setReduced(nowReduced, nowFlash)
			end
		end,
		destroy = function()
			alive = false
			if presenter then
				presenter.destroy()
			elseif flat then
				flat.destroy()
			end
			holder:Destroy()
		end,
	}
end

return table.freeze(MasteryStage)
