--!strict
-- DEV ONLY: `/spk test-ranked-ready` (Systems/DevInspectorSystem) makes the speaker's own profile
-- pass the Ranked unlock (Routing/RankedEligibility) so one developer can live-test Ranked in the
-- private dev universe: the account level is raised to the unlock level the way earned XP does
-- (DevTestProfile.raiseTo, never lowered), the tutorial is marked done, and the official Casual
-- match count is raised to the unlock minimum (never lowered). Nothing Ranked itself changes: the
-- rating, placements and season stay as they are. No argument; only the speaker's own profile.
--
-- Refused exactly like the tutorial tools (DevTutorialProfile.refusal): only on a live server of
-- the private RolaWorks dev universe with profiles in the `dev` scope and an allow-listed
-- developer, or in Studio with session-memory profiles. Never in production.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local LiveConfig = require(Shared.Flags.LiveConfig)
local RankedEligibility = require(Shared.Routing.RankedEligibility)
local DevTestProfile = require(script.Parent.DevTestProfile)
local DevTutorialProfile = require(script.Parent.DevTutorialProfile)

export type Deps = {
	studio: boolean,
	gameId: number,
	storeName: string, -- ProfileService.adapterName()
	port: DevTestProfile.Port,
	live: LiveConfig.Config?, -- this server's live config (the unlock thresholds); default if nil
	log: (line: string) -> (),
}

export type Result = {
	ok: boolean,
	code: string, -- ready | alreadyReady | commitFailed | a REASONS key
	message: string, -- the full server-log line
	summary: string, -- short text for the developer's screen
}

local DevRankedProfile = {}

DevRankedProfile.COMMAND = "test-ranked-ready"
DevRankedProfile.REASONS = DevTutorialProfile.REASONS

-- Raises `profile` to the Ranked unlock under `config`. Returns what moved (nil = nothing).
function DevRankedProfile.makeReady(profile: any, config: LiveConfig.Config): { string }?
	local rules = config.settings.ranked
	local changed: { string } = {}
	local before = profile.Progression.Level
	if DevTestProfile.raiseTo(profile, rules.minLevel) > 0 then
		table.insert(changed, string.format("level %d -> %d", before, profile.Progression.Level))
	end
	if not profile.Tutorial.Completed then
		profile.Tutorial.Completed = true
		table.insert(changed, "tutorial done")
	end
	local matches = profile.CasualStats.Matches
	if matches < rules.minCasualMatches then
		profile.CasualStats.Matches = rules.minCasualMatches
		table.insert(
			changed,
			string.format("casual matches %d -> %d", matches, rules.minCasualMatches)
		)
	end
	return if #changed > 0 then changed else nil
end

function DevRankedProfile.run(deps: Deps, userId: number): Result
	local config = deps.live or LiveConfig.default()
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line =
			string.format("[DevTest] %s for %d: %s", DevRankedProfile.COMMAND, userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			"RANKED READY REFUSED: "
				.. (DevRankedProfile.REASONS[code] or code)
				.. ". Nothing changed."
		)
	end
	local profile, readOnly = deps.port.get(userId)
	if profile == nil then
		return refuse("profileNotReady")
	end
	local refused = DevTutorialProfile.refusal({
		studio = deps.studio,
		gameId = deps.gameId,
		storeName = deps.storeName,
		port = deps.port,
		log = deps.log,
		now = 0,
	}, userId)
	if refused then
		return refuse(refused)
	end
	if readOnly then
		return refuse("readOnly")
	end
	local changed: { string }? = nil
	local updated = deps.port.update(userId, function(live)
		changed = DevRankedProfile.makeReady(live, config)
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	local eligibility = RankedEligibility.check(profile, false, config)
	local status = if eligibility.eligible
		then "Ranked unlocked"
		else "still locked: " .. table.concat(eligibility.failed, ", ")
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			"NOT saved yet, run it again",
			"RANKED READY NOT SAVED YET. Run /spk " .. DevRankedProfile.COMMAND .. " again."
		)
	end
	local moved = changed :: { string }?
	if moved then
		return finish(
			true,
			"ready",
			table.concat(moved, "; ") .. "; " .. status .. "; saved (durable)",
			"RANKED READY SAVED · " .. table.concat(moved, " · ") .. " · " .. status
		)
	end
	return finish(
		true,
		"alreadyReady",
		"nothing to change; " .. status,
		"ALREADY RANKED READY, NOTHING CHANGED · " .. status
	)
end

return table.freeze(DevRankedProfile)
