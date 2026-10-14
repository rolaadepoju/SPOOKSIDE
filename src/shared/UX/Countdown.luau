--!strict
-- Server-deadline countdowns for player-facing UI (MIDNIGHT_PAPER_AND_INK §12.1 "server time
-- wins"; docs/ux/overnight-player-slice). Every timer a screen shows (loadout, match time left,
-- the Current Game status line, the post-match return, the Beginner gate) counts against a
-- server timestamp and the client's `workspace:GetServerTimeNow()`, so a late client snaps
-- forward and never replays. Pure: callers pass `now`; nothing here reads a clock.
--
-- `clock` is locale-neutral (digits and a colon). `duration` uses short English unit letters
-- ("2h 15m") until the localization pass maps them through the copy keys.

local Countdown = {}

-- Float noise from the server clock must not show an extra second ("0:05" at exactly 4.0000001).
local EPSILON = 1e-6

-- Whole seconds left until `deadline`, rounded up so "0:01" shows until the deadline has
-- actually passed. Never negative. A missing deadline reads as already passed.
function Countdown.secondsLeft(deadline: number?, now: number): number
	if deadline == nil then
		return 0
	end
	return math.max(0, math.ceil(deadline - now - EPSILON))
end

-- Whole seconds since `since` (a server timestamp), for count-ups such as a travel card's
-- "Still on the way…" threshold. Never negative.
function Countdown.elapsed(since: number?, now: number): number
	if since == nil then
		return 0
	end
	return math.max(0, math.floor(now - since + EPSILON))
end

-- "0:07", "2:10", "14:00"; "1:02:03" past an hour (no match timer should get there).
function Countdown.clock(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	local hours = total // 3600
	local minutes = (total % 3600) // 60
	local secs = total % 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, secs)
	end
	return string.format("%d:%02d", minutes, secs)
end

-- Longer waits shown in units: "3d 4h", "2h 15m", "2h", "12m"; under a minute falls back to
-- the clock ("0:42"), which is what a player watching it tick expects.
function Countdown.duration(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	if total < 60 then
		return Countdown.clock(total)
	end
	local days = total // 86400
	local hours = (total % 86400) // 3600
	local minutes = (total % 3600) // 60
	if days > 0 then
		return if hours > 0
			then string.format("%dd %dh", days, hours)
			else string.format("%dd", days)
	elseif hours > 0 then
		return if minutes > 0
			then string.format("%dh %dm", hours, minutes)
			else string.format("%dh", hours)
	end
	return string.format("%dm", minutes)
end

-- True once the remaining time is at or below `threshold` seconds: the Current Game status line
-- switches to "Starting now" instead of counting the last few seconds (HUB_UX CG-02).
function Countdown.isImminent(deadline: number?, now: number, threshold: number): boolean
	return Countdown.secondsLeft(deadline, now) <= threshold
end

return table.freeze(Countdown)
