--!strict
-- A small time-bounded cache for read-heavy queries (leaderboard pages), so a busy Hub does not
-- hit OrderedDataStore / MemoryStore for every scroll. Entries expire after `ttl` seconds and the
-- cache holds at most `limit` keys (oldest evicted first).

export type Cache = {
	ttl: number,
	limit: number,
	entries: { [string]: { at: number, value: any } },
	order: { string },
}

local PageCache = {}

function PageCache.new(ttl: number, limit: number): Cache
	return { ttl = ttl, limit = limit, entries = {}, order = {} }
end

function PageCache.get(cache: Cache, key: string, now: number): any
	local entry = cache.entries[key]
	if entry and now - entry.at < cache.ttl then
		return entry.value
	end
	return nil
end

function PageCache.put(cache: Cache, key: string, value: any, now: number)
	if not cache.entries[key] then
		table.insert(cache.order, key)
	end
	cache.entries[key] = { at = now, value = value }
	while #cache.order > cache.limit do
		local oldest = table.remove(cache.order, 1) :: string
		cache.entries[oldest] = nil
	end
end

return table.freeze(PageCache)
