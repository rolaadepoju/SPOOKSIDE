# State transitions (player slice)

> **Updated 2026-10-14:** public Casual now runs inside the Hub server. PLAY joins that server's own round and never travels: no "Finding server", "Teleporting", travel card or auto-join on arrival for Casual; Play again is **Play next** (the next same-server round) and Back to Hub stays on the same server. Travel states here still apply to Ranked and Custom. Canonical: [HUB_HOSTED_CASUAL](../../architecture/HUB_HOSTED_CASUAL.md).


Part of the [overnight player-slice spec](README.md). Four diagrams: the player's journey across places, the per-player screen machine on a match-running place (what `src/shared/UX/MatchScreens.luau` implements), the results/decision machine, and graduation. Every transition names its trigger; triggers in `code` are runtime facts at `feb2b5c`, and *italic* triggers are missing runtime (see [CONTRADICTIONS.md](CONTRADICTIONS.md)).

## 1. Journey across places

```mermaid
flowchart TD
    J([Join experience]) --> R[Router · LD-01]
    R -->|"profile ready, Level 1–4 (PlayerRouting.onJoin)"| B0
    R -->|"Level ≥ 5, not graduated"| HG
    R -->|graduated| H
    R -->|"profile fails → kick (ERR-02)"| X([Rejoin])

    subgraph Beginner["Beginner place: First Haunt"]
      B0{first arrival?} -->|"no saved monster"| P[FTUE-02 first pick]
      B0 -->|returning| BH
      P --> L[FTUE-L lessons]
      L -->|"Tutorial.Completed (*needs stage events*)"| BH[BEG-01 Beginner HUD]
      L -.->|"degraded: hooks missing"| BH
      BH -->|"PLAY: join this server's match"| BM[[Beginner match · §2]]
      BM -->|"Closed, Level < 5"| B4[BEG-04]
      B4 -->|"Play again → beginner.next"| B0
      B4 -->|"Back to Yard"| BH
      BM -->|"Closed, graduation pending"| G0[GRAD-00 → LD-GRAD]
    end

    G0 -->|"teleport, purpose graduation"| HG
    G0 -.->|"attempt fails: server re-sends every 2 s"| G0

    subgraph Hub["Hub place"]
      HG[GRAD-01 ≤ 8 s] -->|"graduation.complete once"| H
      H[HUB-01 Hub HUD] -->|"PLAY → casual.join"| C10[CG-10 joining]
      C10 -->|"MATCH_UNAVAILABLE (map planned)"| H
      C10 -->|"staging teleporting"| LD2[LD-02 travel]
      C10 -->|"teleportFailed"| H
      P11[HUB-11P Play Again arrival] -->|"3 s, auto casual.join"| C10
      P11 -->|Cancel / refusal| H
    end

    LD2 --> MM[[Match place · §2]]
    MM -->|"Play again: marker + hub.return"| P11
    MM -->|"Back to Hub / 45 s auto-return"| H
```

## 2. Per-player screen machine on a match-running place

Driven by `MatchState.Phase` (instant) plus the `staging` push (2 s tick, Match place only) and `MatchState.Completion`. Implemented and tested in `MatchScreens.screen`.

```mermaid
stateDiagram-v2
    [*] --> LS01: Waiting / Loadout
    LS01: LS-01 Monster + Attack select
    LS01 --> LS03: READY (RequestLoadout ok)
    LS03: LS-03 Ready (timer unchanged)
    LS03 --> LS01: Change / B
    LS01 --> LS05: Locked
    LS03 --> LS05: Locked
    LS05: LS-05 Locked in
    LS05 --> MT01: Loading
    MT01: MT-01 Loading → Intro → Countdown
    MT01 --> HUDK: Live (GO!)
    HUDK: HUD-K Keep HUD
    [*] --> JIP01: staging quickLoadout (joined after lock)
    JIP01: JIP-01 quick loadout (8 s)
    JIP01 --> HUDK: confirm / 8 s
    HUDK --> PM01: Ending
    PM01: PM-01 TIME! / WINNER!
    PM01 --> Results: Outro
    state Results {
      PM05: PM-05 placement chip
      PM10: PM-10 Top 3
      PM20: PM-20 Scoreboard
      PM30: PM-30 Rewards
      PM05 --> PM10: Podium or local skip
      PM10 --> PM20: Scoreboard or local skip
      PM20 --> PM30: Rewards or local skip
    }
    Results --> Decision: Closed
    state Decision <<choice>>
    Decision --> PM40: Match place
    Decision --> BEG04: Beginner place
    Decision --> GRAD00: graduation pending
    PM40: PM-40 Play again / Back to Hub
    BEG04: BEG-04 Play again / Back to Yard
    GRAD00: GRAD-00 Spookside is calling…
    PM40 --> LD04: hub.return or returnsAt (staging returning)
    LD04: LD-04 heading back
    [*] --> PM37: Completion = aborted
    PM37: PM-37 Match cancelled
```

Rules the machine enforces (see `tests/PlayerSliceScreens.spec.luau`):

- The phase wins over a lagging staging push (`Locked` shows `LS-05` even if staging still says `loadoutSelect`).
- A joiner after the lock never sees `MT-01`; Ranked never shows `JIP-01`.
- Local skip moves only forward through `PM-05 → PM-10 → PM-20 → PM-30`, never past `PM-30` before `Closed`, and `PM-01` is not skippable.
- `Completion = aborted` overrides everything with `PM-37`.

## 3. Post-match decision

```mermaid
flowchart LR
    C([Closed]) --> GP{graduation pending?}
    GP -->|yes| G[GRAD-00: no buttons]
    GP -->|no| PM{"party member? (not detectable on Match servers yet)"}
    PM -->|yes| W["Waiting for your party leader… + Leave party"]
    PM -->|no| PL{place}
    PL -->|Beginner| BG["Play again → beginner.next · Back to Yard"]
    PL -->|Match| FL{flow / options}
    FL -->|"Casual + returnHub"| CA["Play again → marker + hub.return · Back to Hub → hub.return"]
    FL -->|"Ranked + playAgain"| RK["Play again → ranked.playAgain · Back to Hub (not in slice)"]
    FL -->|"Custom + returnHub"| CU["Back to Hub only (not in slice)"]
    FL -->|no options| NO["summary only (unconfigured place)"]
```

Implemented and tested in `MatchScreens.decision`. Casual has no direct rematch path in the runtime (`Staging.options` gives Casual only `returnHub`), so Play Again always goes through the Hub.

## 4. Graduation

```mermaid
stateDiagram-v2
    [*] --> Beginner: Level 1–4
    Beginner --> Pending: settlement or a claim crosses Level 5
    note right of Pending
      derived: Level ≥ 5 and not Beginner.Graduated
      never moved while the Beginner match runs
    end note
    Pending --> Results: match finishes (PM-30g in Rewards)
    Results --> Leaving: Closed (GRAD-00, push graduation leaving)
    Leaving --> Travel: teleport, purpose graduation (≤ 3 attempts)
    Travel --> Leaving: attempts fail, server re-sends on its next 2 s tick
    Travel --> Sequence: Hub arrival, push graduation pending
    Pending --> Sequence: next join (Router routes Level ≥ 5 to the Hub)
    Sequence --> Graduated: graduation.complete (end or skip)
    Sequence --> Pending: left before complete (replays next arrival)
    Graduated --> [*]: normal Hub; never replayed
```

`GRAD-01` is one ≤ 8 s sequence for every arrival (first-time or interrupted), so the slice does not need the arrival-purpose flag (F-18). `GRADUATION_NOT_PENDING` on `graduation.complete` is ignored silently.
