--!strict
-- DEV ONLY: shows the server's answers to `/spk` developer commands (Systems/DevInspectorSystem)
-- as system messages in the chat window. Dormant unless the server created the reply remote,
-- which it does only in Studio and in the private dev universe, and the server sends answers only
-- to the developer who typed the command. Display only: nothing here sends anything back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local DevChatController = {}

DevChatController.REMOTE = "SpooksideDevReply"
DevChatController.MAX_LENGTH = 600

-- System messages render rich text: show the server's text literally.
local function escape(text: string): string
	local escaped = string.gsub(text, "&", "&amp;")
	escaped = string.gsub(escaped, "<", "&lt;")
	escaped = string.gsub(escaped, ">", "&gt;")
	return escaped
end

local function show(text: unknown)
	if typeof(text) ~= "string" or #text > DevChatController.MAX_LENGTH then
		return
	end
	if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		return -- the line above the DEV label still shows it
	end
	local channels = TextChatService:WaitForChild("TextChannels", 5)
	local system = channels and channels:WaitForChild("RBXSystem", 5)
	if system and system:IsA("TextChannel") then
		system:DisplaySystemMessage(escape(text))
	end
end

local function bind(child: Instance): boolean
	if child.Name ~= DevChatController.REMOTE or not child:IsA("RemoteEvent") then
		return false
	end
	child.OnClientEvent:Connect(show)
	return true
end

function DevChatController.start()
	local existing = ReplicatedStorage:FindFirstChild(DevChatController.REMOTE)
	if existing and bind(existing) then
		return
	end
	local connection: RBXScriptConnection? = nil
	connection = ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
		if bind(child) and connection then
			connection:Disconnect()
		end
	end)
end

return DevChatController
