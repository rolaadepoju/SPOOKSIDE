--!strict
-- DEV-ONLY gates for monsters that exist only for the owner's test places (the Vampire:
-- docs/art/vampire/vampire-production.md). A gated monster is invisible and unusable everywhere
-- else: it is not in the playable roster, the Locker, Monster Select or the store, no loadout
-- accepts it and no server flag can switch it on.
--
-- A gate is open only when ALL of these hold, read from the engine at first use:
--   * Studio (RunService:IsStudio());
--   * an UNPUBLISHED place (GameId 0 and PlaceId 0): a place file built locally, never a place that
--     belongs to any Roblox experience, so a published place can never open it, not even in Studio;
--   * the place itself carries the opt-in attribute `SS_VampireTest = true` on ReplicatedStorage.
--     Only production-test.project.json sets it (default.project.json never does).
-- Nothing a client sends, no live config document and no feature flag can open it:
-- FeatureFlags.resolve forces `vampireTest` to this module's answer.

export type Request = {
	isStudio: boolean,
	gameId: number,
	placeId: number,
	attribute: boolean, -- ReplicatedStorage attribute SS_VampireTest == true
}

local DevTestGate = {}

DevTestGate.VAMPIRE_FLAG = "vampireTest"
DevTestGate.VAMPIRE_ATTRIBUTE = "SS_VampireTest"

-- Pure rule (headless-tested).
function DevTestGate.allowed(request: Request): boolean
	return request.isStudio
		and request.gameId == 0
		and request.placeId == 0
		and request.attribute == true
end

local function readRequest(): Request
	local ok, request = pcall(function(): Request
		local gameId: any = game.GameId
		local placeId: any = game.PlaceId
		local attribute: any = game:GetService("ReplicatedStorage")
			:GetAttribute(DevTestGate.VAMPIRE_ATTRIBUTE)
		return {
			isStudio = game:GetService("RunService"):IsStudio() == true,
			gameId = if typeof(gameId) == "number" then gameId else -1,
			placeId = if typeof(placeId) == "number" then placeId else -1,
			attribute = attribute == true,
		}
	end)
	if ok then
		return request
	end
	return { isStudio = false, gameId = -1, placeId = -1, attribute = false }
end

local cached: boolean? = nil

-- Whether the Vampire test gate is open in THIS place (computed once).
function DevTestGate.vampireTest(): boolean
	local value = cached
	if value == nil then
		value = DevTestGate.allowed(readRequest())
		cached = value
	end
	return value == true
end

-- Whether a catalog entry gated by `flag` may be offered here. Flags this module does not gate are
-- always open (the catalog `featureFlag` mechanism and live config still apply to them).
function DevTestGate.open(flag: string?): boolean
	if flag == DevTestGate.VAMPIRE_FLAG then
		return DevTestGate.vampireTest()
	end
	return true
end

return table.freeze(DevTestGate)
