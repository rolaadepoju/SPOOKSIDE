--!strict
-- KVStore over MemoryStoreService hash and sorted maps. Every call is wrapped in pcall:
-- MemoryStore requests can throttle or fail, and callers must fail safe on ok=false. Values are
-- plain tables. The sorted-map API shape was checked against the real service in the private dev
-- universe (2026-10-13); see docs/testing/PLATFORM_STUDIO_VERIFICATION.md for the rest.
--
-- MemoryStore notes that shape the callers:
--   * expiration is required and capped (45 days); callers pass short TTLs on purpose;
--   * UpdateAsync may run the transform more than once (transforms reset their own flags);
--   * returning nil from a transform cancels the write.

local Ports = require(script.Parent.Parent.Ports)

local RobloxStores = {}

RobloxStores.MAX_TTL = 3_888_000
RobloxStores.PAGE = 200

local function clampTtl(ttl: number): number
	return math.clamp(math.floor(ttl), 1, RobloxStores.MAX_TTL)
end

function RobloxStores.hashMap(name: string): Ports.KVStore
	local MemoryStoreService = game:GetService("MemoryStoreService")
	local map = MemoryStoreService:GetHashMap(name)
	return {
		get = function(key: string)
			local ok, value = pcall(function()
				return map:GetAsync(key)
			end)
			return ok, if ok then value else nil
		end,
		set = function(key: string, value: any, ttl: number)
			-- Success is "no error". SetAsync's boolean is NOT a success flag: it is false when the
			-- key was created and true when it was overwritten, and the value is stored either way
			-- (measured on both map kinds, private dev, 2026-10-18). Reading false as a failure made
			-- every first Ranked ticket write fail with storeUnavailable.
			local ok = pcall(function()
				map:SetAsync(key, value, clampTtl(ttl))
			end)
			return ok
		end,
		update = function(key: string, transform: (any) -> any, ttl: number)
			local ok, value = pcall(function()
				return map:UpdateAsync(key, transform, clampTtl(ttl))
			end)
			return ok, if ok then value else nil
		end,
		remove = function(key: string)
			local ok = pcall(function()
				map:RemoveAsync(key)
			end)
			return ok
		end,
		list = function(limit: number)
			local out = {}
			local ok = pcall(function()
				local pages = map:ListItemsAsync(math.min(limit, RobloxStores.PAGE))
				while #out < limit do
					for _, item in pages:GetCurrentPage() do
						table.insert(out, { key = item.key, value = item.value })
						if #out >= limit then
							break
						end
					end
					if pages.IsFinished or #out >= limit then
						break
					end
					pages:AdvanceToNextPageAsync()
				end
			end)
			return ok, out
		end,
	}
end

-- KVStore over a MemoryStore sorted map, for the maps the platform LISTS. Listing a hash map
-- (ListItemsAsync) costs "partitions scanned + items returned" request units, so even an empty
-- map costs many units per call; a sorted map's GetRangeAsync costs the items returned (1 when
-- empty). The MemoryStore quota is per universe (1000 + 120 × concurrent users per minute, the
-- same in Studio), so a Hub listing a hash map every 10 s exhausted it in the private dev
-- universe and starved every other platform request (found 2026-10-13). Keys are not sorted by
-- meaning here: items carry no sort key, so ranges come back in key order.
function RobloxStores.sortedMap(name: string): Ports.KVStore
	local MemoryStoreService = game:GetService("MemoryStoreService")
	local map = MemoryStoreService:GetSortedMap(name)
	return {
		get = function(key: string)
			local ok, value = pcall(function()
				return (map:GetAsync(key))
			end)
			return ok, if ok then value else nil
		end,
		set = function(key: string, value: any, ttl: number)
			-- Success is "no error". SetAsync's boolean is NOT a success flag: it is false when the
			-- key was created and true when it was overwritten, and the value is stored either way
			-- (measured on both map kinds, private dev, 2026-10-18). Reading false as a failure made
			-- every first Ranked ticket write fail with storeUnavailable.
			local ok = pcall(function()
				map:SetAsync(key, value, clampTtl(ttl))
			end)
			return ok
		end,
		update = function(key: string, transform: (any) -> any, ttl: number)
			local ok, value = pcall(function()
				return (
					map:UpdateAsync(key, function(old: any)
						return transform(old)
					end, clampTtl(ttl))
				)
			end)
			return ok, if ok then value else nil
		end,
		remove = function(key: string)
			local ok = pcall(function()
				map:RemoveAsync(key)
			end)
			return ok
		end,
		list = function(limit: number)
			local out = {}
			local ok = pcall(function()
				local after: string? = nil
				while #out < limit do
					local count = math.min(limit - #out, RobloxStores.PAGE)
					local items = if after
						then map:GetRangeAsync(Enum.SortDirection.Ascending, count, { key = after })
						else map:GetRangeAsync(Enum.SortDirection.Ascending, count)
					for _, item in items do
						table.insert(out, { key = item.key, value = item.value })
					end
					if #items < count then
						break
					end
					after = items[#items].key
				end
			end)
			return ok, out
		end,
	}
end

-- The platform's named maps. Names are versioned so a schema change can start clean. The two
-- maps that are listed (Casual listings, the Ranked queue) are sorted maps; the rest are only
-- read and written by key.
function RobloxStores.all(): any
	return {
		casual = RobloxStores.sortedMap("spk.v1.casual"),
		customs = RobloxStores.hashMap("spk.v1.customs"),
		rankedQueue = RobloxStores.sortedMap("spk.v1.rankedQueue"),
		rankedLeases = RobloxStores.hashMap("spk.v1.rankedLeases"),
		rankedAssignments = RobloxStores.hashMap("spk.v1.rankedAssignments"),
		matches = RobloxStores.hashMap("spk.v1.matches"),
		reconnect = RobloxStores.hashMap("spk.v1.reconnect"),
		parties = RobloxStores.hashMap("spk.v1.parties"),
		presence = RobloxStores.hashMap("spk.v1.presence"),
	}
end

return table.freeze(RobloxStores)
