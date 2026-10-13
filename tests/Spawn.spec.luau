--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local SpawnResolver = require(ReplicatedStorage.Shared.Spawning.SpawnResolver)

local CENTER = Vector3.new(0, 0, 0)

local function ring(
	count: number,
	radius: number,
	group: string,
	prefix: string
): { SpawnResolver.Point }
	local points = {}
	for i = 1, count do
		local angle = (i - 1) * 2 * math.pi / count
		table.insert(points, {
			id = string.format("%s%02d", prefix, i),
			position = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius),
			group = group,
		})
	end
	return points
end

local function players(count: number, group: (number) -> string): { SpawnResolver.Participant }
	local list = {}
	for i = 1, count do
		table.insert(list, { id = 1000 + i * 7, group = group(i) })
	end
	return list
end

local function ffa(_: number): string
	return "ffa"
end

local function minSeparation(result: { [number]: SpawnResolver.Assignment }): number
	local positions = {}
	for _, assignment in result do
		table.insert(positions, assignment.position)
	end
	local nearest = math.huge
	for i = 1, #positions do
		for j = i + 1, #positions do
			nearest = math.min(nearest, (positions[i] - positions[j]).Magnitude)
		end
	end
	return nearest
end

return {
	["16 players get 16 unique points in free-for-all"] = function()
		local result = SpawnResolver.assign(
			ring(16, 60, "ffa", "F"),
			players(16, ffa),
			{ fallbackCenter = CENTER }
		)
		local used: { [string]: boolean } = {}
		local count = 0
		for _, assignment in result do
			count += 1
			Expect.truthy(assignment.pointId, "authored point")
			Expect.falsy(used[assignment.pointId :: string], "duplicate point")
			used[assignment.pointId :: string] = true
			Expect.falsy(assignment.shared)
		end
		Expect.equal(count, 16)
	end,

	["a small lobby is spread across the map, not packed together"] = function()
		local result = SpawnResolver.assign(
			ring(16, 60, "ffa", "F"),
			players(4, ffa),
			{ fallbackCenter = CENTER }
		)
		-- Four players on a 60-stud ring of 16 points: spread placement keeps them ~85 studs apart.
		Expect.truthy(minSeparation(result) > 80, "min separation " .. minSeparation(result))
	end,

	["assignment is deterministic and independent of join order"] = function()
		local points = ring(16, 60, "ffa", "F")
		local list = players(10, ffa)
		local reversed = {}
		for i = #list, 1, -1 do
			table.insert(reversed, list[i])
		end
		local a = SpawnResolver.assign(points, list, { fallbackCenter = CENTER })
		local b = SpawnResolver.assign(points, reversed, { fallbackCenter = CENTER })
		for id, assignment in a do
			Expect.equal(b[id].pointId, assignment.pointId)
		end
	end,

	["8v8 teams spawn only in their own group"] = function()
		local points = ring(8, 40, "teamA", "A")
		for _, point in ring(8, 40, "teamB", "B") do
			table.insert(points, {
				id = point.id,
				position = point.position + Vector3.new(200, 0, 0),
				group = "teamB",
			})
		end
		local team = function(i: number): string
			return if i % 2 == 0 then "teamA" else "teamB"
		end
		local list = players(16, team)
		local result = SpawnResolver.assign(points, list, { fallbackCenter = CENTER })
		local used: { [string]: boolean } = {}
		for _, participant in list do
			local assignment = result[participant.id]
			local prefix = string.sub(assignment.pointId :: string, 1, 1)
			Expect.equal(prefix, if participant.group == "teamA" then "A" else "B")
			Expect.falsy(used[assignment.pointId :: string])
			used[assignment.pointId :: string] = true
		end
	end,

	["too few points: reuse with offsets, never stacked"] = function()
		local result = SpawnResolver.assign(
			ring(5, 60, "ffa", "F"),
			players(16, ffa),
			{ fallbackCenter = CENTER }
		)
		local shared = 0
		for _, assignment in result do
			if assignment.shared then
				shared += 1
			end
		end
		Expect.equal(shared, 11)
		Expect.truthy(minSeparation(result) >= 3.9, "bodies would stack")
	end,

	["no authored points at all: a ring around the fallback centre"] = function()
		local result = SpawnResolver.assign(
			{},
			players(16, ffa),
			{ fallbackCenter = Vector3.new(10, 5, 10) }
		)
		for _, assignment in result do
			Expect.equal(assignment.pointId, nil)
			Expect.near(assignment.position.Y, 5, 1e-9)
		end
		Expect.truthy(minSeparation(result) > 5)
	end,

	["'any' points serve every group and mode filters apply"] = function()
		local points: { SpawnResolver.Point } = {
			{ id = "Any1", position = Vector3.new(0, 0, 0), group = "any" },
			{
				id = "Cap1",
				position = Vector3.new(50, 0, 0),
				group = "ffa",
				modes = { "capture_the_pumpkin" },
			},
		}
		Expect.equal(#SpawnResolver.pointsFor(points, "ffa", "keep_the_pumpkin"), 1)
		Expect.equal(#SpawnResolver.pointsFor(points, "ffa", "capture_the_pumpkin"), 2)
		Expect.equal(#SpawnResolver.pointsFor(points, "teamA", nil), 1)
	end,

	["join-in-progress picks the point farthest from players and the pumpkin"] = function()
		local points = ring(8, 50, "ffa", "F")
		local threats = { Vector3.new(50, 0, 0), Vector3.new(0, 0, 50), Vector3.new(10, 0, 10) }
		local pick = SpawnResolver.pickSafe(points, "ffa", threats, 20) :: SpawnResolver.Point
		-- F06 sits at 225 degrees, opposite both players.
		Expect.equal(pick.id, "F06")
	end,

	["pickSafe prefers any point outside the protection radius"] = function()
		local points: { SpawnResolver.Point } = {
			{ id = "Near", position = Vector3.new(5, 0, 0), group = "ffa" },
			{ id = "Ok", position = Vector3.new(30, 0, 0), group = "ffa" },
		}
		local pick = SpawnResolver.pickSafe(points, "ffa", { Vector3.new(0, 0, 0) }, 20)
		Expect.equal((pick :: SpawnResolver.Point).id, "Ok")
		Expect.equal(SpawnResolver.pickSafe({}, "ffa", {}, 20), nil)
	end,

	["layout coverage reports groups that cannot seat their team"] = function()
		local problems = SpawnResolver.coverage(ring(6, 40, "teamA", "A"), { "teamA", "teamB" }, 8)
		Expect.equal(#problems, 2)
	end,

	["more than 16 participants is rejected"] = function()
		Expect.errors(function()
			SpawnResolver.assign(
				ring(16, 60, "ffa", "F"),
				players(17, ffa),
				{ fallbackCenter = CENTER }
			)
		end)
	end,
}
