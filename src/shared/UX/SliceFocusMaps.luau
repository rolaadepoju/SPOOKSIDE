--!strict
-- Controller focus contracts for every interactive player-slice screen
-- (docs/ux/overnight-player-slice/INPUT_MATRIX.md). Each entry names its focus roles, the
-- deterministic initial focus, the links between roles and what Back does; `FocusGraph.problems`
-- checks every entry in the headless specs, so a screen cannot ship with a focus trap or an
-- undeclared Back. Roles are abstract ("rail", "ready"); Figma owns the layout and the client
-- maps each role to its GuiObject. A role marked `group` moves focus inside itself (a card rail)
-- and is entered and left as one stop.
--
-- Built screens follow the runtime (src/client/UI/Screens, `Kit.openModal`/`Kit.focus`):
-- initial focus on the screen's primary button, B as Back only where a menu declares one, and
-- nothing the server does not support (no auto-pick, no unready, no Play Again cancel window, no
-- party-leader wait: parties do not travel into matches). Entries marked `planned` are specified
-- screens the runtime has not built yet; they are the design target.
--
-- Screens without focusable controls (loading and travel cards including GRAD-00, the Ending
-- stamp, the outro chip, Through the Gate, the Keep HUD in play, the rewards sheet before the
-- choice opens and the retired Beginner post-match card BEG-04; the Yard now uses PM-40) have
-- no entry.

local FocusGraph = require(script.Parent.FocusGraph)

type Screen = FocusGraph.Screen

local SCREENS: { Screen } = {
	{
		-- First monster choice (BeginnerScreens): one Pick per card. Required: B does nothing,
		-- and nothing picks for the player; the match loadout never sends a pick for them.
		id = "FTUE-02",
		initialFocus = "cards",
		nodes = {
			cards = { group = true },
		},
		back = {
			kind = "none",
			reason = "the first pick is required and only the player answers it",
		},
		required = true,
	},
	{
		-- Lesson fallback L4: the only control during lessons.
		id = "FTUE-L4",
		initialFocus = "help",
		nodes = { help = {} },
		back = { kind = "close", target = "lesson" },
		planned = true,
	},
	{
		id = "HLP-01",
		initialFocus = "close",
		nodes = { close = {} },
		back = { kind = "close", target = "opener" },
		planned = true,
	},
	{
		-- Beginner menu (View/Back in First Haunt). Retired menu (the Yard uses HUB-01-YARD: PLAY is the player's own choice, nothing starts
		-- by itself).
		id = "BEG-01",
		initialFocus = "monster",
		nodes = {
			monster = { down = "road" },
			road = { up = "monster", down = "settings" },
			settings = { up = "road", down = "help" },
			help = { up = "settings" },
		},
		back = { kind = "close", target = "hud" },
		planned = true,
	},
	{
		-- Hub (HubScreen, FINAL_PASS_V1_1 §2): PLAY on the Gate Ticket first; Up reaches the four
		-- index tabs riding on the ticket (Locker · Shop · Mastery · Profile), Left/Right moves
		-- across them, Down returns to PLAY. The Settings and Rewards seals sit by the corner, left
		-- of the tab row: Left from Locker reaches Rewards, then Settings. The Hub is the base
		-- screen, so Back has nothing to close (Y = Locker, X = Rewards, View = Settings instead).
		id = "HUB-01",
		initialFocus = "play",
		nodes = {
			play = { up = "locker" },
			locker = { left = "rewards", right = "shop", down = "play" },
			shop = { left = "locker", right = "mastery", down = "play" },
			mastery = { left = "shop", right = "profile", down = "play" },
			profile = { left = "mastery", down = "play" },
			rewards = { left = "settings", right = "locker", down = "play" },
			settings = { right = "rewards", down = "play" },
		},
		back = { kind = "none", reason = "the Hub is the base screen" },
		root = true,
	},
	{
		-- THE YARD's Hub shell (HubScreen "yard" variant): the same contract and the same four tabs
		-- (its PLAY card has Casual only; Ranked and Custom do not exist there).
		id = "HUB-01-YARD",
		initialFocus = "play",
		nodes = {
			play = { up = "locker" },
			locker = { left = "rewards", right = "shop", down = "play" },
			shop = { left = "locker", right = "mastery", down = "play" },
			mastery = { left = "shop", right = "profile", down = "play" },
			profile = { left = "mastery", down = "play" },
			rewards = { left = "settings", right = "locker", down = "play" },
			settings = { right = "rewards", down = "play" },
		},
		back = { kind = "none", reason = "the Yard shell is the base screen" },
		root = true,
	},
	{
		-- PLAY's mode card on the Hub (Screens/Hub/ModePicker): CASUAL focused first, Ranked and
		-- Custom below it (a missing mode is skipped: Custom is hidden while Custom Matches are
		-- off). B closes the card back to the Hub; nothing is chosen by closing.
		id = "HUB-MODE",
		initialFocus = "casual",
		nodes = {
			casual = { down = "ranked" },
			ranked = { up = "casual", down = "custom" },
			custom = { up = "ranked" },
		},
		back = { kind = "close", target = "hud" },
	},
	{
		-- A Hub panel (Locker, Rewards, Mastery, Profile, Ranked, Custom): focus starts on Close; B closes it.
		id = "HUB-PANEL",
		initialFocus = "close",
		nodes = {
			close = { down = "content" },
			content = { group = true, up = "close" },
		},
		back = { kind = "close", target = "hud" },
	},
	{
		-- The Curiosity Shop PROTOTYPE (Screens/Hub/CuriosityShop, behind storePreview): focus
		-- starts on the shelf's hanging tags (Left/Right moves along them, focus previews in the
		-- mirror); Left from the shelf reaches the mirror (LB / RB turn the look); Down reaches the
		-- catalog page's action, which stays disabled ("Not available in this test") and only
		-- reads. B closes the shop back to the Locker.
		-- With the Coins tab on (launchStore and launchReceipts), two header tabs sit left of the
		-- close seal: Looks · Coins.
		id = "STORE-01",
		initialFocus = "shelf",
		nodes = {
			looksTab = { right = "coinsTab", down = "shelf" },
			coinsTab = { left = "looksTab", right = "close", down = "shelf" },
			close = { left = "coinsTab", down = "shelf" },
			shelf = { group = true, up = "close", left = "mirror", down = "action" },
			mirror = { right = "shelf", up = "close" },
			action = { up = "shelf", left = "mirror" },
		},
		back = { kind = "close", target = "HUB-PANEL" },
	},
	{
		-- The Curiosity Shop's Coins tab (Screens/Hub/CoinShopPanel): focus starts on the first
		-- pack's price button; Up/Down move along the five packs, Up from the first reaches the
		-- tabs and the close seal. A buys the focused pack (the Roblox purchase window follows);
		-- while the receipt is awaited the buttons rest. B closes the shop back to the Locker.
		id = "STORE-02",
		initialFocus = "packs",
		nodes = {
			looksTab = { right = "coinsTab", down = "packs" },
			coinsTab = { left = "looksTab", right = "close", down = "packs" },
			close = { left = "coinsTab", down = "packs" },
			packs = { group = true, up = "coinsTab" },
		},
		back = { kind = "close", target = "HUB-PANEL" },
	},
	{
		-- The Curiosity Shop v2 (Screens/Hub/ShopV2, docs/design/SHOP_PRESENTATION_V2.md): focus
		-- starts on the small category rail (the active tag lit; Left/Right move along the tags,
		-- focus previews the shelf and A enters it). Down reaches the tray of five packs (Left/
		-- Right choose a pack: focus is selection, the hero swaps live and nothing is bought);
		-- Down again reaches the BUY ticket (A presses it; the server's receipt is the
		-- confirmation). Up reverses. Right from the rail reaches the close seal. B steps back one
		-- level (ticket to tray to rail) and, from the rail, closes the shop to the Locker. The
		-- ticket is absent on a coming-soon sign, so the tray's Down then has nowhere to go and
		-- stays put. LB / RB switch category from anywhere.
		id = "SHOP-01",
		initialFocus = "rail",
		nodes = {
			rail = { group = true, right = "close", down = "tray" },
			close = { left = "rail", down = "ticket" },
			tray = { group = true, up = "rail", down = "ticket" },
			ticket = { up = "tray" },
		},
		back = { kind = "close", target = "HUB-PANEL" },
	},
	{
		-- The Profile book (Screens/Hub/ProfileBook): three bookmarks on its top edge (Keeper ·
		-- Record · Candles) and the close seal. Focus starts on the open bookmark; A opens a
		-- bookmark's spread, LB / RB turn the pages too; the pages are read-only. B closes it.
		id = "HUB-PROFILE",
		initialFocus = "keeper",
		nodes = {
			keeper = { right = "record" },
			record = { left = "keeper", right = "candles" },
			candles = { left = "record", right = "close" },
			close = { left = "candles" },
		},
		back = { kind = "close", target = "hud" },
	},
	{
		-- First Hub arrival after graduating: Let's go completes graduation; B or Close only
		-- closes the card.
		id = "GRAD-01",
		initialFocus = "letsGo",
		nodes = {
			letsGo = { up = "close" },
			close = { down = "letsGo" },
		},
		back = { kind = "close", target = "hud" },
	},
	{
		-- Monster select (Match/MonsterSelect) on a match place: the rail of doorway cards (one
		-- monster each; each has exactly one attack, so there is no attack choice) and READY,
		-- focused first. The timer is the server's; LB/RB step the rail.
		id = "LS-01",
		initialFocus = "ready",
		nodes = {
			rail = { group = true, down = "ready", right = "ready" },
			ready = { up = "rail", left = "rail" },
		},
		back = { kind = "none", reason = "match loadout is timed by the server" },
		timed = true,
	},
	{
		-- Monster select on a Hub, before the lock: the body is still in the plaza, so Back (or the
		-- back seal) tucks the select away and the Gate Ticket reads READY to reopen it.
		id = "LS-01-HUB",
		initialFocus = "ready",
		nodes = {
			back = { down = "rail", right = "ready" },
			rail = { group = true, up = "back", down = "ready", right = "ready" },
			ready = { up = "rail", left = "rail" },
		},
		back = { kind = "close", target = "hud" },
		timed = true,
	},
	{
		-- Join in progress: change the pick or Jump in (focused first); B also jumps in with the
		-- current pick. The quick loadout closes on its own (Staging.QUICK_LOADOUT_SECONDS).
		id = "JIP-01",
		initialFocus = "jumpIn",
		nodes = {
			rail = { group = true, down = "jumpIn" },
			jumpIn = { up = "rail" },
		},
		back = { kind = "action", target = "jumpIn" },
		timed = true,
	},
	{
		-- Top 3 (Match/Postmatch): CONTINUE skips ahead to the scoreboard (B too); the screen
		-- continues by itself after 6 s.
		id = "PM-10",
		initialFocus = "continue",
		nodes = { continue = {} },
		back = { kind = "action", target = "skip" },
		timed = true,
	},
	{
		-- Scoreboard: the own row is a read-only focus stop so a controller player can find it;
		-- CONTINUE moves on to the rewards.
		id = "PM-20",
		initialFocus = "continue",
		nodes = {
			ownRow = { down = "continue" },
			continue = { up = "ownRow" },
		},
		back = { kind = "none", reason = "results advance on the server" },
		timed = true,
	},
	{
		-- The choice under the rewards (Match/Postmatch): PLAY NEXT / PLAY AGAIN focused first, BACK
		-- TO TOWN / BACK TO SPOOKSIDE beside it; the automatic return bounds it. Back moves focus
		-- to the secondary; it never chooses by itself.
		id = "PM-40",
		initialFocus = "primary",
		nodes = {
			primary = { left = "secondary" },
			secondary = { right = "primary" },
		},
		back = { kind = "node", target = "secondary" },
		timed = true,
	},
	{
		-- Settings (SettingsPanel): one scrolling list of rows, DONE focused first. B saves and
		-- closes like DONE.
		id = "ST-01",
		initialFocus = "done",
		nodes = {
			rows = { group = true, down = "done" },
			done = { up = "rows" },
		},
		back = { kind = "close", target = "opener" },
	},
}

local SliceFocusMaps = {}

SliceFocusMaps.SCREENS = table.freeze(SCREENS)

function SliceFocusMaps.get(id: string): Screen?
	for _, screen in SCREENS do
		if screen.id == id then
			return screen
		end
	end
	return nil
end

-- Every problem across all slice screens, plus duplicate ids.
function SliceFocusMaps.problems(): { string }
	local problems: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, screen in SCREENS do
		if seen[screen.id] then
			table.insert(problems, "duplicate focus contract " .. screen.id)
		end
		seen[screen.id] = true
		for _, problem in FocusGraph.problems(screen) do
			table.insert(problems, problem)
		end
	end
	return problems
end

return table.freeze(SliceFocusMaps)
