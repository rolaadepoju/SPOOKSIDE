--!strict
-- DEV ONLY: `/spk tutorial-status`, `/spk tutorial-reset` and `/spk tutorial-complete`
-- (Systems/DevInspectorSystem) for testing The First Knock (docs/tutorial/THE_FIRST_KNOCK.md).
-- Only the speaker's own profile; no command takes an argument.
--
--   tutorial-status    read-only: the Onboarding facts (versions, first monster, grandfathered)
--   tutorial-reset     makes the profile tutorial-incomplete again (Onboarding.devReset: the
--                      versions back to 0, the first-monster record and the tutorial:v1 ledger key
--                      removed), so the next join routes to The First Knock and its reward can be
--                      tested again. Coins and XP already paid are NOT taken back.
--   tutorial-complete  marks the tutorial complete WITHOUT paying the reward (routing tests).
--
-- The two that change the profile are refused unless:
--   * a live server of the private RolaWorks dev universe 10770745836, profiles in exactly the
--     `dev` scope, and the speaker on DevTestProfile.DEVELOPERS; or
--   * Studio with session-memory profiles, or the ISOLATED Studio scope (never holds live data).
-- The change goes through the owned session (port update) and a durable commit, and every changed
-- field is written to the server log.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Onboarding = require(ReplicatedStorage.Shared.Onboarding.Onboarding)
local DevTestProfile = require(script.Parent.DevTestProfile)

export type Action = "status" | "reset" | "complete"

export type Deps = {
	studio: boolean,
	gameId: number,
	storeName: string, -- ProfileService.adapterName()
	port: DevTestProfile.Port,
	log: (line: string) -> (),
	now: number,
}

export type Result = {
	ok: boolean,
	code: string, -- shown | reset | completed | alreadyComplete | commitFailed | a REASONS key
	message: string, -- the full server-log line
	summary: string, -- short text for the developer's screen
}

local DevTutorialProfile = {}

DevTutorialProfile.COMMANDS = table.freeze({
	["tutorial-status"] = "status",
	["tutorial-reset"] = "reset",
	["tutorial-complete"] = "complete",
} :: { [string]: Action })

DevTutorialProfile.REASONS = table.freeze({
	studioDurable = "in Studio only with session-memory profiles",
	wrongUniverse = "not available in this experience",
	wrongStore = "this server does not use the dev profile scope",
	notAllowListed = "not allowed for this account",
	profileNotReady = "your profile is still loading",
	readOnly = "your profile is read-only on this server",
	notWritable = "this server does not own your profile",
})

-- Why a profile-changing command may not run for `userId` here; nil when it may.
function DevTutorialProfile.refusal(deps: Deps, userId: number): string?
	if deps.studio then
		return if DevTestProfile.studioStoreAllowed(deps.storeName) then nil else "studioDurable"
	end
	if deps.gameId ~= DevTestProfile.UNIVERSE_ID then
		return "wrongUniverse"
	end
	if deps.storeName ~= DevTestProfile.STORE_NAME then
		return "wrongStore"
	end
	if DevTestProfile.DEVELOPERS[userId] ~= true then
		return "notAllowListed"
	end
	return nil
end

function DevTutorialProfile.statusLine(profile: any): string
	local status = Onboarding.status(profile)
	return string.format(
		"TUTORIAL v%d: completed v%d · reward v%d · first monster %s · %s%s",
		Onboarding.CURRENT_TUTORIAL_VERSION,
		status.versionCompleted,
		status.rewardVersionClaimed,
		status.firstMonster or "none",
		if status.needsTutorial then "routes to The First Knock" else "done",
		if status.grandfathered then " · grandfathered" else ""
	)
end

function DevTutorialProfile.run(deps: Deps, userId: number, action: Action): Result
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line = string.format("[DevTest] tutorial-%s for %d: %s", action, userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			string.format(
				"TUTORIAL %s REFUSED: %s. Nothing changed.",
				string.upper(action),
				DevTutorialProfile.REASONS[code]
			)
		)
	end
	local profile, readOnly = deps.port.get(userId)
	if profile == nil then
		return refuse("profileNotReady")
	end
	if action == "status" then
		local line = DevTutorialProfile.statusLine(profile)
		return finish(true, "shown", line, line)
	end
	local refused = DevTutorialProfile.refusal(deps, userId)
	if refused then
		return refuse(refused)
	end
	if readOnly then
		return refuse("readOnly")
	end
	local changes: { string } = {}
	local updated = deps.port.update(userId, function(live)
		if action == "reset" then
			changes = Onboarding.devReset(live)
		elseif Onboarding.devComplete(live, deps.now) then
			changes = {
				string.format(
					"TutorialVersionCompleted → %d",
					Onboarding.CURRENT_TUTORIAL_VERSION
				),
			}
		end
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	local described = if #changes > 0 then table.concat(changes, ", ") else "nothing to change"
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			described .. "; NOT saved yet, run the command again",
			"TUTORIAL " .. string.upper(action) .. " NOT SAVED YET. Run it again."
		)
	end
	if action == "complete" and #changes == 0 then
		return finish(
			true,
			"alreadyComplete",
			"already complete; saved",
			"TUTORIAL ALREADY COMPLETE. Nothing changed."
		)
	end
	return finish(
		true,
		if action == "reset" then "reset" else "completed",
		described .. "; saved (durable)",
		if action == "reset"
			then "TUTORIAL RESET (coins/XP kept) — LEAVE AND REJOIN"
			else "TUTORIAL MARKED COMPLETE (NO REWARD) — LEAVE AND REJOIN"
	)
end

return table.freeze(DevTutorialProfile)
