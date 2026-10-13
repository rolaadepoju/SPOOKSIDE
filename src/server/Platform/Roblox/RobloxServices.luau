--!strict
-- Roblox implementations of the remaining platform ports. Each one is thin: it reads or calls the
-- engine API, wraps it in pcall, and returns the port's explicit `ok`. No decisions are made here.
-- NOT verified in Studio from the cloud session; see docs/testing/PLATFORM_STUDIO_VERIFICATION.md.

local Ports = require(script.Parent.Parent.Ports)

local RobloxServices = {}

local function player(userId: number): Player?
	return game:GetService("Players"):GetPlayerByUserId(userId)
end

function RobloxServices.clock(): Ports.Clock
	return {
		now = function()
			-- UTC seconds, comparable across servers (MemoryStore deadlines are shared).
			return DateTime.now().UnixTimestampMillis / 1000
		end,
	}
end

function RobloxServices.ids(): Ports.IdGenerator
	local HttpService = game:GetService("HttpService")
	return {
		newId = function()
			return HttpService:GenerateGUID(false)
		end,
	}
end

function RobloxServices.players(): Ports.PlayerDirectory
	local Players = game:GetService("Players")
	return {
		isHere = function(userId: number)
			return Players:GetPlayerByUserId(userId) ~= nil
		end,
		list = function()
			local out = {}
			for _, p in Players:GetPlayers() do
				table.insert(out, p.UserId)
			end
			return out
		end,
	}
end

function RobloxServices.teleport(): Ports.TeleportPort
	local TeleportService = game:GetService("TeleportService")
	return {
		teleport = function(
			target: Ports.TeleportTarget,
			userIds: { number },
			data: { [string]: any }
		)
			local list = {}
			for _, userId in userIds do
				local p = player(userId)
				if not p then
					return false, "player left"
				end
				table.insert(list, p)
			end
			local ok, err = pcall(function()
				local options = Instance.new("TeleportOptions")
				if target.accessCode then
					options.ReservedServerAccessCode = target.accessCode
				elseif target.jobId then
					options.ServerInstanceId = target.jobId
				end
				options:SetTeleportData(data)
				TeleportService:TeleportAsync(target.placeId, list, options)
			end)
			return ok, if ok then nil else tostring(err)
		end,
		onFailure = function(callback: (number, string) -> ())
			TeleportService.TeleportInitFailed:Connect(
				function(p: Player, result: EnumItem, _message: string)
					callback(p.UserId, result.Name)
				end
			)
		end,
	}
end

function RobloxServices.reservations(): Ports.ReservationPort
	local TeleportService = game:GetService("TeleportService")
	return {
		reserve = function(placeId: number)
			local ok, accessCode, privateServerId = pcall(function()
				return TeleportService:ReserveServer(placeId)
			end)
			if not ok then
				return false, nil, nil
			end
			return true, accessCode, privateServerId
		end,
	}
end

-- Place roles from server-only config (Roblox/PlaceConfig). Empty until the developer sets ids.
function RobloxServices.places(config: { [string]: number }): Ports.PlaceDirectory
	return {
		placeFor = function(role: string)
			return config[role]
		end,
		roleOf = function(placeId: number)
			for role, id in config do
				if id == placeId then
					return role
				end
			end
			return nil
		end,
	}
end

function RobloxServices.premium(): Ports.PremiumPort
	return {
		isPremium = function(userId: number)
			local p = player(userId)
			if not p then
				return false, false
			end
			return true, p.MembershipType == Enum.MembershipType.Premium
		end,
	}
end

-- Fresh group membership through GroupService (Player:GetRankInGroup caches for the session).
function RobloxServices.groups(): Ports.GroupPort
	local GroupService = game:GetService("GroupService")
	return {
		membership = function(userId: number, groupId: number)
			local ok, groups = pcall(function()
				return GroupService:GetGroupsAsync(userId)
			end)
			if not ok or typeof(groups) ~= "table" then
				return false, false, 0
			end
			for _, group in groups do
				if group.Id == groupId then
					return true, true, group.Rank
				end
			end
			return true, false, 0
		end,
	}
end

function RobloxServices.friends(): Ports.FriendsPort
	local Players = game:GetService("Players")
	return {
		areFriends = function(userId: number, otherUserId: number)
			local p = player(userId)
			if not p then
				return false, false
			end
			local ok, friends = pcall(function()
				return p:IsFriendsWith(otherUserId)
			end)
			return ok, ok and friends == true
		end,
		list = function(userId: number)
			local out = {}
			local ok = pcall(function()
				local pages = Players:GetFriendsAsync(userId)
				while #out < 200 do
					for _, item in pages:GetCurrentPage() do
						table.insert(out, item.Id)
					end
					if pages.IsFinished then
						break
					end
					pages:AdvanceToNextPageAsync()
				end
			end)
			return ok, out
		end,
	}
end

function RobloxServices.analytics(
	validate: (string, { [string]: any }) -> { string }
): Ports.AnalyticsSink
	local RunService = game:GetService("RunService")
	return {
		emit = function(name: string, payload: { [string]: any })
			-- Contract check only for now; forwarding to Roblox analytics is a later, Studio-verified
			-- step. Malformed events are reported in Studio and dropped.
			local problems = validate(name, payload)
			if #problems > 0 and RunService:IsStudio() then
				warn("[Platform] analytics contract:", table.concat(problems, "; "))
			end
		end,
	}
end

-- Player reports for moderator review (DataStore, one key per report).
function RobloxServices.reports(storeName: string): Ports.ReportSink
	local DataStoreService = game:GetService("DataStoreService")
	return {
		submit = function(report: { [string]: any })
			local ok = pcall(function()
				DataStoreService:GetDataStore(storeName)
					:SetAsync("report/" .. tostring(report.reportId), report)
			end)
			return ok
		end,
	}
end

function RobloxServices.configSource(storeName: string, key: string): Ports.ConfigSource
	local DataStoreService = game:GetService("DataStoreService")
	return {
		load = function()
			local ok, value = pcall(function()
				return DataStoreService:GetDataStore(storeName):GetAsync(key)
			end)
			return ok, if ok then value else nil
		end,
	}
end

return table.freeze(RobloxServices)
