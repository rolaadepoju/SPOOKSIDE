--!strict
-- Monster select (docs/ui/FINAL_PASS_V1_1.md §4, MONSTER-SELECT-final): the hero monster
-- dominates, one paper attack card, a rail of doorway cards, a big READY. Each monster has exactly
-- one attack (its catalog starter attack), so there is no attack selector. The rail pages beyond
-- eight monsters, so 12 or 20+ fit the same layout. Pure: built from the catalogs; the server
-- validates the pick (RequestLoadout) and Ready (ReadyUp).

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local AttackCatalog = require(Shared.Catalog.AttackCatalog)

local MonsterSelectView = {}

MonsterSelectView.PER_PAGE = 8 -- rail cards per page (page dots only beyond this)
MonsterSelectView.PER_PAGE_COMPACT = 4 -- phones in landscape

export type AttackCard = {
	id: string,
	name: string,
	line: string,
	carrierTag: string?, -- what it does to the pumpkin, from the runtime carrier rule
}

export type RailEntry = {
	id: string,
	name: string,
	selected: boolean, -- shown in the hero
	picked: boolean, -- the body's current monster (server-applied)
	page: number,
}

export type Hero = {
	id: string,
	name: string, -- display serif, upper case by the component
	epithet: string,
	attack: AttackCard?,
}

-- The carrier rule as one short tag (AttackCatalog.CarrierRule). "normal" needs none.
local CARRIER_TAGS: { [string]: string } = {
	variant = "Weaker while carrying",
	dropsPumpkin = "Drops the pumpkin",
	blocked = "Can't use while carrying",
}

-- The one attack card for a monster: its canonical starter attack.
function MonsterSelectView.attack(monsterId: string): AttackCard?
	local monster = MonsterCatalog.get(monsterId)
	local attack = monster and monster.starterAttack and AttackCatalog.get(monster.starterAttack)
	if not attack then
		return nil
	end
	return {
		id = attack.id,
		name = attack.displayName,
		line = attack.description,
		carrierTag = CARRIER_TAGS[attack.carrier],
	}
end

function MonsterSelectView.hero(monsterId: string): Hero?
	local monster = MonsterCatalog.get(monsterId)
	if not monster then
		return nil
	end
	return {
		id = monster.id,
		name = monster.displayName,
		epithet = monster.title,
		attack = MonsterSelectView.attack(monster.id),
	}
end

-- The rail, every playable monster in catalog order, paged.
function MonsterSelectView.rail(selected: string?, picked: string?, perPage: number?): { RailEntry }
	local size = perPage or MonsterSelectView.PER_PAGE
	local entries = {}
	for index, def in MonsterCatalog.playable() do
		table.insert(entries, {
			id = def.id,
			name = def.displayName,
			selected = def.id == selected,
			picked = def.id == picked,
			page = (index - 1) // size + 1,
		})
	end
	return entries
end

function MonsterSelectView.pages(count: number, perPage: number?): number
	return math.max(1, math.ceil(count / (perPage or MonsterSelectView.PER_PAGE)))
end

-- The rail neighbour of `current` (LB/RB, arrows): wraps around the whole roster.
function MonsterSelectView.step(current: string?, delta: number): string?
	local list = MonsterCatalog.playable()
	if #list == 0 then
		return nil
	end
	local at = 1
	for index, def in list do
		if def.id == current then
			at = index
		end
	end
	return list[((at - 1 + delta) % #list) + 1].id
end

-- The header line: the server's timer and Ready count ("0:14 · 8/12 ready").
function MonsterSelectView.readyLine(ready: any, present: any): string?
	if typeof(ready) == "number" and typeof(present) == "number" and present > 0 then
		return string.format("%d/%d ready", ready, present)
	end
	return nil
end

return table.freeze(MonsterSelectView)
