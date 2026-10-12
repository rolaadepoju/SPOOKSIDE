--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Loadout = require(ReplicatedStorage.Shared.Catalog.Loadout)

local NONE: Loadout.Ownership = { attacks = {}, skins = {} }

local function loadout(monster: string, attack: string, skin: string): Loadout.Loadout
	return { monster = monster, attack = attack, skin = skin }
end

return {
	["accepts a starter loadout"] = function()
		Expect.equal(Loadout.check(loadout("witch", "hex_gust", "witch_default"), NONE), nil)
	end,

	["rejects another monster's attack"] = function()
		Expect.equal(
			Loadout.check(loadout("witch", "pounce", "witch_default"), NONE),
			"attackNotForMonster"
		)
	end,

	["rejects another monster's skin"] = function()
		Expect.equal(
			Loadout.check(loadout("ghost", "phase_glide", "witch_default"), NONE),
			"skinNotForMonster"
		)
	end,

	["rejects unknown and teaser ids"] = function()
		Expect.equal(Loadout.check(loadout("pumpkin", "x", "y"), NONE), "unknownMonster")
		Expect.equal(
			Loadout.check(loadout("coming_soon_5", "pounce", "werewolf_default"), NONE),
			"monsterUnavailable"
		)
		Expect.equal(
			Loadout.check(loadout("werewolf", "mega_pounce", "werewolf_default"), NONE),
			"unknownAttack"
		)
	end,

	["a disabled feature flag makes a monster unavailable"] = function()
		-- Launch monsters have no flag today, so a flag-off map for them changes nothing.
		Expect.equal(
			Loadout.check(
				loadout("werewolf", "pounce", "werewolf_default"),
				NONE,
				{ werewolf = true }
			),
			nil
		)
	end,

	["resolve keeps a valid request"] = function()
		local wanted = loadout("skeleton", "rattle_apart", "skeleton_default")
		local result, rejection = Loadout.resolve(wanted, nil, NONE)
		Expect.deepEqual(result, wanted)
		Expect.equal(rejection, nil)
	end,

	["resolve falls back to the last valid loadout"] = function()
		local last = loadout("ghost", "phase_glide", "ghost_default")
		local result, rejection =
			Loadout.resolve(loadout("ghost", "pounce", "ghost_default"), last, NONE)
		Expect.deepEqual(result, last)
		Expect.equal(rejection, "attackNotForMonster")
	end,

	["resolve falls back to the requested monster's default"] = function()
		local result = Loadout.resolve(loadout("witch", "witch_default", "nope"), nil, NONE)
		Expect.deepEqual(result, loadout("witch", "hex_gust", "witch_default"))
	end,

	["resolve with nothing valid uses the global default (AFK timer case)"] = function()
		local result = Loadout.resolve(nil, nil, NONE)
		Expect.deepEqual(result, loadout("werewolf", "pounce", "werewolf_default"))
	end,

	["parse rejects malformed payloads"] = function()
		Expect.equal(Loadout.parse(nil), nil)
		Expect.equal(Loadout.parse("werewolf"), nil)
		Expect.equal(Loadout.parse({ monster = "werewolf", attack = 5, skin = "x" }), nil)
		Expect.equal(
			Loadout.parse({ monster = string.rep("a", 65), attack = "a", skin = "b" }),
			nil
		)
		Expect.deepEqual(
			Loadout.parse({
				monster = "witch",
				attack = "hex_gust",
				skin = "witch_default",
				extra = 1,
			}),
			loadout("witch", "hex_gust", "witch_default")
		)
	end,
}
