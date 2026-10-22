--!strict
-- The single entry for client platform requests (one RemoteFunction, `PlatformRequest`). Every
-- request passes the same gates in order, so no subsystem invents its own remote:
--
--   1. intent known and payload shape valid (Shared/Platform/Intents)   → REQUEST_INVALID
--   2. the caller is a player on this server                            → REQUEST_INVALID
--   3. per-player rate limit for the intent's bucket                    → RATE_LIMITED
--   4. intent allowed on this place role                                → NOT_AVAILABLE_HERE
--   5. maintenance and the intent's feature flag                        → MAINTENANCE / FEATURE_DISABLED
--   6. the handler rebuilds every fact from server state and answers with a code
--
-- A handler error is caught and answered INTERNAL: no stack trace reaches the client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local Intents = require(Shared.Platform.Intents)
local PlatformServer = require(script.Parent.PlatformServer)
local PlatformRuntime = require(script.Parent.PlatformRuntime)
local RateLimiter = require(script.Parent.RateLimiter)

export type Route = {
	bucket: string,
	roles: { string }?, -- place roles that accept the intent (nil = any)
	flag: string?, -- feature flag that must be on
	blockedInMaintenance: boolean?,
	handler: (
		server: PlatformServer.Server,
		userId: number,
		payload: { [string]: any }
	) -> ErrorCodes.Result,
}

export type Gateway = {
	server: PlatformServer.Server,
	routes: { [string]: Route },
	errors: { { intent: string, message: string } },
}

local RemoteGateway = {}

RemoteGateway.ERROR_LOG_LIMIT = 50

function RemoteGateway.new(
	server: PlatformServer.Server,
	routeSets: { { [string]: Route } }
): Gateway
	local routes: { [string]: Route } = {}
	for _, set in routeSets do
		for intent, route in set do
			assert(Intents.isIntent(intent), "route for unknown intent " .. intent)
			assert(routes[intent] == nil, "two routes for " .. intent)
			routes[intent] = route
		end
	end
	return { server = server, routes = routes, errors = {} }
end

function RemoteGateway.handle(
	gateway: Gateway,
	userId: number,
	intent: unknown,
	payload: unknown
): ErrorCodes.Result
	local server = gateway.server
	local clean = Intents.parse(intent, payload)
	local route = if clean then gateway.routes[intent :: string] else nil
	if not clean or not route then
		return ErrorCodes.fail("REQUEST_INVALID")
	end
	if not server.ctx.players.isHere(userId) then
		return ErrorCodes.fail("REQUEST_INVALID")
	end
	if not RateLimiter.take(server.limiter, userId, route.bucket, server.ctx.clock.now()) then
		return ErrorCodes.fail("RATE_LIMITED")
	end

	if route.roles and not table.find(route.roles, server.role) then
		return ErrorCodes.fail("NOT_AVAILABLE_HERE")
	end
	local flags = server.live.flags
	if
		route.blockedInMaintenance
		and FeatureFlags.enabled(flags, "maintenance")
		and flags.maintenance == true
	then
		return ErrorCodes.fail("MAINTENANCE")
	end
	if route.flag and not FeatureFlags.enabled(flags, route.flag) then
		return ErrorCodes.fail("FEATURE_DISABLED")
	end
	local ok, result = pcall(function()
		PlatformRuntime.normalizePass(server, userId)
		return route.handler(server, userId, clean)
	end)
	if not ok then
		if #gateway.errors < RemoteGateway.ERROR_LOG_LIMIT then
			table.insert(gateway.errors, { intent = intent :: string, message = tostring(result) })
		end
		return ErrorCodes.fail("INTERNAL")
	end
	if typeof(result) ~= "table" or typeof(result.ok) ~= "boolean" then
		return ErrorCodes.fail("INTERNAL")
	end
	return result
end

return table.freeze(RemoteGateway)
