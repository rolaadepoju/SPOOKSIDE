--!strict
-- Whether a player's own round on this server holds back a change to their monsters
-- (docs/architecture/HUB_AND_BEGINNER.md §2.1). Engine-free: built only from what the platform
-- already knows (the Hub's Casual host, the Beginner match phase). Never a competitive hot-swap:
--
--   Locker (loadout.save)   Hub: closed while the player is enrolled in this Hub's round
--                           (choosing, ready, playing or on its results): Monster Select owns the
--                           pick until the lock, and READY there saves it. Open again once they are
--                           back in the plaza (social, or queued for the next round), where the
--                           change shows on their social body at once.
--                           Beginner: closed while the server's own match is in play (Locked →
--                           Live); a save before the lock is what that lock uses.
--   Roster choice           waits only while the player's round is in play (Locked → Live): a player
--   (roster.choose)         who levels mid-round finishes the round, then chooses.

local PlatformServer = require(script.Parent.PlatformServer)

type Server = PlatformServer.Server

local RoundGate = {}

-- Match phases in which a round is being played (the loadout is locked).
RoundGate.IN_PLAY = table.freeze({
	Locked = true,
	Loading = true,
	Intro = true,
	Countdown = true,
	Live = true,
} :: { [string]: boolean })

-- Hub Current Game states in which the player belongs to this Hub's round.
local ENROLLED: { [string]: boolean } =
	{ loadout = true, ready = true, playing = true, postmatch = true }

function RoundGate.inPlay(phase: string?): boolean
	return phase ~= nil and RoundGate.IN_PLAY[phase] == true
end

-- The player's Current Game state on a Hub ("social" without a Casual host).
local function hubState(server: Server, userId: number): string
	local host = server.casualHost
	if not host then
		return "social"
	end
	local view = host.view(userId)
	return if typeof(view) == "table" and typeof(view.state) == "string"
		then view.state
		else "social"
end

-- The error code a Locker change would get now, or nil when it is allowed.
-- THE YARD (Beginner role) with its round host follows the Hub's per-player rules exactly: it is
-- the same social runtime (docs/architecture/THE_YARD.md §2).
local function socialHost(server: Server): boolean
	return server.role == "Hub" or (server.role == "Beginner" and server.casualHost ~= nil)
end

function RoundGate.lockerBlock(server: Server, userId: number): string?
	if socialHost(server) then
		return if ENROLLED[hubState(server, userId)] then "MATCH_IN_PROGRESS" else nil
	elseif server.role == "Beginner" then
		return if RoundGate.inPlay(server.localPhase) then "MATCH_IN_PROGRESS" else nil
	end
	return nil
end

-- The error code a roster choice would get now, or nil when it is allowed.
function RoundGate.choiceBlock(server: Server, userId: number): string?
	if socialHost(server) then
		return if hubState(server, userId) == "playing" then "MATCH_IN_PROGRESS" else nil
	elseif server.role == "Beginner" then
		return if RoundGate.inPlay(server.localPhase) then "MATCH_IN_PROGRESS" else nil
	end
	return nil
end

return table.freeze(RoundGate)
