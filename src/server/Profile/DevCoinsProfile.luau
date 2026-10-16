--!strict
-- DEV ONLY: `/spk test-coins <n>` (Systems/DevInspectorSystem) sets the speaker's own Coin balance
-- to exactly `n`, so the 599 / 600 Coin boundary of the Vampire purchase can be tested
-- (docs/testing/POST_GRADUATION_LOOP_TEST.md). It is the only `/spk` command with an argument, and
-- the argument is one whole number in [0, MAX_COINS] parsed by Dev/DevCommands: no user, field or
-- other amount can be named.
--
-- Guards are exactly the other dev profile tools' (DevTestProfile.refusal): Studio with a
-- session-memory or isolated-scope profile, or the private dev universe's `dev` store for an
-- allow-listed developer on a live server; the server must own the profile's session. Only
-- Wallet.Coins changes; the change is reported done only once the commit returned true.

local DevTestProfile = require(script.Parent.DevTestProfile)

export type Deps = DevTestProfile.Deps

export type Result = DevTestProfile.Result

local DevCoinsProfile = {}

DevCoinsProfile.COMMAND = "test-coins"
DevCoinsProfile.MAX_COINS = 100_000 -- TUNABLE: above any sensible test balance

-- Whether `amount` is a legal argument (a whole number in range). Pure.
function DevCoinsProfile.validAmount(amount: any): boolean
	return typeof(amount) == "number"
		and amount == math.floor(amount)
		and amount >= 0
		and amount <= DevCoinsProfile.MAX_COINS
end

function DevCoinsProfile.run(deps: Deps, userId: number, amount: number): Result
	local function finish(ok: boolean, code: string, message: string, summary: string): Result
		local line =
			string.format("[DevTest] %s for %d: %s", DevCoinsProfile.COMMAND, userId, message)
		deps.log(line)
		return { ok = ok, code = code, message = line, summary = summary }
	end
	local function refuse(code: string): Result
		return finish(
			false,
			code,
			"refused (" .. code .. "); nothing changed",
			"COINS REFUSED: "
				.. (DevTestProfile.REASONS :: { [string]: string })[code]
				.. ". Nothing changed."
		)
	end
	if not DevCoinsProfile.validAmount(amount) then
		return finish(
			false,
			"badAmount",
			"refused (badAmount); nothing changed",
			string.format(
				"COINS REFUSED: use a whole number from 0 to %d. Nothing changed.",
				DevCoinsProfile.MAX_COINS
			)
		)
	end
	local refused = DevTestProfile.refusal(deps, userId)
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
	local before = profile.Wallet.Coins
	local updated = deps.port.update(userId, function(live)
		live.Wallet.Coins = amount
		return nil
	end)
	if not updated then
		return refuse("notWritable")
	end
	local change = string.format("Wallet.Coins %d -> %d; nothing else changed", before, amount)
	if not deps.port.commit(userId) then
		return finish(
			false,
			"commitFailed",
			change .. "; NOT saved yet (storage did not confirm the write)",
			string.format("COINS SET TO %d BUT NOT SAVED YET. Run the command again.", amount)
		)
	end
	return finish(
		true,
		"set",
		change .. "; saved",
		string.format("COINS SET TO %d (was %d)", amount, before)
	)
end

return table.freeze(DevCoinsProfile)
