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

-- DEV ONLY: forwards this client's script errors and `[Shop]` lines to the server log through the
-- SpooksideClientLog remote, which the server creates only in Studio and the private dev universe
-- and reads only from developers (Systems/DevInspectorSystem). Dormant everywhere else.
DevChatController.LOG_REMOTE = "SpooksideClientLog"

local function relayClientLog()
	local remote = ReplicatedStorage:WaitForChild(DevChatController.LOG_REMOTE, 30)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	local ScriptContext = game:GetService("ScriptContext")
	local LogService = game:GetService("LogService")
	local function send(text: string)
		(remote :: RemoteEvent):FireServer(string.sub(text, 1, 600))
	end
	ScriptContext.Error:Connect(function(message: string, trace: string)
		send("ERROR " .. message .. " | " .. string.gsub(trace, "\n", " / "))
	end)
	LogService.MessageOut:Connect(function(message: string)
		if string.sub(message, 1, 6) == "[Shop]" then
			send(message)
		end
	end)
end

function DevChatController.start()
	task.spawn(relayClientLog)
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
