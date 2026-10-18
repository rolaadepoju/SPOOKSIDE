--!strict
-- The physical monster unlock reveal's pure model (UX/MonsterUnlockView): the data every monster
-- shares, the Vampire's own values, the full and Reduced Motion timelines, first-view-only
-- playback, the two actions, and the audio cues it names (all must exist in the SoundRegistry).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterUnlockView = require(Shared.UX.MonsterUnlockView)
local SoundRegistry = require(Shared.Audio.SoundRegistry)

local function vampire(): MonsterUnlockView.Profile
	return MonsterUnlockView.profile("vampire") :: MonsterUnlockView.Profile
end

return {
	["every catalog monster has a reveal profile that keeps the contract"] = function()
		local count = 0
		for _, monster in MonsterCatalog.all() do
			local profile = MonsterUnlockView.profile(monster.id)
			if profile then
				count += 1
				local problems = MonsterUnlockView.problems(profile)
				Expect.equal(#problems, 0, table.concat(problems, "; "))
			end
		end
		Expect.truthy(count >= 5, "the four launch monsters and the Vampire")
		Expect.equal(MonsterUnlockView.profile("nobody"), nil)
	end,

	["the Vampire title is VAMPIRE · THE VELVET FLICKER and says nothing about purchase"] = function()
		local profile = vampire()
		Expect.equal(profile.title, "VAMPIRE · THE VELVET FLICKER")
		Expect.equal(profile.name, "VAMPIRE")
		Expect.equal(profile.epithet, "THE VELVET FLICKER")
		for _, action in MonsterUnlockView.actions(false) do
			Expect.falsy(string.find(string.lower(action.label), "purchase", 1, true))
		end
		-- The guard bites: a profile whose title said "Purchase successful" fails the contract.
		local clone: { [string]: any } = table.clone(profile :: any)
		clone.title = "PURCHASE SUCCESSFUL"
		local problems = MonsterUnlockView.problems(clone :: any)
		Expect.truthy(#problems > 0)
	end,

	["the story order: handoff, lock, candles one by one, door, silhouette, push, trait, title, stamp, actions"] = function()
		local profile = vampire()
		local last = -1
		for _, id in MonsterUnlockView.REQUIRED_BEATS do
			local beat = MonsterUnlockView.beat(profile, id)
			Expect.truthy(beat ~= nil, id)
			local at = (beat :: MonsterUnlockView.Beat).at
			Expect.truthy(at >= last, id .. " comes after the beat before it")
			last = at
		end
		local lock = MonsterUnlockView.beat(profile, "lockRelease") :: MonsterUnlockView.Beat
		local wake = MonsterUnlockView.beat(profile, "candlesWake") :: MonsterUnlockView.Beat
		local door = MonsterUnlockView.beat(profile, "doorOpen") :: MonsterUnlockView.Beat
		Expect.truthy(
			lock.at + lock.seconds <= wake.at + 0.01,
			"the lock lets go before the candles"
		)
		Expect.truthy(
			wake.at + wake.seconds <= door.at,
			"every candle is awake before the door opens"
		)
		Expect.equal(wake.material, "CANDLE_WAKE")
		Expect.equal(door.material, "WOOD_HEAVY")
		Expect.truthy(door.seconds >= 1.4, "the door opens with weight, not a snap")
		Expect.truthy(profile.candles.count >= 4)
	end,

	["the Vampire is slower, sleepier and stooped; the room answers it"] = function()
		local v = vampire().personality
		local default = (MonsterUnlockView.profile("werewolf") :: MonsterUnlockView.Profile).personality
		Expect.truthy(v.entrance.seconds > default.entrance.seconds, "an unhurried entrance")
		Expect.truthy(v.entrance.leanDegrees > default.entrance.leanDegrees, "it starts stooped")
		Expect.truthy(v.sleepyHold > default.sleepyHold, "heavy-lidded pause before it moves")
		Expect.truthy(v.bats.count > 0 and default.bats.count == 0, "bats are the Vampire's")
		Expect.truthy(v.candleLean.dip < 1, "the flames dip toward it")
		Expect.truthy(v.flick.twistDegrees > 0, "a capelet flick")
		Expect.equal(vampire().clips.flourish, "mastery")
		Expect.equal(vampire().clips.hold, "select")
		Expect.equal(vampire().clips.fallbackHold, "idle")
		Expect.equal(vampire().clips.fallbackFlourish, "burst")
		Expect.equal(vampire().clips.reveal, "reveal", "the dedicated Reveal clip hook")
	end,

	["the camera pushes in: the field of view narrows and it moves toward the door"] = function()
		local camera = vampire().camera
		Expect.truthy(camera.push.fov < camera.wide.fov)
		Expect.truthy(camera.push.pos[3] > camera.wide.pos[3], "closer to the door (+Z)")
		Expect.truthy(camera.pushSeconds > 1)
	end,

	["Reduced Motion keeps every beat and the end state but drops the travel"] = function()
		local profile = vampire()
		local full = MonsterUnlockView.timeline(profile, "full")
		local reduced = MonsterUnlockView.timeline(profile, "reduced")
		Expect.equal(#reduced, #full, "the same beats")
		for index, beat in reduced do
			Expect.equal(beat.id, full[index].id)
			Expect.truthy(
				beat.seconds <= MonsterUnlockView.REDUCED_FADE + 1e-6,
				"only a short fade"
			)
			Expect.equal(beat.cue, nil, "no travelling sound cues")
		end
		local last = reduced[#reduced]
		Expect.equal(last.id, "actions")
		Expect.truthy(
			MonsterUnlockView.duration(profile, "reduced") < 1,
			"ready in well under a second"
		)
		Expect.truthy(
			MonsterUnlockView.duration(profile, "full") > 8,
			"the full scene takes its time"
		)
		-- Title, stamp and actions still arrive in order.
		local at: { [string]: number } = {}
		for _, beat in reduced do
			at[beat.id] = beat.at
		end
		Expect.truthy(at.title <= at.ownedStamp and at.ownedStamp <= at.actions)
		local final = MonsterUnlockView.final(profile)
		Expect.equal(final.candlesLit, profile.candles.count)
		Expect.equal(final.doorDegrees, profile.door.swingDegrees)
		Expect.equal(final.stamp, "OWNED")
		Expect.truthy(final.lit and final.lockReleased and final.actions)
	end,

	["only the first view plays; a repeat, a busy stage and an unknown monster are skipped"] = function()
		local memory = MonsterUnlockView.newMemory()
		local first = MonsterUnlockView.plan(memory, "vampire", false, nil)
		Expect.equal(first.action, "play")
		Expect.equal(first.mode, "full")
		Expect.equal(MonsterUnlockView.plan(memory, "vampire", true, nil).mode, "reduced")
		MonsterUnlockView.begin(memory, "vampire")
		Expect.equal(MonsterUnlockView.plan(memory, "witch", false, nil).reason, "busy")
		MonsterUnlockView.finish(memory)
		local again = MonsterUnlockView.plan(memory, "vampire", false, nil)
		Expect.equal(again.action, "skip")
		Expect.equal(again.reason, "seen")
		Expect.equal(
			MonsterUnlockView.plan(memory, "vampire", false, true).action,
			"play",
			"forced"
		)
		Expect.equal(MonsterUnlockView.plan(memory, "nobody", false, nil).reason, "unknownMonster")
		Expect.equal(MonsterUnlockView.plan(memory, "witch", false, nil).action, "play")
	end,

	["two actions: EQUIP (or VIEW IN LOCKER once worn) and CLOSE"] = function()
		local fresh = MonsterUnlockView.actions(false)
		Expect.equal(#fresh, 2)
		Expect.equal(fresh[1].id, "equip")
		Expect.equal(fresh[1].label, "EQUIP NOW")
		Expect.truthy(fresh[1].primary)
		Expect.equal(fresh[2].id, "close")
		Expect.equal(fresh[2].label, "CLOSE")
		local worn = MonsterUnlockView.actions(true)
		Expect.equal(worn[1].id, "locker")
		Expect.equal(worn[1].label, "VIEW IN LOCKER")
		Expect.deepEqual(MonsterUnlockView.FOCUS_ORDER, { "primary", "close" })
	end,

	["layers and independently moving pieces cover foreground, midground, background"] = function()
		Expect.deepEqual(MonsterUnlockView.LAYERS, { "foreground", "midground", "background" })
		Expect.truthy(#MonsterUnlockView.MOVERS >= 8, "many pieces move on their own")
		Expect.truthy(table.find(MonsterUnlockView.MOVERS, "doorLeaf") ~= nil)
		Expect.truthy(table.find(MonsterUnlockView.MOVERS, "camera") ~= nil)
	end,

	["the kit the stage needs is what the server publishes; the Vampire's door is a Yard door stand-in"] = function()
		local View = MonsterUnlockView
		Expect.truthy(View.kitWanted("Hub"))
		Expect.truthy(View.kitWanted(nil), "unconfigured test places")
		for _, role in { "Router", "Beginner", "Match", "Tutorial" } do
			Expect.falsy(View.kitWanted(role), role)
		end
		Expect.truthy(View.kitIncludes(vampire().door.asset), "its door is published")
		for _, piece in { "YARD_Candle", "YARD_LockBar", "YARD_DoorInterior" } do
			Expect.truthy(View.kitIncludes(piece), piece)
		end
		Expect.falsy(View.kitIncludes("YARD_GradGate"))
		Expect.falsy(View.kitIncludes("YARD_HeroBell"))
	end,

	["every audio cue the reveal names is a registered cue; the gaps are listed"] = function()
		for role, cue in MonsterUnlockView.CUES do
			Expect.truthy(SoundRegistry.get(cue) ~= nil, role .. " -> " .. cue)
		end
		for _, beat in vampire().beats do
			if beat.cue then
				Expect.truthy(SoundRegistry.get(beat.cue) ~= nil, beat.id)
			end
		end
		-- A silent cue is allowed only when it is a documented gap.
		for role, cue in MonsterUnlockView.CUES do
			if SoundRegistry.uri(cue) == nil and cue ~= "UI_Stamp" then
				Expect.truthy(
					MonsterUnlockView.CUE_GAPS[cue] ~= nil,
					role .. " is silent and undocumented: " .. cue
				)
			end
		end
	end,
}
