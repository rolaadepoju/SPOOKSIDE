--!strict
-- The first playable slice's server path (docs/reconciliation/NEXT_PLAYABLE_SLICE.md §6): Hub PLAY
-- on production defaults reserves a Crooked Suburb Casual match; loadout and settings save outside
-- a match with full validation; a closed Casual match sends Play Again back through the Hub with
-- the auto-join hint; nothing here lets a client pick a map, a level, a target or a reward.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local ControlSettings = require(Shared.Input.ControlSettings)
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchAdmission = require(Platform.MatchAdmission)

local PRODUCTION = LiveConfig.default() -- no dev maps: what the dev universe's live servers run

local function hubWithMatch()
	local clock = Fakes.clock()
	local stores = Fakes.stores(clock)
	local hub = Fakes.platform({ clock = clock, stores = stores, live = PRODUCTION })
	return hub, clock, stores
end

return {
	["Hub PLAY on production defaults reserves a Crooked Suburb Casual match and travels there"] = function()
		local hub = hubWithMatch()
		hub.join(1)
		local result = hub.request(1, "casual.join", {})
		Expect.truthy(result.ok, tostring(result.code))
		Expect.equal(result.data.inProgress, false)
		local call = hub.ctx.teleport.calls[1]
		Expect.equal(call.target.placeId, 103, "the Match place")
		Expect.truthy(call.target.accessCode, "a reserved server")
		Expect.equal(call.data.purpose, "casual")
		Expect.deepEqual(call.userIds, { 1 })
		local staging = hub.ctx.push.last(1, "staging")
		Expect.equal(staging and staging.stage, "teleporting")
		Expect.equal(staging and staging.mapId, "crooked_suburb")
	end,

	["Hub PLAY is never a Match/Beginner/Router intent and takes no map or level from the client"] = function()
		for _, role in { "Match", "Beginner", "Router" } do
			local place = Fakes.platform({ role = role, live = PRODUCTION })
			place.join(1)
			Expect.equal(place.request(1, "casual.join", {}).code, "NOT_AVAILABLE_HERE", role)
		end
		local hub = hubWithMatch()
		hub.join(1)
		Expect.equal(
			hub.request(1, "casual.join", { mapId = "dev_greybox_yard" }).code,
			"REQUEST_INVALID",
			"a client never names the map"
		)
	end,

	["loadout.save validates monster, attack and ownership, then saves the preference"] = function()
		local hub = hubWithMatch()
		local profile = hub.join(1)
		local saved = hub.request(
			1,
			"loadout.save",
			{ monster = "witch", attack = "hex_gust", skin = "witch_default" }
		)
		Expect.truthy(saved.ok, tostring(saved.code))
		Expect.equal(profile.Loadout.Monster, "witch")
		Expect.equal(profile.Loadout.Attack, "hex_gust")
		local function refused(payload: any): string?
			return hub.request(1, "loadout.save", payload).code
		end
		Expect.equal(
			refused({ monster = "dragon", attack = "hex_gust", skin = "witch_default" }),
			"REQUEST_INVALID",
			"unknown monster"
		)
		Expect.equal(
			refused({ monster = "witch", attack = "pounce", skin = "witch_default" }),
			"REQUEST_INVALID",
			"another monster's attack"
		)
		Expect.equal(refused({ monster = "witch" }), "REQUEST_INVALID", "missing fields")
		Expect.equal(profile.Loadout.Monster, "witch", "a refused request never changes the save")
		-- Not in a match place: the match locks loadouts itself.
		local match = Fakes.platform({ role = "Match", live = PRODUCTION })
		match.join(2)
		Expect.equal(
			match.request(
				2,
				"loadout.save",
				{ monster = "witch", attack = "hex_gust", skin = "witch_default" }
			).code,
			"NOT_AVAILABLE_HERE"
		)
	end,

	["settings.update clamps, keeps stored keys it does not know and refuses oversized payloads"] = function()
		local hub = hubWithMatch()
		local profile = hub.join(1, function(p)
			p.Settings = { Controls = { Jump = "Space" }, MusicVolume = 0.3 } :: any
		end)
		local result = hub.request(
			1,
			"settings.update",
			{ settings = { MasterVolume = 7, ReducedMotion = true, Coins = 999 } }
		)
		Expect.truthy(result.ok, tostring(result.code))
		local settings = profile.Settings :: any
		Expect.equal(settings.MasterVolume, 1, "clamped")
		Expect.equal(settings.ReducedMotion, true)
		Expect.equal(settings.MusicVolume, 0.3, "untouched keys keep their stored value")
		Expect.deepEqual(settings.Controls, { Jump = "Space" }, "unknown stored keys are kept")
		Expect.equal(settings.Coins, nil, "unknown incoming keys are dropped")
		local big = {}
		for i = 1, 40 do
			big["Key" .. i] = 1
		end
		Expect.equal(hub.request(1, "settings.update", { settings = big }).code, "REQUEST_INVALID")
		Expect.equal(ControlSettings.defaults().AmbienceVolume, 0.8)
	end,

	["Play Again: only after a Casual match closed, back through the Hub with the auto-join hint"] = function()
		local hub, clock, stores = hubWithMatch()
		hub.join(1)
		hub.request(1, "casual.join", {})
		local match = Fakes.platform({
			clock = clock,
			stores = stores,
			role = "Match",
			jobId = "match-1",
			live = PRODUCTION,
		})
		local state =
			MatchAdmission.identify(match.ctx, "psid-1", PRODUCTION) :: MatchAdmission.State
		Expect.truthy(state, "the reserved server finds its directory entry")
		Expect.equal(state.entry.mapId, "crooked_suburb")
		match.server.match = state
		match.join(1)
		MatchAdmission.arrive(match.ctx, state, 1, PRODUCTION)
		state.phase = "Live"
		Expect.equal(match.request(1, "casual.playAgain", {}).code, "NOT_AVAILABLE_HERE")
		state.phase = "Closed"
		local again = match.request(1, "casual.playAgain", {})
		Expect.truthy(again.ok, tostring(again.code))
		local call = match.ctx.teleport.calls[#match.ctx.teleport.calls]
		Expect.equal(call.target.placeId, 102, "the Hub")
		Expect.equal(call.data.purpose, "results")
		Expect.equal(call.data.autoJoin, true)
		-- Back to the Hub without Play Again carries no hint.
		match.join(2)
		MatchAdmission.arrive(match.ctx, state, 2, PRODUCTION)
		local back = match.request(2, "hub.return", {})
		Expect.truthy(back.ok, tostring(back.code))
		local plain = match.ctx.teleport.calls[#match.ctx.teleport.calls]
		Expect.equal(plain.data.autoJoin, nil)
		-- Never from the Hub itself.
		Expect.equal(hub.request(1, "casual.playAgain", {}).code, "NOT_AVAILABLE_HERE")
	end,
}
