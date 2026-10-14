# Match staging: Current Game and Ranked

The player-facing path from a Hub portal to the post-match choice, as one stage per player that the server pushes and the Figma loading, loadout, transition and results screens render. Back to [[00_HOME]]. Flows: [[PLACE_AND_MATCH_ARCHITECTURE]] §5–6. Platform services: [[PLATFORM_AND_META_SERVICES]]. Hub layer: [[HUB_AND_BEGINNER]].

> **Updated 2026-10-14:** public Casual runs in the Hub server (no teleport). See [[HUB_HOSTED_CASUAL]]. The Hub-to-Match staging below applies to Ranked, Custom and dedicated Casual sessions (tests, events), not to normal PLAY.

## 1. Contract (`src/shared/Platform/Staging.luau`, push topic `staging`)

Every push is `{ version, flow, stage, ... }`. The server derives the stage from its own facts; a client never reports one. Pushes are deduplicated per player (`Platform/StagingPublisher`), so the 2 s platform tick costs nothing when nothing changed. Deadlines for the loadout timer and phases are read from the match service's published `ReplicatedStorage.MatchState` (`Phase`, `PhaseEndsAt`), which the client already renders.

| Stage | Where | Extra data |
|---|---|---|
| `idle` | Hub | — |
| `searching` | Hub (Ranked) | `modeId`, `since` (server enqueue time; count up) |
| `matchFound` | Hub (Ranked) | `modeId`, `mapId` |
| `teleporting` | Hub | `modeId`, `mapId` (dedicated Casual only; never after a public Casual PLAY) |
| `arriving` | Match | Ranked: `expected`, `arrived`, `loadDeadline` |
| `loadoutSelect` | Match | `modeId`, `mapId` (deadline from `MatchState`) |
| `quickLoadout` | Match | join-in-progress only, first `QUICK_LOADOUT_SECONDS` (8 s) after arrival |
| `locked` | Match | — |
| `transition` | Match | loading transition, map intro, countdown |
| `playing` | Match | — |
| `results` | Match | Ending → Outro → Top 3 → Scoreboard → Rewards |
| `postMatch` | Match | `options` (`playAgain`, `returnHub`, `nextBeginner`), `returnsAt`. As of 2026-10-14, Casual sends `returnHub` and the client offers Play again through `casual.playAgain`. Beginner servers send no `postMatch`: they start the next round on the same server (`Match/MatchCycle`). |
| `returning` | Match | the automatic return to the Hub started |

Payloads never carry access codes, private server ids or MMR (asserted by a spec).

## 2. Casual: Current Game

> **Stale for public Casual (2026-10-14):** PLAY no longer travels. It joins this Hub server's own round (SOCIAL → QUEUED → LOADOUT → READY → PLAYING → POSTMATCH, driven by `CurrentGame` and the `CasualState` attribute); see [[HUB_HOSTED_CASUAL]] §4–7. The `CasualStore` plan, reservation and teleport below apply only to dedicated Casual sessions.

**Fresh match** (`flow = casualFresh`):

```
Hub: casual.join → CasualStore.plan (seat hold) or create (reserve) → teleport      [teleporting]
Match: admitted (MatchAdmission) → Waiting                                          [arriving]
       Loadout: RequestLoadout{monster, attack, skin}, timer                       [loadoutSelect]
       Locked: last valid choice or the safe default (Loadout.resolve)             [locked]
       Loading → Intro → Countdown                                                 [transition]
       Live                                                                         [playing]
       Ending (settle + save) → … → Rewards                                        [results]
       Closed → choice window, then automatic return to the Hub                    [postMatch → returning]
```

**Join-in-progress** (`flow = casualJoinInProgress`): the Hub's selection marks the plan `inProgress` when the chosen match is past the lock. On arrival the match service resolves the player's saved loadout (or the safe default) and spawns them safely; they may change it once ([[NEXT_IMPLEMENTATION_PLAN]] §2). The staging shows `quickLoadout` for 8 s, then `playing`. No shared intro or countdown is replayed for them, and current players are never interrupted. A reconnecting player keeps how they first joined (no quick loadout for an original player).

**Ready/timer** (seam for the match lane): `Staging.loadoutDeadline(phaseEndsAt, now, ready, present, grace)` shrinks the remaining loadout timer to a short grace once every present player has locked a choice. It never extends the timer, so an AFK player can never hold the lobby. The match service applies it when it adds a ready signal; nothing here changes the lifecycle.

## 3. Ranked

```
Hub portal: query.hub.ranked (eligibility, unmet requirements) → ranked.queue      [searching]
Hub (leased matchmaker): RankedQueue.formMatches → reserve (closed policy, expected roster)
Hub: assignment polled → push + teleport                                            [matchFound → teleporting]
Match: only expected players admitted; RankedRoster load timeout                    [arriving: expected/arrived]
       start → Loadout → Locked → Loading → Intro → Countdown → Live                [loadoutSelect … playing]
       results (RP lines from settlement)                                           [results]
       Closed: ranked.playAgain (requeue from the Match server) | hub.return       [postMatch]
```

- **No Ranked social Hub, no random join-in-progress**: `MatchAdmission` refuses anyone not on the expected roster; `Staging.matchStage` never returns `quickLoadout` for Ranked.
- **Reconnect** stays as specified ([[PLATFORM_AND_META_SERVICES]] §6): the Router follows a live Ranked slot first; the original player reclaims their slot; slow loaders keep it for the reconnect window.
- **Teleport failure** before arrival excuses the player (no abandon) and frees the queue; their staging resets so a requeue publishes again.
- Ranked math is unchanged.

## 4. Post-match flow (one sequence, one timer)

```
Live ends → Ending: result frozen (no yield); settlement starts on its own thread
          → Outro → Podium → Scoreboard → Rewards      lifecycle timers, server time only  [results]
          → Rewards holds ≤ 30 s past its deadline only while settlement is unfinished
          → Closed → choice window (45 s, TUNABLE)                                          [postMatch]
                       Ranked: Play Again (ranked.playAgain) | Return to Hub (hub.return)
                       Casual/Custom: Return to Hub
          → timeout: everyone who has not chosen → Hub, purpose "results"                   [returning]
```

On a Hub-hosted public Casual round there is no teleport: Closed offers PLAY NEXT (`casual.playAgain`, queue the next same-server round) and RETURN TO HUB (`hub.return`, back to SOCIAL), and the 45 s timeout returns the player to SOCIAL on the same server ([[HUB_HOSTED_CASUAL]] §7).

- The presentation phases are `MatchLifecycle` durations; the choice window is `StagingPublisher.AUTO_RETURN_SECONDS`, which starts when the match service publishes `Closed`. Nothing else times the hand-off, and no client acknowledgement gates either (a client that fails to play an outro or the results never holds anyone).
- Settlement (local commit, or the relay for players owned elsewhere: [[PERSISTENCE]] §6) is done before `Closed` in practice (~25 s of results presentation); the Rewards hold covers a slow store and is bounded, so routing never waits forever. Leaving at any point never loses a result: it is committed or relayed by settlement, not by staying.
- Without a Hub id in PlaceConfig nothing is sent (the window still runs).

## 5. Seams for the match lane (not changed here)

| Seam | Status |
|---|---|
| `server.match.phase` written on every transition | Wired (staging reads it) |
| Ready signal → `Staging.loadoutDeadline` | Policy ready; needs a ready remote and the lifecycle deadline update in MatchService |
| `excuseFailedTeleports`, roster start/abort | Wired (unchanged) |
| Absent-player settlement through `SettlementRelay` | **Wired** 2026-10-13 (`Match/PlayerSettlement`, [[PERSISTENCE]] §6) |
| Settled results before the choice window | **Wired**: Rewards holds (≤ 30 s) until settlement finished |
