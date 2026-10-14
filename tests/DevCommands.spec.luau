--!strict
-- `/spk` developer command policy (Dev/DevCommands): parsing never accepts arguments (so chat text
-- can never name a user, an amount or a field), only Studio sessions and allow-listed developers in
-- the private dev universe get answers, spam is limited, and `/spk status` shows safe facts only.

local Server = game:GetService("ServerScriptService").Server
local Expect = require(script.Parent.Expect)

local DevCommands = require(Server.Dev.DevCommands)
local DevTestProfile = require(Server.Profile.DevTestProfile)

local DEVELOPER = 1400765970
local DEV_UNIVERSE = 10770745836

return {
	["parse: the two commands, help, intents; case and spacing do not matter"] = function()
		Expect.deepEqual(DevCommands.parse("/spk status"), { kind = "status" })
		Expect.deepEqual(DevCommands.parse("/SPK   Status "), { kind = "status" })
		Expect.deepEqual(DevCommands.parse("/spk test-level5"), { kind = "level5" })
		Expect.deepEqual(DevCommands.parse("/spk help"), { kind = "help", problem = "none" })
		Expect.deepEqual(DevCommands.parse("/spk short"), { kind = "short" })
		Expect.deepEqual(
			DevCommands.parse("/spk short 1"),
			{ kind = "help", problem = "malformed" },
			"the dev helper takes no duration from chat"
		)
		Expect.deepEqual(
			DevCommands.parse("/spk query.state"),
			{ kind = "intent", intent = "query.state" }
		)
	end,

	["parse: malformed and unknown commands are refused, and no command takes arguments"] = function()
		Expect.deepEqual(DevCommands.parse("/spk"), { kind = "help", problem = "empty" })
		Expect.deepEqual(DevCommands.parse("/spk foo"), { kind = "help", problem = "unknown" })
		Expect.deepEqual(
			DevCommands.parse("/spk grant.coins"),
			{ kind = "help", problem = "unknown" }
		)
		for _, text in
			{
				"/spk test-level5 1400765970", -- a target user
				"/spk test-level5 10", -- a level
				"/spk status everyone",
				"/spkstatus",
				"spk status",
				"/spk " .. string.rep("x", 80),
			}
		do
			Expect.deepEqual(
				DevCommands.parse(text),
				{ kind = "help", problem = "malformed" },
				text
			)
		end
		Expect.truthy(
			string.find(
				DevCommands.helpText({ kind = "help", problem = "unknown" }),
				"/spk status",
				1,
				true
			)
		)
		Expect.truthy(
			string.find(
				DevCommands.helpText({ kind = "help", problem = "malformed" }),
				"no arguments",
				1,
				true
			)
		)
	end,

	["mayUse: Studio, or an allow-listed developer in the private dev universe; nobody else"] = function()
		Expect.truthy(DevCommands.mayUse({ studio = true, gameId = 0, userId = -1 }))
		Expect.truthy(
			DevCommands.mayUse({ studio = false, gameId = DEV_UNIVERSE, userId = DEVELOPER })
		)
		Expect.falsy(DevCommands.mayUse({ studio = false, gameId = DEV_UNIVERSE, userId = 1 }))
		Expect.falsy(DevCommands.mayUse({ studio = false, gameId = 0, userId = DEVELOPER }))
		Expect.falsy(
			DevCommands.mayUse({ studio = false, gameId = 10769820302, userId = DEVELOPER })
		)
		Expect.equal(DEV_UNIVERSE, DevTestProfile.UNIVERSE_ID)
	end,

	["allow: one command per MIN_INTERVAL per user"] = function()
		local limiter = DevCommands.limiter()
		Expect.truthy(DevCommands.allow(limiter, 1, 100))
		Expect.falsy(DevCommands.allow(limiter, 1, 100.5), "spam is refused")
		Expect.truthy(DevCommands.allow(limiter, 2, 100.5), "per user")
		Expect.truthy(DevCommands.allow(limiter, 1, 100 + DevCommands.MIN_INTERVAL))
		DevCommands.forget(limiter, 1)
		Expect.truthy(DevCommands.allow(limiter, 1, 100 + DevCommands.MIN_INTERVAL + 0.1))
	end,

	["status: place, scope, readiness, ownership, level and graduation; nothing else"] = function()
		local ready = DevCommands.statusText({
			role = "Beginner",
			placeId = 117252960645693,
			storeName = "datastore:SpooksideProfiles/dev",
			state = "active",
			owned = true,
			level = 1,
			graduated = false,
		})
		Expect.equal(
			ready,
			"SPK STATUS: Beginner place 117252960645693 | scope dev | profile ready | owned by this server | Level 1 | graduated false"
		)
		local loading = DevCommands.statusText({
			role = nil,
			placeId = 0,
			storeName = "memory",
			state = "loading",
			owned = false,
		})
		Expect.equal(
			loading,
			"SPK STATUS: unconfigured place 0 | scope memory (session only) | profile loading | not owned by this server"
		)
		Expect.equal(DevCommands.scopeOf("datastore:SpooksideProfiles"), "production")
		Expect.equal(DevCommands.scopeOf("datastore:SpooksideProfiles/studio"), "studio")
		Expect.equal(
			DevCommands.statusText({
				role = "Hub",
				placeId = 1,
				storeName = "datastore:SpooksideProfiles/dev",
				state = nil,
				owned = false,
			}),
			"SPK STATUS: Hub place 1 | scope dev | profile not loaded | not owned by this server"
		)
	end,

	["status on a Hub adds the speaker's part in this server's Casual rotation"] = function()
		local text = DevCommands.statusText({
			role = "Hub",
			placeId = 79897567833540,
			storeName = "datastore:SpooksideProfiles/dev",
			state = "active",
			owned = true,
			level = 6,
			casual = {
				state = "playing",
				modeId = "keep_the_pumpkin",
				mapId = "crooked_suburb",
				phase = "Live",
				queuedNext = false,
			},
		})
		Expect.truthy(
			string.find(
				text,
				"Casual playing · keep_the_pumpkin on crooked_suburb · Live · next no",
				1,
				true
			)
		)
	end,
}
