--!strict
-- Fresh, server-verified membership facts for reward claims. Premium comes from the server's own
-- view of the player (Player.MembershipType); RolaWorks group membership from Roblox group APIs
-- with a short cache (they yield and are throttled). Facts carry the time they were read, and the
-- reward modules refuse stale ones. Nothing here is ever saved to the profile, and a failed
-- lookup returns ok=false: the claim answers REWARD_VERIFYING, never a guessed membership.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GroupRewards = require(ReplicatedStorage.Shared.Entitlements.GroupRewards)
local PremiumRewards = require(ReplicatedStorage.Shared.Entitlements.PremiumRewards)
local Ports = require(script.Parent.Ports)

export type Service = {
	ctx: Ports.Context,
	groupCache: { [string]: GroupRewards.GroupFacts },
}

local MembershipService = {}

MembershipService.GROUP_CACHE_SECONDS = 60

function MembershipService.new(ctx: Ports.Context): Service
	return { ctx = ctx, groupCache = {} }
end

function MembershipService.premium(
	service: Service,
	userId: number
): (boolean, PremiumRewards.MembershipFacts?)
	local ok, premium = service.ctx.premium.isPremium(userId)
	if not ok then
		return false, nil
	end
	return true, { premium = premium, verifiedAt = service.ctx.clock.now() }
end

-- `groupId` 0 means not configured: no lookup is made (and the claim reports
-- GROUP_NOT_CONFIGURED).
function MembershipService.group(
	service: Service,
	userId: number,
	groupId: number
): (boolean, GroupRewards.GroupFacts?)
	local now = service.ctx.clock.now()
	if groupId == 0 then
		return true, { groupId = 0, member = false, rank = 0, verifiedAt = now }
	end
	local key = userId .. ":" .. groupId
	local cached = service.groupCache[key]
	if cached and now - cached.verifiedAt < MembershipService.GROUP_CACHE_SECONDS then
		return true, cached
	end
	local ok, member, rank = service.ctx.groups.membership(userId, groupId)
	if not ok then
		return false, nil
	end
	local facts: GroupRewards.GroupFacts =
		{ groupId = groupId, member = member, rank = rank, verifiedAt = now }
	service.groupCache[key] = facts
	return true, facts
end

-- Membership changed (PlayerMembershipChanged) or the player left.
function MembershipService.forget(service: Service, userId: number)
	local prefix = userId .. ":"
	for key in service.groupCache do
		if string.sub(key, 1, #prefix) == prefix then
			service.groupCache[key] = nil
		end
	end
end

return table.freeze(MembershipService)
