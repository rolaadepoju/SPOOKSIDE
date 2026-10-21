--!strict
-- The Hub's Ranked book (docs/architecture/RANKED_SYSTEM.md §6): the player's badge and rank (or
-- UNRANKED with placements n / 5), progress through the division, the season, QUEUE / CANCEL with
-- the time in queue, and, while Ranked is locked, the server's eligibility checklist. Built from
-- UX/RankedView over query.hub and the "queue" pushes; QUEUE and CANCEL are intents the server
-- validates (ranked.queue / ranked.cancel). The trip itself is Screens/TravelCard's (staging
-- pushes): this panel never says anything about travel.
--
-- Mounted by Screens/Hub/Books (the Ranked tab) into the book's scrolling body. Text-only ink badge
-- until the badge art is uploaded (RankedView.BADGES).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local RankedView = require(UX:WaitForChild("RankedView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))

local UI = script.Parent.Parent.Parent
local Theme = require(UI.Theme)
local Session = require(UI.Session)
local Ink = UI:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Icons = require(Ink.Icons)

local RankedPanel = {}

export type Hooks = {
	state: () -> { [string]: any }?,
	refresh: () -> (),
	toast: (kind: Pieces.ToastKind, text: string) -> (),
}

export type Mounted = {
	focus: GuiObject?, -- the QUEUE / CANCEL button (controller start)
	destroy: () -> (),
}

-- The latest queue push seen on this client (searching starts and stops between hub refreshes).
-- Cleared once the hub snapshot agrees, so a stale push never outlives the server's view.
local latestQueue: { [string]: any }? = nil
local listening = false
local listeners: { [number]: () -> () } = {}
local nextListener = 0

local function listen()
	if listening then
		return
	end
	listening = true
	Session.on("queue", function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		latestQueue = data
		for _, fn in table.clone(listeners) do
			task.spawn(fn)
		end
	end)
end

-- The ink badge: the rank's mark on a paper plaque, or the uploaded art when it exists.
local function badge(parent: Instance, view: RankedView.Badge, size: number): GuiObject
	local shape = Shapes.new({
		kind = "plaque",
		material = "paperRaised",
		parent = parent,
		size = UDim2.fromOffset(size, size),
		name = "Badge",
		plate = "m",
		padding = 6,
		tilt = -2,
	})
	local image = view.image
	if image then
		local art = Instance.new("ImageLabel")
		art.Name = "BadgeArt"
		art.BackgroundTransparency = 1
		art.Size = UDim2.fromScale(1, 1)
		art.Image = image
		art.ScaleType = Enum.ScaleType.Fit
		art.Parent = shape.content
	else
		Type.label({
			parent = shape.content,
			text = view.short,
			role = Theme.type.rank,
			size = math.floor(size * 0.38),
			color = Theme.text.onPaper,
			align = Enum.TextXAlignment.Center,
			alignY = Enum.TextYAlignment.Center,
			box = UDim2.fromScale(1, 1),
			name = "Mark",
		})
	end
	return shape.holder
end

-- The same badge for other books (the Profile book's Ranked line).
RankedPanel.badge = badge

local function checklist(body: Instance, lines: { { text: string, done: boolean } }, first: number)
	for index, line in lines do
		local row = Instance.new("Frame")
		row.Name = "Requirement"
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 40)
		row.LayoutOrder = first + index
		row.Parent = body
		Icons.new(
			if line.done then "check" else "lock",
			26,
			row,
			if line.done then Theme.state.success else Theme.text.onNightSecondary
		).Position =
			UDim2.fromOffset(0, 7)
		Type.label({
			parent = row,
			text = line.text,
			role = Theme.type.body,
			color = if line.done then Theme.text.onNightSecondary else Theme.text.onNight,
			box = UDim2.new(1, -40, 1, 0),
			position = UDim2.fromOffset(40, 0),
		})
	end
end

-- Builds the panel into `body` (a list layout). Rebuilds itself when the hub state or the queue
-- changes; `destroy` stops that (the book closed).
function RankedPanel.mount(body: Instance, hooks: Hooks): Mounted
	listen()
	local alive = true
	local root = Instance.new("Frame")
	root.Name = "RankedPanel"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 0)
	root.AutomaticSize = Enum.AutomaticSize.Y
	root.LayoutOrder = 0
	root.Parent = body
	Pieces.list(root, 12, false).VerticalAlignment = Enum.VerticalAlignment.Top

	local mounted: Mounted = { focus = nil, destroy = function() end }
	local clock: TextLabel? = nil
	local busy = false

	local function view(): RankedView.Hub
		local state = hooks.state()
		local hubQueue = state and state.ranked and state.ranked.queue
		-- A push newer than the snapshot wins until the snapshot catches up.
		local pushed = latestQueue
		if
			pushed
			and typeof(hubQueue) == "table"
			and hubQueue.state == pushed.state
			and pushed.state ~= "matchFound"
		then
			latestQueue = nil
			pushed = nil
		end
		return RankedView.hub(state, pushed)
	end

	local render: () -> ()

	local function press(current: RankedView.Hub)
		if busy or not current.action.enabled then
			return
		end
		busy = true
		local payload: { modeId: string? } = if current.action.intent == "ranked.queue"
			then { modeId = "keep_the_pumpkin" }
			else {}
		local result = Session.request(current.action.intent, payload)
		busy = false
		if not alive then
			return
		end
		if result.ok then
			local data = typeof(result.data) == "table" and result.data or {}
			latestQueue = {
				state = data.state
					or (if current.action.intent == "ranked.queue" then "searching" else "idle"),
				since = data.since,
				modeId = payload.modeId,
			}
		else
			hooks.toast("warning", SliceViews.errorText(result.code))
		end
		hooks.refresh()
		render()
	end

	render = function()
		if not alive or not root.Parent then
			alive = false -- the book closed (its holder was destroyed)
			return
		end
		for _, child in root:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		clock = nil
		local current = view()

		-- Badge and rank.
		local head = Instance.new("Frame")
		head.Name = "Standing"
		head.BackgroundTransparency = 1
		head.Size = UDim2.new(1, 0, 0, 112)
		head.LayoutOrder = 1
		head.Parent = root
		badge(head, current.badge, 104).Position = UDim2.fromOffset(4, 4)
		local info = Instance.new("Frame")
		info.Name = "Info"
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(128, 0)
		info.Size = UDim2.new(1, -128, 1, 0)
		info.Parent = head
		Pieces.list(info, 6, false).VerticalAlignment = Enum.VerticalAlignment.Center
		Type.label({
			parent = info,
			text = current.badge.label,
			role = Theme.type.rank,
			size = 34,
			color = Theme.text.onNight,
			box = UDim2.new(1, 0, 0, 38),
			order = 1,
			name = "Rank",
		})
		if current.placements then
			Type.label({
				parent = info,
				text = current.placements,
				role = Theme.type.section,
				color = Theme.state.focus,
				box = UDim2.new(1, 0, 0, 22),
				order = 2,
				name = "Placements",
			})
		end
		if current.progress then
			local tube, set = Pieces.tube(info, UDim2.new(1, -16, 0, 14), Theme.accent.ranked, 3)
			tube.Name = "Progress"
			set(current.progress)
			Type.label({
				parent = info,
				text = current.progressText or "",
				role = Theme.type.caption,
				color = Theme.text.onNightSecondary,
				box = UDim2.new(1, 0, 0, 18),
				order = 4,
				name = "ProgressText",
			})
		end
		if current.season then
			Type.label({
				parent = info,
				text = current.season,
				role = Theme.type.caption,
				color = Theme.text.onNightSecondary,
				box = UDim2.new(1, 0, 0, 18),
				order = 5,
				name = "Season",
			})
		end

		if current.record then
			Type.label({
				parent = root,
				text = current.record,
				role = Theme.type.compact,
				color = Theme.text.onNightSecondary,
				box = UDim2.new(1, 0, 0, 22),
				order = 2,
				name = "Record",
			})
		end
		Type.label({
			parent = root,
			text = current.note,
			role = Theme.type.note,
			color = Theme.text.onNight,
			wrap = true,
			box = UDim2.new(1, 0, 0, 30),
			order = 3,
			name = "Note",
		})

		if current.locked then
			checklist(root, current.checklist, 3)
			mounted.focus = nil
			return
		end

		-- QUEUE / CANCEL with the time in queue.
		local row = Instance.new("Frame")
		row.Name = "Queue"
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 68)
		row.LayoutOrder = 10
		row.Parent = root
		local button = Controls.button({
			parent = row,
			text = current.action.label,
			style = if current.action.intent == "ranked.queue" then "candle" else "paper",
			size = UDim2.fromOffset(240, 60),
			name = "QueueButton",
			glyph = "confirm",
			onClick = function()
				press(current)
			end,
		})
		button.setEnabled(current.action.enabled)
		mounted.focus = button.button
		if current.searching then
			clock = Type.label({
				parent = row,
				text = RankedView.elapsed(current.since, Session.serverNow()),
				role = Theme.type.score,
				color = Theme.state.focus,
				box = UDim2.new(1, -260, 1, 0),
				position = UDim2.fromOffset(260, 0),
				name = "Elapsed",
			})
		elseif current.action.reason and not current.action.enabled then
			Type.label({
				parent = row,
				text = current.action.reason,
				role = Theme.type.compact,
				color = Theme.text.onNightSecondary,
				wrap = true,
				box = UDim2.new(1, -260, 1, 0),
				position = UDim2.fromOffset(260, 0),
				name = "Reason",
			})
		end
	end

	nextListener += 1
	local listenerId = nextListener
	listeners[listenerId] = function()
		render()
		if not alive then
			listeners[listenerId] = nil
		end
	end
	render()

	-- The elapsed clock: one update a second while searching (never per frame).
	task.spawn(function()
		local lastSignature = ""
		while alive and root.Parent do
			task.wait(1)
			local current = view()
			local signature = tostring(current.searching)
				.. "|"
				.. tostring(current.matched)
				.. "|"
				.. current.badge.rank
				.. "|"
				.. tostring(current.locked)
				.. "|"
				.. tostring(current.action.enabled)
			if signature ~= lastSignature and lastSignature ~= "" then
				render() -- the hub refresh moved the state under us
			elseif clock and current.searching then
				clock.Text = RankedView.elapsed(current.since, Session.serverNow())
			end
			lastSignature = signature
		end
	end)

	mounted.destroy = function()
		alive = false
		listeners[listenerId] = nil
	end
	return mounted
end

return RankedPanel
