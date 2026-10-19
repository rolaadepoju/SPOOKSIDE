--!strict
-- Measures Last Train's real collision (Layout.luau boxes) the way the Capture map requirements
-- ask (docs/modes/TEAM_MODE_MAP_REQUIREMENTS.md section 2): walking route times, lane widths,
-- independent routes, spawn timings and sightlines. Pure and deterministic: the headless spec
-- (tests/LastTrain.spec) asserts the numbers and tools/mode-design/export-last-train.mjs feeds
-- them to the planning checks. It is the production half of the planning checker in
-- tools/mode-design/map-checks.mjs (the doc names Maps/ as its home).
--
-- Ground movement is a 2 stud grid over the blocking boxes (solid, cover, boundary). A route is
-- the shortest path over cells whose clearance (distance to the nearest blocking cell) is at least
-- half the lane width asked for, then string-pulled, so the length is close to the true walking
-- distance. Raised walkers (the gantry) are measured by the route graph, not the grid.

local MapLayout = require(script.Parent.Parent.MapLayout)
local Layout = require(script.Parent.Layout)

type Point = MapLayout.Point
type Box = MapLayout.Box

export type Grid = {
	cell: number,
	minX: number,
	minZ: number,
	w: number,
	h: number,
	clear: { number }, -- exact clearance in studs per cell centre (0 = blocked), row-major
	blockers: { Box },
	-- blocking boxes near each 16-stud bucket (within CLEAR_CAP), for fast exact clearance queries
	buckets: { [number]: { Box } },
	bounds: { min: Point, max: Point },
}

export type Path = { length: number, points: { Point }, minClearance: number }

local Analysis = {}

Analysis.CELL = 2
Analysis.BODY_RADIUS = 2 -- a monster body: spawn and pod routes only need this much room

local SQRT2 = math.sqrt(2)
local CLEAR_CAP = 24
local BUCKET = 16

-- Lintels and heads over doors and windows sit above a body: they do not block ground walking or a
-- sightline at eye height.
local HEAD_CLEARANCE = 8

local function blocks(box: Box): boolean
	return (box.kind == "solid" or box.kind == "cover" or box.kind == "boundary")
		and box.center.y - box.size.y / 2 < HEAD_CLEARANCE
end

-- Whether a box breaks a standing sightline (MapLayout's rule: solid, or cover 3+ tall; pieces
-- above head height never do).
local function sightBlocker(box: Box): boolean
	local tall = box.kind == "solid"
		or (box.kind == "cover" and box.size.y >= MapLayout.RULES.SIGHTLINE_BLOCK_HEIGHT)
	return tall and blocks(box)
end

-- Quick reject: the XZ segment a -> b stays farther than the box's circumscribed radius from its centre.
local function farFromSegment(box: Box, a: Point, b: Point): boolean
	local dx, dz = b.x - a.x, b.z - a.z
	local len2 = dx * dx + dz * dz
	local t = if len2 == 0
		then 0
		else math.clamp(((box.center.x - a.x) * dx + (box.center.z - a.z) * dz) / len2, 0, 1)
	local px, pz = a.x + dx * t, a.z + dz * t
	local reach = math.sqrt(box.size.x ^ 2 + box.size.z ^ 2) / 2 + 0.5
	return (box.center.x - px) ^ 2 + (box.center.z - pz) ^ 2 > reach * reach
end

-- The boxes that break a standing sightline a -> b, ignoring pieces above head height.
function Analysis.sightBlockers(layout: Layout.LastTrainLayout, a: Point, b: Point): { string }
	local out = {}
	for _, box in layout.boxes do
		if sightBlocker(box) and not farFromSegment(box, a, b) and MapLayout.crosses(box, a, b) then
			table.insert(out, box.id)
		end
	end
	return out
end

-- Whether a -> b is an open line (no blocker), stopping at the first one found.
function Analysis.openLine(sighters: { Box }, a: Point, b: Point): boolean
	for _, box in sighters do
		if not farFromSegment(box, a, b) and MapLayout.crosses(box, a, b) then
			return false
		end
	end
	return true
end

-- Distance from (x, z) to the surface of a box (0 inside it).
local function boxDistance(box: Box, x: number, z: number): number
	local dx, dz = x - box.center.x, z - box.center.z
	local yaw = math.rad(box.yaw or 0)
	local cs, sn = math.cos(yaw), math.sin(yaw)
	local lx, lz = dx * cs - dz * sn, dx * sn + dz * cs
	if box.shape == "cylinder" then
		return math.max(0, math.sqrt(lx * lx + lz * lz) - math.max(box.size.x, box.size.z) / 2)
	end
	local ex = math.max(0, math.abs(lx) - box.size.x / 2)
	local ez = math.max(0, math.abs(lz) - box.size.z / 2)
	return math.sqrt(ex * ex + ez * ez)
end

function Analysis.grid(layout: Layout.LastTrainLayout, cell: number?): Grid
	local c = cell or Analysis.CELL
	local minX, minZ = layout.bounds.min.x - 4, layout.bounds.min.z - 4
	local maxX, maxZ = layout.bounds.max.x + 4, layout.bounds.max.z + 4
	local w = math.ceil((maxX - minX) / c)
	local h = math.ceil((maxZ - minZ) / c)
	-- Exact clearance: the distance from each cell centre to the nearest blocking box surface (or
	-- the map edge), capped at CLEAR_CAP. Lanes are measured with this exact value, never a
	-- chamfer approximation.
	local blockers: { Box } = {}
	for _, box in layout.boxes do
		if blocks(box) then
			table.insert(blockers, box)
		end
	end
	local clear: { number } = table.create(w * h, CLEAR_CAP)
	for z = 0, h - 1 do
		for x = 0, w - 1 do
			local wx, wz = minX + (x + 0.5) * c, minZ + (z + 0.5) * c
			local edge = math.min(
				wx - layout.bounds.min.x,
				layout.bounds.max.x - wx,
				wz - layout.bounds.min.z,
				layout.bounds.max.z - wz
			)
			clear[z * w + x + 1] = math.max(0, math.min(CLEAR_CAP, edge))
		end
	end
	for _, box in blockers do
		local reach = math.sqrt(box.size.x ^ 2 + box.size.z ^ 2) / 2 + CLEAR_CAP
		local x0 = math.max(0, math.floor((box.center.x - reach - minX) / c))
		local x1 = math.min(w - 1, math.ceil((box.center.x + reach - minX) / c))
		local z0 = math.max(0, math.floor((box.center.z - reach - minZ) / c))
		local z1 = math.min(h - 1, math.ceil((box.center.z + reach - minZ) / c))
		for z = z0, z1 do
			for x = x0, x1 do
				local d = boxDistance(box, minX + (x + 0.5) * c, minZ + (z + 0.5) * c)
				local i = z * w + x + 1
				if d < clear[i] then
					clear[i] = d
				end
			end
		end
	end
	local buckets: { [number]: { Box } } = {}
	for _, box in blockers do
		local reach = math.sqrt(box.size.x ^ 2 + box.size.z ^ 2) / 2 + CLEAR_CAP
		for bx = math.floor((box.center.x - reach) / BUCKET), math.floor((box.center.x + reach) / BUCKET) do
			for bz = math.floor((box.center.z - reach) / BUCKET), math.floor((box.center.z + reach) / BUCKET) do
				local key = bx * 4096 + bz
				local list = buckets[key]
				if not list then
					list = {}
					buckets[key] = list
				end
				table.insert(list, box)
			end
		end
	end
	return {
		cell = c,
		minX = minX,
		minZ = minZ,
		w = w,
		h = h,
		clear = clear,
		blockers = blockers,
		buckets = buckets,
		bounds = layout.bounds,
	}
end

local function index(grid: Grid, x: number, z: number): number?
	local cx = math.floor((x - grid.minX) / grid.cell)
	local cz = math.floor((z - grid.minZ) / grid.cell)
	if cx < 0 or cz < 0 or cx >= grid.w or cz >= grid.h then
		return nil
	end
	return cz * grid.w + cx + 1
end

function Analysis.clearanceAt(grid: Grid, x: number, z: number): number
	local least = math.min(
		x - grid.bounds.min.x,
		grid.bounds.max.x - x,
		z - grid.bounds.min.z,
		grid.bounds.max.z - z,
		CLEAR_CAP
	)
	local near = grid.buckets[math.floor(x / BUCKET) * 4096 + math.floor(z / BUCKET)]
	if near then
		for _, box in near do
			least = math.min(least, boxDistance(box, x, z))
		end
	end
	return math.max(0, least)
end

-- The smallest clearance along the straight segment a -> b (sampled every half cell).
function Analysis.segmentClearance(grid: Grid, a: Point, b: Point): number
	local length = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
	local steps = math.max(1, math.ceil(length / (grid.cell / 2)))
	local least = math.huge
	for s = 0, steps do
		local t = s / steps
		least = math.min(
			least,
			Analysis.clearanceAt(grid, a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t)
		)
	end
	return least
end

-- Binary min-heap of (priority, cell) pairs for Dijkstra.
local function push(heap: { { number } }, priority: number, cell: number)
	table.insert(heap, { priority, cell })
	local i = #heap
	while i > 1 do
		local parent = i // 2
		if heap[parent][1] <= heap[i][1] then
			break
		end
		heap[parent], heap[i] = heap[i], heap[parent]
		i = parent
	end
end

local function pop(heap: { { number } }): { number }?
	local n = #heap
	if n == 0 then
		return nil
	end
	local top = heap[1]
	heap[1] = heap[n]
	heap[n] = nil
	n -= 1
	local i = 1
	while true do
		local l, r = i * 2, i * 2 + 1
		local smallest = i
		if l <= n and heap[l][1] < heap[smallest][1] then
			smallest = l
		end
		if r <= n and heap[r][1] < heap[smallest][1] then
			smallest = r
		end
		if smallest == i then
			break
		end
		heap[smallest], heap[i] = heap[i], heap[smallest]
		i = smallest
	end
	return top
end

-- Shortest ground path a -> b over cells with at least `minClear` clearance (a and b themselves
-- are allowed to be tighter: they sit in doorways and on stands). `banned(x, z)` removes cells.
function Analysis.route(
	grid: Grid,
	a: Point,
	b: Point,
	minClear: number,
	banned: ((x: number, z: number) -> boolean)?
): Path?
	local start, goal = index(grid, a.x, a.z), index(grid, b.x, b.z)
	if not start or not goal then
		return nil
	end
	local w, c = grid.w, grid.cell
	local function passable(i: number): boolean
		if i == start or i == goal then
			return true
		end
		if grid.clear[i] < minClear then
			return false
		end
		if banned then
			local cx = (i - 1) % w
			local cz = (i - 1) // w
			return not banned(grid.minX + (cx + 0.5) * c, grid.minZ + (cz + 0.5) * c)
		end
		return true
	end
	local dist: { [number]: number } = { [start] = 0 }
	local prev: { [number]: number } = {}
	local heap: { { number } } = {}
	push(heap, 0, start)
	local done: { [number]: boolean } = {}
	while true do
		local top = pop(heap)
		if not top then
			return nil
		end
		local cell = top[2]
		if done[cell] then
			continue
		end
		done[cell] = true
		if cell == goal then
			break
		end
		local cx, cz = (cell - 1) % w, (cell - 1) // w
		for dz = -1, 1 do
			for dx = -1, 1 do
				if dx == 0 and dz == 0 then
					continue
				end
				local nx, nz = cx + dx, cz + dz
				if nx < 0 or nz < 0 or nx >= w or nz >= grid.h then
					continue
				end
				local n = nz * w + nx + 1
				if done[n] or not passable(n) then
					continue
				end
				if dx ~= 0 and dz ~= 0 then
					if not passable(cz * w + nx + 1) or not passable(nz * w + cx + 1) then
						continue
					end
				end
				local step = if dx ~= 0 and dz ~= 0 then SQRT2 else 1
				local nd = dist[cell] + step
				if dist[n] == nil or nd < dist[n] then
					dist[n] = nd
					prev[n] = cell
					push(heap, nd, n)
				end
			end
		end
	end
	local cells: { number } = { goal }
	while cells[1] ~= start do
		table.insert(cells, 1, prev[cells[1]])
	end
	local raw: { Point } = {}
	for _, cell in cells do
		local cx, cz = (cell - 1) % w, (cell - 1) // w
		table.insert(
			raw,
			MapLayout.point(grid.minX + (cx + 0.5) * c, 0, grid.minZ + (cz + 0.5) * c)
		)
	end
	raw[1] = MapLayout.point(a.x, 0, a.z)
	raw[#raw] = MapLayout.point(b.x, 0, b.z)
	-- String pulling: from each anchor jump to the farthest point whose straight line keeps the
	-- clearance (the endpoints may be tighter, so they are excused by sampling away from them).
	local pulled: { Point } = { raw[1] }
	local anchor = 1
	while anchor < #raw do
		local far = anchor + 1
		for j = #raw, anchor + 1, -1 do
			local ok = true
			local p, q = raw[anchor], raw[j]
			local length = math.sqrt((q.x - p.x) ^ 2 + (q.z - p.z) ^ 2)
			local steps = math.max(1, math.ceil(length / (c / 2)))
			for s = 1, steps - 1 do
				local t = s / steps
				local x, z = p.x + (q.x - p.x) * t, p.z + (q.z - p.z) * t
				local i = index(grid, x, z)
				if
					not i
					or (i ~= start and i ~= goal and Analysis.clearanceAt(grid, x, z) < minClear)
				then
					ok = false
					break
				end
				if banned and banned(x, z) then
					ok = false
					break
				end
			end
			if ok then
				far = j
				break
			end
		end
		table.insert(pulled, raw[far])
		anchor = far
	end
	local length, least = 0, math.huge
	for i = 2, #pulled do
		local p, q = pulled[i - 1], pulled[i]
		length += math.sqrt((q.x - p.x) ^ 2 + (q.z - p.z) ^ 2)
		-- Ignore the endpoint cells (doorways, stands) when reporting the squeeze.
		local steps = math.max(1, math.ceil(math.sqrt((q.x - p.x) ^ 2 + (q.z - p.z) ^ 2) / (c / 2)))
		for s = 0, steps do
			local t = s / steps
			local x, z = p.x + (q.x - p.x) * t, p.z + (q.z - p.z) * t
			local i2 = index(grid, x, z)
			if i2 and i2 ~= start and i2 ~= goal then
				least = math.min(least, Analysis.clearanceAt(grid, x, z))
			end
		end
	end
	if least == math.huge then
		least = 0
	end
	return { length = length, points = pulled, minClearance = least }
end

-- A route through waypoints (each leg routed on its own).
function Analysis.chain(
	grid: Grid,
	via: { Point },
	minClear: number,
	banned: ((x: number, z: number) -> boolean)?
): (Path?, number?)
	local points: { Point } = {}
	local length, least = 0, math.huge
	for i = 2, #via do
		local leg = Analysis.route(grid, via[i - 1], via[i], minClear, banned)
		if not leg then
			return nil, i - 1
		end
		length += leg.length
		least = math.min(least, leg.minClearance)
		for k, p in leg.points do
			if k > 1 or i == 2 then
				table.insert(points, p)
			end
		end
	end
	return { length = length, points = points, minClearance = least }
end

local function nearPath(points: { Point }, x: number, z: number, radius: number): boolean
	for i = 2, #points do
		local p, q = points[i - 1], points[i]
		local dx, dz = q.x - p.x, q.z - p.z
		local len2 = dx * dx + dz * dz
		local t = if len2 == 0
			then 0
			else math.clamp(((x - p.x) * dx + (z - p.z) * dz) / len2, 0, 1)
		local px, pz = p.x + dx * t, p.z + dz * t
		if (x - px) ^ 2 + (z - pz) ^ 2 <= radius * radius then
			return true
		end
	end
	return false
end

export type Report = {
	walkSpeed: number,
	standSpacing: number,
	routes: { { id: string, length: number, seconds: number, ratio: number, minWidth: number } },
	independent: { { id: string, length: number, seconds: number, ratio: number, minWidth: number } },
	spawnToOwnStand: { min: number, max: number }, -- seconds
	spawnToCentre: { min: number, max: number },
	enemySpawnToStand: { min: number },
	defenceDepth: number, -- own spawn -> own stand / enemy spawn -> that stand (worst spawn)
	hearthExitsOpen: number,
	longestSightToStand: number, -- studs: the farthest ground point outside the centre that sees a stand
	spawnSightlinesToEnemyStand: number, -- spawns with an open line to the enemy stand (must be 0)
	routePaths: { { id: string, points: { Point } } }, -- the named routes' waypoints, for diagrams
}

local function seconds(length: number, speed: number): number
	return math.floor(length / speed * 10 + 0.5) / 10
end

-- The full Capture report for `layout`. `minClear` is the lane half-width the routes must keep
-- (7 = a 14-wide lane). Independent routes ban a corridor around the routes found before them.
function Analysis.capture(layout: Layout.LastTrainLayout, walkSpeed: number, grid: Grid?): Report
	local g = grid or Analysis.grid(layout)
	local capture = layout.capture
	local standA, standB = capture.homes[1].position, capture.homes[2].position
	local spacing = math.sqrt((standA.x - standB.x) ^ 2 + (standA.z - standB.z) ^ 2)

	-- The three named objective routes, measured on the 14-wide lane (clearance 7).
	local routes = {}
	local routePaths: { { id: string, points: { Point } } } = {}
	local main: Path? = nil
	for _, def in capture.routes do
		local path = Analysis.chain(g, def.via, 7)
		if not path then
			-- No 14-wide route: reported as an unbounded one (validateCapture names it).
			table.insert(
				routes,
				{ id = def.id, length = math.huge, seconds = math.huge, ratio = 0, minWidth = 0 }
			)
			continue
		end
		if def.id == "main" then
			main = path
		end
		table.insert(routePaths, { id = def.id, points = path.points })
		table.insert(routes, {
			id = def.id,
			length = path.length,
			seconds = seconds(path.length, walkSpeed),
			ratio = 0,
			minWidth = math.floor(path.minClearance * 2 * 10) / 10,
		})
	end
	local mainLength = if main then main.length else math.huge
	for _, r in routes do
		r.ratio = if r.length == math.huge
			then math.huge
			else math.floor(r.length / mainLength * 100 + 0.5) / 100
	end

	-- Independence: route k must exist with a corridor banned around the routes before it, except
	-- close to the stands (every route starts and ends in a hearth).
	local independent = {}
	local banned: { { Point } } = {}
	local hubTaken = false
	local function near(x: number, z: number): boolean
		if
			(x - standA.x) ^ 2 + (z - standA.z) ^ 2 < 38 ^ 2
			or (x - standB.x) ^ 2 + (z - standB.z) ^ 2 < 38 ^ 2
		then
			return false
		end
		-- The hub (turntable) belongs to one route: once a route crosses it, the others stay out.
		if hubTaken and x * x + z * z < 30 * 30 then
			return true
		end
		for _, points in banned do
			if nearPath(points, x, z, 9) then
				return true
			end
		end
		return false
	end
	local hubA, hubB = capture.hearthExits[1], capture.hearthExits[2]
	local exitsA = { hubA.front, hubA.left, hubA.right }
	local exitsB = { hubB.front, hubB.left, hubB.right }
	for k = 1, 3 do
		local best: Path? = nil
		for _, ea in exitsA do
			for _, eb in exitsB do
				local leg = Analysis.route(g, ea, eb, 7, near)
				if leg and (not best or leg.length < best.length) then
					best = leg
				end
			end
		end
		if not best then
			break
		end
		table.insert(banned, best.points)
		for _, p in best.points do
			if p.x * p.x + p.z * p.z < 30 * 30 then
				hubTaken = true
			end
		end
		table.insert(independent, {
			id = "independent_" .. k,
			length = best.length,
			seconds = seconds(best.length, walkSpeed),
			ratio = 0,
			minWidth = math.floor(best.minClearance * 2 * 10) / 10,
		})
	end

	for _, r in independent do
		r.ratio = math.floor(r.length / independent[1].length * 100 + 0.5) / 100
	end

	local sighters: { Box } = {}
	for _, box in layout.boxes do
		if sightBlocker(box) then
			table.insert(sighters, box)
		end
	end

	-- Spawn timings (a body-width route: clearance 3).
	local own = { min = math.huge, max = 0 }
	local centre = { min = math.huge, max = 0 }
	local enemyMin = math.huge
	local depth = 0
	local open = 0
	for _, spawn in capture.spawns do
		local mine = if spawn.group == "teamA" then standA else standB
		local theirs = if spawn.group == "teamA" then standB else standA
		if Analysis.openLine(sighters, spawn.position, theirs) then
			open += 1
		end
		-- Team B is team A rotated 180 degrees (symmetryProblems checks it), so its timings are
		-- team A's: only team A's routes are searched.
		if spawn.group ~= "teamA" then
			continue
		end
		local toOwn = Analysis.route(g, spawn.position, mine, Analysis.BODY_RADIUS + 1)
		local toCentre =
			Analysis.route(g, spawn.position, MapLayout.point(0, 0, 0), Analysis.BODY_RADIUS + 1)
		local toTheirs = Analysis.route(g, spawn.position, theirs, Analysis.BODY_RADIUS + 1)
		-- A spawn that cannot reach something reports an unbounded time (validateCapture names it).
		local ownLength = if toOwn then toOwn.length else math.huge
		local centreLength = if toCentre then toCentre.length else math.huge
		local theirLength = if toTheirs then toTheirs.length else math.huge
		local so = seconds(ownLength, walkSpeed)
		local sc = seconds(centreLength, walkSpeed)
		own.min, own.max = math.min(own.min, so), math.max(own.max, so)
		centre.min, centre.max = math.min(centre.min, sc), math.max(centre.max, sc)
		enemyMin = math.min(enemyMin, seconds(theirLength, walkSpeed))
		if ownLength == math.huge then
			depth = math.huge
		elseif theirLength ~= math.huge then
			depth = math.max(depth, ownLength / theirLength)
		end
	end

	-- Hearth exits: a body-width path from the stand to each opening, kept short (the hall is
	-- ~40 studs across), so the opening is real.
	local exitsOpen = 0
	for _, ex in { hubA.front, hubA.left, hubA.right } do
		local leg = Analysis.route(g, standA, ex, Analysis.BODY_RADIUS + 1)
		if leg and leg.length <= 48 then
			exitsOpen += 1
		end
	end

	-- Sightlines: the farthest ground point (coarse sweep, away from the centre) that sees a stand
	-- through the layout's blocking rules. Long lines belong to the centre only.
	local longest = 0
	for z = -108, 108, 6 do
		for x = -174, 174, 6 do
			if math.abs(x) < 60 then
				continue
			end
			local p = MapLayout.point(x, 0, z)
			if Analysis.clearanceAt(g, x, z) < Analysis.BODY_RADIUS then
				continue
			end
			for _, stand in { standA, standB } do
				local d = math.sqrt((x - stand.x) ^ 2 + (z - stand.z) ^ 2)
				if d > longest and Analysis.openLine(sighters, p, stand) then
					longest = d
				end
			end
		end
	end

	return {
		walkSpeed = walkSpeed,
		standSpacing = spacing,
		routes = routes,
		independent = independent,
		spawnToOwnStand = own,
		spawnToCentre = centre,
		enemySpawnToStand = { min = enemyMin },
		defenceDepth = depth,
		hearthExitsOpen = exitsOpen,
		longestSightToStand = longest,
		spawnSightlinesToEnemyStand = open,
		routePaths = routePaths,
	}
end

export type MeasuredEdge = {
	from: string,
	to: string,
	kind: string,
	length: number,
	width: number,
	raised: boolean,
}

-- Every edge of the Capture route graph measured on the collision grid: ground edges use the
-- widest route that exists (14-wide, else a body-wide one); raised edges use the 3D distance and
-- their declared width. This is what tools/mode-design reads, so the planning checks see the
-- built map, not a hand-drawn estimate.
function Analysis.measureGraph(layout: Layout.LastTrainLayout, grid: Grid?): { MeasuredEdge }
	local g = grid or Analysis.grid(layout)
	local nodes: { [string]: Layout.GraphNode } = {}
	for _, n in layout.capture.graph.nodes do
		nodes[n.id] = n
	end
	local out: { MeasuredEdge } = {}
	for _, e in layout.capture.graph.edges do
		local a, b = nodes[e.from], nodes[e.to]
		assert(a and b, "graph edge names a missing node: " .. e.from .. " " .. e.to)
		if e.raised then
			local dx, dz, dy = a.x - b.x, a.z - b.z, (a.y or 0) - (b.y or 0)
			table.insert(out, {
				from = e.from,
				to = e.to,
				kind = e.kind,
				length = math.sqrt(dx * dx + dz * dz + dy * dy),
				width = e.declaredWidth or 10,
				raised = true,
			})
			continue
		end
		local pa, pb = MapLayout.point(a.x, 0, a.z), MapLayout.point(b.x, 0, b.z)
		local path = Analysis.route(g, pa, pb, 7)
		if not path then
			path = Analysis.route(g, pa, pb, Analysis.BODY_RADIUS + 1)
		end
		assert(path, "no walkable path for graph edge " .. e.from .. " " .. e.to)
		table.insert(out, {
			from = e.from,
			to = e.to,
			kind = e.kind,
			length = path.length,
			width = math.floor(path.minClearance * 2 * 10) / 10,
			raised = false,
		})
	end
	return out
end

-- Targets (docs/modes/TEAM_MODE_MAP_REQUIREMENTS.md section 2.1; BASELINE CANDIDATE values).
Analysis.TARGETS = table.freeze({
	mainSeconds = { 14, 22 }, -- stand to stand, walking
	flankSeconds = { 18, 28 },
	secondRatio = 1.35, -- second independent route vs the best
	thirdRatio = 1.6,
	spawnToOwnStand = { 3, 7 },
	spawnToCentre = { 7, 13 },
	defenceDepth = 0.45, -- own spawn -> own stand <= this x enemy spawn -> that stand
	minWidth = 14, -- main and flank lanes, studs
	minExits = 3,
	minIndependent = 3,
	standSpacing = { 260, 300 },
	-- Regression guard for the longest open line to a stand from outside the centre (studs). The
	-- doc wants long lines only across the centre; the measured value is reported in the map doc.
	maxLongSight = 115,
})

local function within(value: number, range: { number }): boolean
	return value >= range[1] and value <= range[2]
end

-- Problems with the Capture variant (empty = it meets every target above). `walkSpeed` is the
-- production walk speed (Gameplay/Config.WALK_SPEED).
function Analysis.validateCapture(
	layout: Layout.LastTrainLayout,
	walkSpeed: number,
	precomputed: Report?
): { string }
	local problems: { string } = {}
	local t = Analysis.TARGETS
	local capture = layout.capture
	local seenTeam: { [number]: boolean } = {}
	for _, home in capture.homes do
		if home.team < 1 or home.team > 2 or seenTeam[home.team] then
			table.insert(
				problems,
				"home team " .. tostring(home.team) .. " is out of range or duplicated"
			)
		end
		seenTeam[home.team] = true
	end
	if not (seenTeam[1] and seenTeam[2]) then
		table.insert(problems, "a Capture map needs one home per team (1 and 2)")
		return problems
	end
	local groups: { [string]: number } = {}
	for _, spawn in capture.spawns do
		groups[spawn.group] = (groups[spawn.group] or 0) + 1
	end
	if (groups.teamA or 0) < 8 or (groups.teamB or 0) < 8 then
		table.insert(problems, "each team needs 8 spawns (teamA / teamB groups)")
	end
	local r = precomputed or Analysis.capture(layout, walkSpeed)
	if not within(r.standSpacing, t.standSpacing) then
		table.insert(problems, string.format("stands %.0f apart", r.standSpacing))
	end
	for _, route in r.routes do
		local range = if route.id == "main" then t.mainSeconds else t.flankSeconds
		if not within(route.seconds, range) then
			table.insert(problems, string.format("route %s takes %.1f s", route.id, route.seconds))
		end
		if route.minWidth < t.minWidth - 0.05 then
			table.insert(
				problems,
				string.format("route %s squeezes to %.1f wide", route.id, route.minWidth)
			)
		end
	end
	if #r.independent < t.minIndependent then
		table.insert(problems, string.format("%d independent routes", #r.independent))
	else
		if r.independent[2].ratio > t.secondRatio then
			table.insert(
				problems,
				string.format("second route %.2fx the best", r.independent[2].ratio)
			)
		end
		if r.independent[3].ratio > t.thirdRatio then
			table.insert(
				problems,
				string.format("third route %.2fx the best", r.independent[3].ratio)
			)
		end
	end
	if
		not within(r.spawnToOwnStand.min, t.spawnToOwnStand)
		or not within(r.spawnToOwnStand.max, t.spawnToOwnStand)
	then
		table.insert(problems, "spawn to own stand outside 3-7 s")
	end
	if
		not within(r.spawnToCentre.min, t.spawnToCentre)
		or not within(r.spawnToCentre.max, t.spawnToCentre)
	then
		table.insert(problems, "spawn to the centre outside 7-13 s")
	end
	if r.defenceDepth > t.defenceDepth then
		table.insert(problems, string.format("defensive depth %.2f", r.defenceDepth))
	end
	if r.hearthExitsOpen < t.minExits then
		table.insert(problems, string.format("%d hearth exits open", r.hearthExitsOpen))
	end
	if r.spawnSightlinesToEnemyStand > 0 then
		table.insert(
			problems,
			string.format("%d spawns see the enemy stand", r.spawnSightlinesToEnemyStand)
		)
	end
	if r.longestSightToStand > t.maxLongSight then
		table.insert(problems, string.format("a %.0f stud line to a stand", r.longestSightToStand))
	end
	return problems
end

-- Problems with the 180 degree symmetry (empty = every box, spawn, lantern and home has its twin).
function Analysis.symmetryProblems(layout: Layout.LastTrainLayout): { string }
	local problems: { string } = {}
	local function close(a: number, b: number): boolean
		return math.abs(a - b) < 0.01
	end
	for _, box in layout.boxes do
		local found = false
		for _, other in layout.boxes do
			local sameYaw = close(((box.yaw or 0) + 180) % 180, ((other.yaw or 0) % 180))
			if
				other.kind == box.kind
				and (other.shape or "box") == (box.shape or "box")
				and close(other.center.x, -box.center.x)
				and close(other.center.z, -box.center.z)
				and close(other.center.y, box.center.y)
				and close(other.size.x, box.size.x)
				and close(other.size.y, box.size.y)
				and close(other.size.z, box.size.z)
				and (sameYaw or (box.shape == "cylinder"))
			then
				found = true
				break
			end
		end
		if not found then
			table.insert(problems, "box " .. box.id .. " has no 180 degree twin")
		end
	end
	local function twinPoint(list: { MapLayout.Point }, p: MapLayout.Point): boolean
		for _, q in list do
			if close(q.x, -p.x) and close(q.z, -p.z) and close(q.y, p.y) then
				return true
			end
		end
		return false
	end
	local function points(spawns: { MapLayout.Spawn }): { MapLayout.Point }
		local out = {}
		for _, s in spawns do
			table.insert(out, s.position)
		end
		return out
	end
	local ffa = points(layout.spawns)
	for _, s in layout.spawns do
		if not twinPoint(ffa, s.position) then
			table.insert(problems, "FFA spawn " .. s.id .. " has no twin")
		end
	end
	local teamA: { MapLayout.Spawn } = {}
	local teamB: { MapLayout.Spawn } = {}
	for _, s in layout.capture.spawns do
		table.insert(if s.group == "teamA" then teamA else teamB, s)
	end
	local pointsB = points(teamB)
	for _, s in teamA do
		if not twinPoint(pointsB, s.position) then
			table.insert(problems, "team A spawn " .. s.id .. " has no team B twin")
		end
	end
	local lampPoints: { MapLayout.Point } = {}
	for _, l in layout.lanterns do
		table.insert(lampPoints, l.position)
	end
	for _, l in layout.lanterns do
		if not twinPoint(lampPoints, l.position) then
			table.insert(problems, "lantern " .. l.id .. " has no twin")
		end
	end
	local h = layout.capture.homes
	if
		not (close(h[1].position.x, -h[2].position.x) and close(h[1].position.z, -h[2].position.z))
	then
		table.insert(problems, "the two homes are not a 180 degree pair")
	end
	return problems
end

return Analysis
