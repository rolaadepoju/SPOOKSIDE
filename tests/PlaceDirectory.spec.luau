--!strict
-- PlaceConfig validation and readiness (Platform/PlaceDirectory), and the rule that destinations
-- only ever come from server config.
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local PlaceConfig = require(Server.Platform.Roblox.PlaceConfig)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)

return {
	["the committed PlaceConfig: private dev and production, each fully set and strict"] = function()
		local universes = {}
		for gameId in PlaceConfig do
			table.insert(universes, gameId)
		end
		table.sort(universes)
		Expect.deepEqual(universes, { 10770745836, 10771775715 }, "private dev and production")
		local prod = PlaceDirectory.environmentFor(PlaceConfig, 10771775715) :: any
		Expect.equal(prod.name, "production")
		Expect.equal(prod.dataScope, nil, "production profiles use the default scope")
		Expect.equal(prod.matchMaps, nil, "production map rules: live catalog maps only")
		Expect.equal(prod.devMinPlayers, nil)
		Expect.equal(prod.devStore, nil)
		local prodValidation = PlaceDirectory.validate(prod.places)
		Expect.truthy(prodValidation.ok)
		Expect.deepEqual(prodValidation.unset, {})
		Expect.equal(prod.places.Router, 101237011794976, "the production start place routes")
		local devIds = {}
		for _, id in (PlaceDirectory.environmentFor(PlaceConfig, 10770745836) :: any).places do
			devIds[id] = true
		end
		for role, id in prod.places do
			Expect.falsy(devIds[id], "production never reuses a dev place id: " .. role)
		end
		local dev = PlaceDirectory.environmentFor(PlaceConfig, 10770745836) :: any
		Expect.equal(dev.name, "private-dev")
		Expect.equal(dev.dataScope, "dev", "dev profiles never share the default scope")
		local validation = PlaceDirectory.validate(dev.places)
		Expect.truthy(validation.ok)
		Expect.deepEqual(validation.unset, {})
		Expect.equal(dev.places.Router, 102083241386412, "the universe's start place routes")
		local diagnosis = PlaceDirectory.diagnose(dev.places, dev.places.Hub)
		Expect.equal(diagnosis.role, "Hub")
		for flow, ready in diagnosis.flows do
			Expect.truthy(ready, flow)
		end
	end,

	["roles come from the universe the server runs in: anything else is inert"] = function()
		for _, gameId in { 0, 123, 10769820302 } do -- Studio unpublished, unknown, the greybox test
			Expect.equal(PlaceDirectory.environmentFor(PlaceConfig, gameId), nil)
			local roles = PlaceDirectory.rolesFor(PlaceConfig, gameId)
			local validation = PlaceDirectory.validate(roles)
			Expect.truthy(validation.ok)
			Expect.deepEqual(validation.unset, { "Router", "Beginner", "Hub", "Match", "Tutorial" })
			-- A dev place id seen from another universe gets no role.
			Expect.equal(PlaceDirectory.diagnose(roles, 79897567833540).role, nil)
		end
		-- Malformed environments are refused whole.
		for _, broken in
			{
				{ [7] = { places = {} } },
				{ [7] = { name = "", places = {} } },
				{ [7] = { name = "x", dataScope = 5, places = {} } },
				{ [7] = { name = "x", dataScope = "", places = {} } },
				{ [7] = { name = "x" } },
			} :: { any }
		do
			Expect.equal(PlaceDirectory.environmentFor(broken, 7), nil)
		end
	end,

	["a full table maps each role and reports every flow ready"] = function()
		local config = { Router = 11, Beginner = 12, Hub = 13, Match = 14, Tutorial = 15 }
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
		Expect.truthy(hub.dedicatedCasual(1, {}).ok)
		local call = hub.ctx.teleport.calls[1]
		Expect.equal(call.target.placeId, 103, "the configured Match place")
		Expect.equal(call.target.jobId, nil)
	end,
}
