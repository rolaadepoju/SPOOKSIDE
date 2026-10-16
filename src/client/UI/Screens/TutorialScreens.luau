--!strict
-- The First Knock's screens on a Tutorial place (docs/tutorial/THE_FIRST_KNOCK.md). World-led and
-- minimal: the real Keep HUD (Match/KeepHud: the action buttons on touch, the objective plaque
-- once the pumpkin lessons start, the score strip only in the final test), one objective slip
-- with the real input glyph (UX/FirstKnockView words, UX/UiLayout.firstKnock rects), a short
-- arrival title, stamps for finished beats, the welcome reward sheet (Ink/RewardArtifacts) and the
-- gate notice ("Try again" after a failed transfer). No sidebar, no checklist.
--
-- Everything shown comes from the server: the player's own PlayerGui.SpkData.FirstKnock view
-- (Tutorial/FirstKnockService), the world state on workspace.Map.FirstKnock and the pumpkin's
-- replicated attributes. The client's position only picks which line to show (near the door, at
-- a display); every decision is the server's. Requests: tutorial.pickMonster (CHOOSE at a door,
-- then YES on the "START WITH GHOST?" confirmation: the starter is permanent) and tutorial.leave
-- ("Try again"), both checked by the server.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = Shared:WaitForChild("Catalog")
local AttackCatalog = require(Catalog:WaitForChild("AttackCatalog"))
local MonsterCatalog = require(Catalog:WaitForChild("MonsterCatalog"))
local UX = Shared:WaitForChild("UX")
local FirstKnockView = require(UX:WaitForChild("FirstKnockView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))
local Tutorial = Shared:WaitForChild("Tutorial")
local FirstKnockFlow = require(Tutorial:WaitForChild("FirstKnockFlow"))
local Layout = require(Tutorial:WaitForChild("FirstKnockLayout"))

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Glyphs = require(Ink.Glyphs)
local Motion = require(Ink.Motion)
local RewardArtifacts = require(Ink.RewardArtifacts)
local KeepHud = require(script.Parent:WaitForChild("Match"):WaitForChild("KeepHud"))
local AudioPlayer = require(
	UI.Parent:WaitForChild("Presentation"):WaitForChild("Audio"):WaitForChild("AudioPlayer")
)
local SettingsPanel = require(script.Parent.SettingsPanel)
local TravelCard = require(script.Parent.TravelCard)
local FirstKnockPresentation = require(
	UI.Parent
		:WaitForChild("Presentation")
		:WaitForChild("Cinematic")
		:WaitForChild("FirstKnockPresentation")
)

local TutorialScreens = {}

TutorialScreens.DATA = "FirstKnock"
TutorialScreens.TICK = 0.1 -- seconds between reads of the published view (no per-frame UI work)
TutorialScreens.REWARD_SECONDS = 5.5 -- the sheet closes itself before the town gate opens

local CHOOSE_POINTER = "firstKnockChoose"

local gui: ScreenGui
local root: Frame
local hudFolder: Folder
local hud: KeepHud.Mounted
local slip: Shapes.Shape
local slipRow: Frame
local lineLabel: TextLabel
local asideLabel: TextLabel
local glyph: Glyphs.Cap? = nil
local glyphAction: string? = nil
local choose: Controls.Button
local chooseFor: string? = nil
local chooseWidth = 170
local slipRest = UDim2.new() -- the slip's laid-out position (a settle always lands here)
local slipHigh = true -- the top band while no Keep strip or plaque shows
local slipRects: UiLayout.FirstKnock? = nil
local slipStage = ""
local notice: Frame? = nil
local rewardLayer: Frame? = nil
local rewardShown = false
local titleShown = false
local lastStage = ""
local lastRaw = ""
local view: { [string]: any }? = nil
local resetAllowed: boolean? = nil
local leaving = false
local showConfirm: (string) -> () -- the starter confirmation (below)
local lastOfferSeq: number? = nil -- the server's CHOOSE counter seen last

local function myPosition(): Vector3?
	local body = Session.player.Character
	local rootPart = body and body:FindFirstChild("HumanoidRootPart")
	return if rootPart and rootPart:IsA("BasePart") then rootPart.Position else nil
end

local function pumpkin(): BasePart?
	for _, tagged in CollectionService:GetTagged("SpikeObjective") do
		if tagged:IsA("BasePart") then
			return tagged
		end
	end
	return nil
end

local function worldState(): Instance?
	local map = workspace:FindFirstChild("Map")
	return map and map:FindFirstChild("FirstKnock")
end

local function attackName(): string?
	local body = Session.player.Character
	local attack = body and body:GetAttribute("atk")
	local def = if typeof(attack) == "string" then AttackCatalog.get(attack) else nil
	return if def then def.displayName else nil
end

-- Roblox's Reset Character: off for the reward and the gate (the server locks those stages).
local function setReset(allowed: boolean)
	if resetAllowed == allowed then
		return
	end
	local ok = pcall(function()
		StarterGui:SetCore("ResetButtonCallback", allowed)
	end)
	if ok then
		resetAllowed = allowed
	end
end

-- The objective slip ----------------------------------------------------------------------------

-- Puts the slip (and CHOOSE) in its slot: the top band, or under the Keep strip and plaque.
local function placeSlip()
	local rects = slipRects
	if not rects then
		return
	end
	Kit.place(slip.holder, if slipHigh then rects.slipHigh else rects.slip)
	slipRest = slip.holder.Position
	local c = if slipHigh then rects.chooseHigh else rects.choose
	Kit.place(choose.holder, c)
	chooseWidth = c.w
end

local function buildSlip()
	slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = root,
		size = UDim2.fromOffset(780, 88),
		name = "ObjectiveSlip",
		plate = "m",
		padding = 10,
		tilt = -0.6,
	})
	slipRow = Instance.new("Frame")
	slipRow.Name = "Row"
	slipRow.BackgroundTransparency = 1
	slipRow.Size = UDim2.new(1, -16, 0, 44)
	slipRow.Position = UDim2.fromOffset(8, 4)
	slipRow.Parent = slip.content
	Pieces.list(slipRow, 12, true, Enum.HorizontalAlignment.Center)
	lineLabel = Type.label({
		parent = slipRow,
		text = "",
		role = Theme.type.screen,
		size = 30,
		color = Theme.text.onPaper,
		box = UDim2.fromScale(0, 1),
		order = 2,
		name = "Line",
	})
	lineLabel.AutomaticSize = Enum.AutomaticSize.X
	asideLabel = Type.label({
		parent = slip.content,
		text = "",
		role = Theme.type.caption,
		size = 17,
		color = Theme.text.onPaperSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -16, 0, 22),
		position = UDim2.fromOffset(8, 50),
		name = "Aside",
	})
	choose = Controls.button({
		parent = root,
		text = "Choose",
		style = "candle",
		small = true,
		name = "Choose",
		onClick = function()
			local monster = chooseFor
			if monster then
				showConfirm(monster) -- never the pick itself: YES sends it
			end
		end,
	})
	choose.holder.Visible = false
	Kit.layout(root, slip.holder, function(canvas)
		local rects = UiLayout.firstKnock(canvas)
		slipRects = rects
		placeSlip()
		lineLabel.TextSize = math.min(rects.lineSize, 40)
	end)
	slip.holder.Visible = false
end

local function setGlyph(action: string?)
	if action == glyphAction then
		return
	end
	glyphAction = action
	if glyph then
		glyph.holder:Destroy()
		glyph = nil
	end
	if action then
		local cap = Glyphs.cap(slipRow, action, 36)
		cap.holder.LayoutOrder = 1
		glyph = cap
	end
end

local function touchAside(action: string?): string?
	if not action or Glyphs.mode() ~= "touch" then
		return nil
	end
	local labels: { [string]: string } =
		{ GrabThrow = "the Grab button", MonsterAttack = "your attack button", Dash = "Dash" }
	return "Tap " .. (labels[action] or "the button")
end

local function showSlip(prompt: FirstKnockView.Prompt?, stage: string)
	if not prompt then
		slip.holder.Visible = false
		Motion.stopIdle(slip.holder)
		return
	end
	lineLabel.Text = prompt.line
	setGlyph(prompt.action)
	local aside = prompt.aside or touchAside(prompt.action)
	asideLabel.Text = aside or ""
	asideLabel.Visible = aside ~= nil
	local wasHidden = not slip.holder.Visible
	slip.holder.Visible = true
	-- A new beat (or the slip coming back) drops it in; line changes within a beat just swap the
	-- words. The settle always starts from the laid-out rest, so repeats never walk the slip away.
	if wasHidden or stage ~= slipStage then
		if stage ~= slipStage then
			AudioPlayer.play("Tutorial_Objective") -- a new beat's objective lands
		end
		slipStage = stage
		slip.holder.Position = slipRest
		local holder = slip.holder
		Motion.paperSettle(holder, -0.6, nil, function()
			-- Settled, the slip sways a touch on its pin (off under Reduced Motion).
			task.delay(0.3, function()
				if holder.Visible and slipStage == stage then
					Motion.sway(holder, -0.6, 0.5)
				end
			end)
		end)
	end
end

-- The arrival veil --------------------------------------------------------------------------------
-- A plain night veil from the first frame until the spawn's street has streamed in
-- (Layout.arrivalReady: every part the server tagged near the spawn, capped in time), so the
-- arrival never opens on a void with only the lanterns. The title waits for it.

local veilGui: ScreenGui? = nil
local veilStart = 0
local veilLifted = false

local function buildVeil()
	veilStart = os.clock()
	local layer = Kit.screen("SpooksideFirstKnockVeil", 26)
	layer.ScreenInsets = Enum.ScreenInsets.None
	layer.IgnoreGuiInset = true
	local veil = Instance.new("Frame")
	veil.Name = "Veil"
	veil.BorderSizePixel = 0
	veil.BackgroundColor3 = Theme.palette.deepMoon
	veil.BackgroundTransparency = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.Parent = layer
	veilGui = layer
end

local function streamedIn(): boolean
	local map = workspace:FindFirstChild("Map")
	if not map then
		return Layout.arrivalReady(0, nil, os.clock() - veilStart)
	end
	local present = 0
	for _, part in CollectionService:GetTagged(Layout.ARRIVAL_TAG) do
		if part:IsDescendantOf(map) then
			present += 1
		end
	end
	return Layout.arrivalReady(
		present,
		map:GetAttribute(Layout.ARRIVAL_COUNT),
		os.clock() - veilStart
	)
end

local function liftVeil()
	veilLifted = true
	local layer = veilGui
	veilGui = nil
	local veil = layer and layer:FindFirstChild("Veil")
	if layer and veil then
		Motion.fade(veil, { BackgroundTransparency = 1 }, 0.6)
		task.delay(0.7, function()
			layer:Destroy()
		end)
	end
end

-- Arrival title and stamps ----------------------------------------------------------------------

local function showTitle()
	if titleShown then
		return
	end
	titleShown = true
	FirstKnockPresentation.play("Tutorial_Arrival")
	local holder = Instance.new("Frame")
	holder.Name = "Title"
	holder.BackgroundTransparency = 1
	holder.Parent = root
	Kit.layout(root, holder, function(canvas)
		Kit.place(holder, UiLayout.firstKnock(canvas).title)
	end)
	local title = Type.label({
		parent = holder,
		text = FirstKnockView.TITLE,
		role = Theme.type.hero,
		color = Theme.palette.candleBright,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 96),
		scaled = true,
		shadow = true,
	})
	title.TextTransparency = 1
	Motion.fade(title, { TextTransparency = 0 }, 0.8)
	task.delay(1.2, FirstKnockPresentation.igniteLanterns)
	task.delay(4, function()
		Motion.fade(title, { TextTransparency = 1 }, 1)
		task.delay(1.1, function()
			holder:Destroy()
		end)
	end)
end

local function stampFinished(stage: string)
	local text = FirstKnockView.stamp(stage)
	if not text then
		return
	end
	AudioPlayer.play("Tutorial_StepComplete") -- a finished beat (masks the stamp's own sound)
	local stamp = Pieces.stamp({
		parent = root,
		text = text,
		tone = "candle",
		size = 34,
		tilt = -5,
		position = UDim2.fromScale(0.5, 0.36),
		anchor = Vector2.new(0.5, 0.5),
		name = "BeatStamp",
	})
	task.delay(1.3, function()
		stamp:Destroy()
	end)
end

-- The welcome reward ----------------------------------------------------------------------------

-- A tutorial sheet leaves: its paper slides away and its scrim lifts, then the layer is gone.
local function dismissSheet(layer: Frame, sheetName: string)
	local sheet = layer:FindFirstChild(sheetName)
	Motion.dismiss(
		layer,
		if sheet and sheet:IsA("GuiObject") then sheet else nil,
		"tutorialSheet",
		layer:FindFirstChild("Scrim") :: Frame?
	)
end

local function closeReward()
	local layer = rewardLayer
	rewardLayer = nil
	if layer then
		Kit.closeModal("firstKnockReward")
		dismissSheet(layer, "Sheet")
	end
end

local function showReward(rewards: { [string]: number }, paid: boolean, monster: string?)
	if rewardShown then
		return
	end
	rewardShown = true
	FirstKnockPresentation.play("Tutorial_Reward")
	local layer = Instance.new("Frame")
	layer.Name = "WelcomeReward"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = 40
	layer.Parent = root
	rewardLayer = layer
	Kit.backdrop(layer, Theme.alpha.scrimResults)
	local sheet = Shapes.new({
		kind = "sheet",
		material = "night",
		parent = layer,
		size = UDim2.fromOffset(1040, 600),
		name = "Sheet",
		plate = "night",
		padding = 24,
	})
	Kit.layout(root, layer, function(canvas)
		Kit.place(sheet.holder, UiLayout.firstKnock(canvas).sheet)
	end)
	local content = sheet.content
	Type.label({
		parent = content,
		text = FirstKnockView.REWARD_KICKER,
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 20),
		position = UDim2.fromOffset(0, 6),
	})
	Type.label({
		parent = content,
		text = FirstKnockView.REWARD_TITLE,
		role = Theme.type.title,
		color = Theme.palette.candleBright,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 56),
		position = UDim2.fromOffset(0, 30),
		scaled = true,
		shadow = true,
	})
	local tiles = Instance.new("Frame")
	tiles.Name = "Tiles"
	tiles.BackgroundTransparency = 1
	tiles.Size = UDim2.new(1, 0, 0, 260)
	-- Top-centre anchor: the compact UIScale shrinks about it, keeping the row centred on phones.
	tiles.AnchorPoint = Vector2.new(0.5, 0)
	tiles.Position = UDim2.new(0.5, 0, 0, 100)
	tiles.Parent = content
	Pieces.list(tiles, 28, true, Enum.HorizontalAlignment.Center).VerticalAlignment =
		Enum.VerticalAlignment.Top
	local shrink = Instance.new("UIScale")
	shrink.Parent = tiles
	Kit.whenCompact(root, layer, function(compact)
		shrink.Scale = if compact then 0.72 else 1
	end)
	local entries: { { kind: string, label: string, amount: number } } = {}
	if paid then
		if (rewards.coins or 0) > 0 then
			table.insert(entries, { kind = "coins", label = "Coins", amount = rewards.coins })
		end
		if (rewards.xp or 0) > 0 then
			table.insert(entries, { kind = "xp", label = "XP", amount = rewards.xp })
		end
	end
	if monster then
		table.insert(entries, { kind = "mastery", label = "Your first monster", amount = 0 })
	end
	for index, entry in entries do
		local slot = Instance.new("Frame")
		slot.Name = entry.kind
		slot.BackgroundTransparency = 1
		slot.Size = UDim2.fromOffset(220, 250)
		slot.LayoutOrder = index
		slot.Parent = tiles
		local artifact, amountSlot, set =
			RewardArtifacts.new(slot, entry.kind, entry.label, monster)
		if entry.kind == "mastery" then
			local def = monster and MonsterCatalog.get(monster)
			set(if def then string.upper(def.displayName) else "")
		else
			set("+0")
			local target = entry.amount
			Motion.paperSettle(
				artifact,
				({ -3, 2.5, -1.5 })[index] or 0,
				(index - 1) * 0.2,
				function()
					Motion.count(amountSlot, 0, target, function(n: number)
						local text = string.format("+%d", math.floor(n + 0.5))
						set(text)
						return text
					end)
				end
			)
		end
	end
	Type.label({
		parent = content,
		text = FirstKnockView.rewardNote(paid),
		role = Theme.type.body,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 26),
		position = UDim2.new(0, 0, 1, -108),
		wrap = true,
	})
	local onward = Controls.button({
		parent = content,
		text = "On to town",
		style = "candle",
		size = UDim2.fromOffset(260, 60),
		position = UDim2.new(0.5, 0, 1, -64),
		anchor = Vector2.new(0.5, 0),
		glyph = "confirm",
		name = "OnToTown",
		onClick = closeReward,
	})
	Kit.openModal("firstKnockReward", closeReward, layer)
	Kit.focus(onward.button)
	Motion.paperSettle(sheet.holder, -0.8)
	task.delay(TutorialScreens.REWARD_SECONDS, function()
		if rewardLayer == layer then
			closeReward()
		end
	end)
end

-- The starter confirmation ("START WITH GHOST?") ------------------------------------------------
-- After CHOOSE at a door (the CHOOSE button, or Grab at a display: the server's `offer`). The one
-- confirmation in the tutorial, because the starter is permanent: only YES sends
-- tutorial.pickMonster; LOOK AGAIN (or B) closes it and the player walks on.

local confirmLayer: Frame? = nil
local confirmSending = false

local function closeConfirm()
	local layer = confirmLayer
	confirmLayer = nil
	if layer then
		Kit.closeModal("firstKnockConfirm")
		dismissSheet(layer, "Card")
	end
end

function showConfirm(monster: string)
	local def = MonsterCatalog.get(monster)
	if not def or confirmLayer then
		return
	end
	local layer = Instance.new("Frame")
	layer.Name = "StarterConfirm"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = 42
	layer.Parent = root
	confirmLayer = layer
	Kit.backdrop(layer, Theme.alpha.scrimMenu)
	-- A paper card on the dimmed world, like the Profile book's pages: the monster is a taped
	-- photo on the left, the question and its one-line warning in ink on the right.
	local card = Shapes.new({
		kind = "sheet",
		material = "paper",
		parent = layer,
		size = UDim2.fromOffset(720, 400),
		name = "Card",
		plate = "m",
		padding = 24,
	})
	local content = card.content
	local stage = Instance.new("Frame")
	stage.Name = "PhotoSlot"
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.new(0.34, 0, 1, -84)
	stage.Parent = content
	local photo = Shapes.new({
		kind = "panel",
		material = "paperRaised",
		parent = stage,
		size = UDim2.new(1, -12, 1, -16),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "Photo",
		plate = "s",
		padding = 8,
		tilt = -2.5,
	})
	local window = Instance.new("Frame")
	window.Name = "Portrait"
	window.BackgroundColor3 = Theme.surface.night
	window.BorderSizePixel = 0
	window.Size = UDim2.fromScale(1, 1)
	window:SetAttribute("TempArt", "photoWindow")
	window.Parent = photo.content
	Pieces.portrait(window, def.id, UDim2.fromScale(1, 1), 20)
	local tape = Instance.new("Frame")
	tape.Name = "Tape"
	tape.BorderSizePixel = 0
	tape.BackgroundColor3 = Theme.surface.paperShade
	tape.BackgroundTransparency = 0.2
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.Position = UDim2.fromScale(0.5, 0)
	tape.Size = UDim2.new(0.42, 0, 0, 22)
	tape.Rotation = 4
	tape.ZIndex = 8
	tape:SetAttribute("TempArt", "tape")
	tape.Parent = photo.holder
	local words = Instance.new("Frame")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.Position = UDim2.fromScale(0.37, 0)
	words.Size = UDim2.new(0.63, 0, 1, -84)
	words.Parent = content
	Type.label({
		parent = words,
		text = string.upper(def.title),
		role = Theme.type.kicker,
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, 0, 0, 20),
		position = UDim2.fromScale(0, 0.18),
	})
	Type.label({
		parent = words,
		text = FirstKnockView.confirmTitle(def.displayName),
		role = Theme.type.title,
		color = Theme.text.onPaper,
		box = UDim2.new(1, 0, 0, 64),
		position = UDim2.new(0, 0, 0.18, 22),
		scaled = true,
	})
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = Theme.line.paper
	rule.Size = UDim2.new(1, 0, 0, 2)
	rule.Position = UDim2.new(0, 0, 0.18, 92)
	rule.Parent = words
	Type.label({
		parent = words,
		text = FirstKnockView.CONFIRM_LINE,
		role = Theme.type.body,
		color = Theme.text.onPaper,
		box = UDim2.new(1, 0, 0, 52),
		position = UDim2.new(0, 0, 0.18, 104),
		wrap = true,
	})
	local yes = Controls.button({
		parent = content,
		text = FirstKnockView.CONFIRM_YES,
		style = "candle",
		size = UDim2.fromOffset(300, 60),
		position = UDim2.new(1, 0, 1, -64),
		anchor = Vector2.new(1, 0),
		glyph = "confirm",
		name = "Yes",
		onClick = function()
			if confirmSending then
				return
			end
			confirmSending = true
			task.spawn(function()
				local reply = Session.request("tutorial.pickMonster", { monster = def.id })
				confirmSending = false
				if confirmLayer ~= layer then
					return
				end
				closeConfirm()
				if not reply.ok then
					Pieces.toast(root, "warning", "Couldn't choose that one", "Try again.")
				end
			end)
		end,
	})
	Controls.button({
		parent = content,
		text = FirstKnockView.CONFIRM_NO,
		style = "paper",
		size = UDim2.fromOffset(220, 60),
		position = UDim2.new(1, -316, 1, -64),
		anchor = Vector2.new(1, 0),
		glyph = "back",
		name = "LookAgain",
		onClick = closeConfirm,
	})
	Kit.layout(root, layer, function(canvas)
		card.holder.AnchorPoint = Vector2.new(0.5, 0.5)
		card.holder.Position = UDim2.fromOffset(canvas.w / 2, canvas.h / 2)
		card.holder.Size =
			UDim2.fromOffset(math.min(720, canvas.w - 48), math.min(400, canvas.h - 32))
	end)
	Kit.openModal("firstKnockConfirm", closeConfirm, layer)
	Kit.focus(yes.button)
	Motion.paperSettle(card.holder, -0.6)
end

-- The gate notice ("Try again") -----------------------------------------------------------------

local function closeNotice()
	local frame = notice
	notice = nil
	if frame then
		Kit.closeModal("firstKnockGate")
		dismissSheet(frame, "Card")
	end
end

local function tryAgain()
	if leaving then
		return
	end
	leaving = true
	local reply = Session.request("tutorial.leave", {})
	if reply and reply.ok then
		closeNotice()
		TravelCard.show(FirstKnockView.LEAVING)
	end
	task.delay(2, function()
		leaving = false
	end)
end

local function showNotice()
	if notice then
		return
	end
	local frame = Instance.new("Frame")
	frame.Name = "GateNotice"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = 45
	frame.Parent = root
	notice = frame
	local card = Shapes.new({
		kind = "panel",
		material = "night",
		parent = frame,
		size = UDim2.fromOffset(760, 160),
		name = "Card",
		plate = "night",
		padding = 16,
	})
	local line = Type.label({
		parent = card.content,
		text = FirstKnockView.GATE_FAILED,
		role = Theme.type.screen,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 40),
		position = UDim2.fromOffset(0, 8),
		scaled = true,
		shadow = true,
	})
	local _ = line
	local button = Controls.button({
		parent = frame,
		text = FirstKnockView.TRY_AGAIN,
		style = "candle",
		glyph = "confirm",
		name = "TryAgain",
		onClick = tryAgain,
	})
	Kit.layout(root, frame, function(canvas)
		local rects = UiLayout.firstKnock(canvas)
		Kit.place(card.holder, rects.notice)
		Kit.place(button.holder, rects.noticeButton)
	end)
	Kit.openModal("firstKnockGate", nil, frame)
	Kit.focus(button.button)
	Motion.paperSettle(card.holder, 0.6)
end

-- The published view -> what shows ---------------------------------------------------------------

local function syncHud(current: { [string]: any }, stage: string)
	local index = FirstKnockFlow.indexOf(stage :: any)
	-- The objective plaque while the pumpkin is in play: its lessons and the final test.
	local pumpkinInPlay = (
		index >= FirstKnockFlow.indexOf("GRAB") and index <= FirstKnockFlow.indexOf("LIT_FUSE")
	) or stage == "FINAL_TEST"
	local final = stage == "FINAL_TEST" and current.running == true
	if hud.setSections then
		hud.setSections(final, pumpkinInPlay)
	end
	local high = not (final or pumpkinInPlay)
	if high ~= slipHigh then
		slipHigh = high
		placeSlip()
	end
	local part = pumpkin()
	local holder = part and part:GetAttribute("holder")
	hudFolder:SetAttribute("Carrier", if typeof(holder) == "number" then holder else 0)
	local state = worldState()
	local endsAt = state and state:GetAttribute("FinalEndsAt")
	hudFolder:SetAttribute("PhaseEndsAt", if typeof(endsAt) == "number" then endsAt else 0)
	local scores = hudFolder:FindFirstChild("Scores") :: StringValue
	local encoded = if final
		then string.format('[{"u":%d,"s":%d}]', Session.player.UserId, current.score or 0)
		else "[]"
	if scores.Value ~= encoded then
		scores.Value = encoded
	end
end

local function facts(current: { [string]: any }, stage: string): FirstKnockView.Facts
	local position = myPosition()
	local at = if position then { x = position.X, y = position.Y, z = position.Z } else nil
	local display = if at and stage == "MONSTER_CHOICE" then Layout.displayAt(at) else nil
	local def = if display then MonsterCatalog.get(display.monster) else nil
	local part = pumpkin()
	local holder = part and part:GetAttribute("holder")
	local fuse = part and part:GetAttribute("fuse")
	local state = worldState()
	local gate = state and state:GetAttribute("Dash")
	return {
		stage = stage,
		carrying = holder == Session.player.UserId,
		fuse = if typeof(fuse) == "number" then fuse else 0,
		nearDoor = at ~= nil and Layout.atDoor(at),
		knocked = current.door == "answering",
		gate = if typeof(gate) == "string" then gate else nil,
		display = if display then display.monster else nil,
		displayName = if def then def.displayName else nil,
		attackName = attackName(),
		cue = current.cue,
		running = current.running == true,
		transfer = current.transfer,
		completion = current.completion,
	}
end

local function update()
	if not veilLifted and streamedIn() then
		liftVeil()
	end
	local raw = Session.rawData(TutorialScreens.DATA)
	if raw ~= lastRaw then
		lastRaw = raw
		view = Session.data(TutorialScreens.DATA)
	end
	local current = view
	if not current then
		return
	end
	if current.mode == "leaving" then
		TravelCard.show(FirstKnockView.LEAVING)
		slip.holder.Visible = false
		choose.holder.Visible = false
		Kit.requestPointer(CHOOSE_POINTER, false)
		return
	elseif current.mode == "waiting" then
		TravelCard.show("Opening your own door…")
		slip.holder.Visible = false
		choose.holder.Visible = false
		Kit.requestPointer(CHOOSE_POINTER, false)
		return
	end
	local stage = current.stage :: string
	if stage == "ARRIVAL" then
		if veilLifted then
			showTitle()
		end
	elseif not titleShown then
		titleShown = true -- a respawn or late attach past the arrival: no title again
	end
	if stage ~= lastStage then
		if lastStage ~= "" then
			stampFinished(lastStage)
		end
		lastStage = stage
	end
	setReset(current.resetLocked ~= true)
	syncHud(current, stage)
	if current.rewards and (stage == "GATE_OPEN" or stage == "COMPLETE") then
		showReward(current.rewards, current.paid == true, current.monster)
	end
	local transfer = current.transfer
	if transfer == "failed" then
		TravelCard.hide()
		showNotice()
	elseif transfer == "sending" then
		closeNotice()
		TravelCard.show(FirstKnockView.LEAVING)
	end
	-- CHOOSE pressed with Grab at a display (the server's counter): ask before picking. The first
	-- view read only sets the baseline, so a late attach never pops an old question.
	local offerSeq = if typeof(current.offerSeq) == "number" then current.offerSeq else 0
	if lastOfferSeq ~= nil and offerSeq ~= lastOfferSeq and stage == "MONSTER_CHOICE" then
		if typeof(current.offer) == "string" then
			showConfirm(current.offer)
		end
	end
	lastOfferSeq = offerSeq
	if stage ~= "MONSTER_CHOICE" then
		closeConfirm() -- chosen (or the stage moved on): the question is answered
	end
	local fact = facts(current, stage)
	local prompt = if rewardLayer
			or notice
			or confirmLayer
		then nil
		else FirstKnockView.prompt(fact)
	showSlip(prompt, stage)
	chooseFor = fact.display
	local choosing = prompt ~= nil and fact.display ~= nil
	choose.holder.Visible = choosing
	-- CHOOSE is clicked: over the shoulder the cursor is locked, so it asks for the pointer.
	Kit.requestPointer(CHOOSE_POINTER, choosing)
	-- The line makes room for CHOOSE inside the slip.
	slipRow.Size = UDim2.new(1, if choosing then -(chooseWidth + 32) else -16, 0, 44)
end

function TutorialScreens.start()
	buildVeil()
	gui = Kit.screen("SpooksideFirstKnock", 25)
	root = Kit.root(gui)
	hudFolder = Instance.new("Folder")
	hudFolder.Name = "HudState"
	local scores = Instance.new("StringValue")
	scores.Name = "Scores"
	scores.Value = "[]"
	scores.Parent = hudFolder
	hudFolder:SetAttribute("Carrier", 0)
	hudFolder:SetAttribute("PhaseEndsAt", 0)
	hudFolder.Parent = gui
	hud = KeepHud.mount(root, hudFolder, function()
		SettingsPanel.open()
	end, { tips = false })
	if hud.setSections then
		hud.setSections(false, false)
	end
	buildSlip()
	Session.on("tutorialReward", function(data: any)
		if typeof(data) == "table" and typeof(data.rewards) == "table" then
			showReward(data.rewards, data.paid == true, data.monster)
		end
	end)
	Session.on("teleportFailed", function()
		local current = view
		if
			current
			and current.mode == "run"
			and FirstKnockFlow.indexOf(current.stage) >= FirstKnockFlow.indexOf("GATE_OPEN")
		then
			TravelCard.hide()
			showNotice()
		end
	end)
	task.spawn(function()
		while gui.Parent do
			local ok, problem = pcall(update)
			if not ok then
				warn("[FirstKnock] screens: " .. tostring(problem))
			end
			task.wait(TutorialScreens.TICK)
		end
	end)
end

return TutorialScreens
