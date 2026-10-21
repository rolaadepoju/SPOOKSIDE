--!strict
-- The launch GAME PASSES: permanent Roblox entitlements, kept apart from Developer Products
-- (Economy/ProductIds: consumable Coin packs, premium cosmetics, bundles, the Battle Pass premium).
-- docs/architecture/ECONOMY.md "Game Passes".
--
-- A pass is STATUS and CONVENIENCE only. There is no field here that could carry an attack, a
-- cooldown, a speed, a grab, a Capture rule, a Ranked rule, monster access, a crate odd or a
-- Mastery rate, and `validate` refuses a pass whose `effects` use a key outside the allowlist or
-- whose words promise power. Nothing under Gameplay/ reads pass ownership (a static spec checks).
--
-- Each pass carries ONE `effects` table of the only things a pass may change:
--   identityItems  LaunchCatalog ids acquired by GAMEPASS (earned-only profile marks)
--   presetSlots    saved loadout/cosmetic presets (base: Entitlements/GamePassEntitlements.BASE)
--   emoteSlots     equipped social emote slots per monster
--   showcaseSlots  profile showcase slots
--
-- The Robux price is a SUGGESTION for the owner (the real price is set in Creator Hub). The game
-- pass id for each universe lives in Economy/ProductIds under `gamePasses` (0 = not for sale).

local LaunchCatalog = require(script.Parent.LaunchCatalog)

export type Effects = {
	identityItems: { string }?,
	presetSlots: number?,
	emoteSlots: number?,
	showcaseSlots: number?,
}

export type Pass = {
	id: string, -- stable key, saved in the profile ledger and used in analytics (never renamed)
	productKey: string, -- the key in Economy/ProductIds.gamePasses
	displayName: string,
	description: string,
	benefits: { string },
	robux: number, -- suggested price; the owner sets the real one in Creator Hub
	effects: Effects,
}

local GamePassCatalog = {}

-- The only keys an `effects` table may use. Anything else (a stat, a multiplier) is refused.
GamePassCatalog.EFFECT_KEYS = table.freeze({
	identityItems = true,
	presetSlots = true,
	emoteSlots = true,
	showcaseSlots = true,
})

-- Words no pass copy may use: they would promise gameplay power or odds.
GamePassCatalog.FORBIDDEN_WORDS = table.freeze({
	"damage",
	"cooldown",
	"speed",
	"faster",
	"stronger",
	"power",
	"advantage",
	"capture",
	"ranked",
	"mastery",
	"odds",
	"crate",
	"boost",
	"multiplier",
	"xp",
})

-- Suggested price band for a launch pass, in Robux.
GamePassCatalog.MIN_ROBUX = 49
GamePassCatalog.MAX_ROBUX = 999

GamePassCatalog.NIGHT_PATRON_ITEMS = table.freeze({
	"title_night_patron",
	"nameplate_night_patron",
	"banner_night_patron",
	"badge_night_patron",
})

local PASSES: { Pass } = {
	{
		id = "night_patron",
		productKey = "night_patron",
		displayName = "Night Patron",
		description = "A permanent supporter mark. Four profile pieces for as long as you play: a title, a nameplate, a banner and a small patron seal. Looks only.",
		benefits = {
			'The "Night Patron" title',
			"A Night Patron nameplate",
			"A Night Patron profile banner",
			"A small Patron seal on your profile card",
		},
		robux = 249,
		effects = { identityItems = GamePassCatalog.NIGHT_PATRON_ITEMS },
	},
	{
		id = "wardrobe_plus",
		productKey = "wardrobe_plus",
		displayName = "Wardrobe+",
		description = "Room for more looks. Save eight outfits instead of three: a monster's skin and emotes plus your profile pieces, put back in one tap. Wear that monster to apply its outfit; it never changes your monster or attack. Convenience only.",
		benefits = {
			"8 saved presets instead of 3",
			"Each preset keeps a monster's skin and emotes plus your profile pieces",
		},
		robux = 99,
		effects = { presetSlots = 8 },
	},
	{
		id = "emote_wheel_plus",
		productKey = "emote_wheel_plus",
		displayName = "Emote Wheel+",
		description = "Two more places on your social emote wheel for each monster, six in all. Emotes still play only in the Hub and on results screens. Convenience only.",
		benefits = {
			"6 equipped emote slots per monster instead of 4",
		},
		robux = 99,
		effects = { emoteSlots = 6 },
	},
	{
		id = "showcase_plus",
		productKey = "showcase_plus",
		displayName = "Showcase+",
		description = "A bigger shelf on your profile. Show six favourites instead of three: cosmetics, badges and mastered monsters. Looks only.",
		benefits = {
			"6 profile showcase slots instead of 3",
			"Show favourite cosmetics, badges and mastered monsters",
		},
		robux = 149,
		effects = { showcaseSlots = 6 },
	},
}

local BY_ID: { [string]: Pass } = {}
for _, pass in PASSES do
	table.freeze(pass.effects)
	table.freeze(pass.benefits)
	table.freeze(pass)
	BY_ID[pass.id] = pass
end

GamePassCatalog.PASSES = table.freeze(PASSES)

function GamePassCatalog.get(id: any): Pass?
	if typeof(id) ~= "string" then
		return nil
	end
	return BY_ID[id]
end

function GamePassCatalog.ids(): { string }
	local out = {}
	for _, pass in PASSES do
		table.insert(out, pass.id)
	end
	return out
end

local function wordsProblem(text: string): string?
	local lower = string.lower(text)
	for _, word in GamePassCatalog.FORBIDDEN_WORDS do
		if string.find(lower, word, 1, true) then
			return word
		end
	end
	return nil
end

-- Problems with a pass list (specs and the boot log). `catalog` is the launch catalog the identity
-- items must exist in. A pass can carry no gameplay field, ids and product keys are unique, prices
-- are whole Robux inside the band, and every GAMEPASS identity item belongs to exactly one pass and
-- is earned-only (acquired by GAMEPASS alone: no Coins, no crate, no bundle, no pass track).
function GamePassCatalog.validate(list: { Pass }?, catalog: LaunchCatalog.Catalog?): { string }
	local passes = list or PASSES
	local book = catalog or LaunchCatalog.DEFAULT
	local problems = {}
	local function bad(message: string)
		table.insert(problems, message)
	end
	local ids: { [string]: boolean } = {}
	local keys: { [string]: boolean } = {}
	local claimed: { [string]: string } = {}
	for _, pass in passes do
		local label = tostring(pass.id)
		if typeof(pass.id) ~= "string" or not string.match(pass.id, "^[%l%d_]+$") then
			bad(label .. ": bad id")
		end
		if ids[pass.id] then
			bad(label .. ": duplicate id")
		end
		ids[pass.id] = true
		if
			typeof(pass.productKey) ~= "string" or not string.match(pass.productKey, "^[%l%d_]+$")
		then
			bad(label .. ": bad productKey")
		end
		if keys[pass.productKey] then
			bad(label .. ": duplicate productKey")
		end
		keys[pass.productKey] = true
		if typeof(pass.displayName) ~= "string" or #pass.displayName == 0 then
			bad(label .. ": no name")
		end
		if typeof(pass.description) ~= "string" or #pass.description == 0 then
			bad(label .. ": no description")
		elseif #pass.description > 1000 then
			bad(label .. ": description too long for Creator Hub")
		end
		if
			typeof(pass.robux) ~= "number"
			or math.floor(pass.robux) ~= pass.robux
			or pass.robux < GamePassCatalog.MIN_ROBUX
			or pass.robux > GamePassCatalog.MAX_ROBUX
		then
			bad(
				string.format(
					"%s: price must be %d-%d whole Robux",
					label,
					GamePassCatalog.MIN_ROBUX,
					GamePassCatalog.MAX_ROBUX
				)
			)
		end
		if #pass.benefits == 0 then
			bad(label .. ": no benefits listed")
		end
		local copy = { pass.displayName, pass.description }
		for _, line in pass.benefits do
			table.insert(copy, line)
		end
		for _, text in copy do
			local word = wordsProblem(text)
			if word then
				bad(label .. ": copy promises power or odds (" .. word .. ")")
			end
		end
		local count = 0
		for key, value in pass.effects :: any do
			count += 1
			if not GamePassCatalog.EFFECT_KEYS[key] then
				bad(label .. ": effect " .. tostring(key) .. " is not allowed on a pass")
			elseif key == "identityItems" then
				if typeof(value) ~= "table" or #value == 0 then
					bad(label .. ": identityItems cannot be empty")
				else
					for _, itemId in value do
						local item = book.byId[itemId]
						if not item then
							bad(label .. ": unknown identity item " .. tostring(itemId))
						else
							if
								not LaunchCatalog.has(item, "GAMEPASS")
								or #item.acquisition ~= 1
							then
								bad(itemId .. ": a pass item is acquired by GAMEPASS only")
							end
							if claimed[itemId] then
								bad(itemId .. ": listed on two passes")
							end
							claimed[itemId] = pass.id
						end
					end
				end
			elseif typeof(value) ~= "number" or math.floor(value) ~= value or value < 1 then
				bad(label .. ": " .. tostring(key) .. " must be a whole number")
			end
		end
		if count == 0 then
			bad(label .. ": a pass must do something")
		end
	end
	-- Every GAMEPASS catalog item is granted by a pass.
	for _, item in book.items do
		if LaunchCatalog.has(item, "GAMEPASS") and claimed[item.id] == nil then
			bad(item.id .. ": GAMEPASS item that no pass grants")
		end
	end
	table.sort(problems)
	return problems
end

return table.freeze(GamePassCatalog)
