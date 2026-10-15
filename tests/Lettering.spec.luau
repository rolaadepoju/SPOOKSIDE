--!strict
-- Display lettering registry (Shared/UX/Lettering): pending images answer nil so callers keep
-- their TEMP_FONT text; names are unique; every launch monster has its name lettering.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)

local Lettering = require(ReplicatedStorage.Shared.UX.Lettering)

return {
	["pending lettering answers nil, so screens keep their text"] = function()
		local seen: { [string]: boolean } = {}
		for _, entry in Lettering.ENTRIES do
			Expect.falsy(seen[entry.name], "duplicate " .. entry.name)
			seen[entry.name] = true
			Expect.truthy(#entry.text > 0, entry.name)
			Expect.equal(entry.text, string.upper(entry.text), entry.name .. " is capitals only")
			if entry.id == 0 then
				Expect.equal(Lettering.image(entry.name), nil, entry.name)
			end
		end
		Expect.equal(Lettering.image("no_such_word"), nil)
		Expect.equal((Lettering.get("button_play") :: any).text, "PLAY")
	end,

	["uploaded lettering answers its asset and keeps a real aspect"] = function()
		for _, entry in Lettering.ENTRIES do
			Expect.truthy(entry.w > 0 and entry.h > 0, entry.name .. " has a size")
			if entry.id ~= 0 then
				Expect.equal(Lettering.image(entry.name), "rbxassetid://" .. tostring(entry.id))
			end
		end
	end,

	["words are found by what they say; map signs only by map"] = function()
		Expect.equal((Lettering.forWord("Ready") :: any).name, "button_ready")
		Expect.equal((Lettering.forWord("YOU'RE IN") :: any).name, "button_youre_in")
		Expect.equal((Lettering.forWord("Equipped") :: any).name, "stamp_equipped")
		Expect.equal(Lettering.forWord("Next game"), nil) -- not drawn: the TEMP_FONT label stays
		Expect.equal(Lettering.forWord("The Crooked Suburb"), nil)
		local sign = Lettering.forMap("crooked_suburb") :: any
		Expect.truthy(sign and sign.baked, "the Crooked Suburb sign carries its own colours")
		Expect.equal(sign.text, "THE CROOKED SUBURB")
		Expect.equal(Lettering.forMap("greybox_arena"), nil)
	end,

	["every launch monster has its name lettering"] = function()
		for _, id in { "werewolf", "witch", "ghost", "skeleton" } do
			local entry = Lettering.forMonster(id)
			Expect.truthy(entry, id)
			Expect.equal((entry :: any).text, string.upper(id))
		end
	end,
}
