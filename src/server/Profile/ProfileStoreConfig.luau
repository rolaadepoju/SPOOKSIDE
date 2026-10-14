--!strict
-- Persistence tuning and backend selection (server-only, engine-free). See
-- docs/architecture/PERSISTENCE.md for why each number is what it is and the DataStore budget it
-- implies. Every value here is TUNABLE except the protocol version.
--
-- Backend selection is deliberately conservative:
--   * a published server whose place is listed in Platform/Roblox/PlaceConfig → DataStore, under
--     its environment's scope (the private dev universe uses "dev"; production will use none);
--   * any other live server (unconfigured test places, harnesses) → session memory;
--   * Studio → session memory unless a developer opts in. "isolated" uses the same DataStore under
--     a separate scope so Studio play never touches live player data; "live" is the real store
--     and should only ever be set on the private dev experience.
--
-- Opting in from Studio without editing (and so never committing) this file: set the attribute
-- `SpooksidePersistence = "isolated"` on ServerStorage in the place (`studioOverride`). It is read
-- only when running in Studio and accepts "isolated" or "memory", never "live".

local ProfileStoreConfig = {}

-- Record layout version (Meta.Protocol). Bump only with a compatible reader in place first.
ProfileStoreConfig.PROTOCOL = 1

ProfileStoreConfig.DATASTORE_NAME = "SpooksideProfiles" -- TUNABLE (never change after launch)
ProfileStoreConfig.STUDIO_SCOPE = "studio" -- scope for STUDIO_MODE = "isolated"

-- "memory" | "isolated" | "live". Change locally to test persistence in Studio; do not commit "live".
ProfileStoreConfig.STUDIO_MODE = "memory"

-- Session lease: the owner rewrites its lease on every autosave. A lease older than STALE_AFTER is
-- dead (crashed server) and may be taken at once.
ProfileStoreConfig.AUTOSAVE_SECONDS = 60
ProfileStoreConfig.STALE_AFTER_SECONDS = 180 -- 3 missed autosaves

-- A loader that finds a live foreign lease first retries quietly (teleport hand-offs release within
-- seconds), then leaves a release request. The owner honours it on its next autosave; if nobody
-- answers within RELEASE_GRACE the owner is gone and the loader takes the session.
ProfileStoreConfig.LOAD_RETRY_SECONDS = 4
ProfileStoreConfig.REQUEST_RELEASE_AFTER_ATTEMPTS = 2
ProfileStoreConfig.RELEASE_GRACE_SECONDS = 90 -- > AUTOSAVE_SECONDS + one store round trip
ProfileStoreConfig.LOAD_MAX_WAIT_SECONDS = 120 -- > RELEASE_GRACE_SECONDS

-- Store errors (throttling, outages): exponential backoff, capped.
ProfileStoreConfig.BACKOFF_SECONDS = { 1, 2, 4, 8 }
ProfileStoreConfig.COMMIT_ATTEMPTS = 3 -- purchases and other high-value commits
ProfileStoreConfig.RELEASE_ATTEMPTS = 4

-- After a load fails for good (outage, corrupt record, failed migration), callers get "not ready"
-- and the background retry waits this long before trying again.
ProfileStoreConfig.UNAVAILABLE_RETRY_SECONDS = 20

-- Offline messages (cross-server updates such as a match settled after the player left).
ProfileStoreConfig.INBOX_CAP = 32
-- A message whose handler failed (e.g. the platform was not running yet on a fresh server) is
-- retried on a later write, at most this often and this many times per session; it stays in
-- storage until it is applied, so the next session tries again.
ProfileStoreConfig.MESSAGE_RETRY_SECONDS = 30
ProfileStoreConfig.MESSAGE_ATTEMPTS = 3

-- Size guard: DataStore values are capped at 4,194,304 characters. Warn far below that.
ProfileStoreConfig.SIZE_WARN_CHARACTERS = 500_000

-- Reward ledger compaction: match-scoped keys only exist to stop a duplicate settlement, so only
-- the most recent ones are kept (5 keys per match ≈ the last 100 matches).
ProfileStoreConfig.LEDGER_MATCH_KEYS_KEPT = 500

ProfileStoreConfig.SHUTDOWN_BUDGET_SECONDS = 25 -- BindToClose allows 30

export type Backend = { kind: "memory" | "datastore", scope: string?, reason: string }

export type Environment = {
	isStudio: boolean,
	placeConfigured: boolean, -- this place id is listed in PlaceConfig
	studioMode: string?,
	dataScope: string?, -- the universe's profile scope (PlaceConfig environment), live servers only
}

-- The ServerStorage attribute a developer sets in Studio to opt in without editing this file.
ProfileStoreConfig.STUDIO_OVERRIDE_ATTRIBUTE = "SpooksidePersistence"

-- A Studio opt-in read from the place (`STUDIO_OVERRIDE_ATTRIBUTE`). Only "isolated" and "memory"
-- are honoured; anything else (including "live") is ignored.
function ProfileStoreConfig.studioOverride(value: unknown): string?
	if value == "isolated" or value == "memory" then
		return value :: string
	end
	return nil
end

-- Which store this server uses. Pure so the policy is tested headless.
function ProfileStoreConfig.select(env: Environment): Backend
	if env.isStudio then
		local mode = env.studioMode or ProfileStoreConfig.STUDIO_MODE
		if mode == "isolated" then
			return {
				kind = "datastore",
				scope = ProfileStoreConfig.STUDIO_SCOPE,
				reason = "studio-isolated",
			}
		elseif mode == "live" then
			return { kind = "datastore", scope = nil, reason = "studio-live" }
		end
		return { kind = "memory", scope = nil, reason = "studio" }
	end
	if not env.placeConfigured then
		return { kind = "memory", scope = nil, reason = "placeNotConfigured" }
	end
	local scope = env.dataScope
	if scope then
		return { kind = "datastore", scope = scope, reason = "environment:" .. scope }
	end
	return { kind = "datastore", scope = nil, reason = "production" }
end

-- Problems with the timing relationships the protocol relies on (checked by a spec and at boot).
function ProfileStoreConfig.problems(): { string }
	local c = ProfileStoreConfig
	local out = {}
	if c.STALE_AFTER_SECONDS <= c.AUTOSAVE_SECONDS * 2 then
		table.insert(out, "STALE_AFTER must exceed two autosaves")
	end
	if c.RELEASE_GRACE_SECONDS <= c.AUTOSAVE_SECONDS then
		table.insert(out, "RELEASE_GRACE must exceed one autosave so a live owner can answer")
	end
	if c.LOAD_MAX_WAIT_SECONDS <= c.RELEASE_GRACE_SECONDS then
		table.insert(out, "LOAD_MAX_WAIT must exceed RELEASE_GRACE so a dead owner is replaced")
	end
	if c.LOAD_RETRY_SECONDS * c.REQUEST_RELEASE_AFTER_ATTEMPTS >= c.RELEASE_GRACE_SECONDS then
		table.insert(out, "release request must be sent well inside the wait")
	end
	return out
end

return ProfileStoreConfig
