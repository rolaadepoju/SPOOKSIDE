--!strict
-- Loading and travel cards (LD-01 profile readiness, LD-02 travel; NEXT_PLAYABLE_SLICE §6–§7): a
-- full-screen ink card with the carved-eyes mark and one line, driven by the server's staging
-- pushes ("teleporting", "returning") and used as the teleport GUI so the trip shows the same
-- card. Cross-server only: the Router, Ranked and Custom matches. Public Casual never travels; its
-- same-server card is Screens/GateTransition.

local TeleportService = game:GetService("TeleportService")

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)

local C = Theme.color

local TravelCard = {}

-- A dedicated Match server's postmatch choices leave that server (never shown for Casual).
TravelCard.LINES = table.freeze({
	PLAY_NEXT = "Finding your next match…",
	RETURN_SOCIAL = "Back to Spookside…",
})

local current: ScreenGui? = nil

local function build(line: string): ScreenGui
	local gui = Kit.screen("SpooksideTravel", 100)
	gui.ScreenInsets = Enum.ScreenInsets.None -- the backdrop covers the whole display
	local root = Kit.root(gui)
	local back = Instance.new("Frame")
	back.Name = "Backdrop"
	back.BackgroundColor3 = C.ink950
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = root
	-- The carved-eyes mark (reserved motif for loading, §5): two warm slits.
	for index, x in { -46, 46 } do
		local eye = Instance.new("Frame")
		eye.Name = "Eye" .. index
		eye.BackgroundColor3 = C.candle400
		eye.BorderSizePixel = 0
		eye.AnchorPoint = Vector2.new(0.5, 0.5)
		eye.Size = UDim2.fromOffset(54, 18)
		eye.Position = UDim2.new(0.5, x, 0.42, 0)
		eye.Rotation = if x < 0 then 8 else -8
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = eye
		eye.Parent = back
	end
	Kit.text({
		parent = back,
		text = line,
		name = "Line",
		size = Theme.size.headingM,
		font = Theme.font.display,
		color = C.bone100,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromOffset(1200, 60),
		position = UDim2.fromScale(0.5, 0.56),
		anchor = Vector2.new(0.5, 0.5),
	})
	return gui
end

function TravelCard.show(line: string)
	local existing = current
	if existing and existing.Parent then
		local label = existing:FindFirstChild("Line", true)
		if label and label:IsA("TextLabel") then
			label.Text = line
		end
		return
	end
	local gui = build(line)
	current = gui
	pcall(function()
		TeleportService:SetTeleportGui(gui:Clone())
	end)
end

function TravelCard.hide()
	local gui = current
	current = nil
	if gui then
		gui:Destroy()
	end
end

-- Follows the staging pushes on this place: travel stages show the card, others hide it.
function TravelCard.listen()
	Session.on("staging", function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if data.stage == "teleporting" then
			TravelCard.show("Heading to the match…")
		elseif data.stage == "returning" then
			TravelCard.show("Back to Spookside…")
		elseif data.stage == "idle" then
			TravelCard.hide()
		end
	end)
end

return TravelCard
