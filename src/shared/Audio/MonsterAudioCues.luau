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
--   vampire   Bat Burst (DEV-ONLY): Ability_Werewolf (the borrowed air rush) at once
--
-- Every delay is a difference of two stamps the simulation wrote in the same step, so the clock
-- they were written on does not matter. A difference outside 0..MAX_DELAY is not trusted: the
-- release beat then plays at once and an end beat is skipped.

export type Beat = { cue: string, delay: number, guard: string? }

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
		-- DEV-ONLY (Flags/DevTestGate). No dedicated Vampire sound is approved yet: Bat Burst
		-- reuses the Werewolf's sharp air rush (the closest approved cue to a short, committed
		-- burst); hop 2 plays it again from the presentation profile. Gap: docs/art/vampire/
		-- vampire-production.md.
		return { { cue = "Ability_Werewolf", delay = 0 } }
	end
	return {}
end

return table.freeze(MonsterAudioCues)
