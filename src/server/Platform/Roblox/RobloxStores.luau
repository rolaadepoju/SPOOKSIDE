--!strict
-- KVStore over MemoryStoreService hash maps. Every call is wrapped in pcall: MemoryStore requests
-- can throttle or fail, and callers must fail safe on ok=false. Values are plain tables.
-- NOT verified in Studio from the cloud session; see docs/testing/PLATFORM_STUDIO_VERIFICATION.md.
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
			local ok, result = pcall(function()
				return map:SetAsync(key, value, clampTtl(ttl))
			end)
			return ok and result ~= false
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

-- The platform's named maps. Names are versioned so a schema change can start clean.
function RobloxStores.all(): any
	return {
		casual = RobloxStores.hashMap("spk.v1.casual"),
		customs = RobloxStores.hashMap("spk.v1.customs"),
		rankedQueue = RobloxStores.hashMap("spk.v1.rankedQueue"),
		rankedLeases = RobloxStores.hashMap("spk.v1.rankedLeases"),
		rankedAssignments = RobloxStores.hashMap("spk.v1.rankedAssignments"),
		matches = RobloxStores.hashMap("spk.v1.matches"),
		reconnect = RobloxStores.hashMap("spk.v1.reconnect"),
		parties = RobloxStores.hashMap("spk.v1.parties"),
	}
end

return table.freeze(RobloxStores)
