--!strict
-- Small per-player JSON values the server publishes for that player's OWN screens (their
-- settings, their post-match result, their tutorial stage): StringValues inside a ScreenGui named
-- SpkData in the player's PlayerGui. Server-made PlayerGui content replicates to that one client
-- only, so no other player can read it; ResetOnSpawn is off, so it survives respawns; it is a
-- current-state snapshot, so a client that attaches late reads the same values (review P1-5).
-- Player attributes cannot carry these (a Player's string attributes stop at 50 characters).
-- Display data only: the server never reads them back.

local HttpService = game:GetService("HttpService")

local PlayerData = {}

PlayerData.FOLDER = "SpkData"

local function holderFor(player: Player): Instance?
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
		or player:WaitForChild("PlayerGui", 5)
	if not playerGui then
		return nil
	end
	local holder = playerGui:FindFirstChild(PlayerData.FOLDER)
	if not holder then
		local created = Instance.new("ScreenGui")
		created.Name = PlayerData.FOLDER
		created.ResetOnSpawn = false
		created.Enabled = false
		created.Parent = playerGui
		holder = created
	end
	return holder
end

function PlayerData.set(player: Player, name: string, value: any)
	local holder = holderFor(player)
	if not holder then
		return
	end
	local item = holder:FindFirstChild(name)
	if not item then
		local created = Instance.new("StringValue")
		created.Name = name
		created.Parent = holder
		item = created
	end
	(item :: StringValue).Value = if value == nil then "" else HttpService:JSONEncode(value)
end

return table.freeze(PlayerData)
