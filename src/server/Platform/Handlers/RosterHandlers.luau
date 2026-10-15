--!strict
-- roster.choose: the launch roster's open unlock choice (Meta/MonsterRoster,
-- docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §2.1). The server decides which choice is open
-- (the starter, or the Level 2 / Level 3 pick) and what is on offer; the client only names one
-- monster. Refused while the player's round is in play (Platform/RoundGate): they finish the round,
-- then choose. Never costs Coins or Robux. Today the Beginner interim screen sends it; the Yard's
-- Monster Hall doors will send the same intent (client: Platform/RosterClient.choose).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local MonsterRoster = require(Shared.Meta.MonsterRoster)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local PlatformServer = require(script.Parent.Parent.PlatformServer)
local Ports = require(script.Parent.Parent.Ports)
local RoundGate = require(script.Parent.Parent.RoundGate)

type Server = PlatformServer.Server

export type Deps = {
	profiles: Ports.ProfilePort,
	analytics: Ports.AnalyticsSink,
}

local RosterHandlers = {}

-- One analytics event per unlock (a choice, the starter, and the automatic unlocks), and
-- `roster_completed` when these grants left no launch monster locked. `profile` is the live
-- profile after the grants.
function RosterHandlers.announce(
	analytics: Ports.AnalyticsSink,
	userId: number,
	profile: ProfileSchema.Profile,
	grants: { MonsterRoster.Grant }
)
	local level = profile.Progression.Level
	for _, item in grants do
		analytics.emit("monster_unlocked", {
			userId = userId,
			monster = item.monster,
			source = item.source,
			level = level,
		})
	end
	if #grants > 0 and #MonsterRoster.locked(profile) == 0 then
		analytics.emit("roster_completed", {
			userId = userId,
			level = level,
			monsters = #MonsterRoster.launch(),
		})
	end
end

-- Settles the open choice for `userId` once the caller has checked the round. Shared by the
-- intent and, on places without the platform (local test places), the match-side remote
-- (Systems/RosterSystem).
function RosterHandlers.settle(deps: Deps, userId: number, monster: unknown): ErrorCodes.Result
	local profile, readOnly = deps.profiles.get(userId)
	if not profile or readOnly then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	local outcome: MonsterRoster.ChoiceResult? = nil
	local ok = deps.profiles.update(userId, function(live)
		outcome = MonsterRoster.choose(live, monster)
		return nil
	end)
	local result = outcome :: MonsterRoster.ChoiceResult?
	if not ok or not result then
		return ErrorCodes.fail("PROFILE_NOT_READY")
	end
	if not result.ok then
		return {
			ok = false,
			code = ErrorCodes.fromReason("roster", result.reason),
			data = { reason = result.reason },
		}
	end
	RosterHandlers.announce(deps.analytics, userId, profile, result.grants)
	-- Saved now (best effort): a lost write only leaves the same choice open again, never a second
	-- unlock, because the record and the ownership change together.
	deps.profiles.commit(userId)
	return ErrorCodes.ok({
		monster = result.monster,
		source = result.source,
		grants = result.grants,
		roster = MonsterRoster.view(profile, false),
	})
end

function RosterHandlers.choose(server: Server, userId: number, monster: unknown): ErrorCodes.Result
	local blocked = RoundGate.choiceBlock(server, userId)
	if blocked then
		return ErrorCodes.fail(blocked)
	end
	return RosterHandlers.settle(server.ctx, userId, monster)
end

function RosterHandlers.routes(): { [string]: any }
	return {
		["roster.choose"] = {
			bucket = "reward",
			roles = { "Beginner", "Hub" },
			blockedInMaintenance = true,
			handler = function(server: Server, userId: number, payload)
				return RosterHandlers.choose(server, userId, payload.monster)
			end,
		},
	}
end

return table.freeze(RosterHandlers)
