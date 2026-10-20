--!strict
-- The Studio-only dev trigger of the crate reveal (Presentation/Crate/CrateReveal). The reveal itself
-- is played by the Shop's CRATES tab straight from `store.openCrate`'s answer; nothing here is a
-- gameplay path.
--
-- Studio only: setting the local player's attribute `SS_ReplayCrate` to a cosmetic id (any text, a
-- real catalog id or a made-up one) replays the trunk (forced) with a SAMPLE result and sample odds,
-- to review the beats, Reduced Motion, Skip, a phone viewport and the controller flow without
-- opening (and paying for) a crate. EQUIP in this replay is a local stub: it never reaches the
-- server. Outside Studio nothing is connected (fail closed).
--
-- The crate family (UX/CrateTypes): set `SS_ReplayCrateType` first ("curio", "monster", "parcel",
-- "seasonal"; unset is the wardrobe trunk) to replay on that crate. The id's first word picks the
-- item's kind and so its reveal archetype when it is a kind (`banner_x`, `badge_x`, `title_x`,
-- `nameplate_x`, `stamp_x`, `abilityVfx_x`); an id with `_emote_` is an emote, anything else a skin.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent
local Kit = require(Client:WaitForChild("UI"):WaitForChild("Kit"))
local CrateItemPreview = require(
	Client:WaitForChild("Presentation"):WaitForChild("Crate"):WaitForChild("CrateItemPreview")
)
local CrateReveal =
	require(Client:WaitForChild("Presentation"):WaitForChild("Crate"):WaitForChild("CrateReveal"))

local CrateController = {}

CrateController.REPLAY_ATTRIBUTE = "SS_ReplayCrate"
CrateController.TYPE_ATTRIBUTE = "SS_ReplayCrateType"

-- Item kinds a dev id may name with its first word (the rest default to skin).
local ID_KINDS: { [string]: boolean } = {
	banner = true,
	badge = true,
	title = true,
	nameplate = true,
	stamp = true,
	abilityVfx = true,
	emote = true,
	skin = true,
}

local function kindOf(id: string): string
	if string.find(id, "_emote_", 1, true) then
		return "emote"
	end
	local first = string.match(id, "^(%a+)_")
	return if first and ID_KINDS[first] then first else "skin"
end

function CrateController.start()
	if not RunService:IsStudio() then
		return
	end
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal(CrateController.REPLAY_ATTRIBUTE):Connect(function()
		local id = player:GetAttribute(CrateController.REPLAY_ATTRIBUTE)
		if typeof(id) ~= "string" or id == "" then
			return
		end
		player:SetAttribute(CrateController.REPLAY_ATTRIBUTE, nil)
		local kind = kindOf(id)
		local crateType = player:GetAttribute(CrateController.TYPE_ATTRIBUTE)
		local ok, err = pcall(function()
			CrateReveal.play(nil, {
				itemId = id,
				item = {
					id = id,
					kind = kind,
					displayName = nil,
					scopeLabel = "Vampire only",
					monsterId = "vampire",
				},
				odds = { manifestVersion = 1, priceCoins = 300, pool = 12, skippedOwned = 3 },
				monsterId = "vampire",
				crateType = if typeof(crateType) == "string" then crateType else nil,
			}, {
				force = true,
				-- The sample shows the real cosmetic when its template (or clip) exists.
				itemPreview = CrateItemPreview.builder({
					itemId = id,
					kind = kind,
					monsterId = "vampire",
					reduced = Kit.reducedMotion(),
				}),
				equip = function()
					task.wait(0.25)
					return true, nil
				end,
			})
		end)
		if not ok then
			warn("[CrateController] the dev replay failed: " .. tostring(err))
		end
	end)
end

return CrateController
