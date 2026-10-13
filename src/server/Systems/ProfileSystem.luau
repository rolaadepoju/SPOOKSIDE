--!strict
-- Owns the player profile lifecycle on every place: load on join, release (save) on leave, save
-- everything on shutdown, and hand the platform its only profile access
-- (Platform/Roblox/ProfileBridge.provide). Match settlement and platform services both work on
-- the profiles loaded here; neither loads, locks or releases on its own.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService.Server
local ProfileBridge = require(Server.Platform.Roblox.ProfileBridge)
local ProfileService = require(Server.Profile.ProfileService)

local ProfileSystem = {}

function ProfileSystem.init()
	ProfileBridge.provide(ProfileService.port())
end

function ProfileSystem.start()
	local function onJoin(player: Player)
		ProfileService.load(player.UserId)
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoin, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		ProfileService.release(player.UserId)
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			ProfileService.save(player.UserId)
		end
	end)
	print("[Profile] storage adapter: " .. ProfileService.adapterName())
end

return ProfileSystem
