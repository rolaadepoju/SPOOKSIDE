--!strict
-- Roblox-native growth prompts (the engine side of UX/NativePrompts): friend invite, notification
-- opt-in, join the RolaWorks group, Roblox Premium. Every engine call is behind pcall and fails
-- closed (the control stays hidden) when Roblox says no or errors. The Social and Rewards books
-- ask this module "may I show it" and "do it"; the decisions themselves are the pure
-- UX/NativePrompts. These are Roblox's own prompts: nothing here spends Robux or grants a reward
-- (the group and Premium membership rewards are still claimed through the server).
--
-- Notification opt-in: offered once per session in the calm after a finished match (the
-- CasualState attribute leaving the round), never on first join; the Rewards book may offer it
-- again after a cooldown. There is no favorite prompt: Roblox exposes no API for it.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local GroupService = game:GetService("GroupService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NativePrompts = require(Shared:WaitForChild("UX"):WaitForChild("NativePrompts"))
local LiveConfig = require(Shared:WaitForChild("Flags"):WaitForChild("LiveConfig"))

local player = Players.LocalPlayer

local NativePromptController = {}

local state = NativePrompts.newState(os.clock())
local canInvite = false
local canOptIn = false
local groupMember: boolean? = nil
local inMatch = false
local optInOpen = false
local listeners: { () -> () } = {}

-- The round and its results: no prompt lands on top of them.
local IN_GAME: { [string]: boolean } = { playing = true, postmatch = true }

local function changed()
	for _, listener in listeners do
		task.spawn(listener)
	end
end

-- The RolaWorks group (446344096). The Hub only reports group rewards live while live config
-- names a group, and the default names this one.
function NativePromptController.groupId(): number
	return LiveConfig.DEFAULTS.group.rolaworksGroupId
end

-- Redraw hook for books that show a prompt control; returns the disconnect.
function NativePromptController.onChanged(listener: () -> ()): () -> ()
	table.insert(listeners, listener)
	return function()
		local at = table.find(listeners, listener)
		if at then
			table.remove(listeners, at)
		end
	end
end

-- Friend invite -----------------------------------------------------------------------------------

function NativePromptController.refreshInvite()
	local ok, result = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	local next = ok and result == true
	if next ~= canInvite then
		canInvite = next
		changed()
	end
end

function NativePromptController.inviteVisible(): boolean
	return NativePrompts.inviteVisible(canInvite)
end

function NativePromptController.promptInvite()
	if not canInvite or not NativePrompts.press(state, "invite", os.clock()) then
		return
	end
	task.spawn(function()
		pcall(function()
			SocialService:PromptGameInvite(player)
		end)
	end)
end

-- Notification opt-in -----------------------------------------------------------------------------

function NativePromptController.refreshOptIn()
	local ok, result = pcall(function()
		return ExperienceNotificationService:CanPromptOptInAsync()
	end)
	local next = ok and result == true
	if next ~= canOptIn then
		canOptIn = next
		changed()
	end
end

-- The Rewards book's control: visible while Roblox would show the prompt and the cooldown is over.
function NativePromptController.optInVisible(): boolean
	return not optInOpen
		and NativePrompts.optInFromBook(
			state,
			{ canPrompt = canOptIn, inMatch = inMatch },
			os.clock()
		)
end

local function promptOptIn(automatic: boolean)
	if optInOpen or not NativePrompts.press(state, "optin", os.clock()) then
		return
	end
	optInOpen = true
	NativePrompts.recordOptIn(state, os.clock(), automatic)
	task.spawn(function()
		pcall(function()
			ExperienceNotificationService:PromptOptIn()
		end)
		optInOpen = false
		canOptIn = false -- Roblox answers again on the next refresh
		changed()
		task.delay(NativePrompts.OPT_IN_COOLDOWN, NativePromptController.refreshOptIn)
	end)
end

function NativePromptController.promptOptIn()
	if NativePromptController.optInVisible() then
		promptOptIn(false)
	end
end

local function maybeAutoOptIn()
	task.wait(NativePrompts.AFTER_MATCH_DELAY)
	NativePromptController.refreshOptIn()
	local facts: NativePrompts.OptInFacts = { canPrompt = canOptIn, inMatch = inMatch }
	if not optInOpen and NativePrompts.optInAutomatic(state, facts, os.clock()) then
		promptOptIn(true)
	end
end

local function watchMatches()
	local last = player:GetAttribute("CasualState")
	inMatch = typeof(last) == "string" and IN_GAME[last] == true
	player:GetAttributeChangedSignal("CasualState"):Connect(function()
		local now = player:GetAttribute("CasualState")
		local was = inMatch
		inMatch = typeof(now) == "string" and IN_GAME[now] == true
		if now == "postmatch" and last ~= "postmatch" then
			NativePrompts.recordMatchFinished(state)
		end
		last = now
		if was and not inMatch then
			task.spawn(maybeAutoOptIn)
		end
	end)
end

-- Join the group ------------------------------------------------------------------------------------

-- nil until the first check has answered (then the Rewards tile keeps its server CLAIM).
function NativePromptController.groupMember(): boolean?
	return groupMember
end

function NativePromptController.refreshGroup()
	local id = NativePromptController.groupId()
	if id <= 0 then
		return
	end
	local ok, result = pcall(function()
		return player:IsInGroupAsync(id)
	end)
	if ok and typeof(result) == "boolean" and result ~= groupMember then
		groupMember = result
		changed()
	end
end

function NativePromptController.promptJoinGroup()
	local id = NativePromptController.groupId()
	if id <= 0 or not NativePrompts.press(state, "group", os.clock()) then
		return
	end
	task.spawn(function()
		local ok, status = pcall(function()
			return GroupService:PromptJoinAsync(id)
		end)
		if
			ok
			and (
				status == Enum.GroupMembershipStatus.Joined
				or status == Enum.GroupMembershipStatus.AlreadyMember
			)
		then
			groupMember = true
			changed()
		else
			NativePromptController.refreshGroup()
		end
	end)
end

-- Roblox Premium -------------------------------------------------------------------------------------

function NativePromptController.isPremium(): boolean
	return player.MembershipType == Enum.MembershipType.Premium
end

function NativePromptController.promptPremium()
	if
		NativePromptController.isPremium() or not NativePrompts.press(state, "premium", os.clock())
	then
		return
	end
	task.spawn(function()
		pcall(function()
			MarketplaceService:PromptPremiumPurchase(player)
		end)
	end)
end

-- Bootstrap ---------------------------------------------------------------------------------------------

function NativePromptController.init()
	Players.PlayerMembershipChanged:Connect(function(who: Player)
		if who == player then
			changed()
		end
	end)
	MarketplaceService.PromptPremiumPurchaseFinished:Connect(changed)
	ExperienceNotificationService.OptInPromptClosed:Connect(function()
		optInOpen = false
		changed()
	end)
	watchMatches()
end

function NativePromptController.start()
	-- Nothing prompts on join: these only learn what Roblox would allow, so the books can show
	-- the controls. The opt-in itself waits for a finished match.
	NativePromptController.refreshInvite()
	NativePromptController.refreshOptIn()
	NativePromptController.refreshGroup()
end

return NativePromptController
