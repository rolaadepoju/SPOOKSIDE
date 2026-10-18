--!strict
-- When a player's body is dressed (Server/Characters/BodyDressing, used by Match/MatchRuntime
-- bindBodies): a body whose monster and skin are known when it spawns is dressed at once; a body
-- whose look resolved only after a yield (the profile still held by the server the player just
-- left, e.g. a Ranked Match server releasing it after "BACK TO SPOOKSIDE") already reached its
-- client bare, and under Server Authority that client never receives the attributes written later
-- (verified in Studio 2026-10-18: tag arrives, "mon"/"skn" never do, the body stays the black
-- template). Such a body is respawned once so the new one is born dressed; never twice in a row.
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)
local BodyDressing = require(ServerScriptService.Server.Characters.BodyDressing)

return {
	["a body whose look is known at spawn is dressed at once"] = function()
		Expect.equal(
			BodyDressing.plan({ late = false, current = true, afterLateRespawn = false }),
			"dress"
		)
		Expect.equal(
			BodyDressing.plan({ late = false, current = true, afterLateRespawn = true }),
			"dress"
		)
	end,

	["a body whose look resolved late is respawned, not dressed in place"] = function()
		Expect.equal(
			BodyDressing.plan({ late = true, current = true, afterLateRespawn = false }),
			"respawn"
		)
	end,

	["the respawned body is never respawned again in a row (no loop on a slow store)"] = function()
		Expect.equal(
			BodyDressing.plan({ late = true, current = true, afterLateRespawn = true }),
			"dress"
		)
	end,

	["a body replaced while its look resolved is left alone"] = function()
		Expect.equal(
			BodyDressing.plan({ late = true, current = false, afterLateRespawn = false }),
			"skip"
		)
		Expect.equal(
			BodyDressing.plan({ late = true, current = false, afterLateRespawn = true }),
			"skip"
		)
	end,

	["resolve reports whether the look was known without yielding"] = function()
		local late, value = BodyDressing.resolve(function()
			return 42
		end)
		Expect.equal(late, false)
		Expect.equal(value, 42)
	end,
}
