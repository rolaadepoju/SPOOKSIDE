--!strict
-- Game Pass intents (pass.status, preset.save, preset.apply, showcase.set). Thin wrappers over the
-- pure modules (Meta/LoadoutPresets, Meta/ProfileShowcase, Entitlements/GamePassView): this file
-- loads the profile, asks Platform/GamePassService (the server's own Roblox ownership check, never
-- the client) for the slot limits, runs the core inside one profile mutation and saves.
--
-- These are cosmetic conveniences. A preset/showcase request that goes beyond the player's limit is
-- answered PASS_REQUIRED, and none of these intents can reach a match, a number or a price.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local CosmeticLook = require(Shared.Meta.CosmeticLook)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local GamePassService = require(script.Parent.Parent.GamePassService)
local GamePassView = require(Shared.Entitlements.GamePassView)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LoadoutPresets = require(Shared.Meta.LoadoutPresets)
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local ProfileShowcase = require(Shared.Meta.ProfileShowcase)

type Server = PlatformServer.Server

local PassHandlers = {}

PassHandlers.FLAG = "launchStore"

local function catalogOf(server: Server): LaunchCatalog.Catalog
	return (server.env :: any).launchCatalog or LaunchCatalog.DEFAULT
end

-- The passes view for a loaded profile, from the CACHED ownership (never yields).
function PassHandlers.viewFor(server: Server, userId: number, profile: any): GamePassView.View
	return GamePassView.build(
		profile,
		GamePassService.peek(server.passes, userId),
		server.passes.idOf,
		catalogOf(server)
	)
end

-- The look of the worn monster's social body follows a preset apply, exactly as an equip does.
local function showOnBody(server: Server, userId: number)
	local profile = server.ctx.profiles.get(userId)
	local monsterId = if profile then profile.Loadout.Monster else nil
	local def = if monsterId then MonsterCatalog.get(monsterId) else nil
	if profile and monsterId and def then
		local base = profile.Loadout.Skin or def.defaultSkin
		if base then
			server.ctx.bodies.wearSocial(
				userId,
				monsterId,
				CosmeticLook.skinAttribute(profile, monsterId, base)
			)
		end
	end
end

-- Runs `core` on the live profile and saves. Answers the passes view with the result.
local function mutate(
	server: Server,
	userId: number,
	domain: string,
	core: (profile: any, now: number) -> { ok: boolean, reason: string? }
): (ErrorCodes.Result, { [string]: any }?)
	local ctx = server.ctx
	local profile, readOnly = ctx.profiles.get(userId)
	if not profile or readOnly then
		return ErrorCodes.fail("PROFILE_NOT_READY"), nil
	end
	local outcome: any = nil
	local ok = ctx.profiles.update(userId, function(live)
		outcome = core(live, ctx.clock.now())
		return nil
	end)
	if not ok or outcome == nil then
		return ErrorCodes.fail("PROFILE_NOT_READY"), nil
	end
	if not outcome.ok then
		return {
			ok = false,
			code = ErrorCodes.fromReason(domain, outcome.reason),
			data = { reason = outcome.reason },
		},
			nil
	end
	if not ctx.profiles.commit(userId) then
		return ErrorCodes.fail("SERVICE_UNAVAILABLE"), nil
	end
	return ErrorCodes.ok(nil), outcome
end

-- pass.status: re-reads ownership from Roblox for this player (after the purchase prompt closed),
-- grants the identity marks of any pass now owned, and answers the passes view.
function PassHandlers.status(server: Server, userId: number): ErrorCodes.Result
	local ctx = server.ctx
	GamePassService.refresh(server.passes, userId, nil)
	GamePassService.sync(ctx, server.passes, userId)
	local profile = ctx.profiles.get(userId)
	if not profile then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	return ErrorCodes.ok(PassHandlers.viewFor(server, userId, profile))
end

function PassHandlers.savePreset(server: Server, userId: number, index: number): ErrorCodes.Result
	local limits = GamePassService.limits(server.passes, userId)
	local answer, outcome = mutate(server, userId, "preset", function(profile, now)
		return LoadoutPresets.save(profile, catalogOf(server), index, limits.presets, now)
	end)
	if not answer.ok or not outcome then
		return answer
	end
	local profile = server.ctx.profiles.get(userId)
	return ErrorCodes.ok({
		index = index,
		presets = if profile then LoadoutPresets.view(profile, limits.presets) else nil,
	})
end

function PassHandlers.applyPreset(server: Server, userId: number, index: number): ErrorCodes.Result
	local limits = GamePassService.limits(server.passes, userId)
	local answer, outcome = mutate(server, userId, "preset", function(profile)
		return LoadoutPresets.apply(
			profile,
			catalogOf(server),
			index,
			limits.presets,
			limits.emoteSlots
		)
	end)
	if not answer.ok or not outcome then
		return answer
	end
	showOnBody(server, userId)
	return ErrorCodes.ok({
		index = index,
		applied = outcome.applied,
		skipped = outcome.skipped,
	})
end

function PassHandlers.setShowcase(
	server: Server,
	userId: number,
	entries: { any }
): ErrorCodes.Result
	local limits = GamePassService.limits(server.passes, userId)
	local answer, outcome = mutate(server, userId, "showcase", function(profile)
		return ProfileShowcase.set(profile, catalogOf(server), entries, limits.showcase)
	end)
	if not answer.ok or not outcome then
		return answer
	end
	return ErrorCodes.ok({ count = outcome.count })
end

function PassHandlers.routes(): { [string]: any }
	local function route(
		bucket: string,
		handler: (Server, number, { [string]: any }) -> ErrorCodes.Result
	)
		return {
			bucket = bucket,
			roles = { "Hub" },
			flag = PassHandlers.FLAG,
			blockedInMaintenance = true,
			handler = handler,
		}
	end
	return {
		["pass.status"] = {
			bucket = "query",
			roles = { "Hub" },
			flag = PassHandlers.FLAG,
			handler = function(server: Server, userId: number)
				return PassHandlers.status(server, userId)
			end,
		},
		["preset.save"] = route("store", function(server, userId, payload)
			return PassHandlers.savePreset(server, userId, payload.index)
		end),
		["preset.apply"] = route("store", function(server, userId, payload)
			return PassHandlers.applyPreset(server, userId, payload.index)
		end),
		["showcase.set"] = route("store", function(server, userId, payload)
			return PassHandlers.setShowcase(server, userId, payload.slots)
		end),
	}
end

return table.freeze(PassHandlers)
