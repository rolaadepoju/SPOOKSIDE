--!strict
-- Client presentation core (pure parts): catalog dispatch, the generic fallback for unknown or
-- future monsters, single ownership per actor with release-before-reassign, and the comfort
-- settings the effects read. The engine-driven controllers are verified in Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Presentation = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Presentation
local Expect = require(script.Parent.Expect)

local ActorBook = require(Presentation.ActorBook)
local MonsterCatalog = require(ReplicatedStorage.Shared.Catalog.MonsterCatalog)
local PresentationRegistry = require(Presentation.PresentationRegistry)
local PresentationSettings = require(Presentation.PresentationSettings)
local SkinCatalog = require(ReplicatedStorage.Shared.Catalog.SkinCatalog)

local FALLBACK = PresentationRegistry.FALLBACK_KEY

-- A registry with the given keys plus the fallback (values are just labels here).
local function registryWith(keys: { string })
	local registry = PresentationRegistry.new() :: PresentationRegistry.Registry<string>
	PresentationRegistry.register(registry, FALLBACK, FALLBACK)
	for _, key in keys do
		PresentationRegistry.register(registry, key, key)
	end
	return registry
end

local function liveKeys(): { string }
	local keys = {}
	for _, monster in MonsterCatalog.playable() do
		local key = monster.presentation.animationSet
		if key and not table.find(keys, key) then
			table.insert(keys, key)
		end
	end
	return keys
end

return {
	["every playable monster dispatches through the catalog to its own key and skin"] = function()
		local registry = registryWith(liveKeys())
		for _, monster in MonsterCatalog.playable() do
			local resolution = PresentationRegistry.resolve(registry, monster.id)
			Expect.falsy(resolution.fallback, monster.id)
			Expect.equal(resolution.key, monster.presentation.animationSet)
			local template = PresentationRegistry.templateFor(monster.id, nil)
			Expect.truthy(template ~= nil, monster.id .. " has a default skin template")
			local default = SkinCatalog.get(monster.defaultSkin :: string) :: SkinCatalog.SkinDef
			Expect.equal(template, default.template)
			-- Greybox harnesses replicate sim keys; they resolve the same way.
			if monster.simKey then
				Expect.equal(
					PresentationRegistry.resolve(registry, monster.simKey).key,
					resolution.key
				)
			end
		end
	end,

	["unknown, teaser and unregistered monsters fall back safely, with one diagnostic"] = function()
		local registry = registryWith({ "werewolf" })
		local unknown = PresentationRegistry.resolve(registry, "zombie_unreleased")
		Expect.truthy(unknown.fallback)
		Expect.equal(unknown.key, FALLBACK)
		Expect.equal(unknown.reason, "unknownMonster")
		local teaser = PresentationRegistry.resolve(registry, "coming_soon_5")
		Expect.equal(teaser.reason, "noPresentationKey")
		local missing = PresentationRegistry.resolve(registry, "ghost")
		Expect.equal(missing.reason, "unregisteredKey")
		Expect.equal(missing.requested, "ghost")
		Expect.equal(PresentationRegistry.resolve(registry, nil).reason, "noMonster")
		Expect.truthy(PresentationRegistry.diagnostic(registry, "ghost", missing) ~= nil)
		Expect.equal(PresentationRegistry.diagnostic(registry, "ghost", missing), nil, "once only")
		Expect.equal(
			PresentationRegistry.diagnostic(
				registry,
				"werewolf",
				PresentationRegistry.resolve(registry, "werewolf")
			),
			nil,
			"no diagnostic for a registered key"
		)
		Expect.equal(PresentationRegistry.templateFor("zombie_unreleased", nil), nil)
	end,

	["registering a key later turns its fallback into the real controller"] = function()
		local registry = registryWith({})
		Expect.truthy(PresentationRegistry.resolve(registry, "ghost").fallback)
		PresentationRegistry.register(registry, "ghost", "ghost")
		local resolved = PresentationRegistry.resolve(registry, "ghost")
		Expect.falsy(resolved.fallback)
		Expect.equal(resolved.key, "ghost")
		Expect.falsy(
			pcall(PresentationRegistry.register, registry, "ghost", "again"),
			"no double key"
		)
	end,

	["the registry has no roster size: twenty keys register and resolve"] = function()
		local keys = {}
		for i = 1, 20 do
			table.insert(keys, string.format("future_%02d", i))
		end
		local registry = registryWith(keys)
		Expect.equal(#PresentationRegistry.keys(registry), 21)
		Expect.equal(PresentationRegistry.get(registry, "future_17"), "future_17")
	end,

	["skins: only a live skin of the same monster is worn, else the default"] = function()
		Expect.equal(
			PresentationRegistry.templateFor("ghost", "ghost_default"),
			(SkinCatalog.get("ghost_default") :: SkinCatalog.SkinDef).template
		)
		local ghostDefault = PresentationRegistry.templateFor("ghost", nil)
		Expect.equal(PresentationRegistry.templateFor("ghost", "werewolf_default"), ghostDefault)
		Expect.equal(PresentationRegistry.templateFor("ghost", "no_such_skin"), ghostDefault)
	end,

	["one owner per actor; monster or skin changes release before reassigning"] = function()
		local book = ActorBook.new()
		local a, b = {}, {}
		local first = ActorBook.reconcile(book, {
			[a] = { key = "werewolf", template = "W" },
			[b] = { key = "ghost", template = "G" },
		})
		Expect.equal(#first.assigned, 2)
		Expect.equal(#first.released, 0)
		local same = ActorBook.reconcile(book, {
			[a] = { key = "werewolf", template = "W" },
			[b] = { key = "ghost", template = "G" },
		})
		Expect.equal(#same.assigned + #same.released, 0, "steady state does nothing")
		local before = (ActorBook.owner(book, a) :: ActorBook.Entry).generation
		local swap = ActorBook.reconcile(book, {
			[a] = { key = "witch", template = "H" }, -- loadout change
			[b] = { key = "ghost", template = "G2" }, -- skin change
		})
		Expect.equal(#swap.released, 2)
		Expect.equal(#swap.assigned, 2)
		Expect.equal(swap.released[1].entry.key ~= nil, true)
		local after = ActorBook.owner(book, a) :: ActorBook.Entry
		Expect.equal(after.key, "witch")
		Expect.truthy(after.generation > before, "a fresh owner, never the old one reused")
		Expect.equal(ActorBook.count(book), 2)
		local gone = ActorBook.reconcile(book, { [b] = { key = "ghost", template = "G2" } })
		Expect.equal(#gone.released, 1, "player left / respawned body removed")
		Expect.equal(gone.released[1].actor, a)
		Expect.equal(ActorBook.owner(book, a), nil)
		Expect.equal(#ActorBook.releaseAll(book), 1, "match close releases everything")
		Expect.equal(ActorBook.count(book), 0)
	end,

	["sixteen actors over many keys stay singly owned"] = function()
		local book = ActorBook.new()
		local desired = {}
		local actors = {}
		for i = 1, 16 do
			local actor = {}
			actors[i] = actor
			desired[actor] = { key = "key_" .. (i % 6), template = nil }
		end
		ActorBook.reconcile(book, desired)
		ActorBook.reconcile(book, desired)
		Expect.equal(ActorBook.count(book), 16)
		Expect.equal(ActorBook.count(book, "key_1"), 3)
		desired[actors[5]] = nil
		ActorBook.reconcile(book, desired)
		Expect.equal(ActorBook.count(book), 15)
	end,

	["effects honour the comfort settings"] = function()
		PresentationSettings.set({})
		Expect.equal(PresentationSettings.cameraMotionScale(), 1)
		Expect.truthy(PresentationSettings.allowsFlash())
		PresentationSettings.set({ CameraShake = 0.4 })
		Expect.equal(PresentationSettings.cameraMotionScale(), 0.4)
		PresentationSettings.set({ ReducedCameraMotion = true, ReducedFlash = true })
		Expect.equal(PresentationSettings.cameraMotionScale(), 0)
		Expect.falsy(PresentationSettings.allowsFlash())
		PresentationSettings.set({ CameraShake = 99 })
		Expect.equal(PresentationSettings.cameraMotionScale(), 1, "clamped by ControlSettings")
		PresentationSettings.set({})
	end,
}
