# Greybox: monster abilities

- **Branch:** `greybox/monster-abilities`. It is throwaway, and only this document is a candidate for merging.
- **Place:** a clean local place, `greybox-monsters.rbxlx`, built by Rojo from `greybox-monsters.place.project.json` with Server Authority settings. On 2026-10-07 it was published as the private **SPOOKSIDE DEV – Greybox Test** development experience, owned by RolaWorks. See `PROJECT_STATE.md`.
- **Goal:** prove that the four launch abilities work mechanically and play distinctly before any Blender or production animation work.
- **Status:** mechanical checks done in a solo session with dummies (2026-10-07). Under the testing policy in `PROJECT_STATE.md`, human playtests are **deferred until the full Early Access build is substantially complete**.

## Setup verified

- **Server Authority is active at runtime:**
  - The character's root and the pumpkin have no network owner (`GetNetworkOwner() == nil`), meaning the server owns them.
  - The server reports `Authoritative` and the client reports `Predicted`.
- **The place contains only the greybox scripts.** There is no production `Shared`, `Server` or `Client` and no spike content. Production `src/` was never involved.
- **Every input action is present:**
  - Dash, Grab, Ability (Q), HeavyDash (R, test-only), Monster1–4 (1–4 and Z X C V, test-only), DebugReset (T, test-only).

## Tooling notes

- **Number keys:** the Studio input tool refuses `One` because it's bound to a CoreGui action, probably backpack hotkeys. Letter keys were added for monster switching.
  - **Production implication:** don't rely on number keys for gameplay input without disabling the backpack CoreGui.
- **Camera:** the MCP resets a Scriptable camera back to Custom after each `execute_luau` call, but the camera's orientation survives, so aiming tests still work.
- **Harness state:** restarting the playtest wipes `ServerStorage`. One harness waited forever on a missing output object, and its run was discarded.

## Results

| Check | Result |
|---|---|
| **Werewolf Pounce** | 3 of 3 heavy hits, travelling 29.9 studs with a 2.2 stud hop. |
| **Pounce while carrying** | A shortened lunge of 8.1 studs with no lift. It landed a **light** hit and the Werewolf **kept the pumpkin**. |
| **Ghost Phase Glide** | Travels about 19–21 studs. A light hit during the phase was **ignored**, and a heavy hit **landed** and ragdolled the Ghost. |
| **Glide while carrying** | Fuse heat builds ×2 while phased: about 4.3 s of holding saved 4.95 s of heat. A light hit was ignored and the Ghost kept the pumpkin. A heavy hit **forced a drop**. |
| **Witch Hex Gust** | A target straight ahead at 6 studs was shoved 6.6 studs. Targets 40° off-axis or 14 studs away were untouched. A loose pumpkin in the cone was nudged 25 studs. |
| **Gust while carrying** | It shoved the target 6.0 studs and the Witch **kept the pumpkin**. |
| **Skeleton Rattle Apart** | Collapses with the proven ragdoll. A light hit during the collapse was **ignored**. A heavy hit **landed and cancelled the reassembly**. The reassembly shove hit a target 5 studs away (light, 6.6 studs). |
| **Rattle while carrying** | The pumpkin **dropped** on activation, and the reassembly shove still fired. |
| **Dummy immunity against real dashes** | The phased Ghost ignored a light dash and took a heavy dash. The collapsed Skeleton rejected a light dash and took a heavy dash, with no reassembly afterwards. |
| **Walls and obstacles** | 8 trials held: Pounce and Glide from 2–10 studs into a wall, the crate pile and a 7.2 stud stair riser, plus a gust on a dummy pinned against a wall. Nothing crossed. Characters stopped about 0.5–0.7 studs short, which is the body's own thickness. |
| **Void edge** | Pounce and Glide off the edge fell and were reset into the arena by the out-of-bounds rule. |
| **Lit Fuse** | A fresh fuse on first grab. Re-grabbing yourself within 3 s restored heat (after 0.8 s and 1.0 s gaps). Repeated tiny self-throws kept accumulating heat (4.95 → 6.18 → 7.42, then burst). A re-grab after 3.6 s started fresh. A **different carrier** (the dummy) started fresh and burst at 9 s with its score kept. |
| **Burst** | At maximum heat the pumpkin is ejected and the carrier is knocked back. The carrier's score is kept. Right after the burst the pumpkin couldn't be grabbed, and the carrier who burst was locked out. |
| **Exploits** | A client faked Ghost, 30 s of phase and collapse immunity, no cooldown and a gust, all outside the simulation. The server ignored all of it: it still had the Werewolf, a light hit **landed**, and nothing was gusted. The client reconciled on its next real input. |
| **Cooldown spam** | 8 ability presses in about 2 s produced **1** server-side use. |

## Design and tuning findings

1. **The burst can launch the carrier off the map.** A carrier standing 20 studs from the edge was sent out of bounds by the burst's heavy knockback. The burst probably wants to be a mostly vertical "pop" with less sideways push. This is a design question for playtests: heavy or light burst, and in which direction.
2. **Pounce reach is long** (29.9 studs). That may be right for a "hunter", but it needs feel testing in the real arena.
3. **The Witch's pumpkin nudge is strong** (25 studs in 0.8 s). It could make the Witch the best pumpkin-stealer, which would overlap with the Ghost's thief role.
4. **Bug found and fixed: loose pumpkins rolled off the map.**
   - **Symptom:** unexplained "objective out of bounds" resets kept appearing during tests.
   - **Cause:** a 40 s idle watch showed no drops at all. A watch during a burst showed the loose pumpkin rolling along the floor at a constant ~9 studs/s and never slowing down. In Roblox, a ball rolling on a smooth floor gets almost no friction, so any loose pumpkin with sideways speed (from a burst, gust, throw or kick) eventually left the arena.
   - **Fix:** `dampLooseObjective` damps a loose, *grounded* pumpkin's horizontal and spin velocity (`PUMPKIN_GROUND_DAMPING = 4`/s) inside the shared simulation step. It runs on both sides, so the predicted pumpkin stays in agreement. Airborne throws and gusts are unaffected.
   - **Verified:** after a centre burst the pumpkin settled in 2.2 s, 11.6 studs away. After a quick throw it settled in 2.0 s, 29.1 studs from the thrower including the flight.
   - **Production must handle this too.** A round production pumpkin mesh will roll the same way.
   - **Still open:** bodies can push a loose pumpkin. Decide whether that's a feature (kicking) or should be suppressed.
   - **Re-measure:** the 25 stud Witch nudge in the table above was measured before the damping fix.
5. **The overlap risk between Ghost and Skeleton is reduced mechanically.**
   - The Ghost keeps the pumpkin while carrying and moving, at a heat cost.
   - The Skeleton has to give up the pumpkin to win a scramble standing still.
   - Whether players *feel* the difference is the human-playtest question.

## Fix: "Unhandled humanoid state: Enum.HumanoidStateType.Physics" (Animate:1051)

- **Symptom:** a warning after every Werewolf Pounce heavy hit, Skeleton Rattle Apart, pumpkin burst and every other heavy hit, which is to say every ragdoll.
- **Root cause:**
  - The ragdoll set the Humanoid to the `Physics` state, so the limbs go limp with the `AnimationConstraint`s disabled.
  - Under Server Authority, Roblox inserts a module version of `Animate` (a ModuleScript with `RunAnimate.Server` and `RunAnimate.Client`).
  - That module runs in `BindToSimulation` on the server and on the owning client. Each step it polls `humanoid:GetState()` in an `if`/`elseif` chain.
  - The chain handles Running, Jumping, Freefall, Climbing, Seated, Swimming, FallingDown, GettingUp, Landed, PlatformStanding, Dead and Flying, but **not `Physics`**, so it warned from its `else` branch.
  - The module has no hook for extra states.
  - **Baseline count:** 1 warning on the server and 2 on the owning client per ragdoll event, the second coming from resimulation.
- **Fix:** a new `SimConfig.RAGDOLL_STATE = Enum.HumanoidStateType.FallingDown`, used by `startRagdoll` and by the ragdoll maintenance in `maintainState`.
  - The joints-off ragdoll itself is unchanged.
  - `FallingDown` is handled by Animate, which stops the locomotion animations while ragdolled.
  - The warning wasn't suppressed or filtered anywhere.
- **Same harness, Physics compared with FallingDown:**

| Event | Physics | FallingDown |
|---|---|---|
| Heavy hit ×8 on flat ground | 36.7–38.0 studs (7 of 8 at 38.0), 0.75 s, upright | 36.7–38.0 studs (6 of 8 at 36.8–36.9), 0.75 s, upright |
| Skeleton collapse ×4 | 0.50 s, 1.7–1.9 stud drift, player shoved 7.4–8.2 | 0.50 s, 1.8–2.1 stud drift, player shoved 7.5–8.2 |
| Burst ×2 | 36.7 / 38.0 studs | 36.1 / 37.0 studs |
| Heavy hits into a wall, stairs, the slope and crates ×8 | (spike: all passed) | all upright, no stuck recoveries, no fall-through, peak speed 66 |
| Warnings | 14 on the server for the run above | **0 on the server and 0 on the client**, including a player heavy hit, a Werewolf Pounce, a Skeleton Rattle and a player burst |

- **The one measurable difference:** heavy-hit distances cluster about 1 stud (about 3%) shorter under FallingDown. That's well inside the 15% consistency criterion, but it's noted rather than ignored.

## Ghost Phase Glide: what is and isn't verified

- **Confirmed:**
  - activation, plus the light-hit immunity and heavy-hit drop rules
  - world geometry stays solid: a gliding Ghost was **blocked** by WallA and by the crate pile, as intended
- **Not verified, and not claimed as passing:**
  - passing *through* solid obstacles of any kind (it isn't a design goal)
  - gliding through other players as a Ghost-specific behavior, because every character already passes through every other character

## Greybox place hygiene (2026-10-07)

- A `rojo serve` of the **production** project (no project argument, port 34873) had synced the production `Shared`, `Server` and `Client` scaffold into the greybox place.
- After confirming they're not part of `greybox-monsters.project.json`, they were deleted from the unpublished greybox place only (`PlaceId` 0). The production repo and `src/` were not touched.
- The greybox project is now served on port **34874**.

## Playtest preparation (private dev test)

Changes made for human playtests:

- **Heavy dash (R):** this test-only instant heavy hit is bound only inside Studio (`RunService:IsStudio()`), so it can't skew live balance. The action still exists everywhere, because the client waits for it.
- **Player ids:** players get sequential ids (1, 2, 3 and so on). The old formula derived ids from `UserId`, which could collide between two real players.
- **DEV banner:** a red "SPOOKSIDE DEV GREYBOX - private test, not the real game" banner is always shown.
- **Debug overlay:**
  - It starts compact, showing your monster, cooldowns, scores and controls. **H** toggles the full per-monster stats.
  - It moved to the right side, because the top-left belongs to Roblox chat.
  - A screen capture confirmed the banner, the compact view and the expanded view. The MCP capture showed the UI layer only, so the 3D primitive visuals still haven't been seen.
- **Testing order (deferred):** a solo warm-up, then a 2-player smoke test, then a 4-player identity session. Record repeated patterns, not one-off moments. These human sessions now wait for the full-build playtest.

## Pre-playtest mechanical pass (2026-10-07)

Run in a solo Studio session. Dummies acted through the test hooks (`tAbility`, `tGrab`, `tHit`), and the player acted through real key input.

| # | Check | Result |
|---|---|---|
| 1 | **Charged throws hitting another actor** (target 12 studs away) | **Pass.** 3 of 3 charged throws (charge 1.00) landed **heavy**, and 3 of 3 quick throws (charge 0.13–0.15) landed **light**. Every throw passed within 1.8–2.2 studs of the target. |
| 2 | **Witch nudge after the ground damping** | **Pass.** The loose pumpkin travelled **7.7 studs** and settled in 1.4 s, the same on all 3 gusts. It was 25 studs before the damping fix, so the concern that the Witch out-steals the Ghost is resolved. |
| 3 | **Pounce against walls and ledges** (jump then Pounce) | **Pass.** The root peaked at 68.4–69.1, so the feet reached about 66. That's below the 12-stud wall top (72) and the highest crate (68), and the Werewolf ended on neither in 4 tries. One wall-corner reading of 60.6 didn't reproduce: a repeat landed normally (Freefall → Landed → Running, upright at 62.7). |
| 4 | **Heavy Pounce vs phased Ghost** | **Pass.** The heavy hit **landed**, because phase ignores only light hits. |
| 4 | **Light (carrier) Pounce vs phased Ghost** | **Pass.** **Ignored** (`pounce … light hit … ignored (phased)`). |
| 4 | **Gust vs phased Ghost** | **Pass.** **Ignored** (`gust … light hit … ignored (phased)`). |
| 4 | **Heavy Pounce vs collapsed Skeleton** | **Pass.** **Landed** (HEAVY) and **cancelled the reassembly**. |
| 4 | **Gust vs collapsed Skeleton** (dummy, and the player) | **Pass.** **No effect** ("pushed 0"). The Skeleton reassembled normally and shoved the Witch. |
| 5/6 | **Heavy hits on a phased Ghost or a collapsed Skeleton** | **Pass.** Covered above, plus the earlier `tHit` and heavy-dash checks. |
| 7 | **Phased Ghost carrier hit by a heavy Pounce** | **Pass.** **Dropped** (`dropped … heavy hit, caused by wolf`). |
| 7 | **Phased Ghost carrier hit by a Gust** | **Pass.** **Kept the pumpkin.** |
| 8 | **3D telegraphs** (client highlight sampled while the dummy used each ability) | **Pass.** Pounce: red fill (255,40,40). Gust: magenta (255,0,255) plus a cone part. Collapse: yellow (255,230,80) plus a reassembly ring. Phase: cyan (120,255,255). Monster tints and features rebuilt correctly when the monster changed. Screen captures confirmed the Witch hat, the Skeleton eyes, Ghost translucency and the carried pumpkin. |
| 8 | **Lit Fuse glow** | **Fixed, then passed.** See the photosensitivity fix below. Captures show low heat as orange and high heat as larger and red, with strong red floor light. |
| 9 | **Objective leaves the arena** | **Pass.** It was back at home in 0.7 s. |
| 9 | **Objective stranded on unreachable geometry** | **Failed, fixed, passed.** See the stranded-pumpkin fix below. |
| 10 | **Stuck-character safety net** | **Pass (deterministic).** A failed get-up was forced by tipping the dummy onto its side in FallingDown right after recovery. The net caught 3 of 3 (`stuck recovery … state=FallingDown upright=false`) and returned the character to upright and running. **Physical repro not achieved:** collapsing under a test-only 2.1-stud ceiling left the dummy upright and mobile (Running, once Climbing at the edge), so the net correctly didn't fire. |

### Fix: Lit Fuse glow strobed above 3 flashes per second

- **Symptom:** the glow and its light toggled on and off at about **14–32 toggles per second** (7–16 flashes per second). That's well above the **3 flashes per second** photosensitive-seizure threshold (WCAG 2.3.1). It had to be fixed before any human tests.
- **First fix:** a smooth sine pulse whose rate rises with heat, `0.75 + heat × 2.25` Hz, so at most 3 Hz.
- **Second bug, found by measuring:** pulses still measured about 3.6 per second at high heat. The pulse was `sin(os.clock() × rate)`, and the rate changes every time heat steps (10 times a second). Because `os.clock()` is large, each rate change jumped the phase by hundreds of radians, producing about 10 abrupt brightness jumps per second, which is a strobe in disguise.
- **Final fix:** the phase is accumulated per frame (`pulsePhase += rate × deltaTime`).
- **Measured after the fix:**
  - pulses per second by heat quarter: 1.38, 1.32, 2.22 and 2.65, all at or under 3
  - largest frame-to-frame jump of about 0.06–0.07 on a 0.6–1.0 pulse, which is smooth
  - one 0.82 jump at the moment of pickup, when the glow switches on. That's a single event, not a repeating flash.
- **Also made steady instead of strobing:** the Pounce wind-up flicker (was 10 Hz) and the hit-stop flash (was 15 Hz).

### Fix: stranded pumpkin (soft-lock)

- **Symptom:** a loose pumpkin resting on top of WallA (12 studs) stayed there for 20 s and would have stayed indefinitely. Nobody can jump or pounce that high.
- **It can happen in normal play:** an upward charged throw arcs about 14 studs high.
- **Fix:** `serverObjectiveRules` now respawns a loose pumpkin at home once it has been loose (not held) for `LOOSE_RESPAWN_TIME = 10` s, unless it's already home. The timer restarts when someone grabs it.
- **Verified:** the stranded pumpkin respawned at home. It took 7.1 s because it had already been loose since the session started.
- **Playtest question:** this also respawns a pumpkin left alone on open floor for 10 s. Check whether that feels right.

## Not yet verified (requires humans or hardware)

- **Human fun, balance and role identity** (the 5 questions). Deferred to the full-build playtest. Don't claim them before then.
- **Truly simultaneous live-client input** for contested grabs. The Studio tools can't press keys in two windows at once.
- **Ability hits between two real player clients,** from both sides. Here dummies were the targets, or dummies attacked the player.
- **Real phone controls.** There's no on-screen ability button yet.
- **Controller controls.**
- **Real-device performance,** including the CPU cost of resimulation on phones.
- **The floating monster label** (the billboard letter) hasn't been seen in a capture. The highlights and features were.
- **Artificial latency is out of scope by project decision.**
