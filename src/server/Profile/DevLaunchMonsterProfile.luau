--!strict
-- DEV ONLY: `/spk test-launch-monsters` (Systems/DevInspectorSystem) lets the speaker's own profile
-- OWN every Coin monster except the Vampire (Mummy, Patchwork, Scarecrow, Gargoyle, Slime; the
-- Vampire has `/spk test-vampire`), so they can be picked without spending Coins. The monsters are
-- live in every build; only this shortcut is gated. The same refusals as `/spk test-vampire`:
--   * the launch-monster test gate must be open (Flags/DevTestGate `launchMonsterTest`, opened by
--     production-test.project.json); and
--   * Studio with session-memory profiles only: nothing is ever durable.
-- Only Inventory.Monsters and Roster.Unlocked change, through the owned session (port update).
-- Buying through the store at the existing launch price is the other way to own them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DevTestGate = require(ReplicatedStorage.Shared.Flags.DevTestGate)
local LaunchCatalogPricing = require(ReplicatedStorage.Shared.Economy.LaunchCatalogPricing)
local DevTestProfile = require(script.Parent.DevTestProfile)
local DevVampireProfile = require(script.Parent.DevVampireProfile)

export type Deps = {
	studio: boolean,
	gate: boolean, -- DevTestGate.launchMonsterTest()
	storeName: string, -- ProfileService.adapterName()
	port: DevTestProfile.Port,
	log: (line: string) -> (),
}

export type Result = {
	ok: boolean,
	code: string, -- granted | alreadyOwned | a REASONS key
	message: string,
	summary: string,
	granted: { string },
}

local DevLaunchMonsterProfile = {}

DevLaunchMonsterProfile.COMMAND = "test-launch-monsters"
DevLaunchMonsterProfile.SOURCE = "dev"

DevLaunchMonsterProfile.REASONS = table.freeze({
	gateClosed = "the launch-monster test gate is closed in this place",
	studioOnly = "only in Studio with session-memory profiles",
	profileNotReady = "your profile is still loading",
	readOnly = "your profile is read-only on this server",
	notWritable = "this server does not own your profile",
})

-- The catalog ids this command grants: the Coin monsters (Economy/LaunchCatalogPricing) but the
-- Vampire, which keeps its own command.
function DevLaunchMonsterProfile.monsters(): { string }
	local ids = {}
	for _, id in LaunchCatalogPricing.COIN_MONSTERS do
		if id ~= DevVampireProfile.MONSTER then
			table.insert(ids, id)
		end
	end
	return ids
end

function DevLaunchMonsterProfile.refusal(deps: Deps): string?
	if not deps.gate then
		return "gateClosed"
	end
	if not deps.studio or deps.storeName ~= "memory" then
		return "studioOnly"
	end
	return nil
end

function DevLaunchMonsterProfile.gate(): boolean
	return DevTestGate.launchMonsterTest()
end

function DevLaunchMonsterProfile.run(deps: Deps, userId: number): Result
	local function finish(
		ok: boolean,
		code: string,
		message: string,
		summary: string,
		granted: { string }
	): Result
		local line = string.format("[DevTest] test-launch-monsters for %d: %s", userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary, granted = granted }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			string.format(
				"LAUNCH MONSTERS REFUSED: %s. Nothing changed.",
				DevLaunchMonsterProfile.REASONS[code] or code
			),
			{}
		)
	end
	local refused = DevLaunchMonsterProfile.refusal(deps)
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
	local missing = {}
	for _, id in DevLaunchMonsterProfile.monsters() do
		if profile.Inventory.Monsters[id] ~= true then
			table.insert(missing, id)
		end
	end
	if #missing == 0 then
		return finish(
			true,
			"alreadyOwned",
			"already owned, nothing changed",
			"THE LAUNCH MONSTERS ARE ALREADY YOURS (pick them in Monster Select or the Locker)",
			{}
		)
	end
	local updated = deps.port.update(userId, function(live)
		for _, id in missing do
			live.Inventory.Monsters[id] = true
			if live.Roster.Unlocked[id] == nil then
				live.Roster.Unlocked[id] = DevLaunchMonsterProfile.SOURCE
			end
		end
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	return finish(
		true,
		"granted",
		"granted " .. table.concat(missing, ", ") .. " (session-memory profile)",
		"LAUNCH MONSTERS ARE YOURS (test place only): "
			.. table.concat(missing, ", ")
			.. ". Pick them in Monster Select or the Locker.",
		missing
	)
end

return table.freeze(DevLaunchMonsterProfile)
