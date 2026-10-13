--!strict
-- Live events (seasonal moments, anniversaries, community milestones, limited cosmetics, bonus
-- progression, featured modes and maps, presentation themes). An event is DATA with a window; it
-- is active only inside that window AND while the server's live config lists it
-- (`LiveConfig.events`), so an event can be stopped without a deploy. Nothing is active by
-- default and the catalog is empty until real events are planned.
--
-- Hard limits: a bonus multiplies XP, Coins, Mastery or Pass XP of OFFICIAL matches only, never
-- RP, never Ranked placement or contribution, never Customs; modifiers never change combat.

local Shared = script.Parent.Parent
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchTypes = require(Shared.Match.MatchTypes)
local ModeCatalog = require(Shared.Modes.ModeCatalog)

export type Bonus = {
	xp: number?, -- extra share, e.g. 0.25 = +25 %
	coins: number?,
	mastery: number?,
	passXp: number?,
}

export type EventDef = {
	id: string,
	displayName: string,
	startsAt: number,
	endsAt: number,
	bonus: Bonus?,
	featuredModes: { string }?, -- shown first in the Hub; must exist in ModeCatalog
	featuredMaps: { string }?,
	campaigns: { string }?, -- PromoRewards campaign keys tied to the event
	cosmetics: { string }?, -- limited cosmetics obtainable during the event
	presentationTheme: string?, -- Hub dressing / intro variant id (presentation only)
}

local EventCatalog = {}

EventCatalog.MAX_BONUS = 1.0 -- at most +100 % on any single reward
EventCatalog.EVENTS = table.freeze({} :: { EventDef })

function EventCatalog.validate(events: { EventDef }): { string }
	local problems = {}
	local seen: { [string]: boolean } = {}
	for _, event in events do
		if seen[event.id] or not string.match(event.id, "^[%w_]+$") then
			table.insert(problems, "bad or duplicate id " .. event.id)
		end
		seen[event.id] = true
		if event.endsAt <= event.startsAt then
			table.insert(problems, event.id .. ": ends before it starts")
		end
		local bonus = event.bonus
		if bonus then
			for name, value in bonus :: any do
				if typeof(value) ~= "number" or value < 0 or value > EventCatalog.MAX_BONUS then
					table.insert(
						problems,
						event.id .. ": bonus " .. tostring(name) .. " out of range"
					)
				end
				if name ~= "xp" and name ~= "coins" and name ~= "mastery" and name ~= "passXp" then
					table.insert(problems, event.id .. ": unknown bonus " .. tostring(name))
				end
			end
		end
		local modes: { string } = event.featuredModes or {}
		for _, modeId in modes do
			if not ModeCatalog.get(modeId) then
				table.insert(problems, event.id .. ": unknown mode " .. modeId)
			end
		end
	end
	return problems
end

-- Events running now: inside their window and switched on in live config.
function EventCatalog.active(
	events: { EventDef },
	config: LiveConfig.Config,
	now: number
): { EventDef }
	local out = {}
	for _, event in events do
		if
			now >= event.startsAt
			and now < event.endsAt
			and LiveConfig.eventActive(config, event.id)
		then
			table.insert(out, event)
		end
	end
	return out
end

-- The combined multiplier for one reward kind in a match of `matchType` (1 = no bonus). Bonuses
-- add, then cap; Custom always gets 1 (it earns nothing to multiply anyway).
function EventCatalog.multiplier(
	active: { EventDef },
	matchType: MatchTypes.MatchType,
	kind: string
): number
	if matchType == "Custom" then
		return 1
	end
	local extra = 0
	for _, event in active do
		local bonus = event.bonus
		local value = bonus and (bonus :: any)[kind]
		if typeof(value) == "number" then
			extra += value
		end
	end
	return 1 + math.min(extra, EventCatalog.MAX_BONUS)
end

return table.freeze(EventCatalog)
