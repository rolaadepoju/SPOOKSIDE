--!strict
-- Which monster-ability sounds an actor's replicated attributes ask for (Gameplay/Attacks and
-- AttackBehaviors). Pure: the client (Audio/GameAudio) calls `ability` when the actor's `abAt`
-- changes and schedules each beat `delay` seconds later, at the actor (3D).
--
--   werewolf  Pounce: Ability_Werewolf (the air rush) on the release, `pwStart - abAt` after the
--             press (the windup)
--   witch     Hex Gust: Ability_Witch (the cast) at once; Witch_GustTravel when `gsFired` stamps,
--             Witch_GustImpact on each monster the gust hits (GameAudio, from the victim's hit)
--   ghost     Phase Glide: Ability_Ghost at once, Ghost_PhaseEnd at `phEnd - abAt` (TrailOff)
--   skeleton  Rattle Apart: Ability_Skeleton at once, Skeleton_Burst 0.05 s later (the pieces
--             jiggle), Skeleton_Reform REFORM_LEAD before `collEnd` so its snap lands on the
--             reassembly; `guard` = "collEnd" means it only plays if the collapse was not broken
--             (a heavy hit clears collEnd)
--   vampire   Bat Burst: Ability_Vampire at once; while that cue has no uploaded sound it plays the
--             borrowed Ability_Werewolf air rush instead, so the Vampire never goes silent
--   mummy     Tangle Wrap: Ability_Mummy at once
--   patchwork Static Slam: Ability_Patchwork at once
--   scarecrow Crow Scatter: Ability_Scarecrow at once
--   slime     Sludge Slide: Ability_Slime at once
--   gargoyle  Stone Drop: no beat at the press (the takeoff rise is silent). The dive and the
--             landing are stamps the simulation writes later (sdDive, sdLand), so GameAudio
--             plays `stoneBeat` when each one changes: Ability_Gargoyle on the dive,
--             Gargoyle_StoneLand on the landing (a flight a hit ends has no sdLand: no landing)
--
-- Every delay is a difference of two stamps the simulation wrote in the same step, so the clock
-- they were written on does not matter. A difference outside 0..MAX_DELAY is not trusted: the
-- release beat then plays at once and an end beat is skipped.

export type Beat = { cue: string, delay: number, guard: string? }

local SoundRegistry = require(script.Parent.SoundRegistry)

local MonsterAudioCues = {}

MonsterAudioCues.MAX_DELAY = 3
MonsterAudioCues.REFORM_LEAD = 0.15
MonsterAudioCues.BURST_DELAY = 0.05
MonsterAudioCues.GUST_IMPACT_WINDOW = 0.6 -- seconds after gsFired a hit counts as the gust's

local function span(get: (string) -> any, attribute: string): number?
	local at, mark = get("abAt"), get(attribute)
	if typeof(at) ~= "number" or typeof(mark) ~= "number" or mark <= 0 then
		return nil
	end
	local delay = mark - at
	return if delay >= 0 and delay <= MonsterAudioCues.MAX_DELAY then delay else nil
end

-- The beats for an ability use by `monster`, read through `get` (GetAttribute on the actor).
function MonsterAudioCues.ability(monster: any, get: (string) -> any): { Beat }
	if monster == "werewolf" then
		return { { cue = "Ability_Werewolf", delay = span(get, "pwStart") or 0 } }
	elseif monster == "witch" then
		return { { cue = "Ability_Witch", delay = 0 } }
	elseif monster == "ghost" then
		local out: { Beat } = { { cue = "Ability_Ghost", delay = 0 } }
		local ends = span(get, "phEnd")
		if ends then
			table.insert(out, { cue = "Ghost_PhaseEnd", delay = ends })
		end
		return out
	elseif monster == "skeleton" then
		local out: { Beat } = {
			{ cue = "Ability_Skeleton", delay = 0 },
			{ cue = "Skeleton_Burst", delay = MonsterAudioCues.BURST_DELAY },
		}
		local ends = span(get, "collEnd")
		if ends then
			table.insert(out, {
				cue = "Skeleton_Reform",
				delay = math.max(0, ends - MonsterAudioCues.REFORM_LEAD),
				guard = "collEnd",
			})
		end
		return out
	elseif monster == "vampire" then
		-- Bat Burst has its own cue; until that sound is uploaded (id 0 = silent) it keeps playing
		-- the Werewolf's sharp air rush (the closest approved cue to a short, committed burst) so
		-- nothing that sounds today goes silent. Hop 2 plays it again from the presentation
		-- profile.
		local own = "Ability_Vampire"
		return { { cue = if SoundRegistry.silent(own) then "Ability_Werewolf" else own, delay = 0 } }
	elseif monster == "mummy" then
		return { { cue = "Ability_Mummy", delay = 0 } }
	elseif monster == "patchwork" then
		return { { cue = "Ability_Patchwork", delay = 0 } }
	elseif monster == "scarecrow" then
		return { { cue = "Ability_Scarecrow", delay = 0 } }
	elseif monster == "slime" then
		return { { cue = "Ability_Slime", delay = 0 } }
	end
	return {}
end

-- The Gargoyle's Stone Drop beats, by the stamp that carries them: `sdDive` (the dive's start) and
-- `sdLand` (the landing). A stamp that is not a positive time (the 0 written at the press) has no
-- beat.
function MonsterAudioCues.stoneBeat(attribute: string, value: any): string?
	if typeof(value) ~= "number" or value <= 0 then
		return nil
	end
	if attribute == "sdDive" then
		return "Ability_Gargoyle"
	elseif attribute == "sdLand" then
		return "Gargoyle_StoneLand"
	end
	return nil
end

return table.freeze(MonsterAudioCues)
