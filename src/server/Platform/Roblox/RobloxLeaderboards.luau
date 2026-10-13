--!strict
-- LeaderboardPort on Roblox storage. Boards with a time window that ends (daily, weekly) live in
-- MemoryStore sorted maps with a TTL; all-time and season boards live in OrderedDataStores
-- (historical Ranked seasons stay readable). Keys come from Leaderboards/LeaderboardPolicy.
-- Writes happen only from server-committed match results. NOT verified in Studio.

local Ports = require(script.Parent.Parent.Ports)

local RobloxLeaderboards = {}

RobloxLeaderboards.WINDOW_TTL = 9 * 86400 -- a weekly board outlives its week by two days

local function isWindowed(key: string): boolean
	return string.find(key, ":daily:", 1, true) ~= nil
		or string.find(key, ":weekly:", 1, true) ~= nil
end

-- OrderedDataStore names are limited in length; long keys are shortened deterministically.
local function storeName(key: string): string
	if #key <= 50 then
		return key
	end
	local h = 5381
	for index = 1, #key do
		h = (h * 33 + string.byte(key, index)) % 4294967296
	end
	return string.sub(key, 1, 40) .. string.format("%08x", h)
end

function RobloxLeaderboards.new(): Ports.LeaderboardPort
	local DataStoreService = game:GetService("DataStoreService")
	local MemoryStoreService = game:GetService("MemoryStoreService")
	return {
		write = function(key: string, userId: number, value: number, aggregate: string)
			local ok = pcall(function()
				if isWindowed(key) then
					MemoryStoreService:GetSortedMap(key)
						:UpdateAsync(tostring(userId), function(old: any)
							local new = if aggregate == "set"
								then value
								else (tonumber(old) or 0) + value
							return new, new
						end, RobloxLeaderboards.WINDOW_TTL)
				else
					local store = DataStoreService:GetOrderedDataStore(storeName(key))
					if aggregate == "set" then
						store:SetAsync(tostring(userId), math.floor(value))
					else
						store:IncrementAsync(tostring(userId), math.floor(value))
					end
				end
			end)
			return ok
		end,
		read = function(key: string, pageSize: number, page: number)
			local rows = {}
			local ok = pcall(function()
				if isWindowed(key) then
					local items = MemoryStoreService:GetSortedMap(key):GetRangeAsync(
						Enum.SortDirection.Descending,
						math.min(200, pageSize * page)
					)
					for index = (page - 1) * pageSize + 1, math.min(#items, page * pageSize) do
						local item = items[index]
						table.insert(rows, {
							userId = tonumber(item.key) :: number,
							value = tonumber(item.value) or 0,
						})
					end
				else
					local pages = DataStoreService:GetOrderedDataStore(storeName(key))
						:GetSortedAsync(false, pageSize)
					for _ = 2, page do
						if pages.IsFinished then
							return
						end
						pages:AdvanceToNextPageAsync()
					end
					for _, item in pages:GetCurrentPage() do
						table.insert(
							rows,
							{ userId = tonumber(item.key) :: number, value = item.value }
						)
					end
				end
			end)
			return ok, rows
		end,
		scores = function(key: string, userIds: { number })
			local out: { [number]: number } = {}
			local ok = pcall(function()
				for _, userId in userIds do
					local value
					if isWindowed(key) then
						value = MemoryStoreService:GetSortedMap(key):GetAsync(tostring(userId))
					else
						value = DataStoreService:GetOrderedDataStore(storeName(key))
							:GetAsync(tostring(userId))
					end
					if tonumber(value) then
						out[userId] = tonumber(value) :: number
					end
				end
			end)
			return ok, out
		end,
	}
end

return table.freeze(RobloxLeaderboards)
