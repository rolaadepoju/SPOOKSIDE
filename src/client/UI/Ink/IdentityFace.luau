--!strict
-- The words and treatments that go ON the shop's physical identity merchandise: what
-- Presentation/Shop/IdentityDisplay asks for when it puts a SurfaceGui on a kit mesh (a hanging
-- tag, a ticket placard, a wax seal). The recipe is Catalog/IdentityStyles through UI/Ink/Identity;
-- the layout of a face (which words, which mark, which canvas) is UX/IdentityDisplayView.Face.
--
--   title       the title's text in its ink on the tag (a whisper title is a margin note)
--   nameplate   the viewer's own name beside the recipe's mark, in the recipe's ink
--   banner      the recipe's patterned field with a mock profile card: a silhouette, the viewer's
--               name and YOUR PROFILE, so the buyer sees what the frame frames
--   badge       the mark (and short label) pressed into the wax: a dark offset copy under the
--               lit one reads as embossed
--   card        a small place card: the kicker, the piece's name and an OWNED stamp when owned
--
-- Everything is built once with a handful of instances; there is no per-frame work. The mesh under
-- the face supplies the paper, so nothing here paints a plate behind the words (the banner is the
-- one field).

local Theme = require(script.Parent.Parent.Theme)
local Identity = require(script.Parent.Identity)
local Pieces = require(script.Parent.Pieces)
local Type = require(script.Parent.Type)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local IdentityDisplayView = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("IdentityDisplayView")
)

local TextService = game:GetService("TextService")

local IdentityFace = {}

export type Face = IdentityDisplayView.Face

-- Every word on a face is ONE line. TextScaled wraps a long name onto two lines whenever that fits
-- a larger size (and its 50% floor forces it to), which breaks a small tag; so each label is
-- measured once at its cap and shrunk to its box's width instead. The box is in canvas pixels
-- (the canvas is canvasW x canvasH before the display's UIScale), so the fit is exact at any
-- screen size. Measuring yields, so it runs beside the paint; until it lands the label keeps the
-- TextScaled fit Type.label gave it.
local function oneLine(o: Type.Options, canvasW: number): TextLabel
	local label = Type.label(o)
	local box = o.box or UDim2.fromScale(1, 1)
	local width = box.X.Scale * canvasW + box.X.Offset
	local cap = label.TextSize
	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Text = label.Text
		params.Font = label.FontFace
		params.Size = cap
		params.Width = math.huge
		local ok, bounds = pcall(function()
			return TextService:GetTextBoundsAsync(params)
		end)
		if not ok or not label.Parent or bounds.X <= 0 then
			return
		end
		label.TextScaled = false
		local constraint = label:FindFirstChildOfClass("UITextSizeConstraint")
		if constraint then
			constraint:Destroy()
		end
		label.TextWrapped = false
		label.TextTruncate = Enum.TextTruncate.None
		label.TextSize = math.max(1, math.floor(cap * math.min(1, width * 0.97 / bounds.X)))
	end)
	return label
end

local function root(gui: GuiObject): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Face"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = gui
	return frame
end

local function title(frame: Frame, face: Face)
	local role = if face.italic == true then Theme.type.note else Theme.type.score
	oneLine({
		parent = frame,
		text = face.text,
		role = role,
		size = math.floor(face.canvasH * 0.4),
		color = Identity.colour(face.ink or "ink"),
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(0.86, 0.5),
		position = UDim2.fromScale(0.07, 0.34),
		scaled = true,
		name = "Title",
	}, face.canvasW)
end

local function nameplate(frame: Frame, face: Face)
	local ink = Identity.colour(face.ink or "ink")
	local hasMark = face.mark ~= nil
	if face.mark then
		local px = math.floor(face.canvasH * 0.34)
		local mark = Identity.mark(frame, face.mark, px, ink)
		mark.AnchorPoint = Vector2.new(0, 0.5)
		mark.Position = UDim2.fromScale(0.07, 0.6)
	end
	oneLine({
		parent = frame,
		text = face.text,
		role = Theme.type.score,
		size = math.floor(face.canvasH * 0.36),
		color = ink,
		align = Enum.TextXAlignment.Center,
		box = UDim2.fromScale(if hasMark then 0.64 else 0.84, 0.46),
		position = UDim2.fromScale(if hasMark then 0.27 else 0.08, 0.36),
		scaled = true,
		name = "Name",
	}, face.canvasW)
end

local function banner(frame: Frame, face: Face)
	local result = Identity.banner(frame, { style = face.styleKey }, {
		surface = "paper",
		size = UDim2.fromScale(1, 1),
		name = "Banner",
	})
	local ink = Identity.textOn(result.base)
	local content = result.content
	-- The mock profile card: a monster silhouette (head and two ears) beside the name.
	local side = math.floor(face.canvasH * 0.46)
	local figure = Instance.new("Frame")
	figure.Name = "Silhouette"
	figure.BackgroundTransparency = 1
	figure.AnchorPoint = Vector2.new(0, 0.5)
	figure.Position = UDim2.fromScale(0.06, 0.52)
	figure.Size = UDim2.fromOffset(side, side)
	figure.Parent = content
	local function blob(name: string, size: UDim2, position: UDim2, rotation: number)
		local f = Instance.new("Frame")
		f.Name = name
		f.BorderSizePixel = 0
		f.BackgroundColor3 = ink
		f.BackgroundTransparency = 0.12
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = size
		f.Position = position
		f.Rotation = rotation
		f.Parent = figure
		return f
	end
	local head = blob("Head", UDim2.fromScale(0.74, 0.7), UDim2.fromScale(0.5, 0.62), 0)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = head
	blob("EarL", UDim2.fromScale(0.22, 0.3), UDim2.fromScale(0.2, 0.2), -18)
	blob("EarR", UDim2.fromScale(0.22, 0.3), UDim2.fromScale(0.8, 0.2), 18)
	local textX = 0.06 + side / face.canvasW + 0.05
	oneLine({
		parent = content,
		text = face.text,
		role = Theme.type.score,
		size = math.floor(face.canvasH * 0.26),
		color = ink,
		align = Enum.TextXAlignment.Left,
		box = UDim2.fromScale(0.9 - textX, 0.3),
		position = UDim2.fromScale(textX, 0.3),
		scaled = true,
		name = "Name",
	}, face.canvasW)
	oneLine({
		parent = content,
		text = face.sub or "",
		role = Theme.type.kicker,
		size = math.floor(face.canvasH * 0.12),
		color = ink,
		align = Enum.TextXAlignment.Left,
		box = UDim2.fromScale(0.9 - textX, 0.14),
		position = UDim2.fromScale(textX, 0.6),
		scaled = true,
		name = "Line",
	}, face.canvasW)
end

local function badge(frame: Frame, face: Face)
	local ink = Identity.colour(face.ink or "paper")
	local hasLabel = face.text ~= ""
	local px = math.floor(math.min(face.canvasW, face.canvasH) * (if hasLabel then 0.4 else 0.5))
	local y = if hasLabel then 0.4 else 0.5
	-- Pressed into the wax: a dark copy a hair down and right, then the lit mark over it.
	local function place(tint: Color3, shift: number, name: string)
		local mark = Identity.mark(frame, face.mark or "star", px, tint)
		mark.Name = name
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.new(0.5, shift, y, shift)
		return mark
	end
	place(Theme.surface.scrim, 3, "Press")
	place(ink, 0, "Mark")
	if hasLabel then
		oneLine({
			parent = frame,
			text = face.text,
			role = Theme.type.stamp,
			size = math.floor(face.canvasH * 0.2),
			color = ink,
			align = Enum.TextXAlignment.Center,
			box = UDim2.fromScale(0.7, 0.2),
			position = UDim2.fromScale(0.15, 0.66),
			scaled = true,
			name = "Label",
		}, face.canvasW)
	end
end

local function card(frame: Frame, face: Face)
	local ink = Theme.text.onPaper
	oneLine({
		parent = frame,
		text = face.sub or "",
		role = Theme.type.kicker,
		size = math.floor(face.canvasH * 0.17),
		color = Theme.text.onPaperSecondary,
		align = Enum.TextXAlignment.Left,
		box = UDim2.fromScale(0.58, 0.2),
		position = UDim2.fromScale(0.06, 0.14),
		scaled = true,
		name = "Kicker",
	}, face.canvasW)
	oneLine({
		parent = frame,
		text = face.text,
		role = Theme.type.score,
		size = math.floor(face.canvasH * 0.3),
		color = ink,
		align = Enum.TextXAlignment.Left,
		box = UDim2.fromScale(0.6, 0.42),
		position = UDim2.fromScale(0.06, 0.38),
		scaled = true,
		name = "Name",
	}, face.canvasW)
	if face.stamp then
		Pieces.stamp({
			parent = frame,
			text = face.stamp,
			tone = "ink",
			size = math.max(10, math.floor(face.canvasH * 0.16)),
			tilt = -7,
			position = UDim2.fromScale(0.64, 0.5),
			anchor = Vector2.new(1, 0.5),
			name = "Owned",
		})
	end
end

-- Paints `face` into `gui`, a Frame of the face's canvasW x canvasH pixels (the display scales it).
function IdentityFace.paint(gui: GuiObject, face: Face)
	local frame = root(gui)
	if face.role == "title" then
		title(frame, face)
	elseif face.role == "nameplate" then
		nameplate(frame, face)
	elseif face.role == "banner" then
		banner(frame, face)
	elseif face.role == "badge" then
		badge(frame, face)
	else
		card(frame, face)
	end
end

return table.freeze(IdentityFace)
