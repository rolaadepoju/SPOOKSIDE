--!strict
-- The Hub place's world for the slice: builds the development plaza (Maps/HubPlaza) and turns the
-- Gate's PLAY prompt into an ordinary casual.join through the platform gateway (every gate applies;
-- the prompt only says who pressed it). Hub places only. The plaza itself never holds a match or
-- a pumpkin: the Hub's own Casual round plays in its gameplay region (Casual/HubCasualHost).

local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService:WaitForChild("Server")
local HubPlaza = require(Server.Maps.HubPlaza)
local PlaceDirectory = require(Server.Platform.PlaceDirectory)
local PlaceConfig = require(Server.Platform.Roblox.PlaceConfig)
local PlatformSystem = require(script.Parent.PlatformSystem)

local HubSystem = {}

local function isHub(): boolean
	-- Resolved here (not through PlatformSystem) because init order between systems is not fixed.
	local roles = PlaceDirectory.rolesFor(PlaceConfig, game.GameId)
	return PlaceDirectory.diagnose(roles, game.PlaceId).role == "Hub"
end

function HubSystem.init()
	if isHub() then
		HubPlaza.build() -- before anyone's character spawns
	end
end

function HubSystem.start()
	local prompt = HubPlaza.prompt()
	if not prompt then
		return
	end
	prompt.Triggered:Connect(function(player: Player)
		local result = PlatformSystem.request(player.UserId, "casual.join", {})
		local server = PlatformSystem.server()
		if result and not result.ok and server then
			server.ctx.push.send(player.UserId, "playFailed", { code = result.code })
		end
	end)
end

return HubSystem
