--!strict
-- unlock.attack and locker.equip. Prices, Mastery levels and ownership come from server data;
-- the client names the attack or the cosmetic and the slot, nothing else.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local AttackCatalog = require(Shared.Catalog.AttackCatalog)
local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local CosmeticInventory = require(Shared.Meta.CosmeticInventory)
local EconomyAnalytics = require(Shared.Analytics.EconomyAnalytics)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local PlatformServer = require(script.Parent.Parent.PlatformServer)

type Server = PlatformServer.Server

local ProgressHandlers = {}

local function mutate(
	server: Server,
	userId: number,
	domain: string,
	run: (any) -> string?
): ErrorCodes.Result
	local profile, readOnly = server.ctx.profiles.get(userId)
	if not profile or readOnly then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	local why: string? = nil
	local ok = server.ctx.profiles.update(userId, function(p)
		why = run(p)
		return nil
	end)
	if not ok then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	if why then
		return ErrorCodes.failReason(domain, why)
	end
	return ErrorCodes.ok()
end

function ProgressHandlers.routes(): { [string]: any }
	return {
		["unlock.attack"] = {
			bucket = "reward",
			blockedInMaintenance = true,
			handler = function(server: Server, userId: number, payload)
				local disabled = FeatureFlags.disabledSet(server.live.flags)
				local need: AttackUnlocks.Requirement? = nil
				local result = mutate(server, userId, "unlock", function(p)
					need = AttackUnlocks.requirement(p, payload.attackId)
					return AttackUnlocks.unlock(
						p,
						payload.attackId,
						disabled,
						server.ctx.clock.now()
					)
				end)
				if result.ok and not server.ctx.profiles.commit(userId) then
					-- The Coins left and the attack arrived in memory only: not acknowledged until
					-- saved. The autosave lands both together.
					return ErrorCodes.fail("SERVICE_UNAVAILABLE")
				end
				if result.ok then
					local profile = server.ctx.profiles.get(userId)
					if not profile then
						return ErrorCodes.fail("PROFILE_NOT_READY") -- left during the save
					end
					result.data = { coins = profile.Wallet.Coins, attackId = payload.attackId }
					local paid = need :: AttackUnlocks.Requirement
					local def = AttackCatalog.get(payload.attackId)
					server.ctx.analytics.emit("attack_unlocked", {
						userId = userId,
						attackId = payload.attackId,
						monster = if def then def.monster else "",
						coins = paid.coins,
						masteryLevel = paid.currentMastery,
					})
					for _, event in
						EconomyAnalytics.forSpend(
							userId,
							"attackUnlock",
							payload.attackId,
							paid.coins,
							profile.Wallet.Coins
						)
					do
						server.ctx.analytics.emit(event.name, event.payload)
					end
				end
				return result
			end,
		},
		["locker.equip"] = {
			bucket = "query",
			handler = function(server: Server, userId: number, payload)
				local disabled = FeatureFlags.disabledSet(server.live.flags)
				local result = mutate(server, userId, "locker", function(p)
					return CosmeticInventory.equip(
						p,
						server.env.cosmetics,
						payload.slot,
						payload.cosmeticId,
						disabled
					)
				end)
				if result.ok then
					local profile = server.ctx.profiles.get(userId)
					result.data =
						{ equipped = CosmeticInventory.equipped(profile, server.env.cosmetics) }
				end
				return result
			end,
		},
	}
end

return table.freeze(ProgressHandlers)
