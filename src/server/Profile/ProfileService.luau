--!strict
-- The one owner of loaded player profiles on a server. Loads go through ProfileMigrations
-- (versioned, reconciled; newer-than-known profiles are read-only and never saved or mutated);
-- saves go through a storage adapter. The platform reaches profiles only through `port()`,
-- which ProfileSystem hands to Platform/Roblox/ProfileBridge, so there is one lifecycle:
--
--   load (adapter.read → migrate/reconcile) → owned here → port() for platform services
--   → save/commit (adapter.write) → release on leave
--
-- The default adapter keeps profiles in memory for the session (Studio and dev places). The
-- persistent adapter is UNRESOLVED (ProfileStore vs in-house, NEXT_IMPLEMENTATION_PLAN.md §3);
-- it plugs in through `useAdapter` without touching callers. Requirements it must meet are in
-- PLAYER_DATA_AND_PROGRESSION.md §3.1. Nothing here is reachable from a client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileMigrations = require(ReplicatedStorage.Shared.Profile.ProfileMigrations)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)

-- `write` returns false (or errors) when the save did not reach storage; nil counts as success.
export type Adapter = {
	name: string,
	read: (userId: number) -> unknown,
	write: (userId: number, data: ProfileSchema.Profile) -> boolean?,
}

-- Same shape as Platform/Ports.ProfilePort (kept structural so shared code needs no server type).
export type Port = {
	get: (userId: number) -> (any, boolean),
	update: (userId: number, mutate: (any) -> any) -> (boolean, any),
	commit: (userId: number) -> boolean,
}

type Entry = { profile: ProfileSchema.Profile, readOnly: boolean, dirty: boolean }

local ProfileService = {}

local function deepCopy<T>(value: T): T
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value :: any do
		copy[key] = deepCopy(inner)
	end
	return copy :: any
end

-- Session memory: copies on both sides so a loaded profile never aliases stored data.
local function memoryAdapter(): Adapter
	local memory: { [number]: any } = {}
	return {
		name = "memory",
		read = function(userId: number): unknown
			return deepCopy(memory[userId])
		end,
		write = function(userId: number, data: ProfileSchema.Profile): boolean?
			memory[userId] = deepCopy(data)
			return true
		end,
	}
end

local adapter: Adapter = memoryAdapter()
local loaded: { [number]: Entry } = {}

function ProfileService.useAdapter(replacement: Adapter)
	assert(next(loaded) == nil, "swap the storage adapter before any profile is loaded")
	adapter = replacement
end

function ProfileService.adapterName(): string
	return adapter.name
end

function ProfileService.load(userId: number): ProfileSchema.Profile
	local entry = loaded[userId]
	if entry then
		return entry.profile
	end
	local result = ProfileMigrations.load(adapter.read(userId))
	loaded[userId] = { profile = result.profile, readOnly = result.readOnly, dirty = false }
	return result.profile
end

function ProfileService.get(userId: number): ProfileSchema.Profile?
	local entry = loaded[userId]
	return if entry then entry.profile else nil
end

function ProfileService.isReadOnly(userId: number): boolean
	local entry = loaded[userId]
	return entry ~= nil and entry.readOnly
end

function ProfileService.isLoaded(userId: number): boolean
	return loaded[userId] ~= nil
end

-- Writes the profile unless it is read-only. Returns whether it reached storage.
function ProfileService.save(userId: number): boolean
	local entry = loaded[userId]
	if not entry or entry.readOnly then
		return false
	end
	local ok, written = pcall(adapter.write, userId, entry.profile)
	if not ok then
		warn(string.format("[Profile] save for %d failed: %s", userId, tostring(written)))
		return false
	end
	if written == false then
		return false
	end
	entry.dirty = false
	return true
end

function ProfileService.release(userId: number)
	ProfileService.save(userId)
	loaded[userId] = nil
end

-- Platform access (Platform/Ports.ProfilePort). Reads return the live profile and whether it is
-- read-only; updates refuse unloaded and read-only profiles; commit saves now.
function ProfileService.port(): Port
	return {
		get = function(userId: number)
			local entry = loaded[userId]
			if not entry then
				return nil, false
			end
			return entry.profile, entry.readOnly
		end,
		update = function(userId: number, mutate: (any) -> any)
			local entry = loaded[userId]
			if not entry or entry.readOnly then
				return false, nil
			end
			local result = mutate(entry.profile)
			entry.dirty = true
			return true, result
		end,
		commit = function(userId: number)
			return ProfileService.save(userId)
		end,
	}
end

-- Test seam: forget every loaded profile and go back to a fresh memory store.
function ProfileService.resetForTests()
	loaded = {}
	adapter = memoryAdapter()
end

return ProfileService
