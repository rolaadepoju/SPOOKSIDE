--!strict
-- The Game Pass purchase path (Catalog/GamePassCatalog, docs/architecture/ECONOMY.md "Game
-- Passes"). The ONLY place a Game Pass prompt opens: MarketplaceService:PromptGamePassPurchase with
-- the Game Pass id the SERVER put in the Hub view's `passes` section (Entitlements/GamePassView:
-- present only when a real id exists in this universe and the player does not own the pass yet).
-- A pass with id 0 has no id here, so it can never be prompted.
--
-- Ownership is never taken from the prompt: the server re-reads it from Roblox when the prompt
-- closes (PromptGamePassPurchaseFinished on the server) and pushes `pass.updated` with the fresh
-- view; the book redraws from that, or from a later `pass.status`.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GamePassView = require(Shared:WaitForChild("Entitlements"):WaitForChild("GamePassView"))

local UI = script.Parent.Parent.Parent
local Session = require(UI.Session)

local PassPurchase = {}

PassPurchase.PUSH_TOPIC = "pass.updated"

local listeners: { (view: any) -> () } = {}
local listening = false

-- Calls `fn(view)` with the server's fresh passes view each time it pushes one. Returns a
-- disconnect function.
function PassPurchase.onUpdated(fn: (view: any) -> ()): () -> ()
	if not listening then
		listening = true
		Session.on(PassPurchase.PUSH_TOPIC, function(data: any)
			for _, listener in table.clone(listeners) do
				listener(data)
			end
		end)
	end
	table.insert(listeners, fn)
	return function()
		local index = table.find(listeners, fn)
		if index then
			table.remove(listeners, index)
		end
	end
end

-- Opens Roblox's prompt for `passId` from the server's passes view. False when the pass cannot be
-- prompted (not for sale here, already owned, unknown) or the prompt could not open.
function PassPurchase.prompt(passesView: GamePassView.View, passId: string): boolean
	local gamePassId = GamePassView.promptId(passesView, passId)
	if not gamePassId then
		return false
	end
	-- Telemetry only (Handlers/UxReportHandlers allowlists the pass id).
	task.spawn(pcall, Session.request, "ux.report", { event = "gamepass_prompt", value = passId })
	local opened = pcall(function()
		MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, gamePassId)
	end)
	return opened
end

-- Asks the server to re-read this player's passes from Roblox (after a prompt closed, or when the
-- book opens). Returns the fresh view, or nil when the server did not answer.
function PassPurchase.refresh(): any
	local result = Session.request("pass.status", {})
	if result.ok and typeof(result.data) == "table" then
		return result.data
	end
	return nil
end

return PassPurchase
