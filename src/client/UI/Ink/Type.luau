--!strict
-- Text in Midnight Paper & Ink: every label takes a Theme type role (display serif only for the
-- big moments, Builder Sans for everything functional) and a colour role. `caps` roles are
-- written upper case here, so copy tables keep their natural case.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.Theme)
local Lettering =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UX"):WaitForChild("Lettering"))

local Type = {}

export type Options = {
	parent: Instance?,
	text: string,
	role: Theme.TypeRole?,
	size: number?, -- overrides the role's size (fit-to-box cases)
	color: Color3?,
	align: Enum.TextXAlignment?,
	alignY: Enum.TextYAlignment?,
	wrap: boolean?,
	box: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	name: string?,
	shadow: boolean?, -- HUD text over the world: the (0, 2) ink shadow at 55%
	scaled: boolean?, -- shrink to fit the box (TextScaled with the role size as the cap)
	zIndex: number?,
}

function Type.caseFor(role: Theme.TypeRole, text: string): string
	return if role.caps then string.upper(text) else text
end

function Type.label(o: Options): TextLabel
	local role = o.role or Theme.type.body
	local label = Instance.new("TextLabel")
	label.Name = o.name or "Text"
	label.BackgroundTransparency = 1
	label.FontFace = role.font
	label.TextSize = o.size or role.size
	label.TextColor3 = o.color or Theme.text.onNight
	label.Text = Type.caseFor(role, o.text)
	label.TextXAlignment = o.align or Enum.TextXAlignment.Left
	label.TextYAlignment = o.alignY or Enum.TextYAlignment.Center
	label.TextWrapped = o.wrap == true
	label.RichText = false
	label.Size = o.box or UDim2.new(1, 0, 0, math.ceil((o.size or role.size) * 1.25))
	if o.wrap then
		-- A wrapped label grows to its lines (never shrinks below its box), so a sentence is
		-- never cut to its first line.
		label.AutomaticSize = Enum.AutomaticSize.Y
	end
	label.Position = o.position or UDim2.new()
	label.AnchorPoint = o.anchor or Vector2.zero
	label.LayoutOrder = o.order or 0
	if o.zIndex then
		label.ZIndex = o.zIndex
	end
	if o.scaled then
		label.TextScaled = true
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = o.size or role.size
		cap.MinTextSize = math.max(10, math.floor((o.size or role.size) * 0.5))
		cap.Parent = label
	end
	if o.shadow then
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.surface.scrim
		stroke.Transparency = Theme.alpha.textShadow
		stroke.Thickness = 1.5
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		stroke.Parent = label
	end
	if o.parent then
		label.Parent = o.parent
	end
	return label
end

-- A hero word in SPOOKSIDE display lettering (Shared/UX/Lettering): the uploaded image fitted to
-- the box and tinted with `color`, or, while that image is pending, the same label in the TEMP
-- display font. `o.text` stays the word the image says. The box should be no larger than the
-- word needs: the image fits inside it (ScaleType Fit), centred.
function Type.lettering(name: string, o: Options): GuiObject
	local image = Lettering.image(name)
	if not image then
		return Type.label(o)
	end
	local art = Instance.new("ImageLabel")
	art.Name = o.name or "Lettering"
	art.BackgroundTransparency = 1
	art.Image = image
	art.ImageColor3 = o.color or Theme.text.onNight
	art.ScaleType = Enum.ScaleType.Fit
	art.Size = o.box or UDim2.new(1, 0, 0, math.ceil((o.size or Theme.type.display.size) * 1.25))
	art.Position = o.position or UDim2.new()
	art.AnchorPoint = o.anchor or Vector2.zero
	art.LayoutOrder = o.order or 0
	if o.zIndex then
		art.ZIndex = o.zIndex
	end
	if o.parent then
		art.Parent = o.parent
	end
	return art
end

-- Sets text in the label's role case.
function Type.set(label: TextLabel, role: Theme.TypeRole, text: string)
	label.Text = Type.caseFor(role, text)
end

return table.freeze(Type)
