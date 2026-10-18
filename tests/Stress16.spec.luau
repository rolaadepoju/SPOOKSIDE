--!strict
-- Deterministic 16-player Keep the Pumpkin stress over the pure pipeline: contested grabs, the Lit
-- Fuse, possession tracking, result building and settlement of every profile. Not a performance
-- measurement (that needs devices); it checks the rules and invariants hold at the 16-player
-- ceiling.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local GrabArbiter = require(Shared.Pumpkin.GrabArbiter)
local KeepThePumpkin = require(Shared.Modes.KeepThePumpkin)
local KeepThePumpkinResult = require(Shared.Match.KeepThePumpkinResult)
local LitFuse = require(Shared.Pumpkin.LitFuse)
local MatchSettlement = require(Shared.Profile.MatchSettlement)
local PossessionTracker = require(Shared.Pumpkin.PossessionTracker)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local PLAYERS = 16
local DT = 1 / 30
local MATCH = 240

local function simulate(matchType: string, seed: number)
	local rng = Random.new(seed)
	local fuse = LitFuse.new()
	local tracker = PossessionTracker.new()
	local holder = 0
	local grabs, bursts = 0, 0
	local t = 0
	while t < MATCH do
		t += DT
		if holder == 0 then
			-- A few players contest the loose pumpkin each tick.
			if rng:NextInteger(1, 4) == 1 then
				local candidates = {}
				for _ = 1, rng:NextInteger(1, 4) do
					table.insert(
						candidates,
						{ id = rng:NextInteger(1, PLAYERS - 1), distance = rng:NextNumber(0, 7) }
					)
				end
				local winner = GrabArbiter.pickWinner(
					candidates,
					math.floor(t * 60),
					KeepThePumpkin.GRAB_TIE_EPSILON
				)
				holder = winner
				grabs += 1
				LitFuse.setHolder(fuse, holder, t, KeepThePumpkin)
				PossessionTracker.gain(tracker, holder, t, KeepThePumpkin)
			end
		else
			PossessionTracker.tick(tracker, DT)
			if LitFuse.advance(fuse, DT, 1, KeepThePumpkin) then
				bursts += 1
				LitFuse.burst(fuse)
				PossessionTracker.release(tracker, t, "burst", nil, nil, KeepThePumpkin)
				holder = 0
			elseif rng:NextInteger(1, 90) == 1 then
				local attacker = rng:NextInteger(1, PLAYERS - 1)
				PossessionTracker.noteImpact(tracker, attacker, t)
				PossessionTracker.release(tracker, t, "forcedDrop", attacker, nil, KeepThePumpkin)
				LitFuse.setHolder(fuse, 0, t, KeepThePumpkin)
				holder = 0
			end
		end
	end
	-- Player 16 never touches the pumpkin (AFK).
	local roster = {}
	for actor = 1, PLAYERS do
		table.insert(roster, {
			userId = 9000 + actor,
			actorId = actor,
			monster = if actor % 2 == 0 then "witch" else "skeleton",
			attack = if actor % 2 == 0 then "hex_gust" else "rattle_apart",
			joinedAt = 0,
		})
	end
	local result = KeepThePumpkinResult.build({
		matchId = "m-stress-" .. seed,
		matchType = matchType :: any,
		beginner = false,
		map = "crooked_suburb",
		seasonId = "S1",
		startedAt = 0,
		endedAt = MATCH,
		completion = "timer",
		roster = roster,
		tracker = tracker,
	})
	return result, tracker, grabs, bursts
end

return {
	["16-player casual: scores add up, placements are strict, everyone settles once"] = function()
		local result, tracker, grabs, bursts = simulate("Casual", 7)
		Expect.equal(#result.entries, PLAYERS)
		Expect.truthy(grabs > 20 and bursts > 0, string.format("grabs %d bursts %d", grabs, bursts))
		local scored, possession = 0, 0
		for _, stats in tracker.players do
			possession += stats.possession
		end
		for index, entry in result.entries do
			Expect.equal(entry.placement, index)
			scored += entry.score
		end
		Expect.near(scored, possession, 1.0, "scores equal total possession")
		Expect.truthy(possession <= MATCH + 1e-6)
		local afk = nil
		for _, entry in result.entries do
			if entry.userId == 9016 then
				afk = entry
			end
		end
		Expect.equal((afk :: any).participation, "passive")
		local coins = 0
		for _, entry in result.entries do
			local profile = ProfileSchema.default()
			MatchSettlement.settle(
				profile,
				result,
				entry.userId,
				{ level = 9, graduated = true },
				nil,
				1
			)
			local again = MatchSettlement.settle(
				profile,
				result,
				entry.userId,
				{ level = 9, graduated = true },
				nil,
				2
			)
			Expect.truthy(again.alreadySettled)
			coins += profile.Wallet.Coins
			if entry.userId == 9016 then
				Expect.equal(profile.Wallet.Coins, 0, "AFK earns nothing")
			end
		end
		Expect.truthy(coins > 0)
	end,

	["16-player ranked: the winner gains, the bottom loses, the AFK player cannot gain"] = function()
		local result = simulate("Ranked", 11)
		local deltas: { [number]: number } = {}
		local mmr: { [number]: number } = {}
		for _, entry in result.entries do
			mmr[entry.userId] = 1950 -- an even lobby
		end
		local sum = 0
		for _, entry in result.entries do
			local profile = ProfileSchema.default()
			profile.Ranked.MMR = 1950 -- Spookside Legend, placements done
			profile.Ranked.PlacementsPlayed = 5
			profile.Ranked.Rank = "Spookside Legend"
			local summary = MatchSettlement.settle(
				profile,
				result,
				entry.userId,
				{ level = 20, graduated = true },
				{ mmrByUser = mmr },
				1
			)
			deltas[entry.placement] = (summary.ranked :: any).delta
			sum += deltas[entry.placement]
			if entry.userId == 9016 then
				Expect.truthy((summary.ranked :: any).delta <= 0, "AFK cannot gain rating")
			end
		end
		Expect.equal(deltas[1], 16, "an even-lobby win is K/2")
		Expect.truthy(math.abs(sum) <= 16, "zero-sum up to rounding and the AFK guard")
		Expect.truthy(deltas[2] > 0 and deltas[3] > 0, "top three gain")
		Expect.truthy(deltas[16] < 0, "bottom loses")
	end,

	["the same seed gives the same match"] = function()
		local a = simulate("Casual", 3)
		local b = simulate("Casual", 3)
		for index, entry in a.entries do
			Expect.equal(b.entries[index].userId, entry.userId)
			Expect.equal(b.entries[index].score, entry.score)
		end
	end,
}
