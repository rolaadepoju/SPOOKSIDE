--!strict
-- Who a spectator is following (docs/architecture/PLACE_AND_MATCH_ARCHITECTURE.md "Spectating").
-- The server decides who spectates (Player attribute `Spectating`, Shared/Match/Spectating) and
-- who exists to watch (simulation actor bodies); this only picks among them for the camera.
-- Nothing here is sent anywhere: a spectator cannot ask the server for anything it does not
-- already replicate.
--
-- Cycle: E / Q on a keyboard, the right and left shoulder buttons on a gamepad (bound only while
-- watching, so they never touch gameplay); touch and mouse use the Watching bar's buttons.
-- Event-driven: the actor tag, player and attribute signals; nothing runs per frame.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spectating = require(Shared:WaitForChild("Match"):WaitForChild("Spectating"))
local Simulation = require(Shared:WaitForChild("Gameplay"):WaitForChild("Simulation"))

local SpectateTarget = {}

local NEXT_ACTION = "SpooksideSpectateNext"
local PREVIOUS_ACTION = "SpooksideSpectatePrevious"

local player = Players.LocalPlayer
local current: number? = nil
local bound = false
local listeners: { () -> () } = {}

local function notify()
	for _, listener in listeners do
		task.spawn(listener)
	end
end

-- True while the server has this client watching instead of playing.
function SpectateTarget.active(): boolean
	return player:GetAttribute(Spectating.ATTRIBUTE) == true
end

local function bodyOf(other: Player): Model?
	local body = other.Character
	if body and body.Parent and body:HasTag(Simulation.ACTOR_TAG) then
		return body
	end
	return nil
end

-- The players there is something to watch of: live simulation bodies, in a stable order.
function SpectateTarget.targets(): { number }
	local candidates = {}
	for _, other in Players:GetPlayers() do
		table.insert(candidates, { userId = other.UserId, live = bodyOf(other) ~= nil })
	end
	return Spectating.targets(candidates, player.UserId)
end

local function refresh()
	local picked = Spectating.cycle(SpectateTarget.targets(), current, 0)
	if picked ~= current then
		current = picked
		notify()
	end
end

-- The followed player's user id, nil with nobody to follow.
function SpectateTarget.current(): number?
	return current
end

function SpectateTarget.name(): string?
	local other = if current then Players:GetPlayerByUserId(current) else nil
	return if other then other.DisplayName else nil
end

-- The followed body's root part for the camera.
function SpectateTarget.root(): BasePart?
	local other = if current then Players:GetPlayerByUserId(current) else nil
	local body = if other then bodyOf(other) else nil
	local found = if body then body:FindFirstChild("HumanoidRootPart") else nil
	return if found and found:IsA("BasePart") then found else nil
end

-- Follows the next (+1) or previous (-1) player.
function SpectateTarget.cycle(step: number)
	if not SpectateTarget.active() then
		return
	end
	local picked = Spectating.cycle(SpectateTarget.targets(), current, step)
	if picked ~= current then
		current = picked
		notify()
	end
end

-- `fn()` runs when the followed player or the list of players changes.
-- Returns the function that stops listening.
function SpectateTarget.onChange(fn: () -> ()): () -> ()
	table.insert(listeners, fn)
	return function()
		local index = table.find(listeners, fn)
		if index then
			table.remove(listeners, index)
		end
	end
end

local function onAction(
	step: number
): (string, Enum.UserInputState, InputObject) -> Enum.ContextActionResult?
	return function(_name: string, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			SpectateTarget.cycle(step)
		end
		return Enum.ContextActionResult.Sink
	end
end

local function syncBindings()
	local active = SpectateTarget.active()
	if active and not bound then
		bound = true
		ContextActionService:BindAction(
			NEXT_ACTION,
			onAction(1),
			false,
			Enum.KeyCode.E,
			Enum.KeyCode.ButtonR1
		)
		ContextActionService:BindAction(
			PREVIOUS_ACTION,
			onAction(-1),
			false,
			Enum.KeyCode.Q,
			Enum.KeyCode.ButtonL1
		)
	elseif not active and bound then
		bound = false
		ContextActionService:UnbindAction(NEXT_ACTION)
		ContextActionService:UnbindAction(PREVIOUS_ACTION)
	end
	refresh()
	notify()
end

function SpectateTarget.start()
	player:GetAttributeChangedSignal(Spectating.ATTRIBUTE):Connect(syncBindings)
	CollectionService:GetInstanceAddedSignal(Simulation.ACTOR_TAG):Connect(refresh)
	CollectionService:GetInstanceRemovedSignal(Simulation.ACTOR_TAG):Connect(refresh)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	syncBindings()
end

return SpectateTarget
