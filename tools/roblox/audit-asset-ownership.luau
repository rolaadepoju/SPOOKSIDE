-- RolaWorks ownership audit, Studio half (paste into the command bar or run through the Studio MCP
-- in Edit mode). Generated id list: tools/roblox/collect-asset-ids.mjs. It runs in the background
-- and fills _G.SpookAudit; read _G.SpookAudit.done / .bad / .errors afterwards.
-- An id that is not an asset (a group or product id the collector picked up) shows in .errors.
local GROUP = 446344096
local IDS = "__IDS__" -- filled by collect-asset-ids.mjs into tools/roblox/output/
local MarketplaceService = game:GetService("MarketplaceService")
local state = { done = false, checked = 0, ok = 0, bad = {}, errors = {} }
_G.SpookAudit = state
task.spawn(function()
	for id in string.gmatch(IDS, "%d+") do
		local okCall, info = pcall(function()
			return MarketplaceService:GetProductInfo(tonumber(id) :: number, Enum.InfoType.Asset)
		end)
		state.checked += 1
		if not okCall or typeof(info) ~= "table" then
			table.insert(state.errors, id)
		elseif info.Creator and info.Creator.CreatorTargetId == GROUP then
			state.ok += 1
		else
			local creator = info.Creator or {}
			table.insert(
				state.bad,
				string.format("%s %s by %s (%s)", id, tostring(info.Name), tostring(creator.Name), tostring(creator.CreatorTargetId))
			)
		end
		task.wait(0.05)
	end
	state.done = true
end)
return "started"
