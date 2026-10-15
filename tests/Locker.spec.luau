--!strict
-- The Locker's equip (loadout.save, Platform/Handlers/LoadoutHandlers): an owned monster is
-- validated, saved as the preferred monster and shown at once on the Hub social body (no rejoin,
-- reset, match or teleport); an unowned one is refused; and while the player's own round holds
-- their pick it is refused too (Platform/RoundGate: never a competitive hot-swap).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local ProfileMigrations = require(ReplicatedStorage.Shared.Profile.ProfileMigrations)

local function equip(monster: string): { [string]: string }
	local attacks = {
		werewolf = "pounce",
		witch = "hex_gust",
		ghost = "phase_glide",
		skeleton = "rattle_apart",
	}
	return { monster = monster, attack = attacks[monster], skin = monster .. "_default" }
end

local function stateHost(state: string): any
	return {
		view = function()
			return { state = state }
		end,
	}
end

return {
	["owned equip works: validated, saved, and the social body wears it at once"] = function()
		local hub = Fakes.platform({ role = "Hub" })
		local profile = hub.join(1)
		local result = hub.request(1, "loadout.save", equip("witch"))
		Expect.truthy(result.ok, tostring(result.code))
		Expect.truthy(result.data.worn, "the social character updated immediately")
		Expect.equal(profile.Loadout.Monster, "witch")
		Expect.equal(profile.Loadout.Attack, "hex_gust")
		Expect.deepEqual(
			hub.ctx.bodies.worn,
			{ { userId = 1, monster = "witch", skin = "witch_default" } }
		)
		local state = hub.request(1, "query.hub").data
		Expect.equal(state.locker.loadout.Monster, "witch", "the Locker shows EQUIPPED")
		Expect.equal(state.locker.roster.equipped, "witch")
		Expect.truthy(state.actions["loadout.save"].enabled)
	end,

	["the persisted preference updates and survives a reload"] = function()
		local hub = Fakes.platform({ role = "Hub" })
		local profile = hub.join(1)
		Expect.truthy(hub.request(1, "loadout.save", equip("skeleton")).ok)
		local reloaded: any = ProfileMigrations.load(profile).profile
		Expect.equal(reloaded.Loadout.Monster, "skeleton")
		Expect.equal(reloaded.Loadout.Skin, "skeleton_default")
		Expect.truthy(hub.ctx.profiles.dirty[1], "marked for the next save")
	end,

	["an unowned monster is refused and nothing changes"] = function()
		local hub = Fakes.platform({ role = "Hub" })
		local profile = hub.join(1, function(p)
			p.Inventory.Monsters = { ghost = true }
			p.Roster = { Unlocked = { ghost = "starter" }, Grandfathered = false }
			p.Loadout.Monster = "ghost"
		end)
		local result = hub.request(1, "loadout.save", equip("witch"))
		Expect.falsy(result.ok)
		Expect.equal(result.code, "MONSTER_NOT_OWNED")
		Expect.equal(result.data.reason, "monsterNotOwned")
		Expect.equal(profile.Loadout.Monster, "ghost")
		Expect.deepEqual(hub.ctx.bodies.worn, {})
		Expect.equal(
			hub.request(1, "query.hub").data.locker.roster.monsters[2].unlockLevel,
			2,
			"the Locker shows when Witch unlocks"
		)
	end,

	["an active round cannot hot-swap: the Locker waits until the player is back in the plaza"] = function()
		local hub = Fakes.platform({ role = "Hub" })
		local profile = hub.join(1)
		profile.Loadout.Monster = "ghost"
		for _, state in { "loadout", "ready", "playing", "postmatch" } do
			hub.ctx.clock.advance(30) -- past the request rate limit
			hub.server.casualHost = stateHost(state)
			local result = hub.request(1, "loadout.save", equip("werewolf"))
			Expect.equal(result.code, "MATCH_IN_PROGRESS", state)
			local view = hub.request(1, "query.hub").data
			Expect.falsy(view.actions["loadout.save"].enabled, state)
			Expect.equal(view.actions["loadout.save"].code, "MATCH_IN_PROGRESS", state)
		end
		Expect.equal(profile.Loadout.Monster, "ghost", "nothing saved")
		Expect.deepEqual(hub.ctx.bodies.worn, {}, "nothing worn")
		for _, state in { "social", "queued" } do
			hub.ctx.clock.advance(30)
			hub.server.casualHost = stateHost(state)
			Expect.truthy(hub.request(1, "loadout.save", equip("werewolf")).ok, state)
		end
		-- Beginner: the server's own match in play holds the pick; before the lock it is open.
		local beginner = Fakes.platform({ role = "Beginner" })
		beginner.join(2)
		beginner.server.localPhase = "Live"
		Expect.equal(beginner.request(2, "loadout.save", equip("witch")).code, "MATCH_IN_PROGRESS")
		beginner.server.localPhase = "Loadout"
		beginner.ctx.bodies.social[2] = false -- a gameplay actor: the lock applies it, never here
		local early = beginner.request(2, "loadout.save", equip("witch"))
		Expect.truthy(early.ok)
		Expect.falsy(early.data.worn)
	end,
}
