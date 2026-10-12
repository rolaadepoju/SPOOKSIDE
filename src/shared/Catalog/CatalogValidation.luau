--!strict
-- Cross-checks the monster, attack and skin catalogs against each other. The server runs it at
-- boot and the headless tests run it on every change, so a bad catalog edit fails loudly before
-- it can reach a player.

local AttackCatalog = require(script.Parent.AttackCatalog)
local MonsterCatalog = require(script.Parent.MonsterCatalog)
local SkinCatalog = require(script.Parent.SkinCatalog)

local CatalogValidation = {}

local ID_PATTERN = "^[%l%d_]+$"

-- Returns every problem found; an empty list means the catalogs are consistent.
function CatalogValidation.problems(): { string }
	local problems: { string } = {}
	local function fail(message: string, ...: any)
		table.insert(problems, string.format(message, ...))
	end

	for _, monster in MonsterCatalog.all() do
		if not string.match(monster.id, ID_PATTERN) then
			fail("monster id %q is not lower_snake_case", monster.id)
		end
		if monster.status ~= "live" then
			continue
		end
		local starter = monster.starterAttack
		if not starter then
			fail("live monster %s has no starter attack", monster.id)
		elseif not MonsterCatalog.hasAttack(monster, starter) then
			fail("monster %s starter %s is not in its attack list", monster.id, starter)
		else
			local def = AttackCatalog.get(starter)
			if not def or def.unlock.kind ~= "starter" then
				fail("monster %s starter %s is not a starter-unlock attack", monster.id, starter)
			end
		end
		for _, attackId in monster.attacks do
			local attack = AttackCatalog.get(attackId)
			if not attack then
				fail("monster %s lists unknown attack %s", monster.id, attackId)
			elseif attack.monster ~= monster.id then
				fail(
					"monster %s lists %s, which belongs to %s",
					monster.id,
					attackId,
					attack.monster
				)
			end
		end
		local skinId = monster.defaultSkin
		local skin = if skinId then SkinCatalog.get(skinId) else nil
		if not skin then
			fail("live monster %s has no valid default skin", monster.id)
		elseif skin.monster ~= monster.id or not skin.starter then
			fail("monster %s default skin %s must be its own starter skin", monster.id, skin.id)
		end
		if monster.masteryTrack == "" then
			fail("live monster %s has no mastery track", monster.id)
		end
	end

	for _, attack in AttackCatalog.all() do
		if not string.match(attack.id, ID_PATTERN) then
			fail("attack id %q is not lower_snake_case", attack.id)
		end
		local owner = MonsterCatalog.get(attack.monster)
		if not owner then
			fail("attack %s belongs to unknown monster %s", attack.id, attack.monster)
		elseif not MonsterCatalog.hasAttack(owner, attack.id) then
			fail("attack %s is missing from %s's attack list", attack.id, owner.id)
		end
		if typeof(attack.tunables.COOLDOWN) ~= "number" then
			fail("attack %s has no numeric COOLDOWN", attack.id)
		end
		if attack.carrier == "variant" and not attack.carrierTunables then
			fail("attack %s is a carrier variant without carrierTunables", attack.id)
		end
		if attack.carrierTunables then
			for key in attack.carrierTunables do
				if attack.tunables[key] == nil then
					fail("attack %s carrier tunable %s has no base value", attack.id, key)
				end
			end
		end
		local unlock = attack.unlock
		if unlock.kind == "earned" and unlock.mastery == nil then
			-- Coins may become Robux-purchasable (UNRESOLVED), so a paid-only gameplay unlock
			-- would be pay-to-win. Every earned attack also needs a Mastery gate.
			fail("earned attack %s needs a mastery requirement", attack.id)
		end
	end

	for _, skin in SkinCatalog.all() do
		if not string.match(skin.id, ID_PATTERN) then
			fail("skin id %q is not lower_snake_case", skin.id)
		end
		if not MonsterCatalog.get(skin.monster) then
			fail("skin %s belongs to unknown monster %s", skin.id, skin.monster)
		end
	end

	return problems
end

function CatalogValidation.assertValid()
	local problems = CatalogValidation.problems()
	if #problems > 0 then
		error("catalog validation failed:\n  " .. table.concat(problems, "\n  "), 2)
	end
end

return table.freeze(CatalogValidation)
