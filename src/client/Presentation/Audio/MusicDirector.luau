--!strict
-- The client's one music owner (docs/audio/AUDIO_RUNTIME.md "Music", docs/audio/MUSIC_DESIGN.md).
-- It gathers the facts the client already has, asks the pure Shared/Audio/MusicState what should
-- be playing, and plays it through AudioPlayer's single music channel (one loop at a time, a
-- crossfade between loops, KEEP_NORMAL to KEEP_HOT at the same time position, the outcome sting
-- once per match then quiet).
--
-- Event driven: the UI Router's changes (AudioController forwards them through `setRoute`), the
-- shop's open flag, MatchState's Phase / MatchType / MatchId. The only timer is a slow poll that
-- runs while a match is Live and not yet hot, to catch the start of the final minute.
--
-- Nothing here touches a character, so a respawn changes nothing; a teleport or rejoin makes a new
-- client whose first loop fades in from silence. A stem with no uploaded id is silent
-- (SoundRegistry id 0): the director still runs and simply plays nothing.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio")
local MusicState = require(AudioShared:WaitForChild("MusicState"))
local AudioPlayer = require(script.Parent:WaitForChild("AudioPlayer"))

local MusicDirector = {}

local POLL_LIVE = 0.5 -- seconds between clock checks while a match is Live and not yet hot
local POLL_IDLE = 2 -- the safety net otherwise (events do the work)

local player = Players.LocalPlayer
local routeFacts: { [string]: any }? = nil -- the UI Router's facts (UX/UiRoute.Facts)
local started = false
local current: MusicState.State? = nil
local currentCue: string? = nil
local hotFor: string? = nil -- the match id that already went HOT (the latch)
local stingFor: string? = nil -- the match id whose outcome sting has played

local function matchFolder(): Instance?
	return ReplicatedStorage:FindFirstChild("MatchState")
end

local function attr(target: Instance?, name: string): any
	return if target then target:GetAttribute(name) else nil
end

local function placeRole(): string
	local role = ReplicatedStorage:GetAttribute("PlaceRole")
	return if typeof(role) == "string" then role else ""
end

local function matchKey(folder: Instance?): string
	return tostring(attr(folder, "MatchId") or "")
end

-- The decoded MatchState.Results board, or nil.
local function results(folder: Instance?): any
	local value = folder and folder:FindFirstChild("Results")
	if not value or not value:IsA("StringValue") or value.Value == "" then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(value.Value)
	end)
	return if ok then decoded else nil
end

local function gather(): MusicState.Facts
	local folder = matchFolder()
	local facts: { [string]: any } = {}
	if routeFacts then
		for key, value in routeFacts do
			facts[key] = value
		end
	end
	facts.role = placeRole()
	if facts.phase == nil then
		local phase = attr(folder, "Phase")
		facts.phase = if typeof(phase) == "string" then phase else nil
	end
	local matchType = attr(folder, "MatchType")
	facts.matchType = if typeof(matchType) == "string" then matchType else nil
	local endsAt = attr(folder, "PhaseEndsAt")
	facts.timeLeft = if typeof(endsAt) == "number" and endsAt > 0
		then endsAt - workspace:GetServerTimeNow()
		else nil
	facts.shopOpen = player:GetAttribute(MusicState.SHOP_ATTRIBUTE) == true
	facts.hotLatched = hotFor ~= nil and hotFor == matchKey(folder)
	return facts :: any
end

local function warm(state: MusicState.State, cue: string?)
	local names: { string } = {}
	if cue then
		table.insert(names, cue)
	end
	local nextLoop = MusicState.nextLoop(state)
	if nextLoop and #names < MusicState.PRELOAD_LIMIT then
		table.insert(names, nextLoop)
	end
	AudioPlayer.preload(names)
end

-- Samples the facts and moves the music to what they ask for. Cheap and idempotent.
function MusicDirector.evaluate()
	local facts = gather()
	local want = MusicState.resolve(facts)
	local folder = matchFolder()
	if want.hot and want.state ~= "RESULTS" then
		hotFor = matchKey(folder) -- latch: once hot, hot for the match
	end

	if want.state == "RESULTS" then
		if current ~= "RESULTS" then
			current = "RESULTS"
			currentCue = nil
			AudioPlayer.setMusic(nil, { fade = MusicState.STING_FADE })
			warm("RESULTS", nil)
		end
		-- The outcome sting waits for the published board (it can replicate after the phase), so a
		-- podium finish is never played as a plain finish; once per match.
		local key = matchKey(folder)
		local board = results(folder)
		if stingFor ~= key and board ~= nil then
			stingFor = key
			AudioPlayer.play(MusicState.STING[MusicState.outcome(board, player.UserId)])
		end
		return
	end

	if want.state == current and want.cue == currentCue then
		return
	end
	local previous = currentCue
	current = want.state
	currentCue = want.cue
	AudioPlayer.setMusic(want.cue, {
		fade = MusicState.FADE,
		keepTime = previous ~= nil and want.cue ~= nil and MusicState.SYNCED[previous] == want.cue,
	})
	warm(want.state, want.cue)
end

-- The UI Router's facts changed (AudioController forwards Router.watch).
function MusicDirector.setRoute(facts: { [string]: any }?)
	routeFacts = facts
	if started then
		MusicDirector.evaluate()
	end
end

local function watchMatch(folder: Instance)
	for _, name in { "Phase", "MatchType", "MatchId" } do
		folder:GetAttributeChangedSignal(name):Connect(MusicDirector.evaluate)
	end
	-- The results board (the outcome sting waits for it).
	local function watchResults(child: Instance)
		if child.Name == "Results" and child:IsA("StringValue") then
			child.Changed:Connect(MusicDirector.evaluate)
			MusicDirector.evaluate()
		end
	end
	folder.ChildAdded:Connect(watchResults)
	local existing = folder:FindFirstChild("Results")
	if existing then
		watchResults(existing)
	end
	MusicDirector.evaluate()
end

function MusicDirector.start()
	if started then
		return
	end
	started = true
	player:GetAttributeChangedSignal(MusicState.SHOP_ATTRIBUTE):Connect(MusicDirector.evaluate)
	ReplicatedStorage:GetAttributeChangedSignal("PlaceRole"):Connect(MusicDirector.evaluate)
	local existing = matchFolder()
	if existing then
		watchMatch(existing)
	end
	ReplicatedStorage.ChildAdded:Connect(function(child)
		if child.Name == "MatchState" then
			watchMatch(child)
		end
	end)
	MusicDirector.evaluate()
	task.spawn(function()
		while true do
			local folder = matchFolder()
			local live = attr(folder, "Phase") == "Live" and hotFor ~= matchKey(folder)
			task.wait(if live then POLL_LIVE else POLL_IDLE)
			MusicDirector.evaluate()
		end
	end)
end

return MusicDirector
