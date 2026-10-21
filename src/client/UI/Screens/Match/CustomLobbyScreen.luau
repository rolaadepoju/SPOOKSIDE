--!strict
-- The Custom Match lobby (docs/modes/CUSTOM_MATCHES.md): the match screens' "waiting" view on a
-- Custom's Match server (Screens/MatchScreens mounts it while MatchState.MatchType is "Custom"
-- and the phase is Waiting), before the first round and again between rounds. A night sheet with
-- the code to share, the roster (HOST badge, you), the settings (mode, map, player limit, length:
-- the host picks, everyone else reads), the mode's one-line rules and real start minimum, and
-- START (host only) / LEAVE.
--
-- Everything shown is the server's (custom.lobby snapshot on open, then the "customLobby" pushes;
-- the mode and map choices come from custom.options, the same rule the server enforces). The
-- host's changes are requests the server validates (custom.settings, custom.start). Nothing runs
-- per frame: the sheet rebuilds only when a new lobby view arrives.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MapCatalog"))
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local CustomView = require(Shared:WaitForChild("UX"):WaitForChild("CustomView"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local TravelCard = require(script.Parent.Parent.TravelCard)

local CustomLobbyScreen = {}

CustomLobbyScreen.TOPIC = "customLobby"
CustomLobbyScreen.SETTINGS_DEBOUNCE = 0.4 -- seconds after the last +/- before the limit is sent
CustomLobbyScreen.WARNING_REFRESH = 5 -- seconds between refreshes of the idle closeout line
-- Below this canvas width a centred sheet meets the docked chat window, so it keeps right.
CustomLobbyScreen.CHAT_CLEAR_WIDTH = 1400

-- The match screens' mounted view shape (Screens/MatchScreens); a lobby has no result choice.
export type Mounted = { frame: Frame, destroy: () -> (), enableChoice: (() -> ())? }

local latest: any = nil -- the newest lobby view from the server
local onView: ((any) -> ())? = nil -- the mounted sheet's renderer
local listening = false
local options: any = nil -- custom.options: every mode with its maps and lengths (server rules)
-- The results' CHANGE MODE / CHANGE MAP: which setting the reopened lobby puts focus on.
local focusWanted: ("mode" | "map")? = nil

-- Called by the results (Screens/Match/Postmatch) as the host reopens the lobby.
function CustomLobbyScreen.focusNext(kind: "mode" | "map")
	focusWanted = kind
end

-- The newest session view (nil before the first): the results read the host seat from it.
function CustomLobbyScreen.latestView(): any
	return latest
end

local function listen(): ()
	if listening then
		return
	end
	listening = true
	Session.on(CustomLobbyScreen.TOPIC, function(view: any)
		if typeof(view) ~= "table" then
			return
		end
		latest = view
		local render = onView
		if render then
			render(view)
		end
	end)
end

-- Starts following the session's pushes before the lobby first mounts (the results need the host
-- seat after every round, also on a server whose lobby view was never open).
CustomLobbyScreen.listen = listen

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "A monster"
end

local function mapName(mapId: string): string
	local def = MapCatalog.get(mapId)
	return if def then def.displayName else mapId
end

local function modeName(modeId: string): string
	local def = ModeCatalog.get(modeId)
	return if def then def.displayName else modeId
end

local function label(parent: Instance, text: string, role: any, order: number, color: Color3?)
	return Type.label({
		parent = parent,
		text = text,
		role = role,
		color = color or Theme.text.onNight,
		wrap = true,
		box = UDim2.new(1, -16, 0, 0),
		order = order,
	})
end

function CustomLobbyScreen.mount(root: Frame, settingsSeal: (Frame) -> ()): Mounted
	listen()
	local frame = Instance.new("Frame")
	frame.Name = "CustomLobby"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = root
	settingsSeal(frame)
	-- A pointer screen: the open modal frees the cursor from the shoulder camera's centre lock
	-- (Gameplay/CameraPolicy). Without it a keyboard-and-mouse host could not press START (live
	-- check 2026-10-18: every click went to the screen centre).
	Kit.openModal("customLobby", nil, frame)

	local canvas = Kit.canvas(root)
	local width = math.min(720, canvas.w - 32)
	local height = math.min(620, canvas.h - 48)
	-- Roblox's chat window docks top-left and a lobby is where friends talk: on a narrow screen the
	-- sheet keeps to the right so chat never covers the settings or START (live DEV check,
	-- 2026-10-21: the chat window took the clicks meant for Short and START).
	local keepRight = canvas.w < CustomLobbyScreen.CHAT_CLEAR_WIDTH
	local sheet = Shapes.new({
		kind = "sheet",
		material = "night",
		parent = frame,
		size = UDim2.fromOffset(width, height),
		position = if keepRight then UDim2.new(1, -16, 0.5, 0) else UDim2.fromScale(0.5, 0.5),
		anchor = if keepRight then Vector2.new(1, 0.5) else Vector2.new(0.5, 0.5),
		name = "Sheet",
		plate = "night",
		padding = 24,
		zIndex = 10,
	})
	sheet.setFill(Theme.surface.night, Theme.alpha.nightSheet)
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Size = UDim2.fromScale(1, 1)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Theme.text.onNightSecondary
	body.Selectable = false
	body.Parent = sheet.content

	local alive = true
	local message = "" -- the last refusal, shown until the next view
	local pendingLimit: number? = nil
	local limitToken = 0

	local function ask(intent: string, payload: { [string]: any })
		task.spawn(function()
			local result = Session.request(intent, payload)
			if not alive then
				return
			end
			if result.ok then
				message = ""
				latest = result.data
			else
				message = CustomView.errorText(result.code)
			end
			local render = onView
			if render and latest then
				render(latest)
			end
		end)
	end

	local function render(view: any)
		if not alive then
			return
		end
		-- Keep a controller's place across the rebuild: every control's hit area sits in a holder
		-- with a stable name (Start, Leave, Length_short, Plus…).
		local selected = GuiService.SelectedObject
		local holderOf = selected and selected.Parent
		local keep = if selected
				and holderOf
				and selected:IsDescendantOf(body)
			then holderOf.Name
			else nil
		for _, child in body:GetChildren() do
			child:Destroy()
		end
		Pieces.list(body, 10, false).VerticalAlignment = Enum.VerticalAlignment.Top
		local lobby = CustomView.lobby(
			view,
			Session.player.UserId,
			nameOf,
			mapName,
			modeName,
			Session.serverNow()
		)
		local picks = CustomView.create(options, lobby.mapId, view.duration, lobby.modeId)
		local wanted: GuiObject? = nil

		label(
			body,
			"Custom game · share this code",
			Theme.type.kicker,
			1,
			Theme.text.onNightSecondary
		)
		label(body, lobby.code, Theme.type.hero, 2)

		label(body, lobby.count, Theme.type.section, 3, Theme.text.onNightSecondary)
		for index, row in lobby.roster do
			local line = Instance.new("Frame")
			line.Name = "Player" .. index
			line.BackgroundTransparency = 1
			line.Size = UDim2.new(1, -16, 0, 34)
			line.LayoutOrder = 100 + index
			line.Parent = body
			Pieces.list(line, 10, true)
			Type.label({
				parent = line,
				text = row.name .. (if row.you then " (you)" else ""),
				role = Theme.type.body,
				color = Theme.text.onNight,
				box = UDim2.new(0, 360, 1, 0),
				order = 1,
			})
			if row.host then
				Type.label({
					parent = line,
					text = "Host",
					role = Theme.type.kicker,
					color = Theme.state.focus,
					box = UDim2.new(0, 80, 1, 0),
					order = 2,
					name = "HostBadge",
				})
			end
		end

		label(body, "Settings", Theme.type.section, 190, Theme.text.onNightSecondary)
		local start: Controls.Button? = nil
		-- A row of choice buttons (mode or map); the selected one is lit. Returns the lit button.
		local function choiceRow(
			name: string,
			order: number,
			choices: { CustomView.Choice },
			buttonWidth: number,
			send: (string) -> { [string]: any }
		): GuiObject?
			local holder = Instance.new("Frame")
			holder.Name = name
			holder.BackgroundTransparency = 1
			holder.Size = UDim2.new(1, -16, 0, 48)
			holder.LayoutOrder = order
			holder.Parent = body
			Pieces.list(holder, 10, true)
			local lit: GuiObject? = nil
			for index, choice in choices do
				local button = Controls.button({
					parent = holder,
					text = choice.label,
					style = if choice.selected then "candle" else "paper",
					size = UDim2.fromOffset(buttonWidth, 44),
					small = true,
					order = index,
					name = name .. "_" .. choice.id,
					onClick = function()
						if not choice.selected then
							ask("custom.settings", send(choice.id))
						end
					end,
				})
				if choice.selected then
					lit = button.button
				end
			end
			return lit
		end
		if lobby.editable and #picks.modes > 0 then
			local modeButton = choiceRow("Modes", 191, picks.modes, 250, function(id: string)
				return { modeId = id }
			end)
			local mapButton = choiceRow("Maps", 192, picks.maps, 220, function(id: string)
				return { mapId = id }
			end)
			wanted = if focusWanted == "mode"
				then modeButton
				elseif focusWanted == "map" then mapButton
				else nil
		else
			label(body, "Mode: " .. lobby.mode, Theme.type.body, 191)
			label(body, "Map: " .. lobby.map, Theme.type.body, 192)
		end
		focusWanted = nil
		label(body, lobby.rules, Theme.type.caption, 193, Theme.text.onNightSecondary)
		if lobby.editable then
			local limit = Controls.stepper({
				parent = body,
				label = "Player limit",
				value = tonumber(view.maxPlayers) or 2,
				min = tonumber(view.limitMin) or 2,
				max = tonumber(view.limitMax) or 16,
				step = 1,
				format = function(value: number): string
					return string.format("%d", value)
				end,
				order = 201,
				onChange = function(value: number)
					pendingLimit = value
					limitToken += 1
					local token = limitToken
					task.delay(CustomLobbyScreen.SETTINGS_DEBOUNCE, function()
						if alive and token == limitToken and pendingLimit then
							local send = pendingLimit
							pendingLimit = nil
							ask("custom.settings", { maxPlayers = send })
						end
					end)
				end,
			})
			limit.holder.Name = "Limit"
			local lengths = Instance.new("Frame")
			lengths.Name = "Lengths"
			lengths.BackgroundTransparency = 1
			lengths.Size = UDim2.new(1, -16, 0, 48)
			lengths.LayoutOrder = 202
			lengths.Parent = body
			Pieces.list(lengths, 10, true)
			-- The mode's own lengths ("Standard · 8:00" in Capture); plain names until options load.
			local presets: { CustomView.Choice } = picks.durations
			if #presets == 0 then
				for _, id in { "short", "standard", "long" } do
					local name = string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2)
					table.insert(presets, { id = id, label = name, selected = view.duration == id })
				end
			end
			for index, preset in presets do
				Controls.button({
					parent = lengths,
					text = preset.label,
					style = if preset.selected then "candle" else "paper",
					size = UDim2.fromOffset(190, 44),
					small = true,
					order = index,
					name = "Length_" .. preset.id,
					onClick = function()
						ask("custom.settings", { duration = preset.id })
					end,
				})
			end
			label(
				body,
				"Length: " .. lobby.length,
				Theme.type.caption,
				203,
				Theme.text.onNightSecondary
			)
		else
			label(body, "Player limit: " .. lobby.limit, Theme.type.body, 201)
			label(body, "Length: " .. lobby.length, Theme.type.body, 202)
		end
		label(body, CustomView.NO_PROGRESS, Theme.type.caption, 205, Theme.text.onNightSecondary)
		label(
			body,
			if message ~= "" then message else lobby.warning or lobby.status,
			Theme.type.body,
			206
		).FontFace =
			Theme.font.uiBold

		local actions = Instance.new("Frame")
		actions.Name = "Actions"
		actions.BackgroundTransparency = 1
		actions.Size = UDim2.new(1, -16, 0, 64)
		actions.LayoutOrder = 207
		actions.Parent = body
		Pieces.list(actions, 12, true)
		if lobby.start.visible then
			start = Controls.button({
				parent = actions,
				text = "Start",
				style = "candle",
				display = true,
				size = UDim2.fromOffset(220, 60),
				order = 1,
				name = "Start",
				glyph = "confirm",
				onClick = function()
					ask("custom.start", {})
				end,
			})
			local button = start :: Controls.Button
			button.setEnabled(lobby.start.enabled)
		end
		local leave = Controls.button({
			parent = actions,
			text = "Leave",
			style = "quiet",
			size = UDim2.fromOffset(160, 60),
			order = 2,
			name = "Leave",
			glyph = "back",
			onClick = function()
				local result = Session.request("custom.leave", {})
				if result.ok then
					TravelCard.show(TravelCard.LINES.RETURN_SOCIAL)
				elseif alive then
					message = CustomView.errorText(result.code)
					render(latest or view)
				end
			end,
		})
		if lobby.start.hint ~= "" and start then
			label(actions, lobby.start.hint, Theme.type.caption, 3, Theme.text.onNightSecondary).Size =
				UDim2.fromOffset(200, 60)
		end

		-- Controller: back to where they were, else START (host) or LEAVE.
		local holder = if keep then body:FindFirstChild(keep, true) else nil
		local again = if holder then holder:FindFirstChildWhichIsA("GuiButton") else nil
		if wanted then
			Focus.start(wanted) -- CHANGE MODE / CHANGE MAP from the results
		elseif again and again.Selectable then
			Focus.start(again)
		elseif keep or not selected then
			Focus.start(if start then start.button else leave.button)
		end
		-- The idle closeout counts down: refresh its line now and then while it shows.
		if lobby.warning then
			task.delay(CustomLobbyScreen.WARNING_REFRESH, function()
				if alive and latest == view and onView == render then
					render(view)
				end
			end)
		end
	end

	onView = render
	if latest then
		render(latest)
	else
		label(body, "Loading…", Theme.type.body, 1)
	end
	task.spawn(function()
		if not options then
			local answer = Session.request("custom.options", {})
			if answer.ok then
				options = answer.data
			end
		end
		local result = Session.request("custom.lobby", {})
		if alive and result.ok then
			latest = result.data
			render(result.data)
		elseif alive and latest then
			render(latest) -- the mode and map choices arrived
		end
	end)

	return {
		frame = frame,
		destroy = function()
			alive = false
			if onView == render then
				onView = nil
			end
			Kit.closeModal("customLobby")
			frame:Destroy()
		end,
		enableChoice = nil,
	}
end

return CustomLobbyScreen
