--!strict
-- Percentiles and summaries for simulation output. Percentiles use the nearest-rank method on a
-- sorted copy; missing values (a milestone never reached) are reported separately as `missing`.

local Stats = {}

export type Summary = {
	n: number,
	missing: number,
	mean: number?,
	p10: number?,
	p25: number?,
	p50: number?,
	p75: number?,
	p90: number?,
	min: number?,
	max: number?,
}

local function pct(sorted: { number }, p: number): number
	local index = math.clamp(math.ceil(p * #sorted), 1, #sorted)
	return sorted[index]
end

local function round(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

-- `values` may contain nils (as `false`) for samples that never reached the measured state.
function Stats.summarize(values: { any }, total: number?): Summary
	local sorted = {}
	for _, v in values do
		if typeof(v) == "number" then
			table.insert(sorted, v)
		end
	end
	local n = total or #values
	local summary: Summary = { n = n, missing = n - #sorted }
	if #sorted == 0 then
		return summary
	end
	table.sort(sorted)
	local sum = 0
	for _, v in sorted do
		sum += v
	end
	summary.mean = round(sum / #sorted)
	summary.p10 = round(pct(sorted, 0.1))
	summary.p25 = round(pct(sorted, 0.25))
	summary.p50 = round(pct(sorted, 0.5))
	summary.p75 = round(pct(sorted, 0.75))
	summary.p90 = round(pct(sorted, 0.9))
	summary.min = round(sorted[1])
	summary.max = round(sorted[#sorted])
	return summary
end

-- Shares of a source map (`{ source = amount }`) as percentages of the total.
function Stats.shares(sources: { [string]: number }): { [string]: number }
	local total = 0
	for _, amount in sources do
		total += amount
	end
	local out = {}
	for source, amount in sources do
		out[source] = if total > 0 then round(100 * amount / total) else 0
	end
	return out
end

function Stats.addInto(into: { [string]: number }, from: { [string]: number })
	for key, amount in from do
		into[key] = (into[key] or 0) + amount
	end
end

return table.freeze(Stats)
