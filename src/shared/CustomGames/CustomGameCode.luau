--!strict
-- Human-friendly Custom Game join codes (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md §7):
-- a mode prefix and four characters, e.g. `KTP-7XQ4`. The alphabet has no ambiguous characters
-- (no 0/O, 1/I/L), so codes survive being read aloud or typed on a controller keyboard. A code is
-- only a lookup key: it maps SERVER-SIDE to the reserved server (CustomGameRegistry), and the
-- client never sees or sends the access code.

export type CustomGameCode = string

local CustomGameCode = {}

CustomGameCode.ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CustomGameCode.LENGTH = 4

local ModePlatform = require(script.Parent.Parent.Modes.ModePlatform)
CustomGameCode.DEFAULT_PREFIX = ModePlatform.DEFAULT_PREFIX

local allowed: { [string]: boolean } = {}
for index = 1, #CustomGameCode.ALPHABET do
	allowed[string.sub(CustomGameCode.ALPHABET, index, index)] = true
end

function CustomGameCode.prefixFor(modeId: string): string
	local def = ModePlatform.get(modeId)
	return if def then def.codePrefix else CustomGameCode.DEFAULT_PREFIX
end

-- Accepts what a player typed ("ktp 7xq4", "KTP7XQ4", " KTP-7XQ4 ") and returns the canonical
-- `KTP-7XQ4`, or nil if it cannot be a code. Never raises on hostile input.
function CustomGameCode.normalize(text: unknown): CustomGameCode?
	if typeof(text) ~= "string" or #text > 16 then
		return nil
	end
	local compact = string.upper(string.gsub(text, "[%s%-]", "") :: string)
	if #compact ~= 3 + CustomGameCode.LENGTH then
		return nil
	end
	local prefix = string.sub(compact, 1, 3)
	if not string.match(prefix, "^%u%u%u$") then
		return nil
	end
	local body = string.sub(compact, 4)
	for index = 1, #body do
		if not allowed[string.sub(body, index, index)] then
			return nil
		end
	end
	return prefix .. "-" .. body
end

-- Generates an unused code. `random` is a server-side Random; `taken` asks the registry.
function CustomGameCode.generate(
	random: { NextInteger: (any, number, number) -> number },
	modeId: string,
	taken: (CustomGameCode) -> boolean
): CustomGameCode?
	local prefix = CustomGameCode.prefixFor(modeId)
	for _ = 1, 32 do
		local chars = {}
		for index = 1, CustomGameCode.LENGTH do
			local pick = random:NextInteger(1, #CustomGameCode.ALPHABET)
			chars[index] = string.sub(CustomGameCode.ALPHABET, pick, pick)
		end
		local code = prefix .. "-" .. table.concat(chars)
		if not taken(code) then
			return code
		end
	end
	return nil
end

return table.freeze(CustomGameCode)
