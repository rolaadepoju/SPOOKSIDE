--!strict
-- The local profile owner (ProfileService) served to the platform through ProfileBridge: one
-- lifecycle, read-only profiles never written, storage never aliased.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)

local ProfileBridge = require(Server.Platform.Roblox.ProfileBridge)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
local ProfileService = require(Server.Profile.ProfileService)

local function withStore(stored: { [number]: any })
	ProfileService.resetForTests()
	local writes = 0
	ProfileService.useAdapter({
		name = "test",
		read = function(userId: number)
			return stored[userId]
		end,
		write = function(userId: number, data)
			writes += 1
			stored[userId] = data
			return true
		end,
	})
	return function()
		return writes
	end
end

return {
	["the bridge serves the profiles ProfileService owns"] = function()
		withStore({})
		ProfileBridge.provide(ProfileService.port())
		local port = ProfileBridge.port()
		Expect.equal((port.get(11)), nil, "not loaded yet: platform answers PROFILE_NOT_READY")
		local ok = port.update(11, function(p)
			p.Wallet.Coins = 5
			return nil
		end)
		Expect.falsy(ok, "no update before the owner loaded the profile")
		local profile = ProfileService.load(11)
		local served, readOnly = port.get(11)
		Expect.equal(served, profile)
		Expect.falsy(readOnly)
		Expect.truthy((port.update(11, function(p)
			p.Wallet.Coins += 25
			return nil
		end)))
		Expect.equal(profile.Wallet.Coins, 25)
		Expect.truthy(port.commit(11))
		ProfileService.resetForTests()
	end,

	["a newer-than-known profile is read-only: no updates, no saves"] = function()
		local newer = ProfileSchema.default() :: any
		newer.Version = ProfileSchema.VERSION + 1
		newer.Wallet.Coins = 900
		local writes = withStore({ [12] = newer })
		local port = ProfileService.port()
		ProfileService.load(12)
		local _, readOnly = port.get(12)
		Expect.truthy(readOnly)
		Expect.truthy(ProfileService.isReadOnly(12))
		Expect.falsy((port.update(12, function(p)
			p.Wallet.Coins = 0
			return nil
		end)))
		Expect.falsy(port.commit(12))
		ProfileService.release(12)
		Expect.equal(writes(), 0, "read-only profiles are never written back")
		ProfileService.resetForTests()
	end,

	["a failed storage write is reported, so purchases are not acknowledged"] = function()
		ProfileService.resetForTests()
		ProfileService.useAdapter({
			name = "failing",
			read = function()
				return nil
			end,
			write = function()
				error("storage unavailable")
			end,
		})
		ProfileService.load(13)
		Expect.falsy(ProfileService.port().commit(13))
		ProfileService.resetForTests()
	end,

	["the session store never aliases a loaded profile"] = function()
		ProfileService.resetForTests()
		local profile = ProfileService.load(14)
		profile.Wallet.Coins = 10
		ProfileService.release(14)
		local again = ProfileService.load(14)
		Expect.equal(again.Wallet.Coins, 10)
		again.Wallet.Coins = 99
		Expect.truthy(again ~= profile)
		Expect.equal(profile.Wallet.Coins, 10, "released copy untouched")
		ProfileService.resetForTests()
	end,
}
