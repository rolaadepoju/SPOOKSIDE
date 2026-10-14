--!strict
-- loadout.save and settings.update: the two profile preferences a player changes outside a match
-- (the Hub Locker and settings screen, the Beginner first pick). Everything is validated here
-- against server state: catalog, ownership and flags for a loadout (Catalog/Loadout), ranges for
-- settings (Input/ControlSettings). A match locks the saved loadout at its next lock; nothing here
-- changes a running match.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loadout = require(Shared.Catalog.Loadout)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local ControlSettings = require(Shared.Input.ControlSettings)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local PlatformServer = require(script.Parent.Parent.PlatformServer)

type Server = PlatformServer.Server

local LoadoutHandlers = {}

LoadoutHandlers.MAX_SETTINGS_KEYS = 32

local function count(value: { [any]: any }): number
	local n = 0
	for _ in value do
		n += 1
	end
	return n
end

function LoadoutHandlers.routes(): { [string]: any }
	return {
		["loadout.save"] = {
			bucket = "loadout",
			roles = { "Hub", "Beginner" },
			handler = function(server: Server, userId: number, payload)
				local ctx = server.ctx
				local profile, readOnly = ctx.profiles.get(userId)
				if not profile or readOnly then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				local loadout: Loadout.Loadout =
					{ monster = payload.monster, attack = payload.attack, skin = payload.skin }
				local ownership: Loadout.Ownership =
					{ attacks = profile.Inventory.Attacks, skins = profile.Inventory.Skins }
				local rejection =
					Loadout.check(loadout, ownership, FeatureFlags.disabledSet(server.live.flags))
				if rejection then
					return { ok = false, code = "REQUEST_INVALID", data = { reason = rejection } }
				end
				local ok = ctx.profiles.update(userId, function(live)
					live.Loadout.Monster = loadout.monster
					live.Loadout.Attack = loadout.attack
					live.Loadout.Skin = loadout.skin
					return nil
				end)
				if not ok then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				ctx.analytics.emit("loadout_saved", {
					userId = userId,
					monster = loadout.monster,
					attack = loadout.attack,
				})
				return ErrorCodes.ok({ loadout = loadout })
			end,
		},
		["settings.update"] = {
			bucket = "settings",
			handler = function(server: Server, userId: number, payload)
				local input = payload.settings :: { [any]: any }
				if count(input) > LoadoutHandlers.MAX_SETTINGS_KEYS then
					return ErrorCodes.fail("REQUEST_INVALID")
				end
				local saved: { [string]: any }? = nil
				local ok = server.ctx.profiles.update(userId, function(live)
					local merged = ControlSettings.merge(live.Settings, input)
					live.Settings = merged :: any
					saved = merged
					return nil
				end)
				if not ok then
					return ErrorCodes.fail("PROFILE_NOT_READY")
				end
				return ErrorCodes.ok({ settings = saved })
			end,
		},
	}
end

return table.freeze(LoadoutHandlers)
