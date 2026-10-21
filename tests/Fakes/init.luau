--!strict
-- In-memory fakes for the platform ports (src/server/Platform/Ports). Deterministic: a manual
-- clock, TTL expiry on that clock, failure injection, and recorded teleports. Several fake
-- "servers" can share one store set to model cross-server races.

local Fakes = {}

export type FakeClock = { now: () -> number, advance: (number) -> (), set: (number) -> () }

function Fakes.clock(start: number?): FakeClock
	local t = start or 1000
	return {
		now = function()
			return t
		end,
		advance = function(seconds: number)
			t += seconds
		end,
		set = function(value: number)
			t = value
		end,
	}
end

-- A MemoryStore-like map. `down = true` makes every call fail (outage); `failNext(n)` fails the
-- next n calls. Values are deep-copied in and out, like serialization.
function Fakes.store(clock: FakeClock)
	local data: { [string]: { value: any, expiresAt: number } } = {}
	local self: any = { down = false, failures = 0, calls = 0, retryTransforms = true }
	local function copy(value: any): any
		if typeof(value) ~= "table" then
			return value
		end
		local out = {}
		for k, v in value do
			out[k] = copy(v)
		end
		return out
	end
	local function live(key: string): any
		local entry = data[key]
		if entry and entry.expiresAt <= clock.now() then
			data[key] = nil
			entry = nil
		end
		return entry
	end
	local function failing(): boolean
		self.calls += 1
		if self.down then
			return true
		end
		if self.failures > 0 then
			self.failures -= 1
			return true
		end
		return false
	end
	function self.failNext(n: number)
		self.failures = n
	end
	self.get = function(key: string)
		if failing() then
			return false, nil
		end
		local entry = live(key)
		return true, entry and copy(entry.value)
	end
	self.set = function(key: string, value: any, ttl: number)
		if failing() then
			return false
		end
		data[key] = { value = copy(value), expiresAt = clock.now() + ttl }
		return true
	end
	self.update = function(key: string, transform: (any) -> any, ttl: number)
		if failing() then
			return false, nil
		end
		local entry = live(key)
		if self.retryTransforms and entry then
			-- Roblox may run a transform more than once; the first run here sees a stale nil.
			transform(nil)
		end
		local new = transform(entry and copy(entry.value))
		if new == nil then
			return true, entry and copy(entry.value)
		end
		data[key] = { value = copy(new), expiresAt = clock.now() + ttl }
		return true, copy(new)
	end
	self.remove = function(key: string)
		if failing() then
			return false
		end
		data[key] = nil
		return true
	end
	self.list = function(limit: number)
		if failing() then
			return false, {}
		end
		local keys = {}
		for key in data do
			if live(key) then
				table.insert(keys, key)
			end
		end
		table.sort(keys)
		local out = {}
		for index = 1, math.min(limit, #keys) do
			table.insert(out, { key = keys[index], value = copy(data[keys[index]].value) })
		end
		return true, out
	end
	self.raw = data
	return self
end

function Fakes.stores(clock: FakeClock)
	return {
		casual = Fakes.store(clock),
		customs = Fakes.store(clock),
		rankedQueue = Fakes.store(clock),
		rankedLeases = Fakes.store(clock),
		rankedAssignments = Fakes.store(clock),
		matches = Fakes.store(clock),
		reconnect = Fakes.store(clock),
		parties = Fakes.store(clock),
		presence = Fakes.store(clock),
	}
end

-- Records teleports; `fail = true` (or failUsers[userId]) makes them fail synchronously, and
-- `asyncFail(userId, reason)` fires the TeleportInitFailed-style callback later.
function Fakes.teleport()
	local self: any = { calls = {}, fail = false, failUsers = {}, callbacks = {} }
	self.teleport = function(target: any, userIds: { number }, data: any)
		table.insert(self.calls, { target = target, userIds = table.clone(userIds), data = data })
		if self.fail then
			return false, "teleport unavailable"
		end
		for _, userId in userIds do
			if self.failUsers[userId] then
				return false, "teleport failed for " .. userId
			end
		end
		return true, nil
	end
	self.onFailure = function(callback: (number, string) -> ())
		table.insert(self.callbacks, callback)
	end
	function self.asyncFail(userId: number, reason: string)
		for _, callback in self.callbacks do
			callback(userId, reason)
		end
	end
	return self
end

function Fakes.reservations()
	local self: any = { count = 0, fail = false }
	self.reserve = function(placeId: number)
		if self.fail then
			return false, nil, nil
		end
		self.count += 1
		return true, string.format("ACCESS-%d-%d", placeId, self.count), "psid-" .. self.count
	end
	return self
end

function Fakes.places(roles: { [string]: number }?)
	local map = roles or { Router = 100, Beginner = 101, Hub = 102, Match = 103, Tutorial = 104 }
	return {
		placeFor = function(role: string)
			return map[role]
		end,
		roleOf = function(placeId: number)
			for role, id in map do
				if id == placeId then
					return role
				end
			end
			return nil
		end,
	}
end

function Fakes.premium(members: { [number]: boolean }?)
	local self: any = { members = members or {}, down = false, calls = 0 }
	self.isPremium = function(userId: number)
		self.calls += 1
		if self.down then
			return false, false
		end
		return true, self.members[userId] == true
	end
	return self
end

-- PolicyService fake: `restricted[userId] = true` restricts a player; `down = true` simulates a
-- failed PolicyService call, which must fail CLOSED (restricted).
function Fakes.policy(restricted: { [number]: boolean }?)
	local self: any = { restricted = restricted or {}, down = false, calls = 0 }
	self.paidRandomRestricted = function(userId: number)
		self.calls += 1
		if self.down then
			return true
		end
		return self.restricted[userId] == true
	end
	return self
end

function Fakes.groups(ranks: { [number]: number }?)
	local self: any = { ranks = ranks or {}, down = false }
	self.membership = function(userId: number, _groupId: number)
		if self.down then
			return false, false, 0
		end
		local rank = self.ranks[userId] or 0
		return true, rank > 0, rank
	end
	return self
end

function Fakes.friends(pairs: { { number } }?)
	local self: any = { pairs = pairs or {}, down = false }
	self.areFriends = function(a: number, b: number)
		if self.down then
			return false, false
		end
		for _, pair in self.pairs do
			if (pair[1] == a and pair[2] == b) or (pair[1] == b and pair[2] == a) then
				return true, true
			end
		end
		return true, false
	end
	self.list = function(userId: number)
		if self.down then
			return false, {}
		end
		local out = {}
		for _, pair in self.pairs do
			if pair[1] == userId then
				table.insert(out, pair[2])
			elseif pair[2] == userId then
				table.insert(out, pair[1])
			end
		end
		return true, out
	end
	return self
end

function Fakes.push()
	local self: any = { sent = {} }
	self.send = function(userId: number, topic: string, data: any)
		table.insert(self.sent, { userId = userId, topic = topic, data = data })
	end
	function self.last(userId: number, topic: string): any
		for index = #self.sent, 1, -1 do
			local item = self.sent[index]
			if item.userId == userId and item.topic == topic then
				return item.data
			end
		end
		return nil
	end
	return self
end

function Fakes.leaderboards()
	local self: any = { boards = {}, down = false }
	self.write = function(key: string, userId: number, value: number, aggregate: string)
		if self.down then
			return false
		end
		local board = self.boards[key] or {}
		self.boards[key] = board
		board[userId] = if aggregate == "set" then value else (board[userId] or 0) + value
		return true
	end
	self.read = function(key: string, pageSize: number, page: number)
		if self.down then
			return false, {}
		end
		local rows = {}
		for userId, value in self.boards[key] or {} do
			table.insert(rows, { userId = userId, value = value })
		end
		table.sort(rows, function(a, b)
			if a.value ~= b.value then
				return a.value > b.value
			end
			return a.userId < b.userId
		end)
		local out = {}
		for index = (page - 1) * pageSize + 1, math.min(#rows, page * pageSize) do
			table.insert(out, rows[index])
		end
		return true, out
	end
	self.scores = function(key: string, userIds: { number })
		if self.down then
			return false, {}
		end
		local out = {}
		local board = self.boards[key] or {}
		for _, userId in userIds do
			out[userId] = board[userId]
		end
		return true, out
	end
	return self
end

function Fakes.reports()
	local self: any = { submitted = {}, down = false }
	self.submit = function(report: any)
		if self.down then
			return false
		end
		table.insert(self.submitted, report)
		return true
	end
	return self
end

-- The feedback port: canned server facts per player, and a relay that records what it was given
-- (`down = true`: delivery fails).
function Fakes.feedback()
	local self: any = { delivered = {}, down = false, facts = {} }
	self.facts = function(userId: number)
		return {
			username = "player" .. userId,
			displayName = "Player " .. userId,
			build = "place v42",
			studio = false,
			casualState = "social",
			modeId = "keep_the_pumpkin",
			mapId = "crooked_suburb",
			phase = "Waiting",
		}
	end
	self.deliver = function(report: any)
		if self.down then
			return false, "relay unreachable"
		end
		table.insert(self.delivered, report)
		return true, nil
	end
	return self
end

function Fakes.players(userIds: { number }?)
	local self: any = { here = {} }
	for _, id in userIds or {} do
		self.here[id] = true
	end
	self.isHere = function(userId: number)
		return self.here[userId] == true
	end
	self.list = function()
		local out = {}
		for id in self.here do
			table.insert(out, id)
		end
		table.sort(out)
		return out
	end
	function self.join(userId: number)
		self.here[userId] = true
	end
	function self.leave(userId: number)
		self.here[userId] = nil
	end
	return self
end

-- Loaded profiles keyed by userId (the persistence layer's job in production).
function Fakes.profiles(ProfileSchema: any)
	local self: any = { loaded = {}, readOnly = {}, dirty = {}, commitFails = false, commits = 0 }
	-- A brand-new profile: it has not played The First Knock yet (routes to the Tutorial).
	function self.addNew(userId: number, mutate: ((any) -> ())?)
		local profile = ProfileSchema.default()
		if mutate then
			mutate(profile)
		end
		self.loaded[userId] = profile
		return profile
	end
	-- A returning player: The First Knock is done (Onboarding version 1), so routing follows the
	-- level exactly as before the tutorial existed, and they own the whole launch roster (as every
	-- profile from before roster progression does, ProfileMigrations step 3). Most specs are about
	-- these players; roster specs build new players with `addNew`.
	function self.add(userId: number, mutate: ((any) -> ())?)
		return self.addNew(userId, function(profile)
			profile.Onboarding.TutorialVersionCompleted = 1
			profile.Onboarding.TutorialRewardVersionClaimed = 1
			for _, monster in { "werewolf", "witch", "ghost", "skeleton" } do
				profile.Inventory.Monsters[monster] = true
				profile.Roster.Unlocked[monster] = "legacy"
			end
			profile.Roster.Grandfathered = true
			if mutate then
				mutate(profile)
			end
		end)
	end
	self.get = function(userId: number)
		return self.loaded[userId], self.readOnly[userId] == true
	end
	self.update = function(userId: number, mutate: (any) -> any)
		local profile = self.loaded[userId]
		if not profile or self.readOnly[userId] then
			return false, nil
		end
		local result = mutate(profile)
		self.dirty[userId] = true
		return true, result
	end
	self.commit = function(userId: number)
		if self.commitFails or not self.loaded[userId] then
			return false
		end
		self.commits += 1
		self.dirty[userId] = nil
		return true
	end
	return self
end

-- The player's character on this server: records every social-body change. `social[userId] = false`
-- makes that player a gameplay actor (nothing is worn).
function Fakes.bodies()
	local self: any = { worn = {}, social = {}, emotes = {}, flair = {} }
	self.wearSocial = function(userId: number, monster: string, skin: string)
		if self.social[userId] == false then
			return false
		end
		table.insert(self.worn, { userId = userId, monster = monster, skin = skin })
		return true
	end
	self.setFlair = function(
		userId: number,
		title: string?,
		titleStyle: string?,
		nameplate: string?,
		pumpkinSkin: string?
	)
		table.insert(self.flair, {
			userId = userId,
			title = title,
			titleStyle = titleStyle,
			nameplate = nameplate,
			pumpkinSkin = pumpkinSkin,
		})
	end
	self.playEmote = function(userId: number, monster: string, itemId: string)
		if self.social[userId] == false then
			return false
		end
		table.insert(self.emotes, { userId = userId, monster = monster, itemId = itemId })
		return true
	end
	return self
end

-- Strict: an event that breaks its contract (Shared/Analytics/AnalyticsEvents) fails the spec.
function Fakes.analytics()
	local AnalyticsEvents =
		require(game:GetService("ReplicatedStorage").Shared.Analytics.AnalyticsEvents)
	local self: any = { events = {} }
	self.emit = function(name: string, payload: any)
		local problems = AnalyticsEvents.validate(name, payload)
		assert(#problems == 0, "analytics contract: " .. table.concat(problems, "; "))
		table.insert(self.events, { name = name, payload = payload })
	end
	function self.count(name: string): number
		local n = 0
		for _, event in self.events do
			if event.name == name then
				n += 1
			end
		end
		return n
	end
	return self
end

-- Game Pass ownership fake: `owners[userId][gamePassId] = true`; `down = true` simulates a failed
-- UserOwnsGamePassAsync (ok=false). `calls` counts lookups so the session cache can be checked.
function Fakes.gamePasses(owners: { [number]: { [number]: boolean } }?)
	local self: any = { owners = owners or {}, down = false, calls = 0 }
	self.owns = function(userId: number, gamePassId: number)
		self.calls += 1
		if self.down then
			return false, false
		end
		local own = self.owners[userId]
		return true, own ~= nil and own[gamePassId] == true
	end
	return self
end

-- Badge fake: `held[userId][badgeId] = true` is a held badge; `down = true` fails every call
-- (ok=false); `declineAward = true` makes AwardBadge answer ok with awarded=false (Roblox declined).
-- `awards` lists every award that really happened, in order.
function Fakes.badges()
	local self: any = { held = {}, down = false, declineAward = false, awards = {}, calls = 0 }
	self.award = function(userId: number, badgeId: number)
		self.calls += 1
		if self.down then
			return false, false
		end
		if self.declineAward then
			return true, false
		end
		local mine = self.held[userId]
		if mine == nil then
			mine = {}
			self.held[userId] = mine
		end
		if mine[badgeId] then
			return true, false
		end
		mine[badgeId] = true
		table.insert(self.awards, { userId = userId, badgeId = badgeId })
		return true, true
	end
	self.has = function(userId: number, badgeId: number)
		self.calls += 1
		if self.down then
			return false, false
		end
		local mine = self.held[userId]
		return true, mine ~= nil and mine[badgeId] == true
	end
	return self
end

function Fakes.ids(prefix: string?)
	local n = 0
	return {
		newId = function()
			n += 1
			return string.format("%s%06d", prefix or "id-", n)
		end,
	}
end

-- A full context for one fake server. Pass `shared` stores to put two servers on one backend.
function Fakes.context(options: { [string]: any }?)
	local opts = options or {}
	local clock = opts.clock or Fakes.clock()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ProfileSchema = require(ReplicatedStorage.Shared.Profile.ProfileSchema)
	return {
		clock = clock,
		ids = opts.ids or Fakes.ids(opts.idPrefix),
		jobId = opts.jobId or "job-hub-1",
		placeId = opts.placeId or 102,
		places = opts.places or Fakes.places(),
		stores = opts.stores or Fakes.stores(clock),
		teleport = opts.teleport or Fakes.teleport(),
		reservations = opts.reservations or Fakes.reservations(),
		premium = opts.premium or Fakes.premium(),
		groups = opts.groups or Fakes.groups(),
		friends = opts.friends or Fakes.friends(),
		players = opts.players or Fakes.players(),
		profiles = opts.profiles or Fakes.profiles(ProfileSchema),
		analytics = opts.analytics or Fakes.analytics(),
		push = opts.push or Fakes.push(),
		reports = opts.reports or Fakes.reports(),
		feedback = opts.feedback or Fakes.feedback(),
		leaderboards = opts.leaderboards or Fakes.leaderboards(),
		bodies = opts.bodies or Fakes.bodies(),
		policy = opts.policy or Fakes.policy(),
		gamePasses = opts.gamePasses or Fakes.gamePasses(),
		badges = opts.badges or Fakes.badges(),
	}
end

-- The match rules of the fake environment: its Match place builds the dev maps and Crooked Suburb.
Fakes.TEST_ENVIRONMENT = table.freeze({
	name = "test",
	matchMaps = table.freeze({
		greybox_arena = true,
		dev_greybox_yard = true,
		crooked_suburb = true,
	}),
})

-- A whole platform server on fakes: context, PlatformServer and the RemoteGateway with every
-- handler set. `options.role` picks the place role (default Hub); pass `stores` to share a
-- backend between several fake servers.
-- A Hub's same-server Casual host over the real session (Platform/HubCasualSession) with the round
-- under the test's control (`host.round`). Every move it decided is recorded in `host.moves`, so a
-- spec can check that nothing ever travels.
function Fakes.casualHost(round: any?, config: any?)
	local HubCasualSession =
		require(game:GetService("ServerScriptService").Server.Platform.HubCasualSession)
	local self: any = {
		session = HubCasualSession.new(config),
		moves = {},
		round = round or {
			matchId = "hub-round-1",
			modeId = "keep_the_pumpkin",
			mapId = "crooked_suburb",
			phase = "Waiting",
			joinInProgress = true,
			joinCutoff = 99,
			participants = 0,
			capacity = 16,
			minPlayers = 1,
			ready = {},
			settled = false,
		},
	}
	local function apply(decision: any)
		for _, move in decision.moves do
			table.insert(self.moves, move)
		end
		return HubCasualSession.result(decision)
	end
	self.play = function(userId: number)
		return apply(HubCasualSession.play(self.session, userId, self.round))
	end
	self.playNext = function(userId: number)
		return apply(HubCasualSession.playNext(self.session, userId, self.round))
	end
	self.returnToSocial = function(userId: number)
		return apply(HubCasualSession.returnToSocial(self.session, userId, self.round))
	end
	self.view = function(userId: number)
		return HubCasualSession.view(self.session, userId, self.round)
	end
	return self
end

-- Marks a catalog row finished the way the real pipeline does (Catalog/CosmeticReadiness): FINAL
-- art plus its runtime reference (a skin's MonsterSkins template name).
function Fakes.finish(item: any)
	item.art = "FINAL"
	if item.kind == "skin" and item.previewRef == nil then
		local SkinTemplates =
			require(game:GetService("ReplicatedStorage").Shared.Catalog.SkinTemplates)
		item.previewRef = SkinTemplates.templateName(item.id)
	end
end

-- The shipped launch catalog with every crate item's art FINISHED. A crate only rolls finished art
-- (Meta/Crate.isEligible) and the shipped catalog is mostly PLANNED stubs, so specs of the crate's
-- mechanics (pools, odds, duplicate protection, exactly-once) roll from this fixture instead.
function Fakes.finishedLaunchCatalog()
	local LaunchCatalog = require(game:GetService("ReplicatedStorage").Shared.Catalog.LaunchCatalog)
	local def = LaunchCatalog.seed()
	for _, item in def.items do
		if item.crateEligible then
			Fakes.finish(item)
		end
	end
	return LaunchCatalog.new(def)
end

function Fakes.platform(options: { [string]: any }?)
	local opts = options or {}
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Platform = game:GetService("ServerScriptService").Server.Platform
	local LiveConfig = require(ReplicatedStorage.Shared.Flags.LiveConfig)
	local PlatformServer = require(Platform.PlatformServer)
	local RemoteGateway = require(Platform.RemoteGateway)
	local ctx = Fakes.context(opts)
	-- Default: a test environment whose Match place carries the dev maps (Matchmaking/MatchMapRules).
	-- Pass `live` (e.g. LiveConfig.default()) for production rules.
	-- The shipped config runs Season 1 (a real-date pass window). The fake clock lives in 1970, so
	-- the fake platform carries no pass window unless a spec sets one (or passes `live`); specs
	-- that install env.currentPass themselves keep it.
	local settings = table.clone(opts.settings or { ["custom.allowDevMaps"] = true })
	if settings["battlePass.startsAt"] == nil and settings["battlePass.endsAt"] == nil then
		settings["battlePass.startsAt"] = 0
		settings["battlePass.endsAt"] = 0
	end
	local live = opts.live
		or LiveConfig.withEnvironment(
			LiveConfig.resolve(opts.flags, settings, opts.events),
			Fakes.TEST_ENVIRONMENT
		)
	local server =
		PlatformServer.new(ctx, opts.role or "Hub", live, opts.env, Random.new(opts.seed or 7))
	if opts.launchCatalog then
		-- The store sells from this catalog (StoreHandlers.catalogOf), e.g. finishedLaunchCatalog().
		(server.env :: any).launchCatalog = opts.launchCatalog
	end
	local gateway = RemoteGateway.new(server, {
		require(Platform.Handlers.PartyHandlers).routes(),
		require(Platform.Handlers.MatchHandlers).routes(),
		require(Platform.Handlers.RewardHandlers).routes(),
		require(Platform.Handlers.QueryHandlers).routes(),
		require(Platform.Handlers.ProgressHandlers).routes(),
		require(Platform.Handlers.ModerationHandlers).routes(),
		require(Platform.Handlers.HubHandlers).routes(),
		require(Platform.Handlers.LoadoutHandlers).routes(),
		require(Platform.Handlers.FeedbackHandlers).routes(),
		require(Platform.Handlers.TutorialHandlers).routes(),
		require(Platform.Handlers.RosterHandlers).routes(),
		require(Platform.Handlers.StoreHandlers).routes(),
		require(Platform.Handlers.PassHandlers).routes(),
		require(Platform.Handlers.CustomHandlers).routes(),
		require(Platform.Handlers.SocialHandlers).routes(),
		require(Platform.Handlers.UxReportHandlers).routes(),
	})
	-- A Hub hosts its own public Casual rotation (pass `casualHost = false` for a Hub without one).
	-- THE YARD (Beginner role) hosts the same rounds only when a spec asks (`yardHost = true`, with
	-- an optional `casualConfig` carrying the Yard's Policy): other Beginner specs keep the old
	-- local-phase wiring.
	local hostsRounds = (server.role == "Hub" and opts.casualHost ~= false)
		or (server.role == "Beginner" and opts.yardHost)
	if hostsRounds then
		server.casualHost = opts.casualHost or Fakes.casualHost(opts.casualRound, opts.casualConfig)
	end
	local self: any = { ctx = ctx, server = server, gateway = gateway }
	-- A reserved Casual Match server (the dedicated-session path; public PLAY never reaches it).
	function self.dedicatedCasual(userId: number, payload: any?)
		local MatchHandlers = require(Platform.Handlers.MatchHandlers)
		return MatchHandlers.dedicatedCasual(server, userId, payload or {})
	end
	-- A player joins this server with a loaded profile (a returning player: The First Knock done).
	function self.join(userId: number, mutate: ((any) -> ())?)
		ctx.players.join(userId)
		return ctx.profiles.add(userId, mutate)
	end
	-- A brand-new player joins (their profile has not played The First Knock).
	function self.joinNew(userId: number, mutate: ((any) -> ())?)
		ctx.players.join(userId)
		return ctx.profiles.addNew(userId, mutate)
	end
	function self.request(userId: number, intent: string, payload: any?)
		return RemoteGateway.handle(gateway, userId, intent, payload)
	end
	return self
end

-- Makes a profile Ranked-eligible.
function Fakes.rankedReady(profile: any)
	profile.Progression.Level = 12
	profile.Tutorial.Completed = true
	profile.CasualStats.Matches = 20
	profile.Beginner.Graduated = true
end

return Fakes
