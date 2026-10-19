--!strict
-- Platform/IdentityFlair: the Player attributes behind the overhead plate come only from the saved
-- profile's OWNED and EQUIPPED title and nameplate.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)

local Shared = ReplicatedStorage.Shared
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local IdentityFlair = require(ServerScriptService.Server.Platform.IdentityFlair)

local function fakeHost(): any
	local host: any = { attributes = {} }
	function host.SetAttribute(self: any, name: string, value: any)
		self.attributes[name] = value
	end
	return host
end

local function profile(): any
	local p: any = ProfileSchema.default()
	p.Inventory.Cosmetics.title_gravedigger = true
	p.Inventory.Cosmetics.title_pumpkin_whisperer = true
	p.Inventory.Cosmetics.nameplate_moth_wing = true
	return p
end

return {
	["nothing equipped publishes nothing"] = function()
		local values = IdentityFlair.values(profile())
		Expect.equal(values.title, nil)
		Expect.equal(values.titleStyle, nil)
		Expect.equal(values.nameplate, nil)
	end,

	["an owned, equipped title and nameplate are published by text and style key"] = function()
		local p = profile()
		p.Store.ProfileEquipped.title = "title_pumpkin_whisperer"
		p.Store.ProfileEquipped.nameplate = "nameplate_moth_wing"
		local values = IdentityFlair.values(p)
		Expect.equal(values.title, "Pumpkin Whisperer")
		Expect.equal(values.titleStyle, "whisper")
		Expect.equal(values.nameplate, "moth_wing")
		local host = fakeHost()
		IdentityFlair.apply(host, values)
		Expect.equal(host.attributes.SS_Title, "Pumpkin Whisperer")
		Expect.equal(host.attributes.SS_TitleStyle, "whisper")
		Expect.equal(host.attributes.SS_Nameplate, "moth_wing")
	end,

	["an equipped id the profile does not own is never published"] = function()
		local p = profile()
		p.Store.ProfileEquipped.title = "title_night_owl" -- a real item, not owned
		p.Store.ProfileEquipped.nameplate = "nameplate_candlelit" -- a real item, not owned
		local values = IdentityFlair.values(p)
		Expect.equal(values.title, nil)
		Expect.equal(values.nameplate, nil)
		p.Store.ProfileEquipped.title = "title_made_up"
		Expect.equal(IdentityFlair.values(p).title, nil)
	end,

	["an item of the wrong kind in a slot is not published"] = function()
		local p = profile()
		p.Store.ProfileEquipped.nameplate = "title_gravedigger"
		Expect.equal(IdentityFlair.values(p).nameplate, nil)
	end,

	["clearing a slot clears its attribute"] = function()
		local host = fakeHost()
		IdentityFlair.apply(host, { title = "Gravedigger", nameplate = "moth_wing" })
		IdentityFlair.apply(host, {})
		Expect.equal(host.attributes.SS_Title, nil)
		Expect.equal(host.attributes.SS_Nameplate, nil)
	end,

	["only title and nameplate equips change the overhead plate"] = function()
		Expect.truthy(IdentityFlair.SLOTS.title)
		Expect.truthy(IdentityFlair.SLOTS.nameplate)
		Expect.equal(IdentityFlair.SLOTS.banner, nil)
		Expect.equal(IdentityFlair.SLOTS.skin, nil)
	end,
}
