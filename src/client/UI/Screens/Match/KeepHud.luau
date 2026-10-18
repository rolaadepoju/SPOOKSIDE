--!strict
-- The Keep HUD (FINAL_PASS_V1_1 §4, KEEP-HUD-final): one strip (YOU · timer · LEADER) from the
-- server's live scores, the objective plaque (who has the pumpkin, Lit Fuse pips: LIT / HOT /
-- POP!, never a number), contextual tips (first 3 triggers, 3 s), and the actions: a compact row
-- with the real bound keys / buttons on keyboard and gamepad, or the right-thumb buttons on touch
-- (Grab biggest; Jump stays the Roblox button). Numbers come from UX/KeepHudView over
-- MatchState; rects from UX/UiLayout. Event-driven, plus a 4 Hz tick for the clock only.
--
-- READY or NOT READY: every action button (key cap row, gamepad glyph row, touch seal) carries
-- one Ink/ActionCooldown dial over its icon, fed by Match/ActionWatch from the simulation's own
-- state and rules (UX/ActionCooldownView): the cooldown wipe, Grab ↔ THROW, disabled when a
-- press would do nothing, the small Candle Wake when it is ready again.
--
-- Touch: each button is bound to the player's server-built GameplayInput action through a
-- client InputBinding (UIButton), so a tap is the same action a key press is. DEVICE-CHECK
-- REQUIRED: verify on a phone in Studio's device emulator and on a real device.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gameplay = Shared:WaitForChild("Gameplay")
local Actor = require(Gameplay:WaitForChild("Actor"))
local Simulation = require(Gameplay:WaitForChild("Simulation"))
local UX = Shared:WaitForChild("UX")
local ActionCooldownView = require(UX:WaitForChild("ActionCooldownView"))
local InputGlyphs = require(UX:WaitForChild("InputGlyphs"))
local KeepHudView = require(UX:WaitForChild("KeepHudView"))
local SettingsView = require(UX:WaitForChild("SettingsView"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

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
local Glyphs = require(Ink.Glyphs)
local Motion = require(Ink.Motion)
local AudioPlayer = require(
	UI.Parent:WaitForChild("Presentation"):WaitForChild("Audio"):WaitForChild("AudioPlayer")
)
local ActionCooldown = require(Ink:WaitForChild("ActionCooldown"))
local ActionWatch = require(script.Parent:WaitForChild("ActionWatch"))

local KeepHud = {}

export type Mounted = {
	frame: Frame,
	destroy: () -> (),
	enableChoice: (() -> ())?,
	-- Shows or hides the score strip (YOU · timer · LEADER) and the objective plaque; the actions
	-- and the Settings seal always stay. The First Knock reveals them as its lessons reach them.
	setSections: ((strip: boolean, objective: boolean) -> ())?,
}

-- The First Knock (Screens/TutorialScreens) mounts the real HUD with its own contextual tips off:
-- its one objective line does that job there.
export type Options = { tips: boolean? }

local tipCounts: { [string]: number } = {} -- the session's tip tally (first 3 triggers each)

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "A monster"
end

-- The attack the body really uses (its locked `atk`, else its monster's starter: Actor.attackOf).
local function attackName(): string
	local body = Session.player.Character
	local attack = if body then Actor.attackOfBody(body) else nil
	return if attack then attack.displayName else "Attack"
end

local function fuseStage(): number
	for _, tagged in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
		local stage = tagged:GetAttribute("fuse")
		if typeof(stage) == "number" then
			return stage
		end
	end
	return 0
end

-- Binds an on-screen button to a GameplayInput action (the engine fires the same InputAction a
-- key does). Rebinds when the server rebuilds the context. Returns a cleanup.
local function bindTouch(actionId: string, button: GuiButton): () -> ()
	local actionName = InputGlyphs.actionName(actionId)
	local binding: InputBinding? = nil
	local function attach()
		if binding then
			binding:Destroy()
			binding = nil
		end
		local context = Session.player:FindFirstChild("GameplayInput")
		local action = actionName and context and context:FindFirstChild(actionName)
		if action and action:IsA("InputAction") then
			local made = Instance.new("InputBinding")
			made.Name = "TouchButton"
			made.UIButton = button
			made.Parent = action
			binding = made
		end
	end
	attach()
	local watcher = Session.player.ChildAdded:Connect(function(child)
		if child.Name == "GameplayInput" then
			task.defer(attach)
		end
	end)
	return function()
		watcher:Disconnect()
		if binding then
			binding:Destroy()
		end
	end
end

local function plaque(parent: Instance, name: string): Shapes.Shape
	return Pieces.plaque(parent, UDim2.fromOffset(150, 74), nil, nil, name)
end

function KeepHud.mount(
	root: Frame,
	folder: Folder,
	openSettings: () -> (),
	options: Options?
): Mounted
	local tipsOn = options == nil or options.tips ~= false
	local frame = Instance.new("Frame")
	frame.Name = "KeepHud"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	local alive = true
	local cleanups: { () -> () } = {}

	-- Strip: YOU · timer · LEADER.
	local you = plaque(frame, "You")
	you.holder.Rotation = -1
	Type.label({
		parent = you.content,
		text = "You",
		role = Theme.type.hudLabel,
		size = 13,
		color = Theme.state.focus,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 18),
		position = UDim2.fromOffset(0, 4),
	})
	local youScore = Type.label({
		parent = you.content,
		text = "0",
		role = Theme.type.hudNumber,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -8, 0, 44),
		position = UDim2.fromOffset(4, 22),
		scaled = true,
		shadow = true,
		name = "Score",
	})
	local timer = plaque(frame, "Timer")
	timer.holder.Rotation = 0.6
	local clock = Type.label({
		parent = timer.content,
		text = "",
		role = Theme.type.timer,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -8, 1, -8),
		position = UDim2.fromOffset(4, 4),
		scaled = true,
		shadow = true,
		name = "Clock",
	})
	local leader = plaque(frame, "Leader")
	leader.holder.Rotation = -0.8
	local leaderLabel = Type.label({
		parent = leader.content,
		text = "Leader",
		role = Theme.type.hudLabel,
		size = 13,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 18),
		position = UDim2.fromOffset(0, 4),
	})
	local leaderLine = Type.label({
		parent = leader.content,
		text = "",
		role = Theme.type.score,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -16, 0, 40),
		position = UDim2.fromOffset(8, 24),
		scaled = true,
		shadow = true,
		name = "Line",
	})

	-- Objective plaque: who has it + the Lit Fuse.
	local objective = Pieces.plaque(frame, UDim2.fromOffset(360, 40), nil, nil, "Objective", true)
	objective.holder.Rotation = 1 -- a physical marker sign, not a HUD box
	local objectiveRow = Instance.new("Frame")
	objectiveRow.Name = "Row"
	objectiveRow.BackgroundTransparency = 1
	objectiveRow.Size = UDim2.fromScale(1, 1)
	objectiveRow.Parent = objective.content
	Pieces.list(objectiveRow, 8, true, Enum.HorizontalAlignment.Center)
	Icons.new("pumpkin", 22, objectiveRow).LayoutOrder = 0
	local objectiveText = Type.label({
		parent = objectiveRow,
		text = "",
		role = Theme.type.caption,
		size = 17,
		color = Theme.text.onNight,
		box = UDim2.fromScale(0, 1),
		order = 1,
		shadow = true,
		name = "Text",
	})
	objectiveText.AutomaticSize = Enum.AutomaticSize.X
	objectiveText.FontFace = Theme.font.uiBold
	local fuse, setFuse = Pieces.fusePips(objectiveRow, 2)

	local seal = Controls.seal({
		parent = frame,
		icon = "gear",
		size = 52,
		name = "SettingsSeal",
		onClick = openSettings,
	})

	-- Tip line (first 3 triggers of each, 3 s).
	local tip = Shapes.new({
		kind = "tag",
		material = "paperRaised",
		parent = frame,
		size = UDim2.fromOffset(420, 40),
		name = "Tip",
		plate = "s",
		padding = 8,
	})
	tip.holder.Visible = false
	local tipText = Type.label({
		parent = tip.content,
		text = "",
		role = Theme.type.caption,
		size = 16,
		color = Theme.text.onPaper,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(1, 1),
		scaled = true,
	})
	local tipToken = 0
	local function showTip(event: string)
		if not tipsOn then
			return
		end
		local text = KeepHudView.tip(event, tipCounts)
		if not text then
			return
		end
		tipToken += 1
		local mine = tipToken
		tipText.Text = text
		tip.holder.Visible = true
		AudioPlayer.play("Tutorial_Hint") -- a contextual tip appears (masks the stamp's sound)
		Motion.stamp(tip.holder)
		task.delay(KeepHudView.TIP_SECONDS, function()
			if mine == tipToken and tip.holder.Parent then
				tip.holder.Visible = false
			end
		end)
	end

	-- Actions: a row of night plaques (keyboard/gamepad) or touch buttons, rebuilt per mode. Each
	-- button carries an Ink/ActionCooldown dial over its icon; ActionWatch feeds every view.
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.fromScale(1, 1)
	actions.Parent = frame

	type Slot = {
		shape: Shapes.Shape,
		dial: ActionCooldown.Dial,
		label: TextLabel,
		cap: Glyphs.Cap?, -- keyboard and gamepad rows
		touch: boolean,
		carrying: boolean?, -- GrabThrow: the carrying look last painted
	}
	local slots: { [string]: Slot } = {}
	local touchCleanups: { () -> () } = {}

	local function clearActions()
		for _, cleanup in touchCleanups do
			cleanup()
		end
		table.clear(touchCleanups)
		table.clear(slots)
		for _, child in actions:GetChildren() do
			child:Destroy()
		end
	end

	local ICONS: { [string]: Icons.Name } =
		{ GrabThrow = "grab", MonsterAttack = "flame", Dash = "dash" }
	local function labelFor(id: string, context: string?): string
		if id == "GrabThrow" then
			return context or "Grab"
		elseif id == "MonsterAttack" then
			return attackName()
		end
		return "Dash"
	end

	-- Paints one action's view on its button: the dial, the word (Grab ↔ THROW, the attack's own
	-- name), the key cap, and the carrying look (pumpkin seal fill on touch, pumpkin edge on the
	-- plaque). Not ready (cooling or disabled) mutes the word and dims the cap.
	local function applyView(id: string, view: ActionCooldownView.View)
		local slot = slots[id]
		if not slot then
			return
		end
		slot.dial.set(view)
		local ready = ActionCooldownView.offered(view)
		slot.label.Text = string.upper(labelFor(id, view.context))
		slot.label.TextColor3 = if ready then Theme.text.onNight else Theme.text.onNightMuted
		local cap = slot.cap
		if cap then
			cap.setDim(not ready)
		end
		local carrying = view.context ~= nil
		if id == "GrabThrow" and slot.carrying ~= carrying then
			slot.carrying = carrying
			if not slot.touch then
				slot.shape.setEdge(if carrying then Theme.accent.objective else Theme.line.moon, 2)
			elseif carrying then
				slot.shape.setFill(Theme.accent.objective)
			else
				slot.shape.setMaterial("candle")
			end
		end
	end
	local watch = ActionWatch.start(applyView)
	table.insert(cleanups, watch.destroy)

	local function buildActions(canvas: UiLayout.Canvas)
		clearActions()
		local settings = Session.settings()
		local size = SettingsView.BUTTON_SCALE[settings.MobileButtonSize or "default"] or 1
		local layout = UiLayout.hud(canvas, size)
		if layout.touch then
			for id, rect in layout.touch do
				local isGrab = id == "GrabThrow"
				local shape = Shapes.new({
					kind = "seal",
					material = if isGrab then "candle" else "night",
					parent = actions,
					name = id,
					plate = "night",
				})
				Kit.place(shape.holder, rect)
				local icon = Icons.new(
					ICONS[id],
					math.floor(rect.w * 0.42),
					shape.content,
					if isGrab then Theme.text.onCandle else Theme.text.onNight
				)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.Position = UDim2.fromScale(0.5, 0.5)
				-- The dial covers the seal's face: its rim rides just inside the seal's edge.
				local dial = ActionCooldown.dial({
					parent = shape.content,
					face = if isGrab then "candle" else "night",
					rim = 3,
					zIndex = 2,
				})
				local label = Type.label({
					parent = shape.holder,
					text = labelFor(id, nil),
					role = Theme.type.hudLabel,
					color = Theme.text.onNight,
					align = Enum.TextXAlignment.Center,
					box = UDim2.new(1, 40, 0, 18),
					position = UDim2.new(0.5, 0, 1, 2),
					anchor = Vector2.new(0.5, 0),
					shadow = true,
				})
				local button = Instance.new("ImageButton")
				button.Name = "Touch"
				button.BackgroundTransparency = 1
				button.ImageTransparency = 1
				button.Selectable = false -- a thumb target only: never a gamepad focus stop
				button.Size = UDim2.fromScale(1, 1)
				button.ZIndex = 8
				button.Parent = shape.holder
				button.MouseButton1Down:Connect(function()
					Motion.pressIn(shape.holder)
					watch.press(id :: ActionCooldownView.ActionId)
				end)
				button.MouseButton1Up:Connect(function()
					Motion.pressOut(shape.holder)
				end)
				table.insert(touchCleanups, bindTouch(id, button))
				slots[id] = { shape = shape, dial = dial, label = label, cap = nil, touch = true }
			end
		else
			local plaques = layout.actionRow :: { UiLayout.Rect }
			for index, rect in plaques do
				local id = InputGlyphs.ACTION_ROW[index]
				local shape = Pieces.plaque(actions, UDim2.fromOffset(rect.w, rect.h), nil, nil, id)
				Kit.place(shape.holder, rect)
				local row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.fromScale(1, 1)
				row.Parent = shape.content
				local pad = Instance.new("UIPadding")
				pad.PaddingLeft = UDim.new(0, 8)
				pad.PaddingRight = UDim.new(0, 10)
				pad.Parent = row
				Pieces.list(row, 8, true)
				local cap = Glyphs.cap(row, id, 28)
				cap.holder.LayoutOrder = 0
				-- The icon sits in a 36 px well; the cooldown dial rings it (FINAL_PASS_V1_1 §5).
				local well = Instance.new("Frame")
				well.Name = "Well"
				well.BackgroundTransparency = 1
				well.Size = UDim2.fromOffset(UiLayout.ACTION_DIAL, UiLayout.ACTION_DIAL)
				well.LayoutOrder = 1
				well.Parent = row
				local icon = Icons.new(ICONS[id], 22, well, Theme.text.onNight)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.Position = UDim2.fromScale(0.5, 0.5)
				local dial = ActionCooldown.dial({
					parent = well,
					rim = 2,
					numeralSize = 16,
					zIndex = 2,
				})
				local label = Type.label({
					parent = row,
					text = labelFor(id, nil),
					role = Theme.type.hudLabel,
					size = 15,
					color = Theme.text.onNight,
					box = UDim2.fromScale(0, 1),
					order = 2,
					shadow = true,
				})
				label.AutomaticSize = Enum.AutomaticSize.X
				slots[id] = { shape = shape, dial = dial, label = label, cap = cap, touch = false }
			end
		end
		-- Paint the new buttons with every action's current view at once.
		watch.refresh()
	end

	local lastCanvas: UiLayout.Canvas? = nil
	-- The objective plaque and the tip line move right of centre while the local player carries the
	-- pumpkin (UiLayout.hud carryObjective/carryTip), so they never cover it under the shoulder
	-- camera. Event-driven: placed on a layout change and when the carrying state flips.
	local carrying = false
	local lastHudLayout: UiLayout.Hud? = nil
	local function placeSlips()
		local layout = lastHudLayout
		if layout then
			Kit.place(
				objective.holder,
				if carrying then layout.carryObjective else layout.objective
			)
			Kit.place(tip.holder, if carrying then layout.carryTip else layout.tip)
		end
	end
	local lastSize = Session.settings().MobileButtonSize
	table.insert(
		cleanups,
		Session.onSettings(function()
			-- The touch button size changed in Settings: rebuild the buttons at the new size.
			local size = Session.settings().MobileButtonSize
			if size ~= lastSize and lastCanvas and alive then
				lastSize = size
				buildActions(lastCanvas)
			end
		end)
	)
	Kit.layout(root, frame, function(canvas)
		lastCanvas = canvas
		local layout = UiLayout.hud(canvas)
		Kit.place(you.holder, layout.you)
		Kit.place(timer.holder, layout.timer)
		Kit.place(leader.holder, layout.leader)
		Kit.place(seal, layout.seal)
		lastHudLayout = layout
		placeSlips()
		buildActions(canvas)
	end)

	-- Live numbers: scores, the carrier and the fuse from the server; the clock ticks at 4 Hz.
	local lastObjective: KeepHudView.Objective? = nil
	local lastScore = -1
	-- Never a real key, so the first update always draws the plaque (even with no leader yet: "—").
	local UNDRAWN = "<undrawn>"
	local lastLeader = UNDRAWN
	local lastAttack = attackName()
	local function update()
		if not alive then
			return
		end
		-- A new monster (The First Knock's Monster Hall pick, a re-wear) relabels the attack. The
		-- server writes `mon`/`atk` on the predicted body, and on the client those replicated writes
		-- don't fire AttributeChanged (only locally predicted ones do), so ActionWatch can miss them:
		-- this tick notices and repaints every action.
		local attack = attackName()
		if attack ~= lastAttack then
			lastAttack = attack
			watch.refresh()
		end
		local rows = Session.json(folder, "Scores") or {}
		local carrier = folder:GetAttribute("Carrier")
		local endsAt = folder:GetAttribute("PhaseEndsAt")
		local hud = KeepHudView.build(
			rows,
			Session.player.UserId,
			if typeof(carrier) == "number" then carrier else 0,
			fuseStage(),
			if typeof(endsAt) == "number" then endsAt - Session.serverNow() else 0,
			nameOf
		)
		clock.Text = hud.timer
		local scoreText = hud.you.score -- the score alone: Keep has no target (timer-based)
		if scoreText ~= youScore.Text then
			youScore.Text = scoreText
			if hud.you.value > lastScore and lastScore >= 0 then
				Motion.squash(you.holder) -- score gain: a tiny squash, never a flash
			end
			lastScore = hud.you.value
		end
		local leaderKey = if hud.leader
			then hud.leader.label .. hud.leader.name .. hud.leader.score
			else ""
		if leaderKey ~= lastLeader then
			local changedHands = hud.leader ~= nil
				and lastLeader ~= ""
				and lastLeader ~= UNDRAWN
				and not string.find(lastLeader, hud.leader.name, 1, true)
			lastLeader = leaderKey
			local function swap()
				if hud.leader then
					leaderLabel.Text = string.upper(hud.leader.label)
					leaderLabel.TextColor3 = if hud.leader.isMe
						then Theme.state.focus
						else Theme.text.onNightSecondary
					leaderLine.Text = hud.leader.name .. "  " .. hud.leader.score
				else
					leaderLabel.Text = "LEADER"
					leaderLine.Text = "—"
				end
			end
			if changedHands then
				Motion.flip(leaderLine, swap)
			else
				swap()
			end
		end
		if hud.carrying ~= carrying then
			carrying = hud.carrying
			placeSlips()
		end
		local o = hud.objective
		objectiveText.Text = o.text
		objectiveText.TextColor3 = if o.kind == "loose"
			then Theme.text.onNight
			else Theme.accent.objective
		fuse.Visible = o.fuse.stage > 0
		setFuse(o.fuse.stage, o.fuse.word)
		-- Stage 3 is urgent but calm: the plaque edge turns warning; no flashing.
		objective.setEdge(if o.fuse.urgent then Theme.state.danger else Theme.line.moon, 2)
		-- Grab ↔ THROW follows the body's own (predicted) carry through ActionWatch, not this tick.
		local event = KeepHudView.tipEvent(lastObjective, o)
		lastObjective = o
		if event then
			showTip(event)
		end
	end

	local scores = folder:FindFirstChild("Scores")
	if scores and scores:IsA("StringValue") then
		local connection = scores.Changed:Connect(update)
		table.insert(cleanups, function()
			connection:Disconnect()
		end)
	end
	local carrierConnection = folder:GetAttributeChangedSignal("Carrier"):Connect(update)
	table.insert(cleanups, function()
		carrierConnection:Disconnect()
	end)
	task.spawn(function()
		while alive do
			update()
			task.wait(0.25)
		end
	end)

	local function destroy()
		alive = false
		clearActions()
		for _, cleanup in cleanups do
			cleanup()
		end
		frame:Destroy()
	end
	local function setSections(strip: boolean, objectiveOn: boolean)
		you.holder.Visible = strip
		timer.holder.Visible = strip
		leader.holder.Visible = strip
		objective.holder.Visible = objectiveOn
	end
	return { frame = frame, destroy = destroy, enableChoice = nil, setSections = setSections }
end

return KeepHud
