--!strict
-- DEV ONLY: `/spk test-vampire` (Systems/DevInspectorSystem) lets the speaker's own profile OWN the
-- Vampire so it can be picked in Monster Select and the Locker of the production-test place
-- (docs/art/vampire/vampire-production.md). It works nowhere else:
--   * the Vampire test gate must be open (Flags/DevTestGate: Studio, an unpublished place that
--     carries the SS_VampireTest opt-in); and
--   * Studio with session-memory profiles only: nothing is ever durable, so a real player's saved
--     data can never receive the Vampire.
-- Only Inventory.Monsters and Roster.Unlocked change, through the owned session (port update).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DevTestGate = require(ReplicatedStorage.Shared.Flags.DevTestGate)
local DevTestProfile = require(script.Parent.DevTestProfile)

export type Deps = {
	studio: boolean,
	gate: boolean, -- DevTestGate.vampireTest()
	storeName: string, -- ProfileService.adapterName()
	port: DevTestProfile.Port,
	log: (line: string) -> (),
}

export type Result = {
	ok: boolean,
	code: string, -- granted | alreadyOwned | a REASONS key
	message: string, -- the full line written to the server log
	summary: string, -- short text for the developer's screen
}

local DevVampireProfile = {}

DevVampireProfile.COMMAND = "test-vampire"
DevVampireProfile.MONSTER = "vampire"
DevVampireProfile.SOURCE = "dev"
-- `/spk test-vampire-premium`: the Robux skin (Curtain Call) has no live product (productId 0), so
-- this is the only way to wear it for a Studio test. Same refusals as test-vampire.
DevVampireProfile.PREMIUM_COMMAND = "test-vampire-premium"
DevVampireProfile.PREMIUM_ITEM = "vampire_skin_premium"

DevVampireProfile.REASONS = table.freeze({
	gateClosed = "the Vampire test gate is closed in this place",
	studioOnly = "only in Studio with session-memory profiles",
	profileNotReady = "your profile is still loading",
	readOnly = "your profile is read-only on this server",
	notWritable = "this server does not own your profile",
})

-- Why the command may not run here; nil when it may.
function DevVampireProfile.refusal(deps: Deps): string?
	if not deps.gate then
		return "gateClosed"
	end
	if not deps.studio or deps.storeName ~= "memory" then
		return "studioOnly"
	end
	return nil
end

-- The production deps' gate value (kept here so the system script does not name the flag).
function DevVampireProfile.gate(): boolean
	return DevTestGate.vampireTest()
end

function DevVampireProfile.run(deps: Deps, userId: number): Result
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line = string.format("[DevTest] test-vampire for %d: %s", userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			string.format(
				"VAMPIRE REFUSED: %s. Nothing changed.",
				DevVampireProfile.REASONS[code] or code
			)
		)
	end
	local refused = DevVampireProfile.refusal(deps)
	if refused then
		return refuse(refused)
	end
	local profile, readOnly = deps.port.get(userId)
	if profile == nil then
		return refuse("profileNotReady")
	end
	if readOnly then
		return refuse("readOnly")
	end
	if profile.Inventory.Monsters[DevVampireProfile.MONSTER] == true then
		return finish(
			true,
			"alreadyOwned",
			"already owned, nothing changed",
			"THE VAMPIRE IS ALREADY YOURS (pick it in Monster Select or the Locker)"
		)
	end
	local updated = deps.port.update(userId, function(live)
		live.Inventory.Monsters[DevVampireProfile.MONSTER] = true
		if live.Roster.Unlocked[DevVampireProfile.MONSTER] == nil then
			live.Roster.Unlocked[DevVampireProfile.MONSTER] = DevVampireProfile.SOURCE
		end
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	return finish(
		true,
		"granted",
		"Vampire granted (session-memory profile)",
		"THE VAMPIRE IS YOURS (test place only). Pick it in Monster Select or the Locker."
	)
end

-- Grants the Vampire's premium skin to the speaker's session-memory profile (and the Vampire, which
-- the skin needs). Equipping stays the real `store.equip` intent.
function DevVampireProfile.runPremium(deps: Deps, userId: number): Result
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line = string.format("[DevTest] test-vampire-premium for %d: %s", userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			string.format(
				"PREMIUM SKIN REFUSED: %s. Nothing changed.",
				DevVampireProfile.REASONS[code] or code
			)
		)
	end
	local refused = DevVampireProfile.refusal(deps)
	if refused then
		return refuse(refused)
	end
	local profile, readOnly = deps.port.get(userId)
	if profile == nil then
		return refuse("profileNotReady")
	end
	if readOnly then
		return refuse("readOnly")
	end
	local updated = deps.port.update(userId, function(live)
		live.Inventory.Monsters[DevVampireProfile.MONSTER] = true
		if live.Roster.Unlocked[DevVampireProfile.MONSTER] == nil then
			live.Roster.Unlocked[DevVampireProfile.MONSTER] = DevVampireProfile.SOURCE
		end
		live.Inventory.Cosmetics[DevVampireProfile.PREMIUM_ITEM] = true
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	return finish(
		true,
		"granted",
		"Curtain Call granted (session-memory profile)",
		"CURTAIN CALL IS YOURS (test only). Equip it in the Locker or with store.equip."
	)
end

return table.freeze(DevVampireProfile)
