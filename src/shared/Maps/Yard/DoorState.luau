--!strict
-- The Monster Hall's doors, per player (docs/architecture/THE_YARD.md §3). Pure: each client derives
-- ITS OWN doors from ITS OWN published roster (PlayerGui.SpkData.Roster, Meta/MonsterRoster.View,
-- read through Platform/RosterClient), so every player sees their own roster on the same four
-- doors. Nothing here decides anything: the server owns the roster and `roster.choose`.
--
--   locked     not owned and not on offer: a sealed iron bar, a dark window, the leaf shut
--   owned      a warm lit window, the leaf shut, a soft candle flicker
--   available  on offer in the open unlock choice: the candle-wake pulse, the leaf ajar, inviting;
--              `canChoose` is false while the player's round is in play (finish it first)
--   selected   the equipped monster: the leaf open on a warm interior
--
-- `look` turns a state into light, material and motion for the presentation (never only opacity).

local DoorState = {}

export type State = "locked" | "owned" | "available" | "selected"

export type Door = {
	monster: string,
	state: State,
	canChoose: boolean, -- a CHOOSE at this door would be accepted now (the server still decides)
	unlockLevel: number?, -- locked launch doors: the level it can unlock at
}

-- The subset of Meta/MonsterRoster.View the doors read (a decoded JSON table on the client).
export type RosterView = {
	equipped: string?,
	owned: { string }?,
	monsters: { { id: string, unlockLevel: number? } }?,
	pending: { options: { string }?, available: boolean? }?,
}

export type Look = {
	leafAngle: number, -- degrees the leaf swings open
	glow: number, -- window/lamp brightness (0 = dark)
	pulse: boolean, -- the candle-wake pulse (inviting)
	lockBar: boolean, -- the sealed iron bar across the doorway
	interior: boolean, -- the warm interior shows through the open leaf
	warm: boolean, -- warm candle colour (false: cold moonlit iron)
}

DoorState.STATES = table.freeze({ "locked", "owned", "available", "selected" } :: { State })

local LOOKS: { [State]: Look } = {
	locked = table.freeze({
		leafAngle = 0,
		glow = 0,
		pulse = false,
		lockBar = true,
		interior = false,
		warm = false,
	}),
	owned = table.freeze({
		leafAngle = 0,
		glow = 1.1,
		pulse = false,
		lockBar = false,
		interior = false,
		warm = true,
	}),
	available = table.freeze({
		leafAngle = 22,
		glow = 1.6,
		pulse = true,
		lockBar = false,
		interior = true,
		warm = true,
	}),
	selected = table.freeze({
		leafAngle = 96,
		glow = 2.2,
		pulse = false,
		lockBar = false,
		interior = true,
		warm = true,
	}),
}

function DoorState.look(state: State): Look
	return LOOKS[state]
end

-- The plaque's second line under the monster's name (this player's own state).
function DoorState.line(door: Door): string
	if door.state == "selected" then
		return "PLAYING AS"
	elseif door.state == "owned" then
		return "YOURS"
	elseif door.state == "available" then
		return if door.canChoose then "CHOOSE ME" else "AFTER THIS ROUND"
	end
	return if door.unlockLevel then string.format("LEVEL %d", door.unlockLevel) else "LOCKED"
end

-- One door from one player's roster view. A missing view (not published yet) reads locked.
function DoorState.door(view: RosterView?, monster: string): Door
	local owned = view ~= nil and view.owned ~= nil and table.find(view.owned, monster) ~= nil
	local unlockLevel: number? = nil
	if view and view.monsters then
		for _, entry in view.monsters do
			if entry.id == monster then
				unlockLevel = entry.unlockLevel
			end
		end
	end
	if owned then
		local selected = view ~= nil and view.equipped == monster
		return {
			monster = monster,
			state = if selected then "selected" else "owned",
			canChoose = false,
			unlockLevel = nil,
		}
	end
	local pending = view and view.pending
	local offered = pending ~= nil
		and pending.options ~= nil
		and table.find(pending.options, monster) ~= nil
	if offered then
		return {
			monster = monster,
			state = "available",
			canChoose = (pending :: any).available == true,
			unlockLevel = unlockLevel,
		}
	end
	return { monster = monster, state = "locked", canChoose = false, unlockLevel = unlockLevel }
end

-- Every door for one player, keyed by monster id. Fresh tables every call.
function DoorState.derive(view: RosterView?, monsters: { string }): { [string]: Door }
	local doors = {}
	for _, monster in monsters do
		doors[monster] = DoorState.door(view, monster)
	end
	return doors
end

-- Every player's doors from their own views: one player's roster never changes another's doors.
function DoorState.forPlayers(
	views: { [number]: RosterView? },
	monsters: { string }
): { [number]: { [string]: Door } }
	local out = {}
	for userId, view in views do
		out[userId] = DoorState.derive(view, monsters)
	end
	return out
end

-- The graduation beat: every door lights and opens for the graduating player (their own view
-- only). Nothing is chosen by it.
function DoorState.graduation(doors: { [string]: Door }): { [string]: Door }
	local out = {}
	for monster, door in doors do
		local lit: Door = {
			monster = monster,
			state = "selected",
			canChoose = false,
			unlockLevel = door.unlockLevel,
		}
		out[monster] = lit
	end
	return out
end

return table.freeze(DoorState)
