--!strict
-- Display names for the Social book. A person is always shown by name, never by id, but the
-- server only sends ids (friends, party members, leaderboard rows). This resolves them on the
-- client, once per person: players on this server from `Players`, everyone else through ONE batched
-- `UserService:GetUserInfosByUserIdsAsync` call per request (falling back to a single
-- `GetNameFromUserIdAsync` per missing id). Every call is a pcall and runs off the UI thread; an
-- unknown name reads as the view's fallback ("A neighbour") until it lands, and a failed lookup is
-- tried again only on a later request, never in a loop. The cache is capped.

local Players = game:GetService("Players")
local UserService = game:GetService("UserService")

local SocialNames = {}

local CACHE_LIMIT = 400
local BATCH_LIMIT = 50

local names: { [number]: string } = {}
local size = 0
local inFlight: { [number]: boolean } = {}

local function remember(userId: number, name: string)
	if names[userId] == nil then
		if size >= CACHE_LIMIT then
			names = {}
			size = 0
		end
		size += 1
	end
	names[userId] = name
end

-- The name to show for `userId` now, or nil when it has not been resolved yet.
function SocialNames.get(userId: number): string?
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player.DisplayName
	end
	return names[userId]
end

-- Resolves the ids that have no name yet (at most BATCH_LIMIT at once), then calls `done` once if
-- anything new landed. Safe to call with ids already known: it does nothing then.
function SocialNames.fetch(userIds: { number }, done: () -> ())
	local missing: { number } = {}
	for _, userId in userIds do
		if SocialNames.get(userId) == nil and not inFlight[userId] and #missing < BATCH_LIMIT then
			inFlight[userId] = true
			table.insert(missing, userId)
		end
	end
	if #missing == 0 then
		return
	end
	task.spawn(function()
		local landed = false
		local ok, infos = pcall(function()
			return UserService:GetUserInfosByUserIdsAsync(missing)
		end)
		if ok and typeof(infos) == "table" then
			for _, info in infos do
				if typeof(info.Id) == "number" then
					local shown = if typeof(info.DisplayName) == "string"
							and info.DisplayName ~= ""
						then info.DisplayName
						else info.Username
					if typeof(shown) == "string" and shown ~= "" then
						remember(info.Id, shown)
						landed = true
					end
				end
			end
		end
		for _, userId in missing do
			if names[userId] == nil then
				local single, username = pcall(function()
					return Players:GetNameFromUserIdAsync(userId)
				end)
				if single and typeof(username) == "string" and username ~= "" then
					remember(userId, username)
					landed = true
				end
			end
			inFlight[userId] = nil
		end
		if landed then
			done()
		end
	end)
end

return table.freeze(SocialNames)
