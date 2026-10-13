--!strict
-- The production client's monster presentation: every gameplay actor (tagged by the server) gets
-- exactly one presentation controller and one imported skin, chosen from catalog data, and every
-- resource is released when the actor leaves, respawns, changes monster or skin, or presentation
-- stops (match close, controller replacement).
--
--   actors      CollectionService tag (Gameplay/Context.ACTOR_TAG) added/removed signals, plus
--               "mon"/"skn" attribute signals: event-driven, no per-frame Workspace scans
--   resolution  PresentationRegistry (MonsterCatalog presentation key → controller, SkinCatalog
--               skin → template, generic fallback with a one-time diagnostic)
--   ownership   ActorBook (one owner per actor; release before reassign)
--   per frame   SkinRig.drive, then each registered controller steps its actors (PreRender)
--
-- Controllers are the profile modules in Presentation/Monsters (each returns { key, controller }),
-- so a new monster is a catalog entry plus one module. Presentation reads authoritative state only
-- and decides nothing about gameplay.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Context = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gameplay"):WaitForChild("Context")
)
local ActorBook = require(script.Parent.ActorBook)
local BodyVisibility = require(script.Parent.BodyVisibility)
local MonsterAnimBase = require(script.Parent.MonsterAnimBase)
local PresentationRegistry = require(script.Parent.PresentationRegistry)
local SkinRig = require(script.Parent.SkinRig)

type Controller = MonsterAnimBase.Controller

export type Options = {
	-- Where skin templates live (default ReplicatedStorage.MonsterSkins).
	templates: Instance?,
	-- Overrides the template for an actor (character harness experiments); nil = catalog choice.
	templateOverride: ((model: Model) -> string?)?,
}

local MonsterPresentation = {}

local registry = PresentationRegistry.new() :: PresentationRegistry.Registry<Controller>
local book = ActorBook.new()
local tracked: { [Model]: { RBXScriptConnection } } = {}
local allModels: { Model } = {}
local groups: { [string]: { Model } } = {}
local dirty = false
local running = false
local connections: { RBXScriptConnection } = {}
local options: Options = {}
local skinFolder: Folder? = nil
local missingTemplates: { [string]: boolean } = {}

local function folder(): Folder
	local existing = skinFolder
	if existing and existing.Parent then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "PresentationSkins"
	created.Parent = workspace
	skinFolder = created
	return created
end

-- Registers every profile module in Presentation/Monsters (once).
function MonsterPresentation.registerAll()
	if #PresentationRegistry.keys(registry) > 0 then
		return
	end
	local monsters = script.Parent:WaitForChild("Monsters")
	for _, module in monsters:GetChildren() do
		if module:IsA("ModuleScript") then
			local ok, definition = pcall(require, module)
			if ok and typeof(definition) == "table" and typeof(definition.key) == "string" then
				PresentationRegistry.register(registry, definition.key, definition.controller)
			else
				warn(
					"[Presentation] skipped profile " .. module.Name .. ": " .. tostring(definition)
				)
			end
		end
	end
	assert(
		PresentationRegistry.get(registry, PresentationRegistry.FALLBACK_KEY),
		"the generic fallback presentation must be registered"
	)
end

function MonsterPresentation.controller(key: string): Controller?
	return PresentationRegistry.get(registry, key)
end

-- Harness: the controller key presenting `model` (nil = not presented).
function MonsterPresentation.keyOf(model: Model): string?
	local entry = ActorBook.owner(book, model)
	return entry and entry.key
end

local function desiredFor(model: Model): ActorBook.Desired
	local monster = model:GetAttribute("mon")
	local monsterId = if typeof(monster) == "string" then monster else nil
	local resolution = PresentationRegistry.resolve(registry, monsterId)
	local message = PresentationRegistry.diagnostic(registry, monsterId, resolution)
	if message and monsterId then
		warn(message) -- (an actor with no monster yet is normal while it spawns)
	end
	local override = options.templateOverride
	local skin = model:GetAttribute("skn")
	local template = (override and override(model))
		or PresentationRegistry.templateFor(
			monsterId,
			if typeof(skin) == "string" then skin else nil
		)
	return { key = resolution.key, template = template }
end

local function release(model: Model, entry: ActorBook.Entry)
	local controller = PresentationRegistry.get(registry, entry.key)
	if controller then
		controller.release(model)
	end
	SkinRig.remove(model)
	BodyVisibility.show(model)
end

local function assign(model: Model, entry: ActorBook.Entry)
	local name = entry.template
	if not name then
		return -- no skin: the gameplay body stays visible
	end
	local templates = options.templates or ReplicatedStorage:FindFirstChild("MonsterSkins")
	local template = templates and templates:FindFirstChild(name)
	if not template then
		if not missingTemplates[name] then
			missingTemplates[name] = true
			warn("[Presentation] skin template missing: " .. name)
		end
		return
	end
	if SkinRig.build(model, template, folder()) then
		BodyVisibility.hide(model)
	end
end

local function reconcile()
	dirty = false
	local desired: { [any]: ActorBook.Desired } = {}
	table.clear(allModels)
	for model in tracked do
		table.insert(allModels, model)
		desired[model] = desiredFor(model)
	end
	local changes = ActorBook.reconcile(book, desired)
	for _, change in changes.released do
		release(change.actor, change.entry)
	end
	for _, change in changes.assigned do
		assign(change.actor, change.entry)
	end
end

local function untrack(instance: Instance)
	local model = instance :: Model
	local list = tracked[model]
	if not list then
		return
	end
	tracked[model] = nil
	for _, connection in list do
		connection:Disconnect()
	end
	dirty = true
end

local function track(instance: Instance)
	if not instance:IsA("Model") or tracked[instance] then
		return
	end
	local model = instance :: Model
	local function changed()
		dirty = true
	end
	tracked[model] = {
		model:GetAttributeChangedSignal("mon"):Connect(changed),
		model:GetAttributeChangedSignal("skn"):Connect(changed),
		-- A respawned body is a new model; a reparent out of the DataModel releases this one.
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(game) then
				untrack(model)
			end
		end),
	}
	dirty = true
end

local function frame()
	if dirty then
		reconcile()
	end
	SkinRig.drive()
	for _, key in PresentationRegistry.keys(registry) do
		local list = groups[key]
		if list then
			table.clear(list)
		else
			list = {}
			groups[key] = list
		end
	end
	for model, entry in book.owners do
		table.insert(groups[entry.key], model)
	end
	for _, key in PresentationRegistry.keys(registry) do
		local controller = PresentationRegistry.get(registry, key) :: Controller
		controller.step(groups[key], allModels)
	end
end

function MonsterPresentation.start(startOptions: Options?)
	if running then
		return
	end
	running = true
	options = startOptions or {}
	MonsterPresentation.registerAll()
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(Context.ACTOR_TAG):Connect(track)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(Context.ACTOR_TAG):Connect(untrack)
	)
	for _, instance in CollectionService:GetTagged(Context.ACTOR_TAG) do
		track(instance)
	end
	table.insert(connections, RunService.PreRender:Connect(frame))
end

-- Releases every actor and disconnects everything (match close, controller replacement).
function MonsterPresentation.stop()
	if not running then
		return
	end
	running = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for model in tracked do
		for _, connection in tracked[model] do
			connection:Disconnect()
		end
	end
	table.clear(tracked)
	for _, change in ActorBook.releaseAll(book) do
		release(change.actor, change.entry)
	end
	table.clear(allModels)
end

-- Harness: live counts, to catch leaks (tracked actors, owned actors, skins, hidden bodies, and
-- controller states per key).
function MonsterPresentation.stats(): { [string]: number }
	local out: { [string]: number } = {
		tracked = 0,
		owned = ActorBook.count(book),
		skins = SkinRig.count(),
		hiddenBodies = BodyVisibility.count(),
	}
	for _ in tracked do
		out.tracked += 1
	end
	for _, key in PresentationRegistry.keys(registry) do
		out["states_" .. key] = (PresentationRegistry.get(registry, key) :: Controller).count()
	end
	return out
end

return MonsterPresentation
