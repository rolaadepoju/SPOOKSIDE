--!strict
-- Authored map presentation sequences as data (PRESENTATION_ARCHITECTURE.md §3–4): timed beats
-- against a map's camera markers, played by the client's Presentation/Cinematic SequencePlayer.
-- Pure: resolution, validation and timing are headless-tested; playback is engine code.
--
-- Presentation never decides gameplay. A sequence is capped by UX/SequenceRegistry's maxSeconds
-- and by the server's phase deadline; a missing, invalid or failing sequence falls back to the
-- generic presentation and the match moves on regardless.
--
-- Beat kinds:
--   camera     cut to / glide to `marker` over `seconds`; `push` dollies forward that many studs
--   lanterns   value n > 0 ignites ignite-order n over `seconds`, 0 = all out, −n = order n out
--   objective  1 = the pumpkin light blooms, 2 = shrine flare (outro)
--   title      shows strings[`text`] for `seconds` (temporary card until the Figma UI)
--   fade       black overlay to `value` (0..1) over `seconds`
--   sound      plays audio cue `cue` (empty slots are skipped)

export type BeatKind = "camera" | "lanterns" | "objective" | "title" | "fade" | "sound"

export type Beat = {
	at: number,
	kind: BeatKind,
	marker: string?,
	seconds: number?,
	cut: boolean?,
	push: number?,
	value: number?,
	text: string?,
	cue: string?,
}

export type Sequence = {
	id: string,
	moment: "MapIntro" | "MapOutro",
	duration: number,
	beats: { Beat },
}

local MapSequences = {}

local KINDS: { [string]: boolean } =
	{ camera = true, lanterns = true, objective = true, title = true, fade = true, sound = true }

-- Problems with a sequence against its map's markers, strings and audio cues, and the time cap.
function MapSequences.validate(
	sequence: Sequence,
	cameras: { [string]: boolean },
	strings: { [string]: string },
	cues: { [string]: any },
	maxSeconds: number
): { string }
	local problems = {}
	if sequence.duration <= 0 or sequence.duration > maxSeconds then
		table.insert(
			problems,
			string.format("%s lasts %.2f s (cap %.2f)", sequence.id, sequence.duration, maxSeconds)
		)
	end
	local last = -math.huge
	for index, beat in sequence.beats do
		local where = string.format("%s beat %d", sequence.id, index)
		if not KINDS[beat.kind] then
			table.insert(problems, where .. ": unknown kind " .. tostring(beat.kind))
		end
		if beat.at < last then
			table.insert(problems, where .. ": out of order")
		end
		last = beat.at
		local ends = beat.at + (beat.seconds or 0)
		if beat.at < 0 or ends > sequence.duration + 1e-6 then
			table.insert(problems, where .. ": runs past the sequence end")
		end
		if beat.kind == "camera" and not (beat.marker and cameras[beat.marker]) then
			table.insert(problems, where .. ": unknown camera marker " .. tostring(beat.marker))
		elseif beat.kind == "title" and not (beat.text and strings[beat.text]) then
			table.insert(problems, where .. ": unknown string " .. tostring(beat.text))
		elseif beat.kind == "sound" and not (beat.cue and cues[beat.cue] ~= nil) then
			table.insert(problems, where .. ": unknown audio cue " .. tostring(beat.cue))
		elseif
			(beat.kind == "lanterns" or beat.kind == "fade" or beat.kind == "objective")
			and beat.value == nil
		then
			table.insert(problems, where .. ": missing value")
		end
	end
	return problems
end

-- The authored sequence `id` from a map's presentation data, or nil (→ generic presentation).
function MapSequences.find(sequences: { Sequence }?, id: string): Sequence?
	local list: { Sequence } = sequences or {}
	for _, sequence in list do
		if sequence.id == id then
			return sequence
		end
	end
	return nil
end

-- Where a client joins a sequence that began with its phase: a late client starts part-way, and
-- a client that arrives after the sequence ended plays nothing (nil).
function MapSequences.startOffset(
	sequence: Sequence,
	phaseSeconds: number,
	phaseEndsAt: number,
	now: number
): number?
	local elapsed = math.max(0, phaseSeconds - (phaseEndsAt - now))
	if elapsed >= sequence.duration then
		return nil
	end
	return elapsed
end

-- The beats that start in [from, to) (the player's per-frame window).
function MapSequences.beatsBetween(sequence: Sequence, from: number, to: number): { Beat }
	local out = {}
	for _, beat in sequence.beats do
		if beat.at >= from and beat.at < to then
			table.insert(out, beat)
		end
	end
	return out
end

-- The state a late joiner should snap to at `offset`: the last camera beat started before it,
-- the highest lantern ignite-order lit (math.huge = all lit, the world's default), and the last
-- fade value.
function MapSequences.stateAt(
	sequence: Sequence,
	offset: number
): { camera: Beat?, lanterns: number, fade: number }
	local camera: Beat? = nil
	local lanterns = math.huge
	local fade = 0
	for _, beat in sequence.beats do
		if beat.at > offset then
			break
		end
		if beat.kind == "camera" then
			camera = beat
		elseif beat.kind == "lanterns" then
			local value = beat.value or 0
			if value == 0 then
				lanterns = 0
			elseif value > 0 then
				lanterns = if lanterns == math.huge then lanterns else math.max(lanterns, value)
			else
				lanterns = math.min(lanterns, -value - 1)
			end
		elseif beat.kind == "fade" then
			fade = beat.value or 0
		end
	end
	return { camera = camera, lanterns = lanterns, fade = fade }
end

return table.freeze(MapSequences)
