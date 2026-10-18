--!strict
-- Human-friendly Custom Match join codes (docs/modes/CUSTOM_MATCHES.md): six characters, e.g.
-- `7XQ4MP`, shown grouped as `7XQ 4MP`. The alphabet has no ambiguous characters (no 0/O, 1/I/L),
-- so codes survive being read aloud or typed on a phone or controller keyboard. 31^6 (about 887
-- million) codes, and join attempts are rate-limited per player (RateLimiter `customJoin`), so a
-- code cannot be guessed in practice. A code is only a lookup key: it maps SERVER-SIDE to the
-- reserved server (CustomStore over MemoryStore, with an expiry), and the client never sees or
-- sends the reserved server's access code.

export type CustomGameCode = string

local CustomGameCode = {}

CustomGameCode.ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CustomGameCode.LENGTH = 6
-- Longest text a player may submit (spaces and dashes are forgiven, so a little slack).
CustomGameCode.MAX_INPUT = 16

local allowed: { [string]: boolean } = {}
for index = 1, #CustomGameCode.ALPHABET do
	allowed[string.sub(CustomGameCode.ALPHABET, index, index)] = true
end

-- Accepts what a player typed ("7xq 4mp", "7XQ-4MP", " 7xq4mp ") and returns the canonical
-- `7XQ4MP`, or nil if it cannot be a code. Case-insensitive. Never raises on hostile input.
function CustomGameCode.normalize(text: unknown): CustomGameCode?
	if typeof(text) ~= "string" or #text > CustomGameCode.MAX_INPUT then
		return nil
	end
	local compact = string.upper(string.gsub(text, "[%s%-]", "") :: string)
	if #compact ~= CustomGameCode.LENGTH then
		return nil
	end
	for index = 1, #compact do
		if not allowed[string.sub(compact, index, index)] then
			return nil
		end
	end
	return compact
end

-- `7XQ4MP` → `7XQ 4MP` (display only; normalize accepts either).
function CustomGameCode.display(code: CustomGameCode): string
	local half = CustomGameCode.LENGTH // 2
	return string.sub(code, 1, half) .. " " .. string.sub(code, half + 1)
end

-- Generates an unused code. `random` is a server-side Random; `taken` asks the store (the store
-- also claims the code atomically, so `taken` is only a fast pre-check).
function CustomGameCode.generate(
	random: { NextInteger: (any, number, number) -> number },
	taken: (CustomGameCode) -> boolean
): CustomGameCode?
	for _ = 1, 32 do
		local chars = {}
		for index = 1, CustomGameCode.LENGTH do
			local pick = random:NextInteger(1, #CustomGameCode.ALPHABET)
			chars[index] = string.sub(CustomGameCode.ALPHABET, pick, pick)
		end
		local code = table.concat(chars)
		if not taken(code) then
			return code
		end
	end
	return nil
end

return table.freeze(CustomGameCode)
