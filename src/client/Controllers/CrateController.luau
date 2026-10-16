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
		local kind = if string.find(id, "_emote_", 1, true) then "emote" else "skin"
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
