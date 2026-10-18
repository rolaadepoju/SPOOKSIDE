--!strict
-- Plays the Hub emotes on every social body (docs/design/CRATE_AND_COSMETICS_RULES.md, emotes).
--
-- The server validates `emote.play` (owned, equipped, the worn monster's own, social, rate-limited)
-- and only then stamps the social body: `emt` = the catalog item id, `emn` = a counter that changes on
-- every play. This controller reacts to `emn` changing on a body (polled; never to the value a body arrives
-- with, so joining or streaming in never replays an old emote), maps the item id to its clip
-- (Presentation/EmoteClips: an unknown item or a clip not uploaded yet plays nothing) and plays it
-- on the imported skin's own Animator at Action priority over the idle.
--
-- Presentation only: nothing here is read by gameplay, and a social body is never a simulation actor.
-- An emote ends by itself (the clip returns to the Idle pose), is replaced by the next emote of that
-- body, and is cut short, with a short fade, the moment the body starts to move, leaves, or loses its
-- skin. Per-frame work runs only while at least one emote is playing.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Context = require(Shared:WaitForChild("Gameplay"):WaitForChild("Context"))
local Presentation = script.Parent.Parent:WaitForChild("Presentation")
local EmoteClips = require(Presentation:WaitForChild("EmoteClips"))
local SkinRig = require(Presentation:WaitForChild("SkinRig"))

local EmoteController = {}

local FADE_IN = 0.15
local FADE_OUT = 0.2
local MOVE_SPEED = 2 -- studs/s: walking away ends an emote

type Playing = { track: AnimationTrack, root: BasePart? }

local animations: { [string]: Animation } = {}
local playing: { [Model]: Playing } = {}
local stepping: RBXScriptConnection? = nil

local function animationFor(id: string): Animation
	local cached = animations[id]
	if cached then
		return cached
	end
	local animation = Instance.new("Animation")
	animation.Name = "Emote_" .. id
	animation.AnimationId = id
	animations[id] = animation
	return animation
end

local function stop(model: Model)
	local entry = playing[model]
	if not entry then
		return
	end
	playing[model] = nil
	entry.track:Stop(FADE_OUT)
	entry.track:Destroy()
end

local function step()
	local any = false
	for model, entry in playing do
		any = true
		local root = entry.root
		if not model:IsDescendantOf(game) or not entry.track.IsPlaying then
			stop(model)
		elseif root then
			local velocity = root.AssemblyLinearVelocity
			if Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MOVE_SPEED then
				stop(model)
			end
		end
	end
	if not any and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

local function play(model: Model)
	local item = model:GetAttribute("emt")
	local monster = model:GetAttribute("mon")
	if typeof(item) ~= "string" or typeof(monster) ~= "string" then
		return
	end
	local clip = EmoteClips.get(item, monster)
	local skin = SkinRig.get(model)
	local controller = skin and skin:FindFirstChildOfClass("AnimationController")
	local animator = controller and controller:FindFirstChildOfClass("Animator")
	if not clip or not animator then
		return -- no clip uploaded yet, or the skin is not built: nothing to show
	end
	stop(model)
	local track = (animator :: Animator):LoadAnimation(animationFor(clip.id))
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false
	track:Play(FADE_IN)
	playing[model] = { track = track, root = model:FindFirstChild("HumanoidRootPart") :: BasePart? }
	if not stepping then
		stepping = RunService.Heartbeat:Connect(step)
	end
end

-- The last `emn` seen per social body. Under Server Authority a replicated attribute on a
-- predicted character changes without firing GetAttributeChangedSignal (Studio: `emn` went 1 -> 2
-- with no signal), so the bodies are polled at a low rate instead. A body's first value is only
-- recorded, never played (joining or streaming in never replays an old emote).
local POLL_SECONDS = 0.1
local seen: { [Model]: any } = setmetatable({}, { __mode = "k" }) :: any

local function poll()
	for _, instance in CollectionService:GetTagged(Context.SOCIAL_TAG) do
		if instance:IsA("Model") then
			local now = instance:GetAttribute("emn")
			local known = seen[instance]
			if known == nil then
				seen[instance] = if now == nil then false else now
			elseif now ~= nil and now ~= known then
				seen[instance] = now
				play(instance)
			end
		end
	end
	for model in playing do
		if not model:IsDescendantOf(game) then
			stop(model)
		end
	end
end

function EmoteController.start()
	while true do
		task.wait(POLL_SECONDS)
		poll()
	end
end

return EmoteController
