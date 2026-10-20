--!strict
-- The forty Monster Mastery clips (Catalog/MasteryArt, the ONE registry; assets/skin_manifests/mastery_clips_upload.json lists the
-- uploaded ids): candle 2 emote, 5 result pose, 6 social idle and 9 READY animation for each of the ten monsters. Every one
-- resolves to its own monster and role, the catalog rung is FINAL, the rungs are EARNED ONLY (never sold, rolled, bundled or
-- on a pass), equip is refused until the candle is lit AND claimed, and the server publishes only the verified, own-monster,
-- owned and equipped clip for the clients to play.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Presentation = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Presentation
local Expect = require(script.Parent.Expect)

local BundleCatalog = require(Shared.Catalog.BundleCatalog)
local CosmeticLook = require(Shared.Meta.CosmeticLook)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local Crate = require(Shared.Meta.Crate)
local EmoteClips = require(Presentation.EmoteClips)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local LaunchStore = require(Shared.Meta.LaunchStore)
local MasteryArt = require(Shared.Catalog.MasteryArt)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

local CATALOG = LaunchCatalog.DEFAULT
local MONSTERS = LaunchCatalog.monsterIds()

-- suffix, candle, catalog kind, MasteryArt role, equip slot
local RUNGS = {
	{ suffix = "emote_mastery", candle = 2, kind = "emote", role = "emote", slot = "emote1" },
	{
		suffix = "pose_mastery",
		candle = 5,
		kind = "resultPose",
		role = "result",
		slot = "resultPose",
	},
	{
		suffix = "idle_mastery",
		candle = 6,
		kind = "socialIdle",
		role = "idle",
		slot = "socialIdle",
	},
	{
		suffix = "ready_mastery",
		candle = 9,
		kind = "readyAnim",
		role = "ready",
		slot = "readyAnim",
	},
	{
		suffix = "pose_mastered",
		candle = 10,
		kind = "resultPose",
		role = "result",
		slot = "resultPose",
	},
}

local function profileFor(monsterId: string, xp: number): any
	local p: any = ProfileSchema.default()
	p.Inventory.Monsters[monsterId] = true
	p.MonsterMastery[monsterId] = { XP = xp, Level = 10, Claimed = {} }
	p.Loadout.Monster = monsterId
	return p
end

return {
	["all forty clips resolve, each to its own monster and role"] = function()
		Expect.equal(#MasteryArt.itemIds(), 50)
		Expect.equal(#MONSTERS, 10)
		for _, monsterId in MONSTERS do
			for _, rung in RUNGS do
				local itemId = monsterId .. "_" .. rung.suffix
				local clip = MasteryArt.clip(itemId)
				Expect.truthy(clip ~= nil, itemId)
				local art = clip :: MasteryArt.ClipArt
				Expect.equal(art.monster, monsterId, itemId)
				Expect.equal(art.role, rung.role, itemId)
				Expect.equal(MasteryArt.KIND_OF_ROLE[art.role], rung.kind, itemId)
				Expect.truthy(MasteryArt.validId(art.id), itemId)
				Expect.truthy(MasteryArt.playableClip(itemId) ~= nil, itemId)
				Expect.equal(art.loop, art.role ~= "emote", itemId .. ": only the emote plays once")
				Expect.truthy(art.seconds > 1 and art.seconds < 10, itemId)
				-- it resolves for its own rig and role only
				Expect.truthy(MasteryArt.forRole(itemId, monsterId, art.role) ~= nil, itemId)
				for _, other in MONSTERS do
					if other ~= monsterId then
						Expect.equal(MasteryArt.forRole(itemId, other, art.role), nil, itemId)
					end
				end
				for _, other in RUNGS do
					if other.role ~= rung.role then
						Expect.equal(
							MasteryArt.forRole(itemId, monsterId, other.role :: any),
							nil,
							itemId
						)
					end
				end
			end
		end
		Expect.deepEqual(MasteryArt.pending(), {})
		Expect.falsy(MasteryArt.validId(""))
		Expect.falsy(MasteryArt.validId("rbxassetid://0"))
		Expect.falsy(MasteryArt.validId("rbxassetid://12a"))
		Expect.equal(MasteryArt.playableClip("witch_stamp"), nil)
	end,

	["no id is shared between two clips and none is a pass clip"] = function()
		local seen: { [string]: string } = {}
		for itemId, clip in MasteryArt.CLIPS do
			Expect.equal(seen[clip.id], nil, itemId .. " repeats " .. tostring(seen[clip.id]))
			seen[clip.id] = itemId
		end
		for itemId, clip in require(Shared.Catalog.PassArt).CLIPS do
			Expect.equal(seen[clip.id], nil, itemId)
		end
	end,

	["the four rungs are FINAL and finished for every monster"] = function()
		for _, monsterId in MONSTERS do
			for _, rung in RUNGS do
				local item = CATALOG.byId[monsterId .. "_" .. rung.suffix] :: any
				Expect.truthy(item ~= nil, monsterId)
				Expect.equal(item.art, "FINAL", item.id)
				Expect.truthy(CosmeticReadiness.isFinished(item), item.id)
				Expect.equal(item.kind, rung.kind, item.id)
				Expect.equal(item.candle, rung.candle, item.id)
				Expect.equal(item.monsterId, monsterId, item.id)
			end
		end
		-- the candle-10 MASTERED skin is a finished texture finish too (not a clip)
		Expect.equal((CATALOG.byId.witch_skin_mastered :: any).art, "FINAL")
	end,

	["they are earned only: no price, crate, bundle, shop or pass"] = function()
		local mastery: { [string]: boolean } = {}
		for _, monsterId in MONSTERS do
			for _, rung in RUNGS do
				local item = CATALOG.byId[monsterId .. "_" .. rung.suffix] :: any
				mastery[item.id] = true
				Expect.deepEqual(item.acquisition, { "MASTERY" }, item.id)
				Expect.equal(item.coins, nil, item.id)
				Expect.equal(item.robux, nil, item.id)
				Expect.falsy(item.crateEligible, item.id)
				Expect.equal(item.scope, "MONSTER_SPECIFIC", item.id)
				Expect.equal(LaunchStore.coinPrice(item), nil, item.id)
			end
		end
		for _, monsterId in MONSTERS do
			local owned: { [string]: boolean } = {}
			for _, item in CATALOG.items do
				owned[item.id] = false
			end
			local facts = { ownedMonsters = { [monsterId] = true }, ownedItems = owned }
			for _, selection in
				{
					{ crateType = "curio" },
					{ crateType = "monster", monsterId = monsterId },
					{ crateType = "parcel" },
				}
			do
				local unowned, ownedPool = Crate.pools(facts, CATALOG, selection)
				for _, pool in { unowned, ownedPool } do
					for _, item in pool do
						Expect.falsy(mastery[item.id], item.id .. " rolled")
					end
				end
			end
		end
		for _, bundle in BundleCatalog.BUNDLES do
			for _, id in bundle.items do
				Expect.falsy(mastery[id], id .. " is in bundle " .. bundle.id)
			end
		end
		-- not buyable from the shop view of a rich player who owns every monster
		local rich: any = ProfileSchema.default()
		rich.Wallet.Coins = 1000000
		for _, monsterId in MONSTERS do
			rich.Inventory.Monsters[monsterId] = true
		end
		local shelf = {}
		for _, row in (LaunchStore.view(rich, CATALOG) :: any).items do
			shelf[row.id] = row
		end
		for id in mastery do
			Expect.falsy(shelf[id].canBuy, id)
			Expect.equal(shelf[id].coins, nil, id)
			Expect.equal(
				LaunchStore.buyCosmetic(rich, CATALOG, "req-" .. id, id, 1).reason,
				"NOT_FOR_SALE",
				id
			)
			Expect.falsy(rich.Inventory.Cosmetics[id], id)
		end
	end,

	["the shop shelves a Mastery clip only once it is claimed, with no buy ticket"] = function()
		local ShopCosmeticsView = require(Shared.UX.ShopCosmeticsView)
		local ShopSceneView = require(Shared.UX.ShopSceneView)
		local p = profileFor("vampire", 100000)
		p.Progression.Level = 5
		local hub = { store = { preview = true, coins = true }, profile = { coins = 1000 } }
		local function shelf(): ShopSceneView.View
			return ShopSceneView.build(
				hub,
				{ vampire = true, catalog = LaunchStore.view(p, CATALOG) }
			)
		end
		for _, id in { "vampire_emote_mastery", "vampire_ready_mastery", "vampire_pose_mastery" } do
			Expect.equal(ShopCosmeticsView.find(shelf().cosmetics, id), nil, id .. " unclaimed")
		end
		Expect.truthy(LaunchStore.claimMastery(p, CATALOG, "vampire", 2, 10).ok)
		Expect.truthy(LaunchStore.claimMastery(p, CATALOG, "vampire", 9, 10).ok)
		for _, id in { "vampire_emote_mastery", "vampire_ready_mastery" } do
			local entry = ShopCosmeticsView.find(shelf().cosmetics, id)
			Expect.truthy(entry ~= nil, id .. " claimed")
			Expect.equal((entry :: ShopCosmeticsView.Entry).acquire, "MASTERY", id)
			-- owned: the only ticket is EQUIP, never a buy
			local ticket =
				ShopCosmeticsView.ticket(entry :: ShopCosmeticsView.Entry, ShopCosmeticsView.idle())
			Expect.equal(ticket and (ticket :: any).action, "equip", id)
			Expect.falsy((entry :: ShopCosmeticsView.Entry).canBuy, id)
		end
		Expect.equal(ShopCosmeticsView.find(shelf().cosmetics, "vampire_pose_mastery"), nil)
	end,

	["equip is refused until the candle is lit and claimed, then allowed on its own monster only"] = function()
		for _, monsterId in MONSTERS do
			local other = if monsterId == "witch" then "ghost" else "witch"
			for _, rung in RUNGS do
				local itemId = monsterId .. "_" .. rung.suffix
				-- candle not lit
				local p = profileFor(monsterId, 0)
				p.Inventory.Monsters[other] = true
				Expect.equal(
					LaunchStore.equip(p, CATALOG, rung.slot, itemId, monsterId).reason,
					"MASTERY_NOT_EARNED",
					itemId
				)
				-- lit but not claimed
				p.MonsterMastery[monsterId].XP = 100000
				Expect.equal(
					LaunchStore.equip(p, CATALOG, rung.slot, itemId, monsterId).reason,
					"NOT_OWNED",
					itemId
				)
				-- claimed: equips on its own monster, never on another
				Expect.truthy(
					LaunchStore.claimMastery(p, CATALOG, monsterId, rung.candle, 10).ok,
					itemId
				)
				Expect.truthy(
					LaunchStore.equip(p, CATALOG, rung.slot, itemId, monsterId).ok,
					itemId
				)
				Expect.falsy(LaunchStore.equip(p, CATALOG, rung.slot, itemId, other).ok, itemId)
			end
		end
	end,

	["the Mastery emote reaches the emote wheel only for its own monster, owned and equipped"] = function()
		for _, monsterId in MONSTERS do
			local itemId = monsterId .. "_emote_mastery"
			local clip = EmoteClips.get(itemId, monsterId)
			Expect.truthy(clip ~= nil, itemId)
			Expect.equal(
				(clip :: EmoteClips.Clip).id,
				(MasteryArt.clip(itemId) :: MasteryArt.ClipArt).id
			)
			Expect.equal(
				EmoteClips.get(itemId, if monsterId == "witch" then "ghost" else "witch"),
				nil
			)
			-- the server's whole emote.play check: refused until claimed AND equipped
			local p = profileFor(monsterId, 100000)
			Expect.falsy((CosmeticLook.checkEmote(p, itemId)), "not claimed")
			Expect.truthy(LaunchStore.claimMastery(p, CATALOG, monsterId, 2, 10).ok)
			local ok, reason = CosmeticLook.checkEmote(p, itemId)
			Expect.falsy(ok)
			Expect.equal(reason, "NOT_EQUIPPED")
			Expect.truthy(LaunchStore.equip(p, CATALOG, "emote1", itemId, monsterId).ok)
			Expect.truthy((CosmeticLook.checkEmote(p, itemId)))
		end
		-- the other three roles are not wheel clips
		Expect.equal(EmoteClips.CLIPS.witch_pose_mastery, nil)
		Expect.equal(EmoteClips.CLIPS.witch_idle_mastery, nil)
		Expect.equal(EmoteClips.CLIPS.witch_ready_mastery, nil)
	end,

	["READY, result pose and social idle resolve by role on the right rig only"] = function()
		for _, monsterId in MONSTERS do
			local other = if monsterId == "witch" then "ghost" else "witch"
			for _, rung in RUNGS do
				if rung.role == "emote" then
					continue
				end
				local itemId = monsterId .. "_" .. rung.suffix
				local clip = EmoteClips.roleClip(itemId, monsterId, rung.role :: any)
				Expect.truthy(clip ~= nil, itemId)
				Expect.equal(
					(clip :: EmoteClips.Clip).id,
					(MasteryArt.clip(itemId) :: MasteryArt.ClipArt).id
				)
				Expect.equal(EmoteClips.roleClip(itemId, other, rung.role :: any), nil, itemId)
				Expect.equal(EmoteClips.roleClip(itemId, monsterId, "emote"), nil, itemId)
			end
		end
		Expect.equal(EmoteClips.roleClip(nil, "witch", "ready"), nil)
		Expect.equal(EmoteClips.roleClip("nonsense", "witch", "idle"), nil)
	end,

	["the server publishes a clip only when claimed, equipped and the monster's own"] = function()
		for _, monsterId in MONSTERS do
			local p = profileFor(monsterId, 100000)
			-- nothing equipped: nothing published
			Expect.deepEqual(CosmeticLook.clipsOf(p), {})
			for _, rung in RUNGS do
				if rung.role == "emote" then
					continue
				end
				local itemId = monsterId .. "_" .. rung.suffix
				local kind = rung.kind :: CosmeticLook.ClipKind
				-- a tampered Equipped entry for an unclaimed rung never shows
				p.Store.Equipped[monsterId] = { [rung.slot] = itemId }
				Expect.equal(CosmeticLook.clipFor(p, monsterId, kind), nil, itemId .. " unclaimed")
				Expect.truthy(LaunchStore.claimMastery(p, CATALOG, monsterId, rung.candle, 10).ok)
				Expect.truthy(
					LaunchStore.equip(p, CATALOG, rung.slot, itemId, monsterId).ok,
					itemId
				)
				Expect.equal(CosmeticLook.clipFor(p, monsterId, kind), itemId, itemId)
				-- another monster's rung in the slot, or junk: nothing
				local other = if monsterId == "witch" then "ghost" else "witch"
				p.Store.Equipped[monsterId] = { [rung.slot] = other .. "_" .. rung.suffix }
				Expect.equal(CosmeticLook.clipFor(p, monsterId, kind), nil)
				p.Store.Equipped[monsterId] = { [rung.slot] = 7 }
				Expect.equal(CosmeticLook.clipFor(p, monsterId, kind), nil)
				-- revoked: nothing
				p.Store.Equipped[monsterId] = { [rung.slot] = itemId }
				p.Inventory.Cosmetics[itemId] = nil
				Expect.equal(CosmeticLook.clipFor(p, monsterId, kind), nil)
				p.Inventory.Cosmetics[itemId] = true
			end
			-- all three together, for the monster that is worn
			p.Store.Equipped[monsterId] = {
				socialIdle = monsterId .. "_idle_mastery",
				readyAnim = monsterId .. "_ready_mastery",
				resultPose = monsterId .. "_pose_mastery",
			}
			Expect.deepEqual(CosmeticLook.clipsOf(p), {
				socialIdle = monsterId .. "_idle_mastery",
				readyAnim = monsterId .. "_ready_mastery",
				resultPose = monsterId .. "_pose_mastery",
			})
			-- wearing another monster publishes nothing of this one's
			p.Loadout.Monster = if monsterId == "witch" then "ghost" else "witch"
			Expect.deepEqual(CosmeticLook.clipsOf(p), {})
		end
	end,

	["the published clips land on the Player attributes the clients read, and clear with nil"] = function()
		local attributes: { [string]: any } = {}
		local host = {
			SetAttribute = function(_self: any, name: string, value: any)
				attributes[name] = value
			end,
		}
		CosmeticLook.applyClips(host, {
			socialIdle = "ghost_idle_mastery",
			readyAnim = "ghost_ready_mastery",
			resultPose = nil,
		})
		Expect.equal(attributes[MasteryArt.CLIP_ATTRIBUTES.socialIdle], "ghost_idle_mastery")
		Expect.equal(attributes[MasteryArt.CLIP_ATTRIBUTES.readyAnim], "ghost_ready_mastery")
		Expect.equal(attributes[MasteryArt.CLIP_ATTRIBUTES.resultPose], nil)
		CosmeticLook.applyClips(host, {})
		Expect.equal(attributes[MasteryArt.CLIP_ATTRIBUTES.socialIdle], nil)
		Expect.equal(attributes[MasteryArt.CLIP_ATTRIBUTES.readyAnim], nil)
	end,
}
