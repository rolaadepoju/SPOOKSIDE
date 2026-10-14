# Live test: same-server Casual in the Hub (one player)

The live run of the slice on the private dev universe "SPOOKSIDE DEV - Platform Test" (GameId
10770745836, group RolaWorks, collaborators only), with **one account** (UserId 1400765970) in the
Roblox Player. Public Casual now runs **inside the Hub server**
([HUB_HOSTED_CASUAL](../architecture/HUB_HOSTED_CASUAL.md)): PLAY never teleports.

> **A teleport, a loading screen, "Finding server", "Teleporting", or the DEV label changing to the
> Match place after a normal PLAY is a FAIL.** Stop there and send the log.

What makes a one-player test possible, in the dev universe only:

- `PlaceConfig` private-dev sets `devMinPlayers = 1`, so the Hub's Casual round starts with one
  player. Never applied to Ranked or production.
- `matchMaps = { "crooked_suburb" }`, so the Hub's rotation offers Crooked Suburb.
- `/spk short` ends the current Live round about 20 s later (dev universe, allow-listed account).

Keep the F9 Developer Console open on the **Server** log. The Server log of one Hub server keeps
its earlier lines for the whole test: if it suddenly starts over, you changed servers (FAIL).

## 0. Before you start

1. The four dev places were republished on 2026-10-14 at about 16:00 CDT from `2a9742b` (code
   identical to `2ffbb8d`): Router v36, Beginner v38, Hub v39, Match v34. A later republish wins.
2. Use no second account. Do not configure network simulation.

## 1. Router → Hub

1. Launch the experience. The Router shows "Lighting the lanterns…" while it routes you.
2. **Level 1–4:** you land on Beginner (`DEV · Beginner place 117252960645693`). Send
   `/spk test-level5`, wait for `LEVEL 5 SAVED — LEAVE AND REJOIN`, leave, relaunch.
3. **Level 5+:** you land on the Hub: the top-left label reads `DEV · Hub place 79897567833540 ·
   private-dev`. First Hub arrival after Level 5 shows the graduation card once; press **LET'S GO**.
4. The Server log shows `[HubCasual] hosting keep_the_pumpkin on crooked_suburb in this Hub server
   (gameplay region at 4096, 0, 0)`.
5. Send `/spk status`. Expect `SPK STATUS: Hub place 79897567833540 | … | Casual social ·
   keep_the_pumpkin on crooked_suburb · Waiting · next no` (the phase may differ if a round is on).

**Pass:** you stand in the plaza with the HUD (Level, Coins, **Current Game / PLAY**); you are a
social body (no pumpkin, no attacks: gameplay input is off in the plaza).

## 2. PLAY (same server)

1. Press **PLAY** on the HUD (or hold the **PLAY** prompt at the woods gate).
2. Expect **no travel card and no loading screen**. The DEV label still reads
   `Hub place 79897567833540`. The Server log shows `[HubCasual] now loadout` (or `now queued`).
3. If a round is already running, the button says **JOIN NOW** (join in progress, you go straight
   in), or the HUD says why you are in the next one (for example "This game is underway. You're in
   the next one."). Either is a pass; a teleport is not.

## 3. Loadout, Ready, Through the Gate

1. "Pick your monster": press **Pick** on a card (each card shows its one attack), then **READY**.
2. A **"Through the Gate…"** card covers the move; you appear on Crooked Suburb. The DEV label still
   reads `Hub place 79897567833540`. The Server log continues with the same earlier lines above.
3. `/spk status` shows `Casual playing · keep_the_pumpkin on crooked_suburb · <phase>`.

## 4. Keep the Pumpkin, Live

1. Locked → Loading → Intro → Countdown → Live (`[Match] Countdown -> Live`). Live is 4 minutes.
2. **Grab the pumpkin and hold it a few seconds** (passive players earn nothing). It cannot be
   grabbed before Live. Holding it heats it up (the Lit Fuse): "It's heating up!", then "It's about
   to burst!".
3. Use your monster's attack once.
4. Send `/spk short`. Expect `[Match] DEV: Live shortened to end in 20 s` (or 19 s).

**Pass:** the Keep HUD shows the clock and score; Live ends about 20 s after `/spk short`.

## 5. Results and rewards

1. Ending → Outro → **Top 3** → **Scoreboard** → **Rewards** → Closed, about 27 s in all.
2. The Rewards panel shows your own lines (XP, Coins, Mastery XP), small because Live was short.
3. The Server log shows `[Match] settled 1400765970 (local: committed)` **once** for this round.

## 6. Back to the Hub, then a second round

1. In Closed you see **Play next**, **Back to Hub** and "Back to the Hub in 0:4x".
2. Press **Back to Hub**. A **"Back to the Hub…"** card shows; you are in the plaza again, on the
   **same server** (DEV label unchanged, Server log unbroken). `/spk status` shows `Casual social`
   and a higher Level/XP; the HUD Coins rose by the Rewards amount.
3. Press **PLAY** again and repeat steps 3–5 for a **second round on the same server**. In its
   Closed state press **Play next** this time: you return to the plaza queued for round three
   (`/spk status` shows `Casual queued`), then go through the gate again when it locks. You may
   stop after it starts.
4. (Optional) In a Closed state press nothing: after 45 s you are back in the plaza as `social`.

**Pass:** two consecutive rounds on one Hub server, each settled once, no teleport.

## 7. Feedback (Settings → Feedback)

1. Open **Settings** → **Feedback**. Pick **Bug**, write a short line, press **SEND**.
2. Until the relay and Roblox secrets are set up
   ([PLAYER_FEEDBACK_SYSTEM](../platform/PLAYER_FEEDBACK_SYSTEM.md) §7) expect "Couldn't send that
   right now. Try again in a bit." and `[Feedback] SPK-FB-… bug from 1400765970: not delivered
   (relay not configured)` in the Server log. That is a pass for this test.
3. Once set up: expect "Got it. Thanks for helping improve SPOOKSIDE. Report SPK-FB-XXXXXX" and the
   same id in the Discord channel.
4. Press SEND again at once: expect "Thanks! You can send more feedback in N s."

## What to send back

- PASS or FAIL for steps 1–7, plus the first failing step's exact on-screen text and the Server
  log lines around it. Every `[HubCasual]`, `[Platform]`, `[Match]`, `[Feedback]` and `[Gameplay]`
  line helps.
- Whether any screen was blank or stuck for more than 10 s, and whether the frame rate dropped
  when the round started.

## Known limits (not failures)

- The plaza, the woods-gate stand-in and the orange objective ball are dev placeholders.
- UI is the slice Kit (TEMP/WIP), not the Midnight Paper & Ink final pass.
- Daily rewards, playtime and challenges are off ("Daily rewards aren't on in this test yet.").
- Ranked needs 8 accounts and stays locked. Custom games still travel to a reserved Match server;
  that is expected and not part of this test.
