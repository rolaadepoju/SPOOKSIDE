--!strict
-- The server creates every remote (ReplicatedStorage.Remotes); clients only find and call them.
-- Each handler validates in this order: rate limit, payload shape, game state, ownership. No remote
-- accepts scores, possession, XP, Coins, RP, placements, wins or stat totals
-- (NEXT_IMPLEMENTATION_PLAN.md §4).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local folder: Folder? = nil

local function container(): Folder
	local existing = folder
	if existing then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "Remotes"
	created.Parent = ReplicatedStorage
	folder = created
	return created
end

-- A RemoteFunction whose handler returns (ok, reason?). Errors inside a handler are caught and
-- reported as "error" so a bad request can never break the server loop.
function Remotes.handle(
	name: string,
	handler: (player: Player, payload: unknown) -> (boolean, string?)
)
	local remote = Instance.new("RemoteFunction")
	remote.Name = name
	remote.OnServerInvoke = function(player: Player, payload: unknown)
		local ok, accepted, reason = pcall(handler, player, payload)
		if not ok then
			warn(
				string.format(
					"[Remotes] %s from %d failed: %s",
					name,
					player.UserId,
					tostring(accepted)
				)
			)
			return false, "error"
		end
		return accepted, reason
	end
	remote.Parent = container()
	return remote
end

return Remotes
