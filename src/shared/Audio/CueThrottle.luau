--!strict
-- Rate limits for sound cues, so sweeping the pointer across a row of buttons, holding a stick
-- through a list or a burst of gameplay events never turns into a slot machine. Pure and clock-free:
-- callers pass `now` (os.clock on the client), the headless specs pass numbers.
--
--   gap     the minimum seconds between two plays of the same key
--   burst   at most this many attempts inside `window` seconds; past that the key stays silent
--           until the attempt rate drops again (every attempt counts, played or not, so a sweep
--           that keeps going stays silent)
--
-- Settling (`mark` / `settled`): a gamepad focus sound only plays where the focus comes to rest.
-- Each focus change marks the key; the caller waits SETTLE seconds and plays only if no newer mark
-- arrived meanwhile, so a held stick racing through a list is silent and the last stop is heard.

export type Rule = { gap: number, burst: number?, window: number? }

export type State = {
	played: { [string]: number },
	attempts: { [string]: { number } },
	marks: { [string]: number },
}

local CueThrottle = {}

CueThrottle.SETTLE = 0.09

function CueThrottle.new(): State
	return { played = {}, attempts = {}, marks = {} }
end

-- Whether `key` may play at `now` under `rule`; records the attempt (and the play when allowed).
function CueThrottle.allow(state: State, key: string, now: number, rule: Rule): boolean
	local burst = rule.burst
	if burst then
		local window = rule.window or 0.6
		local list = state.attempts[key]
		if not list then
			list = {}
			state.attempts[key] = list
		end
		local kept = {}
		for _, at in list do
			if now - at < window then
				table.insert(kept, at)
			end
		end
		table.insert(kept, now)
		state.attempts[key] = kept
		if #kept > burst then
			return false
		end
	end
	local last = state.played[key]
	if last and now - last < rule.gap then
		return false
	end
	state.played[key] = now
	return true
end

-- A new focus (or other settling) event for `key`; returns its token.
function CueThrottle.mark(state: State, key: string): number
	local token = (state.marks[key] or 0) + 1
	state.marks[key] = token
	return token
end

-- True when `token` is still the latest mark for `key` (nothing moved since).
function CueThrottle.settled(state: State, key: string, token: number): boolean
	return state.marks[key] == token
end

return table.freeze(CueThrottle)
