--!strict
-- DEV ONLY `/spk test-level2|3|4` (Profile/DevLevelProfile): the speaker's own profile is raised
-- the way earned XP does, never lowered, only where the tutorial tools may write (Studio memory
-- profiles, or an allow-listed developer on the private dev universe's `dev` scope), and the
-- roster's unlock choice then opens by itself. `/spk test-level5` keeps its own rules.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Expect = require(script.Parent.Expect)

local MonsterRoster = require(ReplicatedStorage.Shared.Meta.MonsterRoster)
local Onboarding = require(ReplicatedStorage.Shared.Onboarding.Onboarding)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
local Server = ServerScriptService.Server
local DevCommands = require(Server.Dev.DevCommands)
local DevLevelProfile = require(Server.Profile.DevLevelProfile)
local DevTestProfile = require(Server.Profile.DevTestProfile)

local DEVELOPER = 1400765970

local function port(profile: any, readOnly: boolean?)
	local self: any = { commits = 0, failCommit = false }
	self.get = function(_userId: number)
		return profile, readOnly == true
	end
	self.update = function(_userId: number, mutate: (any) -> any)
		if readOnly then
			return false, nil
		end
		return true, mutate(profile)
	end
	self.commit = function(_userId: number)
		if self.failCommit then
			return false
		end
		self.commits += 1
		return true
	end
	return self
end

local function deps(target: any, overrides: { [string]: any }?): DevLevelProfile.Deps
	local out: any = {
		studio = true,
		gameId = 0,
		storeName = "memory",
		port = target,
		log = function() end,
	}
	for key, value in overrides or {} do
		out[key] = value
	end
	return out
end

local function newcomer(): any
	local profile: any = ProfileSchema.default()
	Onboarding.chooseFirstMonster(profile, "ghost")
	return profile
end

return {
	["parse: test-level2, 3 and 4 are their own commands; test-level5 is unchanged"] = function()
		Expect.deepEqual(DevCommands.parse("/spk test-level2"), { kind = "level", level = 2 })
		Expect.deepEqual(DevCommands.parse("/spk TEST-LEVEL3"), { kind = "level", level = 3 })
		Expect.deepEqual(DevCommands.parse("/spk test-level4"), { kind = "level", level = 4 })
		Expect.deepEqual(DevCommands.parse("/spk test-level5"), { kind = "level5" })
		Expect.deepEqual(
			DevCommands.parse("/spk test-level2 99"),
			{ kind = "help", problem = "malformed" },
			"no level or user argument, ever"
		)
		Expect.deepEqual(
			DevCommands.parse("/spk test-level6"),
			{ kind = "help", problem = "unknown" }
		)
		for _, word in
			{ "status", "short", "test-level2", "test-level3", "test-level4", "test-level5" }
		do
			Expect.truthy(string.find(DevCommands.HELP, "/spk " .. word, 1, true), word)
		end
		Expect.truthy(string.find(DevCommands.HELP, "/spk tutorial-status", 1, true))
		Expect.truthy(string.find(DevCommands.HELP, "/spk tutorial-reset", 1, true))
	end,

	["raises the speaker's own profile like earned XP; the choice then opens"] = function()
		local profile = newcomer()
		local target = port(profile)
		local result = DevLevelProfile.run(deps(target), DEVELOPER, 2)
		Expect.truthy(result.ok, result.message)
		Expect.equal(result.code, "raised")
		Expect.equal(profile.Progression.Level, 2)
		Expect.equal(profile.Progression.LifetimeXP, 300)
		Expect.equal(target.commits, 1)
		Expect.equal((MonsterRoster.pending(profile) :: any).key, "level2")
		Expect.truthy(string.find(result.summary, "level2 choice open", 1, true))
		local level3 = DevLevelProfile.run(deps(target), DEVELOPER, 3)
		Expect.equal(profile.Progression.Level, 3)
		Expect.equal(level3.code, "raised")
		-- Never lowers.
		local again = DevLevelProfile.run(deps(target), DEVELOPER, 2)
		Expect.equal(again.code, "alreadyThere")
		Expect.equal(profile.Progression.Level, 3)
		-- The same raise test-level5 uses.
		local twin = newcomer()
		DevTestProfile.raiseTo(twin, 3)
		Expect.deepEqual(twin.Progression, profile.Progression)
	end,

	["refused outside Studio memory profiles or the private dev scope; nothing changes"] = function()
		for _, case in
			{
				{
					overrides = { storeName = "datastore:SpooksideProfiles/dev" },
					code = "studioDurable",
				},
				{ overrides = { studio = false, gameId = 1 }, code = "wrongUniverse" },
				{
					overrides = { studio = false, gameId = DevTestProfile.UNIVERSE_ID },
					code = "wrongStore",
				},
			} :: { any }
		do
			local profile = newcomer()
			local result = DevLevelProfile.run(deps(port(profile), case.overrides), DEVELOPER, 4)
			Expect.falsy(result.ok)
			Expect.equal(result.code, case.code)
			Expect.equal(profile.Progression.Level, 1)
		end
		local live = {
			studio = false,
			gameId = DevTestProfile.UNIVERSE_ID,
			storeName = DevTestProfile.STORE_NAME,
		}
		local stranger = newcomer()
		Expect.equal(DevLevelProfile.run(deps(port(stranger), live), 77, 4).code, "notAllowListed")
		local allowed = newcomer()
		Expect.truthy(DevLevelProfile.run(deps(port(allowed), live), DEVELOPER, 4).ok)
		local readOnly = newcomer()
		Expect.equal(DevLevelProfile.run(deps(port(readOnly, true)), DEVELOPER, 2).code, "readOnly")
		local failing = port(newcomer())
		failing.failCommit = true
		Expect.equal(DevLevelProfile.run(deps(failing), DEVELOPER, 2).code, "commitFailed")
	end,

	["/spk status shows the roster"] = function()
		local profile = newcomer()
		local line = DevLevelProfile.rosterLine(profile)
		Expect.equal(line, "roster 1/4 (ghost)")
		local text = DevCommands.statusText({
			role = "Beginner",
			placeId = 1,
			storeName = "memory",
			state = "active",
			owned = true,
			level = 1,
			graduated = false,
			roster = line,
		})
		Expect.truthy(string.find(text, "roster 1/4 (ghost)", 1, true))
	end,
}
