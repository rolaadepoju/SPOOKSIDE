--!strict
-- loadout.save and settings.update: the two profile preferences a player changes outside a match
-- (the Hub Locker and the settings screen). Everything is validated here against server state:
-- catalog, ownership (only owned monsters: Meta/MonsterRoster) and flags for a loadout
-- (Catalog/Loadout), ranges for settings (Input/ControlSettings).
--
-- The Locker equip (docs/architecture/HUB_AND_BEGINNER.md §2.1): validated, saved, then shown at
-- once on the player's Hub social body (Ports.BodyPort): no rejoin, reset, match or teleport. It is
-- refused while the player's own round holds their pick (Platform/RoundGate: never a competitive
-- hot-swap); a match uses the saved loadout at its next lock.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Loadout = require(Shared.Catalog.Loadout)
local CosmeticLook = require(Shared.Meta.CosmeticLook)
local AttackUnlocks = require(Shared.Meta.AttackUnlocks)
local FeatureFlags = require(Shared.Flags.FeatureFlags)
local ControlSettings = require(Shared.Input.ControlSettings)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local RoundGate = require(script.Parent.Parent.RoundGate)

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
				local rejection = Loadout.check(
					loadout,
					AttackUnlocks.ownership(profile),
					FeatureFlags.disabledSet(server.live.flags)
				)
				if rejection then
					return {
						ok = false,
						code = ErrorCodes.fromReason("loadout", rejection),
						data = { reason = rejection },
					}
				end
				local blocked = RoundGate.lockerBlock(server, userId)
				if blocked then
					return ErrorCodes.fail(blocked)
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
				-- The social body wears it now (a gameplay actor never changes here).
				-- ...in its equipped, owned cosmetic skin when it has one (Meta/CosmeticLook).
				local look = ctx.profiles.get(userId)
				local worn = ctx.bodies.wearSocial(
					userId,
					loadout.monster,
					if look
						then CosmeticLook.skinAttribute(look, loadout.monster, loadout.skin)
						else loadout.skin
				)
				-- ...and its clips follow the worn monster (Meta/CosmeticLook.clipsOf).
				local setClips = ctx.bodies.setClips
				if look and setClips then
					setClips(userId, CosmeticLook.clipsOf(look))
				end
				return ErrorCodes.ok({ loadout = loadout, worn = worn })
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
