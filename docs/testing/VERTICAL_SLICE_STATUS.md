# Vertical slice status: Router → Hub → Match → Hub (2026-10-14)

The first complete player-facing loop, step by step, with how far each step is proven. Branch `integration/full-production`. Run the live test with [MORNING_LIVE_TEST](MORNING_LIVE_TEST.md). Review findings: [OVERNIGHT_SLICE_REVIEW_STATUS](../reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md).

**Proof levels:**

- **Headless:** pure modules under the spec runner.
- **Studio:** run in Roblox Studio through the MCP, on a local build or a cloud dev place.
- **Live:** a real Roblox client on live servers.

**Nothing below the Router → Beginner step has been proven live.**

| # | Step | Code | Proof | Notes |
|---|---|---|---|---|
| 1 | Router routes by level | Ready | **Live** (Router → Beginner, developer retest) | Router → Hub at Level 5 is not live-run yet |
| 2 | Beginner: first pick, tutorial prompt, rounds, rewards | Ready | Studio (cloud Beginner; full tutorial on the production test place) + headless | First pick → `loadout.save` → "First Haunt 1 / 9"; consecutive rounds under new matchIds; honest withheld view. The whole tutorial (10 stages) was played with keyboard input to `tutorial_complete`, after fixing a stuck Lit Fuse stage |
| 3 | Level 5 → Hub, graduation once | Ready | Headless | Via `/spk test-level5` or the Beginner gap; graduation card with LET'S GO |
| 4 | Hub plaza, HUD, PLAY / Gate | Ready (dev plaza) | Studio (cloud Hub) | Reserving fails in Studio as expected; the live reservation and teleport are untested |
| 5 | Hub → reserved Match server | Ready | Headless (fakes) | Uses `ReserveServer`, then `TeleportAsync` with the access code. Identity is `game.PrivateServerId` against the directory |
| 6 | Match builds Crooked Suburb, solo start | Ready | Studio (local `crooked-suburb-test`) + headless | `devMinPlayers = 1` (private dev only); a server that can't run declines (Studio, cloud Match) |
| 7 | Loadout, READY, Live (Keep HUD), `/spk short` | Ready | Studio (local and cloud Beginner) | Each monster has one starter attack; no alternative attacks exist. Live scores update (fixed `9750016`) |
| 8 | Results: Top 3, scoreboard, rewards | Ready | Studio (local) + headless | Private per-player snapshot; saved / relayed / pending / failed / withheld states |
| 9 | Match → Hub: Play again, Back to Spookside, 45 s return | Ready | Headless | Play again is a Hub `autoJoin` hint. The auto-return sends everyone as one group teleport (review P2-1) |
| 10 | Settings saved and applied | Ready | Studio + headless | SoundGroups apply at once; saved through `settings.update` |

## Known blockers and limits

- **No live run yet** of steps 3–9. This is the morning test.
- **Placeholders (dev only, not final):**
  - the Hub plaza and the woods-gate stand-in;
  - the orange objective ball (the hero pumpkin is modeled, not imported);
  - the Beginner's greybox yard.
- **The UI is provisional**, not Figma-approved ([FIGMA_PRIORITY_SLICE](../reconciliation/FIGMA_PRIORITY_SLICE.md) §9).
- **No audio** (brief proposed). **No analytics delivery** (audit). **No device performance proof** (snapshot only).
- **Ranked** needs 8 accounts. **Customs** have no UI. **Daily, Playtime and Challenges** are off in this test.

## Manual actions for the developer

1. Run the morning live test with one account ([MORNING_LIVE_TEST](MORNING_LIVE_TEST.md)) and report PASS/FAIL per step with the F9 lines.
2. When ready, import the hero pumpkin ([hero-pumpkin](../art/objective/hero-pumpkin.md)) and the Hub Gate ([hub-gate](../art/hub/hub-gate.md)) under RolaWorks. These are uploads, so they are your call.
3. Approve or redirect the audio brief ([audio-brief](../art/audio-brief.md)).
4. Decide whether to merge the review branch `cloud/overnight-slice-review` (docs only).
