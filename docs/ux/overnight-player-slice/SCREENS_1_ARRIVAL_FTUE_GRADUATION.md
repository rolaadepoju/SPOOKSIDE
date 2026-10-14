# Screens 1: arrival, first pick, FTUE, Beginner HUD, graduation

Part of the [overnight player-slice spec](README.md). Every screen uses the same 13-field block (see the README, "How to read a screen block"). Runtime facts were read on `integration/full-production` at `feb2b5c`; status words: **I** implemented, **M** missing, **S** specified elsewhere and still valid. Copy keys resolve in [COPY_DECK.md](COPY_DECK.md). Focus contracts are in [INPUT_MATRIX.md](INPUT_MATRIX.md).

Screens here: `LD-01` loading and profile ready · `FTUE-02` first monster choice · `FTUE-L` lesson HUD and the attack objective · `BEG-01` Beginner HUD · `PM-30g` / `GRAD-00` / `LD-GRAD` / `GRAD-01` graduation.

---

## LD-01 Loading and profile ready

| Field | Spec |
|---|---|
| **Purpose** | Cover every wait between "Roblox started the game" and "the player can act" with one calm, branded card, and never show an empty world. Covers the Router hand-off, profile load on any place, and the first frame of the Beginner, Hub or Match place. |
| **Player state** | Just joined (Router, no character since `387d2da`), or arrived on any place while `ProfileSystem` is still acquiring the session lock. `ArrivalRouter` answers `wait` until the profile is ready (I). Profile-dependent intents answer `PROFILE_NOT_READY` (I). |
| **Hierarchy** | 1. SPOOKSIDE wordmark (owned artwork, never localized) · 2. loading mark: one pair of carved eyes blinking every 2 s · 3. one flavour line (`ld.*`, rotates at most every 4 s) · 4. after 20 s only: a calm reassurance line. Nothing else: no tips wall, no percentages, no server or place names. |
| **Primary action** | None. Nothing to press. |
| **Secondary actions** | None. Roblox's own menu stays available (we never cover or capture it). |
| **Copy** | `ld.flavour.*` (5 lines), `ld.still` "Still lighting the lanterns…" (after 20 s), `ld.stillLong` "Taking longer than usual. Your progress is safe." (after 45 s). Kick text: `err.profileUnavailable` (`ERR-02`), `err.sessionMoved` (`ERR-23`). |
| **Error state** | Profile cannot load after retries: the server kicks with a message (I), today with a raw reason appended (F-23, M). Lease held elsewhere: the card simply keeps waiting (I: quiet retry and hand-over). Router teleport fails: `PlatformRuntime.arrive` retries with backoff while the player is present (I, `387d2da`); the card stays up, and after 20 s shows `ld.still`. Never a modal, never a spinner alone. |
| **Controller** | No focusable nodes. Any input is ignored (it must not leak into the next screen: the next screen ignores inputs that were already held when it appeared). No focus contract needed (`FocusGraph` rejects a screen with no nodes on purpose). |
| **Landscape phone** | Wordmark centred in the upper half, eyes below, flavour line at `type/body-m` (15 pt) inside the safe area; nothing in the bottom 25% where thumbs rest. Portrait is not designed. |
| **Accessibility** | Blink is 0.5 Hz, under the 1 Hz UI cap; Reduced Motion: eyes static open, flavour line swaps by cross-fade. Reduced Flash: no change needed (no flash). Text ≥ platform minimum at UI Scale 0.8. The DEV place-role label (`ece90f7`) is developer-only and must never render for players. |
| **Transition in / out** | In: replaces Roblox's default loading screen as early as possible. Out: an ink wipe (300 ms; Reduced Motion: 150 ms fade) into the next screen: `FTUE-02`/`FTUE-L` on Beginner, `GRAD-01` or `HUB-01` on the Hub, `LS-01` on a Match. Between places the same card is carried as the teleport GUI so the player never sees a blank frame. |
| **Runtime data** | Profile ready: none pushed to the client today (M: the client infers readiness from the first successful `query.state`/`query.hub`/`query.beginner`; poll at ≤ 1 per 2 s, each answering `PROFILE_NOT_READY` until ready, I). Arrival purpose: travels in teleport data (`purpose`, set by `TeleportCoordinator`); the arriving client can probably read it with `TeleportService:GetLocalPlayerTeleportData()` (verify in Studio); nothing reads it today (OPS-45). Engine: a `ReplicatedFirst` loading script and `TeleportService` teleport GUI (verify both APIs in current Roblox docs and in Studio before building; `default.project.json` maps no `ReplicatedFirst` today). |
| **Analytics** | Existing: `hub_entered` (server). Proposed: `ux_error_shown { errId = "ERR-02" }` cannot fire (the player is gone); count kicks server-side instead. Measure time from join to first actionable screen as `ux_first_action`'s baseline. |

**Degraded mode (tonight):** until the client has its own card, Roblox's default loading screen shows, then an empty world. Acceptable for internal tests only; not for CT-1.

---

## FTUE-02 First monster choice

**Decision applied (brief, 2026-10-14):** the player chooses the first monster **before** the tutorial. This settles reconciliation decision D-05 the way it recommended.

| Field | Spec |
|---|---|
| **Purpose** | Give a brand-new player ownership of a monster in under 30 seconds, before any lesson, so every lesson after it uses *their* monster and their attack. |
| **Player state** | First arrival on the Beginner place; tutorial stage `intro` not done and no saved monster (`Loadout.Monster == nil`). Onboarding phase `firstLogin` (derived, I). |
| **Hierarchy** | 1. Four tarot cards in catalog order (Werewolf, Witch, Ghost, Skeleton), all live; **no "???" teasers and no attack strip** on this variant. 2. Focused card: turns to 0°, lifts, plays its painted portrait's select loop; a 3D hero preview above the rail shows the monster's idle and a 1 s attack loop. 3. Under the hero: name (`displayName`), title (`title`), one-line role (`role` from `MonsterCatalog`). 4. **PICK** button. 5. Sub-line: "Switch any time between matches." |
| **Primary action** | **PICK** (confirms the focused card). |
| **Secondary actions** | None. No Back, no skip, no "random". After 20 s idle the focused card pulses once (≤ 1 Hz); after 60 s idle the focused card is picked for the player (`ls.pickedForYou`). |
| **Copy** | `ftue.pick.title` "Pick your monster" · `ftue.pick.sub` "Switch any time between matches." · `ftue.pick.confirm` "PICK" · names, titles and roles from `MonsterCatalog` (`displayName`, `title`, `role`; English literals today, they need localization keys, OPS-39) · `ls.pickedForYou` "We picked for you: {monster}". |
| **Error state** | Save fails (an error, a timeout or a refusal reason): keep the choice locally, show inline `Couldn't save that. Trying again…` and retry once; on a second failure continue into the Yard with the choice kept on the client and re-send at the next safe moment (the match loadout pre-fills it). Never block the Yard on a save. `RequestLoadout` answers ok even when the profile write is refused (read-only), so a read-only pick looks saved and is re-resolved at the lock (OPS-43, OPS-15). `PROFILE_NOT_READY`: PICK shows the loading mark until ready. |
| **Controller** | Initial focus: the first card (Werewolf) for a new player; there is no "current pick" yet. Left/right move through the four cards (wraps, ≤ 8 cards); down from any card → PICK; up from PICK → the last focused card. A / Enter / tap on PICK confirms; A on a card focuses PICK (two presses to commit, so a mashed A from loading cannot pick). Back: does nothing (`none`, reason "first pick is required"); the screen is timed by the 60 s auto-pick, so it cannot strand anyone. |
| **Landscape phone** | Horizontal fan of four cards across the lower 45% (≥ 120 × 200 pt each, all four visible without scrolling at 844 × 390 and 640 × 360). Hero preview upper-left, name/title/role upper-right. PICK ≥ 56 pt in the right thumb zone, never under the fan. Tap a card = focus; tap PICK = commit. |
| **Accessibility** | Each card carries its name as text (not portrait only). Selected state = check stamp + carved notch (shape), not colour. Reduced Motion: no card turn or tilt animation (static tilt stays), hero preview holds the idle pose; the attack loop is replaced by a still with the attack name. Reduced Flash: attack loop plays without its impact-frame darken. |
| **Transition in / out** | In: after `FTUE-01` reveal (or straight after `LD-01` if the reveal is not built). Out: the picked card flips, the monster steps out onto the porch, camera settles behind it (≤ 1.2 s; Reduced Motion: cut) → `FTUE-L` movement lesson. |
| **Runtime data** | `MonsterCatalog` live entries (I, client-readable in `ReplicatedStorage.Shared`). Save path: **M**: no intent saves a loadout outside a match (`loadout.save`, F-07). Interim on the Beginner place only: `RequestLoadout` is registered there (Beginner runs the match runtime) but accepts only roster members in `Waiting`/`Loadout`, plus one change from a member admitted after the lock (I); outside that window the client keeps the pick and the next lock uses it once F-07 lands. Without any save, a new profile plays Werewolf by `Loadout.globalDefault` (I). |
| **Analytics** | Proposed `ux_ftue_monster_picked { monster, secondsToPick, autoPicked }`. Existing `loadout_locked` fires only at the match lock (I). |

---

## FTUE-L Lesson HUD and the attack objective

The Yard lessons share one HUD. This block specifies that HUD, then the attack lesson in full because the brief makes its wording canonical.

| Field | Spec |
|---|---|
| **Purpose** | Teach each universal action by doing it once: one short prompt, one lit target in the world, no paragraphs. |
| **Player state** | In the Yard, tutorial not complete, at the station of the first unfinished stage. Stages and order are `TutorialFlow.STAGES` (I): `intro`, `movement`, `jump`, `dash`, `grab`, `throw`, `attack`, `possession`, `litFuse`, `practice`. |
| **Hierarchy** | 1. **Prompt note** bottom-centre (desktop/console) or beside the matching on-screen button (phone): input glyph first, then ≤ 5 words. 2. **World cue** on the target (candle-yellow, diegetic). 3. **Lesson lanterns** top-centre, one per lesson, lit as each completes; no numbers, no "step 3 of 10". 4. Fallback layers only when earned (L1–L4, timers below). |
| **Primary action** | The lesson's own gameplay action (Move, Jump, Dash, Grab/Throw, Monster Attack). No UI button. |
| **Secondary actions** | Settings and Help stay reachable from the Beginner menu (`BEG-01`); opening any menu hides the prompt and pauses fallback timers. No skip for first-time players (`TutorialFlow.canSkip` is false below Level 5, I). |
| **Copy** | Per stage, `tutorial.*` in [COPY_DECK.md](COPY_DECK.md) §2. The attack lesson is below. |
| **Error state** | Stage event never arrives (server not hooked): see "Degraded mode". Client shows success optimistically on the matching local input and re-shows the prompt if the server has not confirmed within 2 s. Disconnect: resume at the first unfinished stage at its station (persisted in `Tutorial.Steps`, I). |
| **Controller** | No focusable nodes during lessons (gameplay owns the stick). L4 "Need a hand?" adds one focusable button, **Help** (opens `HLP-01` controls card for the active input; Back closes it and returns to the lesson). |
| **Landscape phone** | Buttons appear progressively: Jump at the jump lesson, Dash at dash, Grab at grab, Attack at attack; after the Yard all stay. The prompt note sits beside its button with a carved-light ring on the button itself; never under the thumbs. Lesson lanterns top-centre inside the safe area, below Roblox's top bar. |
| **Accessibility** | Glyphs swap live with the last input type. Prompt text ≥ `type/body-l`. Success = check stamp + lantern lit + short "pop" sound with its visual twin. Reduced Motion: note fades instead of sliding; L1 bob becomes a static enlarged glyph. Subtitles on: every lesson sound cue has a caption line. |
| **Transition in / out** | In: 0.6 s after the previous lesson's success stamp. Out: check stamp on the note (180 ms + settle), lantern lights, note leaves; after `practice` all lanterns flare and the Match Gate opens (`FTUE-20`, the Beginner HUD's gate state). |
| **Runtime data** | Tutorial status: `query.state.onboarding` and `query.beginner` (I). Stage events: **M**: nothing in `src/` calls `TutorialFlow.record` (C-12 in the reconciliation register, still true at `feb2b5c`). Practice pumpkin, scarecrows, stations: **M** (Yard runtime F-11, Yard art). |
| **Analytics** | Existing but never emitted: `tutorial_started`, `tutorial_step`, `tutorial_complete` (defined in `AnalyticsEvents`, no emitter, I/M). Proposed: `ux_tutorial_prompt { stage, level }`, `ux_first_action { action, secondsSinceControl }`. |

### Fallback ladder (timers TUNABLE, count only while the lesson is active and no menu is open)

| Level | When | What happens |
|---|---|---|
| L0 | Lesson starts | Prompt note + world cue |
| L1 | 8 s without success (4 s if the player is pressing other actions) | Glyph enlarges, note bobs once; phone: an ink arrow points at the button; the **station hint** line appears (attack lesson below) |
| L2 | 16 s | Ink-sketch demo of the action at the target, 2 s loop |
| L3 | 30 s | Environment assist (scarecrows shuffle closer; the Ghost's broom slows) |
| L4 | 60 s with no input at all | "Need a hand?" note with **Help** (controls card). Never auto-skips, never kicks |

### The attack lesson: "Use your monster attack"

**Canonical objective (brief):** the lesson objective reads **"Use your monster attack"** for every monster. It never says "hit", "knock" or "pounce something", because Phase Glide hits nothing and the lesson must be finishable by every monster on the first try.

| Monster / attack | Prompt note (glyph + objective) | Attack name caption | Station hint (L1) | Demonstrated when (server, proposed `AttackDemonstrated`) | Guaranteed fallback |
|---|---|---|---|---|---|
| Werewolf / Pounce | `[Attack] Use your monster attack` | Pounce | Pounce toward the scarecrows | The lunge executed and its path came within the Pounce hit radius (4.5 studs) of a practice scarecrow | The second completed lunge, anywhere |
| Witch / Hex Gust | `[Attack] Use your monster attack` | Hex Gust | Gust toward the scarecrows | The gust released with a scarecrow inside the cone (12 studs, 30° half-angle) | The second release |
| Ghost / Phase Glide | `[Attack] Use your monster attack` | Phase Glide | Glide through the broom | A full 0.6 s glide ran without interruption and crossed the broom lane | The second completed glide in the station |
| Skeleton / Rattle Apart | `[Attack] Use your monster attack` | Rattle Apart | Rattle apart by the scarecrows | The collapse completed and the reassembly shove fired with a scarecrow within 8 studs | The second completed collapse |

Rules:

1. The prompt is identical for all four; the attack **name** is a caption under it (`{attack}` from `AttackCatalog.displayName`), so players learn the name without the objective changing per monster.
2. Success needs a **completed use**, never contact with a gameplay body. Scarecrows are station props checked geometrically, not monsters (Pounce only hits monsters, `Pounce.luau`).
3. The fallback means the worst case is "use it twice". No player can be stuck here.
4. Success stamp: "{attack}!" (e.g. "Phase Glide!") on the note, the lantern lights, and the station reacts (scarecrow hat flies; the Ghost's broom passes through with a "whiff" puff).
5. The attack button shows its cooldown ring (Pounce 7 s, Hex Gust 6 s, Phase Glide 6 s, Rattle Apart 8 s: `AttackCatalog` tunables, read from data, never hardcoded) so a second press during cooldown does not feel broken.

Runtime status: `TutorialFlow` stage `attack` still completes on `AttackHit` (`TutorialFlow.luau:41`, I). **This is the blocker for Ghost** (contradiction OPS-01 in [CONTRADICTIONS.md](CONTRADICTIONS.md)); the server event above is a runtime follow-up, not UI work.

### Degraded mode (no tutorial hooks yet)

Until the server feeds `TutorialFlow`, the Yard cannot run as specified. For internal tests only: first pick (`FTUE-02`), then straight to the Beginner match with first-time tips (`TIP-*`, [SCREENS_3](SCREENS_3_MATCH_AND_RESULTS.md)) and the controls card on the Beginner menu. Do not show lesson lanterns that can never light.

---

## BEG-01 Beginner HUD (between matches, in First Haunt)

| Field | Spec |
|---|---|
| **Purpose** | Show a Level 1–4 player where they stand and what to do next: play the next match, with the road to Spookside visible but never pushy. |
| **Player state** | On the Beginner place, tutorial complete (or degraded mode), no match running for this player, or waiting for the next one. `query.beginner.next` should be `play` or `wait`, but today it is always `tutorial` for Level 1–4 because nothing records tutorial progress (OPS-44); until the Yard ships the client treats `tutorial` as `play`/`wait`, decided by `matchRunning`. |
| **Hierarchy** | 1. **PLAY** with the gate status line ("Match starting" / "Match in progress · 2:10 left" / "Next match in 0:40") · 2. Profile chip: portrait + level ring · 3. **Road to Spookside** chip: "Level 3 · 2 to go" · 4. Menu: Monster, Settings, Help (Rewards only when a reward flag is on) · 5. Toast slot. |
| **Primary action** | **PLAY** (joins the Beginner match: fresh → `LS-01`; in progress → join-in-progress quick loadout if allowed). |
| **Secondary actions** | Open Road to Spookside (`BEG-02`, read-only panel); Monster (the Locker variant of `LS-01`, no timer); Settings; Help. |
| **Copy** | `beg.gate.*`, `beg.road.chip`, `beg.road.title`, `beg.road.goal` "Spookside opens at Level {level}" (level from `graduationLevel`, never hardcoded), `hub.play`. |
| **Error state** | `query.beginner` fails or `PROFILE_NOT_READY`: HUD skeleton, PLAY disabled with "Loading your stuff…" (`ERR-01`). No match can start (the server is past `Closed` and runs one match per server today): PLAY reads "Finding your next match…" and calls `beginner.next` (a public Beginner server Roblox picks, not guaranteed fresh, OPS-42). `MATCH_IN_PROGRESS` from `beginner.next`: retry silently after `Closed` (`ERR-29`). Party member: "Your party leader picks the next match" (`PARTY_NOT_LEADER`). |
| **Controller** | Gameplay owns the stick and buttons while the HUD is up (First Haunt has the `GameplayInput` context, so **Y is the monster attack here and cannot be PLAY**). **View/Back** opens the menu with initial focus on PLAY (one press + A). Order PLAY → Monster → Road → Settings → Help; B closes the menu. Walking into the Match Gate also joins. |
| **Landscape phone** | PLAY (≥ 72 pt) above-left of Jump in the right thumb zone with its status line above it; profile chip top-left after Roblox's buttons; Menu button top-right; Road chip under the profile chip. Centre 60% × 60% clear. |
| **Accessibility** | Gate status is text, never colour alone. PLAY's disabled state always carries its reason. One pulsing element at most (PLAY after the Yard). Reduced Motion: no HUD deal-in, instant appear. |
| **Transition in / out** | In: after the Yard's last lesson (gate opens) or on a returning arrival (`BEG-05`: "Welcome back!" note for 2 s). Out: PLAY → ink wipe into `LS-01` (same server, no teleport) or the travel card (`beginner.next`). |
| **Runtime data** | `query.beginner` (status, levels to go, tutorial stage/progress, whether a match runs, `next`) (I). Gate countdown: `ReplicatedStorage.MatchState` `Phase`/`PhaseEndsAt` (I) via `Countdown`. Consecutive matches on one Beginner server: **M** (C-20; today a Beginner server runs one match, then `beginner.next` moves players to another public Beginner server, possibly one whose match already closed). |
| **Analytics** | Proposed `ux_play_pressed { source = "beginnerHud" }`, `ux_beginner_next { choice, waitSeconds, alone }`. |

---

## Graduation: PM-30g → GRAD-00 → LD-GRAD → GRAD-01

**Rule (LOCKED, brief and runtime agree):** reaching Level 5 never interrupts a match. Finish the match → results → rewards → graduation → Hub. The runtime keeps a Level 5 player in place until the Beginner match is `Closed` (`PlayerRouting.duringBeginnerMatch`, I) and then teleports them to the Hub with purpose `graduation` (`BeginnerRuntime.tick`, I).

**Length rule (this spec, tighter than [FTUE_AND_BEGINNER](../FTUE_AND_BEGINNER.md) §7):** the Hub sequence is **≤ 8 s** total and skippable after 1 s. 8 s is the runtime cap already registered for it (`SequenceRegistry` `generic_graduation`, `maxSeconds = 8`, `skippable = true`, I). The old ≤ 12 s target and the separate "reward reveal" beat are dropped for the slice (no graduation reward exists; decision D-14 stays open).

### PM-30g Level 5 beat (inside the match's Rewards step)

| Field | Spec |
|---|---|
| **Purpose** | Mark the moment the player earned graduation, inside the results they are already watching. |
| **Player state** | Beginner match `Rewards` phase; settlement reported the level crossing 5. |
| **Hierarchy** | The XP bar fills past the line; the level stamp `LEVEL 5` becomes a lit bridge lantern; then one line "Spookside is open." |
| **Primary action** | None required (presentation-paced). A / tap advances like every reward beat. |
| **Secondary actions** | Hold to skip all (results rule). |
| **Copy** | `grad.results.level` "Level 5!" · `grad.results.open` "Spookside is open." |
| **Error state** | Rewards phase ends early: jump to the end state. Results view missing: generic fallback with "Rewards added" (nothing is lost: settlement runs on the server whether or not this screen plays). |
| **Controller** | Results focus contract (`PM-30`, [INPUT_MATRIX.md](INPUT_MATRIX.md)). |
| **Landscape phone** | Same slot as the level-up beat; lantern art ≤ 30% of screen height. |
| **Accessibility** | Reduced Motion: static stamp, lantern already lit. Reduced Flash: no ink-darken frame. Sound twin: a single bell with caption "♪ bell". |
| **Transition in / out** | In: after the Level Up line in the reveal order. Out: the Rewards step ends → `GRAD-00`. |
| **Runtime data** | Level before/after and `reachedGraduation` from the settlement summary (I in `MatchSettlement`; **publishing results to clients is M**, see `PM-30`). |
| **Analytics** | Existing `level_up` (server, I). |

### GRAD-00 Leaving First Haunt + LD-GRAD travel

| Field | Spec |
|---|---|
| **Purpose** | Replace the post-match choice with one clear, non-interactive "you're moving on" card, then carry it through the teleport. |
| **Player state** | Beginner match `Closed`, graduation pending (Level ≥ 5, `Beginner.Graduated == false`). `BeginnerRuntime.tick` teleports and pushes `graduation { pending = true, leaving = true }` (I). |
| **Hierarchy** | Lantern-bridge art; one line "Spookside is calling…"; an ink line that draws across while travel runs. No Play again, no Back to the Yard. |
| **Primary action** | None. |
| **Secondary actions** | None. The server re-sends the graduation teleport on every 2 s tick until it works (`BeginnerRuntime.tick`), so the client needs no retry button. |
| **Copy** | `grad.leaving` "Spookside is calling…" · `ld.still` after 20 s · `ld.stillLong` "Taking longer than usual. Your progress is safe." after 45 s |
| **Error state** | A teleport attempt fails: the policy retries (graduation purpose: up to 3 attempts, `TeleportPolicy`, I), and after a give-up `BeginnerRuntime.tick` sends a new graduation teleport on its next 2 s tick, indefinitely (I). The client sees `teleportFailed` and fresh `graduation { leaving }` pushes alternate (OPS-41); it ignores both and keeps this card up with `ld.still` / `ld.stillLong`. The card never offers PLAY (Beginner PLAY is `beginner.next`, which refuses Level 5 with `NOT_AVAILABLE_HERE`) and never sends `hub.return` (it could collide with the server's own attempt as `TELEPORT_IN_PROGRESS`). Leaving is safe: the next join routes a Level 5 player to the Hub. |
| **Controller** | No focusable nodes; every button is ignored (the server is already retrying). Roblox's own menu stays available. |
| **Landscape phone** | Art fills the screen; the line sits in the upper-middle inside the safe area. |
| **Accessibility** | Lanterns light one by one at ≤ 1 per 0.5 s; Reduced Motion: lanterns already lit, the ink line is a static bar that fills. |
| **Transition in / out** | In: replaces `PM-40` at `Closed`. Out: Hub arrival → `GRAD-01`. |
| **Runtime data** | `graduation` push with `leaving = true` (I). Teleport failure push (`teleportFailed`, I). |
| **Analytics** | Existing `teleport_failed` (server, I). |

### GRAD-01 Welcome to Spookside (Hub, ≤ 8 s)

| Field | Spec |
|---|---|
| **Purpose** | One short, celebratory beat that says "you're in the real game now" and points straight at PLAY. Not a cutscene. |
| **Player state** | Hub arrival with graduation pending: the Hub pushes `graduation { pending = true }` and `query.hub.arrival.graduationPending` is true (I). |
| **Hierarchy** | Three beats, all under 8 s: **(1) Crossing** ≤ 3 s: from the bridge, lanterns ignite along the plaza toward the Gate. **(2) Stamp** ≤ 2.5 s: `WELCOME TO SPOOKSIDE`, then "You're one of us now." **(3) Hand-off** ≤ 2.5 s: camera settles behind the player facing the Gate; the HUD deals in once; PLAY carries the Next Up line "Play your first Spookside match". |
| **Primary action** | None during the beats. After the hand-off: **PLAY** (the normal Hub primary). |
| **Secondary actions** | **Skip** (any button or tap) after 1 s: jumps to the hand-off end state. |
| **Copy** | `grad.welcome` "WELCOME TO SPOOKSIDE" · `grad.welcome.sub` "You're one of us now." · `grad.cta` "Play your first Spookside match" · `grad.skip` "Skip" (glyph + word, bottom-right) · `grad.party` "Your party is still in First Haunt." (only if the player led or joined a Beginner party). |
| **Error state** | `graduation.complete` answers `GRADUATION_NOT_PENDING` (already done on another server): ignore silently (`ERR-28`). Answers anything else: retry once in the background; the player is never shown an error here, and an unacknowledged graduation simply replays next arrival (it is derived, not stored). Hub geometry still streaming: start at beat (2). |
| **Controller** | No navigable nodes; any button skips after 1 s (B included). After the hand-off the Hub HUD contract applies (initial focus PLAY when the menu is opened; Y = PLAY). |
| **Landscape phone** | Stamp centred in the upper half inside the safe area; skip hint bottom-right at `type/caption`; PLAY appears in the right thumb zone at hand-off. |
| **Accessibility** | Reduced Motion / Reduced Camera Motion: beat (1) is a 1.5 s held wide still with lanterns lit, then a cut. Reduced Flash: the stamp uses no ink-darken frame. Every sound beat (bell, crowd of lanterns) has a caption with Subtitles on. Total ≤ 8 s with no input. |
| **Transition in / out** | In: from `LD-GRAD`. Out: send `graduation.complete` **once**, at the end or on skip, then the normal Hub (`HUB-01`) with Next Up priority 1. |
| **Runtime data** | `graduation` push and `query.hub.arrival` (I); `graduation.complete` intent (I, Hub only). First-time vs interrupted arrival: **not exposed** (F-18, M). Because the whole sequence is ≤ 8 s and skippable, the slice plays the same sequence for both cases and does **not** need F-18. |
| **Analytics** | Existing `beginner_graduated` (server, on `graduation.complete`, I; its `matches` field is always 0 today, see OPS-07). Proposed `ux_graduation_sequence { skipped, secondsWatched }` (no `variant` needed in the slice). |

### Graduation edge cases

| Case | Behaviour |
|---|---|
| Level 5 reached mid-match | Nothing visible mid-match. `PM-30g` in that match's Rewards, then `GRAD-00`. |
| Level 5 reached between matches (a reward claim in First Haunt) | Claims level the account at once (I). The claim stamp shows "Level 5!" and "Spookside is open.", then `GRAD-00`. RECOMMENDATION: the server waits ~5 s after such a claim before teleporting (F-12, M); without it the travel card may cut the stamp short. Reward flags are off by default, so this is rare in CT-1. |
| Player leaves during results | Settlement started at `Ending` and finishes (or relays) without the player; nothing is lost. Next join: Level ≥ 5 → Router sends to the Hub → `GRAD-01`. |
| Graduation teleport keeps failing | The server re-sends every 2 s; `GRAD-00` stays up with "Taking longer than usual. Your progress is safe."; pending survives, and leaving routes to the Hub on the next join. |
| Already graduated | Nothing plays; normal Hub arrival. `graduation.complete` is never sent. |
