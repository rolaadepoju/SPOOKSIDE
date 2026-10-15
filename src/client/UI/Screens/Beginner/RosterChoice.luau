--!strict
-- The launch roster's unlock choice, interim screen (Beginner places and local test places;
-- docs/architecture/HUB_AND_BEGINNER.md §3.1). The Yard's Monster Hall doors will present the Level
-- 2 and Level 3 choices physically; until that world exists this night sheet does: the monsters on
-- offer as doorway cards (live portraits), one line about each, and one candle button that names
-- the choice ("Unlock Witch"). Hover or focus previews, a click / A / tap picks a card, the button
-- sends it (Platform/RosterClient.choose → roster.choose); the server decides and records it. No
-- extra confirmation: the button names exactly what it does. "Later" closes it (the choice stays
-- open, persists across disconnects and the screen offers it again); the starter cannot wait.
--
-- Words: UX/RosterView.choice. The server's published roster says what is on offer and whether it
-- can be chosen now (never while the player's round is in play).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MonsterCatalog"))
local UX = Shared:WaitForChild("UX")
local MonsterSelectView = require(UX:WaitForChild("MonsterSelectView"))
local RosterView = require(UX:WaitForChild("RosterView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local RosterClient = require(UI.Parent:WaitForChild("Platform"):WaitForChild("RosterClient"))
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Feel = require(Ink.Feel)
local Motion = require(Ink.Motion)
local AudioPlayer = require(UI.Parent.Presentation.Audio.AudioPlayer)

local RosterChoice = {}

export type Mounted = {
	frame: Frame,
	key: string, -- the open choice it shows ("starter", "level2", "level3")
	setAvailable: (boolean) -> (),
	destroy: () -> (),
}

local MODAL = "rosterChoice"

-- Opens the sheet for `screen` over `root`. `onClosed(chosen)` runs once when it closes (chosen:
-- the monster the server unlocked, or nil for Later).
function RosterChoice.mount(
	root: Frame,
	screen: RosterView.ChoiceScreen,
	key: string,
	onClosed: (string?) -> ()
): Mounted
	local layer = Instance.new("Frame")
	layer.Name = "RosterChoice"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = 60
	layer.Parent = root
	local scrim = Kit.backdrop(layer, Theme.alpha.scrimMenu)
	local sheet = Shapes.new({
		kind = "sheet",
		material = "night",
		parent = layer,
		size = UDim2.fromOffset(980, 600),
		name = "Sheet",
		plate = "night",
		padding = 24,
	})
	sheet.setFill(Theme.surface.night, Theme.alpha.nightSheet)
	local content = sheet.content
	Type.label({
		parent = content,
		text = screen.kicker,
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 18),
	})
	Type.label({
		parent = content,
		text = screen.title,
		role = Theme.type.title,
		color = Theme.palette.candleBright,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 52),
		position = UDim2.fromOffset(0, 20),
		scaled = true,
		shadow = true,
	})
	Type.label({
		parent = content,
		text = screen.line,
		role = Theme.type.body,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 24),
		position = UDim2.fromOffset(0, 76),
		wrap = true,
	})
	local row = Instance.new("Frame")
	row.Name = "Options"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 270)
	-- Anchored top-centre: the UIScale below shrinks the row about its anchor, so the cards stay
	-- centred on narrow screens (top-left, they drifted left on a phone).
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, 112)
	row.Parent = content
	Pieces.list(row, 28, true, Enum.HorizontalAlignment.Center).VerticalAlignment =
		Enum.VerticalAlignment.Top
	local shrink = Instance.new("UIScale")
	shrink.Parent = row
	local detail = Type.label({
		parent = content,
		text = "",
		role = Theme.type.body,
		color = Theme.text.onNight,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, -32, 0, 44),
		position = UDim2.new(0, 16, 1, -136),
		wrap = true,
		name = "Detail",
	})

	local alive = true
	local available = screen.available
	local chosen: string? = nil
	local sending = false
	local marks: { [string]: Frame } = {}
	local hits: { [string]: TextButton } = {}
	local confirm: Controls.Button

	local function close(result: string?)
		if not alive then
			return
		end
		alive = false
		Kit.closeModal(MODAL)
		Motion.dismiss(layer, sheet.holder, "rosterChoice", scrim)
		onClosed(result)
	end

	local function describe(id: string)
		local def = MonsterCatalog.get(id)
		local attack = MonsterSelectView.attack(id)
		if def then
			detail.Text = string.format(
				"%s, %s.%s",
				def.displayName,
				string.lower(def.title),
				if attack then string.format("  %s: %s", attack.name, attack.line) else ""
			)
		end
	end

	local function refreshConfirm()
		local def = chosen and MonsterCatalog.get(chosen)
		if not available then
			confirm.setText("After this round")
			confirm.setEnabled(false)
		elseif def then
			confirm.setText(RosterView.confirmText(screen.kind, def.displayName))
			confirm.setEnabled(true)
		else
			confirm.setText("Pick a monster")
			confirm.setEnabled(false)
		end
	end

	local function pick(id: string)
		chosen = id
		for markId, mark in marks do
			mark.Visible = markId == id
		end
		describe(id)
		refreshConfirm()
	end

	for index, option in screen.options do
		local id = option.id
		local card = Pieces.doorway({
			parent = row,
			monsterId = id,
			name = option.name,
			size = UDim2.fromOffset(180, 262),
			order = index,
			tilt = ({ -1.2, 0.8, -0.6, 1 })[index] or 0,
		})
		-- The picked card's candle edge (a frame of its own, so picking never redraws portraits).
		local mark = Instance.new("Frame")
		mark.Name = "Picked"
		mark.BackgroundTransparency = 1
		mark.Size = UDim2.new(1, 8, 1, 8)
		mark.Position = UDim2.fromOffset(-4, -4)
		mark.Visible = false
		mark.ZIndex = 9
		mark:SetAttribute("TempArt", "rosterPick")
		local edge = Instance.new("UIStroke")
		edge.Color = Theme.state.selected
		edge.Thickness = 3
		edge.Parent = mark
		mark.Parent = card.holder
		marks[id] = mark
		local hit = Instance.new("TextButton")
		hit.Name = "Option"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 10
		hit.Parent = card.holder
		Focus.prepare(hit)
		Feel.wire({ hit = hit, holder = card.holder, shape = card, straighten = true })
		hits[id] = hit
		-- Hover and focus describe a monster; a click, A or a tap picks it.
		hit.MouseEnter:Connect(function()
			describe(id)
		end)
		hit.SelectionGained:Connect(function()
			describe(id)
		end)
		hit.Activated:Connect(function()
			pick(id)
		end)
	end

	confirm = Controls.button({
		parent = content,
		text = "Pick a monster",
		style = "candle",
		size = UDim2.fromOffset(320, 60),
		position = UDim2.new(0.5, if screen.kind == "starter" then 0 else 90, 1, -76),
		anchor = Vector2.new(0.5, 0),
		glyph = "confirm",
		name = "Confirm",
		onClick = function()
			local id = chosen
			if not id or sending or not available then
				return
			end
			sending = true
			task.spawn(function()
				local result = RosterClient.choose(id)
				sending = false
				if result.ok then
					AudioPlayer.play("Roster_Unlock") -- the server unlocked it (silent until approved)
					close(id)
				elseif alive then
					Pieces.toast(layer, "error", SliceViews.errorText(result.code))
				end
			end)
		end,
	})
	local later: Controls.Button? = nil
	if screen.kind ~= "starter" then
		later = Controls.button({
			parent = content,
			text = "Later",
			style = "quiet",
			small = true,
			size = UDim2.fromOffset(160, 52),
			position = UDim2.new(0.5, -170, 1, -72),
			anchor = Vector2.new(0.5, 0),
			glyph = "back",
			name = "Later",
			onClick = function()
				close(nil)
			end,
		})
	end
	local waitLine = Type.label({
		parent = content,
		text = screen.waitLine or "",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		align = Enum.TextXAlignment.Center,
		box = UDim2.new(1, 0, 0, 18),
		position = UDim2.new(0, 0, 1, -14),
		name = "Wait",
	})

	Kit.layout(root, layer, function(canvas)
		local w = math.min(980, canvas.w - 48)
		local h = math.min(600, canvas.h - 32)
		sheet.holder.AnchorPoint = Vector2.new(0.5, 0.5)
		sheet.holder.Position = UDim2.fromOffset(canvas.w / 2, canvas.h / 2)
		sheet.holder.Size = UDim2.fromOffset(w, h)
		local needed = #screen.options * 180 + (#screen.options - 1) * 28
		shrink.Scale = math.clamp(math.min((w - 48) / needed, (h - 300) / 262), 0.5, 1)
	end)
	Kit.openModal(
		MODAL,
		if later
			then function()
				close(nil)
			end
			else nil,
		layer
	)
	sheet.holder.Rotation = -0.6
	Motion.panelIn(sheet.holder, "rosterChoice")
	refreshConfirm()
	local first = screen.options[1]
	if first then
		describe(first.id)
		local hit = hits[first.id]
		if hit then
			Focus.start(hit)
		end
	end

	return {
		frame = layer,
		key = key,
		setAvailable = function(now: boolean)
			if now ~= available and alive then
				available = now
				waitLine.Text = if now then "" else "Finish this round, then choose."
				refreshConfirm()
			end
		end,
		destroy = function()
			if alive then
				alive = false
				Kit.closeModal(MODAL)
				Motion.dismiss(layer, sheet.holder, "rosterChoice", scrim)
			end
		end,
	}
end

return RosterChoice
