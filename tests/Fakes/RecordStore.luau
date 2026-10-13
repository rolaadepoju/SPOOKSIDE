--!strict
-- A DataStore-like record store and a fake ProfileService environment for persistence specs.
-- Values are deep-copied in and out (serialization). Failure injection: `down` fails every call,
-- `failNext(n)` fails the next n calls, `failWrites` lets reads succeed but refuses every write.
-- `writes` counts committed writes. Another "server" is modelled by running ProfileSession
-- transforms on the same store (see `otherServer`).

local ServerScriptService = game:GetService("ServerScriptService")
local ProfileSession = require(ServerScriptService.Server.Profile.ProfileSession)
local ProfileStoreConfig = require(ServerScriptService.Server.Profile.ProfileStoreConfig)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)

local RecordStore = {}

local copy = ProfileSession.copy

function RecordStore.new()
	local data: { [string]: any } = {}
	local self: any = {
		name = "fake",
		down = false,
		failures = 0,
		failWrites = false,
		writes = 0,
		calls = 0,
		data = data,
		-- Runs inside every update after the stored value is read, before the transform: lets a
		-- spec model another server writing in between (UpdateAsync would retry the transform).
		beforeTransform = nil :: ((key: string) -> ())?,
	}
	function self.failNext(n: number)
		self.failures = n
	end
	self.update = function(key: string, transform: (any) -> any)
		self.calls += 1
		if self.down then
			return false, "store down"
		end
		if self.failures > 0 then
			self.failures -= 1
			error("502: request throttled")
		end
		local hook = self.beforeTransform
		if hook then
			self.beforeTransform = nil
			hook(key)
		end
		local nextValue = transform(copy(data[key]))
		if nextValue == nil then
			return true, nil
		end
		if self.failWrites then
			return false, "write refused"
		end
		data[key] = copy(nextValue)
		self.writes += 1
		return true, nil
	end
	function self.record(userId: number): any
		return copy(data[ProfileSession.key(userId)])
	end
	-- Stores a profile as if a previous session had saved and released it.
	function self.seed(userId: number, profile: any)
		data[ProfileSession.key(userId)] = {
			Data = copy(profile),
			Session = nil,
			Release = nil,
			Inbox = {},
			Meta = { Protocol = 1, Created = 0, Saved = 0, Writes = 1, Loads = 1 },
		}
	end
	function self.raw(userId: number, value: any)
		data[ProfileSession.key(userId)] = copy(value)
	end
	return self
end

function RecordStore.policy(): ProfileSession.Policy
	return {
		staleAfter = ProfileStoreConfig.STALE_AFTER_SECONDS,
		releaseGrace = ProfileStoreConfig.RELEASE_GRACE_SECONDS,
		knownVersion = ProfileSchema.VERSION,
		inboxCap = ProfileStoreConfig.INBOX_CAP,
		protocol = ProfileStoreConfig.PROTOCOL,
	}
end

-- Another server sharing the store, driven by hand.
function RecordStore.otherServer(store: any, clock: any, sessionId: string)
	local me = { id = sessionId, jobId = "job-" .. sessionId, placeId = 2 }
	local other = {}
	function other.acquire(userId: number, mayRequest: boolean?): any
		local outcome
		store.update(ProfileSession.key(userId), function(old)
			local value, result = ProfileSession.acquire(
				old,
				me,
				clock.now(),
				RecordStore.policy(),
				mayRequest == true
			)
			outcome = result
			return value
		end)
		return outcome
	end
	function other.write(userId: number, profile: any, release: boolean): any
		local outcome
		store.update(ProfileSession.key(userId), function(old)
			local value, result = ProfileSession.write(
				old,
				sessionId,
				profile,
				{},
				clock.now(),
				RecordStore.policy(),
				release
			)
			outcome = result
			return value
		end)
		return outcome
	end
	return other
end

-- Drops a message into a player's inbox the way any server does (ProfileSession.deliver), without
-- going through ProfileService: a stand-in for `sendMessage` on another server.
function RecordStore.sender(store: any, clock: any)
	return function(userId: number, messageId: string, kind: string, body: any): (boolean, string)
		local outcome: any = nil
		local ok = store.update(ProfileSession.key(userId), function(old)
			local value, result = ProfileSession.deliver(
				old,
				messageId,
				kind,
				body,
				clock.now(),
				RecordStore.policy()
			)
			outcome = result
			return value
		end)
		if not ok or not outcome then
			return false, "storeUnavailable"
		end
		return outcome.kind == "queued" or outcome.kind == "duplicate", outcome.kind
	end
end

-- A ProfileService environment over `store` with a manual clock: `wait` advances the clock and
-- runs `onWait` (where a spec lets other servers act while this one is waiting). `prefix` names
-- the server's session ids, so a spec can play several servers on one store in turn.
function RecordStore.environment(store: any, clock: any, prefix: string?)
	local present: { [number]: boolean } = {}
	local counter = 0
	local harness: any = { present = present, waits = 0, onWait = nil }
	harness.env = {
		store = store,
		now = clock.now,
		wait = function(seconds: number)
			harness.waits += 1
			assert(harness.waits < 10_000, "runaway wait loop")
			clock.advance(seconds)
			if harness.onWait then
				harness.onWait()
			end
		end,
		newSessionId = function()
			counter += 1
			return (prefix or "A") .. "-" .. counter
		end,
		jobId = "job-" .. (prefix or "A"),
		placeId = 1,
		isPresent = function(userId: number)
			return present[userId] == true
		end,
	}
	return harness
end

return RecordStore
