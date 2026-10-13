--!strict
-- Remote boundary rules: rate limiting and loadout-request validation.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local LoadoutRequest = require(Shared.Match.LoadoutRequest)
local RateLimiter = require(Shared.Util.RateLimiter)

local NONE = { attacks = {}, skins = {} }
local GOOD = { monster = "ghost", attack = "phase_glide", skin = "ghost_default" }

return {
	["a bucket allows a burst, then refills over time"] = function()
		local limiter = RateLimiter.new(3, 1)
		Expect.truthy(RateLimiter.allow(limiter, 1, 0))
		Expect.truthy(RateLimiter.allow(limiter, 1, 0))
		Expect.truthy(RateLimiter.allow(limiter, 1, 0))
		Expect.falsy(RateLimiter.allow(limiter, 1, 0.1), "burst spent")
		Expect.truthy(RateLimiter.allow(limiter, 2, 0.1), "other keys are independent")
		Expect.truthy(RateLimiter.allow(limiter, 1, 1.2), "one token back after a second")
		Expect.falsy(RateLimiter.allow(limiter, 1, 1.3))
	end,

	["a valid loadout is accepted before the lock"] = function()
		local loadout, rejection = LoadoutRequest.validate(GOOD, "Loadout", false, NONE)
		Expect.equal(rejection, nil)
		Expect.deepEqual(loadout, GOOD)
	end,

	["malformed payloads are rejected before any lookup"] = function()
		for _, payload in
			{ nil, 42, "ghost", { monster = "ghost" }, { monster = 1, attack = 2, skin = 3 } }
		do
			local _, rejection = LoadoutRequest.validate(payload, "Loadout", false, NONE)
			Expect.equal(rejection, "malformed")
		end
	end,

	["after the lock only a joining player may still choose"] = function()
		local _, locked = LoadoutRequest.validate(GOOD, "Live", false, NONE)
		Expect.equal(locked, "locked")
		local _, joining = LoadoutRequest.validate(GOOD, "Live", true, NONE)
		Expect.equal(joining, nil)
	end,

	["clients cannot equip attacks or skins they do not own, or another monster's"] = function()
		local _, foreign = LoadoutRequest.validate(
			{ monster = "ghost", attack = "pounce", skin = "ghost_default" },
			"Loadout",
			false,
			NONE
		)
		Expect.equal(foreign, "attackNotForMonster")
		local _, teaser = LoadoutRequest.validate(
			{ monster = "coming_soon_5", attack = "pounce", skin = "werewolf_default" },
			"Loadout",
			false,
			NONE
		)
		Expect.equal(teaser, "monsterUnavailable")
	end,
}
