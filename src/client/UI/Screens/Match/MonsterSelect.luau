--!strict
-- Monster select, the hero picker (FINAL_PASS_V1_1 §4, MONSTER-SELECT-final; v2): the real 3D
-- monster stands large on a candle pool (Presentation/HeroPreview over the imported skin and the
-- monster's own clips), its name in the display serif with the epithet and a one-line personality,
-- ONE paper ability card (each monster has exactly one attack: no attack selector), Mastery candles
-- at its feet, and the WHOLE roster at once: a 5 + 5 grid, or one touch-scrolling strip on a short
-- canvas. The roster never pages; controller focus runs through all ten and wraps. Rects come from
-- UX/MonsterSelectView.layout; the cards are Screens/Match/RosterStrip.
--
-- HOVER IS NOT SELECTION. FOCUS IS NOT SELECTION. The state machine is UX/MonsterSelectView, and
-- every input goes through its `dispatch`:
--   mouse       hover previews (the hero swaps; the monster's Select clip plays); a click selects;
--               hovering others afterwards only previews; READY commits the selected monster
--   controller  focus (and LB / RB browsing) previews; A selects; moving focus keeps the
--               selection; READY (or Y) commits
--   touch       a tap selects (there is no hover); a tap on a locked monster previews it; READY
--               commits
-- READY is the confirmation (no "are you sure"): ReadyUp carries the selected monster and the
-- server commits it for this round and saves it as the player's preferred (Locker) monster. The
-- pending selection also goes to the server (RequestLoadout, debounced) so the lock plays it if the
-- timer runs out first; it is never saved. Selecting NEVER readies.
--
-- Locked monsters (the player's roster, PlayerGui.SpkData.Roster through Platform/RosterClient) are
-- visible and previewable, never selectable. A locked Coin monster shows its price (600 Coins); on
-- a Hub, UNLOCK IN SHOP tucks the select away and opens the Shop at that monster; anywhere else it
-- reads "Unlock in the Shop at the Hub". This screen never sells anything.
--
-- READY is physical: the paper READY stamp lands on the button and on the hero, a candle flares
-- under the monster, its Ready clip plays when its profile has one, and the ink darkens for a frame.
--
-- Hub, before the lock: Back (B or the back seal) tucks the select away and the Gate Ticket reads
-- READY to reopen it; the selection is kept for the round. Join in progress (`quick`): select,
-- then JUMP IN commits (B jumps in with the current selection).

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LaunchCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("LaunchCatalog"))
local MonsterCatalog = require(Shared.Catalog:WaitForChild("MonsterCatalog"))
local MapCatalog = require(Shared.Catalog:WaitForChild("MapCatalog"))
local SkinTemplates = require(Shared.Catalog:WaitForChild("SkinTemplates"))
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local UX = Shared:WaitForChild("UX")
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local LockerBookView = require(UX:WaitForChild("LockerBookView"))
local Lettering = require(UX:WaitForChild("Lettering"))
local RosterView = require(UX:WaitForChild("RosterView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))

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
local Motion = require(Ink.Motion)
local HeroPreviewPresenter = require(
	UI.Parent
		:WaitForChild("Presentation")
		:WaitForChild("HeroPreview")
		:WaitForChild("HeroPreviewPresenter")
)
local AudioPlayer = require(UI.Parent.Presentation.Audio.AudioPlayer) -- AUDIO HOOK
local MasterySelectPips = require(script.Parent.MasterySelectPips) -- MASTERY HOOK
local RosterStrip = require(script.Parent.RosterStrip)

local MonsterSelect = {}

export type Options = {
	quick: boolean, -- join in progress: JUMP IN instead of READY
	hub: boolean, -- on a Hub before the lock: Back tucks the select away, the Shop is reachable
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
	locked = Theme.state.warning,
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

-- A cosmetic skin item the monster's body wears right now (its replicated `skn`), with its name.
local function wornSkin(monsterId: string): (string?, string?)
	if bodyMonster() ~= monsterId then
		return nil, nil
	end
	local body = Session.player.Character
	local skn = body and body:GetAttribute("skn")
	if typeof(skn) ~= "string" then
		return nil, nil
	end
	if SkinTemplates.isSkinItem(skn, monsterId) then
		local item = LaunchCatalog.DEFAULT.byId[skn]
		return skn, if item then item.displayName else nil
	end
	return nil, LockerBookView.DEFAULT_NAME -- the monster's own default skin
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
	local shopReachable = o.hub and o.onBack ~= nil and not o.quick
	local locks = RosterView.lockInfos(roster, shopReachable)
	local kept = remembered
	local start = if kept and kept.matchId == matchId
		then kept.monster
		else bodyMonster() or (if typeof(roster) == "table" then roster.equipped else nil)
	local selection = MonsterSelectView.newSelection(RosterView.owned(roster), start)
	local alive = true
	local committing = false
	local sendToken = 0
	local catalog: any = nil -- the Hub's store.catalog answer: owned skins and the equipped look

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
	-- The round's mode and map: the replicated MatchState first (a Match server, every round of a
	-- Custom session), else the Hub's Current Game view.
	local view = Session.data("CurrentGame")
	local modeId = o.folder:GetAttribute("Mode")
	local mapId = o.folder:GetAttribute("Map")
	if typeof(modeId) ~= "string" then
		modeId = if typeof(view) == "table" then view.modeId else nil
	end
	if typeof(mapId) ~= "string" then
		mapId = if typeof(view) == "table" then view.mapId else nil
	end
	local mode = if typeof(modeId) == "string" then ModeCatalog.get(modeId) else nil
	local map = if typeof(mapId) == "string" then MapCatalog.get(mapId) else nil
	local inCapture = modeId == "capture_the_pumpkin"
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

	-- Hero: the live 3D monster on a candle pool.
	local hero = Instance.new("Frame")
	hero.Name = "Hero"
	hero.BackgroundTransparency = 1
	hero.Parent = frame
	local pool = Instance.new("Frame")
	pool.Name = "CandlePool"
	pool.BorderSizePixel = 0
	pool.BackgroundColor3 = Theme.palette.candleDeep
	-- Under the monster's feet (the preview reports where they stand), so it reads as the lit spot
	-- the monster stands in, not a stray bar.
	pool.AnchorPoint = Vector2.new(0.5, 0.5)
	pool.Position = UDim2.fromScale(0.5, 0.88)
	pool.Size = UDim2.fromScale(0.62, 0.08)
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
	local preview = HeroPreviewPresenter.new({
		parent = hero,
		zIndex = 5,
		name = "HeroMonster",
		reduced = Kit.reducedMotion(),
	})
	local masteryPips = MasterySelectPips.mount(hero) -- MASTERY HOOK: candles lit, subtle

	local function placePool()
		pool.Position = UDim2.fromScale(0.5, math.clamp(preview.feet() + 0.01, 0.6, 0.95))
	end
	preview.viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.defer(placePool)
	end)

	-- The monster's words: tag, name, epithet, personality.
	local name = Instance.new("Frame")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Parent = frame
	-- What the hero shows: SELECTED, PREVIEW, READY, or what a locked monster takes.
	local tag = Type.label({
		parent = name,
		text = "",
		role = Theme.type.kicker,
		size = 14,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromScale(1, 0.14),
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
		box = UDim2.fromScale(1, 0.46),
		position = UDim2.fromScale(0, 0.14),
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
	nameArt.Size = UDim2.fromScale(1, 0.46)
	nameArt.Position = UDim2.fromScale(0, 0.14)
	nameArt.Visible = false
	nameArt.Parent = name
	local nameAspect = Instance.new("UIAspectRatioConstraint")
	nameAspect.Parent = nameArt
	local epithet = Type.label({
		parent = name,
		text = "",
		role = Theme.type.title,
		size = 30,
		color = Theme.state.focus,
		box = UDim2.fromScale(1, 0.22),
		position = UDim2.fromScale(0, 0.6),
		scaled = true,
		shadow = true,
		name = "Epithet",
	})
	local personality = Type.label({
		parent = name,
		text = "",
		role = Theme.type.body,
		size = 20,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromScale(1, 0.18),
		position = UDim2.fromScale(0, 0.82),
		scaled = true,
		shadow = true,
		name = "Personality",
	})
	local attackCard, setAttack = Pieces.attackCard(frame, UDim2.fromOffset(560, 104))

	-- The meta row: the skin and ownership of a monster you own, or the price of a locked one and
	-- the way to the Shop.
	local meta = Instance.new("Frame")
	meta.Name = "Meta"
	meta.BackgroundTransparency = 1
	meta.Parent = frame
	local ownedLine = Type.label({
		parent = meta,
		text = "",
		role = Theme.type.body,
		size = 20,
		color = Theme.text.onNight,
		box = UDim2.fromScale(1, 1),
		scaled = true,
		shadow = true,
		name = "OwnedLine",
	})
	local priceLine = Type.label({
		parent = meta,
		text = "",
		role = Theme.type.title,
		size = 28,
		color = Theme.state.warning,
		box = UDim2.fromScale(0.4, 1),
		scaled = true,
		shadow = true,
		name = "PriceLine",
	})
	local hintLine = Type.label({
		parent = meta,
		text = "",
		role = Theme.type.body,
		size = 18,
		color = Theme.text.onNightSecondary,
		box = UDim2.fromScale(0.58, 1),
		position = UDim2.fromScale(0.42, 0),
		wrap = false,
		scaled = true,
		shadow = true,
		name = "ShopHint",
	})
	local shopId: string? = nil -- the locked monster the Shop button opens
	local shop = Controls.button({
		parent = meta,
		text = RosterView.SHOP_TEXT,
		style = "paper",
		small = true,
		size = UDim2.fromScale(0.58, 1),
		position = UDim2.fromScale(0.42, 0),
		name = "UnlockInShop",
		onClick = function()
			local target = shopId
			local goBack = o.onBack
			if not (shopReachable and target and goBack) then
				return
			end
			-- Tuck the select away (the Gate Ticket reads READY to reopen it), then open the Shop
			-- at that monster. The Hub's Books own the Shop; nothing is sold here.
			goBack()
			task.defer(function()
				local ok, Books = pcall(function()
					return require(UI.Screens:WaitForChild("Hub"):WaitForChild("Books"))
				end)
				if ok then
					Books.open("store", target)
				end
			end)
		end,
	})
	shop.holder.Visible = false

	-- The roster.
	local rosterHolder = Instance.new("Frame")
	rosterHolder.Name = "Rail"
	rosterHolder.BackgroundTransparency = 1
	rosterHolder.Parent = frame
	local strip: RosterStrip.Strip? = nil
	local stripKey = ""

	-- READY (or JUMP IN).
	local ready: Controls.Button
	local readyRole: TextLabel

	local onInput: (kind: RosterStrip.Input, id: string) -> ()
	local heroKey: string? = nil
	local compactLayout = false

	local function skinFor(monsterId: string): (string?, string?)
		if catalog ~= nil then
			local item, label = LockerBookView.look(catalog, monsterId)
			return item, label
		end
		return wornSkin(monsterId)
	end

	local function entries(): { MonsterSelectView.RailEntry }
		return MonsterSelectView.rail(selection, locks)
	end

	local function stampFor(entry: MonsterSelectView.RailEntry): RosterStrip.StampSpec?
		if entry.committed then
			return { text = "Ready", tone = "success", icon = "check" }
		elseif entry.selected then
			return { text = "Picked", tone = "candle" }
		end
		return nil
	end

	-- The hero shows the preview, else the selection; the tag says which. The 3D monster changes
	-- only when what it shows changes (a state change keeps it playing).
	local function showHero(fresh: boolean?)
		local monsterId = MonsterSelectView.shown(selection)
		local heroView = monsterId and MonsterSelectView.hero(monsterId)
		-- Nothing previewed or selected (a profile owning no monster yet): no blank cards.
		attackCard.holder.Visible = heroView ~= nil and heroView.attack ~= nil
		meta.Visible = heroView ~= nil
		if not monsterId or not heroView then
			return
		end
		local owned = MonsterSelectView.isOwned(selection, monsterId)
		local lock = locks[monsterId]
		local heroTag = MonsterSelectView.heroTag(selection, if lock then lock.line else nil)
		tag.Text = if heroTag then string.upper(heroTag.text) else ""
		tag.TextColor3 = if heroTag then TAG_COLORS[heroTag.tone] else Theme.text.onNightSecondary

		-- The meta row.
		local skinItem, skinName = skinFor(monsterId)
		local detail = MonsterSelectView.detail(selection, monsterId, lock, skinName)
		ownedLine.Visible = detail.kind == "owned"
		priceLine.Visible = detail.kind == "locked" and detail.priceText ~= nil
		hintLine.Visible = detail.kind == "locked" and not detail.shop
		shop.holder.Visible = detail.kind == "locked" and detail.shop
		if detail.kind == "owned" then
			local captureHint = if inCapture then MonsterSelectView.captureHint(monsterId) else nil
			-- In Capture the meta row says how this monster plays there (UX/CaptureRoles).
			ownedLine.Text = if captureHint
				then "Capture · " .. captureHint
				elseif detail.skinLine then detail.skinLine
					.. "   ·   "
					.. (detail.ownedLine or "")
				else detail.ownedLine or ""
			shopId = nil
		else
			priceLine.Text = detail.priceText or ""
			hintLine.Text = detail.hint or detail.lockLine or ""
			-- Level-locked monsters have no price: their line takes the whole row.
			hintLine.Position = UDim2.fromScale(if detail.priceText then 0.42 else 0, 0)
			hintLine.Size = UDim2.fromScale(if detail.priceText then 0.58 else 1, 1)
			shopId = if detail.shop then monsterId else nil
		end

		local key = string.format("%s|%s|%s", monsterId, skinItem or "", tostring(owned))
		if heroKey ~= key or fresh then
			heroKey = key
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
			personality.Text = heroView.subtitle
			local attack = heroView.attack
			if attack then
				-- A short canvas drops the carrier tag so the card keeps two clean lines.
				local compact = compactLayout
				setAttack(attack.name, attack.short, if compact then nil else attack.carrierTag)
			end
			masteryPips.show(monsterId) -- MASTERY HOOK
			-- The 3D monster: the equipped skin when this place holds it; a hover plays its Select
			-- clip; a locked monster stands back in the dark.
			preview.show(monsterId, {
				skinItem = skinItem,
				locked = not owned,
				select = selection.preview == monsterId,
			})
			placePool()
			Motion.fade(nameText, { TextTransparency = 0 }, Theme.motion.select)
			Motion.fade(nameArt, { ImageTransparency = 0 }, Theme.motion.select)
		end
	end

	local function showCaption()
		readyRole.Text = MonsterSelectView.readyCaption(selection) or ""
	end

	local function refresh()
		if strip then
			strip.update(entries())
		end
		showHero()
		showCaption()
	end

	local choose: (string) -> ()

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

	-- Every roster input is one `dispatch`: hover and focus preview, a click or tap selects.
	function onInput(kind: RosterStrip.Input, id: string)
		local effect = MonsterSelectView.dispatch(selection, kind, id)
		if kind ~= "click" then
			refresh()
			return
		end
		if effect.intent == "pick" then
			choose(id)
			return
		end
		refresh() -- a locked monster shows its price; the same card again changes nothing
	end

	function choose(monsterId: string)
		-- The selection already changed (dispatch); this is the consequence.
		local current = selection.selected
		if typeof(matchId) == "string" and current then
			remembered = { matchId = matchId, monster = current }
		end
		sendSelection()
		AudioPlayer.monster(current, "Select") -- AUDIO HOOK: the monster's own pick sting
		refresh()
		preview.play("select") -- the pick answers with its Select clip, when the monster has one
		local current2 = strip and strip.hit(monsterId)
		if current2 then
			Focus.start(current2) -- the controller keeps its place
		end
	end

	-- READY (or JUMP IN): commits the selected monster, never the preview. The press: the button
	-- holds compressed while the server answers; on its yes the state locks (the button stays,
	-- focusable, a press only nudges it), the READY stamp lands on it in ink and on the hero, a
	-- candle flares, the monster plays its Ready clip and the Ready cue plays. On a no it springs
	-- back and says why.
	local function onReady()
		if committing or selection.readied then
			return
		end
		committing = true
		Motion.pressIn(ready.holder)
		local effect = MonsterSelectView.dispatch(selection, "ready")
		local monsterId = effect.monster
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
		AudioPlayer.play("Sting_Ready") -- the READY music sting (silent until its stem is uploaded)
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
		-- The hero answers too: the stamp inked beside the monster, the candle under it flaring,
		-- and its own Ready clip (a monster without one keeps its idle).
		refresh()
		Pieces.stamp({
			parent = hero,
			text = "Ready",
			tone = "success",
			size = 40,
			icon = "check",
			position = UDim2.fromScale(0.5, 0.1),
			anchor = Vector2.new(0.5, 0.5),
			tilt = -5,
			name = "HeroReady",
			lettering = true,
		}).ZIndex =
			8
		Motion.candleFlare(pool)
		preview.play("ready")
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

	local focused = false
	Kit.layout(root, frame, function(canvas)
		local l = MonsterSelectView.layout(canvas, #playable)
		compactLayout = l.compact
		-- A canvas that resolves late (a phone) re-runs this while the roster and the ability card
		-- are still unfolding: end their entrance first, or it carries them back to the old rects.
		Motion.settle(rosterHolder)
		Motion.settle(attackCard.holder)
		if back then
			Kit.place(back, l.back)
		end
		Kit.place(header, l.title)
		header.Visible = l.title.w > 0
		timer.holder.Position = UDim2.fromOffset(l.timer.x, l.timer.y)
		timer.holder.Size = UDim2.fromOffset(l.timer.w, l.timer.h)
		Kit.place(hero, l.hero)
		Kit.place(name, l.info)
		personality.Visible = l.info.h >= 110
		attackCard.holder.Position = UDim2.fromOffset(l.ability.x, l.ability.y)
		attackCard.holder.Size = UDim2.fromOffset(l.ability.w, l.ability.h)
		Kit.place(meta, l.meta)
		Kit.place(rosterHolder, l.rosterBox)
		local geometry = l.roster
		local key = string.format(
			"%s|%d|%d|%.1f|%.1f|%d",
			geometry.mode,
			geometry.columns,
			geometry.rows,
			geometry.cardW,
			geometry.cardH,
			if geometry.scroll then 1 else 0
		)
		local size = Vector2.new(l.rosterBox.w, l.rosterBox.h)
		if not strip then
			strip = RosterStrip.mount({
				parent = rosterHolder,
				name = "Roster",
				entries = entries(),
				layout = geometry,
				size = size,
				onInput = onInput,
				stamp = stampFor,
			})
			stripKey = key
		elseif key ~= stripKey then
			stripKey = key
			strip.relayout(geometry, size)
		end
		local mounted = strip :: RosterStrip.Strip
		ready.holder.Position = UDim2.fromOffset(l.ready.x, l.ready.y)
		ready.holder.Size = UDim2.fromOffset(l.ready.w, l.ready.h)
		readyRole.Position = UDim2.fromOffset(l.caption.x, l.caption.y)
		readyRole.Size = UDim2.fromOffset(l.caption.w, 20)
		-- Controller: the contract's initial focus and group links, then the roster's own row links
		-- (left and right run through all ten and wrap; up and down hand over to Back and READY).
		local contract = if o.quick then "JIP-01" elseif o.hub then "LS-01-HUB" else "LS-01"
		local initial = Focus.apply(contract, {
			back = backButton,
			rail = mounted.container,
			ready = ready.button,
			jumpIn = ready.button,
		})
		mounted.link(backButton, ready.button)
		if initial and not focused then
			focused = true
			Focus.start(initial)
		end
		placePool()
	end)

	refresh()
	-- The roster and the ability card unfold onto the table (Reduced Motion: they are simply there).
	Motion.panelIn(rosterHolder, "monsterSelect")
	if attackCard.holder.Visible then -- hidden while nothing is shown (showHero)
		Motion.panelIn(attackCard.holder, "monsterSelect")
	end

	-- LB / RB browse the roster: the preview (and the controller's focus) moves, never the selection.
	local function browse(delta: number)
		local nextId = MonsterSelectView.step(MonsterSelectView.shown(selection), delta)
		if not nextId or not strip then
			return
		end
		local hit = strip.reveal(nextId)
		if hit then
			Focus.start(hit) -- focus gained → preview
		end
		onInput("focus", nextId)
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

	-- The Hub's wardrobe: which skin each owned monster wears (the existing store.catalog intent,
	-- Hub only). Without it the hero wears the monster's default skin and no skin line is shown.
	if shopReachable then
		task.spawn(function()
			local result = Session.request("store.catalog", {})
			if alive and result.ok and typeof(result.data) == "table" then
				catalog = result.data
				heroKey = nil
				refresh()
			end
		end)
	end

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
				locks = RosterView.lockInfos(latest, shopReachable)
				MonsterSelectView.setOwned(selection, RosterView.owned(latest))
				heroKey = nil
				refresh()
			end
			task.wait(0.25)
		end
	end)

	local function destroy()
		alive = false
		ContextActionService:UnbindAction(SHORTCUTS)
		Kit.closeModal("select")
		preview.destroy()
		-- The roster folds away and the scrim lifts, then the select is gone.
		Motion.dismiss(frame, rosterHolder, "monsterSelect", scrim)
	end
	return { frame = frame, destroy = destroy, enableChoice = nil }
end

return MonsterSelect
