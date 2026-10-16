--!strict
-- THE YARD as a same-server SOCIAL space (docs/architecture/THE_YARD.md §0, §2): the Hub's flow
-- (SOCIAL -> PLAY -> QUEUED -> LOADOUT -> READY -> PLAYING -> POSTMATCH -> SOCIAL) with the Yard's
-- Policy on top. Nobody is auto-enrolled, nothing starts or repeats for a player who did not press
-- PLAY, social players have no score, grab, target or rewards, a milestone round (Level 2/3/4)
-- leads back to the Yard only, and Level 5 routes to the Hub. ("Beginner" is the internal role
-- name; the player-facing name is THE YARD.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local Shared = ReplicatedStorage.Shared
local PostmatchView = require(Shared.UX.PostmatchView)
local UiRoute = require(Shared.UX.UiRoute)
local YardFlow = require(Shared.Maps.Yard.YardFlow)
local BeginnerRuntime = require(ServerScriptService.Server.Platform.BeginnerRuntime)
local HubCasualSession = require(ServerScriptService.Server.Platform.HubCasualSession)

local function round(phase: string, extra: { [string]: any }?): HubCasualSession.Round
	local value: any = {
		matchId = "yard-round-1",
		modeId = "keep_the_pumpkin",
		mapId = "crooked_suburb",
		phase = phase,
		endsAt = nil,
		liveLeft = nil,
		joinInProgress = true,
		joinCutoff = 99,
		participants = 0,
		capacity = 16,
		minPlayers = 1,
		ready = {},
		settled = false,
	}
	for key, override in extra or {} do
		value[key] = override
	end
	return value
end

local function kinds(moves: { HubCasualSession.Move }, userId: number): { string }
	local out = {}
	for _, move in moves do
		if move.userId == userId then
			table.insert(out, move.kind)
		end
	end
	return out
end

-- A Yard place with its round host; `held` lists the users whose round earned a moment.
local function yard(held: { [number]: boolean }?)
	local config: any = {
		postmatchSeconds = HubCasualSession.POSTMATCH_SECONDS,
		policy = {
			holdAfter = function(userId: number): boolean
				return held ~= nil and held[userId] == true
			end,
		},
	}
	return Fakes.platform({ role = "Beginner", yardHost = true, casualConfig = config })
end

local function level(profile: any, value: number, graduated: boolean?)
	profile.Progression.Level = value
	profile.Beginner.Graduated = graduated == true
end

return {
	["no auto-enrol: arriving players stay SOCIAL through every phase of every round"] = function()
		local place = yard()
		place.join(1)
		place.join(2)
		local host = place.server.casualHost
		for _, phase in { "Waiting", "Loadout", "Locked", "Live", "Ending", "Closed", "Waiting" } do
			host.round.phase = phase
			HubCasualSession.update(host.session, host.round, 0)
			Expect.equal(host.view(1).state, "social", phase)
			Expect.equal(host.view(2).state, "social", phase)
		end
		HubCasualSession.startRound(host.session, round("Waiting", { matchId = "yard-round-2" }))
		Expect.equal(host.view(1).state, "social", "a new round enrols only queued players")
		Expect.equal(#host.moves, 0, "no enrol, no move of any kind")
		local current = place.request(1, "query.hub").data.currentGame
		Expect.equal(current.state, "social")
	end,

	["PLAY is required: only the player's own casual.join enrols them"] = function()
		local place = yard()
		place.join(1)
		place.join(2)
		local host = place.server.casualHost
		local played = place.request(1, "casual.join", {})
		Expect.truthy(played.ok, tostring(played.code))
		Expect.equal(played.data.state, "queued")
		Expect.deepEqual(kinds(host.moves, 1), { "enroll" })
		Expect.deepEqual(kinds(host.moves, 2), {}, "the other player never pressed PLAY")
		Expect.equal(host.view(2).state, "social")
		-- The Yard's own server: no teleport, no reservation.
		Expect.equal(#place.ctx.teleport.calls, 0)
	end,

	["social isolation: only PLAYING and POSTMATCH bodies are actors (score, grab, target, rewards)"] = function()
		for _, state in { "social", "queued", "loadout", "ready" } do
			Expect.equal(HubCasualSession.bodyKind(state :: any), "social", state)
		end
		Expect.equal(HubCasualSession.bodyKind("playing"), "actor")
		Expect.equal(HubCasualSession.bodyKind("postmatch"), "actor")
		-- A player who never pressed PLAY stays a social body while another plays the whole round.
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		for _, phase in { "Locked", "Live", "Ending", "Closed" } do
			HubCasualSession.update(session, round(phase), 0)
		end
		Expect.equal(HubCasualSession.bodyKind(HubCasualSession.state(session, 1)), "actor")
		Expect.equal(HubCasualSession.bodyKind(HubCasualSession.state(session, 2)), "social")
		-- A social player sees no match HUD in the Yard, whatever the server's phase.
		for _, phase in { "Waiting", "Loadout", "Live", "Ending", "Podium", "Rewards", "Closed" } do
			local route = UiRoute.route({ role = "Beginner", casual = "social", phase = phase })
			Expect.equal(route.match, "none", phase)
			Expect.truthy(route.hubChrome, phase)
		end
		-- Social players cannot be handed a Locker change mid-round either way, but a round they
		-- are not in never blocks them.
		local place = yard()
		place.join(1)
		place.server.casualHost.round.phase = "Live"
		Expect.equal(
			place.request(
				1,
				"loadout.save",
				{ monster = "werewolf", attack = "pounce", skin = "werewolf_default" }
			).code ~= "MATCH_IN_PROGRESS",
			true,
			"a social player is not held back by someone else's round"
		)
	end,

	["postmatch returns to SOCIAL, never straight into another round"] = function()
		local session = HubCasualSession.new()
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		HubCasualSession.update(session, round("Ending"), 10)
		HubCasualSession.update(session, round("Closed"), 20)
		-- No choice in time: SOCIAL, not queued.
		local moves = HubCasualSession.update(session, round("Closed"), 20 + 45)
		Expect.deepEqual(kinds(moves, 1), { "toSocial" })
		Expect.equal(HubCasualSession.state(session, 1), "social")
		local entry = HubCasualSession.entry(session, 1) :: HubCasualSession.Entry
		Expect.falsy(entry.next, "no auto-requeue")
		Expect.truthy(
			HubCasualSession.canStartNextRound(session, round("Closed", { settled = true }))
		)
		-- The next round forms without them.
		local started =
			HubCasualSession.startRound(session, round("Waiting", { matchId = "yard-round-2" }))
		Expect.deepEqual(kinds(started, 1), {})
		Expect.equal(HubCasualSession.state(session, 1), "social")
	end,

	["a milestone round (Level 2, 3, 4) offers only BACK TO THE YARD"] = function()
		Expect.equal(YardFlow.milestone(1, 2), "door")
		Expect.equal(YardFlow.milestone(2, 3), "door")
		Expect.equal(YardFlow.milestone(3, 4), "lastDoor")
		Expect.equal(YardFlow.milestone(4, 5), "graduation")
		Expect.equal(YardFlow.milestone(2, 2), nil)
		for _, pair in { { 1, 2 }, { 2, 3 }, { 3, 4 } } do
			Expect.truthy(YardFlow.holdNext(pair[1], pair[2]), tostring(pair[2]))
		end
		local session = HubCasualSession.new({
			postmatchSeconds = 45,
			policy = {
				holdAfter = function(userId: number): boolean
					return userId == 1
				end,
			},
		})
		HubCasualSession.play(session, 1, round("Loadout"))
		HubCasualSession.play(session, 2, round("Loadout"))
		HubCasualSession.update(session, round("Live"), 0)
		HubCasualSession.update(session, round("Ending"), 10)
		local closed = round("Closed")
		HubCasualSession.update(session, closed, 20)
		local held = HubCasualSession.view(session, 1, closed)
		Expect.equal(held.primary, "RETURN_SOCIAL")
		Expect.equal(held.secondary, nil, "Play Next is not offered")
		local normal = HubCasualSession.view(session, 2, closed)
		Expect.equal(normal.primary, "PLAY_NEXT")
		Expect.equal(normal.secondary, "RETURN_SOCIAL")
		-- The Yard's results show the single button in Yard wording.
		local choice = PostmatchView.choice("Beginner", held :: any) :: PostmatchView.Choice
		Expect.equal(choice.primary, "RETURN_SOCIAL")
		Expect.equal(choice.primaryLabel, "BACK TO THE YARD")
		Expect.equal(choice.secondary, nil)
		-- Play Next from a held result is back in the Yard, not queued.
		local settled = round("Closed", { settled = true })
		local again = HubCasualSession.playNext(session, 1, settled)
		Expect.equal(again.state, "social")
		Expect.falsy((HubCasualSession.entry(session, 1) :: HubCasualSession.Entry).next)
		-- The other player may still queue the next round.
		Expect.equal(HubCasualSession.playNext(session, 2, settled).state, "queued")
	end,

	["Level 5 refuses PLAY (GRADUATION_IN_PROGRESS) and routes to the Hub"] = function()
		local place = yard()
		place.join(1, function(p)
			level(p, 5)
		end)
		local refused = place.request(1, "casual.join", {})
		Expect.falsy(refused.ok)
		Expect.equal(refused.code, "GRADUATION_IN_PROGRESS")
		Expect.equal(#place.server.casualHost.moves, 0, "never enrolled")
		Expect.equal(place.server.casualHost.view(1).state, "social")
		-- A social graduate is sent to the Hub (placeId 102) at once.
		Expect.deepEqual(BeginnerRuntime.tick(place.server), { 1 })
		Expect.equal(place.ctx.teleport.calls[1].target.placeId, 102)
		Expect.truthy(place.ctx.push.last(1, "graduation"))
		-- A learner is not touched, and their PLAY works.
		place.join(2, function(p)
			level(p, 3)
		end)
		Expect.truthy(place.request(2, "casual.join", {}).ok)
		Expect.deepEqual(BeginnerRuntime.tick(place.server), {})
	end,

	["Level 5 reached inside a round: not moved mid-round, routed to the Hub once SOCIAL"] = function()
		local place = yard()
		local profile = place.join(1, function(p)
			level(p, 3)
		end)
		Expect.truthy(place.request(1, "casual.join", {}).ok)
		level(profile, 5)
		Expect.deepEqual(BeginnerRuntime.tick(place.server), {}, "queued: still in a round")
		Expect.truthy(place.request(1, "hub.return", {}).ok)
		Expect.deepEqual(BeginnerRuntime.tick(place.server), { 1 })
		Expect.equal(place.ctx.teleport.calls[1].target.placeId, 102)
	end,

	["the Yard variant of query.hub carries the first-visit wake flag"] = function()
		local place = yard()
		place.join(1)
		local state = place.request(1, "query.hub").data
		Expect.truthy(state.yard.firstVisit)
		Expect.equal(state.yard.graduationLevel, 5)
	end,
}
