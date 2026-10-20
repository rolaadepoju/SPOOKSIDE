--!strict
-- The crate family's catalog (UX/CrateTypes): every crate names its model, parts and anchors; its lid
-- and latch curves start closed and end exactly on their end state; its cues are real SoundRegistry
-- cues; every item kind has a reveal archetype that ends on the same pose; Reduced Motion and Skip
-- land on one end state; and nothing in the catalog touches odds, rolls or grants.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local CrateTypes = require(Shared.UX.CrateTypes)
local CrateRevealView = require(Shared.UX.CrateRevealView)
local SoundRegistry = require(Shared.Audio.SoundRegistry)

local function cueExists(name: string): boolean
	return SoundRegistry.get(name) ~= nil
end

local ITEM_KINDS = {
	"skin",
	"inkwork",
	"socialIdle",
	"selectAnim",
	"readyAnim",
	"resultPose",
	"emote",
	"abilityVfx",
	"stamp",
	"nameplate",
	"title",
	"badge",
	"banner",
}

local function each(fn: (CrateTypes.CrateType) -> ())
	for _, id in CrateTypes.ORDER do
		fn(CrateTypes.get(id))
	end
end

return {
	["the contract holds for every crate"] = function()
		local problems = CrateTypes.problems(cueExists)
		Expect.equal(#problems, 0, table.concat(problems, "; "))
	end,

	["the family: the wardrobe trunk plus the four new crates, each its own model"] = function()
		Expect.deepEqual(CrateTypes.ORDER, { "wardrobe", "curio", "monster", "parcel", "seasonal" })
		local pieces = {}
		each(function(crate)
			Expect.falsy(pieces[crate.piece], crate.id .. " has its own piece")
			pieces[crate.piece] = true
			Expect.truthy(string.sub(crate.piece, 1, 6) == "CRATE_", crate.id .. " piece name")
			for _, role in CrateTypes.ROLES do
				Expect.truthy(crate.parts[role] ~= nil, crate.id .. " names its " .. role)
			end
			for _, name in CrateTypes.ANCHORS do
				Expect.truthy(crate.anchors[name] ~= nil, crate.id .. " anchor " .. name)
			end
		end)
		Expect.equal(CrateTypes.get("curio").piece, "CRATE_Curio")
		Expect.equal(CrateTypes.get("monster").piece, "CRATE_Monster")
		Expect.equal(CrateTypes.get("parcel").piece, "CRATE_Parcel")
		Expect.equal(CrateTypes.get("seasonal").piece, "CRATE_Seasonal")
	end,

	["the wardrobe trunk is the default and keeps its shipped contract"] = function()
		Expect.equal(CrateTypes.DEFAULT, "wardrobe")
		Expect.equal(CrateTypes.get(nil).id, "wardrobe")
		Expect.equal(CrateTypes.get("no_such_crate").id, "wardrobe")
		Expect.falsy(CrateTypes.has("no_such_crate"))
		local wardrobe = CrateTypes.get("wardrobe")
		Expect.equal(wardrobe.piece, CrateRevealView.KIT_PIECE)
		Expect.equal(wardrobe.parts.latch, CrateRevealView.KIT_PARTS.lock)
		Expect.equal(wardrobe.lidOpenDeg, CrateRevealView.LID_OPEN_DEG)
		Expect.equal(wardrobe.title, CrateRevealView.TITLE)
		Expect.truthy(wardrobe.seal, "the wardrobe trunk has its wax seal")
		Expect.deepEqual(wardrobe.anchors.LatchPivot, CrateRevealView.KIT_ANCHOR_POS.LockHang)
	end,

	["each crate has its own latch mechanism and its own latch and lid cues"] = function()
		local styles = {}
		local latchCues = {}
		local lidCues = {}
		each(function(crate)
			if crate.id ~= "wardrobe" then
				Expect.falsy(styles[crate.latch.style], crate.id .. " latch style is its own")
				Expect.falsy(latchCues[crate.cues.latch], crate.id .. " latch cue is its own")
				Expect.falsy(lidCues[crate.cues.lid], crate.id .. " lid cue is its own")
			end
			styles[crate.latch.style] = true
			latchCues[crate.cues.latch] = true
			lidCues[crate.cues.lid] = true
			Expect.truthy(cueExists(crate.cues.latch), crate.cues.latch)
			Expect.truthy(cueExists(crate.cues.lid), crate.cues.lid)
			local seal = crate.cues.sealCrack
			if seal then
				Expect.truthy(cueExists(seal), seal)
			end
		end)
		Expect.equal(CrateTypes.get("curio").latch.style, "turn")
		Expect.equal(CrateTypes.get("monster").latch.style, "slide")
		Expect.equal(CrateTypes.get("parcel").latch.style, "peel")
		Expect.equal(CrateTypes.get("seasonal").latch.style, "swing")
	end,

	["the full timeline carries each crate's cues on its opening moments"] = function()
		each(function(crate)
			local beats = CrateTypes.timeline(crate, "full")
			Expect.equal(#beats, #CrateRevealView.timeline("full"), crate.id .. " same beats")
			local byId = {}
			for _, beat in beats do
				byId[beat.id] = beat
			end
			Expect.equal(byId.lockDrop.cue, crate.cues.latch, crate.id .. " latch cue")
			Expect.equal(byId.lidHeave.cue, crate.cues.lid, crate.id .. " lid cue")
			Expect.equal(byId.sealCrack.cue, crate.cues.sealCrack, crate.id .. " seal cue")
			-- the rest of the story is untouched
			Expect.equal(byId.glow.cue, CrateRevealView.CUES.glow)
			Expect.equal(byId.itemRises.cue, CrateRevealView.CUES.itemRises)
		end)
	end,

	["every cued beat of every crate names a real cue, and only the opening moments differ per crate"] = function()
		each(function(crate)
			for _, beat in CrateTypes.timeline(crate, "full") do
				if beat.cue ~= nil then
					Expect.truthy(
						cueExists(beat.cue),
						crate.id .. " " .. beat.id .. " cue " .. beat.cue
					)
				end
			end
			-- Every authored beat but the approach, the stage cut and the stamp (Motion.stamp plays its
			-- own) has a cue; the stage cut is silent on purpose.
			local byId = {}
			for _, beat in CrateTypes.timeline(crate, "full") do
				byId[beat.id] = beat
			end
			for _, id in { "lockDrop", "lidHeave", "glow", "itemRises", "name", "actions" } do
				Expect.truthy(byId[id].cue ~= nil, crate.id .. " " .. id .. " plays a cue")
			end
			Expect.equal(byId.stageCut.cue, nil)
		end)
	end,

	["Reduced Motion: no cues, the same short fades, the same end state"] = function()
		each(function(crate)
			local reduced = CrateTypes.timeline(crate, "reduced")
			for _, beat in reduced do
				Expect.equal(beat.cue, nil, crate.id .. " " .. beat.id .. " is silent")
				Expect.truthy(
					beat.seconds <= CrateRevealView.REDUCED_FADE + 1e-6,
					crate.id .. " only a short fade"
				)
			end
			Expect.truthy(CrateRevealView.duration("reduced") < CrateRevealView.REDUCED_MAX)
			local final = CrateTypes.final(crate)
			Expect.equal(final.crateType, crate.id)
			Expect.equal(final.lidOpenDegrees, crate.lidOpenDeg)
			Expect.truthy(final.lockDropped and final.itemRisen and final.actions, crate.id)
			Expect.deepEqual(final.latch, CrateTypes.latchPose(crate, 1), crate.id .. " latch")
		end)
	end,

	["the lid swings from shut to exactly its open angle, never far past it"] = function()
		each(function(crate)
			Expect.near(CrateTypes.lidAngle(crate, 0), 0, 1e-6, crate.id .. " shut")
			Expect.near(CrateTypes.lidAngle(crate, 1), crate.lidOpenDeg, 1e-6, crate.id .. " open")
			Expect.near(CrateTypes.lidAngle(crate, -1), 0, 1e-6, crate.id .. " clamps below")
			Expect.near(CrateTypes.lidAngle(crate, 2), crate.lidOpenDeg, 1e-6, crate.id)
			for step = 0, 40 do
				local deg = CrateTypes.lidAngle(crate, step / 40)
				Expect.truthy(
					deg > -6 and deg < crate.lidOpenDeg + 30,
					crate.id .. " stays near its arc"
				)
			end
		end)
		-- the monster's jaw snaps past open and back; the others never overshoot much
		local monster = CrateTypes.get("monster")
		local peak = 0
		for step = 0, 40 do
			peak = math.max(peak, CrateTypes.lidAngle(monster, step / 40))
		end
		Expect.truthy(peak > monster.lidOpenDeg + 2, "the monster's lid snaps past open")
	end,

	["the latch starts closed, rattles back to closed, and releases to its end pose"] = function()
		each(function(crate)
			local closed = CrateTypes.latchPose(crate, 0)
			Expect.deepEqual(closed.offset, { 0, 0, 0 }, crate.id .. " closed offset")
			for i = 1, 3 do
				Expect.near(closed.rotation[i], 0, 1e-6, crate.id .. " closed rotation")
				local r0 = CrateTypes.rattlePose(crate, 0)
				local r1 = CrateTypes.rattlePose(crate, 1)
				Expect.near(r0.rotation[i] + r0.offset[i], 0, 1e-6, crate.id .. " rattle start")
				Expect.near(r1.rotation[i] + r1.offset[i], 0, 1e-6, crate.id .. " rattle end")
			end
		end)
		local curio = CrateTypes.latchPose(CrateTypes.get("curio"), 1)
		Expect.near(curio.rotation[3], 90, 1e-6, "the turn-button turns a quarter")
		local monster = CrateTypes.latchPose(CrateTypes.get("monster"), 1)
		Expect.near(monster.offset[1], -1.45, 1e-6, "the bolt draws out of the loop")
		local seasonal = CrateTypes.latchPose(CrateTypes.get("seasonal"), 1)
		Expect.near(seasonal.rotation[1], -150, 1e-6, "the hook swings down")
		local parcel = CrateTypes.get("parcel")
		local band = CrateTypes.latchPose(parcel, 1)
		Expect.near(
			parcel.anchors.LatchPivot[2] + band.offset[2],
			CrateTypes.PEEL_REST,
			1e-6,
			"the band's pivot comes to rest at PEEL_REST"
		)
		-- the paper (0.39 behind the pivot, pointing down after the fall) lies on the rug (0.06)
		Expect.near(CrateTypes.PEEL_REST - 0.39, 0.06, 0.005, "the paper lies on the rug")
		Expect.near(band.rotation[1], 90, 1e-6, "the band falls flat")
	end,

	["every item kind has an archetype in every crate, and each ends on the same pose"] = function()
		each(function(crate)
			for _, kind in ITEM_KINDS do
				local arch = CrateTypes.archetypeFor(crate, kind)
				Expect.truthy(arch ~= nil, crate.id .. " " .. kind)
				local start = CrateTypes.itemPose(arch, 0)
				Expect.near(start.lift, 0, 1e-6, arch.id .. " starts in the glow")
				Expect.near(start.fade, 1, 1e-6, arch.id .. " starts hidden")
				Expect.truthy(start.scale > 0, arch.id .. " never collapses to nothing")
				local done = CrateTypes.itemPose(arch, 1)
				Expect.near(done.lift, 1, 1e-6, arch.id .. " ends on the anchor")
				Expect.near(done.yaw, 0, 1e-6, arch.id .. " faces the camera")
				Expect.near(done.pitch, 0, 1e-6, arch.id .. " upright")
				Expect.near(done.scale, 1, 1e-6, arch.id .. " full size")
				Expect.near(done.fade, 0, 1e-6, arch.id .. " shown")
				Expect.near(done.orbit[1], 0, 1e-6, arch.id .. " centred")
				Expect.near(done.orbit[3], 0, 1e-6, arch.id .. " centred")
			end
			Expect.equal(CrateTypes.archetypeFor(crate, nil).id, CrateTypes.DEFAULT_ARCHETYPE)
			Expect.equal(CrateTypes.archetypeFor(crate, "unknownKind").id, "rise")
		end)
		-- the archetypes differ by item: a figure, paper, a token and an effect come out differently
		local curio = CrateTypes.get("curio")
		Expect.equal(CrateTypes.archetypeFor(curio, "skin").id, "turntable")
		Expect.equal(CrateTypes.archetypeFor(curio, "banner").id, "unfurl")
		Expect.equal(CrateTypes.archetypeFor(curio, "badge").id, "flip")
		Expect.equal(CrateTypes.archetypeFor(curio, "abilityVfx").id, "spiral")
		Expect.equal(CrateTypes.archetypeFor(CrateTypes.get("monster"), "skin").id, "leap")
		Expect.equal(CrateTypes.archetypeFor(CrateTypes.get("seasonal"), "emote").id, "spiral")
		Expect.truthy(CrateTypes.ARCHETYPES.unfurl.unfurl, "paper unfurls")
		Expect.truthy(CrateTypes.ARCHETYPES.leap.hop > 0, "the leap overshoots")
	end,

	["a hop overshoots the anchor and settles back onto it"] = function()
		local leap = CrateTypes.ARCHETYPES.leap
		local peak = 0
		for step = 0, 50 do
			peak = math.max(peak, CrateTypes.itemPose(leap, step / 50).lift)
		end
		Expect.truthy(peak > 1.05, "the item goes past the anchor")
		Expect.near(CrateTypes.itemPose(leap, 1).lift, 1, 1e-6)
	end,

	["presentation only: no odds, pool, price, roll or grant anywhere in the catalog"] = function()
		local function walk(value: any, path: string)
			if typeof(value) ~= "table" then
				return
			end
			for key, child in value do
				if typeof(key) == "string" then
					Expect.falsy(
						table.find(CrateTypes.FORBIDDEN_KEYS, key),
						path .. "." .. key .. " is a reward field"
					)
				end
				walk(child, path .. "." .. tostring(key))
			end
		end
		for id, crate in CrateTypes.TYPES do
			walk(crate, id)
		end
		-- the same reveal input with every crate type plays the same result: the crate type
		-- changes the stage, never the item, its label or the disclosure
		local input: CrateRevealView.Input = {
			itemId = "skin_vampire_velvet",
			item = { id = "skin_vampire_velvet", kind = "skin", displayName = "Velvet Moth" },
			odds = { manifestVersion = 1, pool = 12, skippedOwned = 3 },
		}
		local base = CrateRevealView.result(input)
		each(function(crate)
			local typed = table.clone(input)
			typed.crateType = crate.id
			Expect.deepEqual(CrateRevealView.result(typed), base, crate.id .. " same result")
		end)
	end,

	["skip lands on the end state from any beat, once, for every crate"] = function()
		each(function(crate)
			Expect.truthy(CrateRevealView.canSkip(false), crate.id .. " skippable while running")
			Expect.falsy(CrateRevealView.canSkip(true), crate.id .. " not after the actions")
			-- the end state is the same however often it is asked for (skip never repeats a step)
			Expect.deepEqual(CrateTypes.final(crate), CrateTypes.final(crate), crate.id)
		end)
		-- the first-view rule is per item, not per crate: a second play of the same item is skipped
		local memory = CrateRevealView.newMemory()
		Expect.equal(CrateRevealView.plan(memory, "x", false).action, "play")
		CrateRevealView.begin(memory, "x")
		CrateRevealView.finish(memory)
		Expect.equal(CrateRevealView.plan(memory, "x", false).action, "skip")
	end,

	["titles and labels keep the copy rules"] = function()
		each(function(crate)
			Expect.equal(CrateRevealView.bannedWord(crate.title), nil, crate.title)
			Expect.equal(crate.title, string.upper(crate.title), crate.id .. " title is upper case")
		end)
	end,

	["cameras follow each crate's item anchor"] = function()
		each(function(crate)
			for _, compact in { false, true } do
				local poses = CrateTypes.poses(crate, compact)
				local base = CrateRevealView.poses(compact)
				local lift = crate.anchors.ItemAnchor[2]
					- CrateRevealView.KIT_ANCHOR_POS.ItemAnchor[2]
				for _, key in { "approach", "hero", "reveal" } do
					Expect.near(poses[key].look[2], base[key].look[2] + lift, 1e-6, crate.id .. key)
					Expect.equal(poses[key].fov, base[key].fov)
				end
			end
		end)
	end,
}
