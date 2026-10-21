--!strict
-- query.hub, query.beginner, graduation.complete, beginner.next: the Hub and Beginner place
-- state/action layer the Figma screens consume. Every answer is built from server state; the
-- client only ever asks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local PlayerRouting = require(Shared.Routing.PlayerRouting)
local HubPointer = require(Shared.Onboarding.HubPointer)
local WhatsNew = require(Shared.Onboarding.WhatsNew)
local TutorialFlow = require(Shared.Tutorial.TutorialFlow)
local BadgeAwarder = require(script.Parent.Parent.BadgeAwarder)
local BeginnerRuntime = require(script.Parent.Parent.BeginnerRuntime)
local HubState = require(script.Parent.Parent.HubState)
local PlatformServer = require(script.Parent.Parent.PlatformServer)

type Server = PlatformServer.Server

local HubHandlers = {}

local NEXT_CODES: { [string]: string } = {
	matchRunning = "MATCH_IN_PROGRESS",
	placeNotConfigured = "SERVICE_UNAVAILABLE",
	notLeader = "PARTY_NOT_LEADER",
	notBeginner = "NOT_AVAILABLE_HERE",
	profileNotReady = "PROFILE_NOT_READY",
	teleportFailed = "TELEPORT_FAILED",
}

function HubHandlers.routes(): { [string]: any }
	return {
		["query.hub"] = {
			bucket = "query",
			-- THE YARD runs the same shell (its Yard variant) over the same view.
			roles = { "Hub", "Beginner" },
			handler = function(server: Server, userId: number)
				local state = HubState.build(server, userId)
				if not state then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				return ErrorCodes.ok(state)
			end,
		},
		["query.beginner"] = {
			bucket = "query",
			roles = { "Beginner" },
			handler = function(server: Server, userId: number)
				local profile, readOnly = server.ctx.profiles.get(userId)
				if not profile then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				return ErrorCodes.ok(BeginnerRuntime.view(server, profile, readOnly))
			end,
		},
		-- The client finished (or dismissed) the graduation sequence on the Hub. Idempotent: a
		-- second call answers GRADUATION_NOT_PENDING. Never available below Level 5.
		["graduation.complete"] = {
			bucket = "reward",
			roles = { "Hub" },
			handler = function(server: Server, userId: number)
				local ctx = server.ctx
				local done = false
				local ok = ctx.profiles.update(userId, function(profile)
					done = PlayerRouting.completeGraduation(profile, ctx.clock.now())
					return nil
				end)
				if not ok then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				if not done then
					return ErrorCodes.fail("GRADUATION_NOT_PENDING")
				end
				local profile = ctx.profiles.get(userId)
				ctx.analytics.emit("beginner_graduated", {
					userId = userId,
					level = if profile then profile.Progression.Level else 0,
					matches = if profile then profile.Beginner.MatchesPlayed else 0,
				})
				BadgeAwarder.notify(server.badges, userId, nil) -- Yard Graduate (and any catch-up)
				return ErrorCodes.ok({ graduated = true })
			end,
		},
		-- The Hub first-visit pointer was finished or skipped. Server-decided: it records the
		-- current revision only for a graduated, writable profile that has not seen it, so a
		-- stray or repeated call changes nothing (NOT_AVAILABLE_HERE, which the client ignores).
		["hub.pointerSeen"] = {
			bucket = "reward",
			roles = { "Hub" },
			handler = function(server: Server, userId: number)
				local ctx = server.ctx
				local profile, readOnly = ctx.profiles.get(userId)
				if not profile then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				if
					not HubPointer.eligible(
						HubPointer.factsFromProfile(profile, server.role, readOnly)
					)
				then
					return ErrorCodes.fail("NOT_AVAILABLE_HERE")
				end
				local ok = ctx.profiles.update(userId, function(live)
					HubPointer.markSeen(live)
					return nil
				end)
				if not ok then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				return ErrorCodes.ok({ seen = true })
			end,
		},
		-- What's New was dismissed. Records the current announcement once for a writable profile
		-- on the Hub or the Yard; an old or unknown id, or a second call, changes nothing.
		["hub.whatsNewSeen"] = {
			bucket = "reward",
			roles = { "Hub", "Beginner" },
			handler = function(server: Server, userId: number, payload: any)
				local ctx = server.ctx
				local profile, readOnly = ctx.profiles.get(userId)
				if not profile then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				if readOnly or payload.id ~= WhatsNew.CURRENT_ID then
					return ErrorCodes.fail("NOT_AVAILABLE_HERE")
				end
				if WhatsNew.seen(profile, payload.id) then
					return ErrorCodes.ok({ seen = true })
				end
				local now = ctx.clock.now()
				local ok = ctx.profiles.update(userId, function(live)
					WhatsNew.markSeen(live, payload.id, now)
					return nil
				end)
				if not ok then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				return ErrorCodes.ok({ seen = true })
			end,
		},
		["tutorial.introSeen"] = {
			bucket = "reward",
			roles = { "Beginner" },
			handler = function(server: Server, userId: number)
				local completed = {}
				local ok = server.ctx.profiles.update(userId, function(profile)
					completed = TutorialFlow.record(profile, "IntroSeen")
					return nil
				end)
				if not ok then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				return ErrorCodes.ok({ completed = completed })
			end,
		},
		["tutorial.skip"] = {
			bucket = "reward",
			roles = { "Hub" },
			handler = function(server: Server, userId: number)
				local skipped = false
				local ok = server.ctx.profiles.update(userId, function(profile)
					skipped = TutorialFlow.skip(profile)
					return nil
				end)
				if not ok then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				if not skipped then
					return ErrorCodes.fail("NOT_AVAILABLE_HERE")
				end
				return ErrorCodes.ok({ completed = true })
			end,
		},
		["beginner.next"] = {
			bucket = "queue",
			roles = { "Beginner" },
			blockedInMaintenance = true,
			handler = function(server: Server, userId: number)
				local result = BeginnerRuntime.next(server, userId)
				if not result.ok then
					return ErrorCodes.fail(NEXT_CODES[result.reason or ""] or "INTERNAL")
				end
				return ErrorCodes.ok({ travellers = #result.travellers })
			end,
		},
	}
end

return table.freeze(HubHandlers)
