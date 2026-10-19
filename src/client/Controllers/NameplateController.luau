--!strict
-- The overhead nameplate: other players' display name and equipped title over their SOCIAL bodies
-- in the Hub and the Yard, styled by their equipped nameplate (UI/Ink/Identity over
-- UX/IdentityView). Restrained on purpose: a small plate, never in a live round, never any
-- tactical information (no health, ranks, scores or Mastery).
--
-- Data: three Player attributes the server writes from the SAVED, owned, equipped items
-- (server/Platform/IdentityFlair: SS_Title, SS_TitleStyle, SS_Nameplate). The client never decides
-- what a player owns; an unknown style key draws the calm default plate.
--
-- Cost: one BillboardGui per other social body, at most IdentityView.OVERHEAD_MAX, each a handful
-- of Frames. The engine culls by distance (BillboardGui.MaxDistance = OVERHEAD_DISTANCE). Plates
-- are created and destroyed from events only (a body tagged or untagged, an attribute changed, a
-- player leaving, a setting or the place role changing); there is no per-frame or polling work.
--
-- Hidden when the player turns off "Others' names and titles" (Settings), on a Match place, and on
-- any body that is not social (a body in a round is a simulation actor and gets nothing). While a
-- plate shows, the body's default Roblox name is hidden locally so the name appears once.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Context = require(Shared:WaitForChild("Gameplay"):WaitForChild("Context"))
local IdentityView = require(Shared:WaitForChild("UX"):WaitForChild("IdentityView"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Identity = require(UI:WaitForChild("Ink"):WaitForChild("Identity"))
local Session = require(UI:WaitForChild("Session"))

local NameplateController = {}

local OFFSET = Vector3.new(0, 2.6, 0) -- above the head
local LOCAL = Players.LocalPlayer

type Plate = { gui: BillboardGui, humanoid: Humanoid? }
local plates: { [Player]: Plate } = {}
local count = 0
local building: { [Player]: boolean } = {}

local function shown(): boolean
	if ReplicatedStorage:GetAttribute("PlaceRole") == "Match" then
		return false
	end
	return Session.settings().ShowOthersFlair ~= false
end

local function drop(player: Player)
	local plate = plates[player]
	if not plate then
		return
	end
	plates[player] = nil
	count -= 1
	plate.gui:Destroy()
	local humanoid = plate.humanoid
	if humanoid and humanoid.Parent then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	end
end

local function plateWidth(name: string): number
	return math.clamp(#name * 11 + 54, 96, 220)
end

local function make(player: Player, body: Model, adornee: BasePart)
	local lines = IdentityView.overhead(
		player.DisplayName,
		player:GetAttribute(IdentityView.ATTR.title),
		player:GetAttribute(IdentityView.ATTR.nameplate)
	)
	local titleStyle = player:GetAttribute(IdentityView.ATTR.titleStyle)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SpkNameplate"
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(230, if lines.title then 62 else 38)
	gui.StudsOffsetWorldSpace = OFFSET
	gui.MaxDistance = IdentityView.OVERHEAD_DISTANCE
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Active = false
	gui.ResetOnSpawn = false
	Identity.nameplate(gui, lines.name, { style = lines.nameplate }, {
		surface = "night",
		flat = true,
		size = UDim2.fromOffset(plateWidth(lines.name), 34),
		position = UDim2.fromScale(0.5, 0),
		anchor = Vector2.new(0.5, 0),
		textSize = 20,
		name = "Nameplate",
	})
	if lines.title then
		local title = Identity.title(
			gui,
			{
				name = lines.title,
				style = if typeof(titleStyle) == "string" then titleStyle else nil,
			},
			"night",
			{
				size = 17,
				box = UDim2.fromOffset(230, 22),
				align = Enum.TextXAlignment.Center,
				shadow = true,
				name = "Title",
			}
		)
		if title then
			title.Position = UDim2.fromOffset(0, 38)
		end
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	gui.Parent = LOCAL:FindFirstChildOfClass("PlayerGui")
	plates[player] = { gui = gui, humanoid = humanoid }
	count += 1
end

-- (Re)builds one player's plate from their current body and attributes.
local function build(player: Player)
	if player == LOCAL or building[player] then
		return
	end
	drop(player)
	if not shown() then
		return
	end
	local body = player.Character
	if not body or not body:HasTag(Context.SOCIAL_TAG) then
		return
	end
	if count >= IdentityView.OVERHEAD_MAX then
		return
	end
	building[player] = true
	task.spawn(function()
		-- A body that is still streaming in has no head yet: wait for it once, with a limit.
		local adornee = body:FindFirstChild("Head") or body:WaitForChild("HumanoidRootPart", 5)
		building[player] = nil
		if
			adornee
			and adornee:IsA("BasePart")
			and player.Parent
			and player.Character == body
			and body:HasTag(Context.SOCIAL_TAG)
			and plates[player] == nil
			and count < IdentityView.OVERHEAD_MAX
			and shown()
		then
			make(player, body, adornee)
		end
	end)
end

local function rebuildAll()
	for _, player in Players:GetPlayers() do
		build(player)
	end
end

local function watch(player: Player)
	if player == LOCAL then
		return
	end
	local attributes: { string } =
		{ IdentityView.ATTR.title, IdentityView.ATTR.titleStyle, IdentityView.ATTR.nameplate }
	for _, name in attributes do
		player:GetAttributeChangedSignal(name):Connect(function()
			build(player)
		end)
	end
	-- The social tag may replicate before the client assigns player.Character: build on both.
	player.CharacterAdded:Connect(function()
		task.defer(build, player)
	end)
	build(player)
end

function NameplateController.start()
	if not LOCAL then
		return
	end
	local function onBody(instance: Instance)
		local player = Players:GetPlayerFromCharacter(instance)
		if player then
			build(player)
		end
	end
	CollectionService:GetInstanceAddedSignal(Context.SOCIAL_TAG):Connect(onBody)
	CollectionService:GetInstanceRemovedSignal(Context.SOCIAL_TAG):Connect(function(instance)
		local player = Players:GetPlayerFromCharacter(instance)
		if player then
			drop(player)
		end
	end)
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		drop(player)
		building[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	-- A setting or the place role changing (a route to a Match place) rebuilds every plate once.
	Session.onSettings(rebuildAll)
	ReplicatedStorage:GetAttributeChangedSignal("PlaceRole"):Connect(rebuildAll)
end

return NameplateController
