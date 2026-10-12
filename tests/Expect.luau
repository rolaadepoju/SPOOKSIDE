--!strict
-- Minimal assertions for SPOOKSIDE headless specs (tools/tests/run-luau-tests.mjs).

local Expect = {}

local function show(value: any): string
	if typeof(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

function Expect.equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(
			string.format(
				"%sexpected %s, got %s",
				if label then label .. ": " else "",
				show(expected),
				show(actual)
			),
			2
		)
	end
end

function Expect.near(actual: number, expected: number, tolerance: number, label: string?)
	if math.abs(actual - expected) > tolerance then
		error(
			string.format(
				"%sexpected %s ± %s, got %s",
				if label then label .. ": " else "",
				show(expected),
				show(tolerance),
				show(actual)
			),
			2
		)
	end
end

function Expect.truthy(value: any, label: string?)
	if not value then
		error((label or "expected a truthy value") .. ", got " .. show(value), 2)
	end
end

function Expect.falsy(value: any, label: string?)
	if value then
		error((label or "expected a falsy value") .. ", got " .. show(value), 2)
	end
end

function Expect.errors(fn: () -> (), label: string?)
	local ok = pcall(fn)
	if ok then
		error((label or "expected an error") .. ", but the call succeeded", 2)
	end
end

function Expect.deepEqual(actual: any, expected: any, label: string?)
	local function same(a: any, b: any): boolean
		if typeof(a) ~= "table" or typeof(b) ~= "table" then
			return a == b
		end
		for key, value in a do
			if not same(value, b[key]) then
				return false
			end
		end
		for key in b do
			if a[key] == nil then
				return false
			end
		end
		return true
	end
	if not same(actual, expected) then
		error((label or "tables differ") .. ": deep equality failed", 2)
	end
end

return Expect
