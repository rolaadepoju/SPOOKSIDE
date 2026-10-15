--!strict
-- The ONE place that starts teleports. Callers name a purpose, the players and a destination the
-- SERVER resolved (MatchDirectory, CasualStore, CustomStore, RankedStore, place roles); nothing
-- here comes from a client. The coordinator validates the destination, writes the teleport data,
-- tracks pending teleports, retries per TeleportPolicy and, when it gives up, runs the purpose's
-- cleanup hook (release seats, excuse a Ranked player, keep a reconnect pointer...).

local Ports = require(script.Parent.Ports)
local TeleportPolicy = require(script.Parent.TeleportPolicy)

export type Request = {
	purpose: TeleportPolicy.Purpose,
	userIds: { number },
	target: Ports.TeleportTarget,
	matchId: string?,
	holdToken: string?,
	partyId: string?,
	-- Casual Play Again: the Hub starts the next Current Game on arrival. A hint the Hub re-checks
	-- (it runs an ordinary `casual.join` with every gate), never an instruction.
	autoJoin: boolean?,
	-- A Match server refused this arrival: the stable reason code (ErrorCodes) the Hub shows, so
	-- nobody is bounced back without a word. Display only; nothing reads it as an instruction.
	refusal: string?,
	-- Re-checked before a retry (e.g. reconnect deadline not passed). Defaults to valid.
	stillValid: (() -> boolean)?,
}

export type Pending = {
	request: Request,
	startedAt: number,
	attempts: number,
}

export type GiveUpHook = (pending: Pending, userId: number, outcome: TeleportPolicy.Outcome) -> ()

export type Coordinator = {
	ctx: Ports.Context,
	pending: { [number]: Pending },
	hooks: { [string]: GiveUpHook },
	failures: { { userId: number, purpose: string, reason: string } },
}

export type SendResult = { ok: boolean, code: string? }

-- Purposes that may only land on one public place role.
local REQUIRED_ROLE: { [string]: string } = {
	toBeginner = "Beginner",
	toTutorial = "Tutorial",
	toHub = "Hub",
	graduation = "Hub",
	results = "Hub",
}

-- Purposes whose reserved destination is not a Match server (default "Match").
local RESERVED_ROLE: { [string]: string } = {
	toTutorial = "Tutorial", -- The First Knock: one reserved Tutorial server per player
}

local TeleportCoordinator = {}

function TeleportCoordinator.new(ctx: Ports.Context): Coordinator
	local coordinator: Coordinator = { ctx = ctx, pending = {}, hooks = {}, failures = {} }
	ctx.teleport.onFailure(function(userId: number, reason: string)
		TeleportCoordinator.failed(coordinator, userId, reason)
	end)
	return coordinator
end

-- Registers the cleanup to run when a purpose gives up for a player.
function TeleportCoordinator.onGiveUp(
	coordinator: Coordinator,
	purpose: TeleportPolicy.Purpose,
	hook: GiveUpHook
)
	coordinator.hooks[purpose] = hook
end

-- Destination checks: a configured place of the right role, an access code exactly when the
-- purpose needs a reserved server, players actually on this server and not already travelling.
function TeleportCoordinator.validate(coordinator: Coordinator, request: Request): string?
	local ctx = coordinator.ctx
	if
		not TeleportPolicy.isPurpose(request.purpose)
		or #request.userIds == 0
		or #request.userIds > 16
	then
		return "REQUEST_INVALID"
	end
	local role: string? = ctx.places.roleOf(request.target.placeId)
	local outcome = TeleportPolicy.outcome(request.purpose)
	if not role then
		return "SERVICE_UNAVAILABLE"
	end
	if outcome.reservedDestination then
		if
			role ~= (RESERVED_ROLE[request.purpose] or "Match")
			or typeof(request.target.accessCode) ~= "string"
			or #request.target.accessCode == 0
		then
			return "SERVICE_UNAVAILABLE"
		end
	elseif request.target.accessCode ~= nil or role == "Match" then
		return "SERVICE_UNAVAILABLE"
	end
	local need = REQUIRED_ROLE[request.purpose]
	if need and need ~= role then
		return "REQUEST_INVALID"
	end
	for _, userId in request.userIds do
		if not ctx.players.isHere(userId) then
			return "REQUEST_INVALID"
		end
		if coordinator.pending[userId] then
			return "TELEPORT_IN_PROGRESS"
		end
	end
	return nil
end

local function teleportData(coordinator: Coordinator, request: Request): { [string]: any }
	-- Hints only: the destination re-validates everything against server records.
	return {
		v = 1,
		purpose = request.purpose,
		matchId = request.matchId,
		partyId = request.partyId,
		autoJoin = if request.autoJoin then true else nil,
		refusal = request.refusal,
		from = coordinator.ctx.jobId,
		issuedAt = coordinator.ctx.clock.now(),
	}
end

local function giveUp(coordinator: Coordinator, userId: number, pending: Pending, reason: string)
	coordinator.pending[userId] = nil
	table.insert(
		coordinator.failures,
		{ userId = userId, purpose = pending.request.purpose :: string, reason = reason }
	)
	coordinator.ctx.analytics.emit("teleport_failed", {
		userId = userId,
		purpose = pending.request.purpose,
		attempts = pending.attempts,
	})
	local hook = coordinator.hooks[pending.request.purpose]
	if hook then
		hook(pending, userId, TeleportPolicy.outcome(pending.request.purpose))
	end
end

-- Starts the teleport. A synchronous failure is retried immediately while attempts remain.
function TeleportCoordinator.send(coordinator: Coordinator, request: Request): SendResult
	local problem = TeleportCoordinator.validate(coordinator, request)
	if problem then
		return { ok = false, code = problem }
	end
	local ctx = coordinator.ctx
	local pending: Pending = { request = request, startedAt = ctx.clock.now(), attempts = 0 }
	for _, userId in request.userIds do
		coordinator.pending[userId] = pending
	end
	ctx.analytics.emit(
		"teleport_started",
		{ purpose = request.purpose, players = #request.userIds }
	)
	while true do
		pending.attempts += 1
		local ok = ctx.teleport.teleport(
			request.target,
			request.userIds,
			teleportData(coordinator, request)
		)
		if ok then
			return { ok = true }
		end
		local valid = request.stillValid == nil or (request.stillValid :: () -> boolean)()
		if TeleportPolicy.decide(request.purpose, pending.attempts, valid) == "giveUp" then
			for _, userId in request.userIds do
				giveUp(coordinator, userId, pending, "sync")
			end
			return { ok = false, code = "TELEPORT_FAILED" }
		end
	end
end

-- Async failure for one player (TeleportInitFailed). Retries that player alone, or gives up.
-- The retry gets its own record, so in a group teleport one player's retries never use up the
-- others' attempts or restart their timeout (review P2-1).
function TeleportCoordinator.failed(coordinator: Coordinator, userId: number, reason: string)
	local pending = coordinator.pending[userId]
	if not pending then
		return
	end
	local request = pending.request
	local valid = request.stillValid == nil or (request.stillValid :: () -> boolean)()
	if TeleportPolicy.decide(request.purpose, pending.attempts, valid) == "retry" then
		pending = {
			request = request,
			startedAt = coordinator.ctx.clock.now(),
			attempts = pending.attempts + 1,
		}
		coordinator.pending[userId] = pending
		local ok = coordinator.ctx.teleport.teleport(
			request.target,
			{ userId },
			teleportData(coordinator, request)
		)
		if ok then
			return
		end
	end
	giveUp(coordinator, userId, pending, reason)
end

-- The player left this server: the teleport worked (or they quit). Either way nothing is pending.
function TeleportCoordinator.left(coordinator: Coordinator, userId: number)
	coordinator.pending[userId] = nil
end

-- Players still here long after their teleport started count as failed.
function TeleportCoordinator.tick(coordinator: Coordinator)
	local now = coordinator.ctx.clock.now()
	for userId, pending in coordinator.pending do
		if now - pending.startedAt >= TeleportPolicy.TIMEOUT then
			if coordinator.ctx.players.isHere(userId) then
				TeleportCoordinator.failed(coordinator, userId, "timeout")
			else
				coordinator.pending[userId] = nil
			end
		end
	end
end

function TeleportCoordinator.isPending(coordinator: Coordinator, userId: number): boolean
	return coordinator.pending[userId] ~= nil
end

return table.freeze(TeleportCoordinator)
