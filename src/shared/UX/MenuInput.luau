--!strict
-- Which gameplay input lives while menus are open (UI/Kit applies it to the player's server-built
-- GameplayInput context: Dash, Grab, Monster Attack). Pure, so the rules are headless-tested
-- (tests/Camera.spec.luau).
--
--   * In the Hub plaza (a social, queued or still-choosing player) the gameplay actions are off:
--     they belong to the players in the Hub's Casual round.
--   * A blocking menu turns each action off, so gamepad B never dashes behind a menu and taps on
--     the HUD's touch buttons do nothing; they come back with the last menu.
--   * A menu never cuts a press: an action already held when a menu opens stays live until the
--     player lets go, then waits for the menu to close. Grab/Throw throws on release, so cutting
--     it would throw the pumpkin (or leave its state stuck) because a menu opened, not because
--     the player let go. A release is the only thing a held action can still do, and it is the
--     player's own.

local MenuInput = {}

-- Hub CasualState values whose players are in the plaza (their body joins the round at the lock).
MenuInput.PLAZA = table.freeze({
	social = true,
	queued = true,
	loadout = true,
	ready = true,
} :: { [string]: boolean })

function MenuInput.inPlaza(casualState: unknown): boolean
	return typeof(casualState) == "string" and MenuInput.PLAZA[casualState] == true
end

-- The gameplay context itself: off in the Hub plaza, on everywhere else.
function MenuInput.contextEnabled(casualState: unknown): boolean
	return not MenuInput.inPlaza(casualState)
end

-- One gameplay action: on without a menu; with one, only while the player still holds it.
function MenuInput.actionEnabled(menuOpen: boolean, held: boolean): boolean
	return not menuOpen or held
end

return table.freeze(MenuInput)
