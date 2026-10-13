--!strict
-- Loads, caches and saves player profiles through a storage adapter. Every load goes through
-- ProfileMigrations (versioned, reconciled; newer-than-known profiles are read-only and never
-- saved). The default adapter keeps profiles in memory for the session, which is what Studio and
-- the dev places use; the session-locked DataStore adapter is the next step
-- (NEXT_IMPLEMENTATION_PLAN.md §3) and plugs in through `useAdapter` without touching callers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileMigrations = require(ReplicatedStorage.Shared.Profile.ProfileMigrations)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)

export type Adapter = {
	name: string,
	read: (userId: number) -> unknown,
	write: (userId: number, data: ProfileSchema.Profile) -> (),
}

type Entry = { profile: ProfileSchema.Profile, readOnly: boolean }

local ProfileService = {}

local memory: { [number]: any } = {}
local adapter: Adapter = {
	name = "memory",
	read = function(userId: number): unknown
		return memory[userId]
	end,
	write = function(userId: number, data: ProfileSchema.Profile)
		memory[userId] = table.clone(data)
	end,
}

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
	loaded[userId] = { profile = result.profile, readOnly = result.readOnly }
	return result.profile
end

function ProfileService.get(userId: number): ProfileSchema.Profile?
	local entry = loaded[userId]
	return if entry then entry.profile else nil
end

-- Writes the profile unless it is read-only. Returns whether it was written.
function ProfileService.save(userId: number): boolean
	local entry = loaded[userId]
	if not entry or entry.readOnly then
		return false
	end
	adapter.write(userId, entry.profile)
	return true
end

function ProfileService.release(userId: number)
	ProfileService.save(userId)
	loaded[userId] = nil
end

return ProfileService
