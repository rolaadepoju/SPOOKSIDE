--!strict
-- The Hub's CUSTOM book (docs/modes/CUSTOM_MATCHES.md), reached from PLAY's mode card (CASUAL ·
-- RANKED · CUSTOM, Screens/Hub/ModePicker; hidden while Custom Matches are off). It has two halves:
--
--   JOIN    a code box (6 characters, typed on a keyboard, a phone's on-screen keyboard or a
--           controller's virtual keyboard: select the box and press A) and JOIN
--   CREATE  the mode, the map (only maps the Match place runs for that mode, from custom.options:
--           Capture offers Last Train only), the mode's own length presets and the player limit,
--           with the mode's one-line rules and real start minimum, then CREATE: the host goes to
--           their own lobby (where mode and map can still change between rounds)
--
-- Every answer comes from the server (custom.options, custom.create, custom.join); the client
-- only sends the code text or the picks. The trip itself shows the travel card from the staging
-- push (Screens/TravelCard), never copy here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomView = require(Shared:WaitForChild("UX"):WaitForChild("CustomView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)

local CustomPanel = {}

local function section(parent: Instance, text: string, order: number)
	Type.label({
		parent = parent,
		text = text,
		role = Theme.type.section,
		color = Theme.text.onNightSecondary,
		order = order,
	})
end

local function row(parent: Instance, order: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Row" .. order
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, -8, 0, height)
	frame.LayoutOrder = order
	frame.Parent = parent
	Pieces.list(frame, 10, true)
	return frame
end

export type Hooks = {
	close: () -> (),
}

-- Fills the Hub book's body (Screens/Hub/Books owns the sheet, the close seal and the modal).
function CustomPanel.fill(body: ScrollingFrame, close: TextButton, hooks: Hooks)
	Pieces.list(body, 12, false).VerticalAlignment = Enum.VerticalAlignment.Top
	local busy = false
	local joinCode: () -> ()
	local createGame: () -> ()

	-- JOIN -------------------------------------------------------------------------------------
	section(body, "Join with a code", 1)
	local joinRow = row(body, 2, 60)
	local slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = joinRow,
		size = UDim2.fromOffset(260, 56),
		name = "CodeSlip",
		plate = "s",
		order = 1,
	})
	local box = Instance.new("TextBox")
	box.Name = "Code"
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Size = UDim2.fromScale(1, 1)
	box.ClearTextOnFocus = false
	box.MultiLine = false
	box.TextXAlignment = Enum.TextXAlignment.Center
	box.FontFace = Theme.font.uiHeavy
	box.TextSize = 28
	box.TextColor3 = Theme.text.onPaper
	box.PlaceholderColor3 = Theme.text.onPaperMuted
	box.PlaceholderText = "CODE"
	box.Text = ""
	box.ZIndex = 4
	box.Parent = slip.content
	Focus.prepare(box)
	local join = Controls.button({
		parent = joinRow,
		text = "Join",
		style = "candle",
		size = UDim2.fromOffset(160, 56),
		order = 2,
		glyph = "confirm",
		onClick = function()
			joinCode()
		end,
	})
	local hint = Type.label({
		parent = body,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, -16, 0, 20),
		order = 3,
		name = "Hint",
	})
	local function showEntry()
		local entry = CustomView.codeEntry(box.Text)
		hint.Text = entry.hint
		join.setEnabled(entry.ready and not busy)
	end
	-- Keep only code characters as they are typed (upper case, at most six).
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = CustomView.sanitizeInput(box.Text)
		if clean ~= box.Text then
			box.Text = clean
			box.CursorPosition = #clean + 1
			return
		end
		showEntry()
	end)

	local status = Type.label({
		parent = body,
		text = "",
		role = Theme.type.body,
		color = Theme.text.onNight,
		wrap = true,
		box = UDim2.new(1, -16, 0, 0),
		order = 4,
		name = "Status",
	})
	status.FontFace = Theme.font.uiBold

	function joinCode()
		local entry = CustomView.codeEntry(box.Text)
		if busy or not entry.code then
			return
		end
		busy = true
		showEntry()
		status.Text = "Joining…"
		local result = Session.request("custom.join", { code = entry.code })
		busy = false
		if result.ok then
			hooks.close() -- the travel card takes over
			return
		end
		status.Text = CustomView.errorText(result.code)
		showEntry()
	end
	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			joinCode()
		end
	end)

	-- CREATE -----------------------------------------------------------------------------------
	section(body, "Create a game", 10)
	local picks = {
		modeId = nil :: string?,
		mapId = nil :: string?,
		durationId = "standard",
		maxPlayers = 8,
	}
	local options: any = nil
	local modeRow = row(body, 11, 48)
	local mapRow = row(body, 12, 48)
	local lengthRow = row(body, 13, 48)
	local rules = Type.label({
		parent = body,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, -16, 0, 20),
		order = 14,
		name = "Rules",
	})
	-- The player limit follows the mode's own range (Capture: 4-16), so it is rebuilt with it.
	local limit: Controls.Row? = nil
	local limitRange = ""
	local function buildLimit(low: number, high: number)
		local range = low .. "-" .. high
		if limit and range == limitRange then
			return
		end
		if limit then
			limit.holder:Destroy()
		end
		limitRange = range
		picks.maxPlayers = math.clamp(picks.maxPlayers, low, high)
		limit = Controls.stepper({
			parent = body,
			label = "Player limit",
			value = picks.maxPlayers,
			min = low,
			max = high,
			step = 1,
			format = function(value: number): string
				return string.format("%d", value)
			end,
			order = 15,
			onChange = function(value: number)
				picks.maxPlayers = value
			end,
		})
	end
	buildLimit(2, 16)
	local create = Controls.button({
		parent = body,
		text = "Create",
		style = "candle",
		size = UDim2.fromOffset(240, 56),
		order = 16,
		onClick = function()
			createGame()
		end,
	})
	create.setEnabled(false)
	Type.label({
		parent = body,
		text = CustomView.NO_PROGRESS,
		role = Theme.type.caption,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, -16, 0, 20),
		order = 17,
	})

	local choiceButtons: { Controls.Button } = {}
	local function renderChoices()
		for _, button in choiceButtons do
			button.holder:Destroy()
		end
		table.clear(choiceButtons)
		local view = CustomView.create(options, picks.mapId, picks.durationId, picks.modeId)
		picks.modeId = view.modeId
		-- A map the new mode does not play here falls back to the mode's first map.
		local mapOk = false
		for _, choice in view.maps do
			mapOk = mapOk or choice.id == picks.mapId
		end
		if not mapOk and #view.maps > 0 then
			picks.mapId = view.maps[1].id
			view = CustomView.create(options, picks.mapId, picks.durationId, picks.modeId)
		end
		for index, choice in view.modes do
			table.insert(
				choiceButtons,
				Controls.button({
					parent = modeRow,
					text = choice.label,
					style = if choice.selected then "candle" else "paper",
					size = UDim2.fromOffset(260, 44),
					small = true,
					order = index,
					onClick = function()
						picks.modeId = choice.id
						renderChoices()
					end,
				})
			)
		end
		rules.Text = view.rules
		buildLimit(view.limitMin, view.limitMax)
		for index, choice in view.maps do
			table.insert(
				choiceButtons,
				Controls.button({
					parent = mapRow,
					text = choice.label,
					style = if choice.selected then "candle" else "paper",
					size = UDim2.fromOffset(240, 44),
					small = true,
					order = index,
					onClick = function()
						picks.mapId = choice.id
						renderChoices()
					end,
				})
			)
		end
		for index, choice in view.durations do
			table.insert(
				choiceButtons,
				Controls.button({
					parent = lengthRow,
					text = choice.label,
					style = if choice.selected then "candle" else "paper",
					size = UDim2.fromOffset(190, 44),
					small = true,
					order = index,
					onClick = function()
						picks.durationId = choice.id
						renderChoices()
					end,
				})
			)
		end
		create.setEnabled(view.open and picks.mapId ~= nil and not busy)
		if view.note then
			status.Text = view.note
		end
	end

	function createGame()
		if busy or not options or not picks.mapId then
			return
		end
		local mode = CustomView.modeOption(options, picks.modeId)
		local seconds: number? = nil
		for _, preset in if mode then mode.durations else {} do
			if preset.id == picks.durationId then
				seconds = preset.seconds
			end
		end
		busy = true
		create.setEnabled(false)
		status.Text = "Setting up your game…"
		local result = Session.request("custom.create", {
			config = {
				modeId = if mode then mode.id or options.modeId else options.modeId,
				mapId = picks.mapId,
				maxPlayers = picks.maxPlayers,
				roundTime = seconds,
			},
		})
		busy = false
		if not result.ok then
			status.Text = CustomView.errorText(result.code)
			renderChoices()
			return
		end
		local data = result.data or {}
		if data.travelling then
			hooks.close() -- the travel card takes over
			return
		end
		-- The game exists but the trip did not start: the code is theirs to JOIN.
		box.Text = CustomView.sanitizeInput(tostring(data.code or ""))
		status.Text = string.format("Your code is %s. Press JOIN to go in.", tostring(data.display))
		renderChoices()
	end

	-- Controller: the panel contract (close above, the body a group); focus starts on the code
	-- box, where A opens the virtual keyboard.
	Focus.apply("HUB-PANEL", { close = close, content = body })
	Focus.start(box)
	showEntry()
	status.Text = "Loading…"
	task.spawn(function()
		local result = Session.request("custom.options", {})
		if not body.Parent then
			return
		end
		if result.ok then
			options = result.data
			status.Text = ""
			picks.modeId = if options then options.modeId else nil -- the default mode first
			local first = options and options.maps and options.maps[1]
			picks.mapId = if first then first.id else nil
		else
			status.Text = CustomView.errorText(result.code)
		end
		renderChoices()
	end)
end

return CustomPanel
