--!strict
-- The First Knock's audio hooks (docs/tutorial/THE_FIRST_KNOCK.md §Audio). Names only: no SoundId
-- is assigned anywhere yet (no audio upload without approval). The client presentation fires each
-- hook at its beat (Presentation/Cinematic/FirstKnockPresentation); a hook plays the Sound named
-- after it in SoundService.FirstKnockAudio when one exists, and is silent otherwise. Dropping the
-- approved Sounds into that folder (with the sound groups from Settings) is the only step left.

local FirstKnockAudio = {}

FirstKnockAudio.FOLDER = "FirstKnockAudio"

-- Hook -> the beat that fires it.
FirstKnockAudio.HOOKS = table.freeze({
	Tutorial_Arrival = "the title card on arrival",
	Tutorial_Bell = "the lane's lanterns wake, one by one",
	Tutorial_Knock = "the knock lands; the door answers",
	Tutorial_DoorOpen = "the door swings open",
	Tutorial_DashGate = "the inner gate starts to shut",
	Tutorial_PumpkinReveal = "past the gate: the pumpkin in the yard",
	Tutorial_LitFuseLesson = "the Lit Fuse lesson begins",
	Tutorial_MonsterPreview = "a display monster shows its attack",
	Tutorial_FinalBell = "the bell ends the final test",
	Tutorial_Reward = "the welcome reward lands",
	Tutorial_GateOpen = "the town gate opens",
} :: { [string]: string })

-- The sound group each hook belongs to (Settings volumes apply per group).
FirstKnockAudio.GROUPS = table.freeze({
	Tutorial_Arrival = "Music",
	Tutorial_Bell = "Ambience",
	Tutorial_Knock = "SFX",
	Tutorial_DoorOpen = "SFX",
	Tutorial_DashGate = "SFX",
	Tutorial_PumpkinReveal = "SFX",
	Tutorial_LitFuseLesson = "SFX",
	Tutorial_MonsterPreview = "SFX",
	Tutorial_FinalBell = "SFX",
	Tutorial_Reward = "UI",
	Tutorial_GateOpen = "SFX",
} :: { [string]: string })

function FirstKnockAudio.isHook(name: string): boolean
	return FirstKnockAudio.HOOKS[name] ~= nil
end

return table.freeze(FirstKnockAudio)
