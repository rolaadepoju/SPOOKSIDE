--!strict
-- The Beginner place (levels 1-4) on the platform side. Engine-free; PlatformRuntime.tick calls
-- `tick` on Beginner servers and the handlers call `next`.
--
--   arrival      ArrivalRouter → PlayerRouting.admitToBeginner: level 5+ or graduated profiles are
--                re-routed to the Hub at once (also when they teleported here on their own).
--   match        THE YARD (docs/architecture/THE_YARD.md) is a social space: its rounds run on the
--                Hub's same-server host (`server.casualHost`, Casual/HubCasualHost) and only
--                players who press PLAY take part (official Casual rules, `beginner = true` on the
--                result). This module only OBSERVES: each player's own state with the host, the
--                server's phase (`server.localPhase`) without one. It never touches gameplay.
--   graduation   a player who reaches Level 5 during the match is never moved mid-match: they
--                finish results and rewards, stay "graduation pending" (derived from the
--                profile), and only once the match has closed (or none is running) are they sent
--                to the Hub with purpose "graduation", where the sequence plays and
--                `graduation.complete` sets the flag. With the Yard built (server.beginnerYard) the
--                hand-off waits for that player's own gate beat: they walk through the Graduation
--                Gate, or it times out (docs/architecture/THE_YARD.md §5).
--   next match   in the Yard it is PLAY again on the same server (casual.join). `beginner.next` (a
--                fresh Beginner server for the caller and their party) stays for parties and tools;
--                no screen sends it after a round, and nothing ever sends it by itself.
--   tutorial     progress lives in the profile (TutorialFlow), so any reconnect resumes it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local PartyRegistry = require(Shared.Parties.PartyRegistry)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local TutorialFlow = require(Shared.Tutorial.TutorialFlow)
local PartyTravel = require(script.Parent.PartyTravel)
local PlatformServer = require(script.Parent.PlatformServer)
local TeleportCoordinator = require(script.Parent.TeleportCoordinator)

type Server = PlatformServer.Server

local BeginnerRuntime = {}

-- Phases in which a match is running: nobody is moved, whatever their level.
local OUTSIDE_MATCH: { [string]: boolean } = { Waiting = true, Closed = true }

function BeginnerRuntime.matchRunning(server: Server): boolean
	local phase = server.localPhase
	return phase ~= nil and not OUTSIDE_MATCH[phase]
end

-- THE YARD as a social space (docs/architecture/THE_YARD.md §2): with the Yard's round host
-- running (`server.casualHost`), whether THIS player takes part in a round (anything but SOCIAL).
-- Nil without a host: the server's own match phase decides, as it always did.
function BeginnerRuntime.playerInRound(server: Server, userId: number): boolean?
	local host = server.casualHost
	if not host then
		return nil
	end
	local view = host.view(userId)
	local state = if typeof(view) == "table" then view.state else nil
	return state ~= nil and state ~= "social"
end

-- The routing phase PlayerRouting expects for one player: their own round pins them (with the
-- Yard's host), or a running match pins everyone (without); otherwise "Closed".
local function routingPhase(server: Server, userId: number): any
	local own = BeginnerRuntime.playerInRound(server, userId)
	if own ~= nil then
		return if own then "Live" else "Closed"
	end
	return if BeginnerRuntime.matchRunning(server) then server.localPhase else "Closed"
end

export type View = {
	status: PlayerRouting.GraduationStatus,
	level: number,
	graduationLevel: number,
	levelsToGo: number,
	tutorial: { complete: boolean, stage: string?, index: number, total: number, progress: number },
	matchRunning: boolean,
	-- What the Beginner HUD should offer next.
	next: "tutorial" | "play" | "graduate" | "wait",
}

function BeginnerRuntime.view(server: Server, profile: any, readOnly: boolean): View
	local facts = PlayerRouting.factsFromProfile(profile, readOnly)
	local status: PlayerRouting.GraduationStatus = PlayerRouting.graduationStatus(facts)
	local tutorial = TutorialFlow.status(profile)
	local running = BeginnerRuntime.matchRunning(server)
	local nextStep: "tutorial" | "play" | "graduate" | "wait"
	if status ~= "beginner" then
		nextStep = if running then "wait" else "graduate"
	elseif not tutorial.complete then
		nextStep = "tutorial"
	else
		nextStep = if running then "wait" else "play"
	end
	local view: View = {
		status = status,
		level = facts.level,
		graduationLevel = PlayerRouting.GRADUATION_LEVEL,
		levelsToGo = math.max(0, PlayerRouting.GRADUATION_LEVEL - facts.level),
		tutorial = {
			complete = tutorial.complete,
			stage = if tutorial.stage then tutorial.stage.id else nil,
			index = tutorial.index,
			total = tutorial.total,
			progress = tutorial.progress,
		},
		matchRunning = running,
		next = nextStep,
	}
	return view
end

-- Sends every player who no longer belongs here to the Hub, but only while no match runs.
-- Returns the user ids sent this tick.
function BeginnerRuntime.tick(server: Server): { number }
	local sent = {}
	if server.role ~= "Beginner" then
		return sent
	end
	local ctx = server.ctx
	local hub = ctx.places.placeFor("Hub")
	if not hub then
		return sent
	end
	for _, userId in ctx.players.list() do
		if TeleportCoordinator.isPending(server.coordinator, userId) then
			continue
		end
		local phase = routingPhase(server, userId)
		local profile, readOnly = ctx.profiles.get(userId)
		if not profile then
			continue
		end
		local facts = PlayerRouting.factsFromProfile(profile, readOnly)
		local route = PlayerRouting.duringBeginnerMatch(facts, phase)
		if route.destination ~= "Hub" then
			continue
		end
		-- The Yard's graduation beat first (Maps/Yard/YardGraduation): the gate opens for them and
		-- they walk through it, or it times out. Only graduates wait; nobody else is held.
		local yard = server.beginnerYard
		if route.runGraduation and yard and not yard.release(userId) then
			continue
		end
		local result = TeleportCoordinator.send(server.coordinator, {
			purpose = if route.runGraduation then "graduation" else "toHub",
			userIds = { userId },
			target = { placeId = hub },
		})
		if result.ok then
			table.insert(sent, userId)
			if route.runGraduation then
				ctx.push.send(userId, "graduation", { pending = true, leaving = true })
			end
		end
	end
	return sent
end

export type NextResult = { ok: boolean, reason: string?, travellers: { number } }

-- A fresh Beginner match for the caller (and their party's Beginner-level members). Refused while
-- a match runs here; level 5+ members are left out (the tick sends them to the Hub instead).
function BeginnerRuntime.next(server: Server, userId: number): NextResult
	local ctx = server.ctx
	if BeginnerRuntime.matchRunning(server) then
		return { ok = false, reason = "matchRunning", travellers = {} }
	end
	local placeId = ctx.places.placeFor("Beginner")
	if not placeId then
		return { ok = false, reason = "placeNotConfigured", travellers = {} }
	end
	if not ctx.profiles.get(userId) then
		-- Still loading (or unavailable): say so instead of "not a Beginner".
		return { ok = false, reason = "profileNotReady", travellers = {} }
	end
	local party = PartyRegistry.partyOf(server.parties, userId)
	if party and party.leaderUserId ~= userId then
		return { ok = false, reason = "notLeader", travellers = {} }
	end
	local candidates: { number } = if party then party.members else { userId }
	local travellers = {}
	for _, member in candidates do
		if TeleportCoordinator.isPending(server.coordinator, member) then
			continue
		end
		local profile, readOnly = ctx.profiles.get(member)
		if
			profile
			and PlayerRouting.graduationStatus(
					PlayerRouting.factsFromProfile(profile, readOnly)
				)
				== "beginner"
		then
			table.insert(travellers, member)
		end
	end
	if not table.find(travellers, userId) then
		return { ok = false, reason = "notBeginner", travellers = {} }
	end
	if party then
		PartyTravel.depart(ctx, party)
	end
	local sent = TeleportCoordinator.send(server.coordinator, {
		purpose = "toBeginner",
		userIds = travellers,
		target = { placeId = placeId },
		partyId = if party then party.partyId else nil,
	})
	if not sent.ok then
		return { ok = false, reason = "teleportFailed", travellers = {} }
	end
	return { ok = true, reason = nil, travellers = travellers }
end

return table.freeze(BeginnerRuntime)
