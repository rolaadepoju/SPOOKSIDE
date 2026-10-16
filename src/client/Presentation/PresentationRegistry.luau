--!strict
-- Which presentation controller and which skin template an actor gets, from catalog data only
-- (MONSTER_AND_ATTACK_EXPANSION.md §7). Pure: no engine services, headless-tested.
--
--   monster id (the actor's replicated `mon`) → MonsterCatalog presentation.animationSet → key
--   key registered                            → that controller
--   anything else                             → the generic fallback (skin follows the gameplay
--                                               bones, no clips), with a one-time diagnostic
--
-- Controllers register themselves by key (Presentation/Monsters/*), so a new monster is a catalog
-- entry plus one profile module; nothing here names a monster or assumes how many exist.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog")
local MonsterCatalog = require(Catalog:WaitForChild("MonsterCatalog"))
local SkinCatalog = require(Catalog:WaitForChild("SkinCatalog"))
local SkinTemplates = require(Catalog:WaitForChild("SkinTemplates"))

export type Reason = "noMonster" | "unknownMonster" | "noPresentationKey" | "unregisteredKey"

export type Resolution = {
	key: string, -- the controller to use
	fallback: boolean,
	requested: string?, -- the catalog key when it was not registered
	reason: Reason?,
}

-- Where skin templates live (ReplicatedStorage.MonsterSkins): anything that can look a template up
-- by name, so the lookup stays testable without an engine.
export type TemplateSource = { FindFirstChild: (self: any, name: string) -> any }

export type Registry<T> = {
	entries: { [string]: T },
	order: { string },
	warned: { [string]: boolean },
}

local PresentationRegistry = {}

-- The always-registered fallback: no clips, the skin follows the gameplay bones.
PresentationRegistry.FALLBACK_KEY = "generic"

function PresentationRegistry.new<T>(): Registry<T>
	return { entries = {}, order = {}, warned = {} }
end

function PresentationRegistry.register<T>(registry: Registry<T>, key: string, value: T)
	assert(typeof(key) == "string" and key ~= "", "presentation key must be a non-empty string")
	assert(registry.entries[key] == nil, "presentation key registered twice: " .. key)
	registry.entries[key] = value
	table.insert(registry.order, key)
	table.sort(registry.order)
end

function PresentationRegistry.get<T>(registry: Registry<T>, key: string): T?
	return registry.entries[key]
end

-- Registered keys in a stable order.
function PresentationRegistry.keys<T>(registry: Registry<T>): { string }
	return registry.order
end

-- The catalog entry for an actor's `mon` value: a catalog id, or a greybox sim key (harnesses).
local function monsterOf(monsterId: string?): MonsterCatalog.MonsterDef?
	if typeof(monsterId) ~= "string" or monsterId == "" then
		return nil
	end
	return MonsterCatalog.get(monsterId) or MonsterCatalog.fromSimKey(monsterId)
end

-- The catalog presentation key for a monster, or why there is none.
function PresentationRegistry.keyFor(monsterId: string?): (string?, Reason?)
	if typeof(monsterId) ~= "string" or monsterId == "" then
		return nil, "noMonster"
	end
	local def = monsterOf(monsterId)
	if not def then
		return nil, "unknownMonster"
	end
	local key = def.presentation.animationSet
	if not key then
		return nil, "noPresentationKey"
	end
	return key, nil
end

function PresentationRegistry.resolve<T>(registry: Registry<T>, monsterId: string?): Resolution
	local key, reason = PresentationRegistry.keyFor(monsterId)
	if key and registry.entries[key] ~= nil then
		return { key = key, fallback = false }
	end
	local why: Reason = if reason then reason :: Reason else "unregisteredKey"
	return {
		key = PresentationRegistry.FALLBACK_KEY,
		fallback = true,
		requested = key,
		reason = why,
	}
end

-- A diagnostic line the first time a (monster, reason) pair falls back; nil afterwards.
function PresentationRegistry.diagnostic<T>(
	registry: Registry<T>,
	monsterId: string?,
	resolution: Resolution
): string?
	if not resolution.fallback then
		return nil
	end
	local id = tostring(monsterId)
	local signature = id .. "|" .. tostring(resolution.reason)
	if registry.warned[signature] then
		return nil
	end
	registry.warned[signature] = true
	return string.format(
		"[Presentation] monster %s: %s%s; using the %s presentation",
		id,
		tostring(resolution.reason),
		if resolution.requested then " (" .. resolution.requested .. ")" else "",
		resolution.key
	)
end

-- The skin template an actor wears: its replicated skin if that skin is live and belongs to the
-- monster, else the monster's default skin. Nil when the monster has no skin at all.
--
-- A cosmetic skin (a LaunchCatalog skin item the server verified as owned: `skn` = e.g.
-- "vampire_skin_alt") wears its template (Catalog/SkinTemplates.templateName) ONLY when `templates`
-- (ReplicatedStorage.MonsterSkins) is given and actually holds it; otherwise the default skin, with
-- no warning: the art for a cosmetic lands later than its catalog item.
function PresentationRegistry.templateFor(
	monsterId: string?,
	skinId: string?,
	templates: TemplateSource?
): string?
	local def = monsterOf(monsterId)
	if not def then
		return nil
	end
	if typeof(skinId) == "string" then
		local skin = SkinCatalog.get(skinId)
		if skin and skin.monster == def.id and skin.status == "live" then
			return skin.template
		end
		if not skin and templates and SkinTemplates.isSkinItem(skinId, def.id) then
			local name = SkinTemplates.templateName(skinId)
			if templates:FindFirstChild(name) then
				return name
			end
		end
	end
	local default = def.defaultSkin and SkinCatalog.get(def.defaultSkin)
	return if default then default.template else nil
end

return table.freeze(PresentationRegistry)
