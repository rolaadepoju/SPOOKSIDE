# Vertical slice status: Router → Hub → same-server Casual → Hub (2026-10-14)

The first complete player-facing loop, step by step, with how far each step is proven. Branch `integration/full-production`. **Public Casual now runs inside the Hub server** ([HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md)): PLAY never teleports; Custom and Ranked still use reserved Match servers. Run the live test with [MORNING_LIVE_TEST](MORNING_LIVE_TEST.md). Review findings: [OVERNIGHT_SLICE_REVIEW_STATUS](../reviews/OVERNIGHT_SLICE_REVIEW_STATUS_2026-10-14.md).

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
| 4 | Hub plaza, HUD, PLAY / Gate (social body, gameplay input off) | Ready (dev plaza) | Studio (cloud Hub identity, branch Rojo-synced) + headless | PLAY enrolls in **this** Hub server's round; no reservation, no teleport (`HubCasualPlatform.spec`) |
| 5 | PLAY by phase: enroll, join in progress, or queued for the next round with a reason | Ready | Headless (`HubCasual.spec`) + Studio (enroll in Waiting/Loadout; Play next into the next round) | Join in progress open until 99 s of Live left; closed/full/results queue with `ROUND_*` reasons |
| 6 | Hub mounts Crooked Suburb in its gameplay region, solo start | Ready | Studio (cloud Hub identity) | Offset (4096, 0, 0); `devMinPlayers = 1` (private dev only) |
| 7 | Loadout, READY, Through the Gate, Live (Keep HUD), `/spk short` | Ready | Studio (cloud Hub identity) | Grab, carry, score, fuse stages, burst, Werewolf ability; each monster has one canonical attack; Keep rules unchanged |
| 8 | Results: Top 3, scoreboard, rewards; settlement once | Ready | Studio (cloud Hub identity) + headless | `settled … (local: committed)` once per round; the Hub keeps the profile |
| 9 | Postmatch: Play next, Back to Hub, 45 s auto-return (same server) | Ready | Studio (cloud Hub identity) + headless | Three consecutive rounds on one Hub server in Studio. Not yet with two clients |
| 10 | Settings saved and applied | Ready | Studio + headless | SoundGroups apply at once; saved through `settings.update` |
| 11 | Settings → Feedback (TEMP/WIP panel) | Ready; Discord delivery needs setup | Headless + relay tests | Fails honestly until the relay and Roblox secrets exist ([PLAYER_FEEDBACK_SYSTEM](../platform/PLAYER_FEEDBACK_SYSTEM.md) §7) |

## Known blockers and limits

- **No live run yet** of steps 3–9 on the same-server flow. This is the [MORNING_LIVE_TEST](MORNING_LIVE_TEST.md).
- **No 2-client run yet** (the Studio MCP plays one client). One Hub server carries the plaza and the round; frame time with a full round is unmeasured.
- **Placeholders (dev only, not final):**
  - the Hub plaza and the woods-gate stand-in;
  - (2026-10-15) the orange objective ball is retired: the v2 hero pumpkin is uploaded and shown;
  - (2026-10-15) the Beginner's greybox yard is replaced by [THE_YARD](../architecture/THE_YARD.md), with its Blender props imported (4 TEMP parts left).
- **The UI is provisional**, not Figma-approved ([FIGMA_PRIORITY_SLICE](../reconciliation/FIGMA_PRIORITY_SLICE.md) §9).
- **No audio** (brief proposed). **No analytics delivery** (audit). **No device performance proof** (snapshot only).
- **Ranked** needs 8 accounts. **Customs** have no UI. **Daily, Playtime and Challenges** are off in this test.

## Manual actions for the developer

1. Run the morning live test with one account ([MORNING_LIVE_TEST](MORNING_LIVE_TEST.md)) and report PASS/FAIL per step with the F9 lines.
2. When ready, import the hero pumpkin ([hero-pumpkin](../art/objective/hero-pumpkin.md)) and the Hub Gate ([hub-gate](../art/hub/hub-gate.md)) under RolaWorks. These are uploads, so they are your call.
3. Approve or redirect the audio brief ([audio-brief](../art/audio-brief.md)).
4. To turn on Discord feedback, follow [PLAYER_FEEDBACK_SYSTEM](../platform/PLAYER_FEEDBACK_SYSTEM.md) §7 (relay deploy and two Roblox secrets).
