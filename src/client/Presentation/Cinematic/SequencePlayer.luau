--!strict
-- Plays one authored map sequence (Shared/Maps/MapSequences) on this client: camera beats against
-- the map's CameraMarker parts, lantern ignition by IgniteOrder, the objective light, the map sign
-- and its mode / objective lines (MapTitle), fades and audio cue slots. Capped at the registry's maxSeconds, cancellable at any
-- time, and always restores the world (every lantern lit, the objective light at rest, camera,
-- overlays) on finish, cancel or error. Presentation never feeds gameplay.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapSequences = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Maps"):WaitForChild("MapSequences")
)
local AudioPlayer = require(script.Parent.Parent.Audio.AudioPlayer)
local CinematicCamera = require(script.Parent.CinematicCamera)
local MapTitle = require(script.Parent.MapTitle)

export type Context = {
	map: Instance,
	mapId: string?, -- the map's drawn title sign (Shared/UX/Lettering `map_<id>`), if any
	strings: { [string]: string },
	audio: { [string]: any }?,
}

export type Handle = { cancel: () -> (), done: () -> boolean }

local SequencePlayer = {}

-- A MapLantern holder carries the PointLight; the lamp it hangs in (the holder's parent model)
-- glows through its atlas's emissive swatch, dimmed with the light.
type LanternRecord = {
	order: number,
	light: PointLight,
	brightness: number,
	glow: SurfaceAppearance?,
	emissive: number,
}

local function lanternsOf(map: Instance): { LanternRecord }
	local out = {}
	for _, holder in CollectionService:GetTagged("MapLantern") do
		if holder:IsDescendantOf(map) and holder:IsA("BasePart") then
			local light = holder:FindFirstChildOfClass("PointLight")
			local order = holder:GetAttribute("IgniteOrder")
			if light and typeof(order) == "number" then
				local base = holder:GetAttribute("BaseBrightness")
				if typeof(base) ~= "number" then
					base = light.Brightness
					holder:SetAttribute("BaseBrightness", base)
				end
				local lamp = holder.Parent
				local glow = lamp and lamp:FindFirstChildWhichIsA("SurfaceAppearance", true)
				local emissive = holder:GetAttribute("BaseEmissive")
				if glow and typeof(emissive) ~= "number" then
					emissive = glow.EmissiveStrength
					holder:SetAttribute("BaseEmissive", emissive)
				end
				table.insert(out, {
					order = order,
					light = light,
					brightness = base :: number,
					glow = glow,
					emissive = if typeof(emissive) == "number" then emissive else 0,
				})
			end
		end
	end
	return out
end

local function setLantern(record: LanternRecord, lit: boolean)
	record.light.Enabled = lit
	local glow = record.glow
	if glow then
		glow.EmissiveStrength = if lit then record.emissive else 0
	end
end

local function objectiveLights(map: Instance): { PointLight }
	local out = {}
	for _, holder in CollectionService:GetTagged("ObjectiveLight") do
		if holder:IsDescendantOf(map) then
			local light = holder:FindFirstChildOfClass("PointLight")
			if light then
				if holder:GetAttribute("BaseBrightness") == nil then
					holder:SetAttribute("BaseBrightness", light.Brightness)
				end
				table.insert(out, light)
			end
		end
	end
	return out
end

local function markerFrame(map: Instance, id: string): (CFrame?, number)
	for _, marker in CollectionService:GetTagged("CameraMarker") do
		if
			marker:IsDescendantOf(map)
			and marker:GetAttribute("MarkerId") == id
			and marker:IsA("BasePart")
		then
			local fov = marker:GetAttribute("Fov")
			return marker.CFrame, if typeof(fov) == "number" then fov else 70
		end
	end
	return nil, 70
end

-- A map's audio slot (Maps/<map>/Audio) names a cue in the sound registry. It plays through
-- AudioPlayer in the cue's own SoundGroup, so Master and that group's slider apply (Ambience
-- follows the Ambience slider, never Sound effects); a silent cue (id 0) plays nothing.
local function playCue(audio: { [string]: any }?, cue: string)
	local slot = audio and audio[cue]
	if typeof(slot) ~= "table" or typeof(slot.cue) ~= "string" then
		return
	end
	local volume = if typeof(slot.volume) == "number" then slot.volume else 1
	AudioPlayer.play(slot.cue, { volume = volume })
end

-- Starts `sequence` at `offset` seconds, stopping by `cap` seconds. With `hold`, the last frame
-- holds after the end until the caller cancels (the outro waits for the next server phase).
function SequencePlayer.play(
	sequence: MapSequences.Sequence,
	context: Context,
	offset: number,
	cap: number,
	hold: boolean?
): Handle
	local lanterns = lanternsOf(context.map)
	local objectives = objectiveLights(context.map)
	local finished = false
	local connection: RBXScriptConnection? = nil
	local startClock = os.clock() - offset
	local cursor = offset
	local scheduled: { thread } = {}

	local function restore()
		for _, thread in scheduled do
			pcall(task.cancel, thread)
		end
		table.clear(scheduled)
		for _, record in lanterns do
			setLantern(record, true)
		end
		for _, light in objectives do
			local holder = light.Parent :: Instance
			light.Brightness = holder:GetAttribute("BaseBrightness") :: number
		end
		MapTitle.clear()
		CinematicCamera.restore()
	end

	local function stop()
		if finished then
			return
		end
		finished = true
		if connection then
			connection:Disconnect()
			connection = nil
		end
		restore()
	end

	local function lanternBeat(value: number, seconds: number)
		if value == 0 then
			for _, record in lanterns do
				setLantern(record, false)
			end
			return
		end
		local order = math.abs(value)
		local group = {}
		for _, record in lanterns do
			if record.order == order then
				table.insert(group, record)
			end
		end
		for index, record in group do
			local delay = if #group > 1 then seconds * (index - 1) / (#group - 1) else 0
			table.insert(
				scheduled,
				task.delay(delay, function()
					if not finished then
						setLantern(record, value > 0)
					end
				end)
			)
		end
	end

	local function objectiveBeat(value: number, seconds: number)
		for _, light in objectives do
			local holder = light.Parent :: Instance
			local base = holder:GetAttribute("BaseBrightness") :: number
			if value == 1 then
				light.Brightness = 0
				TweenService:Create(light, TweenInfo.new(seconds), { Brightness = base }):Play()
			else
				light.Brightness = base * 2.5
				TweenService:Create(light, TweenInfo.new(seconds), { Brightness = base }):Play()
			end
		end
	end

	local function run(beat: MapSequences.Beat, now: number)
		local seconds = beat.seconds or 0
		if beat.kind == "camera" then
			local frame, fov = markerFrame(context.map, beat.marker :: string)
			if not frame then
				return
			end
			local target = frame
			if beat.push then
				target = frame + frame.LookVector * (beat.push :: number)
			end
			if beat.cut then
				CinematicCamera.go(frame, fov, 0, now)
				if beat.push then
					CinematicCamera.go(target, fov, seconds, now)
				end
			else
				CinematicCamera.go(target, fov, seconds, now)
			end
		elseif beat.kind == "lanterns" then
			lanternBeat(beat.value :: number, seconds)
		elseif beat.kind == "objective" then
			objectiveBeat(beat.value :: number, math.max(seconds, 0.05))
		elseif beat.kind == "title" then
			local text = context.strings[beat.text :: string]
			if text then
				if beat.text == "mapTitle" then
					MapTitle.sign(context.mapId, text, seconds)
				else
					MapTitle.line(
						text,
						seconds,
						if beat.text == "objective" then "objective" else "mode"
					)
				end
			end
		elseif beat.kind == "fade" then
			MapTitle.fade(beat.value :: number, seconds)
		elseif beat.kind == "sound" then
			playCue(context.audio, beat.cue :: string)
		end
	end

	-- A late joiner snaps to the state the sequence would be in at `offset`.
	CinematicCamera.take()
	if offset > 0 then
		local state = MapSequences.stateAt(sequence, offset)
		for _, record in lanterns do
			setLantern(record, record.order <= state.lanterns)
		end
		MapTitle.fade(state.fade, 0)
		if state.camera then
			local frame, fov = markerFrame(context.map, state.camera.marker :: string)
			if frame then
				CinematicCamera.go(frame, fov, 0, os.clock())
			end
		end
	end

	local limit = math.min(sequence.duration, cap)
	connection = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local t = now - startClock
		local ok, err = pcall(function()
			for _, beat in MapSequences.beatsBetween(sequence, cursor, math.min(t, limit) + 1e-6) do
				run(beat, now)
			end
			cursor = math.min(t, limit) + 1e-6
			CinematicCamera.update(now)
		end)
		if not ok then
			warn("[MapPresentation] sequence " .. sequence.id .. " failed: " .. tostring(err))
			stop()
		elseif t >= limit and not hold then
			stop()
		end
	end)

	return {
		cancel = stop,
		done = function(): boolean
			return finished
		end,
	}
end

return SequencePlayer
