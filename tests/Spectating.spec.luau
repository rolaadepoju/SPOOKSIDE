--!strict
-- Public-match spectating (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md "Spectating"): the
-- pure rules (Match/Spectating), the Match server's admission (Casual late joiners watch; Ranked
-- never does; spectators hold no slot and are invisible to the player count), and the client's
-- pure policy (camera mode, route, Watching view). Engine-driven follow/input is verified in Studio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local LiveConfig = require(Shared.Flags.LiveConfig)
local Spectating = require(Shared.Match.Spectating)
local CameraPolicy = require(Shared.UX.CameraPolicy)
local SpectatorView = require(Shared.UX.SpectatorView)
local UiRoute = require(Shared.UX.UiRoute)
local MatchAdmission = require(Platform.MatchAdmission)

local LIVE = LiveConfig.withEnvironment(LiveConfig.default(), Fakes.TEST_ENVIRONMENT)

-- A Hub reserves a Casual match for player 1; the Match server admits them as a player.
local function casualMatch(): (any, MatchAdmission.State)
	local clock = Fakes.clock()
	local stores = Fakes.stores(clock)
	local hub = Fakes.platform({ clock = clock, stores = stores, live = LIVE, jobId = "hub-1" })
	hub.join(1)
	Expect.truthy(hub.dedicatedCasual(1, {}).ok)
	local match = Fakes.platform({
		clock = clock,
		stores = stores,
		role = "Match",
		jobId = "match-1",
		live = LIVE,
	})
	local state = MatchAdmission.identify(match.ctx, "psid-1", LIVE) :: MatchAdmission.State
	match.server.match = state
	match.ctx.players.join(1)
	Expect.truthy(MatchAdmission.arrive(match.ctx, state, 1, LIVE).admit)
	return match, state
end

local function facts(overrides: { [string]: any }?): CameraPolicy.Facts
	local result: { [string]: any } = {
		actor = false,
		cinematic = false,
		route = "watch",
		modal = false,
		pointer = false,
		systemMenu = false,
		device = "keyboard",
		knocked = false,
		settling = false,
		spectating = true,
	}
	for key, value in overrides or {} do
		result[key] = value
	end
	return result :: any
end

return {
	["Spectating.mayWatch: Casual always, Custom only with the option, Ranked never, never closed or past 16"] = function()
		local function may(matchType: string, phase: string, enabled: boolean?, present: number)
			return (
				Spectating.mayWatch({
					matchType = matchType,
					phase = phase,
					spectatorsEnabled = enabled,
					present = present,
				})
			)
		end
		Expect.truthy(may("Casual", "Live", nil, 10))
		Expect.truthy(may("Casual", "Locked", nil, 15))
		Expect.falsy(may("Casual", "Live", nil, 16), "the 16 ceiling")
		Expect.falsy(may("Casual", "Closed", nil, 4))
		Expect.falsy(may("Ranked", "Live", true, 4))
		Expect.falsy(may("Custom", "Live", nil, 4))
		Expect.falsy(may("Custom", "Live", false, 4))
		Expect.truthy(may("Custom", "Live", true, 4))
		local _, why = Spectating.mayWatch({ matchType = "Ranked", phase = "Live", present = 1 })
		Expect.equal(why, "ranked")
	end,

	["Spectating.targets and cycle: stable order, wrap both ways, never yourself, recover from a gone target"] = function()
		local targets = Spectating.targets({
			{ userId = 30, live = true },
			{ userId = 10, live = true },
			{ userId = 20, live = false },
			{ userId = 99, live = true }, -- the spectator themself
		}, 99)
		Expect.deepEqual(targets, { 10, 30 })
		Expect.equal(Spectating.cycle(targets, 10, 1), 30)
		Expect.equal(Spectating.cycle(targets, 30, 1), 10, "wraps forward")
		Expect.equal(Spectating.cycle(targets, 10, -1), 30, "wraps back")
		Expect.equal(Spectating.cycle(targets, nil, 1), 10, "first target to start")
		Expect.equal(Spectating.cycle(targets, 77, -1), 10, "a target that left is replaced")
		Expect.equal(Spectating.cycle(targets, 30, 0), 30, "no step keeps the target")
		Expect.equal(Spectating.cycle({}, 30, 1), nil, "nobody to watch")
	end,

	["a Casual joiner after the roster locked watches: no slot, no count, no reconnect session"] = function()
		local match, state = casualMatch()
		state.phase = "Locked"
		match.ctx.players.join(2)
		local admission = MatchAdmission.arrive(match.ctx, state, 2, LIVE)
		Expect.truthy(admission.admit)
		Expect.truthy(admission.spectator)
		Expect.falsy(admission.reconnect)
		Expect.truthy(state.present[2])
		Expect.truthy(state.spectating[2])
		Expect.equal(MatchAdmission.count(state), 1, "players only: the spectator is not counted")
		Expect.equal(state.sessions.sessions[2], nil, "no slot to hold or reclaim")
		MatchAdmission.leave(match.ctx, state, 2, LIVE)
		Expect.equal(state.present[2], nil)
		Expect.equal(state.spectating[2], nil)
		Expect.equal(state.sessions.sessions[2], nil, "leaving leaves nothing behind")
	end,

	["a joiner who could play is never made a spectator"] = function()
		local match, state = casualMatch()
		match.ctx.players.join(2)
		local admission = MatchAdmission.arrive(match.ctx, state, 2, LIVE)
		Expect.truthy(admission.admit)
		Expect.falsy(admission.spectator)
		Expect.equal(MatchAdmission.count(state), 2)
	end,

	["public spectators stop at 16 present and are refused once the match is Closed"] = function()
		local match, state = casualMatch()
		state.phase = "Live"
		state.liveEndsAt = match.ctx.clock.now() + 10000
		for id = 100, 114 do -- 15 more present: 16 in all
			state.present[id] = true
		end
		match.ctx.players.join(2)
		local full = MatchAdmission.arrive(match.ctx, state, 2, LIVE)
		Expect.falsy(full.admit)
		Expect.equal(full.reason, "notJoinable")
		state.present[114] = nil
		state.phase = "Closed"
		local closed = MatchAdmission.arrive(match.ctx, state, 2, LIVE)
		Expect.falsy(closed.admit)
	end,

	["a Casual match too late to earn still sends the joiner home, as before"] = function()
		local match, state = casualMatch()
		state.phase = "Live"
		state.liveEndsAt = match.ctx.clock.now() + 1
		match.ctx.players.join(2)
		local late = MatchAdmission.arrive(match.ctx, state, 2, LIVE)
		Expect.falsy(late.admit)
		Expect.equal(late.reason, "joinCutoff")
	end,

	["CameraPolicy: a spectator follows with a free cursor; a player or cinematic is unchanged"] = function()
		local decision = CameraPolicy.decide(facts())
		Expect.equal(decision.mode, "spectate")
		Expect.falsy(decision.mouseLock)
		Expect.truthy(decision.look)
		Expect.falsy(decision.faceCamera)
		Expect.falsy(CameraPolicy.decide(facts({ modal = true })).look, "a menu freezes the look")
		Expect.equal(CameraPolicy.decide(facts({ cinematic = true })).mode, "cinematic")
		Expect.equal(CameraPolicy.decide(facts({ spectating = false })).mode, "standard")
		Expect.equal(
			CameraPolicy.decide(facts({ spectating = false, actor = true })).mode,
			"shoulder"
		)
		Expect.equal(
			CameraPolicy.decide(facts({ actor = true })).mode,
			"shoulder",
			"a body in the simulation always plays"
		)
		local previous = CameraPolicy.decide(facts({ spectating = false }))
		Expect.truthy(CameraPolicy.reseeds(previous, decision), "the rig starts behind the target")
		Expect.falsy(CameraPolicy.reseeds(decision, decision))
	end,

	["UiRoute: a spectator sees only the Watching bar, cinematics stay"] = function()
		for _, phase in
			{ "Waiting", "Loadout", "Live", "Ending", "Podium", "Scoreboard", "Rewards", "Closed" }
		do
			local route = UiRoute.route({
				role = "Match",
				phase = phase,
				quickLoadout = false,
				spectating = true,
			})
			Expect.equal(route.match, "watch", phase)
		end
		local intro = UiRoute.route({
			role = "Match",
			phase = "Intro",
			quickLoadout = false,
			spectating = true,
		})
		Expect.equal(intro.match, "cinematic")
		local player = UiRoute.route({
			role = "Match",
			phase = "Live",
			quickLoadout = false,
			spectating = false,
		})
		Expect.equal(player.match, "hud")
		-- A Hub watcher (Shared/Match/HubSpectating) gets the same bar, but only while social.
		local hub = UiRoute.route({ role = "Hub", casual = "social", spectating = true })
		Expect.equal(hub.match, "watch")
		local enrolled = UiRoute.route({ role = "Hub", casual = "loadout", spectating = true })
		Expect.equal(enrolled.match, "none", "an enrolled Hub player never shows a spectator view")
	end,

	["SpectatorView: buttons for touch and mouse, keys on a keyboard, shoulders on a gamepad"] = function()
		local touch = SpectatorView.build("Ada", 3, "touch")
		Expect.truthy(touch.showButtons)
		Expect.equal(touch.hint, nil, "touch players get buttons, never key names")
		Expect.equal(SpectatorView.build("Ada", 3, "keyboard").hint, "Q  E")
		local pad = SpectatorView.build("Ada", 3, "gamepad")
		Expect.equal(pad.hint, "LB  RB")
		Expect.falsy(pad.showButtons)
		local alone = SpectatorView.build("Ada", 1, "touch")
		Expect.falsy(alone.canCycle)
		Expect.falsy(alone.showButtons)
		Expect.equal(
			SpectatorView.build(nil, 0, "keyboard").subtitle,
			"Waiting for someone to follow"
		)
	end,
}
