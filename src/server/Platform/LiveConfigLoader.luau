--!strict
-- Loads live config overrides from a server-only source (a DataStore key in Roblox, edited by
-- the developer; no external service). The document is versioned:
--
--   { version = 3, flags = { ranked = false }, settings = { ["ranked.minLevel"] = 12 },
--     events = { "halloween_2026" } }
--
-- Every field is validated by LiveConfig.resolve; anything wrong is dropped and reported. If the
-- source is unavailable or the document is malformed, the compiled safe defaults apply. Clients
-- never write config; they receive LiveConfig.clientView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LiveConfig = require(ReplicatedStorage.Shared.Flags.LiveConfig)
local Ports = require(script.Parent.Ports)

export type Loaded = {
	config: LiveConfig.Config,
	version: number, -- 0 = compiled defaults
	source: "remote" | "defaults",
	problems: { string },
}

local LiveConfigLoader = {}

function LiveConfigLoader.parse(raw: unknown): Loaded
	if typeof(raw) ~= "table" then
		return {
			config = LiveConfig.default(),
			version = 0,
			source = "defaults",
			problems = { "no config document" },
		}
	end
	local doc = raw :: { [any]: any }
	local version = doc.version
	if typeof(version) ~= "number" or version < 1 or math.floor(version) ~= version then
		return {
			config = LiveConfig.default(),
			version = 0,
			source = "defaults",
			problems = { "missing or bad version" },
		}
	end
	local problems = {}
	local function tableOrNil(value: any, name: string): any
		if value == nil or typeof(value) == "table" then
			return value
		end
		table.insert(problems, name .. " must be a table")
		return nil
	end
	local config, resolveProblems = LiveConfig.resolve(
		tableOrNil(doc.flags, "flags"),
		tableOrNil(doc.settings, "settings"),
		tableOrNil(doc.events, "events")
	)
	for _, problem in resolveProblems do
		table.insert(problems, problem)
	end
	return { config = config, version = version, source = "remote", problems = problems }
end

function LiveConfigLoader.load(source: Ports.ConfigSource, previous: Loaded?): Loaded
	local ok, raw = source.load()
	local loaded = if ok
		then LiveConfigLoader.parse(raw)
		else {
			config = LiveConfig.default(),
			version = 0,
			source = "defaults" :: "defaults",
			problems = { "config source unavailable" },
		}
	if loaded.source == "defaults" and previous then
		-- A transient read failure must not undo a launch or reopen an expired reward window.
		return {
			config = previous.config,
			version = previous.version,
			source = previous.source,
			problems = loaded.problems,
		}
	end
	return loaded
end

return table.freeze(LiveConfigLoader)
