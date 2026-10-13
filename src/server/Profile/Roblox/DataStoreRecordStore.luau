--!strict
-- RecordStore over a Roblox DataStore. Thin on purpose: one UpdateAsync per call, wrapped in pcall,
-- every decision left to Profile/ProfileSession. NOT verified in Studio from the cloud session;
-- see docs/testing/PERSISTENCE_STUDIO_VERIFICATION.md.
--
-- UpdateAsync is the only call used (never SetAsync/GetAsync on profile keys): it is atomic per
-- key, so the session check and the write can never be split by another server. The transform
-- must not yield; ProfileSession's transforms are pure table work. The player's UserId is
-- attached to the key (the transform's second return value is the key's user id list) so Roblox
-- right-to-erasure requests can find it.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local ProfileSession = require(script.Parent.Parent.ProfileSession)
local ProfileStoreConfig = require(script.Parent.Parent.ProfileStoreConfig)

local DataStoreRecordStore = {}

local function userIdOf(key: string): number?
	return tonumber(string.match(key, "^player_(%d+)$"))
end

function DataStoreRecordStore.new(name: string, scope: string?): ProfileSession.RecordStore
	local store = if scope
		then DataStoreService:GetDataStore(name, scope)
		else DataStoreService:GetDataStore(name)
	return {
		name = "datastore:" .. name .. (if scope then "/" .. scope else ""),
		update = function(key: string, transform: (any) -> any)
			local userId = userIdOf(key)
			local ok, err = pcall(function()
				store:UpdateAsync(key, function(old: any)
					local value = transform(old)
					if value == nil then
						return nil
					end
					local okSize, encoded = pcall(HttpService.JSONEncode, HttpService, value)
					if okSize and #encoded >= ProfileStoreConfig.SIZE_WARN_CHARACTERS then
						warn(string.format("[Profile] %s is %d characters", key, #encoded))
					end
					return value, if userId then { userId } else nil
				end)
			end)
			if not ok then
				return false, tostring(err)
			end
			return true, nil
		end,
	}
end

return DataStoreRecordStore
