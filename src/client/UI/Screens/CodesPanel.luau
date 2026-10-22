--!strict
-- Codes: redeem a promo code (opened from the Rewards book's Codes door). A small night sheet in
-- the Feedback form's shape: one paper slip to type on, REDEEM, and the server's answer stamped
-- under it (UX/PromoCodeView: Redeemed with the reward it granted, Already redeemed, Invalid code,
-- Expired, Not active yet, Try again). The client sends only the typed text (`reward.promo`);
-- which codes exist, what they pay and when they run are the server's (Platform/PromoCampaigns),
-- so nothing here can list or hint at a code. Enter in the slip redeems; B / Close leaves.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.Theme)
local Kit = require(script.Parent.Parent.Kit)
local ChatShade = require(script.Parent.Parent.ChatShade)
local Session = require(script.Parent.Parent.Session)
local PromoCodeView = require(ReplicatedStorage.Shared.UX.PromoCodeView)
local Ink = script.Parent.Parent:WaitForChild("Ink")
local Shapes = require(Ink.Shapes)
local Controls = require(Ink.Controls)
local Pieces = require(Ink.Pieces)
local Type = require(Ink.Type)
local Motion = require(Ink.Motion)

local CodesPanel = {}

local open: ScreenGui? = nil
local openSheet: GuiObject? = nil
-- The docked chat window sits over the left of this centred sheet on smaller PC windows and takes
-- its clicks (as it did in Settings, live check 2026-10-22), so the sheet holds UI/ChatShade.
local releaseChat: (() -> ())? = nil

function CodesPanel.close()
	local gui = open
	open = nil
	Kit.closeModal("codes")
	local release = releaseChat
	releaseChat = nil
	if release then
		release()
	end
	local sheet = openSheet
	openSheet = nil
	if gui then
		if sheet then
			Motion.panelOut(sheet, "feedback", function()
				gui:Destroy()
			end)
		else
			gui:Destroy()
		end
	end
end

function CodesPanel.isOpen(): boolean
	return open ~= nil
end

-- `onRedeemed` runs after a successful redemption (the caller refreshes its wallet view).
function CodesPanel.open(onRedeemed: (() -> ())?)
	CodesPanel.close()
	local gui = Kit.screen("SpooksideCodes", Theme.layer.feedback)
	open = gui
	local root = Kit.root(gui)
	Kit.backdrop(root, Theme.alpha.scrimMenu)
	local canvas = Kit.canvas(root)
	local sheet = Shapes.new({
		kind = "sheet",
		material = "night",
		parent = root,
		size = UDim2.fromOffset(math.min(620, canvas.w - 32), math.min(420, canvas.h - 32)),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		name = "Codes",
		plate = "night",
		padding = 28,
	})
	sheet.setFill(Theme.surface.night, Theme.alpha.nightSheet)
	openSheet = sheet.holder
	Kit.openModal("codes", CodesPanel.close, sheet.holder)
	releaseChat = ChatShade.hold()
	task.spawn(pcall, Session.request, "ux.report", { event = "promo_open", value = "codes" })

	Type.label({
		parent = sheet.content,
		text = "Rewards",
		role = Theme.type.kicker,
		color = Theme.text.onNightSecondary,
		box = UDim2.new(1, 0, 0, 18),
	})
	Type.label({
		parent = sheet.content,
		text = PromoCodeView.TITLE,
		role = Theme.type.screen,
		color = Theme.text.onNight,
		box = UDim2.new(1, 0, 0, 36),
		position = UDim2.fromOffset(0, 18),
	})

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, 70)
	body.Size = UDim2.new(1, 0, 1, -70 - 76)
	body.Parent = sheet.content
	Pieces.list(body, 12, false).VerticalAlignment = Enum.VerticalAlignment.Top

	local slip = Shapes.new({
		kind = "slip",
		material = "paperRaised",
		parent = body,
		size = UDim2.new(1, -8, 0, 64),
		name = "Slip",
		plate = "s",
		order = 1,
	})
	local box = Instance.new("TextBox")
	box.Name = "Code"
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Size = UDim2.fromScale(1, 1)
	box.ClearTextOnFocus = false
	box.MultiLine = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.FontFace = Theme.font.uiBold
	box.TextSize = Theme.type.section.size
	box.TextColor3 = Theme.text.onPaper
	box.PlaceholderColor3 = Theme.text.onPaperMuted
	box.PlaceholderText = PromoCodeView.PLACEHOLDER
	box.Text = ""
	box.ZIndex = 4
	box.Parent = slip.content
	Kit.padding(box, 12)

	local stamp = Type.label({
		parent = body,
		text = "",
		role = Theme.type.section,
		color = Theme.text.onNight,
		box = UDim2.new(1, -8, 0, 26),
		order = 2,
		name = "Stamp",
	})
	local reward = Type.label({
		parent = body,
		text = "",
		role = Theme.type.title,
		color = Theme.accent.coin,
		box = UDim2.new(1, -8, 0, 0),
		order = 3,
		name = "Reward",
	})
	reward.AutomaticSize = Enum.AutomaticSize.Y
	reward.Visible = false
	local line = Type.label({
		parent = body,
		text = "",
		role = Theme.type.body,
		color = Theme.text.onNightSecondary,
		wrap = true,
		box = UDim2.new(1, -8, 0, 0),
		order = 4,
		name = "Line",
	})

	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, 60)
	actions.AnchorPoint = Vector2.new(0, 1)
	actions.Position = UDim2.fromScale(0, 1)
	actions.Parent = sheet.content
	Pieces.list(actions, 16, true, Enum.HorizontalAlignment.Right)
	local close = Controls.button({
		parent = actions,
		text = "Close",
		style = "paper",
		size = UDim2.fromOffset(160, 56),
		order = 1,
		onClick = CodesPanel.close,
	})

	local busy = false
	local redeem: Controls.Button? = nil
	local function refresh()
		if redeem then
			redeem.setEnabled(not busy and PromoCodeView.clean(box.Text) ~= nil)
		end
	end
	local function send()
		local text = PromoCodeView.clean(box.Text)
		if busy or not text then
			return
		end
		busy = true
		stamp.Text = ""
		reward.Text = ""
		reward.Visible = false
		line.Text = "Checking…"
		refresh()
		local result = Session.request("reward.promo", { code = text })
		if open ~= gui then
			return -- closed while checking
		end
		busy = false
		local answer = PromoCodeView.answer(result)
		stamp.Text = Type.caseFor(Theme.type.section, answer.stamp)
		stamp.TextColor3 = if answer.good then Theme.state.success else Theme.state.danger
		reward.Text = answer.reward or ""
		reward.Visible = answer.reward ~= nil -- no empty gap under a refusal
		line.Text = answer.line
		if answer.good then
			box.Text = ""
			if onRedeemed then
				onRedeemed()
			end
		end
		refresh()
	end
	redeem = Controls.button({
		parent = actions,
		text = PromoCodeView.BUTTON,
		style = "candle",
		size = UDim2.fromOffset(200, 56),
		order = 2,
		name = "Redeem",
		onClick = send,
	})
	local redeemButton = (redeem :: Controls.Button).button
	close.button.NextSelectionRight = redeemButton
	redeemButton.NextSelectionLeft = close.button
	box.NextSelectionDown = redeemButton
	redeemButton.NextSelectionUp = box

	box:GetPropertyChangedSignal("Text"):Connect(function()
		if #box.Text > PromoCodeView.MAX_LENGTH then
			box.Text = string.sub(box.Text, 1, PromoCodeView.MAX_LENGTH)
			return
		end
		refresh()
	end)
	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			send()
		end
	end)
	refresh()
	Motion.panelIn(sheet.holder, "feedback")
	Kit.focus(box)
end

return CodesPanel
