--!strict
-- The per-mode platform registry stays consistent with the catalogs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Expect = require(script.Parent.Expect)

local ChallengeEvents = require(Shared.Challenges.ChallengeEvents)
local CustomGameCode = require(Shared.CustomGames.CustomGameCode)
local ModeCatalog = require(Shared.Modes.ModeCatalog)
local ModePlatform = require(Shared.Modes.ModePlatform)

return {
	["every catalog mode has exactly one platform entry"] = function()
		for _, mode in ModeCatalog.all() do
			Expect.truthy(ModePlatform.get(mode.id), mode.id)
		end
		Expect.equal(#ModePlatform.all(), #ModeCatalog.all())
	end,

	["entries are internally valid"] = function()
		for _, def in ModePlatform.all() do
			local mode = ModeCatalog.get(def.modeId) :: ModeCatalog.ModeDef
			Expect.equal(
				CustomGameCode.normalize(def.codePrefix .. "-2345"),
				def.codePrefix .. "-2345",
				def.modeId
			)
			for _, range in { def.custom.roundTime, def.custom.scoreTarget } do
				Expect.truthy(range.min <= range.default and range.default <= range.max, def.modeId)
			end
			for _, counter in def.counters do
				if counter.challengeEvent then
					Expect.truthy(ChallengeEvents.isEvent(counter.challengeEvent), counter.key)
				end
			end
			for _, rule in def.markers do
				if rule.perTeam then
					Expect.truthy(mode.teamCount > 0, def.modeId .. " per-team markers need teams")
				end
			end
			Expect.equal(def.resultKind == "teamScore", mode.teamCount > 0, def.modeId)
		end
		Expect.equal(ModePlatform.challengeEventFor("capture_the_pumpkin", "captures"), "Capture")
		Expect.equal(ModePlatform.challengeEventFor("keep_the_pumpkin", "captures"), nil)
	end,
}
