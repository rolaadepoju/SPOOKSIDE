--!strict
-- When a player's body takes its monster and skin (Match/MatchRuntime.bindBodies). Pure: no engine
-- calls beyond task scheduling.
--
-- A body's "mon"/"skn" (and every other character attribute) must be on the model when it spawns.
-- Under Server Authority, a character that reached its owning client without them never receives
-- the attribute writes that follow (verified in Studio 2026-10-18 on the Hub: the social tag
-- arrives, the attributes never do, so MonsterPresentation owns the body with no skin and it stays
-- the black gameplay template). The look is late whenever resolving it yields: a teleport arrival
-- whose profile is still held by the server the player just left (ProfileService.load waits for
-- its release), e.g. "BACK TO SPOOKSIDE" from a Ranked Match server. Such a body is respawned once,
-- so the new body is born dressed (the profile is cached by then); the respawned body is never
-- respawned again in a row, so a slow or failing store cannot loop.

local BodyDressing = {}

export type Facts = {
	late: boolean, -- resolving the look yielded (the body reached its client bare)
	current: boolean, -- the body is still the player's character
	afterLateRespawn: boolean, -- this body is itself the respawn of a late body
}
export type Plan = "dress" | "respawn" | "skip"

function BodyDressing.plan(facts: Facts): Plan
	if not facts.current then
		return "skip" -- replaced while the look resolved: its successor is dressed on its own
	end
	if facts.late and not facts.afterLateRespawn then
		return "respawn"
	end
	return "dress"
end

-- Runs `fn` and reports whether it yielded (true = late) with its result. Errors propagate.
function BodyDressing.resolve<T>(fn: () -> T): (boolean, T)
	local caller = coroutine.running()
	local finished, waiting = false, false
	local ok: boolean, result: any = false, nil
	-- Started with coroutine.resume (runs now, up to its first yield); only a late finish needs
	-- the engine scheduler to wake the caller.
	coroutine.resume(coroutine.create(function()
		ok, result = pcall(fn)
		finished = true
		if waiting then
			task.spawn(caller)
		end
	end))
	local late = not finished
	if late then
		waiting = true
		coroutine.yield()
	end
	if not ok then
		error(result, 0)
	end
	return late, result :: T
end

return table.freeze(BodyDressing)
