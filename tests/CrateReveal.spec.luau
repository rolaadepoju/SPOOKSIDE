--!strict
-- The crate reveal's pure model (UX/CrateRevealView): the story order, the full and Reduced Motion
-- timelines, skip, first-view-only playback, the label (never a rarity), the duplicate-protection
-- disclosure, EQUIP / CLOSE, the kit contract names and the audio cues it names.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local CrateRevealView = require(Shared.UX.CrateRevealView)
local SoundRegistry = require(Shared.Audio.SoundRegistry)

local function sample(): CrateRevealView.Result
	return CrateRevealView.result({
		itemId = "skin_vampire_velvet",
		item = {
			id = "skin_vampire_velvet",
			kind = "skin",
			displayName = "Velvet Moth",
			scopeLabel = "Vampire only",
			monsterId = "vampire",
		},
		odds = { manifestVersion = 1, priceCoins = 300, pool = 12, skippedOwned = 3 },
	})
end

return {
	["the contract holds: story order, no banned copy"] = function()
		local problems = CrateRevealView.problems(sample())
		Expect.equal(#problems, 0, table.concat(problems, "; "))
	end,

	["the story: approach, seal crack, lock drop, lid heave, glow, stage cut, item rises, name, stamp, actions"] = function()
		Expect.deepEqual(CrateRevealView.REQUIRED_BEATS, {
			"approach",
			"sealCrack",
			"lockDrop",
			"lidHeave",
			"glow",
			"stageCut",
			"itemRises",
			"name",
			"ownedStamp",
			"actions",
		})
		local last = -1
		for _, id in CrateRevealView.REQUIRED_BEATS do
			local beat = CrateRevealView.beat(id)
			Expect.truthy(beat ~= nil, id)
			local at = (beat :: CrateRevealView.Beat).at
			Expect.truthy(at >= last, id .. " starts after the beat before it")
			last = at
		end
		local crack = CrateRevealView.beat("sealCrack") :: CrateRevealView.Beat
		local lock = CrateRevealView.beat("lockDrop") :: CrateRevealView.Beat
		local lid = CrateRevealView.beat("lidHeave") :: CrateRevealView.Beat
		local glow = CrateRevealView.beat("glow") :: CrateRevealView.Beat
		local item = CrateRevealView.beat("itemRises") :: CrateRevealView.Beat
		Expect.truthy(
			crack.at + crack.seconds <= lock.at + 1e-6,
			"the seal cracks before the lock drops"
		)
		Expect.truthy(
			lock.at + lock.seconds <= lid.at + 1e-6,
			"the lock is gone before the lid heaves"
		)
		Expect.truthy(glow.at >= lid.at and item.at >= glow.at, "light before the item")
		-- The stage cut is a held breath between the lid and the item: light only, and silent.
		local cut = CrateRevealView.beat("stageCut") :: CrateRevealView.Beat
		Expect.truthy(cut.at >= lid.at and cut.at + cut.seconds <= item.at + 1e-6)
		Expect.truthy(cut.seconds <= 0.6, "restrained")
		Expect.equal(cut.cue, nil)
		Expect.equal(lid.material, "WOOD_HEAVY")
		Expect.truthy(lid.seconds >= 1, "the lid heaves with weight, not a snap")
		Expect.truthy(CrateRevealView.duration("full") > 5, "the full reveal takes its time")
		Expect.truthy(CrateRevealView.duration("full") < 8, "and does not drag")
	end,

	["Reduced Motion keeps every beat and the end state, with no travel, in under a second"] = function()
		local full = CrateRevealView.timeline("full")
		local reduced = CrateRevealView.timeline("reduced")
		Expect.equal(#reduced, #full, "the same beats")
		for index, beat in reduced do
			Expect.equal(beat.id, full[index].id)
			Expect.truthy(beat.seconds <= CrateRevealView.REDUCED_FADE + 1e-6, "only a short fade")
			Expect.equal(beat.cue, nil, "no travelling sound cues")
		end
		Expect.truthy(CrateRevealView.duration("reduced") < CrateRevealView.REDUCED_MAX)
		local at: { [string]: number } = {}
		for _, beat in reduced do
			at[beat.id] = beat.at
		end
		Expect.truthy(
			at.name <= at.ownedStamp and at.ownedStamp <= at.actions,
			"words arrive in order"
		)
		local final = CrateRevealView.final()
		Expect.truthy(final.sealCracked and final.lockDropped and final.glow and final.itemRisen)
		Expect.equal(final.lidOpenDegrees, CrateRevealView.LID_OPEN_DEG)
		Expect.equal(final.cameraPose, "reveal")
		Expect.equal(final.stamp, "OWNED")
		-- No camera travel: one static pose, no moves, in Reduced Motion and under reduced camera.
		for _, plan in
			{
				CrateRevealView.cameraPlan("reduced", false),
				CrateRevealView.cameraPlan("full", true),
			}
		do
			Expect.falsy(plan.travel)
			Expect.equal(#plan.moves, 0)
			Expect.deepEqual(plan.poses, { "reveal" })
		end
		local travel = CrateRevealView.cameraPlan("full", false)
		Expect.truthy(travel.travel and #travel.moves == 2)
		Expect.deepEqual(travel.poses, { "approach", "hero", "reveal" })
		Expect.equal(travel.moves[2].to, "reveal")
		local item = CrateRevealView.beat("itemRises") :: CrateRevealView.Beat
		Expect.near(
			travel.moves[2].at + travel.moves[2].seconds,
			item.at + item.seconds,
			1e-6,
			"the camera settles as the item arrives"
		)
	end,

	["skip works until the actions are shown and always lands on the same end state"] = function()
		Expect.truthy(CrateRevealView.canSkip(false))
		Expect.falsy(CrateRevealView.canSkip(true), "nothing left to skip")
		Expect.equal(CrateRevealView.final().actions, true)
		Expect.equal(CrateRevealView.SKIP_LABEL, "SKIP")
		Expect.deepEqual(CrateRevealView.FOCUS_ORDER, { "skip", "primary", "close" })
	end,

	["only the first view of an item plays; a repeat, a busy stage and an empty id are skipped"] = function()
		local memory = CrateRevealView.newMemory()
		local first = CrateRevealView.plan(memory, "skin_a", false, nil)
		Expect.equal(first.action, "play")
		Expect.equal(first.mode, "full")
		Expect.equal(CrateRevealView.plan(memory, "skin_a", true, nil).mode, "reduced")
		CrateRevealView.begin(memory, "skin_a")
		Expect.equal(CrateRevealView.plan(memory, "skin_b", false, nil).reason, "busy")
		CrateRevealView.finish(memory)
		local again = CrateRevealView.plan(memory, "skin_a", false, nil)
		Expect.equal(again.action, "skip")
		Expect.equal(again.reason, "seen")
		Expect.equal(CrateRevealView.plan(memory, "skin_a", false, true).action, "play", "forced")
		Expect.equal(CrateRevealView.plan(memory, "", false, nil).reason, "noItem")
		Expect.equal(CrateRevealView.plan(memory, "skin_b", false, nil).action, "play")
	end,

	["the label is the kind and the scope, never a rarity tier"] = function()
		local result = sample()
		Expect.equal(result.name, "VELVET MOTH")
		Expect.equal(result.kind, "SKIN")
		Expect.equal(result.scope, "VAMPIRE ONLY")
		Expect.equal(result.label, "SKIN · VAMPIRE ONLY")
		Expect.equal(result.stamp, "OWNED")
		-- A universal item has no scope part; an unknown row falls back to a plain name and kind.
		local universal = CrateRevealView.result({
			itemId = "frame_candle_01",
			item = { kind = "banner", displayName = "Candle Frame", scopeLabel = "" },
		})
		Expect.equal(universal.label, "BANNER")
		local bare = CrateRevealView.result({ itemId = "emote_slow_clap" })
		Expect.equal(bare.name, "EMOTE SLOW CLAP")
		Expect.equal(bare.label, "COSMETIC")
		-- The guard bites: a label that says "Legendary" or a casino word breaks the contract.
		local bad = table.clone(result)
		bad.label = "LEGENDARY SKIN"
		Expect.truthy(#CrateRevealView.problems(bad) > 0, "rarity word")
		bad.label = "JACKPOT"
		Expect.truthy(#CrateRevealView.problems(bad) > 0, "casino word")
		bad.label = "PURCHASE SUCCESSFUL"
		Expect.truthy(#CrateRevealView.problems(bad) > 0, "purchase word")
	end,

	["the duplicate-protection disclosure says what the rules require, in plain words"] = function()
		local lines = CrateRevealView.disclosure({
			manifestVersion = 1,
			priceCoins = 300,
			pool = 12,
			skippedOwned = 3,
		})
		Expect.equal(lines[1], "Items you already own are skipped.")
		Expect.equal(
			lines[2],
			"It chose from 12 items you did not own yet. Each was equally likely."
		)
		Expect.equal(lines[3], "3 you already own were left out.")
		Expect.equal(lines[4], "Odds list v1.")
		local one = CrateRevealView.disclosure({ pool = 1, skippedOwned = 1 })
		Expect.equal(one[2], "It chose from 1 item you did not own yet. Each was equally likely.")
		Expect.equal(one[3], "1 you already own was left out.")
		-- With no odds the always-on rule line still shows.
		Expect.deepEqual(CrateRevealView.disclosure(nil), { "Items you already own are skipped." })
		Expect.equal(
			CrateRevealView.NOTHING_LEFT,
			"You own everything this crate can give you.",
			"the rules' wording for an exhausted crate"
		)
		-- No pity, streak, limited-time or urgency copy anywhere in the lines.
		for _, line in lines do
			for _, word in { "pity", "streak", "limited", "hurry", "lucky" } do
				Expect.falsy(string.find(string.lower(line), word, 1, true), line)
			end
		end
	end,

	["EQUIP and CLOSE; EQUIPPED once worn; CLOSE alone when nothing can be worn"] = function()
		local fresh = CrateRevealView.actions(true, false)
		Expect.equal(#fresh, 2)
		Expect.equal(fresh[1].id, "equip")
		Expect.equal(fresh[1].label, "EQUIP")
		Expect.truthy(fresh[1].primary and fresh[1].enabled)
		Expect.equal(fresh[2].id, "close")
		Expect.equal(fresh[2].label, "CLOSE")
		local worn = CrateRevealView.actions(true, true)
		Expect.equal(worn[1].label, "EQUIPPED")
		Expect.falsy(worn[1].enabled)
		local none = CrateRevealView.actions(false, false)
		Expect.equal(#none, 1)
		Expect.equal(none[1].id, "close")
		Expect.truthy(none[1].primary)
	end,

	["the EQUIP request names the slot the server validates"] = function()
		local skin =
			CrateRevealView.equipRequest({ kind = "skin", monsterId = "vampire" }, "s1", nil)
		Expect.deepEqual(skin :: any, { slot = "skin", itemId = "s1", monsterId = "vampire" })
		local emote = CrateRevealView.equipRequest({ kind = "emote" }, "e1", "witch")
		Expect.deepEqual(emote :: any, { slot = "emote1", itemId = "e1", monsterId = "witch" })
		local title = CrateRevealView.equipRequest({ kind = "title" }, "t1", nil)
		Expect.deepEqual(title :: any, { slot = "title", itemId = "t1" })
		Expect.equal(
			CrateRevealView.equipRequest({ kind = "emote" }, "e1", nil),
			nil,
			"a universal monster item with no monster to wear it"
		)
		Expect.equal(
			CrateRevealView.equipRequest({ kind = "stamp" }, "x", "witch"),
			nil,
			"Mastery-only"
		)
		Expect.equal(CrateRevealView.equipRequest(nil, "x", "witch"), nil, "unknown row")
	end,

	["the kit contract names the pieces, parts, anchors and cameras by the Blender contract"] = function()
		local parts = CrateRevealView.KIT_PARTS
		for _, key in
			{ "body", "lid", "lock", "sealL", "sealR", "glow", "seamGlow", "candles", "flames" }
		do
			Expect.truthy(parts[key] ~= nil and string.sub(parts[key], 1, 11) == "CRATE_Trunk", key)
		end
		Expect.equal(CrateRevealView.KIT_PIECE, "CRATE_Trunk")
		Expect.truthy(table.find(CrateRevealView.KIT_ANCHORS, "ItemAnchor") ~= nil)
		for _, set in { CrateRevealView.CAMERAS.main, CrateRevealView.CAMERAS.phone } do
			for _, key in { "approach", "hero", "reveal" } do
				Expect.truthy(set[key] ~= nil, key)
			end
			Expect.truthy(
				set.hero.fov < set.approach.fov + 1e-6,
				"the hero is no wider than the approach"
			)
		end
		Expect.truthy(
			CrateRevealView.poses(true).hero.pos[3] < CrateRevealView.poses(false).hero.pos[3],
			"phone stands farther back"
		)
	end,

	["every audio cue the reveal names is a registered cue; the gaps are listed"] = function()
		for role, cue in CrateRevealView.CUES do
			Expect.truthy(SoundRegistry.get(cue) ~= nil, role .. " -> " .. cue)
		end
		for _, beat in CrateRevealView.timeline("full") do
			if beat.cue then
				Expect.truthy(SoundRegistry.get(beat.cue) ~= nil, beat.id)
			end
		end
		for role, cue in CrateRevealView.CUES do
			if SoundRegistry.uri(cue) == nil and cue ~= "UI_Stamp" then
				Expect.truthy(
					CrateRevealView.CUE_GAPS[cue] ~= nil,
					role .. " is silent and undocumented: " .. cue
				)
			end
		end
	end,

	["many pieces move on their own"] = function()
		Expect.truthy(#CrateRevealView.MOVERS >= 8)
		for _, id in { "camera", "lid", "lock", "item", "glow" } do
			Expect.truthy(table.find(CrateRevealView.MOVERS, id) ~= nil, id)
		end
	end,
}
