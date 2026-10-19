--!strict
-- TEMPORARY (owner request 2026-10-18; delete once the change is confirmed): `/spkadmin setlevel
-- rich30005 5` raises exactly one production profile, rich30005 (UserId 241837650), to Account
-- Level 5 so that second account can reach the Hub and Custom games. It does nothing else and
-- works nowhere else.
--
-- Refused unless every guard holds, checked on the server when the command runs:
--   * a live server (never Studio) of the PRODUCTION universe 10771775715, on the production
--     profile store (no scope);
--   * the speaker is the owner's developer account (UserId 1400765970, the same allow-list as
--     Profile/DevTestProfile);
--   * the named user resolves through Roblox to UserId 241837650 and the level is exactly 5;
--   * this server owns the target's session (present here, or loaded with a real session lease;
--     a detached, read-only or lost profile is refused).
--
-- The change is the canonical one (Profile/DevTestProfile.raiseTo): the missing XP is added to
-- Progression.XP and LifetimeXP and Progression.applyLevels converts it. If the First Knock is not
-- complete, its completion flag is set without its reward (Onboarding.devComplete), since the
-- Router sends an incomplete tutorial there before the Hub. Coins, cosmetics, Mastery, Ranked,
-- quests, purchases, First Night and Beginner.Graduated are untouched: graduation stays pending
-- and the Hub's own welcome sequence completes it, exactly as for a player who earned Level 5.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Server = script.Parent.Parent
local DevTestProfile = require(Server.Profile.DevTestProfile)
local ProfileService = require(Server.Profile.ProfileService)
local ProfileStoreConfig = require(Server.Profile.ProfileStoreConfig)
local Onboarding = require(ReplicatedStorage.Shared.Onboarding.Onboarding)

local TempAdminSetLevel = {}

local ALIAS = "/spkadmin"
local PRODUCTION_UNIVERSE = 10771775715
local PRODUCTION_STORE = "datastore:" .. ProfileStoreConfig.DATASTORE_NAME
local ADMIN = 1400765970 -- immaNickuh
local TARGET_NAME = "rich30005"
local TARGET_USER_ID = 241837650
local TARGET_LEVEL = 5
local REPLY_REMOTE = "SpooksideDevReply" -- shown by Controllers/DevChatController

local reply: RemoteEvent? = nil
local busy = false

local function say(player: Player, text: string)
	print("[TempAdmin] " .. text)
	if reply then
		reply:FireClient(player, string.sub(text, 1, 600))
	end
end

type Snapshot = {
	level: number,
	xp: number,
	lifetimeXp: number,
	graduated: boolean,
	tutorialDone: boolean,
	coins: number,
}

local function snapshot(profile: any): Snapshot
	return {
		level = profile.Progression.Level,
		xp = profile.Progression.XP,
		lifetimeXp = profile.Progression.LifetimeXP,
		graduated = profile.Beginner.Graduated,
		tutorialDone = Onboarding.isComplete(profile),
		coins = profile.Wallet.Coins,
	}
end

local function describe(s: Snapshot): string
	return string.format(
		"Level %d, XP %d, LifetimeXP %d, Graduated %s, Tutorial %s, Coins %d",
		s.level,
		s.xp,
		s.lifetimeXp,
		tostring(s.graduated),
		if s.tutorialDone then "complete" else "incomplete",
		s.coins
	)
end

local function run(admin: Player, name: string, level: number)
	if string.lower(name) ~= TARGET_NAME or level ~= TARGET_LEVEL then
		say(admin, "REFUSED: only `setlevel rich30005 5` is allowed. Nothing changed.")
		return
	end
	local ok, resolved = pcall(function()
		return Players:GetUserIdFromNameAsync(name)
	end)
	if not ok or resolved ~= TARGET_USER_ID then
		say(admin, "REFUSED: " .. name .. " did not resolve to 241837650. Nothing changed.")
		return
	end
	local userId: number = resolved
	local present = Players:GetPlayerByUserId(userId) ~= nil
	if not present then
		ProfileService.load(userId) -- takes a real session lease when nobody else holds it
	end
	local state, reason = ProfileService.status(userId)
	local port = ProfileService.port()
	local profile, readOnly = port.get(userId)
	if state ~= "active" or profile == nil or readOnly then
		say(
			admin,
			string.format(
				"REFUSED: this server does not own %d's profile (%s %s). Nothing changed.",
				userId,
				tostring(state),
				tostring(reason)
			)
		)
		if not present then
			ProfileService.release(userId)
		end
		return
	end
	local before = snapshot(profile)
	local updated = port.update(userId, function(live)
		DevTestProfile.raiseTo(live, TARGET_LEVEL)
		Onboarding.devComplete(live, os.time())
		return nil
	end)
	local after = snapshot(profile)
	local saved = updated and port.commit(userId)
	local released = if present then nil else ProfileService.release(userId)
	say(
		admin,
		string.format(
			"%s %d BEFORE: %s | AFTER: %s | %s%s",
			TARGET_NAME,
			userId,
			describe(before),
			describe(after),
			if saved then "SAVED (durable)" else "NOT SAVED",
			if released == nil then "" else " | session released: " .. tostring(released)
		)
	)
end

function TempAdminSetLevel.start()
	if RunService:IsStudio() or game.GameId ~= PRODUCTION_UNIVERSE then
		return
	end
	if ProfileService.adapterName() ~= PRODUCTION_STORE then
		return
	end
	if not ReplicatedStorage:FindFirstChild(REPLY_REMOTE) then
		local remote = Instance.new("RemoteEvent")
		remote.Name = REPLY_REMOTE
		remote.Parent = ReplicatedStorage
		reply = remote
	end
	local command = Instance.new("TextChatCommand")
	command.Name = "SpooksideTempAdminCommand"
	command.PrimaryAlias = ALIAS
	command.Parent = TextChatService
	command.Triggered:Connect(function(source: TextSource, text: string)
		local admin = Players:GetPlayerByUserId(source.UserId)
		if not admin or source.UserId ~= ADMIN then
			return
		end
		local words = string.split(string.lower(text), " ")
		local args = {}
		for _, word in words do
			if word ~= "" then
				table.insert(args, word)
			end
		end
		-- args[1] is the alias itself.
		if args[2] ~= "setlevel" or #args ~= 4 then
			say(admin, "usage: /spkadmin setlevel rich30005 5")
			return
		end
		if busy then
			say(admin, "already running; wait for the answer")
			return
		end
		busy = true
		local ok, err = pcall(run, admin, args[3], tonumber(args[4]) or -1)
		busy = false
		if not ok then
			say(admin, "ERROR: " .. tostring(err) .. " (check the result before retrying)")
		end
	end)
end

return TempAdminSetLevel
