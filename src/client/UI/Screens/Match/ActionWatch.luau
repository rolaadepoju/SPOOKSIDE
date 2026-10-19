--!strict
-- READY or NOT READY for the Keep HUD's actions (Dash, Grab/Throw, the Monster Attack). Watches
-- exactly what the simulation's action rules read: UX/ActionCooldownView.BODY_ATTRIBUTES on the
-- local body, PUMPKIN_ATTRIBUTES on the pumpkin and the GameplayInput context's Enabled (a
-- blocking menu turns it off, UI/Kit). It gathers the Facts on the simulation clock
-- (Gameplay/Simulation.clock: the same clock as the cooldown ends, for predicted presses and
-- server snapshots alike) and drives one Ink/ActionCooldown tracker per action.
--
-- Event-driven: attribute and property signals, the touch buttons and each view's own next
-- change; nothing runs per frame. It rebinds to a respawned body and keeps each action's memory
-- across HUD rebuilds (a layout or input-mode change never replays a wake).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gameplay = Shared:WaitForChild("Gameplay")
local Actor = require(Gameplay:WaitForChild("Actor"))
local Config = require(Gameplay:WaitForChild("Config"))
local Simulation = require(Gameplay:WaitForChild("Simulation"))
local AttackCatalog = require(Shared:WaitForChild("Catalog"):WaitForChild("AttackCatalog"))
local KeepThePumpkin = require(Shared:WaitForChild("Modes"):WaitForChild("KeepThePumpkin"))
local ActionCooldownView = require(Shared:WaitForChild("UX"):WaitForChild("ActionCooldownView"))

local UI = script.Parent.Parent.Parent
local Session = require(UI.Session)
local ActionCooldown = require(UI:WaitForChild("Ink"):WaitForChild("ActionCooldown"))

type ActionId = ActionCooldownView.ActionId
type View = ActionCooldownView.View

local ActionWatch = {}

export type Watch = {
	-- A touch button went down (the body's own held flag reports key and pad presses).
	press: (id: ActionId) -> (),
	-- Re-reads every action now (after the HUD rebuilt its buttons).
	refresh: () -> (),
	view: (id: ActionId) -> View?,
	destroy: () -> (),
}

local CONTEXT_NAME = "GameplayInput" -- Server/Input/InputContexts

local function setOf(list: { string }): { [string]: boolean }
	local set = {}
	for _, name in list do
		set[name] = true
	end
	return set
end

local WATCHED_BODY = setOf(ActionCooldownView.BODY_ATTRIBUTES)
local WATCHED_PUMPKIN = setOf(ActionCooldownView.PUMPKIN_ATTRIBUTES)
local HELD_ACTION: { [string]: ActionId } = {}
for id: ActionId, attribute in ActionCooldownView.HELD do
	HELD_ACTION[attribute] = id
end

local function num(instance: Instance?, name: string): number
	return if instance then Actor.num(instance, name) else 0
end

local function objectives(): { BasePart }
	local list = {}
	for _, tagged in CollectionService:GetTagged(Simulation.OBJECTIVE_TAG) do
		if tagged:IsA("BasePart") then
			table.insert(list, tagged)
		end
	end
	return list
end

local FOCUS_STEP = 0.25 -- with two pumpkins (Capture) the nearest takeable one is re-picked this often

-- Starts watching; `onView(id, view)` receives every action's views. Stop with destroy().
function ActionWatch.start(onView: (ActionId, View) -> ()): Watch
	local player = Session.player
	local connections: { RBXScriptConnection } = {}
	local bodyConnection: RBXScriptConnection? = nil
	local pumpkinConnections: { [BasePart]: RBXScriptConnection } = {}
	local tracked: { BasePart } = {}
	local contextConnection: RBXScriptConnection? = nil
	local pumpkin: Instance? = nil -- the pumpkin the actions read (focus), nil with none
	local takeable = true -- a press on Grab/Throw could take or throw the focus pumpkin
	local alive = true

	-- The pumpkin Grab/Throw is about: the one this body holds, else the nearest it could take
	-- (ActionCooldownView.focus). With one pumpkin (Keep) it is always that one.
	local function pickFocus(): (Instance?, boolean)
		if #tracked <= 1 then
			return tracked[1], true
		end
		local body = player.Character
		local actorId = if body then body:GetAttribute("aid") else nil
		local team = if body then body:GetAttribute("team") else nil
		local at = if body then body:GetPivot().Position else Vector3.zero
		local list: { ActionCooldownView.PumpkinFacts } = {}
		for _, part in tracked do
			local status = part:GetAttribute("capStatus")
			table.insert(list, {
				holder = num(part, "holder"),
				locked = part:GetAttribute("locked") == true,
				owner = num(part, "owner"),
				status = if typeof(status) == "string" then status else nil,
				distance = (part.Position - at).Magnitude,
			})
		end
		local index, can = ActionCooldownView.focus(
			list,
			if typeof(team) == "number" then team else 0,
			if typeof(actorId) == "number" then actorId else 0
		)
		return if index then tracked[index] else nil, can
	end

	local function facts(): ActionCooldownView.Facts
		local now = Simulation.clock()
		local body = player.Character
		local actorId = if body then body:GetAttribute("aid") else nil
		local context = player:FindFirstChild(CONTEXT_NAME)
		local inputOn = false
		if context and context:IsA("InputContext") then
			inputOn = context.Enabled
		end
		local def = if body then Actor.attackOfBody(body) else nil
		pumpkin, takeable = pickFocus()
		local holder = num(pumpkin, "holder")
		return {
			now = now,
			inputOn = inputOn,
			body = typeof(actorId) == "number",
			canAct = if body then Actor.bodyCanAct(body, now) else false,
			busy = if body then Actor.bodyBusy(body, now) else false,
			freeAt = if body then Actor.bodyBlockEnd(body) else 0,
			dashEnd = num(body, "dCd"),
			dashDuration = Config.DASH_COOLDOWN,
			attackEnd = num(body, "abCd"),
			attackDuration = if def then AttackCatalog.number(def, "COOLDOWN") else 0,
			attackCarrier = if def then def.carrier else nil,
			carrying = holder ~= 0 and holder == actorId,
			objective = pumpkin ~= nil,
			-- Closed: the match is not live, or (Capture) nothing near is takeable and nobody holds it.
			closed = pumpkin ~= nil
				and (
					(pumpkin :: Instance):GetAttribute("locked") == true
					or (not takeable and holder == 0)
				),
			held = holder ~= 0,
			noGrabUntil = num(pumpkin, "noGrab"),
			lockoutUntil = num(body, "lockEnd"),
			lockoutDuration = KeepThePumpkin.REGRAB_LOCKOUT,
		}
	end

	local trackers: { [ActionId]: ActionCooldown.Tracker } = {}
	for _, id: ActionId in ActionCooldownView.ACTIONS do
		trackers[id] = ActionCooldown.track(
			function()
				return ActionCooldownView.input(id, facts())
			end,
			Simulation.clock,
			function(view: View)
				onView(id, view)
			end
		)
	end
	local function refreshAll(now: boolean?)
		for _, tracker in trackers do
			tracker.refresh(now)
		end
	end

	local function bindBody(body: Model?)
		if bodyConnection then
			bodyConnection:Disconnect()
			bodyConnection = nil
		end
		if body then
			bodyConnection = body.AttributeChanged:Connect(function(name: string)
				local id: ActionId? = HELD_ACTION[name]
				if id then
					if body:GetAttribute(name) == true then
						trackers[id :: ActionId].press()
					end
				elseif WATCHED_BODY[name] then
					refreshAll()
				end
			end)
		end
		refreshAll()
	end

	local function trackPumpkin(part: BasePart)
		if pumpkinConnections[part] then
			return
		end
		table.insert(tracked, part)
		pumpkinConnections[part] = part.AttributeChanged:Connect(function(name: string)
			if WATCHED_PUMPKIN[name] then
				refreshAll()
			end
		end)
		refreshAll()
	end

	local function untrackPumpkin(part: BasePart)
		local connection = pumpkinConnections[part]
		if connection then
			connection:Disconnect()
			pumpkinConnections[part] = nil
		end
		local index = table.find(tracked, part)
		if index then
			table.remove(tracked, index)
		end
		refreshAll()
	end

	local function bindContext()
		if contextConnection then
			contextConnection:Disconnect()
			contextConnection = nil
		end
		local context = player:FindFirstChild(CONTEXT_NAME)
		if context then
			contextConnection = context:GetPropertyChangedSignal("Enabled"):Connect(function()
				refreshAll()
			end)
		end
		refreshAll()
	end

	table.insert(connections, player.CharacterAdded:Connect(bindBody))
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function()
			bindBody(nil)
		end)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(Simulation.OBJECTIVE_TAG):Connect(function(part)
			if part:IsA("BasePart") then
				trackPumpkin(part)
			end
		end)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(Simulation.OBJECTIVE_TAG):Connect(function(part)
			if part:IsA("BasePart") then
				untrackPumpkin(part)
			end
		end)
	)
	local function onChild(child: Instance)
		if child.Name == CONTEXT_NAME then
			task.defer(bindContext)
		end
	end
	table.insert(connections, player.ChildAdded:Connect(onChild))
	table.insert(connections, player.ChildRemoved:Connect(onChild))

	bindBody(player.Character)
	for _, part in objectives() do
		trackPumpkin(part)
	end
	bindContext()
	-- Two pumpkins (Capture): which one is takeable depends on where the body stands, which no
	-- attribute signal reports, so the choice is re-read at a slow fixed step. One pumpkin: idle.
	task.spawn(function()
		while alive do
			task.wait(FOCUS_STEP)
			if alive and #tracked > 1 then
				refreshAll()
			end
		end
	end)

	return {
		press = function(id: ActionId)
			trackers[id].press()
		end,
		refresh = function()
			refreshAll(true)
		end,
		view = function(id: ActionId): View?
			return trackers[id].view()
		end,
		destroy = function()
			alive = false
			for _, connection in connections do
				connection:Disconnect()
			end
			bindBody(nil)
			for part in table.clone(pumpkinConnections) do
				untrackPumpkin(part)
			end
			if contextConnection then
				contextConnection:Disconnect()
				contextConnection = nil
			end
			for _, tracker in trackers do
				tracker.destroy()
			end
		end,
	}
end

return table.freeze(ActionWatch)
