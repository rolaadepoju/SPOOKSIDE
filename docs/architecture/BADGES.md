# Roblox badges (launch set)

Eight achievement badges, because Roblox gives only a few free badge creations per experience per day (more cost Robux, which is not spent). Back to [[00_HOME]].

| Key | Name | Description | Trigger |
|---|---|---|---|
| `welcome` | Welcome to Spookside | You walked through the gate and into the town. The night is only beginning. | first Hub arrival after the tutorial / THE YARD |
| `first_keep` | First Keep | Played a Keep the Pumpkin round to the end and kept the glow in the fight. | first official public Keep round, finished and actively played |
| `first_win` | Top of the Night | Won your first public round. The town will remember it until morning. | Keep first place, or the winning Capture team (teammates included) |
| `first_capture` | Stolen Glow | Carried a pumpkin all the way home in Capture the Pumpkin. | first credited capture (`modeStats.captures > 0`) |
| `yard_graduate` | Yard Graduate | Rang the bell, passed the Graduation Gate and left THE YARD behind. | `Beginner.Graduated` |
| `level_ten` | Night Regular | Reached Account Level 10, where Ranked opens its doors. | Account Level 10 (checked against the Ranked unlock default by spec) |
| `first_mastery` | First Mastered | Lit every candle on a monster's Mastery track. | any track at `MonsterMastery.MAX_LEVEL` |
| `all_ten` | Whole Crooked Crew | Own all ten monsters. The whole crew is finally on the bench. | all of `LaunchCatalog.monsterIds()` owned |

Later additions (kept out for the free quota): First Ranked placement, First Night.

## Code

- `Catalog/BadgeCatalog` (names, rules), `Economy/BadgeIds` (ids per universe, **all 0 = not created**), `Meta/BadgeRules` (pure rules), `Platform/BadgeAwarder` (server, behind `Ports.BadgePort`; Roblox adapter `RobloxServices.badges`).
- Rules read the profile plus a server-built event. `BadgeRules.settlementEvent` yields an event only for an official (Casual or Ranked), finished, active, non-practice entry: Custom, solo practice and abandoned or passive players earn no match badge. A Capture win is the team outcome, not placement.
- Record: `Store.Badges[key]` (additive, no version bump): absent = not earned, `0` = earned and pending, `> 0` = confirmed. Earned is written before the first yield, confirmed only after `AwardBadge` or `UserHasBadgeAsync` succeeded. Failures fail closed and retry at the next hook, at most once per 60 s per badge. An id of 0 skips the call but still records "earned", so the badge is awarded once the id is pasted.
- Hooks (all server-side, never from a remote payload): `PostMatch.run` (settlement, level, Mastery), `graduation.complete`, `store.buyMonster`, Hub arrival in `PlatformRuntime.arrive`. Analytics: `badge_awarded { userId, badge }`.
- Spec: `tests/Badges.spec.luau`.

## Creator Hub (per universe: SPOOKSIDE DEV and SPOOKSIDE)

**Status 2026-10-21:** all eight exist in both universes (ids in `Economy/BadgeIds`; the last three created in the 2026-10-21 free GMT window). Never pay the 100 Robux for a sixth badge in a day. Live awards observed 2026-10-21 through `badges.roblox.com/v1/users/{id}/badges/awarded-dates` for the owner's test account: production Welcome to Spookside and Yard Graduate (2026-10-20 08:16 UTC), DEV Welcome to Spookside, Yard Graduate and Night Regular (2026-10-21 01:47 UTC). First Keep, Top of the Night, Stolen Glow, First Mastered and Whole Crooked Crew have not been earned live by that account.

Create each badge with the name and description above and the image `art/launch/badges/<key>_512.png`, then paste the id into that universe's table in `src/shared/Economy/BadgeIds.luau`. Art generator: `node art/launch/source/achievements.mjs`; review sheet `art/launch/badges/review_sheet.png`.
