--!strict
-- Monster select (FINAL_PASS_V1_1 §4, MONSTER-SELECT-final): the hero monster dominates (a live
-- 3D portrait), its name in the display serif with the epithet, ONE paper attack card (each
-- monster has exactly one attack: no attack selector), a rail of doorway cards that pages beyond
-- its room, and a big READY. Rects come from UX/UiLayout.
--
-- HOVER IS NOT SELECTION. FOCUS IS NOT SELECTION. The state machine is UX/MonsterSelectView:
--   mouse       hover previews (the hero only); a click selects; hovering others afterwards only
--               previews; READY commits the selected monster
--   controller  focus (and LB / RB browsing) previews; A selects; moving focus keeps the
--               selection; READY (or Y) commits
--   touch       a tap selects (there is no hover); READY commits
-- READY is the confirmation (no "are you sure"): ReadyUp carries the selected monster and the
-- server commits it for this round and saves it as the player's preferred (Locker) monster. The
-- pending selection also goes to the server (RequestLoadout, debounced) so the lock plays it if the
-- timer runs out first; it is never saved. Locked monsters (the player's roster, PlayerGui.SpkData.
-- Roster through Platform/RosterClient) show when they unlock and can be previewed, never selected.
--
-- Hub, before the lock: Back (B or the back seal) tucks the select away and the Gate Ticket reads
-- READY to reopen it; the selection is kept for the round. Join in progress (`quick`): select,
-- then JUMP IN commits (B jumps in with the current selection).

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local MapCatalog = require(Shared.Catalog:WaitForChild("MapCatalog"))
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local UX = Shared:WaitForChild("UX")
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local Lettering = require(UX:WaitForChild("Lettering"))
local RosterView = require(UX:WaitForChild("RosterView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local RosterClient = require(UI.Parent:WaitForChild("Platform"):WaitForChild("RosterClient"))
local Ink = UI:WaitForChild("Ink")
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Feel = require(Ink.Feel)
local Glyphs = require(Ink.Glyphs)
local Motion = require(Ink.Motion)
local AudioPlayer = require(UI.Parent.Presentation.Audio.AudioPlayer) -- AUDIO HOOK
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
local SEND_DELAY = 0.35 -- seconds a selection must settle before it is sent (rate limit friendly)

-- The selection survives tucking the select away and reopening it within the same round.
local remembered: { matchId: string, monster: string }? = nil

local function bodyMonster(): string?
	local body = Session.player.Character
	local monster = body and body:GetAttribute("mon")
	return if typeof(monster) == "string" then monster else nil
end

local function loadoutFor(monsterId: string?): { [string]: string }?
	local def = monsterId and MonsterCatalog.get(monsterId)
	if not def then
		return nil
	end
	return { monster = def.id, attack = def.starterAttack or "", skin = def.defaultSkin or "" }
end

local TAG_COLORS: { [string]: Color3 } = {
	selected = Theme.state.selected,
	ready = Theme.state.success,
	preview = Theme.text.onNightSecondary,
	locked = Theme.text.onNightMuted,
}

-- The words for a refused pick or READY (server reasons are never shown raw).
local function refusalText(reason: string?): string
	if reason == "monsterNotOwned" then
		return "That monster is still locked."
	elseif reason == "locked" then
		return "Too late to change: the game is starting."
	end
	return SliceViews.errorText(reason)
end

function MonsterSelect.mount(root: Frame, o: Options): Mounted
	local frame = Instance.new("Frame")
	frame.Name = if o.quick then "QuickSelect" else "MonsterSelect"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	local playable = MonsterCatalog.playable()
	local matchId = o.folder:GetAttribute("MatchId")
	local roster = RosterClient.view()
	local lines = RosterView.lines(roster)
	local kept = remembered
	local start = if kept and kept.matchId == matchId
		then kept.monster
		else bodyMonster() or (if typeof(roster) == "table" then roster.equipped else nil)
	local selection = MonsterSelectView.newSelection(RosterView.owned(roster), start)
	local page = 1
	local alive = true
	local committing = false
	local sendToken = 0

	local scrim = Kit.backdrop(frame, Theme.alpha.scrimMenu)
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
	local portraitFor: string? = nil

	local name = Instance.new("Frame")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Parent = frame
	-- What the hero shows: SELECTED, PREVIEW, READY, or when a locked monster unlocks.
	local tag = Type.label({
		parent = name,
		text = "",
		role = Theme.type.kicker,
		size = 14,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromScale(1, 0.16),
		scaled = true,
		shadow = true,
		name = "HeroTag",
	})
	local nameText = Type.label({
		parent = name,
		text = "",
		role = Theme.type.display,
		size = 112,
		color = Theme.text.onNight,
		box = UDim2.fromScale(1, 0.6),
		position = UDim2.fromScale(0, 0.16),
		scaled = true,
		shadow = true,
	})
	-- The name in SPOOKSIDE lettering when its image is uploaded (Shared/UX/Lettering), held to the
	-- word's aspect and left-aligned like the text; the label above stays as the fallback.
	local nameArt = Instance.new("ImageLabel")
	nameArt.Name = "NameLettering"
	nameArt.BackgroundTransparency = 1
	nameArt.ScaleType = Enum.ScaleType.Fit
	nameArt.ImageColor3 = Theme.text.onNight
	nameArt.Size = UDim2.fromScale(1, 0.6)
	nameArt.Position = UDim2.fromScale(0, 0.16)
	nameArt.Visible = false
	nameArt.Parent = name
	local nameAspect = Instance.new("UIAspectRatioConstraint")
	nameAspect.Parent = nameArt
	local epithet = Type.label({
		parent = name,
		text = "",
		role = Theme.type.title,
		size = 32,
		color = Theme.state.focus,
		box = UDim2.fromScale(1, 0.24),
		position = UDim2.fromScale(0, 0.76),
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
	local readyRole: TextLabel

	-- The hero shows the preview, else the selection; the tag says which.
	local function showHero()
		local monsterId = MonsterSelectView.shown(selection)
		local heroView = monsterId and MonsterSelectView.hero(monsterId)
		-- Nothing previewed or selected (a profile owning no monster yet): no blank attack card.
		attackCard.holder.Visible = heroView ~= nil and heroView.attack ~= nil
		if not monsterId or not heroView then
			return
		end
		local heroTag = MonsterSelectView.heroTag(selection, lines[monsterId])
		tag.Text = if heroTag then string.upper(heroTag.text) else ""
		tag.TextColor3 = if heroTag then TAG_COLORS[heroTag.tone] else Theme.text.onNightSecondary
		if portraitFor == monsterId then
			return
		end
		portraitFor = monsterId
		Type.set(nameText, Theme.type.display, heroView.name)
		local lettering = Lettering.forMonster(monsterId)
		local letteringImage = lettering and Lettering.image(lettering.name)
		if lettering and letteringImage then
			nameArt.Image = letteringImage
			nameAspect.AspectRatio = lettering.w / lettering.h
		end
		nameArt.Visible = letteringImage ~= nil
		nameText.Visible = letteringImage == nil
		epithet.Text = heroView.epithet
		local attack = heroView.attack
		if attack then
			setAttack(attack.name, attack.line, attack.carrierTag)
		end
		masteryPips.show(monsterId) -- MASTERY HOOK
		if portrait then
			portrait:Destroy()
		end
		local fresh = Pieces.portrait(hero, monsterId, UDim2.fromScale(1, 0.96), 25)
		-- A locked monster stands back in the dark: previewable, not yet yours.
		fresh.ImageTransparency = if MonsterSelectView.isOwned(selection, monsterId)
			then 0
			else 0.45
		portrait = fresh
		Motion.fade(nameText, { TextTransparency = 0 }, Theme.motion.select)
		Motion.fade(nameArt, { ImageTransparency = 0 }, Theme.motion.select)
	end

	local function showCaption()
		readyRole.Text = MonsterSelectView.readyCaption(selection) or ""
	end

	local layoutCanvas: UiLayout.Canvas? = nil
	local choose: (string) -> ()

	-- The rail's cards for the current page: SELECTED (the pending pick), READY (committed) and
	-- locked cards with the level they unlock at.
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
		local entries = MonsterSelectView.rail(selection, select.perPage, lines)
		local pages = MonsterSelectView.pages(#entries, select.perPage)
		page = math.clamp(page, 1, pages)
		-- Page dots beyond one page; controller players also see the rail's LB / RB.
		local pad = Glyphs.mode() == "gamepad"
		dots.Visible = pages > 1 or pad
		dots.Text = (if pad then "LB · RB  Browse" else "")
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
			if not entry.owned then
				Pieces.lockVeil(card.holder, entry.lockLine or RosterView.LOCKED, rect.w)
			elseif entry.committed or entry.selected then
				Pieces.stamp({
					parent = card.holder,
					text = if entry.committed then "Ready" else "Picked",
					tone = if entry.committed then "success" else "candle",
					size = math.max(12, math.floor(rect.w * 0.11)),
					icon = if entry.committed then "check" else nil,
					position = UDim2.fromOffset(8, 4),
					lettering = true,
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
			Feel.wire({ hit = hit, holder = card.holder, shape = card, straighten = true })
			local id = entry.id
			-- Preview only: hover and controller focus never select.
			hit.MouseEnter:Connect(function()
				MonsterSelectView.preview(selection, id)
				showHero()
			end)
			hit.MouseLeave:Connect(function()
				MonsterSelectView.endPreview(selection, id)
				showHero()
			end)
			hit.SelectionGained:Connect(function()
				MonsterSelectView.preview(selection, id)
				showHero()
			end)
			hit.SelectionLost:Connect(function()
				MonsterSelectView.endPreview(selection, id)
				showHero()
			end)
			-- Selection: a click, A or a tap.
			hit.Activated:Connect(function()
				choose(id)
			end)
			cards[id] = { holder = card.holder, hit = hit }
		end
	end

	-- The pending selection goes to the server once it settles (never on hover or focus), so the
	-- lock plays it if the timer runs out before READY. A join-in-progress pick waits for JUMP IN.
	local function sendSelection()
		if o.quick then
			return
		end
		sendToken += 1
		local token = sendToken
		task.delay(SEND_DELAY, function()
			if token ~= sendToken or not alive or selection.readied then
				return
			end
			local payload = loadoutFor(selection.selected)
			if payload then
				local ok, reason = Session.invoke("RequestLoadout", payload)
				if not ok and alive and reason ~= "rateLimited" then
					Pieces.toast(frame, "warning", "Couldn't pick that one", refusalText(reason))
				end
			end
		end)
	end

	function choose(monsterId: string)
		local changed, why = MonsterSelectView.select(selection, monsterId)
		if why == "locked" then
			Pieces.toast(frame, "warning", lines[monsterId] or RosterView.LOCKED)
			return
		elseif why == "readied" then
			return
		end
		if changed then
			local current = selection.selected
			if typeof(matchId) == "string" and current then
				remembered = { matchId = matchId, monster = current }
			end
			drawRail()
			sendSelection()
			AudioPlayer.monster(current, "Select") -- AUDIO HOOK: the monster's own pick sting
			local card = current and cards[current]
			if card then
				Focus.start(card.hit) -- the redrawn card keeps the controller's focus
			end
		end
		showHero()
		showCaption()
	end

	-- READY (or JUMP IN): commits the selected monster, never the preview. The press: the button
	-- holds compressed while the server answers; on its yes the state locks (the button stays,
	-- focusable, a press only nudges it), the READY stamp lands on it in ink, a candle glow
	-- confirms it and the Ready cue plays. On a no it springs back and says why.
	local function onReady()
		if committing or selection.readied then
			return
		end
		committing = true
		Motion.pressIn(ready.holder)
		local monsterId = MonsterSelectView.ready(selection)
		local payload = loadoutFor(monsterId)
		if o.quick then
			local ok, reason = Session.invoke("RequestLoadout", payload)
			committing = false
			Motion.pressOut(ready.holder)
			if ok or payload == nil then
				if o.onDone then
					o.onDone()
				end
			else
				Pieces.toast(
					frame,
					"warning",
					"Couldn't jump in with that one",
					refusalText(reason)
				)
			end
			return
		end
		local ok, reason = Session.invoke("ReadyUp", payload)
		committing = false
		Motion.pressOut(ready.holder)
		if not ok then
			Pieces.toast(frame, "warning", refusalText(reason))
			return
		end
		MonsterSelectView.confirm(selection, monsterId)
		sendToken += 1 -- nothing pending is sent after READY
		ready.lock()
		Motion.inkDarken(flash) -- the one ink-darken frame (none with Reduced Flash)
		-- AUDIO HOOK: the server accepted READY (silent until approved). UI_Ready masks the stamp's
		-- own UI_Stamp, so the lock is one sound.
		AudioPlayer.play("UI_Ready")
		Motion.candleConfirm(ready.holder)
		Pieces.stamp({
			parent = ready.holder,
			text = "Ready",
			tone = "success",
			size = math.clamp(math.floor(ready.holder.AbsoluteSize.Y * 0.42), 24, 40),
			icon = "check",
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
			tilt = -4,
			name = "ReadyStamp",
			lettering = true,
		}).ZIndex =
			9 -- over the face; a Frame, so presses still reach the button
		drawRail()
		showHero()
		showCaption()
	end
	ready = Controls.button({
		parent = frame,
		text = if o.quick then "Jump in" else "Ready",
		style = "candle",
		glyph = "ready",
		display = true,
		lettering = true, -- READY / JUMP IN in SPOOKSIDE lettering once uploaded
		name = "Ready",
		onClick = function()
			task.spawn(onReady)
		end,
	})
	readyRole = Type.label({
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
		readyRole.Position = UDim2.fromOffset(select.ready.x, select.ready.y + select.ready.h + 2)
		readyRole.Size = UDim2.fromOffset(select.ready.w, 20)
		drawRail()
		local contract = if o.quick then "JIP-01" elseif o.hub then "LS-01-HUB" else "LS-01"
		local initial = Focus.apply(
			contract,
			{ back = backButton, rail = rail, ready = ready.button, jumpIn = ready.button }
		)
		if initial then
			Focus.start(initial)
		end
	end)

	showHero()
	showCaption()
	-- The rail and the attack card unfold onto the table (Reduced Motion: they are simply there).
	Motion.panelIn(rail, "monsterSelect")
	if attackCard.holder.Visible then -- hidden while nothing is shown (showHero)
		Motion.panelIn(attackCard.holder, "monsterSelect")
	end

	-- LB / RB browse the rail: the preview (and the controller's focus) moves, never the selection.
	local function browse(delta: number)
		local nextId = MonsterSelectView.step(MonsterSelectView.shown(selection), delta)
		if not nextId then
			return
		end
		local canvas = layoutCanvas
		if canvas then
			local select = UiLayout.monsterSelect(canvas, #playable)
			for _, entry in MonsterSelectView.rail(selection, select.perPage, lines) do
				if entry.id == nextId and entry.page ~= page then
					page = entry.page
					drawRail()
				end
			end
		end
		local card = cards[nextId]
		if card then
			Focus.start(card.hit) -- focus gained → preview
		end
		MonsterSelectView.preview(selection, nextId)
		showHero()
	end

	-- A blocking menu: gameplay input waits. B tucks the select away on a Hub (before the lock),
	-- jumps in with the current selection on the quick select, does nothing on a timed match select.
	Kit.openModal(
		"select",
		if o.quick
			then function()
				task.spawn(onReady)
			end
			elseif o.hub then o.onBack
			else nil,
		frame
	)
	ContextActionService:BindActionAtPriority(
		SHORTCUTS,
		function(_, state: Enum.UserInputState, input: InputObject)
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			if input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.ButtonR1 then
				browse(if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1)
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

	-- The server's facts: timer, Ready count, and the player's roster (a monster unlocked while
	-- the select is open shows at once; nothing here changes the selection on its own).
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
			local latest = RosterClient.view()
			if latest ~= roster then
				roster = latest
				lines = RosterView.lines(latest)
				MonsterSelectView.setOwned(selection, RosterView.owned(latest))
				portraitFor = nil
				drawRail()
				showHero()
				showCaption()
			end
			task.wait(0.25)
		end
	end)

	local function destroy()
		alive = false
		ContextActionService:UnbindAction(SHORTCUTS)
		Kit.closeModal("select")
		-- The rail folds away and the scrim lifts, then the select is gone.
		Motion.dismiss(frame, rail, "monsterSelect", scrim)
	end
	return { frame = frame, destroy = destroy, enableChoice = nil }
end

return MonsterSelect
