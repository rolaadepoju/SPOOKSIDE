--!strict
-- Controller focus contracts for every interactive player-slice screen
-- (docs/ux/overnight-player-slice/INPUT_MATRIX.md). Each entry names its focus roles, the
-- deterministic initial focus, the links between roles and what Back does; `FocusGraph.problems`
-- checks every entry in the headless specs, so a screen cannot ship with a focus trap or an
-- undeclared Back. Roles are abstract ("rail", "ready"); Figma owns the layout and the client
-- maps each role to its GuiObject. A role marked `group` moves focus inside itself (a card rail)
-- and is entered and left as one stop.
--
-- Screens without focusable controls (loading cards, the Ending stamp, the outro chip, Top 3,
-- the match transition and the Keep HUD in play) have no entry: any button there either does
-- nothing or skips, as their screen specs say.

local FocusGraph = require(script.Parent.FocusGraph)

type Screen = FocusGraph.Screen

local SCREENS: { Screen } = {
	{
		-- First monster choice: two presses to commit, so a button held through loading cannot
		-- pick. The 60 s auto-pick bounds the screen.
		id = "FTUE-02",
		initialFocus = "cards",
		nodes = {
			cards = { group = true, down = "pick" },
			pick = { up = "cards" },
		},
		back = { kind = "none", reason = "the first pick is required; 60 s idle picks for you" },
		timed = true,
	},
	{
		-- Lesson fallback L4: the only control during lessons.
		id = "FTUE-L4",
		initialFocus = "help",
		nodes = { help = {} },
		back = { kind = "close", target = "lesson" },
	},
	{
		id = "HLP-01",
		initialFocus = "close",
		nodes = { close = {} },
		back = { kind = "close", target = "opener" },
	},
	{
		-- Beginner menu (View/Back in First Haunt).
		id = "BEG-01",
		initialFocus = "play",
		nodes = {
			play = { down = "monster" },
			monster = { up = "play", down = "road" },
			road = { up = "monster", down = "settings" },
			settings = { up = "road", down = "help" },
			help = { up = "settings" },
		},
		back = { kind = "close", target = "hud" },
	},
	{
		-- Travel to the Hub failed three times: Back closes the card onto the Beginner HUD,
		-- whose PLAY becomes "Go to Spookside".
		id = "GRAD-00",
		initialFocus = "retry",
		nodes = { retry = {} },
		back = { kind = "close", target = "BEG-01" },
	},
	{
		-- Hub menu (View/Back in the Hub). Only entries that work in the slice.
		id = "HUB-01",
		initialFocus = "play",
		nodes = {
			play = { down = "settings" },
			settings = { up = "play", down = "help" },
			help = { up = "settings" },
		},
		back = { kind = "close", target = "hud" },
	},
	{
		-- Play Again arrival: 3 s to cancel before the join is sent.
		id = "HUB-11P",
		initialFocus = "cancel",
		nodes = { cancel = {} },
		back = { kind = "action", target = "cancel" },
		timed = true,
	},
	{
		-- Match loadout. X is READY from anywhere; the timer is the server's.
		id = "LS-01",
		initialFocus = "rail",
		nodes = {
			rail = { group = true, up = "attack", down = "ready" },
			attack = { group = true, down = "rail" },
			ready = { up = "rail" },
		},
		back = { kind = "none", reason = "match loadout is timed by the server" },
		timed = true,
	},
	{
		-- Ready: Change returns to picking; the timer keeps running.
		id = "LS-03",
		initialFocus = "change",
		nodes = { change = {} },
		back = { kind = "action", target = "unready" },
		timed = true,
	},
	{
		-- Join in progress: Jump in or change once; 8 s window.
		id = "JIP-01",
		initialFocus = "jumpIn",
		nodes = {
			jumpIn = { left = "change" },
			change = { right = "jumpIn" },
		},
		back = { kind = "none", reason = "the quick loadout resolves on its own in 8 s" },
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
	},
	{
		id = "PM-30",
		initialFocus = "continue",
		nodes = { continue = {} },
		back = { kind = "none", reason = "results advance on the server" },
		timed = true,
	},
	{
		-- Decision: Back moves focus to the secondary; it never starts travel by itself.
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
		-- Party member: the leader decides; the automatic return bounds the screen.
		id = "PM-40-member",
		initialFocus = "leaveParty",
		nodes = { leaveParty = {} },
		back = { kind = "none", reason = "the party leader decides; automatic return" },
		timed = true,
	},
	{
		id = "BEG-04",
		initialFocus = "primary",
		nodes = {
			primary = { left = "secondary" },
			secondary = { right = "primary" },
		},
		back = { kind = "node", target = "secondary" },
	},
	{
		-- Settings, Sound tab (the other tabs follow the same vertical pattern; LB/RB switch tabs).
		id = "ST-01",
		initialFocus = "master",
		nodes = {
			master = { down = "music" },
			music = { up = "master", down = "sfx" },
			sfx = { up = "music", down = "ambience" },
			ambience = { up = "sfx", down = "reset" },
			reset = { up = "ambience" },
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
