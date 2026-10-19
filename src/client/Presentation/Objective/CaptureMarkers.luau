--!strict
-- The world half of the Capture the Pumpkin team identity and state (docs/modes/
-- TEAM_MODE_HUD_REQUIREMENTS.md §5): everything the player reads IN the world, built from UI
-- billboards and decals only (no 3D props), never by hue alone.
--
--   * a MARKER over each team pumpkin, visible through walls: the owner's badge (symbol + pattern
--     + colour), "YOURS" or the other team's word, the state in words (HOME, LOCKED, STOLEN,
--     LOOSE, GOING HOME) and, while it is away, its Candle: a wax stub burning down, a number only
--     in its last seconds (the flame gutters, never faster than 3 Hz and steady under Reduced
--     Flash). The local carrier's own pumpkin shows no marker (it is in their hands);
--   * a Jostle CRACK over a carried pumpkin after one Jostle, healed when it expires;
--   * the HEARTH RING on the ground at each stand: the team's colour, pattern and symbol at the
--     capture radius, with a lock while the home rule blocks that team from scoring;
--   * a small TAG over every other body of the round: a round badge for a teammate, a diamond for
--     an enemy, with the pumpkin icon on whoever carries one.
--
-- Presentation only; it reads the replicated pumpkin attributes (`owner`, `capStatus`, `candleEnd`,
-- `holder`) and the Capture snapshot (CaptureClient), and builds nothing for Keep the Pumpkin (its
-- pumpkin has owner 0). Marks are created and destroyed from events; the per-frame step only
-- compares a few values and writes a property when one changed, so it allocates nothing.
-- Loaded lazily by PumpkinPresenter the first time a Capture pumpkin appears (it needs UI/Theme).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CaptureHudView = require(Shared:WaitForChild("UX"):WaitForChild("CaptureHudView"))
local CaptureTeamView = require(Shared:WaitForChild("UX"):WaitForChild("CaptureTeamView"))
local CaptureThePumpkin = require(Shared:WaitForChild("Modes"):WaitForChild("CaptureThePumpkin"))
local Simulation = require(Shared:WaitForChild("Gameplay"):WaitForChild("Simulation"))
local Presentation = script.Parent.Parent
local PresentationSettings = require(Presentation:WaitForChild("PresentationSettings"))
local CaptureClient = require(script.Parent:WaitForChild("CaptureClient"))
local TeamMark = require(script.Parent:WaitForChild("TeamMark"))
local UI = Presentation.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local Icons = require(UI:WaitForChild("Ink"):WaitForChild("Icons"))

local CaptureMarkers = {}

local MARKER_OFFSET = Vector3.new(0, 2.9, 0)
local TAG_OFFSET = Vector3.new(0, 3.6, 0)
local ALLY_DISTANCE, ENEMY_DISTANCE = 140, 90
local RING_PX_PER_STUD = 20
local FLICKER_HZ = 3 -- the guttering flame never changes faster than this (the 3 Hz rule)

type Ring = { part: Part, lockSet: (boolean) -> (), team: number }

type Mark = {
	body: BasePart,
	owner: number,
	gui: BillboardGui,
	badge: Frame?,
	badgeKey: string,
	chip: TextLabel,
	candle: TeamMark.Candle,
	candleOn: boolean,
	crack: BillboardGui,
	chipText: string,
	flame: number,
	ring: Ring?,
	connections: { RBXScriptConnection },
}

type Tag = {
	model: Model,
	team: number,
	gui: BillboardGui,
	chip: Frame,
	carrying: boolean,
	relationKey: string,
	connections: { RBXScriptConnection },
}

local marks: { [BasePart]: Mark } = {}
local tags: { [Model]: Tag } = {}
local folder: Folder? = nil
local started = false
local tagsScanned = false -- the round's bodies were scanned for tags (Capture is on)

local STATE_WORD: { [string]: string } = {
	home = "HOME",
	rearming = "LOCKED",
	carried = "STOLEN",
	loose = "LOOSE",
	returning = "GOING HOME",
	unknown = "",
}

local function marksFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local made = Instance.new("Folder")
	made.Name = "CaptureMarks"
	made.Parent = workspace
	folder = made
	return made
end

local function relationOf(team: number): CaptureTeamView.Relation
	return CaptureTeamView.relation(CaptureClient.myTeam(), team)
end

-- Marker -----------------------------------------------------------------------------------------

local function buildBadge(mark: Mark)
	local old = mark.badge
	if old then
		old:Destroy()
	end
	local relation = relationOf(mark.owner)
	-- Over a pumpkin the badge shape says whose it is: round = yours, diamond = theirs.
	local badge = TeamMark.badge({
		parent = mark.gui,
		team = mark.owner,
		relation = relation,
		size = 44,
		pattern = true,
		name = "OwnerBadge",
	})
	badge.LayoutOrder = 1
	badge.Parent = mark.gui:FindFirstChild("Stack")
	mark.badge = badge
	mark.badgeKey = relation .. mark.owner
end

local function buildMark(body: BasePart, owner: number): Mark
	local gui = Instance.new("BillboardGui")
	gui.Name = "CapturePumpkinMarker"
	gui.Adornee = body
	gui.Size = UDim2.fromOffset(170, 112)
	gui.StudsOffsetWorldSpace = MARKER_OFFSET
	gui.AlwaysOnTop = true -- through walls: both pumpkins always matter
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	local stack = Instance.new("Frame")
	stack.Name = "Stack"
	stack.BackgroundTransparency = 1
	stack.Size = UDim2.fromScale(1, 1)
	stack.Parent = gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 3)
	list.Parent = stack

	-- The word plate: "YOURS · HOME", a night pill so the words read over any world.
	local chip = Instance.new("TextLabel")
	chip.Name = "State"
	chip.LayoutOrder = 2
	chip.BackgroundColor3 = Theme.surface.night
	chip.BackgroundTransparency = Theme.alpha.nightPlaque
	chip.Size = UDim2.fromOffset(160, 22)
	chip.FontFace = Theme.font.uiBold
	chip.TextSize = 14
	chip.TextColor3 = Theme.text.onNight
	chip.Text = ""
	chip.Parent = stack
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = chip

	local candleRow = Instance.new("Frame")
	candleRow.Name = "CandleRow"
	candleRow.LayoutOrder = 3
	candleRow.BackgroundTransparency = 1
	candleRow.Size = UDim2.fromOffset(160, 30)
	candleRow.Visible = false
	candleRow.Parent = stack
	local candle = TeamMark.candle(candleRow, 28)
	candle.holder.AnchorPoint = Vector2.new(0.5, 0)
	candle.holder.Position = UDim2.fromScale(0.5, 0)

	-- The Jostle crack: a separate billboard centred on the pumpkin itself, not through walls.
	local crack = Instance.new("BillboardGui")
	crack.Name = "CapturePumpkinCrack"
	crack.Adornee = body
	crack.Size = UDim2.fromOffset(62, 62)
	crack.AlwaysOnTop = false
	crack.LightInfluence = 0
	crack.Enabled = false
	TeamMark.crack(crack, 62)

	gui.Parent = body
	crack.Parent = body
	local mark: Mark = {
		body = body,
		owner = owner,
		gui = gui,
		badge = nil,
		badgeKey = "",
		chip = chip,
		candle = candle,
		candleOn = false,
		crack = crack,
		chipText = "",
		flame = -1,
		ring = nil,
		connections = {},
	}
	buildBadge(mark)
	return mark
end

local function dropRing(mark: Mark)
	local ring = mark.ring
	if ring then
		mark.ring = nil
		ring.part:Destroy()
	end
end

local function untrackMark(body: BasePart)
	local mark = marks[body]
	if not mark then
		return
	end
	marks[body] = nil
	for _, c in mark.connections do
		c:Disconnect()
	end
	dropRing(mark)
	mark.gui:Destroy()
	mark.crack:Destroy()
end

local function trackMark(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local owner = instance:GetAttribute("owner")
	if not CaptureTeamView.isTeam(owner) then
		return -- the Keep pumpkin (owner 0 or none): nothing here
	end
	local existing = marks[instance]
	if existing and existing.owner == owner then
		return
	end
	untrackMark(instance)
	local mark = buildMark(instance, owner :: number)
	marks[instance] = mark
	table.insert(
		mark.connections,
		instance.Destroying:Connect(function()
			untrackMark(instance)
		end)
	)
end

-- Builds the Hearth ring once the pumpkin has been seen at home.
local function ensureRing(mark: Mark)
	if mark.ring or mark.body:GetAttribute("capHome") ~= true then
		return
	end
	local position = mark.body.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excluded = {}
	for _, tagged in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
		table.insert(excluded, tagged)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(excluded, player.Character)
		end
	end
	params.FilterDescendantsInstances = excluded
	local hit = workspace:Raycast(position, Vector3.new(0, -12, 0), params)
	local y = if hit then hit.Position.Y + 0.08 else position.Y - 1.6
	local diameter = CaptureThePumpkin.CAPTURE_RADIUS * 2
	local part = Instance.new("Part")
	part.Name = "HearthRing" .. mark.owner
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Transparency = 1
	part.Size = Vector3.new(diameter, 0.2, diameter)
	part.CFrame = CFrame.new(position.X, y, position.Z)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Ring"
	surface.Face = Enum.NormalId.Top
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = RING_PX_PER_STUD
	surface.LightInfluence = 0
	surface.Brightness = 1.3
	surface.AlwaysOnTop = false
	surface.Parent = part
	local _, lockSet = TeamMark.ring(surface, mark.owner, diameter * RING_PX_PER_STUD)
	part.Parent = marksFolder()
	mark.ring = { part = part, lockSet = lockSet, team = mark.owner }
end

local function stepMark(mark: Mark, now: number, flashAllowed: boolean)
	local body = mark.body
	local myTeam = CaptureClient.myTeam()
	local relation = relationOf(mark.owner)
	if mark.badgeKey ~= relation .. mark.owner then
		buildBadge(mark)
	end
	ensureRing(mark)

	local status = body:GetAttribute("capStatus")
	local state = CaptureHudView.stateOf(status)
	local holder = body:GetAttribute("holder")
	local mine = Players.LocalPlayer and holder == Players.LocalPlayer.UserId
	-- The marker hides on the local carrier's own pumpkin (it is in their hands).
	if mark.gui.Enabled == mine then
		mark.gui.Enabled = not mine
	end

	local owner = if relation == "ally"
		then "YOURS"
		else CaptureTeamView.ownerText(myTeam, mark.owner)
	local text = owner .. " · " .. STATE_WORD[state]
	if text ~= mark.chipText then
		mark.chipText = text
		mark.chip.Text = text
	end

	-- The Candle: away-runs only (carried or loose), from the pumpkin's own `candleEnd`.
	local endsAt = body:GetAttribute("candleEnd")
	local candle = if (state == "carried" or state == "loose") and type(endsAt) == "number"
		then CaptureHudView.candle(endsAt, CaptureClient.clock())
		else nil
	local row = mark.candle.holder.Parent :: GuiObject
	if candle then
		if not mark.candleOn then
			mark.candleOn = true
			row.Visible = true
		end
		mark.candle.setWax(candle.fraction)
		mark.candle.setNumber(candle.number)
		-- Guttering: the flame steps between two looks at FLICKER_HZ; steady under Reduced Flash.
		local phase = if candle.guttering and flashAllowed
			then math.floor(now * FLICKER_HZ * 2) % 2
			else 0
		local key = (if candle.guttering then 1 else 0) * 2 + phase
		if key ~= mark.flame then
			mark.flame = key
			mark.candle.setGutter(candle.guttering, phase == 1 or not flashAllowed)
		end
	elseif mark.candleOn then
		mark.candleOn = false
		mark.flame = -1
		row.Visible = false
		mark.candle.setNumber(nil)
	end

	-- The Jostle crack: one Jostle on the carrier, from the snapshot; healed when it expires.
	local row2 = CaptureClient.pumpkin(mark.owner)
	local cracked = state == "carried" and row2 ~= nil and (row2.jostles or 0) >= 1
	if mark.crack.Enabled ~= cracked then
		mark.crack.Enabled = cracked
	end

	-- The Hearth lock: while the home rule blocks this team from scoring (its pumpkin is away).
	local ring = mark.ring
	if ring then
		local snapshot = CaptureClient.snapshot()
		local phase = if snapshot then snapshot.phase else nil
		local blocks = CaptureHudView.isAway(state) and phase ~= "OVERTIME" and phase ~= "ENDED"
		ring.lockSet(blocks)
	end
end

-- Body tags ---------------------------------------------------------------------------------------

local function untrackTag(model: Model)
	local tag = tags[model]
	if not tag then
		return
	end
	tags[model] = nil
	for _, c in tag.connections do
		c:Disconnect()
	end
	tag.gui:Destroy()
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart
end

local function buildTag(model: Model, team: number): Tag?
	local root = rootOf(model)
	if not root then
		return nil
	end
	local relation = relationOf(team)
	local gui = Instance.new("BillboardGui")
	gui.Name = "CaptureTeamTag"
	gui.Adornee = root
	gui.Size = UDim2.fromOffset(58, 58)
	gui.StudsOffsetWorldSpace = TAG_OFFSET
	-- Teammates read through walls; an enemy tag is only seen when the body itself is.
	gui.AlwaysOnTop = relation == "ally"
	gui.MaxDistance = if relation == "ally" then ALLY_DISTANCE else ENEMY_DISTANCE
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	local badge = TeamMark.badge({
		parent = gui,
		team = team,
		relation = relation,
		size = 34,
		pattern = true,
		name = "Badge",
	})
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.5, 0.5)
	badge.Parent = gui
	-- The carry chip: a pumpkin on a night disc at the badge's corner.
	local chip = Instance.new("Frame")
	chip.Name = "CarryChip"
	chip.BackgroundColor3 = Theme.surface.night
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position = UDim2.fromScale(0.86, 0.14)
	chip.Size = UDim2.fromOffset(22, 22)
	chip.Visible = false
	chip.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = chip
	local pumpkin = Icons.new("pumpkin", 16, chip, Theme.accent.objective)
	pumpkin.AnchorPoint = Vector2.new(0.5, 0.5)
	pumpkin.Position = UDim2.fromScale(0.5, 0.5)
	gui.Parent = root
	local connections: { RBXScriptConnection } = {}
	return {
		model = model,
		team = team,
		gui = gui,
		chip = chip,
		carrying = false,
		relationKey = relation .. team,
		connections = connections,
	}
end

local function trackTag(model: Model)
	local local_ = Players.LocalPlayer
	if local_ and model == local_.Character then
		return
	end
	local team = CaptureTeamView.teamOf(model:GetAttribute("team"))
	local existing = tags[model]
	if existing and existing.team == team then
		return
	end
	untrackTag(model)
	if team == 0 or not CaptureClient.isCapture() then
		return
	end
	local tag = buildTag(model, team)
	if not tag then
		-- The body has no root yet (streaming): try again when a child arrives.
		local waiting
		waiting = model.ChildAdded:Connect(function()
			if rootOf(model) then
				waiting:Disconnect()
				trackTag(model)
			end
		end)
		return
	end
	tags[model] = tag
	table.insert(
		tag.connections,
		model.Destroying:Connect(function()
			untrackTag(model)
		end)
	)
end

local function watchBody(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local model = instance
	trackTag(model)
	model:GetAttributeChangedSignal("team"):Connect(function()
		trackTag(model)
	end)
end

local stale: { Model } = {}

local carriers: { [number]: boolean } = {} -- reused every frame: nothing is allocated

local function stepTags()
	-- Which actors hold a pumpkin right now (at most the two team pumpkins).
	table.clear(carriers)
	for body in marks do
		local holder = body:GetAttribute("holder")
		if type(holder) == "number" and holder ~= 0 then
			carriers[holder] = true
		end
	end
	for model, tag in tags do
		local aid = model:GetAttribute("aid")
		local carrying = type(aid) == "number" and carriers[aid] == true
		if carrying ~= tag.carrying then
			tag.carrying = carrying
			tag.chip.Visible = carrying
		end
		-- A team change of the local player flips ally and enemy shapes.
		if tag.relationKey ~= relationOf(tag.team) .. tag.team then
			table.insert(stale, model)
		end
	end
	for _, model in stale do
		untrackTag(model)
		trackTag(model)
	end
	table.clear(stale)
end

-- Lifecycle ---------------------------------------------------------------------------------------

function CaptureMarkers.start()
	if started then
		return
	end
	started = true
	CaptureClient.start()
	local function consider(instance: Instance)
		trackMark(instance)
		if instance:IsA("BasePart") then
			instance:GetAttributeChangedSignal("owner"):Connect(function()
				trackMark(instance)
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal(Simulation.OBJECTIVE_TAG):Connect(consider)
	CollectionService:GetInstanceRemovedSignal(Simulation.OBJECTIVE_TAG):Connect(function(instance)
		if instance:IsA("BasePart") then
			untrackMark(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
		consider(instance)
	end
	CollectionService:GetInstanceAddedSignal(Simulation.ACTOR_TAG):Connect(watchBody)
	CollectionService:GetInstanceRemovedSignal(Simulation.ACTOR_TAG):Connect(function(instance)
		if instance:IsA("Model") then
			untrackTag(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(Simulation.ACTOR_TAG) do
		watchBody(instance)
	end
	-- The round's mode changes when the map mounts or unmounts the Capture stage.
	CaptureClient.onChanged(function()
		if CaptureClient.isCapture() then
			if not tagsScanned then
				tagsScanned = true
				for _, instance in CollectionService:GetTagged(Simulation.ACTOR_TAG) do
					if instance:IsA("Model") then
						trackTag(instance)
					end
				end
			end
		elseif tagsScanned then
			tagsScanned = false
			for model in tags do
				table.insert(stale, model)
			end
			for _, model in stale do
				untrackTag(model)
			end
			table.clear(stale)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local flashAllowed = PresentationSettings.allowsFlash()
		for _, mark in marks do
			stepMark(mark, now, flashAllowed)
		end
		stepTags()
	end)
end

-- For Studio verification: what is marked right now.
function CaptureMarkers.debugState(): { marks: number, tags: number, rings: number }
	local rings = 0
	for _, mark in marks do
		if mark.ring then
			rings += 1
		end
	end
	local tagCount = 0
	for _ in tags do
		tagCount += 1
	end
	local markCount = 0
	for _ in marks do
		markCount += 1
	end
	return { marks = markCount, tags = tagCount, rings = rings }
end

return CaptureMarkers
