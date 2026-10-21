--!strict
-- Pushes each player's staging stage (Shared/Platform/Staging) on topic "staging" whenever it
-- changes, from facts this server already has: Hub-side travel and queue events, and on Match
-- servers the admission record plus the phase the match service writes to `server.match.phase`.
-- It never reads gameplay and never writes the match; pushes are deduplicated per player so a
-- 2 s tick costs nothing when nothing changed.
--
-- Also owns the post-match hand-off on Match servers: once the match has been Closed for
-- AUTO_RETURN_SECONDS, everyone still there who has not chosen (Play Again queues them) is sent
-- back to the Hub. Results and rewards are settled and saved before Closed, so leaving can never
-- lose them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Staging = require(ReplicatedStorage.Shared.Platform.Staging)
local PlatformServer = require(script.Parent.PlatformServer)
local TeleportCoordinator = require(script.Parent.TeleportCoordinator)

type Server = PlatformServer.Server

local StagingPublisher = {}

StagingPublisher.AUTO_RETURN_SECONDS = 45 -- TUNABLE: post-match choice window

local function count(set: { [number]: boolean }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

-- Sends the stage if it differs from what this player last received. Returns whether it pushed.
function StagingPublisher.push(
	server: Server,
	userId: number,
	flow: Staging.Flow,
	stage: Staging.Stage,
	data: { [string]: any }?
): boolean
	local players = server.staging.players
	local entry = players[userId]
	local extra: { [string]: any } = data or {}
	local signature = flow .. "|" .. stage .. "|" .. tostring(extra.arrived or "")
	if entry and entry.signature == signature then
		return false
	end
	type Entry = { signature: string, arrivedAt: number, afterLock: boolean }
	local current: Entry = entry
		or { signature = "", arrivedAt = server.ctx.clock.now(), afterLock = false }
	players[userId] = current
	current.signature = signature
	local payload: { [string]: any } = table.clone(extra)
	payload.version = Staging.VERSION
	payload.flow = flow
	payload.stage = stage
	server.ctx.push.send(userId, "staging", payload)
	return true
end

-- Hub side: the players about to travel (casual.join, a found Ranked match, a Custom join).
function StagingPublisher.travel(
	server: Server,
	userIds: { number },
	flow: Staging.Flow,
	stage: Staging.Stage,
	data: { [string]: any }?
)
	for _, userId in userIds do
		StagingPublisher.push(server, userId, flow, stage, data)
	end
end

-- Match side: a player was admitted. A reconnect keeps how they first joined.
function StagingPublisher.admitted(server: Server, userId: number, reconnect: boolean)
	local match = server.match
	if not match then
		return
	end
	local players = server.staging.players
	local entry = players[userId]
	if entry and reconnect then
		entry.signature = "" -- re-send their current stage
		return
	end
	players[userId] = {
		signature = "",
		arrivedAt = server.ctx.clock.now(),
		afterLock = Staging.isAfterLock(match.phase),
	}
end

function StagingPublisher.forget(server: Server, userId: number)
	server.staging.players[userId] = nil
end

type Leaving = { userId: number, flow: Staging.Flow, data: { [string]: any } }

local GROUP_SIZE = 16 -- TeleportCoordinator's per-request limit (the 16-player ceiling)

-- The post-match hand-off: everyone leaving this tick travels together, one teleport per group,
-- so they land on the same Hub server and a full match is one call, not sixteen (review P2-1).
-- If a group is refused before it starts (someone just left), each player goes on their own.
local function returnHome(server: Server, hub: number, leaving: { Leaving }, sentHome: { number })
	local function send(group: { Leaving }): boolean
		local userIds = {}
		for _, player in group do
			table.insert(userIds, player.userId)
		end
		local sent = TeleportCoordinator.send(server.coordinator, {
			purpose = "results",
			userIds = userIds,
			target = { placeId = hub },
		})
		if sent.ok then
			for _, player in group do
				table.insert(sentHome, player.userId)
				StagingPublisher.push(server, player.userId, player.flow, "returning", player.data)
			end
		end
		return sent.ok or sent.code == "TELEPORT_FAILED"
	end
	local function settle(group: { Leaving })
		for _, player in group do
			if not table.find(sentHome, player.userId) then
				StagingPublisher.push(server, player.userId, player.flow, "postMatch", player.data)
			end
		end
	end
	for first = 1, #leaving, GROUP_SIZE do
		local group = table.move(leaving, first, math.min(first + GROUP_SIZE - 1, #leaving), 1, {})
		if not send(group) and #group > 1 then
			for _, player in group do
				send({ player })
			end
		end
		settle(group)
	end
end

-- Match side, every platform tick: publish each present player's stage; run the post-match
-- hand-off. Returns the players sent home this tick.
function StagingPublisher.tickMatch(server: Server): { number }
	local sentHome = {}
	local leaving: { Leaving } = {}
	local match = server.match
	if not match then
		return sentHome
	end
	local ctx = server.ctx
	local now = ctx.clock.now()
	local entry = match.entry
	local flow: Staging.Flow = Staging.flowFor(entry.matchType, false)
	local roster = match.roster
	if match.phase == "Closed" then
		server.staging.closedAt = server.staging.closedAt or now
	else
		server.staging.closedAt = nil -- a Custom's next round: its own close starts a new window
	end
	-- A Custom session outlives its rounds: its results reopen the lobby (CustomLobby) instead of
	-- sending everyone home; RETURN TO HUB is each player's own choice (custom.leave).
	local lobby = match.custom
	local session = lobby ~= nil and lobby.state ~= "closed" and not match.declined
	local closedFor = if match.declined
		then math.huge
		elseif session then 0
		elseif server.staging.closedAt then now - server.staging.closedAt
		else 0
	local hub = ctx.places.placeFor("Hub")
	for userId in match.present do
		if match.spectating[userId] then
			continue
		end
		local player = server.staging.players[userId]
		if not player then
			StagingPublisher.admitted(server, userId, false)
			player = server.staging.players[userId]
		end
		local playerFlow: Staging.Flow = if flow ~= "ranked"
				and flow ~= "custom"
				and player.afterLock
			then "casualJoinInProgress"
			else flow
		local stage: Staging.Stage =
			Staging.matchStage(playerFlow, match.phase, player.afterLock, now - player.arrivedAt)
		local data: { [string]: any } = { modeId = entry.modeId, mapId = entry.mapId }
		if stage == "arriving" and roster then
			data.expected = #roster.config.expectedPlayers
			data.arrived = count(roster.arrived)
			data.loadDeadline = roster.createdAt + roster.config.loadTimeoutSeconds
		elseif stage == "postMatch" and session and lobby then
			-- The results reopen the lobby at `returnsAt` (nil once it already has).
			data.options = Staging.customOptions(lobby.hostUserId == userId)
			data.returnsAt = lobby.resultsUntil
			data.lobbyReturn = true
		elseif stage == "postMatch" then
			data.options = Staging.options(playerFlow)
			data.returnsAt = (server.staging.closedAt :: number)
				+ StagingPublisher.AUTO_RETURN_SECONDS
		end
		if
			stage == "postMatch"
			and closedFor >= StagingPublisher.AUTO_RETURN_SECONDS
			and hub
			and not server.queued[userId]
			and not TeleportCoordinator.isPending(server.coordinator, userId)
		then
			table.insert(leaving, { userId = userId, flow = playerFlow, data = data })
			continue
		end
		StagingPublisher.push(server, userId, playerFlow, stage, data)
	end
	if hub then
		returnHome(server, hub, leaving, sentHome)
	end
	return sentHome
end

return table.freeze(StagingPublisher)
