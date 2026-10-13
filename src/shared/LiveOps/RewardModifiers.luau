--!strict
-- The multipliers applied to one official match's rewards (docs/architecture/ECONOMY.md §15): the
-- live economy scales (LiveConfig `economy.*`, validated and bounded there) times any running
-- event bonus (LiveOps/EventCatalog), clamped to [MIN, MAX]. Server-side only: the client never
-- supplies a modifier, and nothing about the player (Premium, group, purchases) is an input, so
-- a live config can tune the pace of the economy but cannot create a paid or competitive edge.
-- RP never reads these, and a Custom match always gets NONE (it earns nothing anyway).

local Shared = script.Parent.Parent
local LiveConfig = require(Shared.Flags.LiveConfig)
local MatchTypes = require(Shared.Match.MatchTypes)
local EventCatalog = require(script.Parent.EventCatalog)

export type Modifiers = { xp: number, coins: number, mastery: number, passXp: number }

local RewardModifiers = {}

RewardModifiers.MIN = 0.5
RewardModifiers.MAX = 2
RewardModifiers.NONE = table.freeze({ xp = 1, coins = 1, mastery = 1, passXp = 1 }) :: Modifiers

function RewardModifiers.forMatch(
	config: LiveConfig.Config,
	events: { EventCatalog.EventDef },
	matchType: MatchTypes.MatchType,
	now: number
): Modifiers
	if matchType == "Custom" then
		return RewardModifiers.NONE
	end
	local scales = config.settings.economy
	local active = EventCatalog.active(events, config, now)
	local function clamp(value: number): number
		return math.clamp(value, RewardModifiers.MIN, RewardModifiers.MAX)
	end
	return table.freeze({
		xp = clamp(scales.xpScale * EventCatalog.multiplier(active, matchType, "xp")),
		coins = clamp(scales.coinScale * EventCatalog.multiplier(active, matchType, "coins")),
		mastery = clamp(scales.xpScale * EventCatalog.multiplier(active, matchType, "mastery")),
		passXp = clamp(scales.passXpScale * EventCatalog.multiplier(active, matchType, "passXp")),
	})
end

function RewardModifiers.isNone(modifiers: Modifiers): boolean
	return modifiers.xp == 1
		and modifiers.coins == 1
		and modifiers.mastery == 1
		and modifiers.passXp == 1
end

return table.freeze(RewardModifiers)
