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
-- stamp, the outro chip, Top 3, the match transition, the Keep HUD in play and the Beginner
-- post-match card BEG-04, whose next round starts by itself) have no entry.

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
		-- Beginner menu (View/Back in First Haunt). No PLAY: Beginner rounds start by themselves
		-- on the same server (Match/MatchCycle).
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
		-- Hub HUD (HubScreen): PLAY on the Current Game card, the menu column on the left. The
		-- base screen of the Hub, so Back has nothing to close.
		id = "HUB-01",
		initialFocus = "play",
		nodes = {
			play = { left = "locker" },
			locker = { down = "rewards", right = "play" },
			rewards = { up = "locker", down = "profile", right = "play" },
			profile = { up = "rewards", down = "settings", right = "play" },
			settings = { up = "profile", down = "ranked", right = "play" },
			ranked = { up = "settings", right = "play" },
		},
		back = { kind = "none", reason = "the Hub HUD is the base screen" },
		root = true,
	},
	{
		-- A Hub panel (Locker, Rewards, Profile, Ranked): focus starts on Close; B closes it.
		id = "HUB-PANEL",
		initialFocus = "close",
		nodes = {
			close = { down = "content" },
			content = { group = true, up = "close" },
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
		-- Match loadout (MatchScreens): one Pick per card (each monster has one starter attack, so
		-- there is no attack choice) and READY, focused first. The timer is the server's.
		id = "LS-01",
		initialFocus = "ready",
		nodes = {
			rail = { group = true, down = "ready" },
			ready = { up = "rail" },
		},
		back = { kind = "none", reason = "match loadout is timed by the server" },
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
		-- Scoreboard: the own row is a read-only focus stop so a controller player can find it.
		id = "PM-20",
		initialFocus = "ownRow",
		nodes = {
			ownRow = { down = "continue" },
			continue = { up = "ownRow" },
		},
		back = { kind = "none", reason = "results advance on the server" },
		timed = true,
		planned = true,
	},
	{
		id = "PM-30",
		initialFocus = "continue",
		nodes = { continue = {} },
		back = { kind = "none", reason = "results advance on the server" },
		timed = true,
		planned = true,
	},
	{
		-- Decision (Match place): Play again (focused first) and Back to Spookside; the automatic
		-- return bounds it. Back moves focus to the secondary; it never starts travel by itself.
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
