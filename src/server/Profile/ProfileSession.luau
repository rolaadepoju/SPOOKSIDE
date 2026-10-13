--!strict
-- The session-lock protocol over one stored profile record. Pure and engine-free: every function
-- here is a transform for an atomic read-modify-write (DataStore UpdateAsync in Roblox, the memory
-- store elsewhere). Transforms may run more than once, so they never touch anything but the copy
-- they return and the outcome table they fill in. ProfileService drives them; specs run them
-- against fake stores. Design and failure analysis: docs/architecture/PERSISTENCE.md.
--
-- Record (one key per player, `player_<userId>`):
--   Data     the profile (nil until first saved; a non-table value is corruption)
--   Session  { Id, JobId, PlaceId, At, Started } of the owning server, nil when free
--   Release  { By, At }: another server asked the owner to hand the session over
--   Inbox    { [messageId]: { Kind, At, Body } }: updates sent while someone else may own it
--   Meta     { Protocol, Created, Saved, Writes, Loads }
--
-- Invariants:
--   * Data is written only by the session owner, and only inside a transform that sees its own
--     Session.Id. A server that lost its session (stolen after a crash, or handed over) can never
--     overwrite the new owner's data: its save cancels and reports "lost".
--   * Data from a newer schema is never written by this server (read-only, no session taken).
--   * Corrupt records are never overwritten.

local ProfileSession = {}

-- Durable key/value storage with an atomic read-modify-write per key (DataStore UpdateAsync).
-- `transform(old)` returns the new value, or nil to leave storage untouched; it may run more than
-- once and must not yield. Returns false (and an error text) when the request did not complete.
export type RecordStore = {
	name: string,
	update: (key: string, transform: (any) -> any) -> (boolean, string?),
}

export type Me = { id: string, jobId: string, placeId: number }

export type Policy = {
	staleAfter: number,
	releaseGrace: number,
	knownVersion: number,
	inboxCap: number,
	protocol: number,
}

export type AcquireOutcome = {
	kind: "acquired" | "busy" | "readOnly" | "corrupt",
	data: any, -- raw stored Data (copy) when acquired or read-only
	inbox: { [string]: any },
	stolen: boolean,
	created: boolean,
	requested: boolean, -- this attempt wrote a release request
	owner: { [string]: any }?, -- the foreign session (busy)
}

export type WriteOutcome = {
	kind: "saved" | "released" | "handedOver" | "lost" | "corrupt",
	inbox: { [string]: any }, -- messages waiting in storage (for the owner to apply)
}

local function copy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in value do
		out[key] = copy(inner)
	end
	return out
end
ProfileSession.copy = copy

local function versionOf(data: any): number
	local version = data.Version or data.version
	return if typeof(version) == "number" then version else 0
end

local function newRecord(now: number, policy: Policy): { [string]: any }
	return {
		Data = nil,
		Session = nil,
		Release = nil,
		Inbox = {},
		Meta = { Protocol = policy.protocol, Created = now, Saved = 0, Writes = 0, Loads = 0 },
	}
end

-- Shapes a stored value into a record, or nil when it is not one (corruption).
local function normalize(old: any, now: number, policy: Policy): { [string]: any }?
	if old == nil then
		return newRecord(now, policy)
	end
	if typeof(old) ~= "table" then
		return nil
	end
	local record = copy(old)
	if record.Data ~= nil and typeof(record.Data) ~= "table" then
		return nil
	end
	if typeof(record.Inbox) ~= "table" then
		record.Inbox = {}
	end
	if typeof(record.Meta) ~= "table" then
		record.Meta =
			{ Protocol = policy.protocol, Created = now, Saved = 0, Writes = 0, Loads = 0 }
	end
	if record.Session ~= nil and typeof(record.Session) ~= "table" then
		record.Session = nil
	end
	if record.Release ~= nil and typeof(record.Release) ~= "table" then
		record.Release = nil
	end
	return record
end

function ProfileSession.key(userId: number): string
	return "player_" .. tostring(userId)
end

function ProfileSession.isStale(session: { [string]: any }, now: number, policy: Policy): boolean
	local at = session.At
	return typeof(at) ~= "number" or now - at >= policy.staleAfter
end

-- Take the session. `mayRequest`: when a live foreign owner holds it, leave a release request
-- (only loaders for a player who is actually here do this; settling an absent player never asks
-- the server they are playing on to let go).
function ProfileSession.acquire(
	old: any,
	me: Me,
	now: number,
	policy: Policy,
	mayRequest: boolean
): (any, AcquireOutcome)
	local outcome: AcquireOutcome = {
		kind = "corrupt",
		data = nil,
		inbox = {},
		stolen = false,
		created = old == nil,
		requested = false,
		owner = nil,
	}
	local record = normalize(old, now, policy)
	if not record then
		return nil, outcome
	end
	outcome.inbox = copy(record.Inbox)
	if record.Data ~= nil and versionOf(record.Data) > policy.knownVersion then
		outcome.kind = "readOnly"
		outcome.data = copy(record.Data)
		return nil, outcome -- view only: no lease, no write
	end
	local session = record.Session
	if session and session.Id ~= me.id then
		local release = record.Release
		local askedByMe = release ~= nil and release.By == me.id
		local graceOver = askedByMe
			and typeof(release.At) == "number"
			and now - release.At >= policy.releaseGrace
		if ProfileSession.isStale(session, now, policy) or graceOver then
			outcome.stolen = true
		else
			outcome.kind = "busy"
			outcome.owner = copy(session)
			outcome.data = copy(record.Data) -- a detached, never-saved view for absent players
			if mayRequest and not askedByMe then
				record.Release = { By = me.id, At = now }
				outcome.requested = true
				return record, outcome
			end
			return nil, outcome
		end
	end
	record.Session = { Id = me.id, JobId = me.jobId, PlaceId = me.placeId, At = now, Started = now }
	record.Release = nil
	record.Meta.Loads = (tonumber(record.Meta.Loads) or 0) + 1
	record.Meta.Protocol = policy.protocol
	outcome.kind = "acquired"
	outcome.data = copy(record.Data)
	return record, outcome
end

-- Owner write. `data` nil keeps the stored Data (used to release without touching it, e.g. after a
-- failed migration). `consumed` lists inbox message ids already applied to `data`; they are
-- removed in the same write, so a message is never lost and never applied from storage twice.
-- `release`: free the session after writing. A pending release request from another server is
-- honoured here too (outcome "handedOver").
function ProfileSession.write(
	old: any,
	sessionId: string,
	data: any,
	consumed: { [string]: boolean },
	now: number,
	policy: Policy,
	release: boolean
): (any, WriteOutcome)
	local outcome: WriteOutcome = { kind = "lost", inbox = {} }
	local record = normalize(old, now, policy)
	if not record then
		outcome.kind = "corrupt"
		return nil, outcome
	end
	local session = record.Session
	if not session or session.Id ~= sessionId then
		return nil, outcome
	end
	if data ~= nil then
		record.Data = copy(data)
	end
	for id in consumed do
		record.Inbox[id] = nil
	end
	outcome.inbox = copy(record.Inbox)
	record.Meta.Saved = now
	record.Meta.Writes = (tonumber(record.Meta.Writes) or 0) + 1
	local requested = record.Release ~= nil and record.Release.By ~= sessionId
	if release or requested then
		record.Session = nil
		record.Release = nil
		outcome.kind = if release then "released" else "handedOver"
	else
		session.At = now
		outcome.kind = "saved"
	end
	return record, outcome
end

export type DeliverOutcome = { kind: "queued" | "duplicate" | "full" | "corrupt" }

-- Drops a message into the player's inbox whoever owns the session. Idempotent by message id.
function ProfileSession.deliver(
	old: any,
	messageId: string,
	kind: string,
	body: any,
	now: number,
	policy: Policy
): (any, DeliverOutcome)
	local record = normalize(old, now, policy)
	if not record then
		return nil, { kind = "corrupt" }
	end
	if record.Inbox[messageId] ~= nil then
		return nil, { kind = "duplicate" }
	end
	local count = 0
	for _ in record.Inbox do
		count += 1
	end
	if count >= policy.inboxCap then
		return nil, { kind = "full" }
	end
	record.Inbox[messageId] = { Kind = kind, At = now, Body = copy(body) }
	return record, { kind = "queued" }
end

-- Inbox messages in delivery order (oldest first, id as tie-break) for deterministic application.
function ProfileSession.ordered(inbox: { [string]: any }): { { id: string, message: any } }
	local list = {}
	for id, message in inbox do
		if typeof(message) == "table" then
			table.insert(list, { id = id, message = message })
		end
	end
	table.sort(list, function(a, b)
		local at, bt = tonumber(a.message.At) or 0, tonumber(b.message.At) or 0
		if at ~= bt then
			return at < bt
		end
		return a.id < b.id
	end)
	return list
end

return table.freeze(ProfileSession)
