--!strict
-- Minimal deterministic JSON encoder for simulation output (object keys sorted, so reruns diff
-- cleanly). Numbers are written with up to 6 significant decimals.

local Json = {}

local function encodeString(s: string): string
	local escaped = string.gsub(s, '[%c"\\]', function(c: string): string
		if c == '"' then
			return '\\"'
		elseif c == "\\" then
			return "\\\\"
		elseif c == "\n" then
			return "\\n"
		end
		return string.format("\\u%04x", string.byte(c))
	end)
	return '"' .. escaped .. '"'
end

local function isArray(t: { [any]: any }): boolean
	local count = 0
	for key in t do
		if typeof(key) ~= "number" then
			return false
		end
		count += 1
	end
	return count == #t
end

function Json.encode(value: any): string
	local kind = typeof(value)
	if kind == "nil" then
		return "null"
	elseif kind == "boolean" then
		return if value then "true" else "false"
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return "null"
		end
		if math.floor(value) == value and math.abs(value) < 1e15 then
			return string.format("%d", value)
		end
		return string.format("%.6g", value)
	elseif kind == "string" then
		return encodeString(value)
	elseif kind == "table" then
		if next(value) == nil then
			return if getmetatable(value) == "object" then "{}" else "[]"
		end
		if isArray(value) then
			local parts = {}
			for _, item in value do
				table.insert(parts, Json.encode(item))
			end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local keys = {}
		for key in value do
			table.insert(keys, tostring(key))
		end
		table.sort(keys)
		local parts = {}
		for _, key in keys do
			local item = value[key]
			if item == nil then
				item = value[tonumber(key)]
			end
			table.insert(parts, encodeString(key) .. ":" .. Json.encode(item))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	error("cannot encode " .. kind)
end

return table.freeze(Json)
