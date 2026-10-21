--!strict
-- How an owned + equipped cosmetic shows up on a monster's body (docs/design/CRATE_AND_COSMETICS_RULES.md).
-- Pure and server-authoritative: the server reads the PROFILE (never a client claim), runs the same
-- scope rules the Locker equip used (LaunchCatalog.canEquip), and publishes only what it re-verified.
--
--   Skins   `skinFor` answers the equipped catalog skin item id (e.g. "vampire_skin_alt") only when the
--           item is a skin, is owned, and fits the monster (a MONSTER_SPECIFIC skin only its own
--           monster; a universal one only a compatible owned monster). The server publishes that id as
--           the actor's `skn` attribute; the client maps it to a template in
--           ReplicatedStorage.MonsterSkins with Catalog/SkinTemplates.templateName and falls back to
--           the monster's default skin when the template does not exist (the art lands later).
--   Ability VFX  `vfxFor` answers the equipped Mastery ability-VFX item id (candle 8) only when it is
--           owned, is this monster's own and its recolour exists; the server publishes it as the
--           actor's `mvx` attribute and the client (Presentation/MasteryVfx) re-derives the look.
--   Emotes  `checkEmote` is the whole `emote.play` validation: a real emote item, owned, usable by the
--           monster the player wears, and EQUIPPED in one of that monster's emote slots.
--
-- A cosmetic never changes the hull, a number or a timing (rules doc §5): this module only picks ids.

local Shared = script.Parent.Parent
local GamePassEntitlements = require(Shared.Entitlements.GamePassEntitlements)
local CosmeticReadiness = require(Shared.Catalog.CosmeticReadiness)
local LaunchCatalog = require(Shared.Catalog.LaunchCatalog)
local CollectionArt = require(Shared.Catalog.CollectionArt)
local MasteryArt = require(Shared.Catalog.MasteryArt)
local MasteryVfx = require(Shared.Catalog.MasteryVfx)
local PassArt = require(Shared.Catalog.PassArt)
local LaunchStore = require(Shared.Meta.LaunchStore)
local ProfileSchema = require(Shared.Profile.ProfileSchema)

type Profile = ProfileSchema.Profile
export type ClipKind = "socialIdle" | "readyAnim" | "resultPose"

-- Why an emote is refused (stable strings; Platform/ErrorCodes maps them, domain "emote").
export type EmoteReason =
	"UNKNOWN_ITEM"
	| "NOT_EMOTE"
	| "NO_MONSTER"
	| "MONSTER_NOT_OWNED"
	| "WRONG_MONSTER"
	| "INCOMPATIBLE"
	| "NOT_OWNED"
	| "NOT_EQUIPPED"

local CosmeticLook = {}

-- The per-monster emote slots, in order (LaunchCatalog.MONSTER_SLOTS). The first four are free;
-- emote5 and emote6 are Emote Wheel+ slots, so every reader here takes the player's `emoteSlots`
-- limit (Entitlements/GamePassEntitlements, default: the base four) and ignores slots beyond it.
CosmeticLook.EMOTE_SLOTS = GamePassEntitlements.EMOTE_SLOT_NAMES

-- Minimum seconds between two emotes of one player (server-enforced; also shorter than every clip
-- would be pointless, so a clip may not be restarted while it is still playing).
CosmeticLook.EMOTE_COOLDOWN = 1.5

-- The equipped catalog skin item to show on `monsterId`, or nil (wear the default skin). Re-checks
-- everything: a stale or tampered Equipped entry never shows.
function CosmeticLook.skinFor(
	profile: Profile,
	monsterId: string,
	catalog: LaunchCatalog.Catalog?
): string?
	local book = catalog or LaunchCatalog.DEFAULT
	local equipped = profile.Store.Equipped[monsterId]
	local itemId = if equipped then (equipped :: any).skin else nil
	if typeof(itemId) ~= "string" then
		return nil
	end
	local item = book.byId[itemId]
	if not item or item.kind ~= "skin" then
		return nil
	end
	local fits = LaunchCatalog.canEquip(item, monsterId, LaunchStore.ownedFacts(profile))
	if not fits or not LaunchStore.ownsItem(profile, itemId) then
		return nil
	end
	return itemId
end

-- The equipped Mastery ability-VFX item id to publish as `mvx` for `monsterId`, or nil (the
-- standard effect). Re-checks everything: the slot holds an abilityVfx item that is this monster's
-- own candle-8 reward (Catalog/MasteryVfx), finished, fits, and is owned (earned: Mastery is the
-- only way to own it). A stale, foreign or tampered Equipped entry never shows.
function CosmeticLook.vfxFor(
	profile: Profile,
	monsterId: string,
	catalog: LaunchCatalog.Catalog?
): string?
	local book = catalog or LaunchCatalog.DEFAULT
	local equipped = profile.Store.Equipped[monsterId]
	local itemId = if equipped then (equipped :: any).abilityVfx else nil
	if typeof(itemId) ~= "string" or MasteryVfx.forItem(itemId, monsterId) == nil then
		return nil
	end
	local item = book.byId[itemId]
	if not item or item.kind ~= "abilityVfx" or not CosmeticReadiness.isFinished(item) then
		return nil
	end
	local fits = LaunchCatalog.canEquip(item, monsterId, LaunchStore.ownedFacts(profile))
	if not fits or not LaunchStore.ownsItem(profile, itemId) then
		return nil
	end
	return itemId
end

-- The equipped animation cosmetic of `kind` (socialIdle, readyAnim, resultPose) to publish for `monsterId`, or nil
-- (the monster's own clip plays). Re-checks everything: the slot holds an item of that kind with a registered, well-formed
-- clip for THIS monster (Catalog/MasteryArt, or Catalog/PassArt for the pass READY / result pieces), it is finished, fits
-- and is owned (a Mastery reward: lit AND claimed, since only the claim grants it). A stale, foreign or tampered Equipped
-- entry never shows.
function CosmeticLook.clipFor(
	profile: Profile,
	monsterId: string,
	kind: ClipKind,
	catalog: LaunchCatalog.Catalog?
): string?
	local book = catalog or LaunchCatalog.DEFAULT
	local equipped = profile.Store.Equipped[monsterId]
	local itemId = if equipped then (equipped :: any)[kind] else nil
	if typeof(itemId) ~= "string" then
		return nil
	end
	local item = book.byId[itemId]
	if not item or item.kind ~= kind or item.monsterId ~= monsterId then
		return nil
	end
	local role: MasteryArt.ClipRole = if kind == "readyAnim"
		then "ready"
		elseif kind == "resultPose" then "result"
		else "idle"
	local registered = MasteryArt.forRole(itemId, monsterId, role) ~= nil
		or CollectionArt.forRole(itemId, monsterId, role) ~= nil
	if not registered then
		local pass = PassArt.playableClip(itemId)
		registered = pass ~= nil
			and pass.monster == monsterId
			and (
				kind == "readyAnim" and pass.role == "ready"
				or kind == "resultPose" and pass.role == "result"
			)
	end
	if not registered or not CosmeticReadiness.isFinished(item) then
		return nil
	end
	local fits = LaunchCatalog.canEquip(item, monsterId, LaunchStore.ownedFacts(profile))
	if not fits or not LaunchStore.ownsItem(profile, itemId) then
		return nil
	end
	return itemId
end

-- The three animation cosmetics the server publishes on the player for the monster they WEAR (their saved loadout, never a
-- client claim): the Hub social idle, the READY animation and the result pose. nil entries mean "play the monster's own".
function CosmeticLook.clipsOf(
	profile: Profile,
	catalog: LaunchCatalog.Catalog?
): { socialIdle: string?, readyAnim: string?, resultPose: string? }
	local monsterId = profile.Loadout.Monster
	if typeof(monsterId) ~= "string" then
		return {}
	end
	return {
		socialIdle = CosmeticLook.clipFor(profile, monsterId, "socialIdle", catalog),
		readyAnim = CosmeticLook.clipFor(profile, monsterId, "readyAnim", catalog),
		resultPose = CosmeticLook.clipFor(profile, monsterId, "resultPose", catalog),
	}
end

-- The player attributes the three are published under (replicated; the client re-derives the clip from the registries and only
-- plays it on the matching monster's rig).
CosmeticLook.CLIP_ATTRIBUTES = MasteryArt.CLIP_ATTRIBUTES

-- Writes the verified clips onto `host` (a Player; a table with SetAttribute in the specs). A nil clears the attribute.
function CosmeticLook.applyClips(
	host: any,
	clips: { socialIdle: string?, readyAnim: string?, resultPose: string? }
)
	host:SetAttribute(CosmeticLook.CLIP_ATTRIBUTES.socialIdle, clips.socialIdle)
	host:SetAttribute(CosmeticLook.CLIP_ATTRIBUTES.readyAnim, clips.readyAnim)
	host:SetAttribute(CosmeticLook.CLIP_ATTRIBUTES.resultPose, clips.resultPose)
end

-- The `skn` value to publish: the verified cosmetic skin, else the loadout's own (default) skin.
function CosmeticLook.skinAttribute(
	profile: Profile,
	monsterId: string,
	defaultSkin: string,
	catalog: LaunchCatalog.Catalog?
): string
	return CosmeticLook.skinFor(profile, monsterId, catalog) or defaultSkin
end

-- The emote slot holding `itemId` for `monsterId`, if any.
function CosmeticLook.emoteSlotOf(
	profile: Profile,
	monsterId: string,
	itemId: string,
	emoteSlots: number?
): string?
	local equipped = profile.Store.Equipped[monsterId]
	if not equipped then
		return nil
	end
	local limit = emoteSlots or GamePassEntitlements.BASE.emoteSlots
	for index, slot in CosmeticLook.EMOTE_SLOTS do
		if index > limit then
			break
		end
		if (equipped :: any)[slot] == itemId then
			return slot
		end
	end
	return nil
end

-- The emotes the player can play right now, for the Locker: every item equipped in an emote slot of
-- the monster they wear that passes the full `checkEmote`, in slot order, without duplicates.
-- Display data only (the server re-checks every play).
function CosmeticLook.emoteList(
	profile: Profile,
	catalog: LaunchCatalog.Catalog?,
	emoteSlots: number?
): { { slot: string, itemId: string, name: string } }
	local book = catalog or LaunchCatalog.DEFAULT
	local limit = emoteSlots or GamePassEntitlements.BASE.emoteSlots
	local out = {}
	local monsterId = profile.Loadout.Monster
	local equipped = if typeof(monsterId) == "string"
		then profile.Store.Equipped[monsterId]
		else nil
	if not equipped then
		return out
	end
	local seen: { [string]: boolean } = {}
	for index, slot in CosmeticLook.EMOTE_SLOTS do
		if index > limit then
			break
		end
		local itemId = (equipped :: any)[slot]
		if typeof(itemId) == "string" and not seen[itemId] then
			seen[itemId] = true
			if CosmeticLook.checkEmote(profile, itemId, book, limit) then
				local item = book.byId[itemId] :: LaunchCatalog.Item
				table.insert(out, { slot = slot, itemId = itemId, name = item.displayName })
			end
		end
	end
	return out
end

-- The whole `emote.play` validation against the profile (the monster is the one the player
-- wears, `profile.Loadout.Monster`; never a client claim). Returns ok, a reason, and that monster.
function CosmeticLook.checkEmote(
	profile: Profile,
	itemId: string,
	catalog: LaunchCatalog.Catalog?,
	emoteSlots: number?
): (boolean, EmoteReason?, string?)
	local book = catalog or LaunchCatalog.DEFAULT
	local item = book.byId[itemId]
	if not item then
		return false, "UNKNOWN_ITEM", nil
	end
	if item.kind ~= "emote" then
		return false, "NOT_EMOTE", nil
	end
	local monsterId = profile.Loadout.Monster
	if typeof(monsterId) ~= "string" or not book.monsterById[monsterId] then
		return false, "NO_MONSTER", nil
	end
	local fits, why = LaunchCatalog.canEquip(item, monsterId, LaunchStore.ownedFacts(profile))
	if not fits then
		return false, (why :: EmoteReason?) or "WRONG_MONSTER", monsterId
	end
	if not LaunchStore.ownsItem(profile, itemId) then
		return false, "NOT_OWNED", monsterId
	end
	if CosmeticLook.emoteSlotOf(profile, monsterId, itemId, emoteSlots) == nil then
		return false, "NOT_EQUIPPED", monsterId
	end
	return true, nil, monsterId
end

return table.freeze(CosmeticLook)
