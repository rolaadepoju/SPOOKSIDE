--!strict
-- The Discord message for a feedback report (Platform/FeedbackDiscord): readable fields, the
-- environment named for a developer, player text neutralised, mentions off, and nothing secret
-- or private in it.
local Platform = game:GetService("ServerScriptService").Server.Platform
local Expect = require(script.Parent.Expect)

local FeedbackDiscord = require(Platform.FeedbackDiscord)

local function report(over: { [string]: any }?): { [string]: any }
	local base: { [string]: any } = {
		reportId = "SPK-FB-ABC234",
		category = "bug",
		categoryLabel = "Bug",
		message = "The pumpkin fell through @everyone ```the floor```",
		context = {
			userId = 1400765970,
			username = "immaNickuh",
			displayName = "immaNickuh",
			level = 5,
			build = "place v41",
			placeId = 138850929679441,
			placeRole = "Hub",
			environment = "production",
			jobId = "0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0",
			modeId = "keep_the_pumpkin",
			mapId = "crooked_suburb",
			phase = "Live",
			submittedAt = 1792627200,
		},
		hints = { input = "keyboard", platform = "desktop" },
	}
	for key, value in over or {} do
		base[key] = value
	end
	return base
end

local function fieldValue(payload: any, name: string): string?
	for _, f in payload.embeds[1].fields do
		if f.name == name then
			return f.value
		end
	end
	return nil
end

return {
	["one embed with the category, environment and report id in the title"] = function()
		local payload = FeedbackDiscord.payload(report())
		Expect.equal(#payload.embeds, 1)
		Expect.equal(payload.embeds[1].title, "[Bug] SPK-FB-ABC234 · PRODUCTION")
		Expect.equal(payload.username, "SPOOKSIDE Feedback")
		Expect.deepEqual(payload.allowed_mentions, { parse = {} })
		Expect.equal(fieldValue(payload, "Environment"), "PRODUCTION")
		Expect.equal(fieldValue(payload, "Category"), "Bug")
	end,

	["DEV and Studio servers are named as such"] = function()
		local dev = report()
		dev.context.environment = "private-test"
		Expect.equal(fieldValue(FeedbackDiscord.payload(dev), "Environment"), "DEV")
		local studio = report()
		studio.context.environment = "studio"
		Expect.equal(fieldValue(FeedbackDiscord.payload(studio), "Environment"), "STUDIO")
	end,

	["the player, place, build, device, time and a short server id are readable fields"] = function()
		local payload = FeedbackDiscord.payload(report())
		Expect.equal(fieldValue(payload, "Player"), "`immaNickuh` (`immaNickuh`) · 1400765970")
		Expect.equal(fieldValue(payload, "Place"), "`Hub` 138850929679441")
		Expect.equal(fieldValue(payload, "Build"), "`place v41`")
		Expect.equal(fieldValue(payload, "Device (client-reported)"), "`keyboard` · `desktop`")
		Expect.equal(
			fieldValue(payload, "Submitted (UTC)"),
			"2026-10-22 00:00:00 · <t:1792627200:R>"
		)
		Expect.equal(fieldValue(payload, "Server"), "`0f1e2d3c`", "only the first 8 of the JobId")
	end,

	["player text cannot mention anyone or break out of its code block"] = function()
		local payload = FeedbackDiscord.payload(report())
		local description = payload.embeds[1].description
		Expect.falsy(string.find(description, "@everyone", 1, true), "mention broken")
		Expect.equal(string.sub(description, 1, 4), "```\n")
		Expect.equal(select(2, string.gsub(description, "```", "")), 2, "only our own fences")
	end,

	["absent facts read as a dash, never nil or an error"] = function()
		local bare = report({ hints = {} })
		bare.context.jobId = ""
		bare.context.modeId = nil
		local payload = FeedbackDiscord.payload(bare)
		Expect.equal(fieldValue(payload, "Server"), "—")
		Expect.equal(fieldValue(payload, "Device (client-reported)"), "— · —")
	end,

	["nothing but the report's own fields: no URL, token, address or access code"] = function()
		local payload = FeedbackDiscord.payload(report())
		local function walk(value: any)
			if typeof(value) == "table" then
				for key, inner in value do
					Expect.falsy(
						string.find(string.lower(tostring(key)), "url", 1, true),
						"no url keys"
					)
					walk(inner)
				end
			elseif typeof(value) == "string" then
				Expect.falsy(string.find(value, "discord.com/api", 1, true))
				Expect.falsy(string.find(value, "http", 1, true))
			end
		end
		walk(payload)
	end,
}
