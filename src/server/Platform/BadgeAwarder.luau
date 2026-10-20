--!strict
-- Awards the launch Roblox BADGES (Catalog/BadgeCatalog, docs/architecture/BADGES.md). The server
-- asks Roblox through a PORT (Ports.BadgePort: BadgeService:AwardBadge and UserHasBadgeAsync in
-- Roblox, an in-memory fake in the specs). Rules:
--   * only the SERVER decides: the rules (Meta/BadgeRules) read the profile and server-built
--     events; no remote carries a badge request or a claim;
--   * a badge whose id is 0 in this universe (Economy/BadgeIds) is never sent to Roblox and
--     nothing errors. It is still recorded as EARNED (pending), so it is awarded as soon as the id
--     is pasted;
--   * "earned" is written to the profile BEFORE the first yield; "confirmed" only after Roblox
--     said the player has the badge. A failed or declined call leaves it pending and is retried at
--     the next opportunity (every settlement / graduation / purchase / Hub arrival), at most once
--     per RETRY_SECONDS per badge, so a flaky service is never hammered and a badge is never lost;
--   * one `badge_awarded` analytics event per confirmed award (the badge key only); a badge the
--     player already had is confirmed silently;
--   * calls yield, so hooks use `notify`, which runs the check on `spawn` (task.spawn in Roblox,
--     inline in the headless specs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local BadgeIds = require(Shared.Economy.BadgeIds)
local BadgeRules = require(Shared.Meta.BadgeRules)
local ProductIds = require(Shared.Economy.ProductIds)
local Ports = require(script.Parent.Ports)

export type Awarder = {
	port: Ports.BadgePort?,
	profiles: Ports.ProfilePort,
	analytics: Ports.AnalyticsSink,
	idOf: (key: string) -> number,
	now: () -> number,
	spawn: (fn: () -> ()) -> (),
	retryAt: { [number]: { [string]: number } },
	busy: { [number]: boolean },
}

local BadgeAwarder = {}

BadgeAwarder.RETRY_SECONDS = 60

-- `idOf` maps a badge key to this universe's badge id (default: Economy/BadgeIds); `spawn` runs a
-- check without blocking the caller (default: inline).
function BadgeAwarder.new(
	port: Ports.BadgePort?,
	profiles: Ports.ProfilePort,
	analytics: Ports.AnalyticsSink,
	now: () -> number,
	idOf: ((string) -> number)?
): Awarder
	local universe = ProductIds.currentUniverse()
	return {
		port = port,
		profiles = profiles,
		analytics = analytics,
		idOf = idOf or function(key: string): number
			return BadgeIds.badge(universe, key)
		end,
		now = now,
		spawn = function(fn: () -> ())
			fn()
		end,
		retryAt = {},
		busy = {},
	}
end

local function waiting(awarder: Awarder, userId: number, key: string): boolean
	local mine = awarder.retryAt[userId]
	return mine ~= nil and (mine[key] or 0) > awarder.now()
end

local function backoff(awarder: Awarder, userId: number, key: string)
	local mine = awarder.retryAt[userId]
	if not mine then
		mine = {}
		awarder.retryAt[userId] = mine
	end
	mine[key] = awarder.now() + BadgeAwarder.RETRY_SECONDS
end

local function confirm(awarder: Awarder, userId: number, key: string)
	local now = awarder.now()
	awarder.profiles.update(userId, function(profile)
		BadgeRules.confirm(profile, key, now)
		return nil
	end)
end

-- Tries to confirm one pending badge. Returns true when this call awarded it (a new award).
local function award(awarder: Awarder, port: Ports.BadgePort, userId: number, key: string): boolean
	local badgeId = awarder.idOf(key)
	if badgeId <= 0 or waiting(awarder, userId, key) then
		return false
	end
	local okHas, has = port.has(userId, badgeId)
	if not okHas then
		backoff(awarder, userId, key)
		return false
	end
	if has then
		confirm(awarder, userId, key) -- already theirs (an earlier award whose save was lost)
		return false
	end
	local okAward, awarded = port.award(userId, badgeId)
	if okAward and not awarded then
		-- Roblox declined: confirm only if the player really has it now.
		local okAgain, hasNow = port.has(userId, badgeId)
		if okAgain and hasNow then
			confirm(awarder, userId, key)
			return false
		end
	end
	if not (okAward and awarded) then
		backoff(awarder, userId, key)
		return false
	end
	confirm(awarder, userId, key)
	awarder.analytics.emit("badge_awarded", { userId = userId, badge = key })
	return true
end

-- Records what `userId` has earned at `event` (Meta/BadgeRules.Event, built by the server), then
-- tries to award every pending badge. Returns the keys awarded by this call. May yield.
function BadgeAwarder.check(awarder: Awarder, userId: number, event: BadgeRules.Event?): { string }
	local awarded: { string } = {}
	local profile, readOnly = awarder.profiles.get(userId)
	if not profile or readOnly then
		return awarded
	end
	local earned = BadgeRules.earned(profile, event)
	if #earned > 0 then
		awarder.profiles.update(userId, function(live)
			for _, key in earned do
				BadgeRules.markEarned(live, key)
			end
			return nil
		end)
	end
	local port = awarder.port
	if not port or awarder.busy[userId] then
		return awarded
	end
	awarder.busy[userId] = true
	local okRun, problem = pcall(function(): any
		local current, _readOnly = awarder.profiles.get(userId)
		if not current then
			return nil
		end
		for _, key in BadgeRules.pending(current) do
			if awarder.profiles.get(userId) == nil then
				return nil -- the player left mid-way; the badge stays pending for next session
			end
			if award(awarder, port, userId, key) then
				table.insert(awarded, key)
			end
		end
		return nil
	end)
	awarder.busy[userId] = nil
	if not okRun then
		warn("[Badges] award check failed: " .. tostring(problem))
	end
	return awarded
end

-- Non-blocking `check` for the server's hooks.
function BadgeAwarder.notify(awarder: Awarder, userId: number, event: BadgeRules.Event?)
	awarder.spawn(function()
		BadgeAwarder.check(awarder, userId, event)
	end)
end

-- Drops a leaving player's retry state.
function BadgeAwarder.forget(awarder: Awarder, userId: number)
	awarder.retryAt[userId] = nil
	awarder.busy[userId] = nil
end

return table.freeze(BadgeAwarder)
