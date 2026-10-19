--!strict
-- The music state resolution (Shared/Audio/MusicState), headless: every place role and screen asks
-- for the right bed, the final minute goes HOT once and stays hot, Ranked and Custom matches use
-- their beds, results play the outcome sting then go quiet, and the music cues exist in the registry
-- as silent-until-uploaded Music-group cues.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local MusicState = require(Shared.Audio.MusicState)
local SoundRegistry = require(Shared.Audio.SoundRegistry)

type Facts = MusicState.Facts

local function facts(o: { [string]: any }): Facts
	local f: { [string]: any } = { role = "Match", matchType = "Casual" }
	for key, value in o do
		f[key] = value
	end
	return f :: any
end

local function state(o: { [string]: any }): string
	return MusicState.resolve(facts(o)).state
end

local function board(entries: { { any } }): any
	local rows = {}
	for index, entry in entries do
		table.insert(rows, { userId = entry[1], placement = index, left = entry[2] == true })
	end
	return { board = rows }
end

return {
	["places: the Router is silent, the First Knock has its own state"] = function()
		Expect.equal(state({ role = "Router" }), "SILENT")
		Expect.equal(state({ role = "Tutorial", phase = "Live" }), "FIRST_KNOCK")
		Expect.equal(MusicState.resolve(facts({ role = "Tutorial" })).cue, "Music_Yard")
	end,

	["social: the Hub and the Yard follow the player's CasualState"] = function()
		Expect.equal(state({ role = "Hub", casual = "social" }), "SOCIAL_HUB")
		Expect.equal(state({ role = "Hub" }), "SOCIAL_HUB")
		Expect.equal(state({ role = "Hub", casual = "queued", phase = "Live" }), "SOCIAL_HUB")
		Expect.equal(state({ role = "Beginner", casual = "social" }), "YARD")
		Expect.equal(state({ role = "Beginner", casual = "queued", phase = "Live" }), "YARD")
		-- Another group's live round never changes a social player's bed.
		Expect.equal(state({ role = "Hub", casual = "social", phase = "Live" }), "SOCIAL_HUB")
	end,

	["shop: the shop bed replaces the social bed while it is open"] = function()
		Expect.equal(state({ role = "Hub", casual = "social", shopOpen = true }), "SHOP")
		Expect.equal(state({ role = "Hub", shopOpen = false }), "SOCIAL_HUB")
		Expect.equal(MusicState.resolve(facts({ role = "Hub", shopOpen = true })).cue, "Music_Shop")
	end,

	["select: monster select has its bed, tucked away it is the social bed again"] = function()
		local pick = { role = "Hub", casual = "loadout", phase = "Loadout" }
		Expect.equal(state(pick), "MONSTER_SELECT")
		pick.casual = "ready"
		Expect.equal(state(pick), "MONSTER_SELECT")
		pick.selectHidden = true
		Expect.equal(state(pick), "SOCIAL_HUB")
		Expect.equal(
			state({ role = "Beginner", casual = "loadout", phase = "Loadout" }),
			"MONSTER_SELECT"
		)
		Expect.equal(state({ role = "Match", phase = "Loadout" }), "MONSTER_SELECT")
		-- Join in progress: the one quick pick.
		Expect.equal(
			state({ role = "Match", phase = "Live", quickLoadout = true }),
			"MONSTER_SELECT"
		)
	end,

	["keep: Live is KEEP_NORMAL, then KEEP_HOT in the final minute"] = function()
		local live = { role = "Match", phase = "Live" }
		Expect.equal(state(live), "KEEP_NORMAL")
		live.timeLeft = 200
		Expect.equal(state(live), "KEEP_NORMAL")
		live.timeLeft = 61
		Expect.equal(state(live), "KEEP_NORMAL")
		live.timeLeft = 60
		Expect.equal(state(live), "KEEP_HOT")
		live.timeLeft = 5
		local hot = MusicState.resolve(facts(live))
		Expect.equal(hot.state, "KEEP_HOT")
		Expect.equal(hot.cue, "Music_KeepHot")
		Expect.truthy(hot.hot)
		Expect.equal(
			MusicState.resolve(facts({ role = "Match", phase = "Live" })).cue,
			"Music_KeepNormal"
		)
	end,

	["keep: hot latches for the match and never flips back"] = function()
		-- The clock is unknown or jumps back (a late snapshot): the latch holds.
		local hot = { role = "Match", phase = "Live", hotLatched = true }
		Expect.equal(state(hot), "KEEP_HOT")
		hot.timeLeft = 120
		Expect.equal(state(hot), "KEEP_HOT")
		-- Nothing but the clock and the latch decide it: no carrier or pumpkin fact exists here.
		Expect.equal(MusicState.isHot("Live", nil, false), false)
		Expect.equal(MusicState.isHot("Live", -3, false), false)
		Expect.equal(MusicState.isHot("Loadout", 10, false), false)
		Expect.equal(MusicState.isHot("Live", 10, false), true)
		Expect.equal(MusicState.isHot("Live", 500, true), true)
		-- A new match starts cold (the director clears the latch when the MatchId changes).
		Expect.equal(state({ role = "Match", phase = "Live", timeLeft = 240 }), "KEEP_NORMAL")
	end,

	["keep: Normal and Hot are synced and the hot switch keeps the time position"] = function()
		Expect.equal(MusicState.SYNCED.Music_KeepNormal, "Music_KeepHot")
		Expect.equal(MusicState.SYNCED.Music_KeepHot, "Music_KeepNormal")
		Expect.equal(MusicState.SYNCED.Music_Hub, nil)
		Expect.equal(MusicState.FADE, 1.5)
		Expect.truthy(MusicState.STING_FADE < MusicState.FADE)
	end,

	["hub round: the player's own participation decides, never the server's phase"] = function()
		Expect.equal(
			state({ role = "Hub", casual = "playing", phase = "Live", matchType = "Casual" }),
			"KEEP_NORMAL"
		)
		Expect.equal(
			state({ role = "Hub", casual = "playing", phase = "Live", timeLeft = 30 }),
			"KEEP_HOT"
		)
		Expect.equal(state({ role = "Hub", casual = "playing", phase = "Countdown" }), "SILENT")
		Expect.equal(
			state({ role = "Beginner", casual = "playing", phase = "Live" }),
			"KEEP_NORMAL"
		)
		-- A stale phase from the round they just left never reopens select.
		Expect.equal(state({ role = "Hub", casual = "playing", phase = "Loadout" }), "SILENT")
	end,

	["cinematic and the TIME! beat are quiet for Casual"] = function()
		for _, phase in { "Locked", "Loading", "Intro", "Countdown", "Outro", "Ending" } do
			Expect.equal(state({ role = "Match", phase = phase }), "SILENT", phase)
		end
		Expect.equal(state({ role = "Match", phase = nil }), "SILENT")
		Expect.equal(state({ role = "", phase = nil }), "SILENT")
	end,

	["custom: Custom games play the Keep beds as CUSTOM_GAME"] = function()
		local custom = { role = "Match", matchType = "Custom", phase = "Live" }
		local normal = MusicState.resolve(facts(custom))
		Expect.equal(normal.state, "CUSTOM_GAME")
		Expect.equal(normal.cue, "Music_KeepNormal")
		custom.timeLeft = 40
		local hot = MusicState.resolve(facts(custom))
		Expect.equal(hot.state, "CUSTOM_GAME")
		Expect.equal(hot.cue, "Music_KeepHot")
		Expect.truthy(hot.hot)
		Expect.equal(
			state({ role = "Match", matchType = "Custom", phase = "Waiting" }),
			"SOCIAL_HUB"
		)
		Expect.equal(
			state({ role = "Match", matchType = "Custom", phase = "Loadout" }),
			"MONSTER_SELECT"
		)
	end,

	["ranked: staging and the game share one theme"] = function()
		local function ranked(phase: string, extra: { [string]: any }?): MusicState.Desired
			local f: { [string]: any } = { role = "Match", matchType = "Ranked", phase = phase }
			for key, value in extra or {} do
				f[key] = value
			end
			return MusicState.resolve(facts(f))
		end
		for _, phase in { "Waiting", "Loadout", "Locked", "Loading", "Intro", "Countdown" } do
			local want = ranked(phase)
			Expect.equal(want.state, "RANKED_STAGING", phase)
			Expect.equal(want.cue, "Music_Ranked", phase)
		end
		local game = ranked("Live", { timeLeft = 20 })
		Expect.equal(game.state, "RANKED_GAME")
		Expect.equal(game.cue, "Music_Ranked")
		Expect.equal(game.hot, false)
		Expect.equal(ranked("Ending").state, "SILENT")
		Expect.equal(ranked("Outro").state, "SILENT")
		Expect.equal(ranked("Podium").state, "RESULTS")
	end,

	["results: every results screen is RESULTS with no loop"] = function()
		for _, phase in { "Podium", "Scoreboard", "Rewards", "Closed" } do
			local want = MusicState.resolve(facts({ role = "Match", phase = phase }))
			Expect.equal(want.state, "RESULTS", phase)
			Expect.equal(want.cue, nil, phase)
		end
		Expect.equal(state({ role = "Hub", casual = "postmatch", phase = "Scoreboard" }), "RESULTS")
		-- Back in the social Hub the bed returns.
		Expect.equal(state({ role = "Hub", casual = "social", phase = "Scoreboard" }), "SOCIAL_HUB")
	end,

	["outcome: top, finish and practice"] = function()
		-- Practice: nobody else finished.
		Expect.equal(MusicState.outcome(board({ { 1 } }), 1), "practice")
		Expect.equal(MusicState.outcome(board({ { 1 }, { 2, true } }), 1), "practice")
		-- Two players: the winner is top, the other finishes.
		Expect.equal(MusicState.outcome(board({ { 1 }, { 2 } }), 1), "top")
		Expect.equal(MusicState.outcome(board({ { 1 }, { 2 } }), 2), "finish")
		-- Six players: the podium is top, the rest finish.
		local six = board({ { 1 }, { 2 }, { 3 }, { 4 }, { 5 }, { 6 } })
		Expect.equal(MusicState.outcome(six, 3), "top")
		Expect.equal(MusicState.outcome(six, 4), "finish")
		-- Four players: the better half.
		local four = board({ { 1 }, { 2 }, { 3 }, { 4 } })
		Expect.equal(MusicState.outcome(four, 2), "top")
		Expect.equal(MusicState.outcome(four, 3), "finish")
		-- A player not on the board, or no board yet, finishes.
		Expect.equal(MusicState.outcome(six, 99), "finish")
		Expect.equal(MusicState.outcome(nil, 1), "finish")
		Expect.equal(MusicState.outcome({}, 1), "finish")
		for _, kind in { "top", "finish", "practice" } do
			Expect.truthy(SoundRegistry.get(MusicState.STING[kind]) ~= nil, kind)
		end
	end,

	["registry: every music cue exists, is a Music-group cue and is silent until uploaded"] = function()
		local loops = {}
		for state_, cue in MusicState.LOOP do
			loops[cue] = state_
		end
		for cue, state_ in loops do
			local entry = SoundRegistry.get(cue)
			Expect.truthy(entry ~= nil, state_ .. " cue " .. cue)
			Expect.equal((entry :: SoundRegistry.Cue).group, "Music", cue)
			Expect.truthy((entry :: SoundRegistry.Cue).loop, cue .. " loops")
			Expect.truthy((entry :: SoundRegistry.Cue).source ~= nil, cue .. " names its stem")
		end
		for _, sting in { "Sting_Ready", "Sting_TopKeepers", "Sting_Finish", "Sting_Practice" } do
			local entry = SoundRegistry.get(sting) :: SoundRegistry.Cue
			Expect.equal(entry.group, "Music", sting)
			Expect.falsy(entry.loop, sting)
		end
		-- The stems: Music group, the sixteen original pieces (an id is added per stem on upload).
		local count = 0
		for name, asset in SoundRegistry.ASSETS do
			if string.sub(name, 1, 3) == "SS_" then
				count += 1
				Expect.equal(asset.group, "Music", name)
			end
		end
		Expect.equal(count, 16)
		-- Keep Normal and Hot are separate stems of the same length (the brief).
		Expect.truthy(
			(SoundRegistry.get("Music_KeepNormal") :: SoundRegistry.Cue).source
				~= (SoundRegistry.get("Music_KeepHot") :: SoundRegistry.Cue).source
		)
	end,

	["every state resolves to a known cue or none"] = function()
		local seen: { [string]: boolean } = {}
		local cases: { { [string]: any } } = {
			{ role = "Router" },
			{ role = "Tutorial" },
			{ role = "Hub" },
			{ role = "Beginner" },
			{ role = "Hub", shopOpen = true },
			{ role = "Match", phase = "Loadout" },
			{ role = "Match", phase = "Live" },
			{ role = "Match", phase = "Live", timeLeft = 10 },
			{ role = "Match", phase = "Live", matchType = "Custom" },
			{ role = "Match", phase = "Live", matchType = "Ranked" },
			{ role = "Match", phase = "Waiting", matchType = "Ranked" },
			{ role = "Match", phase = "Podium" },
		}
		for _, case in cases do
			local want = MusicState.resolve(facts(case))
			seen[want.state] = true
			if want.cue then
				Expect.truthy(SoundRegistry.get(want.cue) ~= nil, want.state)
			end
		end
		for _, name in
			{
				"SILENT",
				"FIRST_KNOCK",
				"SOCIAL_HUB",
				"YARD",
				"SHOP",
				"MONSTER_SELECT",
				"KEEP_NORMAL",
				"KEEP_HOT",
				"CUSTOM_GAME",
				"RANKED_GAME",
				"RANKED_STAGING",
				"RESULTS",
			}
		do
			Expect.truthy(seen[name], name .. " is reachable")
		end
	end,

	["preload: at most the current loop plus one"] = function()
		Expect.equal(MusicState.PRELOAD_LIMIT, 2)
		Expect.equal(MusicState.nextLoop("KEEP_NORMAL"), "Music_KeepHot")
		Expect.equal(MusicState.nextLoop("SILENT"), nil)
	end,
}
