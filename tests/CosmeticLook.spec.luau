--!strict
-- The cosmetic RUNTIME (Meta/CosmeticLook, Catalog/SkinTemplates, Platform/Handlers/StoreHandlers
-- emote.play): an owned + equipped cosmetic skin becomes the actor's `skn` only when the server
-- re-verifies ownership and scope; the client maps it to a template by one naming rule and silently
-- falls back to the default skin when the template does not exist; an emote plays only when it is
-- owned, equipped, the worn monster's, the player is social and the rate allows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Presentation = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Presentation
local Expect = require(script.Parent.Expect)
local Fakes = require(script.Parent.Fakes)

local CosmeticLook = require(Shared.Meta.CosmeticLook)
local EmoteClips = require(Presentation.EmoteClips)
local ErrorCodes = require(Shared.Platform.ErrorCodes)
local Intents = require(Shared.Platform.Intents)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local PresentationRegistry = require(Presentation.PresentationRegistry)
local ProfileSchema = require(Shared.Profile.ProfileSchema)
local SkinCatalog = require(Shared.Catalog.SkinCatalog)
local SkinTemplates = require(Shared.Catalog.SkinTemplates)

local CATALOG = LaunchCatalog.DEFAULT
local FOUR = { "werewolf", "witch", "ghost", "skeleton" }

-- A profile that owns `monsters` and `items`, wears `wearing`, with `equipped[monster][slot] = id`.
local function profile(
	monsters: { string },
	items: { string },
	wearing: string?,
	equipped: { [string]: { [string]: string } }?
): any
	local p: any = ProfileSchema.default()
	for _, id in monsters do
		p.Inventory.Monsters[id] = true
	end
	for _, id in items do
		p.Inventory.Cosmetics[id] = true
	end
	p.Loadout.Monster = wearing
	p.Store.Equipped = equipped or {}
	return p
end

-- A MonsterSkins stand-in: FindFirstChild answers only for the listed template names.
local function templates(names: { string }): any
	return {
		FindFirstChild = function(_self: any, name: string): any
			return if table.find(names, name) then { Name = name } else nil
		end,
	}
end

-- A Hub whose player 1 owns the Vampire and its emote + skins, wearing the Vampire.
local function vampireHub(opts: { [string]: any }?)
	local options = opts or {}
	local hub = Fakes.platform({
		role = "Hub",
		flags = { launchStore = if options.flagOn == false then false else true },
	})
	local p: any = hub.join(1, function(live)
		live.Inventory.Monsters.vampire = true
		live.Inventory.Cosmetics.vampire_emote_coin = true
		live.Inventory.Cosmetics.vampire_skin_alt = true
		live.Loadout.Monster = options.monster or "vampire"
		live.Loadout.Attack = "bat_burst"
		live.Loadout.Skin = "vampire_default"
		if options.equipEmote ~= false then
			live.Store.Equipped.vampire = { emote1 = "vampire_emote_coin" }
		end
	end)
	return hub, p
end

local function stateHost(state: string): any
	return {
		view = function()
			return { state = state }
		end,
	}
end

return {
	-- ---- skin id -> template name ------------------------------------------------------------

	["skin template naming: one rule, the same shape as the existing default templates"] = function()
		Expect.equal(SkinTemplates.templateName("vampire_skin_alt"), "SS_Vampire_Skin_Alt_FBX")
		Expect.equal(
			SkinTemplates.templateName("vampire_skin_premium"),
			"SS_Vampire_Skin_Premium_FBX"
		)
		Expect.equal(
			SkinTemplates.templateName("moonlit_vampire_skin"),
			"SS_Moonlit_Vampire_Skin_FBX"
		)
		-- The rule reproduces every shipped default template name from its skin id.
		for _, skin in SkinCatalog.all() do
			Expect.equal(SkinTemplates.templateName(skin.id), skin.template, skin.id)
		end
	end,

	["isSkinItem: only a catalog skin item that fits the monster"] = function()
		Expect.truthy(SkinTemplates.isSkinItem("vampire_skin_alt", "vampire"))
		Expect.truthy(SkinTemplates.isSkinItem("vampire_skin_premium", "vampire"))
		Expect.falsy(SkinTemplates.isSkinItem("vampire_skin_alt", "witch"), "another monster")
		Expect.falsy(SkinTemplates.isSkinItem("vampire_emote_coin", "vampire"), "not a skin")
		Expect.falsy(SkinTemplates.isSkinItem("vampire_default", "vampire"), "a SkinCatalog id")
		Expect.falsy(SkinTemplates.isSkinItem("nope", "vampire"))
	end,

	["client lookup: the cosmetic template when it exists, silently the default when it does not"] = function()
		local both = templates({ "SS_Vampire_Default_FBX", "SS_Vampire_Skin_Alt_FBX" })
		local defaultOnly = templates({ "SS_Vampire_Default_FBX" })
		Expect.equal(
			PresentationRegistry.templateFor("vampire", "vampire_skin_alt", both),
			"SS_Vampire_Skin_Alt_FBX"
		)
		-- The template is not authored yet: the default skin, no error.
		Expect.equal(
			PresentationRegistry.templateFor("vampire", "vampire_skin_alt", defaultOnly),
			"SS_Vampire_Default_FBX"
		)
		-- No template folder to look in: the default.
		Expect.equal(
			PresentationRegistry.templateFor("vampire", "vampire_skin_alt", nil),
			"SS_Vampire_Default_FBX"
		)
		-- A skin item of another monster never wears here, even if its template exists.
		Expect.equal(
			PresentationRegistry.templateFor(
				"vampire",
				"witch_skin_alt",
				templates({
					"SS_Vampire_Default_FBX",
					"SS_Witch_Skin_Alt_FBX",
				})
			),
			"SS_Vampire_Default_FBX"
		)
		-- Garbage and the plain default skin still resolve as before.
		Expect.equal(
			PresentationRegistry.templateFor("vampire", "no_such_skin", both),
			"SS_Vampire_Default_FBX"
		)
		Expect.equal(
			PresentationRegistry.templateFor("werewolf", "werewolf_default", both),
			"SS_Werewolf_Default_FBX"
		)
	end,

	-- ---- server: which skin a body wears ------------------------------------------------------

	["skinFor: an owned, equipped skin of the worn monster is shown"] = function()
		local p = profile(
			FOUR,
			{ "witch_skin_alt" },
			"witch",
			{ witch = { skin = "witch_skin_alt" } }
		)
		-- the Witch skin is owned but the Witch is... owned (FOUR includes it): shown.
		Expect.equal(CosmeticLook.skinFor(p, "witch"), "witch_skin_alt")
		Expect.equal(CosmeticLook.skinAttribute(p, "witch", "witch_default"), "witch_skin_alt")
	end,

	["skinFor: nothing equipped, an unowned item or a monster not owned falls back to the default"] = function()
		local bare = profile(FOUR, {}, "witch", {})
		Expect.equal(CosmeticLook.skinFor(bare, "witch"), nil)
		Expect.equal(CosmeticLook.skinAttribute(bare, "witch", "witch_default"), "witch_default")
		-- Equipped but NOT owned (a tampered or stale Equipped entry).
		local unowned = profile(FOUR, {}, "witch", { witch = { skin = "witch_skin_alt" } })
		Expect.equal(CosmeticLook.skinFor(unowned, "witch"), nil)
		-- Owned item but the monster is not owned.
		local noMonster = profile(
			{ "werewolf" },
			{ "vampire_skin_alt" },
			"werewolf",
			{ vampire = { skin = "vampire_skin_alt" } }
		)
		Expect.equal(CosmeticLook.skinFor(noMonster, "vampire"), nil)
	end,

	["skinFor: a MONSTER_SPECIFIC skin never shows on another monster"] = function()
		-- An Equipped entry that puts a Vampire skin under the Witch (cannot come from equip; the
		-- runtime refuses it anyway).
		local p = profile(
			{ "witch", "vampire" },
			{ "vampire_skin_alt" },
			"witch",
			{ witch = { skin = "vampire_skin_alt" } }
		)
		Expect.equal(CosmeticLook.skinFor(p, "witch"), nil)
		Expect.equal(CosmeticLook.skinAttribute(p, "witch", "witch_default"), "witch_default")
	end,

	["skinFor: only a skin item counts (an emote or a title in the skin slot is ignored)"] = function()
		local p = profile(
			FOUR,
			{ "werewolf_emote_coin", "title_gravedigger" },
			"werewolf",
			{ werewolf = { skin = "werewolf_emote_coin" }, witch = { skin = "title_gravedigger" } }
		)
		Expect.equal(CosmeticLook.skinFor(p, "werewolf"), nil)
		Expect.equal(CosmeticLook.skinFor(p, "witch"), nil)
		local unknown = profile(FOUR, {}, "ghost", { ghost = { skin = "made_up_skin" } })
		Expect.equal(CosmeticLook.skinFor(unknown, "ghost"), nil)
	end,

	["skinFor: a theme piece follows its own fit (Vampire piece only on the Vampire)"] = function()
		local p = profile({ "vampire", "witch" }, { "moonlit_vampire_skin" }, "vampire", {
			vampire = { skin = "moonlit_vampire_skin" },
			witch = { skin = "moonlit_vampire_skin" },
		})
		Expect.equal(CosmeticLook.skinFor(p, "vampire"), "moonlit_vampire_skin")
		Expect.equal(CosmeticLook.skinFor(p, "witch"), nil)
	end,

	-- ---- emote validation (pure) --------------------------------------------------------------

	["checkEmote: owned + equipped + worn monster's is accepted"] = function()
		local p = profile(
			{ "vampire" },
			{ "vampire_emote_coin" },
			"vampire",
			{ vampire = { emote2 = "vampire_emote_coin" } }
		)
		local ok, reason, monster = CosmeticLook.checkEmote(p, "vampire_emote_coin")
		Expect.truthy(ok)
		Expect.equal(reason, nil)
		Expect.equal(monster, "vampire")
		Expect.equal(CosmeticLook.emoteSlotOf(p, "vampire", "vampire_emote_coin"), "emote2")
	end,

	["checkEmote: each refusal has its own stable reason"] = function()
		local equipped = { vampire = { emote1 = "vampire_emote_coin" } }
		local function reason(p: any, id: string): string?
			local ok, why = CosmeticLook.checkEmote(p, id)
			Expect.falsy(ok)
			return why
		end
		local owned = profile({ "vampire" }, { "vampire_emote_coin" }, "vampire", equipped)
		Expect.equal(reason(owned, "nope"), "UNKNOWN_ITEM")
		Expect.equal(reason(owned, "vampire_skin_alt"), "NOT_EMOTE")
		-- unowned item
		Expect.equal(
			reason(profile({ "vampire" }, {}, "vampire", equipped), "vampire_emote_coin"),
			"NOT_OWNED"
		)
		-- owned but not in an emote slot
		Expect.equal(
			reason(
				profile({ "vampire" }, { "vampire_emote_coin" }, "vampire", {}),
				"vampire_emote_coin"
			),
			"NOT_EQUIPPED"
		)
		-- the player wears another monster: a MONSTER_SPECIFIC emote is refused (wrong monster)
		Expect.equal(
			reason(
				profile({ "vampire", "witch" }, { "vampire_emote_coin" }, "witch", equipped),
				"vampire_emote_coin"
			),
			"WRONG_MONSTER"
		)
		-- the worn monster is not owned
		Expect.equal(
			reason(
				profile({ "witch" }, { "vampire_emote_coin" }, "vampire", equipped),
				"vampire_emote_coin"
			),
			"MONSTER_NOT_OWNED"
		)
		-- wearing nothing / an unknown monster
		Expect.equal(
			reason(
				profile({ "vampire" }, { "vampire_emote_coin" }, nil, equipped),
				"vampire_emote_coin"
			),
			"NO_MONSTER"
		)
	end,

	["checkEmote: a universal emote works on every compatible OWNED monster and no other"] = function()
		local def = LaunchCatalog.seed()
		table.insert(
			def.items,
			{
				id = "emote_wave_universal",
				kind = "emote",
				scope = "UNIVERSAL",
				compatibility = { "werewolf", "witch" },
				displayName = "Wave",
				acquisition = { "COINS", "CRATE" },
				coins = 200,
				crateEligible = true,
				art = "PLANNED",
			} :: LaunchCatalog.Item
		)
		Expect.deepEqual(LaunchCatalog.validate(def), {}, "the catalog stays valid")
		local catalog = LaunchCatalog.new(def)
		local function play(monster: string, owned: { string }): (boolean, string?)
			local p = profile(
				owned,
				{ "emote_wave_universal" },
				monster,
				{ [monster] = { emote1 = "emote_wave_universal" } }
			)
			local ok, why = CosmeticLook.checkEmote(p, "emote_wave_universal", catalog)
			return ok, why
		end
		Expect.truthy(play("werewolf", FOUR))
		Expect.truthy(play("witch", FOUR))
		local ok, why = play("ghost", FOUR)
		Expect.falsy(ok)
		Expect.equal(why, "INCOMPATIBLE", "the rig is not proven for the ghost")
		local _, notOwned = play("werewolf", { "witch" })
		Expect.equal(notOwned, "MONSTER_NOT_OWNED")
	end,

	["emoteList: only what checkEmote accepts, in slot order, without duplicates"] = function()
		local p = profile({ "vampire" }, { "vampire_emote_coin", "vampire_skin_alt" }, "vampire", {
			vampire = {
				emote1 = "vampire_emote_coin",
				emote2 = "vampire_emote_coin",
				emote3 = "vampire_skin_alt",
				emote4 = "unknown_item",
			},
		})
		local list = CosmeticLook.emoteList(p)
		Expect.equal(#list, 1)
		Expect.equal(list[1].itemId, "vampire_emote_coin")
		Expect.equal(list[1].name, "Cape Flourish")
		Expect.equal(list[1].slot, "emote1")
		Expect.deepEqual(CosmeticLook.emoteList(profile({ "vampire" }, {}, "vampire", {})), {})
	end,

	-- ---- the real Vampire emote ---------------------------------------------------------------

	["the Vampire's personality emote is the real Cape Flourish, same id, still a Coin crate item"] = function()
		local item = CATALOG.byId["vampire_emote_coin"] :: LaunchCatalog.Item
		Expect.equal(item.displayName, "Cape Flourish")
		Expect.equal(item.kind, "emote")
		Expect.equal(item.scope, "MONSTER_SPECIFIC")
		Expect.equal(item.monsterId, "vampire")
		Expect.equal(item.art, "FINAL", "uploaded under RolaWorks and seen playing in the Hub")
		Expect.truthy(LaunchCatalog.has(item, "COINS"))
		Expect.truthy(LaunchCatalog.has(item, "CRATE"))
		Expect.equal(
			(CATALOG.byId["witch_emote_coin"] :: LaunchCatalog.Item).displayName,
			"Hat-Tip Flourish",
			"every monster has its own real personality emote (uploaded 2026-10-20)"
		)
		Expect.deepEqual(LaunchCatalog.validate(LaunchCatalog.seed()), {})
	end,

	["every client clip belongs to a real catalog emote of the same monster; unuploaded ids play nothing"] = function()
		for _, itemId in EmoteClips.items() do
			local item = CATALOG.byId[itemId] :: LaunchCatalog.Item?
			Expect.truthy(item ~= nil, itemId)
			local def = item :: LaunchCatalog.Item
			Expect.equal(def.kind, "emote", itemId)
			Expect.equal(EmoteClips.CLIPS[itemId].monster, def.monsterId, itemId)
		end
		-- Never an invented id: either empty (not uploaded) or a well-formed asset id.
		for itemId, clip in EmoteClips.CLIPS do
			Expect.truthy(clip.id == "" or EmoteClips.validId(clip.id), itemId)
		end
		Expect.falsy(EmoteClips.validId("rbxassetid://"))
		Expect.falsy(EmoteClips.validId("12345"))
		Expect.falsy(EmoteClips.validId("rbxassetid://12a"))
		Expect.truthy(EmoteClips.validId("rbxassetid://12345"))
		-- An unknown item or another monster's rig never resolves.
		Expect.equal(EmoteClips.get("nope", "vampire"), nil)
		Expect.equal(EmoteClips.get("vampire_emote_coin", "witch"), nil)
	end,

	-- ---- the emote.play intent ----------------------------------------------------------------

	["emote.play payload: exactly one id, nothing else"] = function()
		local ok = Intents.parse("emote.play", { itemId = "vampire_emote_coin" })
		Expect.deepEqual(ok, { itemId = "vampire_emote_coin" })
		Expect.equal(Intents.parse("emote.play", {}), nil, "itemId is required")
		Expect.equal(Intents.parse("emote.play", { itemId = 5 }), nil)
		Expect.equal(Intents.parse("emote.play", { itemId = "" }), nil)
		Expect.equal(Intents.parse("emote.play", { itemId = "../x" }), nil)
		Expect.equal(Intents.parse("emote.play", { itemId = string.rep("a", 65) }), nil)
		Expect.equal(
			Intents.parse("emote.play", { itemId = "vampire_emote_coin", monsterId = "vampire" }),
			nil,
			"a client-chosen monster is an unknown key"
		)
		Expect.equal(
			Intents.parse("emote.play", { itemId = "vampire_emote_coin", userId = 2 }),
			nil
		)
		Expect.equal(Intents.parse("emote.play", "vampire_emote_coin"), nil)
	end,

	["emote.play: flag OFF refuses, flag ON plays on the social body of the worn monster"] = function()
		local off = vampireHub({ flagOn = false })
		Expect.equal(
			off.request(1, "emote.play", { itemId = "vampire_emote_coin" }).code,
			"FEATURE_DISABLED"
		)
		Expect.deepEqual(off.ctx.bodies.emotes, {})
		local hub = vampireHub()
		local result = hub.request(1, "emote.play", { itemId = "vampire_emote_coin" })
		Expect.truthy(result.ok, tostring(result.code))
		Expect.equal(result.data.monsterId, "vampire")
		Expect.deepEqual(
			hub.ctx.bodies.emotes,
			{ { userId = 1, monster = "vampire", itemId = "vampire_emote_coin" } }
		)
	end,

	["emote.play: a malformed payload never reaches the handler"] = function()
		local hub = vampireHub()
		local bad = hub.request(1, "emote.play", { itemId = "vampire_emote_coin", monster = "x" })
		Expect.falsy(bad.ok)
		Expect.equal(bad.code, "REQUEST_INVALID")
		Expect.deepEqual(hub.ctx.bodies.emotes, {})
	end,

	["emote.play: unowned, unequipped, unknown, not-an-emote and wrong-monster are refused with their own code"] = function()
		-- unowned (equipped entry without the item)
		local unowned = Fakes.platform({ role = "Hub", flags = { launchStore = true } })
		unowned.join(1, function(live)
			live.Inventory.Monsters.vampire = true
			live.Loadout.Monster = "vampire"
			live.Store.Equipped.vampire = { emote1 = "vampire_emote_coin" }
		end)
		Expect.equal(
			unowned.request(1, "emote.play", { itemId = "vampire_emote_coin" }).code,
			"COSMETIC_NOT_OWNED"
		)
		-- owned, not equipped
		local loose = vampireHub({ equipEmote = false })
		Expect.equal(
			loose.request(1, "emote.play", { itemId = "vampire_emote_coin" }).code,
			"COSMETIC_NOT_EQUIPPED"
		)
		-- unknown item, and an item that is not an emote
		local hub = vampireHub()
		Expect.equal(
			hub.request(1, "emote.play", { itemId = "no_such_item" }).code,
			"COSMETIC_INVALID"
		)
		Expect.equal(
			hub.request(1, "emote.play", { itemId = "vampire_skin_alt" }).code,
			"COSMETIC_INVALID"
		)
		-- the player wears a different monster than the emote's
		local wrong = vampireHub({ monster = "witch" })
		local refused = wrong.request(1, "emote.play", { itemId = "vampire_emote_coin" })
		Expect.falsy(refused.ok)
		Expect.equal(refused.code, "COSMETIC_INVALID")
		Expect.equal(refused.data.reason, "WRONG_MONSTER")
		for _, rig in { off = unowned, loose = loose, hub = hub, wrong = wrong } do
			Expect.deepEqual(rig.ctx.bodies.emotes, {}, "nothing was played")
		end
	end,

	["emote.play: only while social: never enrolled in a round, never on another place role"] = function()
		local hub = vampireHub()
		for _, state in { "loadout", "ready", "playing", "postmatch" } do
			hub.ctx.clock.advance(30)
			hub.server.casualHost = stateHost(state)
			Expect.equal(
				hub.request(1, "emote.play", { itemId = "vampire_emote_coin" }).code,
				"MATCH_IN_PROGRESS",
				state
			)
			local action = hub.request(1, "query.hub").data.actions["emote.play"]
			Expect.falsy(action.enabled, state)
			Expect.equal(action.code, "MATCH_IN_PROGRESS", state)
		end
		Expect.deepEqual(hub.ctx.bodies.emotes, {})
		for _, state in { "social", "queued" } do
			hub.ctx.clock.advance(30)
			hub.server.casualHost = stateHost(state)
			Expect.truthy(hub.request(1, "emote.play", { itemId = "vampire_emote_coin" }).ok, state)
		end
		-- No intent outside a Hub (a Match server's players are never social).
		local match = Fakes.platform({ role = "Match", flags = { launchStore = true } })
		match.join(1)
		local result = match.request(1, "emote.play", { itemId = "vampire_emote_coin" })
		Expect.falsy(result.ok)
		Expect.equal(match.ctx.bodies.emotes[1], nil)
	end,

	["emote.play: a player without a social body gets nothing (a gameplay actor never emotes)"] = function()
		local hub = vampireHub()
		hub.ctx.bodies.social[1] = false
		local result = hub.request(1, "emote.play", { itemId = "vampire_emote_coin" })
		Expect.falsy(result.ok)
		Expect.equal(result.code, "NOT_AVAILABLE_HERE")
		Expect.deepEqual(hub.ctx.bodies.emotes, {})
	end,

	["emote.play: a per-player cooldown on top of the gateway bucket"] = function()
		local hub = vampireHub()
		Expect.truthy(hub.request(1, "emote.play", { itemId = "vampire_emote_coin" }).ok)
		hub.ctx.clock.advance(0.5)
		local early = hub.request(1, "emote.play", { itemId = "vampire_emote_coin" })
		Expect.falsy(early.ok)
		Expect.equal(early.code, "RATE_LIMITED")
		Expect.equal(#hub.ctx.bodies.emotes, 1)
		hub.ctx.clock.advance(CosmeticLook.EMOTE_COOLDOWN)
		Expect.truthy(hub.request(1, "emote.play", { itemId = "vampire_emote_coin" }).ok)
		Expect.equal(#hub.ctx.bodies.emotes, 2)
		-- Spam runs the gateway's own bucket dry.
		local limited = 0
		for _ = 1, 12 do
			hub.ctx.clock.advance(CosmeticLook.EMOTE_COOLDOWN)
			local again = hub.request(1, "emote.play", { itemId = "vampire_emote_coin" })
			if again.code == "RATE_LIMITED" then
				limited += 1
			end
		end
		Expect.truthy(limited > 0, "the emote bucket paces a flood")
	end,

	["emote.play: the Locker view lists the playable emote and the action state"] = function()
		local hub = vampireHub()
		local view = hub.request(1, "query.hub").data
		Expect.equal(#view.locker.emotes, 1)
		Expect.equal(view.locker.emotes[1].itemId, "vampire_emote_coin")
		Expect.equal(view.locker.emotes[1].name, "Cape Flourish")
		Expect.truthy(view.actions["emote.play"].enabled)
		local off = vampireHub({ flagOn = false })
		local offView = off.request(1, "query.hub").data
		Expect.falsy(offView.actions["emote.play"].enabled)
		Expect.equal(offView.actions["emote.play"].code, "FEATURE_DISABLED")
		local none = vampireHub({ equipEmote = false }).request(1, "query.hub").data
		Expect.equal(#none.locker.emotes, 0)
	end,

	["every emote refusal reason maps to a real client code"] = function()
		for _, reason in
			{
				"UNKNOWN_ITEM",
				"NOT_EMOTE",
				"NO_MONSTER",
				"MONSTER_NOT_OWNED",
				"WRONG_MONSTER",
				"INCOMPATIBLE",
				"NOT_OWNED",
				"NOT_EQUIPPED",
			}
		do
			Expect.truthy(ErrorCodes.isCode(ErrorCodes.fromReason("emote", reason)), reason)
		end
	end,

	-- ---- the body wears the verified skin ------------------------------------------------------

	["store.equip skin: the social body wears the cosmetic skin at once; clearing returns the default"] = function()
		local hub, p = vampireHub()
		local result = hub.request(
			1,
			"store.equip",
			{ slot = "skin", itemId = "vampire_skin_alt", monsterId = "vampire" }
		)
		Expect.truthy(result.ok, tostring(result.code))
		Expect.equal(p.Store.Equipped.vampire.skin, "vampire_skin_alt")
		Expect.deepEqual(
			hub.ctx.bodies.worn,
			{ { userId = 1, monster = "vampire", skin = "vampire_skin_alt" } }
		)
		hub.ctx.clock.advance(30)
		Expect.truthy(hub.request(1, "store.equip", { slot = "skin", monsterId = "vampire" }).ok)
		Expect.equal(hub.ctx.bodies.worn[2].skin, "vampire_default")
	end,

	["store.equip skin: an unowned or wrong-monster skin is refused and never worn"] = function()
		local hub, p = vampireHub()
		-- unowned
		local unowned = hub.request(
			1,
			"store.equip",
			{ slot = "skin", itemId = "vampire_skin_premium", monsterId = "vampire" }
		)
		Expect.falsy(unowned.ok)
		Expect.equal(unowned.code, "COSMETIC_NOT_OWNED")
		-- another monster's skin on this monster
		p.Inventory.Cosmetics.witch_skin_alt = true
		hub.ctx.clock.advance(30)
		local wrong = hub.request(
			1,
			"store.equip",
			{ slot = "skin", itemId = "witch_skin_alt", monsterId = "vampire" }
		)
		Expect.falsy(wrong.ok)
		Expect.equal(wrong.code, "COSMETIC_INVALID")
		Expect.equal(p.Store.Equipped.vampire.skin, nil)
		Expect.deepEqual(hub.ctx.bodies.worn, {})
	end,

	["store.equip skin for a monster you are not wearing changes no body"] = function()
		local hub, p = vampireHub()
		p.Inventory.Cosmetics.witch_skin_alt = true
		p.Inventory.Monsters.witch = true
		local result = hub.request(
			1,
			"store.equip",
			{ slot = "skin", itemId = "witch_skin_alt", monsterId = "witch" }
		)
		Expect.truthy(result.ok, tostring(result.code))
		Expect.deepEqual(hub.ctx.bodies.worn, {})
	end,

	["loadout.save: the body wears the equipped cosmetic skin of the newly chosen monster"] = function()
		local hub, p = vampireHub()
		p.Store.Equipped.witch = { skin = "witch_skin_alt" }
		p.Inventory.Cosmetics.witch_skin_alt = true
		local result = hub.request(1, "loadout.save", {
			monster = "witch",
			attack = "hex_gust",
			skin = "witch_default",
		})
		Expect.truthy(result.ok, tostring(result.code))
		Expect.equal(p.Loadout.Skin, "witch_default", "the saved loadout keeps the default skin")
		Expect.deepEqual(
			hub.ctx.bodies.worn,
			{ { userId = 1, monster = "witch", skin = "witch_skin_alt" } }
		)
	end,
}
