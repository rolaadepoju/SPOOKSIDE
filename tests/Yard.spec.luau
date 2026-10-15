--!strict
-- THE YARD (docs/architecture/THE_YARD.md): the layout fits and nothing overlaps, bodies stand in
-- the right place for each phase, the Monster Hall's door states come from a player's own roster
-- (and one player's never touches another's), and graduation waits for the round to end, opens the
-- gate for the graduate alone and hands them to the platform's existing graduation path.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MatchCycle = require(Shared.Match.MatchCycle)
local MatchTypes = require(Shared.Match.MatchTypes)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local DoorState = require(Shared.Maps.Yard.DoorState)
local Layout = require(Shared.Maps.Yard.Layout)
local YardGraduation = require(Shared.Maps.Yard.YardGraduation)
local BeginnerRuntime = require(Server.Platform.BeginnerRuntime)

local MONSTERS = { "werewolf", "witch", "ghost", "skeleton" }

local function inside(r: Layout.Rect, x: number, z: number): boolean
	return Layout.inRect(r, x, z)
end

local function level(profile: any, value: number)
	profile.Progression.Level = value
	profile.Beginner.Graduated = false
end

return {
	["layout: every district fits inside the Yard and no two overlap"] = function()
		local districts = Layout.DISTRICTS
		Expect.truthy(#districts >= 5)
		for i, a in districts do
			Expect.truthy(
				a.xMin >= Layout.BOUNDS.xMin
					and a.xMax <= Layout.BOUNDS.xMax
					and a.zMin >= Layout.BOUNDS.zMin
					and a.zMax <= Layout.BOUNDS.zMax,
				a.id .. " inside the Yard"
			)
			for j = i + 1, #districts do
				local b = districts[j]
				Expect.falsy(Layout.overlaps(a, b), a.id .. " overlaps " .. b.id)
			end
		end
	end,

	["layout: the Yard sits clear of the arena's walls, north is the way to the arena"] = function()
		local arena, yard = Layout.ARENA_BOUNDS, Layout.BOUNDS
		Expect.falsy(Layout.overlaps(arena, yard))
		Expect.truthy(yard.zMin - arena.zMax >= Layout.ARENA_GAP, "a gap between the walls")
		Expect.equal(Layout.KEEP_GATE.center.z, yard.zMin, "the Keep Gate is the north edge")
		Expect.truthy(Layout.OLD_GATE.z < arena.zMax, "the Old Gate is the arena's own")
		Expect.truthy(math.abs(Layout.KEEP_GATE.center.x - Layout.OLD_GATE.x) < 1, "one line")
		Expect.equal(Layout.GRAD_GATE.center.z, yard.zMax, "the Graduation Gate is the far edge")
		local width, depth = yard.xMax - yard.xMin, yard.zMax - yard.zMin
		Expect.truthy(width <= 140 and depth <= 140, "compact")
	end,

	["layout: four distinct monster doors in the Hall, displays in front, spaced for a house each"] = function()
		Expect.equal(#Layout.DOORS, 4)
		local seen = {}
		for i, door in Layout.DOORS do
			Expect.truthy(MonsterCatalog.get(door.monster), door.monster .. " is a catalog monster")
			Expect.truthy(
				MonsterRoster.isLaunch(door.monster),
				door.monster .. " is a launch monster"
			)
			Expect.falsy(seen[door.monster], "one door per monster")
			seen[door.monster] = true
			Expect.equal(
				door.asset,
				"YARD_Door_"
					.. string.upper(string.sub(door.monster, 1, 1))
					.. string.sub(door.monster, 2)
			)
			Expect.truthy(
				inside(Layout.HALL, door.pivot.x, door.pivot.z),
				door.monster .. " door in the Hall"
			)
			Expect.truthy(
				inside(Layout.HALL, door.display.x, door.display.z),
				"display in the Hall"
			)
			Expect.truthy(
				door.display.x > door.pivot.x,
				"the display stands in front (toward the yard)"
			)
			Expect.truthy(door.pivot.x - Layout.BOUNDS.xMin < 1.5, "against the west wall")
			Expect.equal(Layout.door(door.monster), door)
			if i > 1 then
				local gap = door.pivot.z - Layout.DOORS[i - 1].pivot.z
				Expect.truthy(gap >= 14, "room for a house behind each door")
			end
		end
		Expect.equal(Layout.door("nobody"), nil)
	end,

	["layout: spawns ring the bell inside the plaza, candles line the graduation path"] = function()
		Expect.equal(#Layout.SPAWNS, 16, "a full server of spawns")
		local half = Layout.BELL.size / 2
		for i, spot in Layout.SPAWNS do
			Expect.truthy(Layout.inYard(spot.x, spot.z), "spawn " .. i .. " in the Yard")
			Expect.truthy(
				Layout.flatDistance(spot, Layout.PLAZA.center) <= Layout.PLAZA.radius,
				"spawn " .. i .. " on the plaza"
			)
			local clear = math.abs(spot.x - Layout.BELL.center.x) > half + 2
				or math.abs(spot.z - Layout.BELL.center.z) > half + 2
			Expect.truthy(clear, "spawn " .. i .. " clear of the bell tower")
			for j = i + 1, #Layout.SPAWNS do
				Expect.truthy(Layout.flatDistance(spot, Layout.SPAWNS[j]) >= 4, "spawns apart")
			end
		end
		for i, candle in Layout.CANDLES do
			Expect.truthy(
				inside(Layout.GRAD_PATH, candle.x, candle.z),
				"candle " .. i .. " on the path"
			)
		end
		for i, lamp in Layout.LAMPS do
			Expect.truthy(Layout.inYard(lamp.at.x, lamp.at.z), "lamp " .. i .. " in the Yard")
			for _, district in { Layout.KEEP_PATH, Layout.GRAD_PATH } do
				Expect.falsy(
					inside(district, lamp.at.x, lamp.at.z),
					"lamp " .. i .. " off the path"
				)
			end
		end
		-- The threshold is past the leaves, outside the walkable Yard.
		local gate = Layout.GRAD_GATE
		Expect.falsy(Layout.inGradThreshold(gate.center.x, gate.center.z - 1), "before the gate")
		Expect.truthy(Layout.inGradThreshold(gate.center.x, gate.center.z + 3), "in the alcove")
		Expect.falsy(Layout.inGradThreshold(gate.center.x + gate.width, gate.center.z + 3))
		Expect.falsy(Layout.inYard(gate.center.x, gate.center.z + 3))
	end,

	["bodies: the Yard between rounds, the arena from the lock to the rewards"] = function()
		for _, phase in MatchTypes.PHASES do
			local expected = if phase == "Waiting"
					or phase == "Loadout"
					or phase == "Closed"
				then "yard"
				else "arena"
			Expect.equal(Layout.zoneFor(phase), expected, phase)
		end
		Expect.equal(Layout.zoneFor(nil), "yard", "before the match service publishes")
		Expect.truthy(Layout.keepGateOpen("Loading"))
		Expect.falsy(Layout.keepGateOpen("Live"))
	end,

	["doors: derived from the roster, expressed with light, material and motion"] = function()
		local view: DoorState.RosterView = {
			equipped = "werewolf",
			owned = { "werewolf", "ghost" },
			monsters = {
				{ id = "werewolf" },
				{ id = "witch", unlockLevel = 2 },
				{ id = "ghost" },
				{ id = "skeleton", unlockLevel = 4 },
			},
			pending = { options = { "witch" }, available = true },
		}
		local doors = DoorState.derive(view, MONSTERS)
		Expect.equal(doors.werewolf.state, "selected")
		Expect.equal(doors.ghost.state, "owned")
		Expect.equal(doors.witch.state, "available")
		Expect.truthy(doors.witch.canChoose)
		Expect.equal(doors.skeleton.state, "locked")
		Expect.equal(doors.skeleton.unlockLevel, 4)
		Expect.falsy(doors.werewolf.canChoose or doors.ghost.canChoose or doors.skeleton.canChoose)
		Expect.equal(DoorState.line(doors.skeleton), "LEVEL 4")
		Expect.equal(DoorState.line(doors.witch), "CHOOSE ME")

		-- Mid-round the offer still shows, but cannot be taken until the round ends.
		local waiting = table.clone(view)
		waiting.pending = { options = { "witch" }, available = false }
		local held = DoorState.derive(waiting, MONSTERS).witch
		Expect.equal(held.state, "available")
		Expect.falsy(held.canChoose)
		Expect.equal(DoorState.line(held), "AFTER THIS ROUND")

		-- No roster yet: every door sealed, nothing choosable.
		for _, door in DoorState.derive(nil, MONSTERS) do
			Expect.equal(door.state, "locked")
			Expect.falsy(door.canChoose)
		end

		-- Each state differs in more than opacity: light, motion and dressing.
		local seen: { [string]: boolean } = {}
		for _, state in DoorState.STATES do
			local look = DoorState.look(state)
			local key = string.format(
				"%d|%.2f|%s|%s|%s",
				look.leafAngle,
				look.glow,
				tostring(look.pulse),
				tostring(look.lockBar),
				tostring(look.interior)
			)
			Expect.falsy(seen[key], state .. " looks like another state")
			seen[key] = true
		end
		Expect.truthy(DoorState.look("locked").lockBar and DoorState.look("locked").glow == 0)
		Expect.truthy(
			DoorState.look("available").pulse and DoorState.look("available").leafAngle > 0
		)
		Expect.truthy(DoorState.look("selected").leafAngle > DoorState.look("available").leafAngle)

		-- Graduation lights every door, choosing nothing.
		for _, door in DoorState.graduation(doors) do
			Expect.equal(door.state, "selected")
			Expect.falsy(door.canChoose)
		end
		Expect.equal(doors.skeleton.state, "locked", "the source doors are untouched")
	end,

	["doors: each player's doors come from their own roster only"] = function()
		local a: DoorState.RosterView = { equipped = "witch", owned = { "witch" } }
		local b: DoorState.RosterView = {
			owned = { "skeleton" },
			pending = { options = { "ghost", "werewolf" }, available = true },
		}
		local all = DoorState.forPlayers({ [1] = a, [2] = b }, MONSTERS)
		Expect.equal(all[1].witch.state, "selected")
		Expect.equal(all[2].witch.state, "locked")
		Expect.equal(all[1].ghost.state, "locked")
		Expect.equal(all[2].ghost.state, "available")
		Expect.truthy(all[1] ~= all[2] and all[1].witch ~= all[2].witch, "no shared tables")
		-- Player 2 chooses the Ghost: player 1's doors do not move.
		local before = DoorState.derive(a, MONSTERS)
		b.owned = { "skeleton", "ghost" }
		b.pending = nil
		local after = DoorState.forPlayers({ [1] = a, [2] = b }, MONSTERS)
		Expect.equal(after[2].ghost.state, "owned")
		for _, monster in MONSTERS do
			Expect.equal(after[1][monster].state, before[monster].state, monster)
		end
	end,

	["graduation: waits for the round to end, then the gate beat, walk-through or timeout"] = function()
		local state = YardGraduation.new()
		-- Every in-play phase holds, and begins nothing.
		for _, phase in MatchTypes.PHASES do
			if phase ~= "Waiting" and phase ~= "Closed" then
				Expect.falsy(YardGraduation.release(state, 1, phase, 10), phase)
				Expect.equal(state.beats[1], nil, phase .. " begins no beat")
			end
		end
		-- The round closed: the first ask begins the beat; the gate opens after OPEN_DELAY.
		Expect.falsy(YardGraduation.release(state, 1, "Closed", 100))
		Expect.equal(YardGraduation.view(state, 1, 100).stage, "waking")
		Expect.equal(YardGraduation.view(state, 1, 100).line, YardGraduation.LINE)
		Expect.falsy(YardGraduation.cross(state, 1, 100.5), "not through a shut gate")
		Expect.falsy(YardGraduation.release(state, 1, "Closed", 100.5))
		local open = 100 + YardGraduation.OPEN_DELAY
		Expect.truthy(YardGraduation.gateOpen(state, 1, open))
		Expect.equal(YardGraduation.view(state, 1, open).stage, "open")
		Expect.truthy(YardGraduation.cross(state, 1, open + 1))
		Expect.truthy(YardGraduation.release(state, 1, "Closed", open + 1.2), "walked through")
		Expect.equal(YardGraduation.view(state, 1, open + 1.2).stage, "leaving")
		Expect.truthy(YardGraduation.release(state, 1, "Closed", open + 2), "stays released")

		-- Nobody walks: the timeout releases them, inside the gap before the next round.
		local idle = YardGraduation.new()
		YardGraduation.release(idle, 2, "Waiting", 0)
		Expect.falsy(YardGraduation.release(idle, 2, "Waiting", YardGraduation.TIMEOUT - 0.1))
		Expect.truthy(YardGraduation.release(idle, 2, "Waiting", YardGraduation.TIMEOUT))
		Expect.truthy(YardGraduation.TIMEOUT < MatchCycle.NEXT_ROUND_SECONDS)

		-- A round that starts first cancels the unreleased beat; it begins again after that round.
		local cut = YardGraduation.new()
		YardGraduation.release(cut, 3, "Closed", 0)
		Expect.falsy(YardGraduation.release(cut, 3, "Loadout", 1))
		Expect.equal(cut.beats[3], nil)
		YardGraduation.release(cut, 4, "Closed", 0)
		YardGraduation.roundStarted(cut)
		Expect.equal(cut.beats[4], nil)
		Expect.falsy(YardGraduation.release(cut, 4, "Closed", 50), "a fresh beat")
		Expect.equal(cut.beats[4].startedAt, 50)
		YardGraduation.leave(cut, 4)
		Expect.equal(YardGraduation.view(cut, 4, 51).stage, "none")
	end,

	["graduation: per player, the others keep playing"] = function()
		local state = YardGraduation.new()
		YardGraduation.release(state, 1, "Closed", 0)
		Expect.equal(YardGraduation.view(state, 2, 1).stage, "none", "player 2 sees no beat")
		Expect.falsy(YardGraduation.gateOpen(state, 2, 10))
		Expect.falsy(YardGraduation.cross(state, 2, 10), "nobody else walks through their gate")
		Expect.truthy(YardGraduation.gateOpen(state, 1, 10))
	end,

	["platform: the Beginner hand-off waits for the Yard's beat, never mid-round"] = function()
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(1, function(p)
			level(p, 5)
		end)
		beginner.join(2, function(p)
			level(p, 3)
		end)
		local beats = YardGraduation.new()
		local now = 0
		local asked: { [number]: boolean } = {}
		beginner.server.beginnerYard = {
			release = function(userId: number): boolean
				asked[userId] = true
				return YardGraduation.release(beats, userId, beginner.server.localPhase, now)
			end,
		}
		for _, phase in { "Loadout", "Live", "Rewards" } do
			beginner.server.localPhase = phase
			Expect.deepEqual(BeginnerRuntime.tick(beginner.server), {}, phase)
		end
		Expect.equal(asked[1], nil, "the Yard is never asked mid-round")
		beginner.server.localPhase = "Closed"
		Expect.deepEqual(BeginnerRuntime.tick(beginner.server), {}, "the beat begins")
		Expect.truthy(asked[1])
		Expect.equal(asked[2], nil, "a Level 3 player is never part of it")
		Expect.equal(#beginner.ctx.teleport.calls, 0)
		now = YardGraduation.OPEN_DELAY + 0.5
		YardGraduation.cross(beats, 1, now)
		Expect.deepEqual(BeginnerRuntime.tick(beginner.server), { 1 }, "walked through")
		local call = beginner.ctx.teleport.calls[1]
		Expect.deepEqual(call.userIds, { 1 })
		Expect.equal(call.data and call.data.purpose, "graduation")
		Expect.truthy(beginner.ctx.push.last(1, "graduation"), "the existing graduation push")
	end,
}
