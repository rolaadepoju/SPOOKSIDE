--!strict
-- The seam between the platform and the persistence layer (owned by the profile/session work).
-- That layer calls `ProfileBridge.provide(port)` once it can serve loaded profiles; until then
-- every profile read answers "not loaded" and the gateway replies PROFILE_NOT_READY. The platform
-- never loads, saves or locks profiles itself.

local Ports = require(script.Parent.Parent.Ports)

local ProfileBridge = {}

local provided: Ports.ProfilePort? = nil

function ProfileBridge.provide(port: Ports.ProfilePort)
	provided = port
end

function ProfileBridge.port(): Ports.ProfilePort
	return {
		get = function(userId: number)
			if provided then
				return provided.get(userId)
			end
			return nil, false
		end,
		update = function(userId: number, mutate: (any) -> any)
			if provided then
				return provided.update(userId, mutate)
			end
			return false, nil
		end,
		commit = function(userId: number)
			return provided ~= nil and provided.commit(userId)
		end,
	}
end

return ProfileBridge
