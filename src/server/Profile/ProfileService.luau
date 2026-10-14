--!strict
-- The one owner of loaded player profiles on a server. Every profile it hands out is backed by a
-- session lock in durable storage (Profile/ProfileSession): one server owns a profile at a time,
-- only the owner writes it, and a server that lost its session can never overwrite the new owner.
-- Design, failure analysis and the DataStore budget: docs/architecture/PERSISTENCE.md.
--
--   load    acquire the session (wait out teleport hand-offs, ask a live owner to let go, take
--           over a dead one) → migrate/reconcile → apply inbox messages → owned here
--   port()  the platform's only access (Platform/Roblox/ProfileBridge)
--   save    owner write (lease refresh, inbox removal, ledger compaction); commit = save with
--           retries, true only once the write is durable (purchases rely on this)
--   release write and free the session (player left / shutdown)
--
-- Failure behaviour (never fail open):
--   * storage down or the session never frees → the player is "unavailable": `port().get`
--     answers nil (PROFILE_NOT_READY), and `load` returns a detached default that is NEVER saved;
--   * a newer-than-known schema → read-only view, no session taken, never written;
--   * a corrupt record or a failed migration → unavailable, storage untouched;
--   * an absent player (settling someone who left) whose profile is owned by another server →
--     a detached read-only copy; nothing is written. Use `sendMessage` (Profile/SettlementRelay)
--     to deliver their result to the owning server instead.
--
-- The storage environment is injected (`configure`): ProfileSystem wires DataStore or memory per
-- Profile/ProfileStoreConfig; specs wire fake stores and a manual clock. Nothing here is
-- reachable from a client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileMigrations = require(ReplicatedStorage.Shared.Profile.ProfileMigrations)
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
local RewardLedger = require(ReplicatedStorage.Shared.Profile.RewardLedger)
local ProfileSession = require(script.Parent.ProfileSession)
local ProfileStoreConfig = require(script.Parent.ProfileStoreConfig)

export type RecordStore = ProfileSession.RecordStore

export type Environment = {
	store: RecordStore,
	now: () -> number, -- UTC seconds, comparable across servers
	wait: (seconds: number) -> (), -- yields (task.wait); specs advance a manual clock
	newSessionId: () -> string, -- unique per acquisition (GUID)
	jobId: string,
	placeId: number,
	isPresent: (userId: number) -> boolean, -- the player is on this server
}

-- Same shape as Platform/Ports.ProfilePort (kept structural so shared code needs no server type).
export type Port = {
	get: (userId: number) -> (any, boolean),
	update: (userId: number, mutate: (any) -> any) -> (boolean, any),
	commit: (userId: number) -> boolean,
}

export type State = "loading" | "active" | "readOnly" | "detached" | "unavailable" | "lost"

-- Applies one inbox message to the owner's live profile. Must be idempotent (ledger keys): a
-- message is removed from storage only by the write after it was applied, so a crash in between
-- replays it on the next load. `messageId` is the id it was delivered under. Returning normally
-- consumes the message; raising leaves it for a later retry (see MESSAGE_RETRY_SECONDS).
export type MessageHandler = (
	profile: ProfileSchema.Profile,
	body: any,
	userId: number,
	messageId: string
) -> ()

type Entry = {
	state: State,
	profile: ProfileSchema.Profile,
	sessionId: string?,
	dirty: boolean,
	savedAt: number,
	loadedAt: number,
	consumed: { [string]: boolean }, -- inbox ids applied in memory, removed by the next write
	failed: { [string]: { count: number, at: number } }, -- inbox ids whose handler errored
	reason: string?,
	retryAt: number,
	leaving: boolean, -- released while still loading
	transient: boolean, -- loaded for a player who was not on this server (settlement)
	inboxSeen: number, -- messages in storage at the last load or write (inspection only)
}

local ProfileService = {}

local function policy(): ProfileSession.Policy
	return {
		staleAfter = ProfileStoreConfig.STALE_AFTER_SECONDS,
		releaseGrace = ProfileStoreConfig.RELEASE_GRACE_SECONDS,
		knownVersion = ProfileSchema.VERSION,
		inboxCap = ProfileStoreConfig.INBOX_CAP,
		protocol = ProfileStoreConfig.PROTOCOL,
	}
end

-- Session memory with the same atomic contract as a DataStore (values copied in and out).
function ProfileService.memoryStore(): RecordStore
	local memory: { [string]: any } = {}
	return {
		name = "memory",
		update = function(key: string, transform: (any) -> any)
			local nextValue = transform(ProfileSession.copy(memory[key]))
			if nextValue ~= nil then
				memory[key] = ProfileSession.copy(nextValue)
			end
			return true, nil
		end,
	}
end

local function defaultEnvironment(): Environment
	local counter = 0
	return {
		store = ProfileService.memoryStore(),
		now = os.time,
		wait = function(_seconds: number) end,
		newSessionId = function()
			counter += 1
			return "local-" .. counter
		end,
		jobId = "",
		placeId = 0,
		isPresent = function(_userId: number)
			return true
		end,
	}
end

local env: Environment = defaultEnvironment()
local entries: { [number]: Entry } = {}
local handlers: { [string]: MessageHandler } = {}
local lostListeners: { (userId: number, reason: string) -> () } = {}
local closing = false

function ProfileService.configure(environment: Environment)
	assert(next(entries) == nil, "configure the profile store before any profile is loaded")
	env = environment
end

-- Swap only the store (keeps the rest of the environment).
function ProfileService.useAdapter(store: RecordStore)
	assert(next(entries) == nil, "swap the storage adapter before any profile is loaded")
	local current = env
	env = table.clone(current)
	env.store = store
end

function ProfileService.adapterName(): string
	return env.store.name
end

function ProfileService.handle(kind: string, handler: MessageHandler)
	handlers[kind] = handler
end

-- Called when this server stops owning a profile it was serving (another server took it over, or
-- asked for it and got it). The player, if still here, should be sent away: nothing they do from
-- now on can be saved.
function ProfileService.onSessionLost(listener: (userId: number, reason: string) -> ())
	table.insert(lostListeners, listener)
end

local function log(message: string)
	warn("[Profile] " .. message)
end

local function backoff(attempt: number): number
	local steps = ProfileStoreConfig.BACKOFF_SECONDS
	return steps[math.clamp(attempt, 1, #steps)]
end

-- Runs one transform against storage. Returns (completed, outcome-from-the-last-run).
local function run<T>(key: string, transform: (any) -> (any, T)): (boolean, T?, string?)
	local captured: T? = nil
	local ok, done, err = pcall(env.store.update, key, function(old: any)
		local value, outcome = transform(old)
		captured = outcome
		return value
	end)
	if not ok then
		return false, nil, tostring(done)
	end
	if done == false then
		return false, nil, err
	end
	return captured ~= nil, captured, if captured == nil then "transform not run" else nil
end

local function notifyLost(userId: number, reason: string)
	for _, listener in lostListeners do
		local ok, err = pcall(function(): any
			listener(userId, reason)
			return nil
		end)
		if not ok then
			log("session-lost listener failed: " .. tostring(err))
		end
	end
end

-- Applies stored messages the owner has not applied yet. Unknown kinds stay in storage for a
-- server that knows them; a handler that errors is retried on a later write (bounded per
-- session) and stays in storage for the next session either way.
local function applyInbox(userId: number, entry: Entry, inbox: { [string]: any })
	local now = env.now()
	local items = ProfileSession.ordered(inbox)
	entry.inboxSeen = #items
	for _, item in items do
		local id = item.id
		local failure = entry.failed[id]
		if
			entry.consumed[id]
			or (
				failure
				and (
					failure.count >= ProfileStoreConfig.MESSAGE_ATTEMPTS
					or now - failure.at < ProfileStoreConfig.MESSAGE_RETRY_SECONDS
				)
			)
		then
			continue
		end
		local handler = handlers[tostring(item.message.Kind)]
		if not handler then
			continue
		end
		local ok, err = pcall(function(): any
			handler(entry.profile, item.message.Body, userId, id)
			return nil
		end)
		if ok then
			entry.consumed[id] = true
			entry.failed[id] = nil
			entry.dirty = true
		else
			entry.failed[id] = { count = (if failure then failure.count else 0) + 1, at = now }
			log(string.format("message %s for %d failed: %s", id, userId, tostring(err)))
		end
	end
end

local function newEntry(state: State, profile: ProfileSchema.Profile, transient: boolean): Entry
	local now = env.now()
	return {
		state = state,
		profile = profile,
		sessionId = nil,
		dirty = false,
		savedAt = now,
		loadedAt = now,
		consumed = {},
		failed = {},
		inboxSeen = 0,
		reason = nil,
		retryAt = 0,
		leaving = false,
		transient = transient,
	}
end

-- A profile nobody may save: handed to callers of `load` while the real one is unavailable, so
-- engine code that indexes it keeps working without any risk of overwriting stored data.
local function unavailable(userId: number, reason: string): Entry
	local entry = newEntry("unavailable", ProfileSchema.default(), false)
	entry.reason = reason
	entry.retryAt = env.now() + ProfileStoreConfig.UNAVAILABLE_RETRY_SECONDS
	entries[userId] = entry
	log(string.format("profile %d unavailable: %s", userId, reason))
	return entry
end

-- Migrate and reconcile, then refuse a profile whose stored fields have the wrong type: it would
-- break every reader, and "repairing" it would overwrite real data.
local function migrate(raw: any): (boolean, ProfileMigrations.LoadResult?)
	local ok, result = pcall(ProfileMigrations.load, raw)
	if not ok then
		return false, nil
	end
	if not result.readOnly and #ProfileMigrations.shapeProblems(result.profile :: any) > 0 then
		return false, nil
	end
	return true, result
end

local releaseNow: (userId: number, entry: Entry) -> boolean

local function acquire(userId: number, entry: Entry)
	local key = ProfileSession.key(userId)
	local present = env.isPresent(userId)
	local deadline = env.now() + ProfileStoreConfig.LOAD_MAX_WAIT_SECONDS
	local sessionId = env.newSessionId()
	local me = { id = sessionId, jobId = env.jobId, placeId = env.placeId }
	local attempt, storeErrors = 0, 0
	while true do
		if attempt > 0 and entry.leaving then
			-- Left (or shutdown began) before we ever held the session: stop waiting.
			if entries[userId] == entry then
				entries[userId] = nil
			end
			return
		end
		attempt += 1
		local mayRequest = present and attempt >= ProfileStoreConfig.REQUEST_RELEASE_AFTER_ATTEMPTS
		local done, outcome, err = run(key, function(old)
			return ProfileSession.acquire(old, me, env.now(), policy(), mayRequest)
		end)
		if not done or not outcome then
			storeErrors += 1
			if env.now() >= deadline or closing then
				entries[userId] = unavailable(userId, "storeUnavailable: " .. tostring(err))
				return
			end
			env.wait(backoff(storeErrors))
			continue
		end
		if outcome.kind == "corrupt" then
			entries[userId] = unavailable(userId, "corruptRecord")
			return
		end
		if outcome.kind == "readOnly" then
			local okMigrate, result = migrate(outcome.data)
			if not okMigrate or not result then
				entries[userId] = unavailable(userId, "unreadable")
				return
			end
			local view = newEntry("readOnly", result.profile, not present)
			entries[userId] = view
			return
		end
		if outcome.kind == "busy" then
			if not present then
				-- Settling a player who already plays elsewhere: a copy nobody saves.
				local okMigrate, result = migrate(outcome.data)
				local profile = if okMigrate
						and result
						and not result.readOnly
					then result.profile
					else ProfileSchema.default()
				local detached = newEntry("detached", profile, true)
				detached.reason = "ownedElsewhere"
				entries[userId] = detached
				return
			end
			if env.now() >= deadline or closing then
				entries[userId] = unavailable(userId, "sessionBusy")
				return
			end
			env.wait(ProfileStoreConfig.LOAD_RETRY_SECONDS)
			continue
		end
		-- Acquired.
		if outcome.stolen then
			log(string.format("took over a stale or unanswered session for %d", userId))
		end
		entry.sessionId = sessionId
		local okMigrate, result = migrate(outcome.data)
		if not okMigrate or not result or result.readOnly then
			-- Free the session without touching the stored data (nil Data keeps it as it was).
			for releaseTry = 1, ProfileStoreConfig.RELEASE_ATTEMPTS do
				local freed = run(key, function(old)
					return ProfileSession.write(old, sessionId, nil, {}, env.now(), policy(), true)
				end)
				if freed then
					break
				end
				env.wait(backoff(releaseTry))
			end
			entries[userId] = unavailable(userId, "migrationFailed")
			return
		end
		entry.profile = result.profile
		entry.state = "active"
		entry.loadedAt = env.now()
		entry.savedAt = env.now()
		entry.dirty = outcome.created or result.migratedFrom ~= ProfileSchema.VERSION
		entry.transient = not present
		entries[userId] = entry
		applyInbox(userId, entry, outcome.inbox)
		if entry.leaving or closing then
			releaseNow(userId, entry)
		end
		return
	end
end

-- Loads (or returns) this user's profile. Yields while the session is acquired; concurrent calls
-- for the same user wait for the same acquisition. Never returns nil: when the real profile is
-- unavailable the result is a detached default that is never saved (check `status`).
function ProfileService.load(userId: number): ProfileSchema.Profile
	local entry: Entry? = entries[userId]
	while entry and entry.state == "loading" do
		env.wait(0.1)
		entry = entries[userId]
	end
	if entry and entry.state == "detached" and env.isPresent(userId) then
		entries[userId] = nil -- they joined this server: take a real session
		entry = nil
	end
	if entry then
		if entry.state == "active" and entry.transient and env.isPresent(userId) then
			entry.transient = false
		end
		if entry.state ~= "unavailable" or env.now() < entry.retryAt or closing then
			return entry.profile
		end
	end
	if closing then
		return unavailable(userId, "shuttingDown").profile
	end
	local loading = newEntry("loading", ProfileSchema.default(), false)
	entries[userId] = loading
	local ok, err = pcall(function(): any
		acquire(userId, loading)
		return nil
	end)
	if not ok then
		entries[userId] = unavailable(userId, "loadError: " .. tostring(err))
	end
	local final = entries[userId]
	if not final then
		-- Released while loading.
		return loading.profile
	end
	return final.profile
end

-- The live profile while this server owns it or holds a read-only view; nil otherwise.
function ProfileService.get(userId: number): ProfileSchema.Profile?
	local entry = entries[userId]
	if entry and (entry.state == "active" or entry.state == "readOnly") then
		return entry.profile
	end
	return nil
end

function ProfileService.status(userId: number): (State?, string?)
	local entry = entries[userId]
	if not entry then
		return nil, nil
	end
	return entry.state, entry.reason
end

-- True when nothing written to this profile will ever be saved (newer schema, or a detached copy).
function ProfileService.isReadOnly(userId: number): boolean
	local entry = entries[userId]
	return entry ~= nil and (entry.state == "readOnly" or entry.state == "detached")
end

function ProfileService.isLoaded(userId: number): boolean
	local entry = entries[userId]
	return entry ~= nil and (entry.state == "active" or entry.state == "readOnly")
end

local function markLost(userId: number, entry: Entry, reason: string)
	entry.state = "lost"
	entry.reason = reason
	entry.sessionId = nil
	log(string.format("session for %d ended: %s", userId, reason))
	notifyLost(userId, reason)
end

-- One owner write. Returns whether the data reached storage.
local function writeOnce(userId: number, entry: Entry, release: boolean): (boolean, boolean)
	local sessionId = entry.sessionId
	if entry.state ~= "active" or not sessionId then
		return false, false
	end
	RewardLedger.compactMatchKeys(entry.profile, ProfileStoreConfig.LEDGER_MATCH_KEYS_KEPT)
	local consumed = table.clone(entry.consumed)
	local done, outcome = run(ProfileSession.key(userId), function(old)
		return ProfileSession.write(
			old,
			sessionId,
			entry.profile,
			consumed,
			env.now(),
			policy(),
			release
		)
	end)
	if not done or not outcome then
		return false, true -- retryable
	end
	if outcome.kind == "lost" or outcome.kind == "corrupt" then
		markLost(userId, entry, outcome.kind)
		return false, false
	end
	for id in consumed do
		entry.consumed[id] = nil
	end
	entry.dirty = next(entry.consumed) ~= nil
	entry.savedAt = env.now()
	if outcome.kind == "saved" then
		applyInbox(userId, entry, outcome.inbox)
	elseif outcome.kind == "handedOver" then
		markLost(userId, entry, "handedOver")
	else
		entry.state = "lost"
		entry.reason = "released"
		entry.sessionId = nil
	end
	return true, false
end

local function writeWithRetries(
	userId: number,
	entry: Entry,
	release: boolean,
	attempts: number
): boolean
	for attempt = 1, attempts do
		local saved, retryable = writeOnce(userId, entry, release)
		if saved then
			return true
		end
		if not retryable or attempt == attempts then
			break
		end
		env.wait(backoff(attempt))
	end
	return false
end

releaseNow = function(userId: number, entry: Entry): boolean
	local saved = writeWithRetries(userId, entry, true, ProfileStoreConfig.RELEASE_ATTEMPTS)
	if not saved and entry.state == "active" then
		log(string.format("release for %d failed; the lease will go stale", userId))
	end
	if entries[userId] == entry then
		entries[userId] = nil
	end
	return saved
end

-- Writes the profile now (one attempt). False for anything this server may not write.
function ProfileService.save(userId: number): boolean
	local entry = entries[userId]
	if not entry then
		return false
	end
	local saved = writeOnce(userId, entry, false)
	if not saved and entry.state == "active" then
		log(string.format("save for %d failed; kept dirty for the next attempt", userId))
	end
	return saved
end

-- A durable write with retries: true only once storage confirmed it. Purchases and other
-- high-value grants are acknowledged only after this returns true.
function ProfileService.commit(userId: number): boolean
	local entry = entries[userId]
	if not entry then
		return false
	end
	return writeWithRetries(userId, entry, false, ProfileStoreConfig.COMMIT_ATTEMPTS)
end

-- Saves and frees the session (player left). Safe to call in any state; a load still in flight
-- releases as soon as it completes. True only when a held session was written and freed (the
-- write is durable); false when there was nothing to write or the final write failed.
function ProfileService.release(userId: number): boolean
	local entry = entries[userId]
	if not entry then
		return false
	end
	if entry.state == "loading" then
		entry.leaving = true
		return false
	end
	if entry.state == "active" then
		return releaseNow(userId, entry)
	end
	entries[userId] = nil
	return false
end

-- One autosave pass: refreshes every lease that is due (this is also when release requests from
-- other servers and new inbox messages are noticed) and lets go of profiles loaded only to settle
-- a player who has since gone. Returns how many were written and the players here whose load
-- should be retried now (the caller retries them on their own threads).
function ProfileService.autosave(): (number, { number })
	local now = env.now()
	local written = 0
	local retry = {}
	for userId, entry in table.clone(entries) do
		if entries[userId] ~= entry then
			continue
		end
		if entry.state == "active" then
			if entry.transient and not env.isPresent(userId) and now - entry.loadedAt >= 30 then
				releaseNow(userId, entry)
			elseif now - entry.savedAt >= ProfileStoreConfig.AUTOSAVE_SECONDS then
				if writeOnce(userId, entry, false) then
					written += 1
				end
			end
		elseif entry.state == "unavailable" then
			if env.isPresent(userId) and now >= entry.retryAt then
				table.insert(retry, userId)
			elseif not env.isPresent(userId) then
				entries[userId] = nil
			end
		elseif entry.state == "lost" or entry.state == "detached" then
			if not env.isPresent(userId) and now - entry.loadedAt >= 30 then
				entries[userId] = nil
			end
		end
	end
	return written, retry
end

-- Server shutdown starts: no new loads, and loads still in flight release as soon as they land.
-- Returns every user with an entry, for the caller to release in parallel.
function ProfileService.beginShutdown(): { number }
	closing = true
	local users = {}
	for userId in entries do
		table.insert(users, userId)
	end
	table.sort(users)
	return users
end

-- Shutdown in one call (sequential; ProfileSystem releases in parallel instead).
function ProfileService.releaseAll()
	for _, userId in ProfileService.beginShutdown() do
		ProfileService.release(userId)
	end
end

-- Profiles still held in any state (shutdown waits for this to reach zero).
function ProfileService.heldCount(): number
	local count = 0
	for _, entry in entries do
		if entry.state == "active" or entry.state == "loading" then
			count += 1
		end
	end
	return count
end

function ProfileService.isClosing(): boolean
	return closing
end

-- Delivers an update to a player's profile whoever owns it. If this server owns it, the handler
-- runs now on the live profile and the profile is committed; otherwise the message waits in
-- storage until the owner's next autosave or the next load. Idempotent by `messageId`.
-- Returns ok and "applied" | "queued" | "duplicate" | "full" | "corrupt" | "storeUnavailable".
function ProfileService.sendMessage(
	userId: number,
	messageId: string,
	kind: string,
	body: any
): (boolean, string)
	assert(#messageId > 0 and #messageId <= 80, "message id must be 1-80 characters")
	local entry = entries[userId]
	local handler = handlers[kind]
	if entry and entry.state == "active" and handler then
		local ok, err = pcall(function(): any
			handler(entry.profile, body, userId, messageId)
			return nil
		end)
		if not ok then
			log(
				string.format(
					"local message %s for %d failed: %s",
					messageId,
					userId,
					tostring(err)
				)
			)
		else
			entry.dirty = true
			return ProfileService.commit(userId), "applied"
		end
	end
	local done, outcome = run(ProfileSession.key(userId), function(old)
		return ProfileSession.deliver(old, messageId, kind, body, env.now(), policy())
	end)
	if not done or not outcome then
		return false, "storeUnavailable"
	end
	return outcome.kind == "queued" or outcome.kind == "duplicate", outcome.kind
end

-- Platform access (Platform/Ports.ProfilePort). Reads return the live profile and whether it is
-- read-only, and nil while loading or unavailable; updates refuse anything this server may not
-- write; commit is a durable write with retries.
function ProfileService.port(): Port
	return {
		get = function(userId: number)
			local entry = entries[userId]
			if not entry or (entry.state ~= "active" and entry.state ~= "readOnly") then
				return nil, false
			end
			return entry.profile, entry.state == "readOnly"
		end,
		update = function(userId: number, mutate: (any) -> any)
			local entry = entries[userId]
			if not entry or entry.state ~= "active" then
				return false, nil
			end
			local result = mutate(entry.profile)
			entry.dirty = true
			return true, result
		end,
		commit = function(userId: number)
			return ProfileService.commit(userId)
		end,
	}
end

export type Inspection = {
	state: State,
	reason: string?,
	sessionId: string?, -- this server's lease on the record (nil when it holds none)
	dirty: boolean,
	savedAt: number, -- last durable write (load time until the first write)
	loadedAt: number,
	transient: boolean,
	inboxSeen: number,
	consumed: number, -- applied in memory, removed by the next write
	failed: number, -- handler errors waiting for a retry
}

-- Read-only facts about one entry for diagnostics (Systems/DevInspectorSystem). Never the profile.
function ProfileService.inspect(userId: number): Inspection?
	local entry = entries[userId]
	if not entry then
		return nil
	end
	local consumed, failed = 0, 0
	for _ in entry.consumed do
		consumed += 1
	end
	for _ in entry.failed do
		failed += 1
	end
	return {
		state = entry.state,
		reason = entry.reason,
		sessionId = entry.sessionId,
		dirty = entry.dirty,
		savedAt = entry.savedAt,
		loadedAt = entry.loadedAt,
		transient = entry.transient,
		inboxSeen = entry.inboxSeen,
		consumed = consumed,
		failed = failed,
	}
end

-- Every user with an entry on this server (diagnostics).
function ProfileService.users(): { number }
	local users = {}
	for userId in entries do
		table.insert(users, userId)
	end
	table.sort(users)
	return users
end

-- Test seam: forget every loaded profile and go back to a fresh memory store.
function ProfileService.resetForTests()
	entries = {}
	handlers = {}
	lostListeners = {}
	closing = false
	env = defaultEnvironment()
end

return ProfileService
