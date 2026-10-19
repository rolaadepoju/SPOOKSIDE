# Closed test QA plan

> Superseded (2026-10-19): this page is a historical snapshot. the launch roster is exactly ten monsters (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime); the Vampire is a launch monster, not DEV-only; the six non-starter monsters cost 600 Coins each. See docs/decisions/DECISION_LOG.md and docs/LAUNCH_DASHBOARD.md. The Hub tabs are PLAY, LOCKER, SHOP, MASTERY, PROFILE with no physical Ranked portal. the Ranked ladder is Unranked (5 placements), Bronze III, II, I, Silver, Gold, Platinum, Diamond (III to I each), Master, Nightmare, Spookside Legend; III is the entry division. The Wick, Haunted and Crowned ladder, RP and Night Fare no longer exist. Ranked needs 4 real players and unlocks at Level 10, tutorial complete and 10 Casual matches (LiveConfig ranked.minCasualMatches).

Acceptance for the [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) before the private closed test (CT-1). Builds on the existing checklists ([PLATFORM_STUDIO_VERIFICATION](../testing/PLATFORM_STUDIO_VERIFICATION.md), [PERSISTENCE_STUDIO_VERIFICATION](../testing/PERSISTENCE_STUDIO_VERIFICATION.md), [TESTING](../indexes/TESTING.md)) and the definition of done in [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §1. Back to [CANONICAL_STATE](CANONICAL_STATE.md).

## 1. Ground rules

- **Mechanical results are reported as mechanical results.** Until humans have played CT-1, nobody claims fun, balance or readability are validated ([PROJECT_STATE.md](../../PROJECT_STATE.md) "Testing policy").
- **Say how it was tested.** Every result names the client count, the place, the backend (memory or real DataStore) and the device. Multi-client Studio on one PC verifies server and replication behaviour, **never** client frame rate or device performance.
- **No device claim without the device.** Studio touch emulation is not evidence of mobile UX; a gamepad on PC is not evidence of console TV readability.
- **Private dev experience only.** Publishing, place creation, product creation and visibility changes need the developer's explicit approval at the time.
- **Persistence acceptance belongs to the local lane.** This plan depends on its result (§6) and does not repeat it.

## 2. Platform acceptance

Each row must pass on all three platforms unless marked.

| Area | PC (keyboard + mouse) | Mobile (real phone, landscape) | Console (real console on a TV; gamepad on PC only as a stated substitute) |
|---|---|---|---|
| First session S1–S18 | Completes with no developer help | Completes; no prompt sits under the thumbs; buttons appear progressively in the Yard | Completes with the gamepad only; every screen has initial focus and a back target |
| FTUE, all four monsters | Each monster finishes `attack` (Ghost without hitting anything) | Same | Same |
| Match HUD | Readable at 1920×1080 and 1366×768 | Readable at 844×390 and 640×360; nothing overlaps Roblox's own buttons; centre 60% × 60% free | Readable at couch distance (about 2.5 m); inside title-safe |
| Monster + Attack select | Pick and Ready before the timer | Ready in the right thumb zone | D-pad rail, A ready |
| Results | Scoreboard 16 rows without horizontal scroll | 16 rows fit 640×360 | TV two-column layout above 12 players |
| Hub | PLAY in one input; Gate reachable on foot | PLAY ≥ 72 pt above-left of Jump | Y shortcut; menu on View/Back verified on device |
| Settings | Every option changes and persists | Button size Small/Default/Large live preview | Sliders and toggles by D-pad |
| Throw aim | Throws follow the camera | Touch throw lands where intended in the Yard wheelbarrow drill at least as often as the developer judges acceptable (aim assist strength is still UNRESOLVED) | Stick aiming works |
| Glyphs | Keyboard glyphs | Touch hints | Xbox and PlayStation glyphs as available; switching input mid-session swaps glyphs |

## 3. Performance

Numbers are **PROVISIONAL** acceptance targets for CT-1 (the project has no locked device budgets yet). Record actual values every time; a miss is a finding with a fix or an explicit developer waiver.

| Place | Scenario | PC | Phone (lower-end reference) | Console | Server |
|---|---|---|---|---|---|
| **Crooked Suburb** | 16-player Current Game match, worst views (wide intro, plaza fight, Leaning Row) | ≥ 60 fps | ≥ 30 fps sustained; no thermal or memory crash over 3 consecutive matches | ≥ 30 fps | Stable step time, no growing backlog or memory; settlement finished before `Closed` without the 30 s hold in ≥ 95% of matches |
| **First Haunt** | 16 players in the Yard; and a 16-player split (Yard + match) | ≥ 60 fps | ≥ 30 fps | ≥ 30 fps | Stable with 16 practice pumpkins and personal fuses |
| **Hub** | 16 players in the plaza at the Gate | ≥ 60 fps | ≥ 30 fps | ≥ 30 fps | Portal refresh one MemoryStore list call per 10 s |
| Load times | Join → first control in the Yard; Hub → match intro | Record | ≤ 30 s to first control on the lower-end phone (PROVISIONAL) | Record | n/a |
| Memory | Client memory across 3 consecutive matches | No upward trend | No upward trend; record peak | No upward trend | No upward trend |

Lower-end phone reference: the developer picks one older, lower-memory phone actually available to test on and names it in the report; a mid-range phone is the second device. Known baseline: desktop Studio on the developer PC rendered Crooked Suburb at the 60 fps cap with ≈ 5 ms CPU and 10–11 ms GPU, single client, window focused ([crooked-suburb-kit.md](../art/environment/crooked-suburb-kit.md)); nothing else is measured.

## 4. Quality tier fallback

No HIGH/MEDIUM/LOW tiers exist (C-45). If the phone or console misses §3, the fix order is: decorative particles (fireflies, motes, chimney smoke) → window flicker and ambient sway → shadow-casting lights → far silhouettes. Telegraphs, the carrier beacon, the loose marker, the objective pumpkin and team indicators never reduce ([CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §5). A minimal two-step tier (Full / Reduced decoration) is enough for CT-1 if needed.

## 5. Multiplayer

| Clients | How | Must show |
|---|---|---|
| **1** | Studio solo and the dev experience | Every flow in §8 for a single player; graduation with a Level 4 test profile; settings persistence |
| **4** | Studio local server (Test → Server and Clients) | Four learners in the Yard cannot affect each other; a learner is never rostered mid-Yard; a 4-player Beginner match; 2 in a match + 2 joining in progress (quick selection, safe spawn, no intro replay for others); a party of 2 travels together; replication of skins, carry, attacks |
| **8** | Dev experience live servers with real clients (or a local server with 8 clients if the machine copes, stated) | A full Current Game match from Hub PLAY to Play again; a Beginner match with consecutive matches; the Hub portal states `CG-01…09`; Ranked-free Hub with 8 players; reconnect mid-match |
| **16** | Dev experience live servers with 16 accounts and devices **where practical**; otherwise a 16-client local server on one PC (valid for server and replication only) and the closest real-device count, both recorded | Spawn uniqueness and safety at 16; Hub at 16 with no plaza knockback; scoreboard 16 rows; server stability; settlement for 16 entries; client frame rate on the real devices present |

Human judgement (is it fun, is the hit tier readable, does a throw go "where I meant") is recorded in CT-1 by the testers, not claimed from these runs.

## 6. Persistence (depends on the local lane)

**Gate (owned by the local lane, not repeated here):**

- [PERSISTENCE_STUDIO_VERIFICATION](../testing/PERSISTENCE_STUDIO_VERIFICATION.md) checks 1–10 on the private dev experience, then 11–13 (relay across Match → Hub) once `PlaceConfig` holds the four place ids.
- [PLATFORM_STUDIO_VERIFICATION](../testing/PLATFORM_STUDIO_VERIFICATION.md) §0–§4 (setup, MemoryStore, remotes, teleports, reserved servers) and the reconnect sections.

**Slice scenarios to run after the gate passes (real DataStore):**

| # | Scenario | Expected |
|---|---|---|
| PS-1 | Leave in each first-session state S4–S18 and rejoin | Resume exactly as the `Reconnect` column of [NEXT_PLAYABLE_SLICE](NEXT_PLAYABLE_SLICE.md) §7 says |
| PS-2 | Leave during a Beginner match that crosses Level 5 | Rewards kept; next login → Hub → short graduation |
| PS-3 | Crash during graduation travel | Still pending; Hub arrival plays the short variant; `graduation.complete` sent once |
| PS-4 | Change settings in the Hub, rejoin, play a match | Settings applied in all three places |
| PS-5 | First pick, leave before any match, rejoin | Pick kept; no reveal replay |
| PS-6 | Play again bounce (match → Hub auto-join → match) | One settlement per match; no duplicate rewards; no stuck `TELEPORT_IN_PROGRESS` |
| PS-7 | Rollover with an unclaimed reached reward (if "earned is owned" ships) | Granted once under its normal key; a later manual claim is a no-op |
| PS-8 | Read-only (newer schema) profile | Play allowed; banner; nothing saved |

## 7. Accessibility

| Setting | Check |
|---|---|
| **Reduced Motion** (UI, new key) | Reveals become instant stamps; no wobble or overshoot; nothing lost |
| **Reduced Camera Motion** | Intro, outro, reveal and graduation use cuts or stills; no FOV punch; the snatch slow-motion is off |
| **Camera Shake** 0–100% | Scales every impulse; 0 removes all |
| **Reduced Flash** | Ink Snap darken frame and candle bursts removed or capped; nothing above 3 Hz anywhere, with or without the setting |
| **UI Scale** 80% and 140% | Every P0 screen readable and unclipped at both ends; text stays above platform minimums; +35% localization length still fits |
| **Audio categories** | Master, Music, SFX, UI and Ambience each change only their bus; 0 silences it; every meaningful cue still has a visual and optional cue text |
| **Subtitles / cue text** | Lit Fuse heat, incoming heavy attack, countdown and overtime cues have text when on |
| **Controller focus** | Every interactive screen: visible focus, initial focus, order, back target; nothing hover-only; toasts never steal focus from an open menu |
| **Mobile safe areas** | Notch on either landscape side; Roblox top-bar inset; nothing under Roblox's own buttons |
| **Mobile button size** | Small / Default / Large all reachable without moving hands; at most one accidental press in 5 minutes of play (a mechanical count by the developer) |
| **Colour independence** | Nothing carried by colour alone (states use shape, text or icon too) |
| **Haptics** | Supplementary only; off changes nothing essential |

## 8. Flow and failure tests

| Flow | Cases |
|---|---|
| First session | S1–S18 happy path per platform; skip the reveal; idle at the first pick (auto-pick at 60 s); idle at every lesson (ladder L1–L4); wrong-input acceleration; leave and rejoin per state |
| Beginner loop | Play again on the same server (consecutive match); `beginner.next` to a fresh server; a lone player (fallback); party with mixed levels; a Level 5+ player self-teleporting into First Haunt is bounced |
| Current Game fresh | `CG-01…09` each reached; Ready shortens the timer, never extends it; timer expiry locks the last valid pick or the safe default |
| Current Game JIP | Join before and after the derived cut-off; quick selection keep and change; spawn protection ends on attack, dash or grab; no intro for the joiner; current players never interrupted; a joiner below the participation threshold sees the withheld reason, never silence |
| Results | Each beat; local skip; compact mode; withheld; aborted; the 30 s settlement hold engaged (force a slow store) |
| Play again | Auto-join bounce; party leader moves the party; member sees `Waiting for your party leader…` |
| Graduation | First-time, interrupted, already done, Level 5 between matches via a claim, party graduate |
| Failures | Teleport failure at each hop; profile not ready; read-only profile; MemoryStore throttling on the portal (stale board, join still re-checks); a match ending while a joiner travels (`ERR-08`); server shutdown during results (rewards saved at `Ending`) |

## 9. Security and server authority

- Clients cannot complete tutorial stages: `AttackDemonstrated`, `IntroSeen` and every stage event are server-observed (the intro signal can complete `intro` only).
- No remote accepts score, possession, XP, Coins, placement, results, playtime or tutorial progress from a client.
- `loadout.save` and `settings.update` validate shape, rate-limit and sanitize; an invalid loadout falls back to the last valid one, then the safe default.
- Yard practice objects cannot be grabbed by another learner; no learner can affect another.
- Customs, Shop, Battle Pass and Ranked queue intents refuse with the designed codes while hidden.
- The exploit test client from the greybox (faked reports) is rerun against the production gateway and removed afterwards.

## 10. Regression gate (every change)

`stylua --check src tests`, `selene src tests`, `node tools/tests/run-luau-tests.mjs`, `node tools/tests/typecheck.mjs`, and `rojo build` of every project. New pure modules (tutorial event mapping, Yard isolation rules, the derived JIP cut-off, rollover auto-grant, the auto-join intent) ship with headless specs.

## 11. Exit criteria for CT-1

| Severity | Meaning | CT-1 rule |
|---|---|---|
| S1 | Data loss, duplicate rewards, a stuck state with no way out, a security hole, a crash | Zero open |
| S2 | A flow step fails on one platform, a placeholder on the path, an unreadable P0 screen, a missed §3 target without a waiver | Zero open, or each waived in writing by the developer |
| S3 | Polish, minor copy, small visual issues | Logged; do not block |

CT-1 starts when §2, §3 (or waivers), §5 up to 8 clients (16 where practical, with the count stated), §6 (gate + PS-1…PS-8), §7, §8 and §9 pass, and the telemetry package in [CLOSED_TEST_TELEMETRY](CLOSED_TEST_TELEMETRY.md) is confirmed arriving at its destination.
