--!strict
-- Adapter interfaces between the platform services and Roblox. Services in this folder depend
-- only on these shapes; `Roblox/` implements them with engine APIs, and the headless specs use
-- in-memory fakes (tests/Fakes). Nothing here yields by contract except where a Roblox call
-- would (stores, teleports, membership checks); services treat every port call as fallible.
--
-- Every port returns an explicit `ok` first: a Roblox request can fail (throttling, outages), and
-- the services must fail SAFE (deny, retry later), never fail open.

export type Clock = {
	now: () -> number, -- server time in seconds (os.time / workspace:GetServerTimeNow)
}

-- One logical ephemeral map (MemoryStore HashMap in Roblox). Values are plain tables.
-- `update` is atomic per key: `transform(old)` returns the new value, or nil to leave it as is.
export type KVStore = {
	get: (key: string) -> (boolean, any),
	set: (key: string, value: any, ttl: number) -> boolean,
	update: (key: string, transform: (any) -> any, ttl: number) -> (boolean, any),
	remove: (key: string) -> boolean,
	-- Up to `limit` live entries (order unspecified).
	list: (limit: number) -> (boolean, { { key: string, value: any } }),
}

-- Durable server config (DataStore in Roblox). Read-only for the platform.
export type ConfigSource = {
	load: () -> (boolean, any),
}

export type TeleportTarget = {
	placeId: number,
	accessCode: string?, -- reserved server
	jobId: string?, -- a specific public server instance
}

export type TeleportPort = {
	-- Starts a teleport for players on THIS server. `data` is server-written but passes through
	-- the client, so destinations never trust it on its own.
	teleport: (
		target: TeleportTarget,
		userIds: { number },
		data: { [string]: any }
	) -> (boolean, string?),
	-- Async failures (TeleportInitFailed): (userId, reason).
	onFailure: (callback: (number, string) -> ()) -> (),
}

export type ReservationPort = {
	-- Reserves a fresh server of `placeId`. The access code is a SECRET: it is stored server-side
	-- (MemoryStore) and never sent to a client.
	reserve: (placeId: number) -> (boolean, string?, string?), -- ok, accessCode, privateServerId
}

-- Which place id plays which role. Configured per experience; empty until the developer sets it.
export type PlaceDirectory = {
	placeFor: (role: string) -> number?,
	roleOf: (placeId: number) -> string?,
}

export type PremiumPort = {
	isPremium: (userId: number) -> (boolean, boolean), -- ok, premium
}

-- Game Pass ownership (MarketplaceService:UserOwnsGamePassAsync in Roblox). Fallible and may
-- yield: ok=false means the lookup failed (treated as not owned, retried later).
export type GamePassPort = {
	owns: (userId: number, gamePassId: number) -> (boolean, boolean), -- ok, owns
}

-- Roblox badges (BadgeService in Roblox). Both calls may yield and fail: ok=false means the
-- request failed (treated as "not confirmed", retried later), never as a grant or a denial.
export type BadgePort = {
	-- ok, awarded: BadgeService:AwardBadge (awarded=false when Roblox declined, e.g. already owned).
	award: (userId: number, badgeId: number) -> (boolean, boolean),
	-- ok, has: BadgeService:UserHasBadgeAsync.
	has: (userId: number, badgeId: number) -> (boolean, boolean),
}

export type GroupPort = {
	-- ok, member, rank
	membership: (userId: number, groupId: number) -> (boolean, boolean, number),
}

export type FriendsPort = {
	areFriends: (userId: number, otherUserId: number) -> (boolean, boolean), -- ok, friends
	list: (userId: number) -> (boolean, { number }), -- ok, friend user ids (bounded)
}

-- Server → client notifications (one RemoteEvent in Roblox). Payloads are view data only.
export type ClientPush = {
	send: (userId: number, topic: string, data: { [string]: any }) -> (),
}

-- Leaderboard storage (OrderedDataStore / MemoryStore sorted maps in Roblox).
export type LeaderboardPort = {
	-- Rows sorted best first: { userId, value }.
	read: (
		key: string,
		pageSize: number,
		page: number
	) -> (boolean, { { userId: number, value: number } }),
	write: (key: string, userId: number, value: number, aggregate: string) -> boolean,
	-- Values for specific users (friends boards). Missing users are absent.
	scores: (key: string, userIds: { number }) -> (boolean, { [number]: number }),
}

-- Players currently on this server.
export type PlayerDirectory = {
	isHere: (userId: number) -> boolean,
	list: () -> { number },
}

-- Access to profiles the server has already loaded. Owned by the profile/persistence layer; the
-- platform never loads or saves profiles itself.
export type ProfilePort = {
	-- profile (nil while loading), readOnly
	get: (userId: number) -> (any, boolean),
	-- Runs `mutate` on the loaded profile and marks it dirty for the persistence layer.
	update: (userId: number, mutate: (any) -> any) -> (boolean, any),
	-- Saves now and reports success (purchases are acknowledged only after this succeeds).
	commit: (userId: number) -> boolean,
}

-- Moderator-only storage for player reports (a DataStore in Roblox). Never read back by clients.
export type ReportSink = {
	submit: (report: { [string]: any }) -> boolean,
}

export type AnalyticsSink = {
	emit: (name: string, payload: { [string]: any }) -> (),
}

export type IdGenerator = {
	newId: () -> string,
}

-- Player feedback (Platform/FeedbackPolicy, docs/platform/PLAYER_FEEDBACK_SYSTEM.md). `facts` are
-- server-only facts about the sender (nil when they are not on this server); `deliver` hands a
-- report to the authenticated relay and says whether it really arrived (never a guess).
export type FeedbackFacts = {
	username: string,
	displayName: string,
	build: string,
	studio: boolean,
	casualState: string?,
	modeId: string?,
	mapId: string?,
	phase: string?,
}

export type FeedbackPort = {
	facts: (userId: number) -> FeedbackFacts?,
	deliver: (report: { [string]: any }) -> (boolean, string?),
}

-- Hub and Beginner (THE YARD) servers: THIS server's same-server rounds (Casual/HubCasualHost over
-- Platform/HubCasualSession). Same-server only: none of these ever reserves, discovers or
-- teleports. Results are ErrorCodes results; `view` is a CurrentGame.View.
export type CasualHost = {
	play: (userId: number) -> { ok: boolean, code: string?, data: any? },
	playNext: (userId: number) -> { ok: boolean, code: string?, data: any? },
	returnToSocial: (userId: number) -> { ok: boolean, code: string?, data: any? },
	view: (userId: number) -> { [string]: any },
	-- Watch this server's live round from the social space (Hub only; nil elsewhere). No seat, no
	-- score, no reward: Shared/Match/HubSpectating.
	watch: ((userId: number) -> { ok: boolean, code: string?, data: any? })?,
}

-- The player's character on THIS server (Characters/CharacterService in Roblox). Presentation of
-- a decision the server already made and saved: it never changes a gameplay actor's monster, so a
-- round can never be hot-swapped through it.
export type BodyPort = {
	-- Shows `monster` and `skin` on the player's social body at once (the Hub plaza). Returns
	-- false when they have no social body here (a gameplay actor keeps its locked monster).
	wearSocial: (userId: number, monster: string, skin: string) -> boolean,
	-- Stamps a validated emote on the player's social body (`emt` = item id, `emn` = a counter that
	-- changes on every play, so every client plays the clip once). False when they have no social
	-- body here, or the body does not wear `monster`: never a gameplay actor.
	playEmote: (userId: number, monster: string, itemId: string) -> boolean,
	-- Publishes the player's equipped title, nameplate and pumpkin skin (Platform/IdentityFlair
	-- attributes on the Player): the overhead plate in the Hub / Yard and the pumpkin coat the
	-- player's own client wears. Presentation of a saved, owned, finished choice only.
	setFlair: ((
		userId: number,
		title: string?,
		titleStyle: string?,
		nameplate: string?,
		pumpkinSkin: string?
	) -> ())?,
	-- Publishes the player's equipped, server-verified animation cosmetics for the monster they wear
	-- (Meta/CosmeticLook.clipsOf: social idle, READY animation, result pose) as Player attributes the
	-- clients play from. Presentation of a saved, owned choice only.
	setClips: ((
		userId: number,
		clips: { socialIdle: string?, readyAnim: string?, resultPose: string? }
	) -> ())?,
}

-- Beginner servers: the Yard's graduation beat (Beginner/YardService over Maps/Yard/YardGraduation).
-- BeginnerRuntime.tick asks it about each graduation-pending player once no round is in play; the
-- first ask begins that player's beat, and `release` answers true once they walked through the
-- open Graduation Gate or the beat timed out. Without a Yard the hand-off is immediate.
-- With the Yard's round host running (`casualHost`), "no round in play" is the player's OWN state
-- (they are SOCIAL again): other players' rounds never hold a graduate.
export type BeginnerYard = {
	release: (userId: number) -> boolean,
}

-- A Custom's Match server: the next round's mode and map (Match/CustomRounds in Roblox). The
-- platform plans and records a host's change; this carries it out on the match runtime.
--   prepare  builds the map if it differs from the one in play (yields); false + reason when it
--            cannot be built here. Nothing in play changes.
--   commit   the lobby now plays the prepared mode and map: a fresh round (new round id) in its
--            lobby. Only between rounds; false when the runtime is mid-round.
--   discard  drops a prepared map that will not be used (a write failed after prepare).
export type CustomRounds = {
	prepare: (modeId: string, mapId: string) -> (boolean, string?),
	commit: (modeId: string) -> boolean,
	discard: () -> (),
}

-- Roblox policy facts about a player. `paidRandomRestricted` answers true when the player may NOT
-- buy paid random items (crates); it FAILS CLOSED: an unknown player, a failed PolicyService call
-- or a missing field all mean restricted. May yield.
export type PolicyPort = {
	paidRandomRestricted: (userId: number) -> boolean,
}

-- Everything a platform service may need, wired once per server.
export type Context = {
	clock: Clock,
	ids: IdGenerator,
	jobId: string,
	placeId: number,
	places: PlaceDirectory,
	stores: {
		casual: KVStore,
		customs: KVStore,
		rankedQueue: KVStore,
		rankedLeases: KVStore,
		rankedAssignments: KVStore,
		matches: KVStore, -- directory of reserved Match servers (all match types)
		reconnect: KVStore,
		parties: KVStore,
		-- Which Hub server each player is on (Platform/HubPresence, Join Friend). Optional so
		-- older harnesses keep working; absent = nobody is joinable.
		presence: KVStore?,
	},
	teleport: TeleportPort,
	reservations: ReservationPort,
	premium: PremiumPort,
	groups: GroupPort,
	friends: FriendsPort,
	players: PlayerDirectory,
	profiles: ProfilePort,
	analytics: AnalyticsSink,
	push: ClientPush,
	leaderboards: LeaderboardPort,
	reports: ReportSink,
	feedback: FeedbackPort,
	bodies: BodyPort,
	policy: PolicyPort,
	-- Game Pass ownership. Optional so older harnesses keep working; absent = nothing is owned.
	gamePasses: GamePassPort?,
	-- Roblox badges. Optional so older harnesses keep working; absent = nothing is awarded.
	badges: BadgePort?,
}

return {}
