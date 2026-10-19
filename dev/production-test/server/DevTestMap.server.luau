--!strict
-- DEV ONLY: a throwaway greybox map for exercising the production match runtime in Studio
-- (production-test.project.json). Not production content: no art, just the map contract
-- (workspace.Map with MapId, 16 FFA SpawnPoint markers, a PumpkinHome marker and a floor).

local map = Instance.new("Model")
map.Name = "Map"
map:SetAttribute("MapId", "dev_greybox_yard")
map:SetAttribute("DevMinPlayers", 1) -- let a solo Studio test start
map:SetAttribute("DevLiveSeconds", 40) -- short rounds for tests
-- Set workspace attribute DevMatchType = "Ranked" in Studio to play the local round as Ranked
-- (Match/MatchService honours it only on an unconfigured Studio place).
map:SetAttribute("DevMatchType", workspace:GetAttribute("DevMatchType"))
-- Set workspace attribute DevMode = "capture_the_pumpkin" in Studio to play Capture on this greybox
-- (Match/MatchService honours it only on an unconfigured Studio place).
map:SetAttribute("DevMode", workspace:GetAttribute("DevMode"))

local function part(name: string, size: Vector3, position: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = position
	p.Color = color
	p.Parent = map
	return p
end

local floor =
	part("Floor", Vector3.new(160, 2, 160), Vector3.new(0, -1, 0), Color3.fromRGB(90, 80, 110))
map.PrimaryPart = floor
part("WallNorth", Vector3.new(30, 8, 2), Vector3.new(0, 4, -40), Color3.fromRGB(70, 60, 90))
part("WallSouth", Vector3.new(30, 8, 2), Vector3.new(0, 4, 40), Color3.fromRGB(70, 60, 90))
part("Block", Vector3.new(8, 4, 8), Vector3.new(25, 2, 0), Color3.fromRGB(70, 90, 100))

local home = part(
	"PumpkinHome",
	Vector3.new(4, 0.2, 4),
	Vector3.new(0, 0.1, 0),
	Color3.fromRGB(255, 170, 60)
)
home.CanCollide = false
home:AddTag("PumpkinHome")

for i = 1, 16 do
	local angle = (i - 1) * 2 * math.pi / 16
	local marker = part(
		string.format("Spawn%02d", i),
		Vector3.new(3, 0.2, 3),
		Vector3.new(math.cos(angle) * 55, 0.1, math.sin(angle) * 55),
		Color3.fromRGB(80, 160, 150)
	)
	marker.CanCollide = false
	marker:SetAttribute("SpawnGroup", "ffa")
	marker:AddTag("SpawnPoint")
end

-- The Capture contract (Match/CaptureStage): a stand per team (CaptureHome, Team 1/2) and team
-- spawn groups teamA/teamB behind each stand.
for team, x in { [1] = -60, [2] = 60 } do
	local stand = part(
		"CaptureHome" .. team,
		Vector3.new(6, 0.2, 6),
		Vector3.new(x, 0.1, 0),
		if team == 1 then Color3.fromRGB(110, 150, 230) else Color3.fromRGB(235, 225, 200)
	)
	stand.CanCollide = false
	stand:SetAttribute("Team", team)
	stand:AddTag("CaptureHome")
	for i = 1, 8 do
		local marker = part(
			string.format("TeamSpawn%d_%d", team, i),
			Vector3.new(3, 0.2, 3),
			Vector3.new(x + (if team == 1 then -12 else 12), 0.1, (i - 4.5) * 6),
			Color3.fromRGB(60, 120, 120)
		)
		marker.CanCollide = false
		marker:SetAttribute("SpawnGroup", if team == 1 then "teamA" else "teamB")
		marker:AddTag("SpawnPoint")
	end
end

map.Parent = workspace
