--!strict
-- Last Train rooftop exploit audit (2026-10-20): no NoRest surface (a solid or cover collider whose
-- top is at least the builder's NO_REST_HEIGHT, 10) may be reachable by a CARRIER, from any surface
-- a carrier can stand on, with the real movement numbers:
--   rise  = 8 studs: the best of a plain jump (7.2, the engine default), Bat Burst while carrying
--           (HOP1_APEX 6.5, "normal" carrier rules) and Stone Drop while carrying (RISE_HEIGHT 8);
--   reach = 12 studs horizontally: Bat Burst's vault (HOP1_REACH), longer than a running jump
--           (about 8.7) or Stone Drop's air steer (about 9).
-- A carrier who could perch on a roof would hold or score while nobody can reach them. A NON-carrier
-- Gargoyle (Stone Drop 12) can still perch on an 11-12 stud roof: that is legitimate vertical play
-- (it holds no pumpkin, and its only use is a drop onto the lanes), recorded here, not refused.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local LastTrainLayout = require(Shared.Maps.LastTrain.Layout)

local NO_REST_HEIGHT = 10 -- Server/Maps/LastTrainBuilder
local JUMP = 7.2

local function tunable(id: string, key: string, carrier: boolean): number
	local def = AttackCatalog.get(id) :: any
	if carrier and def.carrier == "variant" and def.carrierTunables[key] ~= nil then
		return def.carrierTunables[key]
	end
	return def.tunables[key]
end

local function top(box: any): number
	return box.center.y + box.size.y / 2
end

-- Points around a box footprint (edges every stud), yaw applied, each with its standing height: a
-- ramp rises from 0 to its top along its local +Z (MapLayout), anything else is flat at its top.
local function footprint(box: any): { { number } }
	local pts = {}
	local yaw = math.rad(box.yaw or 0)
	local c, s = math.cos(yaw), math.sin(yaw)
	local hx, hz = box.size.x / 2, box.size.z / 2
	local function add(lx: number, lz: number)
		local h = top(box)
		if box.kind == "ramp" then
			h = (lz / box.size.z + 0.5) * top(box)
		end
		table.insert(pts, { box.center.x + lx * c + lz * s, box.center.z - lx * s + lz * c, h })
	end
	local nx, nz = math.max(1, math.ceil(box.size.x)), math.max(1, math.ceil(box.size.z))
	for i = 0, nx do
		add(-hx + box.size.x * i / nx, -hz)
		add(-hx + box.size.x * i / nx, hz)
	end
	for j = 0, nz do
		add(-hx, -hz + box.size.z * j / nz)
		add(hx, -hz + box.size.z * j / nz)
	end
	return pts
end

-- The highest a carrier can be above its launch point after travelling d studs horizontally:
--   Bat Burst vault  4 x 6.5 x u(1 - u), u = d / 12 (peak 6.5 at 6 studs, back to 0 at 12);
--   Stone Drop       8 up to 6.5 studs (rise 0.45 s + hold 0.2 s at 10 studs/s steer), then the
--                    0.25 s drop covers 2.5 more studs while falling the full 8;
--   jump             7.2 up to 4.35 studs, then the running arc (16 studs/s, 0.54 s airtime).
local function arc(peak: number, half: number, d: number): number
	if d <= half then
		return peak
	end
	local u = d / (2 * half)
	if u >= 1 then
		return 0
	end
	return 4 * peak * u * (1 - u)
end
local function carrierHeightAt(d: number): number
	local vault = arc(6.5, 6, d)
	local drop = if d <= 6.5 then 8 elseif d <= 9 then 8 * (1 - (d - 6.5) / 2.5) else 0
	local jump = arc(JUMP, 4.35, d)
	return math.max(vault, drop, jump)
end

-- Whether `box` lies entirely under a walkable surface at least as high (a post under the deck).
local function covered(box: any, walkables: { any }): boolean
	for _, w in walkables do
		if top(w) >= top(box) and w.kind == "walkable" then
			local inside = true
			for _, p in footprint(box) do
				local dx, dz = p[1] - w.center.x, p[2] - w.center.z
				local yaw = math.rad(w.yaw or 0)
				local c, s = math.cos(yaw), math.sin(yaw)
				local lx, lz = dx * c - dz * s, dx * s + dz * c
				if math.abs(lx) > w.size.x / 2 + 0.01 or math.abs(lz) > w.size.z / 2 + 0.01 then
					inside = false
					break
				end
			end
			if inside then
				return true
			end
		end
	end
	return false
end

-- Whether nothing could stand on `box`: another collider sits on or just above its top over its
-- centre (less than 5 studs of headroom; a gantry post capped by the deck it holds up).
local function noHeadroom(box: any): boolean
	local t = top(box)
	for _, other in LastTrainLayout.boxes do
		if other ~= box and other.kind ~= "decor" then
			local bottom = other.center.y - other.size.y / 2
			if bottom >= t - 0.01 and bottom < t + 5 then
				local dx, dz = box.center.x - other.center.x, box.center.z - other.center.z
				local yaw = math.rad(other.yaw or 0)
				local c, s = math.cos(yaw), math.sin(yaw)
				local lx, lz = dx * c - dz * s, dx * s + dz * c
				if
					math.abs(lx) <= other.size.x / 2 + 1
					and math.abs(lz) <= other.size.z / 2 + 1
				then
					return true
				end
			end
		end
	end
	return false
end

return {
	["the carrier movement numbers are what this audit assumes"] = function()
		Expect.equal(tunable("bat_burst", "HOP1_APEX", true), 6.5)
		Expect.equal(tunable("bat_burst", "HOP1_REACH", true), 12)
		Expect.equal(tunable("stone_drop", "RISE_HEIGHT", true), 8)
		Expect.equal(tunable("stone_drop", "RISE_HEIGHT", false), 12)
	end,

	["no NoRest roof or wall top is reachable by a carrier from the ground, a deck or the gantry"] = function()
		local launches = {}
		for _, box in LastTrainLayout.boxes do
			if box.kind == "walkable" or box.kind == "ramp" then
				table.insert(launches, box)
			end
		end
		local reachable = {}
		for _, box in LastTrainLayout.boxes do
			local t = top(box)
			if
				t >= NO_REST_HEIGHT
				and (box.kind == "solid" or box.kind == "cover")
				and not covered(box, launches)
				and not noHeadroom(box)
			then
				if carrierHeightAt(0) >= t then
					table.insert(reachable, box.id .. " from the ground")
				end
				local targets = footprint(box)
				for _, launch in launches do
					for _, from in footprint(launch) do
						local best = math.huge
						for _, q in targets do
							best = math.min(
								best,
								math.sqrt((from[1] - q[1]) ^ 2 + (from[2] - q[2]) ^ 2)
							)
						end
						if best <= 12 and from[3] + carrierHeightAt(best) >= t then
							table.insert(
								reachable,
								string.format(
									"%s (top %.1f) from %s at %.1f, %.1f studs away",
									box.id,
									t,
									launch.id,
									from[3],
									best
								)
							)
							break
						end
					end
				end
			end
		end
		Expect.equal(#reachable, 0, table.concat(reachable, "; "))
	end,
}
