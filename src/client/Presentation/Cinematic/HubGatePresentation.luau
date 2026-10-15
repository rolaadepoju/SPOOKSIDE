--!strict
-- The Hub Gate on the client (docs/art/hub/hub-gate.md, "States"): the physical Gate in the plaza
-- answers THIS player's Gate Ticket. UI/Screens/HubScreen hands every ticket it prints to
-- HubGatePresentation.show (the same TicketState, word and status), and every accepted press to
-- HubGatePresentation.pressed; Shared/UX/HubGateView turns the state into a mood (how far the
-- leaves stand open, how bright the candles and the inner light, the bell). The ticket and the gate
-- therefore never disagree: the board on the gate prints the ticket's own words.
--
-- The hero (Maps/HubPlaza's HUB_Gate, tag HubGate) has hinged leaves, a cog on the tower that
-- winds with them, a bell and a hanging board: each turns about the attachment the server added
-- from Shared/Maps/Hub/HubGateRig. Without the hero (the TEMP stand-in) only the Gate's light and
-- the PLAY prompt's word follow the mood.
--
-- Presentation only: each player sees their own gate; nothing is replicated or trusted. Same server:
-- no portal, flash or teleport effect, ever. Reduced Motion snaps the leaves and keeps the bell and
-- the board still; Reduced Flash skips the candle flare. No per-frame work: tweens only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HubGateView = require(Shared:WaitForChild("UX"):WaitForChild("HubGateView"))
local Presentation = script.Parent.Parent
local PresentationSettings = require(Presentation:WaitForChild("PresentationSettings"))
local Theme = require(Presentation.Parent:WaitForChild("UI"):WaitForChild("Theme"))

local HubGatePresentation = {}

local GATE_TAG = "HubGate" -- Maps/HubPlaza.GATE_TAG
local PLAZA = "HubPlaza" -- Maps/HubPlaza.NAME
local CANDLE = Color3.fromRGB(255, 196, 120)
local FLARE = Color3.fromRGB(255, 232, 186)
local FLAME_DIM = Color3.fromRGB(120, 78, 46)
local BOARD_INK = Theme.palette.bone
local BOARD_DIM = Theme.palette.nightLine
local LIGHT_SECONDS = 0.8

export type Ticket = { word: string, status: string, kicker: string?, enabled: boolean }

type Turn = {
	pivot: CFrame,
	axis: Vector3, -- in the pivot's space
	sign: number,
	parts: { { part: BasePart, offset: CFrame } },
}

type Rig = {
	model: Model?, -- nil: the TEMP stand-in (light and prompt only)
	leaves: { Turn },
	cog: Turn?,
	bell: Turn?,
	board: Turn?,
	candles: BasePart?,
	light: PointLight?,
	prompt: ProximityPrompt?,
	word: TextLabel?,
	status: TextLabel?,
	kicker: TextLabel?,
	leafValue: NumberValue,
	bellValue: NumberValue,
	tweens: { [string]: Tween },
}

local rig: Rig? = nil
local mood: HubGateView.Mood? = nil
local latestState: string? = nil
local latestTicket: Ticket? = nil
local started = false

local function reduced(): boolean
	return PresentationSettings.get().ReducedMotion == true
end

-- Rigging ------------------------------------------------------------------------------------------

-- `partNames` turning about `attachmentName` (anywhere in the model), about `axis` in the model's
-- rotation. Every part keeps its offset from the pivot, so the turn is exact at any angle.
local function turnOf(
	model: Model,
	partNames: { string },
	attachmentName: string,
	axis: Vector3
): Turn?
	local hinge = model:FindFirstChild(attachmentName, true)
	if not (hinge and hinge:IsA("Attachment")) then
		return nil
	end
	local pivot = CFrame.new(hinge.WorldPosition) * model:GetPivot().Rotation
	local parts = {}
	for _, name in partNames do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(parts, { part = part, offset = pivot:ToObjectSpace(part.CFrame) })
		end
	end
	if #parts == 0 then
		return nil
	end
	return { pivot = pivot, axis = axis, sign = 1, parts = parts }
end

-- A leaf opens away from the plaza (model +Z): its sign comes from which side of its hinge it hangs.
local function leafOf(model: Model, leafName: string, hingeName: string): Turn?
	local turn = turnOf(model, { leafName }, hingeName, Vector3.yAxis)
	if not turn then
		return nil
	end
	local centre = turn.pivot:PointToObjectSpace(turn.parts[1].part.Position)
	-- Turning about +Y by +a moves +X toward -Z, so a leaf on the +X side turns negative to go +Z.
	turn.sign = if centre.X > 0 then -1 else 1
	return turn
end

local function setTurn(turn: Turn?, degrees: number)
	if not turn then
		return
	end
	local rotate = turn.pivot * CFrame.fromAxisAngle(turn.axis, math.rad(degrees * turn.sign))
	for _, entry in turn.parts do
		entry.part.CFrame = rotate * entry.offset
	end
end

local function label(
	parent: Instance,
	name: string,
	font: Font,
	size: number,
	y: number,
	h: number
): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.FontFace = font
	text.TextSize = size
	text.TextColor3 = BOARD_INK
	text.TextScaled = true
	text.Size = UDim2.fromScale(0.9, h)
	text.Position = UDim2.fromScale(0.05, y)
	text.Text = ""
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = text
	text.Parent = parent
	return text
end

-- The live board: a SurfaceGui on the hero's BoardFace, in this player's PlayerGui (their words).
local function buildBoard(r: Rig, face: BasePart)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("SurfaceGui")
	gui.Name = "HubGateBoard"
	gui.Adornee = face
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0.35
	gui.ResetOnSpawn = false
	r.kicker = label(gui, "Kicker", Theme.font.uiHeavy, 18, 0.08, 0.16)
	r.word = label(gui, "Word", Theme.font.display, 64, 0.26, 0.42)
	r.status = label(gui, "Status", Theme.font.uiSemi, 20, 0.72, 0.18)
	gui.Parent = playerGui
end

local function rigFrom(model: Model?, plaza: Instance): Rig
	local leafValue = Instance.new("NumberValue")
	local bellValue = Instance.new("NumberValue")
	local r: Rig = {
		model = model,
		leaves = {},
		leafValue = leafValue,
		bellValue = bellValue,
		tweens = {},
	}
	local promptHolder = plaza:FindFirstChild("GatePrompt")
	local prompt = promptHolder and promptHolder:FindFirstChildOfClass("ProximityPrompt")
	r.prompt = prompt
	local light = plaza:FindFirstChild("GateLight", true)
	r.light = if light and light:IsA("PointLight") then light else nil
	if model then
		for _, pair in { { "LeafL", "HingeL" }, { "LeafR", "HingeR" } } do
			local leaf = leafOf(model, pair[1], pair[2])
			if leaf then
				table.insert(r.leaves, leaf)
			end
		end
		-- The cog faces the plaza (it turns about the front-back axis); bell and board swing
		-- toward and away from the plaza (about the model's X).
		r.cog = turnOf(model, { "Cog" }, "CogAxle", Vector3.zAxis)
		r.bell = turnOf(model, { "Bell" }, "BellAxle", Vector3.xAxis)
		r.board = turnOf(model, { "Board", "BoardFace" }, "BoardHook", Vector3.xAxis)
		local candles = model:FindFirstChild("Candles")
		r.candles = if candles and candles:IsA("BasePart") then candles else nil
		local face = model:FindFirstChild("BoardFace")
		if face and face:IsA("BasePart") then
			buildBoard(r, face)
		end
	end
	leafValue.Changed:Connect(function(angle: number)
		for _, leaf in r.leaves do
			setTurn(leaf, angle)
		end
		setTurn(r.cog, HubGateView.cogAngle(angle))
	end)
	bellValue.Changed:Connect(function(angle: number)
		setTurn(r.bell, angle)
		setTurn(r.board, angle * 0.35) -- the board answers the bell, a little
	end)
	return r
end

-- Motion ------------------------------------------------------------------------------------------

local function play(
	r: Rig,
	key: string,
	instance: Instance,
	info: TweenInfo,
	goal: { [string]: any }
)
	local running = r.tweens[key]
	if running then
		running:Cancel()
	end
	local tween = TweenService:Create(instance, info, goal)
	r.tweens[key] = tween
	tween:Play()
end

local function swingLeaves(r: Rig, angle: number, seconds: number, overshoot: boolean)
	if seconds <= 0 then
		local running = r.tweens.leaf
		if running then
			running:Cancel()
		end
		r.leafValue.Value = angle
		return
	end
	local style = if overshoot then Enum.EasingStyle.Back else Enum.EasingStyle.Sine
	local direction = if overshoot then Enum.EasingDirection.Out else Enum.EasingDirection.InOut
	play(r, "leaf", r.leafValue, TweenInfo.new(seconds, style, direction), { Value = angle })
end

-- The bell rings out and dies away: four swings, each smaller (never under Reduced Motion).
local function ringBell(r: Rig, degrees: number)
	if degrees <= 0 or reduced() or not r.bell then
		return
	end
	local steps = { degrees, -degrees * 0.6, degrees * 0.3, 0 }
	local index = 0
	local function nextSwing()
		index += 1
		local target = steps[index]
		if target == nil then
			return
		end
		local tween = TweenService:Create(
			r.bellValue,
			TweenInfo.new(0.42, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Value = target }
		)
		local running = r.tweens.bell
		if running then
			running:Cancel()
		end
		r.tweens.bell = tween
		tween.Completed:Connect(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				nextSwing()
			end
		end)
		tween:Play()
	end
	nextSwing()
end

local function setLights(r: Rig, look: HubGateView.Look, flare: boolean)
	local info = TweenInfo.new(LIGHT_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	if r.light then
		play(r, "light", r.light, info, {
			Brightness = 0.4 + 2.6 * look.inner,
			Range = 16 + 16 * look.inner,
		})
	end
	local candles = r.candles
	if candles then
		local target = FLAME_DIM:Lerp(CANDLE, look.candles)
		candles.Material = if look.candles >= 0.3
			then Enum.Material.Neon
			else Enum.Material.SmoothPlastic
		if flare and PresentationSettings.allowsFlash() and not reduced() then
			candles.Color = FLARE -- a single soft wake, then down to the mood's flame
		end
		play(r, "candles", candles, info, { Color = target })
	end
	local ink = if look.board then BOARD_INK else BOARD_DIM
	for _, text in { r.kicker, r.word, r.status } do
		if text then
			play(r, "board" .. text.Name, text, info, { TextColor3 = ink })
		end
	end
end

local function printTicket(r: Rig)
	local ticket = latestTicket
	if not ticket then
		return
	end
	if r.word then
		r.word.Text = ticket.word
	end
	if r.status then
		r.status.Text = ticket.status
	end
	if r.kicker then
		r.kicker.Text = ticket.kicker or "CURRENT GAME"
	end
	local prompt = r.prompt
	if prompt then
		-- The prompt speaks the ticket's word; a refused PLAY is not offered at the gate either.
		prompt.ActionText = ticket.word
		prompt.Enabled = ticket.enabled
	end
end

local function apply()
	local r = rig
	if not r then
		return
	end
	printTicket(r)
	local nextMood = HubGateView.mood(latestState)
	if nextMood == mood then
		return
	end
	local previous = mood
	mood = nextMood
	local look = HubGateView.forMood(nextMood)
	local swing = HubGateView.swing(previous, nextMood, reduced())
	if HubGateView.beat(previous, nextMood) == "return" and swing.seconds > 0 then
		r.leafValue.Value = HubGateView.LEAF_WIDE -- back from the round: it swings in from wide
	end
	swingLeaves(r, look.leaf, swing.seconds, swing.overshoot)
	ringBell(r, swing.bell)
	setLights(r, look, swing.flare)
end

-- Finding the gate (StreamingEnabled: the hero is Persistent, but may arrive after the Hub UI) -----

local function start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local plaza = workspace:WaitForChild(PLAZA, 60)
		if not plaza then
			return -- not a Hub place
		end
		local model: Model? = nil
		for _, tagged in CollectionService:GetTagged(GATE_TAG) do
			if tagged:IsA("Model") and tagged:IsDescendantOf(plaza) then
				model = tagged
			end
		end
		if not model then
			-- The hero may still be streaming in; a stand-in plaza never tags one.
			local hero = plaza:FindFirstChild("HubGate", true)
			model = if hero and hero:IsA("Model") then hero else nil
		end
		rig = rigFrom(model, plaza)
		apply()
	end)
end

-- Public -------------------------------------------------------------------------------------------

-- The ticket HubScreen just printed (its TicketState and words). Safe to call every refresh: the
-- gate only moves when the mood changes; the board and prompt always print the latest words.
function HubGatePresentation.show(state: string, ticket: Ticket?)
	latestState = state
	latestTicket = ticket
	start()
	apply()
end

-- An accepted PLAY press: the leaves give a little further and the bell answers, then settle back.
function HubGatePresentation.pressed()
	local r = rig
	if not (r and mood) then
		return
	end
	local look = HubGateView.forMood(mood :: HubGateView.Mood)
	local leaf, bell = HubGateView.pressed(look, reduced())
	ringBell(r, bell)
	if leaf == look.leaf then
		return
	end
	swingLeaves(r, leaf, 0.3, false)
	task.delay(0.35, function()
		if mood and HubGateView.forMood(mood :: HubGateView.Mood) == look then
			swingLeaves(r, look.leaf, 0.7, true)
		end
	end)
end

-- For Studio checks: the current mood (nil until the first ticket).
function HubGatePresentation.mood(): HubGateView.Mood?
	return mood
end

return HubGatePresentation
