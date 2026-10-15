--!strict
-- Loading and travel cards (LD-01 profile readiness, LD-02 travel; NEXT_PLAYABLE_SLICE §6–§7): a
-- full-screen ink card with the carved-eyes mark and one line, driven by the server's staging
-- pushes ("teleporting", "returning") and used as the teleport GUI so the trip shows the same
-- card. Cross-server only: the Router, Ranked and Custom matches. Public Casual never travels; its
-- same-server card is Screens/GateTransition.
--
-- Motion (UI overhaul 2026-10-15): the ink washes in and the carved-eyes mark is pressed onto it
-- like a stamp (MotionPolicy.PANELS.travel); leaving, the mark lifts and the ink washes away.
-- Reduced Motion: the card snaps in and out (the ink still fades: a fade is a state change).

local TeleportService = game:GetService("TeleportService")

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local Session = require(script.Parent.Parent.Session)
local Motion = require(script.Parent.Parent:WaitForChild("Ink"):WaitForChild("Motion"))
local AudioPlayer = require(
	script.Parent.Parent.Parent
		:WaitForChild("Presentation")
		:WaitForChild("Audio")
		:WaitForChild("AudioPlayer")
)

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
	-- The mark (eyes and line) rides in its own frame so it can be stamped and lifted as one.
	local mark = Instance.new("Frame")
	mark.Name = "Mark"
	mark.BackgroundTransparency = 1
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromScale(1, 1)
	mark.Parent = back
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
		eye.Parent = mark
	end
	Kit.text({
		parent = mark,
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

local function parts(gui: ScreenGui): (Frame?, Frame?)
	local back = gui:FindFirstChild("Backdrop", true)
	local mark = back and back:FindFirstChild("Mark")
	return if back and back:IsA("Frame") then back else nil,
		if mark and mark:IsA("Frame") then mark else nil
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
	-- The teleport GUI is cloned while the card is fully inked (before the wash-in starts).
	pcall(function()
		TeleportService:SetTeleportGui(gui:Clone())
	end)
	local back, mark = parts(gui)
	if back then
		back.BackgroundTransparency = 1
		Motion.fade(back, { BackgroundTransparency = 0 }, Theme.motion.reveal)
	end
	if mark then
		Motion.panelIn(mark, "travel")
	end
end

function TravelCard.hide()
	local gui = current
	current = nil
	if gui then
		local back, mark = parts(gui)
		Motion.dismiss(gui, mark, "travel", back)
	end
end

-- Follows the staging pushes on this place: travel stages show the card, others hide it.
function TravelCard.listen()
	Session.on("staging", function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if data.stage == "matchFound" then
			AudioPlayer.play("UI_MatchFound") -- a Ranked match was reserved; the trip follows
		elseif data.stage == "teleporting" then
			TravelCard.show("Heading to the match…")
		elseif data.stage == "returning" then
			TravelCard.show("Back to Spookside…")
		elseif data.stage == "idle" then
			TravelCard.hide()
		end
	end)
end

return TravelCard
