--!strict
-- The Social book (Screens/Hub/SocialBook): friends in a Hub, your party, the players on this
-- server and the leaderboards. Pure and headless-tested: every section is built from what the
-- server answered (`social.friends`, the Hub's `party`, `query.profile`, `query.leaderboard`) and
-- from the pushes the client has seen; the screen only lays it out. Nothing here decides anything:
-- who may join whom, who may lead, what a card shows and which scores exist are the server's.
--
-- Rules kept (docs/ui/SOCIAL_BOOK.md):
--   * a person is a NAME, never a user id, a job id or a code; an unknown name reads "A neighbour"
--   * no wallet, no rating, no entitlements, no settings: a card shows only ProfileCard.public
--   * a party member joins by their own ACCEPT; a leader can only invite, kick and transfer
--   * a refusal is a calm line (`SocialBookView.errorText`), never a code
--   * every list is bounded and built once per request: no per-row requests, no timers

local Shared = script.Parent.Parent
local MonsterCatalog = require(Shared.Catalog.MonsterCatalog)
local HubViews = require(script.Parent.HubViews)
local ProfileBookView = require(script.Parent.ProfileBookView)
local RankedView = require(script.Parent.RankedView)
local SliceViews = require(script.Parent.SliceViews)
local UiLayout = require(script.Parent.UiLayout)

local SocialBookView = {}

export type NameOf = (number) -> string?

export type TabId = "friends" | "party" | "here" | "boards"
export type Tab = { id: TabId, label: string }

local function tabEntry(id: TabId, label: string): Tab
	return table.freeze({ id = id, label = label })
end

SocialBookView.TABS = table.freeze({
	tabEntry("friends", "Friends"),
	tabEntry("party", "Party"),
	tabEntry("here", "Here"),
	tabEntry("boards", "Boards"),
})

-- Every word the screen puts on a button or a heading (one place, ready to localise).
SocialBookView.LABELS = table.freeze({
	join = "Join",
	refresh = "Refresh",
	invite = "Invite",
	accept = "Accept",
	decline = "Decline",
	leave = "Leave party",
	kick = "Remove",
	transfer = "Make leader",
	inspect = "View",
	back = "All players",
	inviteToParty = "Invite to party",
	invitations = "Invitations",
	yourParty = "Your party",
	invitePlayers = "Invite from this server",
	friendsHere = "Friends in a Hub",
	playersHere = "On this server",
	leader = "Party leader",
	you = "You",
	member = "Party member",
	sameServer = "Same server",
	locked = "Locked",
	everyone = "Everyone",
	careerHeading = "Career",
	recentHeading = "Recent games",
	joining = "On your way…",
	joinedParty = "You joined the party",
	left = "You left the party",
	invited = "Invitation sent",
	removed = "Removed from the party",
	handedOver = "Leadership handed over",
})

SocialBookView.FALLBACK_NAME = "A neighbour"
SocialBookView.DEFAULT_PARTY_MAX = 4
-- How long a sent invitation reads "Invited" before the person can be asked again. It matches the
-- server's default invite lifetime (party.inviteTtlSeconds); the server stays the judge (a second
-- invite inside the real lifetime is refused as a duplicate).
SocialBookView.INVITE_HOLD = 60
SocialBookView.LIST_LIMIT = 50
SocialBookView.BOARD_ROWS = 25
-- A leaderboard older than this says how old it is.
SocialBookView.STALE_AFTER = 90

-- A tab on LB / RB, stopping at the ends (a book does not wrap).
function SocialBookView.step(tab: TabId, delta: number): TabId
	local index = 1
	for i, entry in SocialBookView.TABS do
		if entry.id == tab then
			index = i
		end
	end
	return SocialBookView.TABS[math.clamp(index + delta, 1, #SocialBookView.TABS)].id
end

local function nameFor(nameOf: NameOf?, userId: number): string
	local name = if nameOf then nameOf(userId) else nil
	return if typeof(name) == "string" and name ~= "" then name else SocialBookView.FALLBACK_NAME
end
SocialBookView.nameFor = nameFor

-- Calm lines ------------------------------------------------------------------------------------

local ERRORS: { [string]: string } = {
	FRIEND_JOIN_LOCKED = "Joining friends opens once you've finished the Yard.",
	FRIEND_NOT_FRIENDS = "You're not friends with that player.",
	FRIEND_NOT_IN_HUB = "They've moved on. Try again in a moment.",
	FRIEND_SAME_SERVER = "They're already here with you.",
	FRIEND_JOIN_BUSY = "Finish what you're doing first, then join.",
	PARTY_FULL = "That party is full.",
	PARTY_INVITE_DUPLICATE = "Already invited. Give them a moment.",
	PARTY_INVITE_MISSING = "That invitation is gone.",
	PARTY_INVITE_EXPIRED = "That invitation ran out.",
	PARTY_ALREADY_IN_PARTY = "They're already in a party.",
	PARTY_SELF = "That's you.",
	PARTY_TARGET_UNAVAILABLE = "They've left this server.",
	PARTY_NOT_MEMBER = "That player isn't in your party.",
	PARTY_NOT_LEADER = "Only your party leader can do that.",
	PARTY_BUSY = "Your party is already on the move.",
	PROFILE_NOT_READY = "Their book isn't ready yet. Try again in a moment.",
	REQUEST_INVALID = "That didn't work. Try again.",
}

function SocialBookView.errorText(code: string?): string
	return (code and ERRORS[code]) or SliceViews.errorText(code)
end

-- Friends ---------------------------------------------------------------------------------------

export type FriendRow = {
	userId: number,
	name: string,
	sameServer: boolean,
	canJoin: boolean, -- a JOIN button: the server allows it and the friend is on another server
	marker: string?, -- "Same server"
}

export type Friends = {
	state: "loading" | "unavailable" | "locked" | "empty" | "ready",
	note: string?, -- the one calm line above or instead of the list
	rows: { FriendRow },
}

-- `reply`: the `social.friends` answer ({ ok, code?, data = { friends, canJoin } }), nil while it
-- is on its way. `nameOf` resolves display names (cached, never blocking).
function SocialBookView.friends(reply: any, nameOf: NameOf?): Friends
	if typeof(reply) ~= "table" then
		return { state = "loading", note = "Looking for your friends…", rows = {} }
	end
	if reply.ok ~= true or typeof(reply.data) ~= "table" then
		return {
			state = "unavailable",
			note = "Couldn't check your friends right now. Try again in a moment.",
			rows = {},
		}
	end
	local data = reply.data
	local mayJoin = data.canJoin == true
	local rows: { FriendRow } = {}
	for _, entry in (if typeof(data.friends) == "table" then data.friends else {}) :: { any } do
		if typeof(entry) ~= "table" or typeof(entry.userId) ~= "number" then
			continue
		end
		if #rows >= SocialBookView.LIST_LIMIT then
			break
		end
		local same = entry.sameServer == true
		table.insert(rows, {
			userId = entry.userId,
			name = nameFor(nameOf, entry.userId),
			sameServer = same,
			canJoin = mayJoin and not same,
			marker = if same then SocialBookView.LABELS.sameServer else nil,
		})
	end
	table.sort(rows, function(a, b)
		if a.sameServer ~= b.sameServer then
			return not a.sameServer -- friends you can walk to first, the ones beside you after
		end
		if a.name ~= b.name then
			return string.lower(a.name) < string.lower(b.name)
		end
		return a.userId < b.userId
	end)
	if not mayJoin then
		-- Someone who still belongs in the Yard sees who is around but cannot follow them yet.
		return { state = "locked", note = ERRORS.FRIEND_JOIN_LOCKED, rows = rows }
	end
	if #rows == 0 then
		return {
			state = "empty",
			note = "None of your friends are in a Hub right now.",
			rows = rows,
		}
	end
	return { state = "ready", note = nil, rows = rows }
end

-- Invitations -----------------------------------------------------------------------------------

export type Invite = { partyId: string, fromUserId: number, expiresAt: number }

local function cleanInvite(raw: any): Invite?
	if
		typeof(raw) == "table"
		and typeof(raw.partyId) == "string"
		and typeof(raw.fromUserId) == "number"
		and typeof(raw.expiresAt) == "number"
	then
		return { partyId = raw.partyId, fromUserId = raw.fromUserId, expiresAt = raw.expiresAt }
	end
	return nil
end

-- The invitations still alive at `now`, soonest to run out first, one per party. `lists` are any
-- number of raw lists (the Hub payload's `partyInvites`, the pushes seen); the newest expiry of a
-- party wins. Never mutates its input.
function SocialBookView.liveInvites(lists: { any }, now: number): { Invite }
	local byParty: { [string]: Invite } = {}
	for _, list in lists do
		for _, raw in (if typeof(list) == "table" then list else {}) :: { any } do
			local invite = cleanInvite(raw)
			if invite and invite.expiresAt > now then
				local existing = byParty[invite.partyId]
				if not existing or invite.expiresAt > existing.expiresAt then
					byParty[invite.partyId] = invite
				end
			end
		end
	end
	local out: { Invite } = {}
	for _, invite in byParty do
		table.insert(out, invite)
	end
	table.sort(out, function(a, b)
		if a.expiresAt ~= b.expiresAt then
			return a.expiresAt < b.expiresAt
		end
		return a.partyId < b.partyId
	end)
	return out
end

export type InviteRow = {
	partyId: string,
	fromUserId: number,
	fromName: string,
	secondsLeft: number,
	text: string, -- "Mina invites you to a party"
	expiry: string, -- "Runs out in 0:42"
}

function SocialBookView.inviteRow(invite: Invite, nameOf: NameOf?, now: number): InviteRow
	local left = math.max(0, math.ceil(invite.expiresAt - now))
	local name = nameFor(nameOf, invite.fromUserId)
	return {
		partyId = invite.partyId,
		fromUserId = invite.fromUserId,
		fromName = name,
		secondsLeft = left,
		text = string.format("%s invites you to a party", name),
		expiry = string.format("Runs out in %s", SliceViews.clock(left)),
	}
end

-- The invitation toast: a calm tag with ACCEPT / DECLINE until it runs out.
export type Toast = {
	partyId: string,
	title: string,
	detail: string,
	secondsLeft: number,
	accept: string,
	decline: string,
}

function SocialBookView.toast(invite: Invite, nameOf: NameOf?, now: number): Toast
	local row = SocialBookView.inviteRow(invite, nameOf, now)
	return {
		partyId = invite.partyId,
		title = row.text,
		detail = row.expiry,
		secondsLeft = row.secondsLeft,
		accept = "Accept",
		decline = "Decline",
	}
end

-- Party -----------------------------------------------------------------------------------------

export type Member = {
	userId: number,
	name: string,
	leader: boolean,
	isYou: boolean,
	here: boolean, -- on this server right now
	canKick: boolean,
	canTransfer: boolean,
}

export type Candidate = {
	userId: number,
	name: string,
	state: "invite" | "invited" | "inParty" | "full",
	canInvite: boolean,
	note: string?,
}

export type Party = {
	inParty: boolean,
	isLeader: boolean,
	maxSize: number,
	sizeText: string, -- "2 / 4"
	members: { Member },
	status: string, -- the party's queue / readiness in one line
	canLeave: boolean,
	invites: { InviteRow },
	candidates: { Candidate },
	note: string?, -- why invitations are off (not the leader, full, party busy, parties off)
	enabled: boolean,
}

export type PartyInput = {
	party: any, -- the party view ({ partyId, leaderUserId, members, queueState }) or nil
	myId: number,
	players: { { userId: number, name: string? } }, -- the other players on this server
	invites: { Invite }, -- live invitations to you
	invitedAt: { [number]: number }?, -- userId -> when you invited them (server seconds)
	state: { [string]: any }?, -- the Hub payload (config, ranked queue)
	nameOf: NameOf?,
	now: number,
}

local function partyMax(state: { [string]: any }?): number
	local config = state and state.config
	local settings = if typeof(config) == "table" then config.settings else nil
	local value = if typeof(settings) == "table" then settings["party.maxSize"] else nil
	return if typeof(value) == "number" and value >= 2
		then math.floor(value)
		else SocialBookView.DEFAULT_PARTY_MAX
end

local function partiesOn(state: { [string]: any }?): boolean
	local config = state and state.config
	local flags = if typeof(config) == "table" then config.flags else nil
	return not (typeof(flags) == "table" and flags.parties == false)
end

local function statusLine(party: any, isLeader: boolean, state: { [string]: any }?): string
	local size = #party.members
	if party.queueState == "queued" then
		return "Your party is in the queue."
	elseif party.queueState == "teleporting" then
		return "Your party is on its way."
	end
	local ranked = state and state.ranked
	local queue = if typeof(ranked) == "table" then ranked.queue else nil
	if typeof(queue) == "table" and queue.state == "searching" then
		return "You're in the Ranked queue. Cancel it to play with your party."
	end
	if isLeader then
		if size < 2 then
			return "Invite someone. Nobody joins until they accept."
		end
		return "You lead. When you press PLAY, your party goes with you. Ranked is solo for now."
	end
	return "Your leader picks the next match. You'll go together."
end

function SocialBookView.party(input: PartyInput): Party
	local state = input.state
	local maxSize = partyMax(state)
	local enabled = partiesOn(state)
	local party = input.party
	local inParty = typeof(party) == "table"
		and typeof(party.members) == "table"
		and #party.members > 0
		and table.find(party.members, input.myId) ~= nil
	local hereIds: { [number]: boolean } = { [input.myId] = true }
	for _, player in input.players do
		hereIds[player.userId] = true
	end
	local isLeader = inParty and party.leaderUserId == input.myId
	local idle = not inParty or party.queueState == "idle"
	local members: { Member } = {}
	local inPartyIds: { [number]: boolean } = {}
	local size = 0
	if inParty then
		size = #party.members
		for _, id in party.members :: { number } do
			inPartyIds[id] = true
			table.insert(members, {
				userId = id,
				name = nameFor(input.nameOf, id),
				leader = id == party.leaderUserId,
				isYou = id == input.myId,
				here = hereIds[id] == true,
				canKick = isLeader and id ~= input.myId and idle,
				canTransfer = isLeader and id ~= input.myId and idle and hereIds[id] == true,
			})
		end
		-- The leader first, then you, then the rest in join order.
		table.sort(members, function(a, b)
			if a.leader ~= b.leader then
				return a.leader
			end
			if a.isYou ~= b.isYou then
				return a.isYou
			end
			return false
		end)
	end
	-- Invitations to you, hidden while you already stand in a party (accept would be refused).
	local invites: { InviteRow } = {}
	if not inParty then
		for _, invite in input.invites do
			if invite.expiresAt > input.now then
				table.insert(invites, SocialBookView.inviteRow(invite, input.nameOf, input.now))
			end
		end
	end
	local full = size >= maxSize
	local canInvite = enabled and (not inParty or (isLeader and idle and not full))
	local note: string? = nil
	if not enabled then
		note = "Parties aren't open in this test yet."
	elseif inParty and not isLeader then
		note = "Only your party leader can invite."
	elseif inParty and full then
		note = string.format("Your party is full (%d).", maxSize)
	elseif inParty and not idle then
		note = "You can invite again once your party is back."
	end
	local candidates: { Candidate } = {}
	for _, player in input.players do
		if player.userId == input.myId then
			continue
		end
		if #candidates >= SocialBookView.LIST_LIMIT then
			break
		end
		local sentAt = if input.invitedAt then input.invitedAt[player.userId] else nil
		local invited = sentAt ~= nil and input.now - sentAt < SocialBookView.INVITE_HOLD
		local candidateState: "invite" | "invited" | "inParty" | "full" = if inPartyIds[player.userId]
			then "inParty"
			elseif invited then "invited"
			elseif full and inParty then "full"
			else "invite"
		table.insert(candidates, {
			userId = player.userId,
			name = nameFor(input.nameOf, player.userId),
			state = candidateState,
			canInvite = canInvite and candidateState == "invite",
			note = if candidateState == "inParty"
				then "In your party"
				elseif candidateState == "invited" then "Invited"
				else nil,
		})
	end
	table.sort(candidates, function(a, b)
		if a.name ~= b.name then
			return string.lower(a.name) < string.lower(b.name)
		end
		return a.userId < b.userId
	end)
	return {
		inParty = inParty,
		isLeader = isLeader,
		maxSize = maxSize,
		sizeText = string.format("%d / %d", math.max(size, 1), maxSize),
		members = members,
		status = if inParty
			then statusLine(party, isLeader, state)
			else "You're not in a party. Invite someone from this server.",
		canLeave = inParty,
		invites = invites,
		candidates = candidates,
		note = note,
		enabled = enabled,
	}
end

-- Players here ----------------------------------------------------------------------------------

export type HereRow = { userId: number, name: string }

-- The other players on this server, by name. `players` are { userId, name } the client read from
-- Players (so a person who left drops off at the next build).
function SocialBookView.here(
	players: { { userId: number, name: string? } },
	myId: number
): { state: "empty" | "ready", note: string?, rows: { HereRow } }
	local rows: { HereRow } = {}
	for _, player in players do
		if player.userId ~= myId and #rows < SocialBookView.LIST_LIMIT then
			table.insert(rows, {
				userId = player.userId,
				name = if typeof(player.name) == "string" and player.name ~= ""
					then player.name
					else SocialBookView.FALLBACK_NAME,
			})
		end
	end
	table.sort(rows, function(a, b)
		if a.name ~= b.name then
			return string.lower(a.name) < string.lower(b.name)
		end
		return a.userId < b.userId
	end)
	if #rows == 0 then
		return { state = "empty", note = "Nobody else is in this Hub yet.", rows = rows }
	end
	return { state = "ready", note = nil, rows = rows }
end

-- A player's public card ------------------------------------------------------------------------

export type Card = {
	state: "loading" | "unavailable" | "ready",
	note: string?,
	name: string,
	level: number?,
	levelText: string?, -- "Level 12"
	rank: RankedView.Badge?,
	rankText: string?, -- "Gold II" / "Unranked"
	favorite: string?, -- "Plays most: Witch"
	candles: string?, -- "14 candles lit"
	title: string?,
	identity: ProfileBookView.KeeperIdentity?,
	founder: boolean,
	career: { { label: string, value: string } },
	recent: { string },
}

-- `reply`: the `query.profile` answer ({ ok, code?, data = { card, candles? } }); nil while loading.
function SocialBookView.card(reply: any, name: string): Card
	local empty: Card = {
		state = "loading",
		note = "Opening their book…",
		name = name,
		founder = false,
		career = {},
		recent = {},
	}
	if typeof(reply) ~= "table" then
		return empty
	end
	if reply.ok ~= true or typeof(reply.data) ~= "table" or typeof(reply.data.card) ~= "table" then
		empty.state = "unavailable"
		empty.note = SocialBookView.errorText(
			if typeof(reply) == "table" and typeof(reply.code) == "string" then reply.code else nil
		)
		return empty
	end
	local card = reply.data.card
	local identity = ProfileBookView.identity(card)
	local badge = RankedView.badge(if typeof(card.rank) == "string" then card.rank else nil)
	local favoriteDef = if typeof(card.favoriteMonster) == "string"
		then MonsterCatalog.get(card.favoriteMonster)
		else nil
	local level = if typeof(card.level) == "number" then math.floor(card.level) else nil
	local candles = reply.data.candles
	local career: { { label: string, value: string } } = {}
	local raw = card.career
	if typeof(raw) == "table" then
		table.insert(career, { label = "Matches", value = tostring(raw.matches or 0) })
		table.insert(career, { label = "Wins", value = tostring(raw.wins or 0) })
		table.insert(career, { label = "Top 3", value = tostring(raw.top3 or 0) })
		table.insert(career, {
			label = "Pumpkin held",
			value = HubViews.heldTime(
				if typeof(raw.possessionHours) == "number" then raw.possessionHours else 0
			),
		})
	end
	local recent: { string } = {}
	for _, entry in (if typeof(card.recent) == "table" then card.recent else {}) :: { any } do
		if typeof(entry) == "table" and typeof(entry.placement) == "number" then
			local def = if typeof(entry.monster) == "string"
				then MonsterCatalog.get(entry.monster)
				else nil
			table.insert(
				recent,
				string.format(
					"%s%s",
					ProfileBookView.ordinal(entry.placement),
					if def then " · " .. def.displayName else ""
				)
			)
		end
		if #recent >= 3 then
			break
		end
	end
	local title: string? = nil
	if identity.title and identity.title.name then
		title = identity.title.name
	elseif typeof(card.title) == "string" then
		title = card.title
	end
	local founder = false
	for _, tag in (if typeof(card.founder) == "table" then card.founder else {}) :: { any } do
		if tag == "first_night" then
			founder = true
		end
	end
	return {
		state = "ready",
		note = nil,
		name = name,
		level = level,
		levelText = if level then string.format("Level %d", level) else nil,
		rank = badge,
		rankText = badge.rank,
		favorite = if favoriteDef then "Plays most: " .. favoriteDef.displayName else nil,
		candles = if typeof(candles) == "number"
			then string.format(
				"%d %s lit",
				math.max(0, math.floor(candles)),
				if candles == 1 then "candle" else "candles"
			)
			else nil,
		title = title,
		identity = identity,
		founder = founder,
		career = career,
		recent = recent,
	}
end

-- Leaderboards ----------------------------------------------------------------------------------

export type Board = {
	id: string,
	label: string,
	boardId: string, -- LeaderboardCatalog id
	window: string,
	unit: string, -- how a value reads: "wins" | "level" | "held" | "none"
	blurb: string,
}

-- The boards the book offers (LeaderboardCatalog ids). Ranked shows positions only: the raw
-- rating behind them is never printed.
SocialBookView.BOARDS = table.freeze({
	table.freeze({
		id = "ranked",
		label = "Ranked",
		boardId = "ranked_rating",
		window = "season",
		unit = "none",
		blurb = "This season's standings. Your rating stays private.",
	}),
	table.freeze({
		id = "keepers",
		label = "Top Keepers",
		boardId = "career_wins",
		window = "allTime",
		unit = "wins",
		blurb = "Career wins in official games.",
	}),
	table.freeze({
		id = "week",
		label = "This week",
		boardId = "career_wins",
		window = "weekly",
		unit = "wins",
		blurb = "Wins since the week began.",
	}),
	table.freeze({
		id = "level",
		label = "Level",
		boardId = "account_level",
		window = "allTime",
		unit = "level",
		blurb = "The highest account levels.",
	}),
	table.freeze({
		id = "held",
		label = "Pumpkin time",
		boardId = "career_pumpkin_time",
		window = "allTime",
		unit = "held",
		blurb = "Who has held the pumpkin longest.",
	}),
} :: { Board })

function SocialBookView.board(id: string): Board
	for _, board in SocialBookView.BOARDS do
		if board.id == id then
			return board
		end
	end
	return SocialBookView.BOARDS[1]
end

export type Scope = "global" | "friends"
SocialBookView.SCOPES = table.freeze({
	table.freeze({ id = "global", label = "Everyone" }),
	table.freeze({ id = "friends", label = "Friends" }),
})

-- The `query.leaderboard` payload for a board, or nil when it cannot be asked (Ranked before the
-- server names a season).
function SocialBookView.request(
	board: Board,
	scope: Scope,
	state: { [string]: any }?
): { [string]: any }?
	local payload: { [string]: any } = {
		boardId = board.boardId,
		window = board.window,
		scope = scope,
		page = 1,
	}
	if board.window == "season" then
		local ranked = state and state.ranked
		local seasonId = if typeof(ranked) == "table" then ranked.seasonId else nil
		if typeof(seasonId) ~= "string" or seasonId == "" then
			return nil
		end
		payload.seasonId = seasonId
	end
	return payload
end

local function valueText(unit: string, value: number): string?
	local whole = math.floor(value)
	if unit == "wins" then
		return string.format("%d %s", whole, if whole == 1 then "win" else "wins")
	elseif unit == "level" then
		return string.format("Level %d", whole)
	elseif unit == "held" then
		return HubViews.heldTime(value / 3600)
	end
	return nil
end
SocialBookView.valueText = valueText

export type BoardRow = {
	rank: number,
	userId: number,
	name: string,
	valueText: string?,
	isYou: boolean,
}

export type Leaderboard = {
	state: "loading" | "unavailable" | "empty" | "ready" | "noSeason",
	note: string?,
	rows: { BoardRow },
	you: BoardRow?, -- your own row when it is on the board
}

-- `reply`: the `query.leaderboard` answer ({ ok, code?, data = { rows = { { userId, value } } } }),
-- nil while loading. `age`: seconds since the answer arrived (0 when fresh).
function SocialBookView.leaderboard(
	reply: any,
	board: Board,
	scope: Scope,
	nameOf: NameOf?,
	myId: number,
	age: number?
): Leaderboard
	if board.window == "season" and reply == "noSeason" then
		return { state = "noSeason", note = "No Ranked season is open right now.", rows = {} }
	end
	if typeof(reply) ~= "table" then
		return { state = "loading", note = "Reading the board…", rows = {} }
	end
	if reply.ok ~= true or typeof(reply.data) ~= "table" or typeof(reply.data.rows) ~= "table" then
		return {
			state = "unavailable",
			note = "The board isn't reachable right now. Try again in a moment.",
			rows = {},
		}
	end
	local rows: { BoardRow } = {}
	local you: BoardRow? = nil
	for _, entry in reply.data.rows :: { any } do
		if typeof(entry) ~= "table" or typeof(entry.userId) ~= "number" then
			continue
		end
		local value = if typeof(entry.value) == "number" then entry.value else 0
		local row: BoardRow = {
			rank = #rows + 1,
			userId = entry.userId,
			name = nameFor(nameOf, entry.userId),
			-- The Ranked board sends a visible rank name, never the private rating.
			valueText = if typeof(entry.rank) == "string"
				then entry.rank
				else valueText(board.unit, value),
			isYou = entry.userId == myId,
		}
		if row.isYou then
			you = row
		end
		if #rows < SocialBookView.BOARD_ROWS then
			table.insert(rows, row)
		end
	end
	if #rows == 0 then
		return {
			state = "empty",
			note = if scope == "friends"
				then "None of your friends are on this board yet."
				else "Nobody is on this board yet. Play a game to start it.",
			rows = rows,
		}
	end
	local note: string? = nil
	local seconds = age or 0
	if seconds >= SocialBookView.STALE_AFTER then
		note = string.format("Updated %d min ago", math.floor(seconds / 60))
	end
	return { state = "ready", note = note, rows = rows, you = you }
end

-- The seal's place ------------------------------------------------------------------------------

-- Where the Social seal stands in the Hub: right of the Rewards seal where that is clear of the
-- Gate Ticket's tab row and the phone's thumbstick and Jump button, else the nearest clear spot on
-- the canvas (a small scan; the Hub's corner, the Settings and Rewards seals with their captions,
-- the ticket and its tabs are all kept clear). `layout` is UiLayout.hub.
function SocialBookView.sealRect(layout: UiLayout.Hub, canvas: UiLayout.Canvas): UiLayout.Rect
	local rewards = layout.rewards
	local size = rewards.w
	local caption = 24
	local reserved = UiLayout.reserved(canvas)
	local zone: UiLayout.Rect = layout.ticket
	if #layout.tabs > 0 then
		local first = layout.tabs[1]
		zone = { x = first.x - 6, y = first.y - 6, w = first.w + 12, h = first.h + 6 }
	end
	local function withCaption(r: UiLayout.Rect): UiLayout.Rect
		return { x = r.x - 8, y = r.y, w = r.w + 16, h = r.h + caption }
	end
	local avoid: { UiLayout.Rect } = {
		layout.corner,
		withCaption(layout.seal),
		withCaption(rewards),
		layout.ticket,
		zone,
	}
	for _, tab in layout.tabs do
		table.insert(avoid, tab)
	end
	for _, name in { "thumbstick", "jump" } do
		local blocked = reserved[name]
		if blocked then
			table.insert(avoid, blocked)
		end
	end
	local function clear(candidate: UiLayout.Rect): boolean
		local boxed = withCaption(candidate)
		if
			boxed.x < 0
			or boxed.y < 0
			or boxed.x + boxed.w > canvas.w
			or boxed.y + boxed.h > canvas.h
		then
			return false
		end
		for _, other in avoid do
			if UiLayout.overlaps(boxed, other) then
				return false
			end
		end
		return true
	end
	local preferred: { UiLayout.Rect } = {
		{ x = rewards.x + size + 14, y = rewards.y, w = size, h = size },
		{ x = rewards.x, y = rewards.y + size + caption + 2, w = size, h = size },
		{ x = rewards.x + size + 14, y = rewards.y + size + caption + 2, w = size, h = size },
	}
	for _, candidate in preferred do
		if clear(candidate) then
			return candidate
		end
	end
	-- The nearest clear spot to the Rewards seal.
	local best: UiLayout.Rect? = nil
	local bestDistance = math.huge
	local step = 8
	local y = 0
	while y + size + caption <= canvas.h do
		local x = 0
		while x + size + 16 <= canvas.w do
			local candidate = { x = x + 8, y = y, w = size, h = size }
			if clear(candidate) then
				local dx, dy = candidate.x - rewards.x, candidate.y - rewards.y
				local distance = dx * dx + dy * dy
				if distance < bestDistance then
					best, bestDistance = candidate, distance
				end
			end
			x += step
		end
		y += step
	end
	return best or preferred[2]
end

return table.freeze(SocialBookView)
