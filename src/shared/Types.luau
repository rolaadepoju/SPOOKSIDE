--!strict
-- Shared type definitions. Types that cross the client/server boundary (remote payloads, the
-- profile schema) live here or are re-exported here so both sides agree.

local ProfileSchema = require(script.Parent.Profile.ProfileSchema)

-- The versioned player profile (Profile/ProfileSchema.luau; migrations in ProfileMigrations).
export type PlayerProfile = ProfileSchema.Profile

-- ModuleScripts must return exactly one non-nil value.
return {}
