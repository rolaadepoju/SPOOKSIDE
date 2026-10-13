--!strict
-- Randomized model check of the session protocol: ProfileService ("A") and a hand-driven second
-- server ("B") share one fake store while the clock jumps, servers stall and crash, sessions are
-- stolen and handed over, and store calls fail. Each owner only ever increments the coins it
-- loaded, so if a stale or replaced owner's write ever landed, the stored value would go DOWN.
-- Invariant checked after every step: stored coins never decrease. Deterministic seeds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)
local RecordStore = require(script.Parent.Fakes.RecordStore)

local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
local ProfileService = require(Server.Profile.ProfileService)
local ProfileSession = require(Server.Profile.ProfileSession)

local USER = 500
local STEPS = 250

local function run(seed: number): { [string]: number }
	ProfileService.resetForTests()
	local random = Random.new(seed)
	local clock = Fakes.clock(50_000)
	local store = RecordStore.new()
	local harness = RecordStore.environment(store, clock)
	harness.present[USER] = true
	ProfileService.configure(harness.env)

	local sessionCounter = 0
	local b: { id: string?, data: any } = { id = nil, data = nil }
	local stats = { aWrites = 0, bWrites = 0, steals = 0, lost = 0, failures = 0 }

	local function bAcquire(mayRequest: boolean)
		sessionCounter += 1
		local id = "B-" .. sessionCounter
		local me = { id = id, jobId = "job-B", placeId = 2 }
		local outcome
		pcall(store.update, ProfileSession.key(USER), function(old)
			local value, result =
				ProfileSession.acquire(old, me, clock.now(), RecordStore.policy(), mayRequest)
			outcome = result
			return value
		end)
		if outcome and outcome.kind == "acquired" then
			b.id = id
			b.data = outcome.data or ProfileSchema.default()
			if outcome.stolen then
				stats.steals += 1
			end
		end
	end

	local function bWrite(release: boolean)
		local id = b.id
		if not id then
			return
		end
		local outcome
		local ok = pcall(store.update, ProfileSession.key(USER), function(old)
			local value, result = ProfileSession.write(
				old,
				id,
				b.data,
				{},
				clock.now(),
				RecordStore.policy(),
				release
			)
			outcome = result
			return value
		end)
		if not ok or not outcome then
			return
		end
		if outcome.kind == "lost" then
			b.id = nil -- B finds out it was replaced
		elseif outcome.kind ~= "corrupt" then
			stats.bWrites += 1
			if outcome.kind ~= "saved" then
				b.id = nil -- released or handed over
			end
		end
	end

	-- B's own autosave runs while A waits (so a live B answers A's release request).
	harness.onWait = function()
		if b.id and random:NextInteger(1, 3) == 1 then
			bWrite(false)
		end
	end

	local highest = 0
	for _ = 1, STEPS do
		local roll = random:NextInteger(1, 14)
		if roll == 1 then
			ProfileService.load(USER)
		elseif roll == 2 then
			local profile = ProfileService.get(USER)
			if profile then
				profile.Wallet.Coins += 1
			end
		elseif roll == 3 then
			if ProfileService.save(USER) then
				stats.aWrites += 1
			end
		elseif roll == 4 then
			if ProfileService.commit(USER) then
				stats.aWrites += 1
			end
		elseif roll == 5 then
			ProfileService.release(USER)
		elseif roll == 6 then
			ProfileService.autosave()
		elseif roll == 7 then
			bAcquire(random:NextInteger(1, 2) == 1)
		elseif roll == 8 then
			if b.id then
				b.data.Wallet.Coins += 1
			end
		elseif roll == 9 then
			bWrite(random:NextInteger(1, 4) == 1)
		elseif roll == 10 then
			b.id = nil -- B crashes: its lease is never released
		elseif roll == 11 then
			clock.advance(random:NextInteger(0, 400)) -- includes long stalls past the lease
		elseif roll == 12 then
			store.failNext(random:NextInteger(1, 3))
			stats.failures += 1
		elseif roll == 13 then
			local state = ProfileService.status(USER)
			if state == "lost" then
				stats.lost += 1
				ProfileService.release(USER) -- the kicked player leaves
			end
		else
			clock.advance(random:NextInteger(1, 10))
		end
		store.failures = if roll == 12 then store.failures else 0
		local record = store.record(USER)
		local coins = if record and record.Data then record.Data.Wallet.Coins else 0
		Expect.truthy(
			coins >= highest,
			string.format("seed %d: stored coins went back from %d to %d", seed, highest, coins)
		)
		highest = coins
	end
	return stats
end

return {
	["no stale or replaced owner ever overwrites newer data (randomized)"] = function()
		local total = { aWrites = 0, bWrites = 0, steals = 0, lost = 0, failures = 0 }
		for seed = 1, 40 do
			local stats = run(seed)
			for key, value in stats do
				total[key] += value
			end
		end
		-- The model must actually exercise the dangerous paths, or the invariant proves nothing.
		Expect.truthy(total.aWrites > 50, "A wrote")
		Expect.truthy(total.bWrites > 50, "B wrote")
		Expect.truthy(total.steals > 5, "sessions were stolen")
		Expect.truthy(total.lost > 0, "A discovered it was replaced")
		Expect.truthy(total.failures > 20, "store failures were injected")
		ProfileService.resetForTests()
	end,
}
