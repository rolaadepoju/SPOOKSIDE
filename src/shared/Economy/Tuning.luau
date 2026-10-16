--!strict
-- Shared vocabulary for economy tuning (docs/architecture/ECONOMY.md §2). Every economy domain
-- module (`src/shared/Economy/*`) is a frozen table of numbers plus a STATUS map that says how
-- settled each number is:
--
--   LOCKED              a product rule (DECISION_LOG); changing it needs a recorded decision
--   BASELINE_CANDIDATE  chosen from the headless simulations (tools/balance); the playtest
--                       starting point, never "proven balanced" until telemetry agrees
--   TUNABLE             reasoned starting value, not yet simulation-backed
--   PLACEHOLDER         stands in until real content or a product decision exists
--   EXPERIMENTAL        a balance tool being evaluated; may be removed
--   PROPOSED            a candidate awaiting owner approval and playtest; not wired into
--                       gameplay (Economy/LaunchCatalogPricing)
--
-- Pure and replicated: nothing here is secret, and the server never trusts a client's copy.

export type Status =
	"LOCKED"
	| "BASELINE_CANDIDATE"
	| "TUNABLE"
	| "PLACEHOLDER"
	| "EXPERIMENTAL"
	| "PROPOSED"

local Tuning = {}

Tuning.STATUSES = table.freeze({
	"LOCKED",
	"BASELINE_CANDIDATE",
	"TUNABLE",
	"PLACEHOLDER",
	"EXPERIMENTAL",
	"PROPOSED",
} :: { Status })

function Tuning.isStatus(value: any): boolean
	return typeof(value) == "string" and table.find(Tuning.STATUSES, value :: any) ~= nil
end

-- Freezes a config table and every table inside it, so a domain config cannot be edited at run
-- time by accident. Returns the same table.
function Tuning.deepFreeze<T>(value: T): T
	if typeof(value) == "table" and not table.isfrozen(value :: any) then
		for _, item in value :: any do
			Tuning.deepFreeze(item)
		end
		table.freeze(value :: any)
	end
	return value
end

-- Problems with a domain's STATUS map (the `STATUS` key of the domain table): unknown statuses,
-- statuses for keys the domain does not have, or keys without a status.
function Tuning.checkStatus(config: { [string]: any }): { string }
	local problems = {}
	local status: { [string]: any } = config.STATUS or {}
	for key, value in status do
		if config[key] == nil then
			table.insert(problems, "status for unknown key " .. tostring(key))
		end
		if not Tuning.isStatus(value) then
			table.insert(problems, "bad status for " .. tostring(key))
		end
	end
	for key in config do
		if key ~= "STATUS" and status[key] == nil then
			table.insert(problems, "no status for " .. tostring(key))
		end
	end
	return problems
end

-- A non-negative finite number (rewards are never negative).
function Tuning.isAmount(value: any): boolean
	return typeof(value) == "number" and value == value and value >= 0 and value < math.huge
end

return table.freeze(Tuning)
