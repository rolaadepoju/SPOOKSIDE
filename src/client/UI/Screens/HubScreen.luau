--!strict
-- The Hub (FINAL_PASS_V1_1 §2, the chosen hybrid): "your corner" top-left (portrait, name, level
-- hex, XP tube, Coins) with the Settings and Rewards seals (Rewards carries the claimable dot); the
-- Gate Ticket bottom-right carrying THIS Hub server's Current Game. Navigation is five
-- destinations: PLAY (the ticket itself) · LOCKER · SHOP · MASTERY · PROFILE, the last four being
-- paper index tabs on its top edge (UX/HubViews.NAV). No sidebar. Every number and state comes
-- from query.hub (kept live from SpkData.CurrentGame); every action is an intent the server
-- validates.
--
-- Same server (docs/architecture/HUB_HOSTED_CASUAL.md): PLAY joins this Hub's round here. On the
-- Hub, pressing PLAY opens a small mode card (CASUAL · RANKED · CUSTOM, Screens/Hub/ModePicker);
-- CASUAL is the round here. The Yard has no card: PLAY goes straight to Casual. The ticket never
-- talks about finding, connecting to or travelling to a game. While the player is in the round
-- (monster select, play, results) the Hub chrome steps aside (UI/Router).
--
-- Input (the INACTIVE CONTRACT, UX/InputOwnership): the Hub's own controls are registered as the
-- layer modals cover. While a book, the shop, the mode card or Settings is open, or still leaving,
-- PLAY, the tabs and the seals take no mouse, touch, controller or keyboard input and no focus.
--
-- Controller: focus starts on PLAY; Up reaches the tabs, Left/Right moves across them (Left of
-- Locker reaches the Rewards and Settings seals), Down returns to PLAY; Y = Locker, X = Rewards,
-- View = Settings. B at the Hub root does nothing.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("MapCatalog"))
local ModeCatalog = require(Shared:WaitForChild("Modes"):WaitForChild("ModeCatalog"))
local CurrentGame = require(Shared:WaitForChild("Platform"):WaitForChild("CurrentGame"))
local UX = Shared:WaitForChild("UX")
local GateTicketView = require(UX:WaitForChild("GateTicketView"))
local HubViews = require(UX:WaitForChild("HubViews"))
local SocialBookView = require(UX:WaitForChild("SocialBookView"))
local SliceViews = require(UX:WaitForChild("SliceViews"))
local UiLayout = require(UX:WaitForChild("UiLayout"))

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)
local Router = require(script.Parent.Parent.Router)
local Ink = script.Parent.Parent:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Focus = require(Ink.Focus)
local Glyphs = require(Ink.Glyphs)
local Motion = require(Ink.Motion)
local Hub = script.Parent:WaitForChild("Hub")
local GateTicket = require(Hub:WaitForChild("GateTicket"))
local HubPointer = require(Hub:WaitForChild("HubPointer"))
local Books = require(Hub:WaitForChild("Books"))
local ModePicker = require(Hub:WaitForChild("ModePicker"))
local PartyInvites = require(Hub:WaitForChild("PartyInvites"))
local SocialBook = require(Hub:WaitForChild("SocialBook"))
local SettingsPanel = require(script.Parent.SettingsPanel)
local TravelCard = require(script.Parent.TravelCard)
-- The physical Gate in the plaza answers the same ticket (its board prints the ticket's words).
local HubGatePresentation = require(
	script.Parent.Parent.Parent
		:WaitForChild("Presentation")
		:WaitForChild("Cinematic")
		:WaitForChild("HubGatePresentation")
)

local HubScreen = {}

local REFRESH_SECONDS = 10
local NOTICE_SECONDS = 6
local PRESSED_SECONDS = 3

local gui: ScreenGui
local root: Frame
local state: { [string]: any }? = nil
local graduationShown = false
local whatsNewShown = false -- opened by itself once this session (Onboarding/WhatsNew)
local noticeUntil = 0 -- a refusal or queued notice stays readable until then (os.clock)
local notice = ""
local pressedUntil = 0 -- STEP IN after an accepted press, until the state moves
local refs: { [string]: any } = {}
-- THE YARD variant (the Beginner place): the same four tabs, but PLAY goes straight to Casual (no
-- Ranked or Custom), no Hub welcome book, and PLAY wakes a few times on the first visit
-- (query.hub's `yard.firstVisit`) until it is pressed.
local isYard = false
local wakesLeft = 0
local WAKES_ON_FIRST_VISIT = 3

local function view(): { [string]: any }?
	local live = Session.data("CurrentGame")
	if typeof(live) == "table" then
		return live
	end
	return state and state.currentGame
end

local function joinAction(): { enabled: boolean, code: string? }?
	return state and state.actions and state.actions["casual.join"]
end

local function kickerFor(current: { [string]: any }?): string
	local mode = current and current.modeId and ModeCatalog.get(current.modeId)
	local map = current and current.mapId and MapCatalog.get(current.mapId)
	return GateTicketView.kicker(mode and mode.displayName, map and map.displayName)
end

local function readyCount(): number?
	local folder = Router.matchFolder()
	local ready = folder and folder:GetAttribute("Ready")
	return if typeof(ready) == "number" then ready else nil
end

local function showTicket()
	if not refs.ticket then
		return
	end
	local current = view()
	local now = os.clock()
	local ticket = GateTicketView.build(current, joinAction(), Session.serverNow(), {
		pressed = now < pressedUntil,
		readyCount = readyCount(),
	})
	if now < noticeUntil and notice ~= "" then
		ticket.status = notice
	end
	local kicker = kickerFor(current)
	refs.ticket.render(ticket, kicker)
	refs.lastTicket = ticket
	HubGatePresentation.show(ticket.state, {
		word = ticket.word,
		status = ticket.status,
		kicker = kicker,
		enabled = ticket.enabled,
	})
end

-- The "Next goal" strip under the corner: NEXT, then the one most useful thing to do
-- (UX/NextGoalView). It shows when there is a goal and the layout left it room; a tap opens the
-- book where that goal is done (HubViews.nextGoalBook).
local function showGoal()
	local plaque, label = refs.goal, refs.goalText
	if not plaque or not label then
		return
	end
	local text = HubViews.nextGoal(state)
	if text then
		label.Text = text
	end
	plaque.Visible = text ~= nil and refs.goalFits == true
end

local function buildGoal()
	local plaque = Pieces.plaque(root, UDim2.fromOffset(330, 30), nil, nil, "NextGoal")
	plaque.holder.Visible = false
	refs.goal = plaque.holder
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.Parent = plaque.content
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = row
	Type.label({
		parent = row,
		text = "Next",
		role = Theme.type.kicker,
		color = Theme.state.focus,
		box = UDim2.new(0, 40, 1, 0),
		name = "Kicker",
	})
	refs.goalText = Type.label({
		parent = row,
		text = "",
		role = Theme.type.caption,
		color = Theme.text.onNight,
		box = UDim2.new(1, -46, 1, 0),
		position = UDim2.fromOffset(46, 0),
		scaled = true,
		name = "Goal",
	})
	local hit = Instance.new("TextButton")
	hit.Name = "GoalHit"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Selectable = false -- a controller reaches the same books from the tab row
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = plaque.holder.ZIndex + 5
	hit.Parent = plaque.holder
	Controls.onActivated(hit, function()
		local book = HubViews.nextGoalBook(state)
		if book then
			Books.open(book)
		end
	end)
end

local function showCorner()
	local corner = HubViews.corner(state)
	if not corner or not refs.level then
		return
	end
	refs.level.Text = tostring(corner.level)
	refs.setXp(corner.xpFraction)
	-- Coin gain counts up (Ink Snap); spending just shows the new amount.
	local before = refs.coinValue
	refs.coinValue = corner.coins
	if typeof(before) == "number" and corner.coins > before then
		Motion.count(refs.coins, before, corner.coins, Pieces.number)
	else
		refs.coins.Text = Pieces.number(corner.coins)
	end
	for index, tab in HubViews.tabs(state, isYard) do
		local control = refs.tabs[index]
		control.setLocked(tab.locked, tab.flag)
		control.setDot(tab.dot)
	end
	refs.setRewardsDot(HubViews.rewardsDot(state))
	showGoal()
end

local function refresh()
	local result = Session.request("query.hub")
	if not result.ok then
		notice = SliceViews.errorText(result.code)
		noticeUntil = os.clock() + NOTICE_SECONDS
		showTicket()
		return
	end
	state = result.data
	local data = state :: { [string]: any }
	PartyInvites.setHub(data.partyInvites) -- the Social seal's dot (invitations waiting)
	if not SettingsPanel.isOpen() then
		Session.applySettings(data.settings) -- never over a live preview the player is adjusting
	end
	showCorner()
	showTicket()
	-- The first-visit pointer (arrival.hubPointer.show, once, after the graduation welcome).
	HubPointer.sync(if data.arrival then data.arrival.hubPointer else nil)
	if isYard and wakesLeft > 0 and refs.ticket and data.yard and data.yard.firstVisit then
		-- First visit: an attention cue on PLAY (a stamp, never a flash), only while PLAY is open.
		local ticket = refs.lastTicket
		if ticket and ticket.enabled and ticket.primary ~= "ALREADY_ENROLLED" then
			wakesLeft -= 1
			refs.ticket.stamp()
		else
			wakesLeft = 0
		end
	end
	if not isYard and data.arrival and data.arrival.graduationPending and not graduationShown then
		graduationShown = true
		HubScreen.graduation()
	end
	-- What's New (Onboarding/WhatsNew): once, when the server offers it, after the graduation
	-- welcome and the Hub pointer, never over another book, a menu or a round. Closing it is the
	-- dismissal the server remembers; this session never reopens it by itself.
	local whatsNew = if data.arrival then data.arrival.whatsNew else nil
	if
		typeof(whatsNew) == "table"
		and whatsNew.show == true
		and not whatsNewShown
		and gui.Enabled
		and not Kit.modalOpen()
		and not SettingsPanel.isOpen()
		and not HubPointer.pending()
		and not data.arrival.graduationPending
	then
		whatsNewShown = true
		Books.open("whatsnew")
	end
end

-- Settings, with a What's New door where the panel is available (the Yard and the Hub after
-- the First Knock).
local function openSettings()
	local offer = if state and state.arrival then state.arrival.whatsNew else nil
	SettingsPanel.open(refresh, {
		whatsNew = if typeof(offer) == "table" and offer.available == true
			then function()
				Books.open("whatsnew")
			end
			else nil,
	})
end

local function say(text: string)
	notice = text
	noticeUntil = os.clock() + NOTICE_SECONDS
	showTicket()
end

-- CASUAL: PLAY on this server (JOIN_UPCOMING, OPEN_LOADOUT, JOIN_CURRENT, QUEUE_NEXT). The server
-- decides the outcome. Also what the Yard's PLAY does directly.
local function joinCasual()
	wakesLeft = 0 -- PLAY was pressed: the wake is over
	local result = Session.request("casual.join", {})
	if result.ok then
		local data = result.data or {}
		HubGatePresentation.pressed() -- the gate answers an accepted press (bell, a nudge)
		if data.reason then
			say(SliceViews.queuedText(data.reason))
		elseif data.state == "playing" then
			pressedUntil = os.clock() + PRESSED_SECONDS -- STEP IN, then Through the Gate
			refs.ticket.stamp()
		end
		refresh()
		return
	end
	say(SliceViews.errorText(result.code))
end

-- PLAY's mode card (the Hub only): CASUAL joins this round, RANKED and CUSTOM open their books.
local function openModes()
	Books.close() -- PLAY beside an open book: the book gives way to the card
	local modes = HubViews.modes(state, isYard)
	local canvas = Kit.canvas(root)
	local layout = UiLayout.hub(canvas, #HubViews.tabOrder(isYard))
	ModePicker.open({
		root = root,
		modes = modes,
		rect = UiLayout.hubPicker(layout, canvas, #modes),
		onPick = function(id: HubViews.ModeId)
			if id == "casual" then
				joinCasual()
			elseif id == "ranked" then
				Books.open("ranked")
			elseif id == "custom" then
				Books.open("custom")
			end
		end,
	})
end

-- The ticket was pressed: do what its semantic action says (the server decides the outcome).
local function press()
	local ticket = refs.lastTicket :: GateTicketView.Ticket?
	if not ticket then
		return
	end
	local action = ticket.primary
	if not ticket.enabled then
		Pieces.toast(root, "warning", ticket.status)
		return
	end
	if action == "READY" then
		Router.setSelectHidden(false) -- back to monster select, where READY is pressed
		return
	elseif action == "ALREADY_ENROLLED" then
		-- Already in: the ticket only acknowledges the press. Leaving is the explicit Leave chip.
		refs.ticket.stamp()
		HubGatePresentation.pressed()
		return
	end
	-- JOIN_UPCOMING, OPEN_LOADOUT, JOIN_CURRENT, QUEUE_NEXT: how do you want to play? (The Yard has
	-- only Casual: straight in.)
	if isYard then
		joinCasual()
	else
		openModes()
	end
end

-- The ticket's explicit Leave / Leave queue chip: back to the social Hub (the server decides).
local function leave()
	local result = Session.request("hub.return", {})
	if not result.ok then
		say(SliceViews.errorText(result.code))
	end
	refresh()
end

-- The ticket's WATCH chip: look at the live round from the plaza (the server decides; the route then
-- swaps the Hub chrome for the Watching bar and the camera follows a player).
local function watch()
	local result = Session.request(CurrentGame.WATCH_INTENT, {})
	if not result.ok then
		say(SliceViews.errorText(result.code))
	end
	refresh()
end

-- First Hub arrival after graduating: the welcome book, then the Gate.
function HubScreen.graduation()
	Books.welcome(function()
		Kit.stamp(root, "WELCOME TO SPOOKSIDE", Theme.state.focus, 2)
		refresh()
	end)
end

local function buildCorner()
	local plaque = Pieces.plaque(root, UDim2.fromOffset(330, 72), nil, nil, "Corner", true)
	plaque.holder.Rotation = -1.2 -- a crooked little sign, not a dashboard box (TEMP tilt)
	refs.corner = plaque.holder
	local content = plaque.content
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 16)
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = content
	local portrait = Shapes.new({
		kind = "seal",
		material = "nightRaised",
		parent = content,
		size = UDim2.fromOffset(56, 56),
		name = "Portrait",
		plate = "none",
	})
	portrait.setEdge(Theme.palette.bone, 3)
	local headshot = Instance.new("ImageLabel")
	headshot.Name = "Headshot"
	headshot.BackgroundTransparency = 1
	headshot.Size = UDim2.fromScale(1, 1)
	headshot.ZIndex = 4
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = headshot
	headshot.Parent = portrait.content
	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(
				Session.player.UserId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size100x100
			)
		end)
		if ok then
			headshot.Image = image
		end
	end)
	local right = Instance.new("Frame")
	right.Name = "Info"
	right.BackgroundTransparency = 1
	right.Position = UDim2.fromOffset(68, 0)
	right.Size = UDim2.new(1, -68, 1, 0)
	right.Parent = content
	Type.label({
		parent = right,
		text = Session.player.DisplayName,
		role = Theme.type.section,
		size = 18,
		color = Theme.text.onNight,
		box = UDim2.new(1, 0, 0, 24),
		scaled = true,
	}).Text =
		Session.player.DisplayName
	local row = Instance.new("Frame")
	row.Name = "Progress"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 26)
	row.Size = UDim2.new(1, 0, 0, 30)
	row.Parent = right
	local hex, level = Pieces.levelHex(row, 1, 28)
	hex.Position = UDim2.fromOffset(0, 1)
	refs.level = level
	local tube, setXp = Pieces.tube(row, UDim2.new(1, -130, 0, 8), Theme.accent.xp)
	tube.AnchorPoint = Vector2.new(0, 0.5)
	tube.Position = UDim2.new(0, 36, 0.5, 0)
	refs.setXp = setXp
	local coins, count = Pieces.coins(row, 0, 17)
	coins.AnchorPoint = Vector2.new(1, 0.5)
	coins.Position = UDim2.fromScale(1, 0.5)
	refs.coins = count
end

local function bindShortcuts(on: boolean)
	local name = "SpooksideHubShortcuts"
	if not on then
		ContextActionService:UnbindAction(name)
		return
	end
	ContextActionService:BindAction(
		name,
		function(_, inputState: Enum.UserInputState, input: InputObject)
			if inputState ~= Enum.UserInputState.Begin or Kit.modalOpen() then
				return Enum.ContextActionResult.Pass
			end
			if input.KeyCode == Enum.KeyCode.ButtonY then
				Books.open("locker")
			elseif input.KeyCode == Enum.KeyCode.ButtonX then
				Books.open("rewards")
			elseif input.KeyCode == Enum.KeyCode.ButtonSelect then
				openSettings()
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.KeyCode.ButtonY,
		Enum.KeyCode.ButtonX,
		Enum.KeyCode.ButtonSelect
	)
end

-- `variant`: "hub" or "yard" (THE YARD): the Yard's PLAY has Casual only (no mode card), skips the
-- Hub welcome book (graduates do not arrive in the Yard) and wakes PLAY on the first visit.
function HubScreen.start(variant: string?)
	isYard = variant == "yard"
	wakesLeft = if isYard then WAKES_ON_FIRST_VISIT else 0
	gui = Kit.screen("SpooksideHub", Theme.layer.hud)
	root = Kit.root(gui)
	refs.tabs = {}

	buildCorner()
	buildGoal()
	local seal, settingsButton = Controls.seal({
		parent = root,
		icon = "gear",
		size = 52,
		caption = "Settings",
		name = "SettingsSeal",
		onClick = function()
			openSettings()
		end,
	})
	refs.seal = seal
	refs.settingsButton = settingsButton
	-- Rewards (dailies, weeklies, first of the day, level) beside Settings, with the claimable dot.
	local rewardsSeal, rewardsButton = Controls.seal({
		parent = root,
		icon = "rewards",
		size = 52,
		caption = "Rewards",
		name = "RewardsSeal",
		onClick = function()
			Books.open("rewards")
		end,
	})
	refs.rewardsSeal = rewardsSeal
	refs.setRewardsDot = Controls.sealDot(rewardsSeal)
	-- Social (friends, party, players here, boards) beside Rewards; the Yard has no parties or
	-- friend joins, so no seal there. Its dot means "a party invitation is waiting".
	local socialButton: TextButton? = nil
	if not isYard then
		local socialSeal, socialHit = Controls.seal({
			parent = root,
			icon = "bell",
			size = 52,
			caption = "Social",
			name = "SocialSeal",
			onClick = function()
				Books.open("social")
			end,
		})
		refs.socialSeal = socialSeal
		socialButton = socialHit
		local setSocialDot = Controls.sealDot(socialSeal)
		PartyInvites.onChange(function()
			setSocialDot(#PartyInvites.live() > 0)
		end)
	end

	refs.tabHolders = {}
	local tabOrder = HubViews.tabOrder(isYard)
	for index, tab in HubViews.tabs(nil, isYard) do
		local holder = Instance.new("Frame")
		holder.Name = tab.id
		holder.BackgroundTransparency = 1
		holder.Rotation = ({ -1.8, 1.1, -0.9, 1.5 })[index] or 0 -- hand-cut tabs, never in step
		holder.Parent = root
		local control = Controls.tab({
			parent = holder,
			text = tab.label,
			icon = tab.icon :: any,
			name = "Tab",
			tuck = UiLayout.TAB_TUCK,
			onClick = function()
				-- A shut tab says why, never a dead click.
				local now = HubViews.tabs(state, isYard)[index]
				if now and now.locked then
					Pieces.toast(root, "warning", now.note or "Not open yet")
					return
				end
				Books.open(HubViews.bookFor(tab.id))
			end,
		})
		control.holder:SetAttribute("TabId", tab.id)
		refs.tabs[index] = control
		refs.tabHolders[index] = holder
	end

	refs.ticket = GateTicket.new(root, 0.26, press, leave, watch)

	-- Controller hints (gamepad only): A Play · Y Locker · X Rewards · View Settings.
	local hints = Pieces.plaque(root, UDim2.fromOffset(560, 44), nil, nil, "ControllerHints")
	refs.hints = hints.holder
	local hintRow = Instance.new("Frame")
	hintRow.BackgroundTransparency = 1
	hintRow.Size = UDim2.fromScale(1, 1)
	hintRow.Parent = hints.content
	Pieces.list(hintRow, 10, true, Enum.HorizontalAlignment.Center)
	for index, hint in
		{
			{ "confirm", "Play" },
			{ "locker", "Locker" },
			{ "rewards", "Rewards" },
			{ "settings", "Settings" },
		}
	do
		local cap = Glyphs.cap(hintRow, hint[1], 26, true)
		cap.holder.LayoutOrder = index * 2
		local label = Type.label({
			parent = hintRow,
			text = hint[2],
			role = Theme.type.caption,
			size = 16,
			color = Theme.text.onNight,
			box = UDim2.fromScale(0, 1),
			order = index * 2 + 1,
		})
		label.AutomaticSize = Enum.AutomaticSize.X
	end

	Books.init({
		root = root,
		state = function()
			return state
		end,
		refresh = refresh,
		onOpened = function(id: string?)
			for index, tab in tabOrder do
				refs.tabs[index].setOpen(HubViews.bookFor(tab) == id)
			end
		end,
		yard = isYard,
		play = press,
	})

	HubPointer.init({
		root = root,
		target = function(id)
			if id == "play" then
				return refs.ticket.holder
			elseif id == "rewards" then
				return refs.rewardsSeal
			end
			local index = table.find(tabOrder :: any, id)
			return if index then refs.tabHolders[index] else nil
		end,
		hubChrome = function()
			return gui.Enabled
		end,
		modalOpen = Kit.modalOpen,
		home = function()
			return refs.ticket.button
		end,
	})

	-- Focus contract HUB-01 (UX/SliceFocusMaps): PLAY first, tabs above it, the Settings and
	-- Rewards seals by the corner.
	local controls: { [string]: GuiObject? } = {
		play = refs.ticket.button,
		settings = settingsButton,
		rewards = rewardsButton,
	}
	for index, tab in tabOrder do
		controls[tab] = refs.tabs[index].button
	end
	local start = Focus.apply(if isYard then "HUB-01-YARD" else "HUB-01", controls)
	-- The Social seal joins the seal row by hand (the HUB-01 map is the shared contract): Right of
	-- Rewards, then the Locker tab; Down returns to PLAY.
	local lockerTab = controls.locker
	if socialButton and lockerTab then
		rewardsButton.NextSelectionRight = socialButton
		socialButton.NextSelectionLeft = rewardsButton
		socialButton.NextSelectionRight = lockerTab
		socialButton.NextSelectionDown = refs.ticket.button
		lockerTab.NextSelectionLeft = socialButton
	end
	if not isYard then
		PartyInvites.start(root, {
			refresh = refresh,
			opened = Kit.modalOpen,
			joined = SocialBook.setParty,
		})
	end

	-- The INACTIVE CONTRACT (UX/InputOwnership): everything the Hub itself puts on screen is the
	-- NAV layer. Beside a book (a side sheet) PLAY, the tabs and the seals stay live: a tab switches
	-- books, PLAY opens its card. Under the shop, the mode card or Settings, and while one of those
	-- is leaving, they fire nothing and take no focus.
	Kit.registerUnderlay(refs.ticket.holder, true)
	Kit.registerUnderlay(refs.seal, true)
	Kit.registerUnderlay(refs.rewardsSeal, true)
	if refs.socialSeal then
		Kit.registerUnderlay(refs.socialSeal, true)
	end
	Kit.registerUnderlay(refs.hints, true)
	for _, tabHolder in refs.tabHolders do
		Kit.registerUnderlay(tabHolder, true)
	end

	Kit.layout(root, gui, function(canvas)
		local layout = UiLayout.hub(canvas, #tabOrder)
		Kit.place(refs.corner, layout.corner)
		Kit.place(refs.seal, layout.seal)
		Kit.place(refs.rewardsSeal, layout.rewards)
		local fits = layout.goal.w > 0
		if refs.socialSeal then
			local socialRect = SocialBookView.sealRect(layout, canvas)
			Kit.place(refs.socialSeal, socialRect)
			-- The strip gives way if the Social seal (or its caption) lands on it.
			fits = fits
				and not UiLayout.overlaps(layout.goal, {
					x = socialRect.x - 8,
					y = socialRect.y,
					w = socialRect.w + 16,
					h = socialRect.h + 24,
				})
		end
		Kit.place(refs.goal, layout.goal)
		refs.goalFits = fits
		showGoal()
		refs.ticket.place(layout.ticket)
		Kit.place(refs.hints, layout.hints)
		refs.hints.Visible = layout.hints.w > 0 and Glyphs.mode() == "gamepad"
		for index, rect in layout.tabs do
			-- The tab's own frame reaches 12 px under the ticket's edge (its plate hides there).
			Kit.place(refs.tabHolders[index], rect)
			refs.tabHolders[index].ZIndex = 0
		end
		-- The first-visit pointer card stands clear of all of the above.
		local avoid: { UiLayout.Rect } =
			{ layout.corner, layout.seal, layout.rewards, layout.ticket }
		for _, rect in layout.tabs do
			table.insert(avoid, { x = rect.x, y = rect.y, w = rect.w, h = rect.h + 12 })
		end
		table.insert(avoid, {
			x = layout.seal.x,
			y = layout.seal.y,
			w = layout.rewards.x + layout.rewards.w - layout.seal.x,
			h = layout.seal.h + 26,
		})
		if layout.goal.w > 0 then
			table.insert(avoid, layout.goal)
		end
		if refs.socialSeal then
			local socialRect = SocialBookView.sealRect(layout, canvas)
			table.insert(avoid, {
				x = socialRect.x,
				y = socialRect.y,
				w = socialRect.w,
				h = socialRect.h + 26,
			})
		end
		for _, name in { "thumbstick", "jump" } do
			local blocked = (UiLayout.reserved(canvas) :: any)[name]
			if blocked then
				table.insert(avoid, blocked)
			end
		end
		HubPointer.place(canvas, avoid)
	end)

	-- Sent back from a Match server that could not take us: say why (a stable code from the
	-- server). Display only; the teleport data is never trusted for more.
	local ok, arrival = pcall(function()
		return TeleportService:GetLocalPlayerTeleportData()
	end)
	if ok and typeof(arrival) == "table" and typeof(arrival.refusal) == "string" then
		say(SliceViews.errorText(arrival.refusal))
	end

	Session.on("teleportFailed", function()
		TravelCard.hide()
		say(SliceViews.errorText("TELEPORT_FAILED"))
		refresh()
	end)
	Session.on("playFailed", function(data: any)
		say(SliceViews.errorText(typeof(data) == "table" and data.code or nil))
	end)
	Session.on("graduation", function(data: any)
		if not isYard and typeof(data) == "table" and data.pending and not graduationShown then
			graduationShown = true
			HubScreen.graduation()
		end
	end)
	TravelCard.listen()

	if start then
		Focus.start(start) -- controller and TV players start on PLAY
	end
	-- A player who picks up a gamepad mid-session (mouse or touch until now) finds nothing selected:
	-- the first gamepad input lands focus on PLAY, unless a menu owns focus.
	local focusStart = start
	if focusStart then
		local stopGlyphs = Glyphs.watch(function(mode)
			if
				mode == "gamepad"
				and gui.Enabled
				and not Kit.modalOpen()
				and GuiService.SelectedObject == nil
			then
				Focus.start(focusStart)
			end
		end)
		gui.Destroying:Connect(stopGlyphs)
	end

	-- The Hub chrome only while the route says so (social, queued, or monster select tucked away).
	Router.watch(function(route)
		local visible = route.hubChrome
		if gui.Enabled ~= visible then
			gui.Enabled = visible
			if not visible then
				ModePicker.close()
				Books.close()
			elseif start then
				Focus.start(start)
			end
		end
		bindShortcuts(visible)
		showTicket()
		HubPointer.update()
	end)

	task.spawn(function()
		while gui.Parent do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
	-- The live ticket: the server's own snapshot (SpkData.CurrentGame) on change, and a 1 s tick
	-- while the ticket shows a countdown.
	task.spawn(function()
		local holder = Session.player:WaitForChild("PlayerGui"):WaitForChild("SpkData", 60)
		local value = holder and holder:WaitForChild("CurrentGame", 60)
		if value and value:IsA("StringValue") then
			value.Changed:Connect(function()
				pressedUntil = 0 -- the state moved: STEP IN is over
				showTicket()
			end)
		end
	end)
	task.spawn(function()
		while gui.Parent do
			task.wait(1)
			if gui.Enabled then
				HubPointer.update() -- a book, the shop or Settings opened or closed
				local current = view()
				if
					current and typeof(current.endsAt) == "number"
					or os.clock() < noticeUntil + 1
				then
					showTicket()
				end
			end
		end
	end)
end

return HubScreen
