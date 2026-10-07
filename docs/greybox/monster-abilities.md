# Greybox: monster abilities

- **Branch:** `greybox/monster-abilities`. It is throwaway, and only this document is a candidate for merging.
- **Place:** a clean local place, `greybox-monsters.rbxlx`, built by Rojo from `greybox-monsters.place.project.json` with Server Authority settings. It is not published.
- **Goal:** prove that the four launch abilities work mechanically and play distinctly before any Blender or production animation work.
- **Status:** mechanical checks done in a solo session with dummies (2026-10-07). Human playtests are still to come.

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

## Playtest preparation (private dev test)

Changes made for human playtests:

- **Heavy dash (R):** this test-only instant heavy hit is bound only inside Studio (`RunService:IsStudio()`), so it can't skew live balance. The action still exists everywhere, because the client waits for it.
- **Player ids:** players get sequential ids (1, 2, 3 and so on). The old formula derived ids from `UserId`, which could collide between two real players.
- **DEV banner:** a red "SPOOKSIDE DEV GREYBOX - private test, not the real game" banner is always shown.
- **Debug overlay:**
  - It starts compact, showing your monster, cooldowns, scores and controls. **H** toggles the full per-monster stats.
  - It moved to the right side, because the top-left belongs to Roblox chat.
  - A screen capture confirmed the banner, the compact view and the expanded view. The MCP capture showed the UI layer only, so the 3D primitive visuals still haven't been seen.
- **Testing order:** a solo warm-up, then a 2-player smoke test, then a 4-player identity session. Record repeated patterns, not one-off moments.

## Not yet verified

- **Human playtests:** whether the roles feel distinct and whether the abilities are fun, using the 5 questions from the plan.
- **Normal multi-client sessions with real players using abilities on each other.** Only dummies were targets here.
- **Touch and controller input for the ability.**
- **Readability** of the telegraphs and pumpkin heat for real players.
- **Artificial latency is out of scope by project decision.**
