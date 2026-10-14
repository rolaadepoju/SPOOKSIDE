# Integrating cloud/overnight-player-slice-ux (morning notes, 2026-10-14)

The second cloud lane (5 commits on `feb2b5c`) adds only new files: UX docs under `docs/ux/overnight-player-slice/`, four pure modules in `src/shared/UX/` and 29 specs.

**Merge: safe.** A trial merge onto `d4d47dd` had no conflicts, and all checks were clean: 561 specs, the type check, StyLua, Selene and the build ([OVERNIGHT_SLICE_REVIEW_STATUS](OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md), supplemental section). It was not merged during the overnight run.

## What each module gives the runtime screens

| Module | What it is | How to adopt it (after the merge) |
|---|---|---|
| `UX/Countdown` | Server-deadline countdowns (`secondsLeft`, `clock`), rounded so "0:01" shows until the deadline really passes | Replace `SliceViews.clock(deadline - Session.serverNow())` in `MatchScreens` and `HubScreen` with `Countdown`. Same inputs (`PhaseEndsAt`, `returnsAt`, `serverTime`) |
| `UX/FocusGraph` + `UX/SliceFocusMaps` | Gamepad focus contracts per screen (initial focus, links, what Back does) with a trap and undeclared-Back validator | Map each role to the screen's GuiObjects and set `NextSelection*`. `Kit.focus` already sets the initial focus, and `Kit.openModal` already makes B = Back (supplemental finding 6), so these complete P2-9 |
| `UX/MatchScreens` | Pure router: which screen id a match place shows from `Phase`, `Completion` and the staging push, plus the post-match decision | Can drive `src/client/UI/Screens/MatchScreens.luau`'s `render()`. It agrees with the runtime: Casual decisions only in `Closed`, Beginner runs the next round on the same server. Watch the duplicate module name (`Shared.UX.MatchScreens` vs the client screen) |

## Docs to refresh after the merge

The lane's CONTRADICTIONS, MORNING_HANDOFF and STATE_FLOW describe `feb2b5c`. Since then:

- the tutorial is fed;
- results and scores are replicated;
- settings flow end to end;
- input is modal;
- the pumpkin is locked before Live;
- the Lit Fuse has stages;
- refusals carry codes;
- Beginner servers run rounds.

Mark those items as resolved, with the commits listed in the supplemental review table.
