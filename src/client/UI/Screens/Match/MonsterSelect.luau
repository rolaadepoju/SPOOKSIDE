--!strict
-- Monster select (FINAL_PASS_V1_1 §4, MONSTER-SELECT-final): the hero monster dominates (a live
-- 3D portrait), its name in the display serif with the epithet, ONE paper attack card (each
-- monster has exactly one attack: no attack selector), a rail of doorway cards that pages beyond
-- its room, and a big READY. Picking a card asks the server (RequestLoadout); the PICKED stamp
-- follows the monster the server applied to the body, so what the rail shows is always the
-- server's pick. READY asks the server (ReadyUp). Rects come from UX/UiLayout.
--
-- Hub, before the lock: Back (B or the back seal) tucks the select away; the Gate Ticket reads
-- READY to reopen it. Join in progress (`quick`): pick, then JUMP IN.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local MapCatalog = require(Shared.Catalog:WaitForChild("MapCatalog"))
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local UX = Shared:WaitForChild("UX")
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Glyphs = require(Ink.Glyphs)
local Motion = require(Ink.Motion)
local MasterySelectPips = require(script.Parent.MasterySelectPips) -- MASTERY HOOK

local MonsterSelect = {}

export type Options = {
	quick: boolean, -- join in progress: JUMP IN instead of READY
	hub: boolean, -- on a Hub before the lock: Back tucks the select away
	folder: Folder,
	onBack: (() -> ())?,
	onDone: (() -> ())?, -- quick: the player jumped in
}

export type Mounted = { frame: Frame, destroy: () -> (), enableChoice: (() -> ())? }

local SHORTCUTS = "SpooksideSelectShortcuts"

local function bodyMonster(): string?
	local body = Session.player.Character
	local monster = body and body:GetAttribute("mon")
	return if typeof(monster) == "string" then monster else nil
end

function MonsterSelect.mount(root: Frame, o: Options): Mounted
	local frame = Instance.new("Frame")
	frame.Name = if o.quick then "QuickSelect" else "MonsterSelect"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	local playable = MonsterCatalog.playable()
	local shown: string = bodyMonster() or (playable[1] and playable[1].id) or ""
	local readied = false
	local page = 1
	local alive = true

	Kit.backdrop(frame, Theme.alpha.scrimMenu)
	local flash = Instance.new("Frame")
	flash.Name = "InkDarken"
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.Visible = false
	flash.ZIndex = 20
	flash.Parent = frame

	-- Header: back seal (Hub), kicker + title; the server's timer and Ready count centred.
	local header = Instance.new("Frame")
	header.Name = "Title"
	header.BackgroundTransparency = 1
	header.Parent = frame
	local view = Session.data("CurrentGame")
	local mode = typeof(view) == "table" and view.modeId and ModeCatalog.get(view.modeId)
	local map = typeof(view) == "table" and view.mapId and MapCatalog.get(view.mapId)
	Type.label({
		parent = header,
		text = string.format(
			"%s%s",
			if mode then mode.displayName else "Keep the Pumpkin",
			if map then " · " .. map.displayName else ""
		),
		role = Theme.type.kicker,
		size = 13,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromScale(1, 0.42),
		scaled = true,
		shadow = true,
	})
	Type.label({
		parent = header,
		text = if o.quick then "Jump in" else "Choose your monster",
		role = Theme.type.screen,
		size = 22,
		color = Theme.text.onNight,
		box = UDim2.fromScale(1, 0.58),
		position = UDim2.fromScale(0, 0.42),
		scaled = true,
		shadow = true,
	})
	local back: Frame? = nil
	local backButton: TextButton? = nil
	if o.hub and o.onBack then
		local seal, hit = Controls.seal({
			parent = frame,
			icon = "back",
			size = 52,
			name = "Back",
			onClick = o.onBack,
		})
		back, backButton = seal, hit
	end
	local timer = Pieces.plaque(frame, UDim2.fromOffset(300, 60), nil, nil, "Timer")
	local timerText = Type.label({
		parent = timer.content,
		text = "",
		role = Theme.type.timer,
		size = 34,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 1),
		scaled = true,
		name = "Clock",
	})

	-- Hero: the live portrait on a candle pool.
	local hero = Instance.new("Frame")
	hero.Name = "Hero"
	hero.BackgroundTransparency = 1
	hero.Parent = frame
	local pool = Instance.new("Frame")
	pool.Name = "CandlePool"
	pool.BorderSizePixel = 0
	pool.BackgroundColor3 = Theme.palette.candleDeep
	-- Under the model's feet (the portrait frames the body down to ~0.9 of its height), so it
	-- reads as the lit spot the monster stands in, not a stray bar.
	pool.AnchorPoint = Vector2.new(0.5, 0.5)
	pool.Position = UDim2.fromScale(0.5, 0.86)
	pool.Size = UDim2.fromScale(0.6, 0.08)
	pool:SetAttribute("TempArt", "heroStage")
	local poolRound = Instance.new("UICorner")
	poolRound.CornerRadius = UDim.new(1, 0)
	poolRound.Parent = pool
	-- The light falls off to nothing at both ends, so it reads as a lit spot on the ground rather
	-- than a flat pill (Studio review).
	local falloff = Instance.new("UIGradient")
	falloff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	falloff.Parent = pool
	pool.Parent = hero
	local masteryPips = MasterySelectPips.mount(hero) -- MASTERY HOOK: candles lit, subtle
	local portrait: ViewportFrame? = nil

	local name = Instance.new("Frame")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Parent = frame
	local nameText = Type.label({
		parent = name,
		text = "",
		role = Theme.type.display,
		size = 112,
		color = Theme.text.onNight,
		box = UDim2.fromScale(1, 0.72),
		scaled = true,
		shadow = true,
	})
	local epithet = Type.label({
		parent = name,
		text = "",
		role = Theme.type.title,
		size = 32,
		color = Theme.state.focus,
		box = UDim2.fromScale(1, 0.28),
		position = UDim2.fromScale(0, 0.72),
		scaled = true,
		shadow = true,
	})
	local attackCard, setAttack = Pieces.attackCard(frame, UDim2.fromOffset(560, 104))

	-- Rail.
	local rail = Instance.new("Frame")
	rail.Name = "Rail"
	rail.BackgroundTransparency = 1
	rail.Parent = frame
	local dots = Type.label({
		parent = frame,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(200, 20),
		name = "PageDots",
		shadow = true,
	})
	local cards: { [string]: { holder: Frame, hit: TextButton } } = {}

	-- READY (or JUMP IN).
	local ready: Controls.Button
	local readyStamp: Frame? = nil

	local function showHero(monsterId: string)
		shown = monsterId
		local heroView = MonsterSelectView.hero(monsterId)
		if not heroView then
			return
		end
		Type.set(nameText, Theme.type.display, heroView.name)
		epithet.Text = heroView.epithet
		local attack = heroView.attack
		if attack then
			setAttack(attack.name, attack.line, attack.carrierTag)
		end
		masteryPips.show(monsterId) -- MASTERY HOOK
		if portrait then
			portrait:Destroy()
		end
		portrait = Pieces.portrait(hero, monsterId, UDim2.fromScale(1, 0.96), 25)
		Motion.fade(nameText, { TextTransparency = 0 }, Theme.motion.select)
	end

	local layoutCanvas: UiLayout.Canvas? = nil
	local pick: (string) -> ()

	-- The rail's cards for the current page, marking the server-applied pick.
	local function drawRail()
		for _, child in rail:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		table.clear(cards)
		local canvas = layoutCanvas
		if not canvas then
			return
		end
		local select = UiLayout.monsterSelect(canvas, #playable)
		local entries = MonsterSelectView.rail(shown, bodyMonster(), select.perPage)
		local pages = MonsterSelectView.pages(#entries, select.perPage)
		page = math.clamp(page, 1, pages)
		-- Page dots beyond one page; controller players also see the rail's LB / RB.
		local pad = Glyphs.mode() == "gamepad"
		dots.Visible = pages > 1 or pad
		dots.Text = (if pad then "LB · RB  Monster" else "")
			.. (
				if pages > 1
					then (if pad then "   ·   " else "") .. string.format("%d / %d", page, pages)
					else ""
			)
		local slot = 0
		for _, entry in entries do
			if entry.page ~= page then
				continue
			end
			slot += 1
			local rect = select.rail[slot]
			if not rect then
				break
			end
			local card = Pieces.doorway({
				parent = rail,
				monsterId = entry.id,
				name = entry.name,
				size = UDim2.fromOffset(rect.w, rect.h),
				position = UDim2.fromOffset(rect.x - select.rail[1].x, 0),
				tilt = if entry.selected then 0 else ({ -1.2, 0.8, -0.6, 1 })[slot] or 0,
			})
			if entry.selected then
				card.setEdge(Theme.state.selected, 3)
			end
			if entry.picked then
				Pieces.stamp({
					parent = card.holder,
					text = "Picked",
					tone = "success",
					size = math.max(12, math.floor(rect.w * 0.12)),
					icon = "check",
					position = UDim2.fromOffset(8, 4),
				}).ZIndex =
					9 -- over the doorway's face and window
			end
			local hit = Instance.new("TextButton")
			hit.Name = "Pick"
			hit.Text = ""
			hit.BackgroundTransparency = 1
			hit.Size = UDim2.fromScale(1, 1)
			hit.ZIndex = 8
			hit.Parent = card.holder
			Focus.prepare(hit)
			hit.SelectionGained:Connect(function()
				if shown ~= entry.id then
					showHero(entry.id)
				end
			end)
			hit.MouseEnter:Connect(function()
				if shown ~= entry.id then
					showHero(entry.id)
				end
			end)
			hit.Activated:Connect(function()
				pick(entry.id)
			end)
			cards[entry.id] = { holder = card.holder, hit = hit }
		end
	end

	function pick(monsterId: string)
		local def = MonsterCatalog.get(monsterId)
		if not def or readied then
			return
		end
		showHero(def.id)
		local ok = Session.invoke("RequestLoadout", {
			monster = def.id,
			attack = def.starterAttack or "",
			skin = def.defaultSkin or "",
		})
		if not ok then
			Pieces.toast(frame, "warning", "Couldn't pick that one", "Try again.")
		end
		-- The PICKED stamp follows the body's monster when the server applies it (see below).
	end

	local function onReady()
		if o.quick then
			if o.onDone then
				o.onDone()
			end
			return
		end
		if readied then
			return
		end
		local ok, reason = Session.invoke("ReadyUp")
		if ok then
			readied = true
			ready.holder.Visible = false
			Motion.inkDarken(flash) -- the one ink-darken frame (none with Reduced Flash)
			readyStamp = Pieces.stamp({
				parent = frame,
				text = "Ready!",
				tone = "paper",
				size = 40,
				icon = "check",
				position = ready.holder.Position,
				anchor = Vector2.zero,
				tilt = -4,
			})
		else
			Pieces.toast(frame, "warning", SliceViews.errorText(reason))
		end
	end
	ready = Controls.button({
		parent = frame,
		text = if o.quick then "Jump in" else "Ready",
		style = "candle",
		glyph = "ready",
		display = true,
		name = "Ready",
		onClick = onReady,
	})
	local readyRole = Type.label({
		parent = frame,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Right,
		box = UDim2.fromOffset(300, 20),
		name = "ReadyCount",
		shadow = true,
	})

	Kit.layout(root, frame, function(canvas)
		layoutCanvas = canvas
		local select = UiLayout.monsterSelect(canvas, #playable)
		if back then
			Kit.place(back, select.back)
		end
		Kit.place(header, select.title)
		header.Visible = select.title.w > 0
		timer.holder.Position = UDim2.fromOffset(select.timer.x, select.timer.y)
		timer.holder.Size = UDim2.fromOffset(select.timer.w, select.timer.h)
		Kit.place(hero, select.hero)
		Kit.place(name, select.name)
		attackCard.holder.Position = UDim2.fromOffset(select.attack.x, select.attack.y)
		attackCard.holder.Size = UDim2.fromOffset(select.attack.w, select.attack.h)
		local first, last = select.rail[1], select.rail[#select.rail]
		rail.Position = UDim2.fromOffset(first.x, first.y)
		rail.Size = UDim2.fromOffset(last.x + last.w - first.x, first.h)
		dots.Position = UDim2.fromOffset(first.x, first.y + first.h + 2)
		dots.Size = UDim2.fromOffset(last.x + last.w - first.x, 20)
		ready.holder.Position = UDim2.fromOffset(select.ready.x, select.ready.y)
		ready.holder.Size = UDim2.fromOffset(select.ready.w, select.ready.h)
		if readyStamp then
			readyStamp.Position = ready.holder.Position
		end
		readyRole.Position = UDim2.fromOffset(select.ready.x, select.ready.y + select.ready.h + 2)
		readyRole.Size = UDim2.fromOffset(select.ready.w, 20)
		drawRail()
		local contract = if o.quick then "JIP-01" elseif o.hub then "LS-01-HUB" else "LS-01"
		local start = Focus.apply(
			contract,
			{ back = backButton, rail = rail, ready = ready.button, jumpIn = ready.button }
		)
		if start then
			Focus.start(start)
		end
	end)

	showHero(shown)

	-- A blocking menu: gameplay input waits. B tucks the select away on a Hub (before the lock),
	-- jumps in on the quick select, does nothing on a timed match select.
	Kit.openModal("select", if o.quick then o.onDone elseif o.hub then o.onBack else nil, frame)
	ContextActionService:BindActionAtPriority(
		SHORTCUTS,
		function(_, state: Enum.UserInputState, input: InputObject)
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			if input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.ButtonR1 then
				local next = MonsterSelectView.step(
					shown,
					if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1
				)
				if next then
					pick(next)
				end
			elseif input.KeyCode == Enum.KeyCode.ButtonY then
				task.spawn(onReady)
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.ButtonL1,
		Enum.KeyCode.ButtonR1,
		Enum.KeyCode.ButtonY
	)

	-- The server's facts: timer, Ready count, the body's applied monster (PICKED), ready state.
	local lastPicked = bodyMonster()
	task.spawn(function()
		while alive do
			local endsAt = o.folder:GetAttribute("PhaseEndsAt")
			local left = if typeof(endsAt) == "number" then endsAt - Session.serverNow() else 0
			local count = MonsterSelectView.readyLine(
				o.folder:GetAttribute("Ready"),
				o.folder:GetAttribute("Present")
			)
			timerText.Text = if o.quick
				then "Pick, then jump in"
				else SliceViews.clock(left) .. (if count then "   " .. count else "")
			readyRole.Text = if readied then "Waiting for the others" else ""
			local picked = bodyMonster()
			if picked ~= lastPicked then
				lastPicked = picked
				if picked then
					showHero(picked)
				end
				drawRail()
			end
			task.wait(0.25)
		end
	end)

	local function destroy()
		alive = false
		ContextActionService:UnbindAction(SHORTCUTS)
		Kit.closeModal("select")
		frame:Destroy()
	end
	return { frame = frame, destroy = destroy, enableChoice = nil }
end

return MonsterSelect
