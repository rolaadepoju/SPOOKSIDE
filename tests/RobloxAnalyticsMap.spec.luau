--!strict
-- Mapping of validated analytics events to Roblox AnalyticsService call descriptors.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local AnalyticsEvents = require(Shared.Analytics.AnalyticsEvents)
local RobloxAnalyticsMap = require(Shared.Analytics.RobloxAnalyticsMap)

-- A valid payload for an event, built from its contract.
local function sample(name: string): { [string]: any }
	local contract = AnalyticsEvents.EVENTS[name]
	local payload: { [string]: any } = {}
	local function fill(fields: { [string]: string })
		for field, kind in fields do
			payload[field] = if kind == "number" then 7 elseif kind == "boolean" then true else "x"
		end
	end
	fill(contract.fields)
	fill(contract.optional or {})
	payload.userId = if contract.fields.userId then 42 else nil
	if name == "economy_earned" then
		payload.source = "match"
	end
	return payload
end

return {
	["every declared event is mapped, special-cased or deliberately unmapped"] = function()
		for name in AnalyticsEvents.EVENTS do
			local handled = RobloxAnalyticsMap.isCustom(name)
				or RobloxAnalyticsMap.SPECIAL[name] ~= nil
				or RobloxAnalyticsMap.UNMAPPED[name] ~= nil
			Expect.truthy(handled, "unclassified event " .. name)
			if RobloxAnalyticsMap.UNMAPPED[name] then
				Expect.truthy(not RobloxAnalyticsMap.isCustom(name), name .. " is both")
				local descriptor = RobloxAnalyticsMap.map(name, sample(name))
				Expect.equal(descriptor, nil, name)
			else
				local descriptor = RobloxAnalyticsMap.map(name, sample(name))
				Expect.truthy(descriptor ~= nil, "no descriptor for " .. name)
			end
		end
		for _, name in RobloxAnalyticsMap.customEventNames() do
			Expect.truthy(AnalyticsEvents.EVENTS[name] ~= nil, "mapped unknown event " .. name)
		end
	end,

	["custom event names and fields stay inside the Roblox and project limits"] = function()
		local names = RobloxAnalyticsMap.customEventNames()
		Expect.truthy(#names + 3 <= RobloxAnalyticsMap.MAX_CUSTOM_EVENT_NAMES, "too many names")
		for name in AnalyticsEvents.EVENTS do
			local descriptor = RobloxAnalyticsMap.map(name, sample(name))
			if descriptor then
				Expect.truthy(
					#descriptor.fields <= RobloxAnalyticsMap.MAX_FIELDS_OWN,
					name .. " fields"
				)
				for _, value in descriptor.fields do
					Expect.truthy(
						#value <= RobloxAnalyticsMap.MAX_FIELD_LENGTH,
						name .. " field length"
					)
					Expect.truthy(not string.find(value, "[^%w_%-%.:]"), name .. " charset")
				end
				if descriptor.kind == "custom" then
					Expect.truthy(#descriptor.eventName <= RobloxAnalyticsMap.MAX_NAME_LENGTH, name)
				end
			end
		end
		Expect.truthy(#RobloxAnalyticsMap.transactionTypes() <= 20, "transaction types")
	end,

	["no field ever carries ids, match ids or free text"] = function()
		local payload = sample("match_joined")
		payload.matchId = "match-123-abc"
		payload.userId = 987654
		local descriptor = RobloxAnalyticsMap.map("match_joined", payload)
		assert(descriptor and descriptor.kind == "custom", "unexpected descriptor")
		for _, value in descriptor.fields do
			Expect.truthy(not string.find(value, "987654"), "user id leaked")
			Expect.truthy(not string.find(value, "match%-123"), "match id leaked")
		end
		Expect.equal(descriptor.userId, 987654)
		-- A hostile string is sanitised and capped.
		local hostile = sample("loadout_saved")
		hostile.monster = string.rep("A b!<>", 30)
		local mapped = RobloxAnalyticsMap.map("loadout_saved", hostile)
		assert(mapped, "unexpected descriptor")
		Expect.truthy(#mapped.fields[1] <= RobloxAnalyticsMap.MAX_FIELD_LENGTH)
		Expect.truthy(not string.find(mapped.fields[1], "[ !<>]"))
	end,

	["economy events map Coin sources and sinks with a bounded SKU"] = function()
		local earned = RobloxAnalyticsMap.map("economy_earned", {
			userId = 5,
			source = "dailyReward",
			xp = 0,
			coins = 120,
			economyVersion = "v1",
			balance = 900,
		})
		assert(earned and earned.kind == "economy", "unexpected descriptor")
		Expect.equal(earned.flow, "Source")
		Expect.equal(earned.currency, "Coins")
		Expect.equal(earned.amount, 120)
		Expect.equal(earned.endingBalance, 900)
		Expect.equal(earned.transactionType, "TimedReward")
		Expect.equal(earned.itemSku, "dailyReward")

		local match = RobloxAnalyticsMap.map(
			"economy_earned",
			{ userId = 5, source = "match", xp = 10, coins = 15, economyVersion = "v1" }
		)
		assert(match and match.kind == "economy", "unexpected descriptor")
		Expect.equal(match.transactionType, "Gameplay")
		Expect.equal(match.endingBalance, 0)

		local spent = RobloxAnalyticsMap.map(
			"store_purchase",
			{ userId = 5, kind = "monster", id = "vampire", coins = 500 }
		)
		assert(spent and spent.kind == "economy", "unexpected descriptor")
		Expect.equal(spent.flow, "Sink")
		Expect.equal(spent.transactionType, "Shop")
		Expect.equal(spent.itemSku, "monster:vampire")

		local attack = RobloxAnalyticsMap.map("economy_spent", {
			userId = 5,
			sink = "attackUnlock",
			coins = 200,
			itemId = "bat_swarm",
			economyVersion = "v1",
		})
		assert(attack and attack.kind == "economy", "unexpected descriptor")
		Expect.equal(attack.itemSku, "attackUnlock:bat_swarm")

		-- Nothing earned, nothing sent; an unknown source is not guessed at.
		local _, none = RobloxAnalyticsMap.map(
			"economy_earned",
			{ userId = 5, source = "match", xp = 10, coins = 0, economyVersion = "v1" }
		)
		Expect.equal(none, "no_coins")
		local _, unknown = RobloxAnalyticsMap.map(
			"economy_earned",
			{ userId = 5, source = "mystery", xp = 0, coins = 5, economyVersion = "v1" }
		)
		Expect.equal(unknown, "unknown_source")
	end,

	["First Knock stages are onboarding steps, in order"] = function()
		local last = 0
		for _, stage in
			{
				"ARRIVAL",
				"KNOCK",
				"DASH",
				"GRAB",
				"THROW_QUICK",
				"THROW_HEAVY",
				"LIT_FUSE",
				"MONSTER_CHOICE",
				"MONSTER_ATTACK",
				"FINAL_TEST",
				"REWARD",
				"GATE_OPEN",
				"COMPLETE",
			}
		do
			local descriptor = RobloxAnalyticsMap.map(
				"tutorial_step",
				{ userId = 3, step = "firstKnock:" .. stage }
			)
			assert(descriptor and descriptor.kind == "onboarding", "unexpected descriptor")
			Expect.equal(descriptor.step, last + 1, stage)
			Expect.equal(descriptor.stepName, stage)
			last = descriptor.step
		end
		local done = RobloxAnalyticsMap.map("tutorial_complete", { userId = 3, seconds = 300 })
		assert(done and done.kind == "onboarding", "unexpected descriptor")
		Expect.equal(done.step, last + 1)
		Expect.truthy(done.step <= RobloxAnalyticsMap.MAX_FUNNEL_STEPS)
		-- Legacy tutorial ids stay custom events.
		local legacy = RobloxAnalyticsMap.map("tutorial_step", { userId = 3, step = "grab" })
		assert(legacy and legacy.kind == "custom", "unexpected descriptor")
		Expect.equal(legacy.fields[1], "grab")
		-- An unknown First Knock stage is not invented.
		local _, reason =
			RobloxAnalyticsMap.map("tutorial_step", { userId = 3, step = "firstKnock:NOPE" })
		Expect.equal(reason, "unknown_stage")
	end,

	["events without a player are not delivered"] = function()
		local descriptor, reason = RobloxAnalyticsMap.map("match_started", sample("match_started"))
		Expect.equal(descriptor, nil)
		Expect.equal(reason, "unmapped")
		local noUser, why = RobloxAnalyticsMap.map("level_up", { fromLevel = 1, toLevel = 2 })
		Expect.equal(noUser, nil)
		Expect.equal(why, "no_player")
		local _, unknownName = RobloxAnalyticsMap.map("not_an_event", { userId = 1 })
		Expect.equal(unknownName, "unmapped")
	end,

	["custom values are finite whole numbers"] = function()
		local descriptor = RobloxAnalyticsMap.map(
			"queue_matched",
			{ userId = 9, queue = "casual", waitSeconds = 12.7 }
		)
		assert(descriptor and descriptor.kind == "custom", "unexpected descriptor")
		Expect.equal(descriptor.value, 12)
		local bad = RobloxAnalyticsMap.map(
			"queue_matched",
			{ userId = 9, queue = "casual", waitSeconds = 0 / 0 }
		)
		assert(bad and bad.kind == "custom", "unexpected descriptor")
		Expect.equal(bad.value, 0)
	end,
}
