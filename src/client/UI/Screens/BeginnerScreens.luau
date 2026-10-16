--!strict
-- The Beginner place's own screens (and local test places): the one-line tutorial prompt for the
-- current stage (a pinned torn paper slip, PlayerGui.SpkData.Tutorial from Systems/TutorialSystem) and the launch
-- roster's unlock choice (Screens/Beginner/RosterChoice over PlayerGui.SpkData.Roster from
-- Systems/RosterSystem, through Platform/RosterClient).
--
-- The roster choice (docs/architecture/HUB_AND_BEGINNER.md §3.1): when the server says a choice is
-- open (the Level 2 or Level 3 pick, or a starter on a place without The First Knock) and it can be
-- made now, the choice sheet opens once no match screen owns the player's attention. On THE YARD
-- (a same-server social host, UiRoute.socialHost) that is the player's OWN state (Router facts:
-- SOCIAL or QUEUED), never the server's round phase: another player's round must not hold it back.
-- "Later" closes it; a small "New monster" slip then reopens it, and it opens again after the next
-- round. A monster unlocked by itself (Level 4, graduation) gets a stamp, and the progression
-- moments (YardFlow.MOMENTS: ANOTHER DOOR OPENED, THE LAST DOOR OPENS) are stamped when the
-- published roster shows them. Every decision is the server's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UX = Shared:WaitForChild("UX")
local RosterView = require(UX:WaitForChild("RosterView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))
local UiRoute = require(UX:WaitForChild("UiRoute"))
local YardFlow = require(Shared:WaitForChild("Maps"):WaitForChild("Yard"):WaitForChild("YardFlow"))

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)
local Router = require(script.Parent.Parent.Router)
local RosterClient =
	require(script.Parent.Parent.Parent:WaitForChild("Platform"):WaitForChild("RosterClient"))
local Ink = script.Parent.Parent:WaitForChild("Ink")
local Controls = require(Ink:WaitForChild("Controls"))
local Shapes = require(Ink:WaitForChild("Shapes"))
local Icons = require(Ink:WaitForChild("Icons"))
local Type = require(Ink:WaitForChild("Type"))
local Motion = require(Ink:WaitForChild("Motion"))
local RosterChoice = require(script.Parent:WaitForChild("Beginner"):WaitForChild("RosterChoice"))

local C = Theme.color

local BeginnerScreens = {}

-- The First Haunt prompt is a torn paper slip pinned left of centre (clear of the top-centre match
-- HUD and the right-hand Top keepers board), like The First Knock's objective slip: it drops in
-- with PAPER_SETTLE on each new line and sways a touch on its pin (Reduced Motion: it just is).
-- The put-off roster choice waits under it on its own pinned slip.
local PROMPT_REST = UDim2.new(0, 24, 0.4, 0)
local PROMPT_LEAN = -1
local REMINDER_REST = UDim2.new(0, 30, 0.4, 62)
local REMINDER_LEAN = 1.5

local gui: ScreenGui
local root: Frame
local prompt: TextLabel
local promptCard: Frame
local promptLine: string? = nil -- the line the shown slip carries (nil while it is hidden)
local progress: TextLabel
local reminderSlip: Frame
local reminderShown = false
local choice: RosterChoice.Mounted? = nil
local laterFor: string? = nil -- the open choice the player put off with "Later"
local lastRoster: any = nil

-- The prompt hides while a match screen owns the player's attention: the loadout modal and the
-- results sequence.
local HIDDEN_PHASES: { [string]: boolean } = {
	Loadout = true,
	Ending = true,
	Outro = true,
	Podium = true,
	Scoreboard = true,
	Rewards = true,
	Closed = true,
}

-- The roster choice opens only between rounds, never over a match screen (the server refuses it
-- while a round is in play anyway).
local CHOICE_PHASES: { [string]: boolean } = { Waiting = true, Closed = true }

local function tutorialView(): { [string]: any }?
	return Session.data("Tutorial")
end

local function phase(): string?
	local state = Session.matchState()
	local value = state and state:GetAttribute("Phase")
	return if typeof(value) == "string" then value else nil
end

-- Whether a match screen (or the round itself) owns this player's attention right now. On a social
-- host the player's own CasualState says so (social and queued players are free); on a plain match
-- or test place the server's phase does.
local function busy(): boolean
	local facts = Router.facts()
	if UiRoute.socialHost(facts.role) then
		local casual = facts.casual or "social"
		return casual ~= "social" and casual ~= "queued"
	end
	local now = phase()
	return now ~= nil and HIDDEN_PHASES[now] == true
end

local function between(): boolean
	local facts = Router.facts()
	if UiRoute.socialHost(facts.role) then
		return not busy()
	end
	local now = phase()
	return now == nil or CHOICE_PHASES[now] == true
end

-- A pinned slip arrives with PAPER_SETTLE and then sways on its pin; `still` says whether it is
-- still the same showing once it has landed.
local function pin(slip: Frame, rest: UDim2, lean: number, still: () -> boolean)
	slip.Position = rest
	slip.Visible = true
	Motion.paperSettle(slip, lean, nil, function()
		task.delay(0.3, function()
			if slip.Visible and still() then
				Motion.sway(slip, lean, 0.5)
			end
		end)
	end)
end

local function unpin(slip: Frame)
	slip.Visible = false
	Motion.stopIdle(slip)
end

local function setReminder(show: boolean)
	if show == reminderShown then
		return
	end
	reminderShown = show
	if show then
		pin(reminderSlip, REMINDER_REST, REMINDER_LEAN, function()
			return reminderShown
		end)
	else
		unpin(reminderSlip)
	end
end

local function setPrompt(line: string?, progressText: string)
	if not line then
		if promptLine then
			promptLine = nil
			unpin(promptCard)
		end
		return
	end
	prompt.Text = line
	progress.Text = progressText
	if line == promptLine then
		return
	end
	-- A new line (or the slip coming back) drops it in again from its rest.
	promptLine = line
	pin(promptCard, PROMPT_REST, PROMPT_LEAN, function()
		return promptLine == line
	end)
end

local function openChoice(screen: RosterView.ChoiceScreen, key: string)
	if choice then
		return
	end
	choice = RosterChoice.mount(root, screen, key, function(chosen: string?)
		choice = nil
		if chosen then
			laterFor = nil
			local line = RosterView.joinedText({ chosen })
			if line then
				Kit.stamp(root, string.upper(line), C.candle400, 1.6)
			end
		else
			laterFor = key
		end
	end)
end

-- The open choice, kept in step with the server's published roster.
local function updateChoice()
	local roster = RosterClient.view()
	-- Monsters that joined by themselves (Level 4, graduation) get a stamp, once.
	if roster ~= lastRoster then
		local joined = RosterView.newlyOwned(lastRoster, roster)
		local moment = YardFlow.moment(lastRoster, roster)
		lastRoster = roster
		if moment == "door" or moment == "lastDoor" then
			Kit.stamp(root, YardFlow.MOMENTS[moment], C.candle400, 2)
		elseif #joined > 0 and not choice then
			local line = RosterView.joinedText(joined)
			if line then
				Kit.stamp(root, string.upper(line), C.candle400, 1.6)
			end
		end
	end
	local screen = RosterView.choice(roster)
	local pending = RosterClient.pending()
	local key = if pending and typeof(pending.key) == "string" then pending.key else nil
	local current = choice
	if current and (not screen or current.key ~= key) then
		current.destroy() -- chosen elsewhere (another device, or a Yard door) or no longer open
		choice = nil
		current = nil
	end
	local free = between()
	if current and screen and not (screen.available and free) then
		-- The round started with the sheet open: it must never cover play (or swallow its input).
		-- It opens again after the round, when the choice is available.
		current.destroy()
		choice = nil
		current = nil
	elseif current and screen then
		current.setAvailable(screen.available)
	end
	if screen and key and not current and screen.available and free then
		if laterFor ~= key or screen.kind == "starter" then
			openChoice(screen, key)
		end
	end
	setReminder(screen ~= nil and choice == nil and free and screen.available)
end

local function update()
	updateChoice()
	local view = tutorialView()
	if not view then
		setPrompt(nil, "")
		return
	end
	local line = if view.complete then nil else SliceViews.tutorialPrompt(view.stage, view.monster)
	local show = line ~= nil and choice == nil and not busy()
	setPrompt(
		if show then line else nil,
		string.format(
			"First Haunt %d / %d",
			math.max(1, (view.index or 1) - 1),
			math.max(1, (view.total or 10) - 1)
		)
	)
end

function BeginnerScreens.start()
	gui = Kit.screen("SpooksideBeginner", 30)
	root = Kit.root(gui)
	-- The First Haunt prompt: a torn paper slip (slip_torn) with a candle, the line in ink and the
	-- step count under it.
	local slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = root,
		size = UDim2.fromOffset(360, 92),
		position = PROMPT_REST,
		anchor = Vector2.new(0, 0.5),
		name = "TutorialPrompt",
		plate = "m",
		padding = 10,
		tilt = PROMPT_LEAN,
	})
	promptCard = slip.holder
	local candle = Icons.new("candle", 34, slip.content, Theme.text.onPaper)
	candle.AnchorPoint = Vector2.new(0, 0.5)
	candle.Position = UDim2.new(0, 4, 0.5, 0)
	prompt = Type.label({
		parent = slip.content,
		text = "",
		role = Theme.type.body,
		size = Theme.size.bodyL,
		color = Theme.text.onPaper,
		box = UDim2.new(1, -50, 0, 34),
		position = UDim2.fromOffset(50, 2),
		name = "Line",
		scaled = true,
	})
	prompt.FontFace = Theme.font.uiBold
	progress = Type.label({
		parent = slip.content,
		text = "",
		role = Theme.type.caption,
		size = Theme.size.caption,
		color = Theme.text.onPaperSecondary,
		box = UDim2.new(1, -50, 0, 22),
		position = UDim2.fromOffset(50, 42),
		name = "Progress",
	})
	promptCard.Visible = false
	-- The put-off choice, one tap away (under the tutorial prompt's place): a candle ticket pinned
	-- on its own torn slip.
	local pinned = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = root,
		size = UDim2.fromOffset(252, 76),
		position = REMINDER_REST,
		name = "NewMonsterSlip",
		plate = "s",
		padding = 10,
		tilt = REMINDER_LEAN,
	})
	reminderSlip = pinned.holder
	Controls.button({
		parent = pinned.content,
		text = "New monster",
		style = "candle",
		small = true,
		size = UDim2.fromScale(1, 1),
		icon = "eyes",
		name = "NewMonster",
		onClick = function()
			laterFor = nil
			local screen = RosterView.choice(RosterClient.view())
			local pending = RosterClient.pending()
			if screen and pending and typeof(pending.key) == "string" then
				openChoice(screen, pending.key)
			end
		end,
	})
	reminderSlip.Visible = false
	task.spawn(function()
		while gui.Parent do
			local ok, problem = pcall(update)
			if not ok then
				warn("[Beginner] screens: " .. tostring(problem))
			end
			task.wait(0.5)
		end
	end)
end

return BeginnerScreens
