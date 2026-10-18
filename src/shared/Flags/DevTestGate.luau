--!strict
-- DEV-ONLY test gates. Since 2026-10-18 all ten launch monsters are live in every build, so no
-- catalog entry carries these flags any more: they gate only the Studio grant shortcuts
-- (`/spk test-vampire`, `/spk test-vampire-premium`, `/spk test-launch-monsters`). The catalog's
-- `devOnly` mechanism (MonsterCatalog.playable) still honours them for a future pipeline-proof
-- monster: a gated monster is then invisible and unusable everywhere else (no roster, Locker,
-- Monster Select, store or loadout, and no server flag can switch it on).
--
-- A gate is open only when ALL of these hold, read from the engine:
--   * Studio (RunService:IsStudio()); a live server never opens it, whatever the attribute says;
--   * EITHER an UNPUBLISHED place (GameId 0 and PlaceId 0: a place file built locally, never a
--     place that belongs to any Roblox experience),
--     OR the PRIVATE-DEV environment (PlaceConfig name "private-dev", published to ReplicatedStorage
--     attribute `SS_Environment` by Systems/PlatformSystem): a Studio session of the private-dev
--     Hub. Any other published place (production, another universe) can never open it;
--   * the place itself carries the opt-in attribute `SS_VampireTest = true` on ReplicatedStorage.
--     production-test.project.json sets it; in a private-dev Hub session the tester sets it by hand
--     (docs/testing/POST_GRADUATION_LOOP_TEST.md). default.project.json never does.
-- Nothing a client sends, no live config document and no feature flag can open it:
-- FeatureFlags.resolve forces `vampireTest` to this module's answer.

export type Request = {
	isStudio: boolean,
	gameId: number,
	placeId: number,
	attribute: boolean, -- ReplicatedStorage attribute SS_VampireTest == true
	environment: string?, -- PlaceConfig environment name (ReplicatedStorage SS_Environment)
}

local DevTestGate = {}

DevTestGate.VAMPIRE_FLAG = "vampireTest"
DevTestGate.VAMPIRE_ATTRIBUTE = "SS_VampireTest"
DevTestGate.ENVIRONMENT_ATTRIBUTE = "SS_Environment"
DevTestGate.PRIVATE_DEV = "private-dev"
-- The Mummy (docs/art/mummy/mummy-review.md) has its OWN gate and its OWN opt-in attribute (its
-- Tangle Wrap is implemented gameplay, not a preview). Only production-test.project.json sets
-- `SS_MummyTest`, so the gate is closed in every other place.
DevTestGate.MUMMY_FLAG = "mummyTest"
DevTestGate.MUMMY_ATTRIBUTE = "SS_MummyTest"
-- The launch monsters being wired for the production-test place (Patchwork first, then Slime,
-- Scarecrow, Gargoyle; docs/art/launch-monsters/LAUNCH_MONSTER_TEST_WIRING.md) share ONE gate and
-- ONE opt-in attribute: they use the same draft-template mount, the same skin/clip pipeline and the
-- same owner approval, so a per-monster flag would only multiply project-file edits. The rule is
-- the Vampire's. production-test.project.json sets `SS_LaunchMonsterTest`; nothing else does.
DevTestGate.LAUNCH_FLAG = "launchMonsterTest"
DevTestGate.LAUNCH_ATTRIBUTE = "SS_LaunchMonsterTest"

-- Pure rule (headless-tested).
function DevTestGate.allowed(request: Request): boolean
	if not request.isStudio or request.attribute ~= true then
		return false
	end
	local unpublished = request.gameId == 0 and request.placeId == 0
	return unpublished or request.environment == DevTestGate.PRIVATE_DEV
end

local function readRequest(attributeName: string): (Request, boolean)
	local ok, request = pcall(function(): Request
		local gameId: any = game.GameId
		local placeId: any = game.PlaceId
		local storage = game:GetService("ReplicatedStorage")
		local attribute: any = storage:GetAttribute(attributeName)
		local environment: any = storage:GetAttribute(DevTestGate.ENVIRONMENT_ATTRIBUTE)
		return {
			isStudio = game:GetService("RunService"):IsStudio() == true,
			gameId = if typeof(gameId) == "number" then gameId else -1,
			placeId = if typeof(placeId) == "number" then placeId else -1,
			attribute = attribute == true,
			environment = if typeof(environment) == "string" then environment else nil,
		}
	end)
	if ok then
		return request, true
	end
	return { isStudio = false, gameId = -1, placeId = -1, attribute = false }, false
end

local cached: boolean? = nil
local headlessOverride: boolean? = nil

-- TEST SEAM for the headless specs only: they have no engine, so they cannot open the gate by
-- attribute. The override is honoured ONLY when the engine cannot be read (a real Roblox server or
-- client always can), so it can never open the gate in any real place.
function DevTestGate.setHeadlessOverride(value: boolean?)
	headlessOverride = value
end

-- Whether the Vampire test gate is open in THIS place. A live server computes it once (it can
-- never open). In Studio the answer is read each time, because the opt-in attribute and the
-- environment attribute are set by hand or by a server script after modules first load.
function DevTestGate.vampireTest(): boolean
	local value = cached
	if headlessOverride ~= nil then
		local _, engine = readRequest(DevTestGate.VAMPIRE_ATTRIBUTE)
		if not engine then
			return headlessOverride
		end
	end
	if value == nil then
		local request = readRequest(DevTestGate.VAMPIRE_ATTRIBUTE)
		value = DevTestGate.allowed(request)
		if not request.isStudio then
			cached = value
		end
	end
	return value == true
end

-- Whether the Mummy test gate is open in THIS place: the Vampire's rule over the Mummy's own
-- attribute. Fails closed (an unreadable engine, a live server, no attribute).
local mummyCached: boolean? = nil
local mummyOverride: boolean? = nil

-- TEST SEAM (headless only, like setHeadlessOverride): honoured only when the engine cannot be read.
function DevTestGate.setMummyHeadlessOverride(value: boolean?)
	mummyOverride = value
end

function DevTestGate.mummyTest(): boolean
	if mummyOverride ~= nil then
		local _, engine = readRequest(DevTestGate.MUMMY_ATTRIBUTE)
		if not engine then
			return mummyOverride
		end
	end
	local value = mummyCached
	if value == nil then
		local request = readRequest(DevTestGate.MUMMY_ATTRIBUTE)
		value = DevTestGate.allowed(request)
		if not request.isStudio then
			mummyCached = value
		end
	end
	return value == true
end

-- Whether the launch-monster test gate is open in THIS place: the Vampire's rule over its own
-- attribute. Fails closed (an unreadable engine, a live server, no attribute).
local launchCached: boolean? = nil
local launchOverride: boolean? = nil

-- TEST SEAM (headless only, like setHeadlessOverride): honoured only when the engine cannot be read.
function DevTestGate.setLaunchHeadlessOverride(value: boolean?)
	launchOverride = value
end

function DevTestGate.launchMonsterTest(): boolean
	if launchOverride ~= nil then
		local _, engine = readRequest(DevTestGate.LAUNCH_ATTRIBUTE)
		if not engine then
			return launchOverride
		end
	end
	local value = launchCached
	if value == nil then
		local request = readRequest(DevTestGate.LAUNCH_ATTRIBUTE)
		value = DevTestGate.allowed(request)
		if not request.isStudio then
			launchCached = value
		end
	end
	return value == true
end

-- Whether a catalog entry gated by `flag` may be offered here. Flags this module does not gate are
-- always open (the catalog `featureFlag` mechanism and live config still apply to them).
function DevTestGate.open(flag: string?): boolean
	if flag == DevTestGate.VAMPIRE_FLAG then
		return DevTestGate.vampireTest()
	end
	if flag == DevTestGate.MUMMY_FLAG then
		return DevTestGate.mummyTest()
	end
	if flag == DevTestGate.LAUNCH_FLAG then
		return DevTestGate.launchMonsterTest()
	end
	return true
end

return table.freeze(DevTestGate)
