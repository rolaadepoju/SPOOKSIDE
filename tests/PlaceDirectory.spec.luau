--!strict
-- PlaceConfig validation and readiness (Platform/PlaceDirectory), and the rule that destinations
-- only ever come from server config.
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local PlaceConfig = require(Server.Platform.Roblox.PlaceConfig)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)

return {
	["the committed PlaceConfig has every slot and no real ids"] = function()
		local validation = PlaceDirectory.validate(PlaceConfig)
		Expect.truthy(validation.ok)
		Expect.deepEqual(validation.unset, { "Router", "Beginner", "Hub", "Match" })
		for _, role in PlaceDirectory.ROLES do
			Expect.equal(PlaceConfig[role], 0, role .. " stays 0 until set by hand")
		end
		local diagnosis = PlaceDirectory.diagnose(PlaceConfig, 0)
		Expect.equal(diagnosis.role, nil, "Studio / unpublished: inert")
		for flow, ready in diagnosis.flows do
			Expect.falsy(ready, flow)
		end
	end,

	["a full table maps each role and reports every flow ready"] = function()
		local config = { Router = 11, Beginner = 12, Hub = 13, Match = 14 }
		local directory = PlaceDirectory.new(config)
		Expect.equal(directory.placeFor("Hub"), 13)
		Expect.equal(directory.roleOf(14), "Match")
		Expect.equal(directory.roleOf(99), nil)
		local diagnosis = PlaceDirectory.diagnose(config, 13)
		Expect.equal(diagnosis.role, "Hub")
		for flow, ready in diagnosis.flows do
			Expect.truthy(ready, flow)
		end
		Expect.truthy(string.find(diagnosis.summary, "blocked: none", 1, true))
	end,

	["a partial table is valid; flows needing a missing place stay blocked"] = function()
		local config = { Router = 0, Beginner = 0, Hub = 13, Match = 0 }
		local diagnosis = PlaceDirectory.diagnose(config, 13)
		Expect.equal(diagnosis.role, "Hub")
		Expect.deepEqual(diagnosis.problems, {})
		Expect.falsy(diagnosis.flows.casual, "Current Game needs the Match place")
		Expect.falsy(diagnosis.flows.ranked)
		Expect.falsy(diagnosis.flows.arrival)
		Expect.equal(PlaceDirectory.new(config).placeFor("Match"), nil)
	end,

	["ambiguous or malformed tables are refused whole: the platform stays inert"] = function()
		for _, config in
			{
				{ Router = 11, Beginner = 11, Hub = 13, Match = 14 }, -- shared id
				{ Router = 11, Beginner = 12, Hub = 13.5, Match = 14 },
				{ Router = -1, Beginner = 12, Hub = 13, Match = 14 },
				{ Router = 11, Beginner = 12, Hub = 13, Match = 14, Lobby = 15 },
				{ Router = "11", Beginner = 12, Hub = 13, Match = 14 },
			} :: { any }
		do
			local directory, validation = PlaceDirectory.new(config)
			Expect.falsy(validation.ok)
			Expect.equal(directory.placeFor("Hub"), nil, "nothing is routable")
			Expect.equal(directory.roleOf(13), nil)
			local diagnosis = PlaceDirectory.diagnose(config, 13)
			Expect.equal(diagnosis.role, nil)
			Expect.truthy(string.find(diagnosis.summary, "refused", 1, true))
		end
	end,

	["client payloads cannot name a destination"] = function()
		local hub = Fakes.platform()
		hub.join(1)
		for _, field in { "placeId", "jobId", "accessCode", "matchId" } do
			local refused = hub.request(1, "casual.join", { [field] = "x" })
			Expect.equal(refused.code, "REQUEST_INVALID", field .. " is not part of any intent")
		end
		Expect.equal(#hub.ctx.teleport.calls, 0)
		Expect.truthy(hub.request(1, "casual.join", {}).ok)
		local call = hub.ctx.teleport.calls[1]
		Expect.equal(call.target.placeId, 103, "the configured Match place")
		Expect.equal(call.target.jobId, nil)
	end,
}
