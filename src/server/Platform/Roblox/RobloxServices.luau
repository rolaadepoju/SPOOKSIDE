--!strict
-- Roblox implementations of the remaining platform ports. Each one is thin: it reads or calls the
-- engine API, wraps it in pcall, and returns the port's explicit `ok`. No decisions are made here.
-- NOT verified in Studio from the cloud session; see docs/testing/PLATFORM_STUDIO_VERIFICATION.md.

local IdentityFlair = require(script.Parent.Parent.IdentityFlair)
local PlaceDirectory = require(script.Parent.Parent.PlaceDirectory)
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
			if not ok then
				-- Server log only: the reason a teleport could not start (the coordinator retries).
				warn(
					string.format(
						"[Platform] teleport to place %d (%s) failed: %s",
						target.placeId,
						tostring(data.purpose),
						tostring(err)
					)
				)
			end
			return ok, if ok then nil else tostring(err)
		end,
		onFailure = function(callback: (number, string) -> ())
			TeleportService.TeleportInitFailed:Connect(
				function(p: Player, result: EnumItem, message: string)
					warn(
						string.format(
							"[Platform] teleport for %d failed: %s %s",
							p.UserId,
							result.Name,
							tostring(message)
						)
					)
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

-- Place roles from server-only config (Roblox/PlaceConfig), validated by PlaceDirectory: 0 slots
-- are unset, and an ambiguous table yields an empty (inert) directory.
function RobloxServices.places(config: { [string]: number }): Ports.PlaceDirectory
	return (PlaceDirectory.new(config))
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

-- The player's character on this server (Characters/CharacterService): an equip from the Locker
-- shows at once on a Hub social body. Gameplay actors are never touched.
function RobloxServices.bodies(): Ports.BodyPort
	local CharacterService = require(script.Parent.Parent.Parent.Characters.CharacterService)
	return {
		wearSocial = function(userId: number, monster: string, skin: string)
			local target = player(userId)
			if not target then
				return false
			end
			local ok, worn = pcall(CharacterService.wearSocial, target, monster, skin)
			return ok and worn == true
		end,
		playEmote = function(userId: number, monster: string, itemId: string)
			local target = player(userId)
			if not target then
				return false
			end
			local ok, played = pcall(CharacterService.playEmote, target, monster, itemId)
			return ok and played == true
		end,
		setFlair = function(
			userId: number,
			title: string?,
			titleStyle: string?,
			nameplate: string?,
			pumpkinSkin: string?
		)
			local target = player(userId)
			if target then
				IdentityFlair.apply(target, {
					title = title,
					titleStyle = titleStyle,
					nameplate = nameplate,
					pumpkinSkin = pumpkinSkin,
				})
			end
		end,
		setClips = function(userId: number, clips)
			local target = player(userId)
			if target then
				local CosmeticLook =
					require(game:GetService("ReplicatedStorage").Shared.Meta.CosmeticLook)
				CosmeticLook.applyClips(target, clips)
			end
		end,
	}
end

-- Paid-random-item policy (PolicyService). Fails CLOSED: no player, a failed call or a missing
-- field all count as restricted (Meta/Crate.restrictedFromPolicy).
function RobloxServices.policy(): Ports.PolicyPort
	local PolicyService = game:GetService("PolicyService")
	local Crate = require(game:GetService("ReplicatedStorage").Shared.Meta.Crate)
	return {
		paidRandomRestricted = function(userId: number)
			local target = player(userId)
			if not target then
				return true
			end
			local ok, info = pcall(function()
				return PolicyService:GetPolicyInfoForPlayerAsync(target)
			end)
			return Crate.restrictedFromPolicy(ok, info)
		end,
	}
end

-- Game Pass ownership: MarketplaceService:UserOwnsGamePassAsync (throttled and fallible; the
-- service caches answers per session and fails closed on ok=false). Needs the player's UserId only.
function RobloxServices.gamePasses(): Ports.GamePassPort
	local MarketplaceService = game:GetService("MarketplaceService")
	return {
		owns = function(userId: number, gamePassId: number)
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(userId, gamePassId)
			end)
			return ok, ok and owns == true
		end,
	}
end

-- Badges: BadgeService:AwardBadge / UserHasBadgeAsync. Both are pcall'd; a failure is ok=false
-- (never a grant). AwardBadge's boolean is Roblox's own "awarded" answer.
function RobloxServices.badges(): Ports.BadgePort
	local BadgeService = game:GetService("BadgeService")
	return {
		award = function(userId: number, badgeId: number)
			local ok, awarded = pcall(function()
				return BadgeService:AwardBadge(userId, badgeId)
			end)
			return ok, ok and awarded == true
		end,
		has = function(userId: number, badgeId: number)
			local ok, has = pcall(function()
				return BadgeService:UserHasBadgeAsync(userId, badgeId)
			end)
			return ok, ok and has == true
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
