--!strict
-- The postmatch Top 3 stage (docs/art/top3/top3-stage.md): who stands on which plinth, the art
-- contract the client presenter checks, the reveal beats and the camera framing. Pure: the
-- client's Presentation/Cinematic/Top3StagePresenter builds the 3D stage from these answers and
-- UI/Screens/Match/Postmatch prints the ribbons over it.
--
-- Who is 1st, 2nd and 3rd is the server's frozen result (MatchState.Results.top, already ordered
-- by MatchResult.place); this module never re-orders or re-scores anyone. A plinth is the
-- server's placement; the winner's pose, light and printed rank follow the shared rank
-- (PostmatchView.top3), so players tied on score stand as equals ("=1") even though the server
-- broke the tie for settlement. Fewer than three players leave the higher plinths empty.

local PostmatchView = require(script.Parent.PostmatchView)

local Top3StageView = {}

-- Art contract: ReplicatedStorage.Top3Kit.Top3Stage, imported from the Blender build
-- (tools/blender/top3/build_top3_stage.py → assets/top3/stage.json "contract"). The client builds
-- the stage (the postmatch is client presentation), so the kit replicates.
Top3StageView.KIT = "Top3Kit"
Top3StageView.MODEL = "Top3Stage"
Top3StageView.PRIMARY = "Floor"
Top3StageView.PARTS = table.freeze({
	"Floor",
	"Backdrop",
	"Plinth1",
	"Plinth2",
	"Plinth3",
	"Arch",
	"Lanterns",
	"Candles",
})
Top3StageView.ORIGIN = "StageOrigin" -- on Floor, at the stage pivot (deck centre, on the ground)
Top3StageView.ATTACHMENTS = table.freeze({ "StageOrigin", "Place1", "Place2", "Place3" })

export type Place = {
	top: { number }, -- plinth top centre from the stage pivot (X, Y up, Z; front is -Z)
	medallion: { number }, -- the blank medallion on the plinth front (the printed rank)
	yaw: number, -- degrees about Y, toward the centre
}

-- From assets/top3/stage.json "places" (Roblox model space). Rebuilding the Blender stage
-- rewrites the manifest; copy its numbers here (the TEMP stand-in and the attachments use them).
Top3StageView.PLACES = table.freeze({
	[1] = table.freeze({ top = { -0.16, 6.0, 0 }, medallion = { -0.036, 2.72, -2.267 }, yaw = 0 }),
	[2] = table.freeze({
		top = { 7.999, 4.6, 0.776 },
		medallion = { 7.592, 2.328, -1.263 },
		yaw = 7,
	}),
	[3] = table.freeze({
		top = { -7.978, 3.6, 0.775 },
		medallion = { -7.552, 2.048, -1.258 },
		yaw = -8,
	}),
}) :: { [number]: Place }
Top3StageView.DECK_TOP = 1.2
Top3StageView.STAGE_WIDTH = 34 -- studs the camera keeps in frame (the arch with its curtains)
Top3StageView.MAX_FOV = 70
Top3StageView.MAX_DISTANCE = 60

-- Where the stage stands when the map authors no `Top3StageMarker`: this far above the map's
-- pivot, out of everyone's way (it is local to each client and never collides).
Top3StageView.SKY_OFFSET = 600

-- The reveal, the same beats as the ribbons (3rd → 2nd → 1st). Seconds after the stage wakes.
Top3StageView.REVEAL_SECONDS = table.freeze({ [3] = 0.35, [2] = 1.05, [1] = 1.85 })
Top3StageView.RISE_SECONDS = 0.45 -- a figure rising onto its plinth (full motion only)
Top3StageView.RISE_STUDS = 2.5

export type Cast = {
	plinth: number, -- 1, 2 or 3: the server's placement
	userId: number,
	monster: string,
	rank: number, -- shared rank (equal scores share it)
	tied: boolean,
	winner: boolean, -- shared rank 1: the winner's light and pose
	label: string, -- printed on the medallion: "1", "2", "=1"
}

-- The stage's cast from the server's frozen board: at most one monster per plinth, in plinth
-- order. Malformed entries (no monster, a placement outside 1..3, a second entry for a placement
-- or a player) stand nowhere rather than guessing.
function Top3StageView.cast(results: { [string]: any }?): { Cast }
	local slots = PostmatchView.top3(results, 0, function()
		return ""
	end)
	-- A placement or a player that appears twice is contested: nobody stands there (the board
	-- order of equal placements is not stable, so "first wins" would be a guess).
	local perPlacement: { [number]: number } = {}
	local perPlayer: { [any]: number } = {}
	for _, slot in slots do
		perPlacement[slot.placement] = (perPlacement[slot.placement] or 0) + 1
		local id: any = slot.userId
		if id ~= nil then
			perPlayer[id] = (perPlayer[id] or 0) + 1
		end
	end
	local cast: { Cast } = {}
	for _, slot in slots do
		local placement = slot.placement
		if
			placement == math.floor(placement)
			and placement >= 1
			and placement <= 3
			and perPlacement[placement] == 1
			and typeof(slot.userId) == "number"
			and perPlayer[slot.userId] == 1
			and typeof(slot.monster) == "string"
			and slot.monster ~= ""
		then
			table.insert(cast, {
				plinth = placement,
				userId = slot.userId,
				monster = slot.monster,
				rank = slot.rank,
				tied = slot.tied,
				winner = slot.rank == 1,
				label = slot.plinth,
			})
		end
	end
	return cast
end

-- Plinths nobody stands on (fewer than three players): they stay dark, never filled in.
function Top3StageView.empty(cast: { Cast }): { number }
	local used: { [number]: boolean } = {}
	for _, entry in cast do
		used[entry.plinth] = true
	end
	local out = {}
	for plinth = 1, 3 do
		if not used[plinth] then
			table.insert(out, plinth)
		end
	end
	return out
end

-- When a figure appears: by shared rank, so tied winners arrive together. Reduced Motion shows
-- the whole stage at once.
function Top3StageView.revealDelay(entry: Cast, reduced: boolean): number
	if reduced then
		return 0
	end
	return Top3StageView.REVEAL_SECONDS[entry.rank]
		or Top3StageView.REVEAL_SECONDS[entry.plinth]
		or 0
end

-- The contract names missing from an imported kit (empty: use it; otherwise the TEMP stand-in).
function Top3StageView.missing(
	parts: { [string]: boolean },
	attachments: { [string]: boolean }
): { string }
	local out = {}
	for _, name in Top3StageView.PARTS do
		if not parts[name] then
			table.insert(out, name)
		end
	end
	for _, name in Top3StageView.ATTACHMENTS do
		if not attachments[name] then
			table.insert(out, name)
		end
	end
	return out
end

export type Framing = {
	distance: number, -- studs in front of the stage pivot (along the stage's front, -Z)
	height: number, -- camera height above the pivot
	lookHeight: number, -- the point it looks at, above the pivot
	fov: number, -- vertical field of view, degrees
}

-- A straight-on proscenium shot that keeps STAGE_WIDTH studs across on any screen shape: wide
-- screens use a tighter lens, tall ones (portrait phones) a wider one, clamped so it never warps.
function Top3StageView.camera(aspect: number): Framing
	local a = if aspect > 0.2 then aspect else 16 / 9
	local distance = 31
	local halfWidth = Top3StageView.STAGE_WIDTH / 2
	local horizontal = 2 * math.atan(halfWidth / distance)
	local vertical = 2 * math.atan(math.tan(horizontal / 2) / a)
	local fov = math.clamp(math.deg(vertical), 30, Top3StageView.MAX_FOV)
	if math.deg(vertical) > Top3StageView.MAX_FOV then
		-- Too tall for the lens: step back instead (bounded) so the plinths still fit across.
		local across = math.tan(math.rad(Top3StageView.MAX_FOV) / 2) * a
		distance = math.min(Top3StageView.MAX_DISTANCE, halfWidth / across)
	end
	return { distance = distance, height = 8.8, lookHeight = 8.4, fov = fov }
end

return table.freeze(Top3StageView)
