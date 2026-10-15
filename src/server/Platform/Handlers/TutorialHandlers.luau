--!strict
-- The First Knock's two client requests (Tutorial place only; docs/tutorial/THE_FIRST_KNOCK.md).
-- Both are checked against the server's own tutorial stage (Tutorial/TutorialSessions); neither
-- can complete or skip a lesson:
--   tutorial.pickMonster  the Monster Hall choice, only during the monster-choice stage
--   tutorial.leave        "Try again" after a failed transfer, only once completion is committed

local TutorialSessions = require(script.Parent.Parent.Parent.Tutorial.TutorialSessions)
local PlatformServer = require(script.Parent.Parent.PlatformServer)

type Server = PlatformServer.Server

local TutorialHandlers = {}

function TutorialHandlers.routes(): { [string]: any }
	return {
		["tutorial.pickMonster"] = {
			bucket = "tutorial",
			roles = { "Tutorial" },
			handler = function(server: Server, userId: number, payload)
				return TutorialSessions.pick(server, userId, payload.monster)
			end,
		},
		["tutorial.leave"] = {
			bucket = "tutorial",
			roles = { "Tutorial" },
			handler = function(server: Server, userId: number, _payload)
				return TutorialSessions.leave(server, userId)
			end,
		},
	}
end

return table.freeze(TutorialHandlers)
