--!strict
-- Jostle / Fumble tracker for Capture the Pumpkin (pure). Each eligible enemy light hit on a
-- carrier adds one Jostle that expires `window` seconds after it landed. When a carrier holds
-- `hits` unexpired Jostles, they fumble. The tracker only counts; the caller (CaptureObjective)
-- decides eligibility (enemy only, not protected, not immune) before calling `add`.

export type Jostle = { by: number, at: number }

export type Tracker = { [number]: { Jostle } } -- keyed by carrier userId

local CaptureFumble = {}

function CaptureFumble.new(): Tracker
	return {}
end

local function prune(list: { Jostle }, now: number, window: number)
	for index = #list, 1, -1 do
		if now - list[index].at >= window then
			table.remove(list, index)
		end
	end
end

-- Records a Jostle. Returns the unexpired count (including this one) and whether it fumbles.
function CaptureFumble.add(
	tracker: Tracker,
	carrier: number,
	by: number,
	now: number,
	hits: number,
	window: number
): (number, boolean)
	local list = tracker[carrier]
	if not list then
		list = {}
		tracker[carrier] = list
	end
	prune(list, now, window)
	table.insert(list, { by = by, at = now })
	return #list, #list >= hits
end

function CaptureFumble.count(tracker: Tracker, carrier: number, now: number, window: number): number
	local list = tracker[carrier]
	if not list then
		return 0
	end
	prune(list, now, window)
	return #list
end

-- Distinct jostlers (oldest first) of the unexpired Jostles, excluding `except`.
function CaptureFumble.contributors(
	tracker: Tracker,
	carrier: number,
	now: number,
	window: number,
	except: number?
): { number }
	local seen: { [number]: boolean } = {}
	local result = {}
	local list = tracker[carrier]
	if list then
		prune(list, now, window)
		for _, jostle in list do
			if jostle.by ~= except and not seen[jostle.by] then
				seen[jostle.by] = true
				table.insert(result, jostle.by)
			end
		end
	end
	return result
end

function CaptureFumble.clear(tracker: Tracker, carrier: number)
	tracker[carrier] = nil
end

return table.freeze(CaptureFumble)
