--!strict
-- The launch roster's words (Meta/MonsterRoster.View → screens): the line on a locked monster
-- ("Unlocks at Level 2"), the unlock choice screen (the starter, or the Level 2 / Level 3 pick)
-- and the toast when a monster joins. Pure, built from the server's published roster
-- (PlayerGui.SpkData.Roster) and the catalogs; the server decides every unlock. Short inked lines,
-- no backend words. The launch four cost nothing and unlock by level; the six Coin monsters show
-- their flat price (Meta/MonsterStore, 600 Coins) and, only where the Hub is reachable, the Shop
-- door (`lockInfo`). Monster Select and the Locker are not storefronts: they name the price and
-- point at the Shop, they never sell.

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local MonsterStore = require(Shared.Meta.MonsterStore)
local RosterUnlockConfig = require(Shared.Economy.RosterUnlockConfig)

local RosterView = {}

export type Entry = {
	id: string,
	owned: boolean,
	launch: boolean?,
	unlockLevel: number?,
	choosable: boolean?,
}

-- What a locked monster says: the line on its card ("Unlocks at Level 2", "600 Coins"), its Coin
-- price when it is for sale, and the Shop door. `shop` is true only where the Hub (and its Shop) is
-- reachable; elsewhere `hint` points the player at it.
export type LockInfo = {
	line: string,
	price: number?,
	priceText: string?,
	shop: boolean,
	shopText: string?,
	hint: string?,
}

export type Option = { id: string, name: string, epithet: string }

export type ChoiceScreen = {
	kind: string, -- "starter" | "choice"
	level: number,
	kicker: string,
	title: string,
	line: string,
	options: { Option },
	available: boolean, -- false while the player's round is in play
	waitLine: string?, -- shown instead of the confirm while unavailable
}

RosterView.LOCKED = "Locked"
RosterView.CHOOSE_NOW = "Ready to unlock"
RosterView.AFTER_ROUND = "Unlock after this round"

-- The published roster's entry for `monsterId`, if any.
function RosterView.entry(view: any, monsterId: string): Entry?
	if typeof(view) ~= "table" or typeof(view.monsters) ~= "table" then
		return nil
	end
	for _, entry in view.monsters do
		if typeof(entry) == "table" and entry.id == monsterId then
			return entry
		end
	end
	return nil
end

-- The owned set from the published roster; nil while it has not arrived (the server still
-- validates every pick).
function RosterView.owned(view: any): { [string]: boolean }?
	if typeof(view) ~= "table" or typeof(view.owned) ~= "table" then
		return nil
	end
	local set = {}
	for _, id in view.owned do
		if typeof(id) == "string" then
			set[id] = true
		end
	end
	return set
end

-- The line on a locked monster's card: when it unlocks, or that it can be chosen now. Nil for an
-- owned monster.
function RosterView.lockLine(view: any, monsterId: string): string?
	local entry = RosterView.entry(view, monsterId)
	if not entry or entry.owned then
		return nil
	end
	local level = if typeof(view.level) == "number" then view.level else 1
	local pending = view.pending
	if entry.choosable and typeof(pending) == "table" then
		return if pending.available == false then RosterView.AFTER_ROUND else RosterView.CHOOSE_NOW
	end
	local at = entry.unlockLevel
	if typeof(at) == "number" and at > level then
		return string.format("Unlocks at Level %d", at)
	elseif typeof(at) == "number" then
		return RosterView.CHOOSE_NOW
	end
	return RosterView.LOCKED
end

-- Every locked monster's line, keyed by id (for rails).
function RosterView.lines(view: any): { [string]: string }
	local out = {}
	if typeof(view) == "table" and typeof(view.monsters) == "table" then
		for _, entry in view.monsters do
			if typeof(entry) == "table" and typeof(entry.id) == "string" then
				local line = RosterView.lockLine(view, entry.id)
				if line then
					out[entry.id] = line
				end
			end
		end
	end
	return out
end

RosterView.SHOP_TEXT = "Unlock in Shop"
RosterView.SHOP_HINT = "Unlock in the Shop at the Hub"

function RosterView.priceText(price: number): string
	return string.format("%d Coins", price)
end

-- What a LOCKED `monsterId` shows. A Coin monster reads its flat price (600 Coins) and offers the
-- Shop on a Hub (`hub`), else the hint; a level-locked launch monster reads when it unlocks and
-- has no price and no action. `view` may be nil (the roster has not arrived).
function RosterView.lockInfo(view: any, monsterId: string, hub: boolean): LockInfo
	local price = MonsterStore.price(monsterId)
	if price then
		local text = RosterView.priceText(price)
		return {
			line = text,
			price = price,
			priceText = text,
			shop = hub,
			shopText = if hub then RosterView.SHOP_TEXT else nil,
			hint = if hub then nil else RosterView.SHOP_HINT,
		}
	end
	return { line = RosterView.lockLine(view, monsterId) or RosterView.LOCKED, shop = false }
end

-- Every playable monster's lock info, keyed by id (for rails; owned ones are simply not read).
function RosterView.lockInfos(view: any, hub: boolean): { [string]: LockInfo }
	local out = {}
	for _, def in MonsterCatalog.playable() do
		out[def.id] = RosterView.lockInfo(view, def.id, hub)
	end
	return out
end

local function option(monsterId: string): Option?
	local def = MonsterCatalog.get(monsterId)
	if not def then
		return nil
	end
	return { id = def.id, name = def.displayName, epithet = def.title }
end

-- The unlock choice screen for the open choice, or nil when none is open.
function RosterView.choice(view: any): ChoiceScreen?
	if typeof(view) ~= "table" or typeof(view.pending) ~= "table" then
		return nil
	end
	local pending = view.pending
	local options = {}
	for _, id in if typeof(pending.options) == "table" then pending.options else {} do
		local item = if typeof(id) == "string" then option(id) else nil
		if item then
			table.insert(options, item)
		end
	end
	if #options == 0 then
		return nil
	end
	local level = if typeof(pending.level) == "number" then pending.level else 1
	local available = pending.available ~= false
	local screen: ChoiceScreen
	if pending.kind == "starter" then
		screen = {
			kind = "starter",
			level = level,
			kicker = "Your first monster",
			title = "Choose your monster",
			line = "You'll unlock the others as you grow.",
			options = options,
			available = available,
		}
	else
		local last = #options <= 2
		screen = {
			kind = "choice",
			level = level,
			kicker = string.format("Level %d", level),
			title = "A new monster wants in",
			line = if last
				then string.format(
					"Pick one of the last two. The other joins you at Level %d.",
					RosterUnlockConfig.FINAL_LEVEL
				)
				else "Pick one to unlock. The others follow as you grow.",
			options = options,
			available = available,
		}
	end
	screen.waitLine = if available then nil else "Finish this round, then choose."
	return screen
end

-- The confirm button for a chosen option ("Start with Ghost", "Unlock Witch").
function RosterView.confirmText(kind: string, monsterName: string): string
	return if kind == "starter" then "Start with " .. monsterName else "Unlock " .. monsterName
end

-- The toast when the server unlocked monsters (a choice, or an automatic unlock).
function RosterView.joinedText(monsterIds: { string }): string?
	local names = {}
	for _, id in monsterIds do
		local def = MonsterCatalog.get(id)
		if def then
			table.insert(names, def.displayName)
		end
	end
	if #names == 0 then
		return nil
	elseif #names == 1 then
		return names[1] .. " joins you!"
	end
	local last = table.remove(names) :: string
	return table.concat(names, ", ") .. " and " .. last .. " join you!"
end

-- Monsters owned in `after` but not in `before` (two published rosters), catalog order.
function RosterView.newlyOwned(before: any, after: any): { string }
	local was = RosterView.owned(before)
	local now = RosterView.owned(after)
	local out = {}
	if not was or not now then
		return out
	end
	for _, def in MonsterCatalog.playable() do
		if now[def.id] and not was[def.id] then
			table.insert(out, def.id)
		end
	end
	return out
end

return table.freeze(RosterView)
