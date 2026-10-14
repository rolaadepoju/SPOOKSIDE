--!strict
-- Small per-player JSON values the server publishes for that player's own screens (their
-- settings, their reward breakdown): StringValues in Player.SpkData. Player attributes cannot hold
-- them (string attributes on a Player are limited to 50 characters). Display data only: the server
-- never reads these back.

local HttpService = game:GetService("HttpService")

local PlayerData = {}

PlayerData.FOLDER = "SpkData"

function PlayerData.set(player: Player, name: string, value: any)
	local folder = player:FindFirstChild(PlayerData.FOLDER)
	if not folder then
		local created = Instance.new("Folder")
		created.Name = PlayerData.FOLDER
		created.Parent = player
		folder = created
	end
	local holder = (folder :: Instance):FindFirstChild(name)
	if not holder then
		local created = Instance.new("StringValue")
		created.Name = name
		created.Parent = folder
		holder = created
	end
	(holder :: StringValue).Value = if value == nil then "" else HttpService:JSONEncode(value)
end

return table.freeze(PlayerData)
