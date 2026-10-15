--!strict
-- The postmatch Top 3 stage's pure rules (UX/Top3StageView): the server's placement decides the
-- plinth, equal scores share the winner's light and printed rank, fewer than three players leave
-- plinths empty, malformed board entries stand nowhere, the kit contract and the camera framing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Top3StageView = require(ReplicatedStorage.Shared.UX.Top3StageView)

local function entry(placement: number, userId: number, monster: string, score: number)
	return { placement = placement, userId = userId, monster = monster, score = score }
end

local function plinths(cast: { Top3StageView.Cast }): { number }
	local out = {}
	for _, c in cast do
		table.insert(out, c.plinth)
	end
	return out
end

return {
	["each monster stands on the plinth of its server placement, in plinth order"] = function()
		-- The board arrives in any order; the stage never re-orders by score itself.
		local cast = Top3StageView.cast({
			top = {
				entry(3, 9, "witch", 12),
				entry(1, 7, "skeleton", 48),
				entry(2, 1, "werewolf", 31.8),
			},
		})
		Expect.deepEqual(plinths(cast), { 1, 2, 3 })
		Expect.equal(cast[1].userId, 7)
		Expect.equal(cast[1].monster, "skeleton")
		Expect.truthy(cast[1].winner)
		Expect.equal(cast[1].label, "1")
		Expect.falsy(cast[2].winner)
		Expect.equal(cast[2].label, "2")
		Expect.equal(cast[3].label, "3")
		Expect.deepEqual(Top3StageView.empty(cast), {})
	end,

	["a tie for first shares the winner's light and rank but keeps the server's plinths"] = function()
		local cast = Top3StageView.cast({
			top = {
				entry(1, 7, "skeleton", 40),
				entry(2, 1, "werewolf", 40),
				entry(3, 9, "witch", 22),
			},
		})
		Expect.deepEqual(
			plinths(cast),
			{ 1, 2, 3 },
			"the server's tie-break still picks the plinth"
		)
		Expect.truthy(cast[1].winner)
		Expect.truthy(cast[2].winner, "an equal score is never shown as a loss")
		Expect.equal(cast[1].label, "=1")
		Expect.equal(cast[2].label, "=1")
		Expect.truthy(cast[2].tied)
		Expect.equal(cast[3].label, "3")
		Expect.falsy(cast[3].tied)
		-- Tied winners arrive together, on the winner's beat.
		Expect.equal(
			Top3StageView.revealDelay(cast[2], false),
			Top3StageView.revealDelay(cast[1], false)
		)
		Expect.equal(Top3StageView.revealDelay(cast[1], false), Top3StageView.REVEAL_SECONDS[1])
	end,

	["a tie for second shares rank 2 and nobody is called a winner"] = function()
		local cast = Top3StageView.cast({
			top = {
				entry(1, 7, "skeleton", 50),
				entry(2, 1, "werewolf", 30),
				entry(3, 9, "witch", 30),
			},
		})
		Expect.equal(cast[2].label, "=2")
		Expect.equal(cast[3].label, "=2")
		Expect.falsy(cast[3].winner)
		Expect.equal(Top3StageView.revealDelay(cast[3], false), Top3StageView.REVEAL_SECONDS[2])
	end,

	["fewer than three players leave the higher plinths empty"] = function()
		local two =
			Top3StageView.cast({ top = { entry(1, 7, "ghost", 9), entry(2, 1, "witch", 3) } })
		Expect.deepEqual(plinths(two), { 1, 2 })
		Expect.deepEqual(Top3StageView.empty(two), { 3 })
		local one = Top3StageView.cast({ top = { entry(1, 7, "ghost", 0) } })
		Expect.deepEqual(plinths(one), { 1 })
		Expect.truthy(one[1].winner)
		Expect.deepEqual(Top3StageView.empty(one), { 2, 3 })
		local none = Top3StageView.cast(nil)
		Expect.equal(#none, 0, "no board, no invented podium")
		Expect.deepEqual(Top3StageView.empty(none), { 1, 2, 3 })
		Expect.equal(#Top3StageView.cast({}), 0)
	end,

	["malformed or duplicate entries stand nowhere"] = function()
		local cast = Top3StageView.cast({
			top = {
				entry(1, 7, "skeleton", 48),
				entry(2, 8, "witch", 40),
				entry(2, 5, "ghost", 39), -- a contested second place: nobody stands there
				entry(4, 3, "ghost", 5), -- not a podium place
				{ placement = 3, userId = 9, score = 2 }, -- no monster
				"junk",
			},
		})
		Expect.deepEqual(plinths(cast), { 1 })
		Expect.equal(cast[1].userId, 7)
		local twice = Top3StageView.cast({
			top = {
				entry(1, 7, "skeleton", 48),
				entry(2, 1, "witch", 40),
				entry(3, 7, "skeleton", 2),
			},
		})
		Expect.deepEqual(plinths(twice), { 2 }, "the same player twice stands nowhere")
	end,

	["Reduced Motion shows the whole stage at once"] = function()
		local cast = Top3StageView.cast({
			top = {
				entry(1, 7, "skeleton", 48),
				entry(2, 1, "werewolf", 31),
				entry(3, 9, "witch", 12),
			},
		})
		for _, c in cast do
			Expect.equal(Top3StageView.revealDelay(c, true), 0)
		end
		Expect.truthy(
			Top3StageView.revealDelay(cast[3], false) < Top3StageView.revealDelay(cast[2], false)
		)
		Expect.truthy(
			Top3StageView.revealDelay(cast[2], false) < Top3StageView.revealDelay(cast[1], false)
		)
	end,

	["the kit contract names what an import is missing"] = function()
		local parts: { [string]: boolean } = {}
		for _, name in Top3StageView.PARTS do
			parts[name] = true
		end
		local attachments = { StageOrigin = true, Place1 = true, Place2 = true, Place3 = true }
		Expect.deepEqual(Top3StageView.missing(parts, attachments), {})
		parts.Lanterns = nil
		attachments.Place2 = nil
		Expect.deepEqual(Top3StageView.missing(parts, attachments), { "Lanterns", "Place2" })
		Expect.equal(#Top3StageView.missing({}, {}), #Top3StageView.PARTS + 4)
	end,

	["the plinths are tiered: 1st tallest in the centre, 2nd left, 3rd lowest right"] = function()
		local p1, p2, p3 = Top3StageView.PLACES[1], Top3StageView.PLACES[2], Top3StageView.PLACES[3]
		Expect.truthy(p1.top[2] > p2.top[2] and p2.top[2] > p3.top[2])
		Expect.truthy(math.abs(p1.top[1]) < 1, "1st in the centre")
		-- Front is -Z, so the viewer's left is +X.
		Expect.truthy(p2.top[1] > 0, "2nd on the viewer's left")
		Expect.truthy(p3.top[1] < 0, "3rd on the viewer's right")
		for _, place in { p1, p2, p3 } do
			Expect.truthy(place.top[2] > Top3StageView.DECK_TOP)
			Expect.truthy(place.medallion[3] < place.top[3], "the medallion faces the camera")
		end
	end,

	["the camera keeps the stage across on any screen and never warps"] = function()
		local wide = Top3StageView.camera(16 / 9)
		Expect.truthy(wide.fov >= 30 and wide.fov <= Top3StageView.MAX_FOV)
		local across = 2 * wide.distance * math.tan(math.rad(wide.fov) / 2) * (16 / 9)
		Expect.near(across, Top3StageView.STAGE_WIDTH, 0.5)
		local phone = Top3StageView.camera(9 / 19.5)
		Expect.equal(phone.fov, Top3StageView.MAX_FOV)
		Expect.truthy(phone.distance > wide.distance, "a tall screen steps back instead of warping")
		Expect.truthy(phone.distance <= Top3StageView.MAX_DISTANCE)
		local ultra = Top3StageView.camera(32 / 9)
		Expect.truthy(ultra.fov >= 30)
		local broken = Top3StageView.camera(0)
		Expect.equal(broken.fov, wide.fov, "a missing viewport falls back to 16:9")
	end,
}
