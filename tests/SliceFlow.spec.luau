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
local MatchMapRules = require(Shared.Matchmaking.MatchMapRules)
local MapCatalog = require(Shared.Catalog.MapCatalog)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local MatchAdmission = require(Platform.MatchAdmission)
local PlatformRuntime = require(Platform.PlatformRuntime)
local PlaceDirectory = require(Platform.PlaceDirectory)
local PlaceConfig = require(Platform.Roblox.PlaceConfig)

local DEV_UNIVERSE = 10770745836

-- Production rules: no environment, only live maps.
local PRODUCTION = LiveConfig.default()
-- What the private dev universe's servers run: the real PlaceConfig entry's match rules.
local PRIVATE_DEV = LiveConfig.withEnvironment(
	LiveConfig.default(),
	PlaceDirectory.matchEnvironment(PlaceDirectory.environmentFor(PlaceConfig, DEV_UNIVERSE))
)

local function hubWithMatch(live: any?)
	local clock = Fakes.clock()
	local stores = Fakes.stores(clock)
	local hub = Fakes.platform({ clock = clock, stores = stores, live = live or PRIVATE_DEV })
	return hub, clock, stores
end

return {
	["private dev: the Hub reserves a map, the Match server sees the same map and the same rule accepts it"] = function()
		local hub, clock, stores = hubWithMatch(PRIVATE_DEV)
		hub.join(1)
		Expect.truthy(hub.dedicatedCasual(1, {}).ok)
		local match = Fakes.platform({
			clock = clock,
			stores = stores,
			role = "Match",
			jobId = "match-1",
			live = PRIVATE_DEV,
		})
		local state =
			MatchAdmission.identify(match.ctx, "psid-1", PRIVATE_DEV) :: MatchAdmission.State
		Expect.truthy(state, "the reserved server finds its directory entry")
		local entry = state.entry
		Expect.equal(entry.mapId, "crooked_suburb", "the map the dev Match place builds")
		Expect.equal(entry.matchType, "Casual")
		Expect.equal(
			MatchMapRules.refusal(entry.mapId, entry.modeId, entry.matchType, PRIVATE_DEV),
			nil,
			"the Match server's check (MatchService.refusal) accepts what the Hub reserved"
		)
		Expect.equal(
			MatchMapRules.minPlayers(ModeCatalog.get(entry.modeId) :: any, "Casual", PRIVATE_DEV),
			1
		)
	end,

	["production: matches run only on live maps; dev maps are never offered"] = function()
		local hub = hubWithMatch(PRODUCTION)
		hub.join(1)
		Expect.truthy(hub.dedicatedCasual(1, {}).ok, "the live launch map is offered")
		Expect.equal(
			MatchMapRules.refusal("crooked_suburb", "keep_the_pumpkin", "Casual", PRODUCTION),
			nil
		)
		Expect.equal(
			MatchMapRules.refusal("dev_greybox_yard", "keep_the_pumpkin", "Casual", PRODUCTION),
			"notOffered"
		)
		local devCustoms = LiveConfig.resolve(nil, { ["custom.allowDevMaps"] = true }, nil)
		Expect.equal(
			MatchMapRules.refusal("greybox_arena", "keep_the_pumpkin", "Casual", devCustoms),
			"notOffered",
			"custom.allowDevMaps never opens Casual"
		)
		Expect.equal(
			MatchMapRules.refusal("greybox_arena", "keep_the_pumpkin", "Custom", devCustoms),
			nil
		)
		Expect.equal(
			MatchMapRules.refusal("crooked_suburb", "capture_the_pumpkin", "Casual", PRIVATE_DEV),
			"modeNotSupported",
			"the Crooked Suburb is Keep-only: it has no Capture markers"
		)
	end,

	["every map the Hub would create on is one the Match server accepts, in every environment"] = function()
		local configs = {
			PRODUCTION,
			PRIVATE_DEV,
			LiveConfig.withEnvironment(LiveConfig.default(), Fakes.TEST_ENVIRONMENT),
			LiveConfig.withEnvironment(
				LiveConfig.resolve({ map_crooked_suburb = false, map_last_train = false }, nil, nil),
				PlaceDirectory.matchEnvironment(
					PlaceDirectory.environmentFor(PlaceConfig, DEV_UNIVERSE)
				)
			),
		}
		for index, config in configs do
			for _, mapId in MatchMapRules.casualMaps("keep_the_pumpkin", config) do
				Expect.equal(
					MatchMapRules.refusal(mapId, "keep_the_pumpkin", "Casual", config),
					nil,
					tostring(index)
				)
				local declared = config.environment and config.environment.matchMaps
				if declared then
					Expect.truthy(declared[mapId], "only maps the Match place builds")
				else
					Expect.equal(
						(MapCatalog.get(mapId) :: any).status,
						"live",
						"production: live maps only"
					)
				end
			end
		end
		Expect.deepEqual(
			MatchMapRules.casualMaps("keep_the_pumpkin", configs[4]),
			{},
			"its flag still switches it off"
		)
	end,

	["the solo test override is private-dev only; production and other universes keep 2"] = function()
		local keep = ModeCatalog.get("keep_the_pumpkin") :: any
		Expect.equal(keep.minPlayers, 2, "the canonical minimum is unchanged")
		Expect.equal(MatchMapRules.minPlayers(keep, "Casual", PRIVATE_DEV), 1)
		Expect.equal(MatchMapRules.minPlayers(keep, "Ranked", PRIVATE_DEV), 2, "never Ranked")
		Expect.equal(MatchMapRules.minPlayers(keep, "Casual", PRODUCTION), 2)
		Expect.equal(
			PlaceDirectory.environmentFor(PlaceConfig, 123456),
			nil,
			"another universe has no rules"
		)
		local impostor = LiveConfig.withEnvironment(
			LiveConfig.default(),
			PlaceDirectory.matchEnvironment(
				{ name = "production", places = {}, devMinPlayers = 1 } :: any
			)
		)
		Expect.equal(
			MatchMapRules.minPlayers(keep, "Casual", impostor),
			2,
			"only the private-dev environment"
		)
	end,

	["Hub PLAY in the dev universe reserves the dev Match place and travels there"] = function()
		local hub = hubWithMatch()
		hub.join(1)
		local result = hub.dedicatedCasual(1, {})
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

	["PLAY is a Hub or Yard intent only, never Match/Router, and takes no map or level from the client"] = function()
		for _, role in { "Match", "Router" } do
			local place = Fakes.platform({ role = role, live = PRODUCTION })
			place.join(1)
			Expect.equal(place.request(1, "casual.join", {}).code, "NOT_AVAILABLE_HERE", role)
		end
		-- THE YARD (Beginner role): PLAY is allowed, on its own round host (refused with a code
		-- while that host is not running, never a silent nothing).
		local yard = Fakes.platform({ role = "Beginner", live = PRODUCTION })
		yard.join(1)
		Expect.equal(yard.request(1, "casual.join", {}).code, "QUEUE_MODE_UNAVAILABLE")
		local running = Fakes.platform({ role = "Beginner", live = PRODUCTION, yardHost = true })
		running.join(1)
		Expect.truthy(running.request(1, "casual.join", {}).ok)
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
		local hub, clock, stores = hubWithMatch(PRIVATE_DEV)
		hub.join(1)
		hub.dedicatedCasual(1, {})
		local match = Fakes.platform({
			clock = clock,
			stores = stores,
			role = "Match",
			jobId = "match-1",
			live = PRIVATE_DEV,
		})
		local state =
			MatchAdmission.identify(match.ctx, "psid-1", PRIVATE_DEV) :: MatchAdmission.State
		Expect.truthy(state, "the reserved server finds its directory entry")
		Expect.equal(state.entry.mapId, "crooked_suburb")
		match.server.match = state
		match.join(1)
		MatchAdmission.arrive(match.ctx, state, 1, PRIVATE_DEV)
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
		MatchAdmission.arrive(match.ctx, state, 2, PRIVATE_DEV)
		local back = match.request(2, "hub.return", {})
		Expect.truthy(back.ok, tostring(back.code))
		local plain = match.ctx.teleport.calls[#match.ctx.teleport.calls]
		Expect.equal(plain.data.autoJoin, nil)
		-- On a Hub, Play Next is same-server: it never starts a teleport.
		local before = #hub.ctx.teleport.calls
		Expect.truthy(hub.request(1, "casual.playAgain", {}).ok)
		Expect.equal(#hub.ctx.teleport.calls, before)
	end,

	["the whole loop: PLAY, admitted, closed, Play Again, the next Hub joins a new match"] = function()
		local clock = Fakes.clock()
		local stores = Fakes.stores(clock)
		local reservations = Fakes.reservations() -- one Roblox: private server ids never repeat
		local hub = Fakes.platform({
			clock = clock,
			stores = stores,
			reservations = reservations,
			live = PRIVATE_DEV,
			jobId = "hub-1",
		})
		hub.join(1)
		local played = hub.dedicatedCasual(1, {})
		Expect.truthy(played.ok, tostring(played.code))
		local out = hub.ctx.teleport.calls[#hub.ctx.teleport.calls]
		Expect.equal(out.target.placeId, 103, "the Match place")
		Expect.truthy(out.target.accessCode, "a reserved server")
		local firstMatch = out.data.matchId

		-- The reserved Match server finds itself, admits the player and lists the match.
		local match = Fakes.platform({
			clock = clock,
			stores = stores,
			role = "Match",
			jobId = "match-1",
			live = PRIVATE_DEV,
		})
		local state =
			MatchAdmission.identify(match.ctx, "psid-1", PRIVATE_DEV) :: MatchAdmission.State
		Expect.equal(state.entry.matchId, firstMatch)
		match.server.match = state
		match.join(1)
		Expect.truthy(MatchAdmission.arrive(match.ctx, state, 1, PRIVATE_DEV).admit)
		PlatformRuntime.tick(match.server)

		-- The match ends; Play Again sends the player to a Hub with the auto-join hint.
		state.phase = "Closed"
		PlatformRuntime.tick(match.server)
		local again = match.request(1, "casual.playAgain", {})
		Expect.truthy(again.ok, tostring(again.code))
		local home = match.ctx.teleport.calls[#match.ctx.teleport.calls]
		Expect.equal(home.target.placeId, 102, "a Hub")
		Expect.equal(home.data.autoJoin, true)

		-- Any Hub server honours the hint with an ordinary casual.join: a new match, never the closed one.
		local hub2 = Fakes.platform({
			clock = clock,
			stores = stores,
			reservations = reservations,
			live = PRIVATE_DEV,
			jobId = "hub-2",
			idPrefix = "hub2-", -- match ids are GUIDs in Roblox; the fakes count per server
		})
		hub2.join(1)
		local next = hub2.dedicatedCasual(1, {})
		Expect.truthy(next.ok, tostring(next.code))
		local onward = hub2.ctx.teleport.calls[#hub2.ctx.teleport.calls]
		Expect.equal(onward.target.placeId, 103)
		Expect.truthy(onward.data.matchId ~= firstMatch, "the closed match is never offered again")
		Expect.truthy(onward.target.accessCode ~= out.target.accessCode, "a fresh reserved server")
	end,
}
