--!strict
-- Scenery detail by graphics quality (low-end phones): map dressing carries a tier (tag
-- `DressingHIGH` / `DressingMEDIUM` / `DressingLOW`, Maps/LastTrainBuilder). At LOW only LOW
-- dressing stays; at MEDIUM, HIGH dressing is hidden. Dressing is never collision, an objective,
-- a stand, a lamp, a landmark or a team mark (Shared/Maps/LastTrain/Dressing), so readability never
-- depends on it. Hidden pieces are reparented locally into a folder outside the world and come
-- back when the quality rises. Event-driven: the saved quality's change signal and tag signals.

local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local DressingQualityController = {}

export type Tier = "LOW" | "MEDIUM" | "HIGH"

local RANK: { [string]: number } = { LOW = 1, MEDIUM = 2, HIGH = 3 }
local TAGS = { "DressingMEDIUM", "DressingHIGH" }

local hidden: { [Instance]: Instance } = {} -- piece -> its original parent
local holder: Folder? = nil
local current: Tier = "HIGH"

-- The detail tier for a saved quality setting (Enum.SavedQualitySetting name). Automatic: MEDIUM on
-- a touch-only device (phones and tablets), HIGH elsewhere. Pure, for specs.
function DressingQualityController.tierFor(savedQuality: string, touchOnly: boolean): Tier
	local level = tonumber(string.match(savedQuality, "QualityLevel(%d+)"))
	if level == nil then
		return if touchOnly then "MEDIUM" else "HIGH"
	end
	if level <= 3 then
		return "LOW"
	elseif level <= 6 then
		return "MEDIUM"
	end
	return "HIGH"
end

local function tierOf(piece: Instance): Tier
	for _, tag in TAGS do
		if piece:HasTag(tag) then
			return (string.sub(tag, 9) :: any) :: Tier
		end
	end
	return "LOW"
end

local function folder(): Folder
	local existing = holder
	if existing then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "HiddenDressing"
	created.Parent = game:GetService("ReplicatedStorage")
	holder = created
	return created
end

local function apply(piece: Instance)
	local show = RANK[tierOf(piece)] <= RANK[current]
	local original = hidden[piece]
	if show and original then
		hidden[piece] = nil
		piece.Parent = original
	elseif not show and not original and piece.Parent then
		hidden[piece] = piece.Parent :: Instance
		piece.Parent = folder()
	end
end

local function applyAll()
	for _, tag in TAGS do
		for _, piece in CollectionService:GetTagged(tag) do
			apply(piece)
		end
	end
	for piece in table.clone(hidden) do
		apply(piece)
	end
end

local function touchOnly(): boolean
	return UserInputService.TouchEnabled
		and not UserInputService.KeyboardEnabled
		and not UserInputService.GamepadEnabled
end

local function refresh()
	local ok, saved = pcall(function(): string
		return UserSettings().GameSettings.SavedQualityLevel.Name
	end)
	local tier: Tier =
		DressingQualityController.tierFor(if ok then saved else "Automatic", touchOnly())
	if tier ~= current then
		current = tier :: Tier
		applyAll()
	end
end

function DressingQualityController.init() end

function DressingQualityController.start()
	for _, tag in TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(apply)
	end
	pcall(function()
		UserSettings().GameSettings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refresh)
	end)
	refresh()
	applyAll()
end

return DressingQualityController
