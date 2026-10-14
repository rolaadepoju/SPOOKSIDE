# Morning live test: Router → Hub → Match → Hub (one player)

The first live run of the full slice on the private dev universe "SPOOKSIDE DEV - Platform Test" (GameId 10770745836, group RolaWorks, collaborators only). Run it with **one account** (UserId 1400765970) in the Roblox Player. Nothing here has passed live yet: the code path is prepared and each place was checked in Studio ([PLATFORM_STUDIO_VERIFICATION](PLATFORM_STUDIO_VERIFICATION.md) §11).

What makes a one-player test possible, in the dev universe only:

- `PlaceConfig` private-dev sets `devMinPlayers = 1`, so a Casual match starts with one player. This is never applied to Ranked or production.
- `matchMaps = { "crooked_suburb" }`, so the Hub and the Match server both offer Crooked Suburb.
- `/spk short` ends a Live Casual match 20 s later.

Keep the F9 Developer Console open on the **Server** log at each step. Every line quoted below is a real log or UI string.

## 0. Before you start

1. All four dev places were republished on 2026-10-14 at about 06:10 CDT from `305d96b` ([PLATFORM_STUDIO_VERIFICATION](PLATFORM_STUDIO_VERIFICATION.md) §11). If the overnight report lists a later republish, that one wins.
2. Use no second account.

## 1. Router → Beginner or Hub

1. Launch the experience. The Router shows "Lighting the lanterns…" while it routes you (it keeps no one).
2. Where you land, send `/spk status` in chat.
   - **Level 1–4:** you land on Beginner (`DEV · Beginner place 117252960645693`). A "Choose your monster" screen may show; pick any. Then send `/spk test-level5` and wait for `LEVEL 5 SAVED — LEAVE AND REJOIN`. Leave at once and relaunch. If you stay instead, the Beginner server sends you to the Hub itself after the current round closes.
   - **Level 5+:** go to step 3.
3. Expect Router → Hub: `DEV · Hub place 79897567833540`. `/spk status` shows `Level 5` (or more).
4. **First Hub arrival after Level 5:** a card says "You've graduated from the First Haunt. Spookside is open: press PLAY for your first match here." Press **LET'S GO**. This completes graduation once.

**Pass:** you are on the Hub plaza with the HUD showing Level, Coins and **PLAY**, and the graduation card appeared once.

## 2. Hub → Match

1. Press **PLAY** on the HUD (or walk to the woods gate and use its **PLAY** prompt).
2. The travel card shows; the server log shows the Casual reservation and the teleport.
3. You arrive on the Match place (`DEV · Match place 131727241603398`). The Match server log shows:
   - `[Gameplay] Match place: reserved map crooked_suburb built`;
   - `[Platform] arrival 1400765970 on Match <matchId>: admitted`.

**If the Match server sends you back**, the Hub says why under PLAY for 10 s (for example "That game couldn't start. PLAY to try another."). **If PLAY is refused**, the reason stays on the HUD for 6 s, and the Hub server log has `[Platform] casual.join from 1400765970 refused: <CODE> (<reason>)`. A crash shows as `[Platform] casual.join from … crashed: …`; a teleport problem as `[Platform] teleport … failed: …`. Copy those lines.

**Pass:** you are on Crooked Suburb on a reserved Match server.

## 3. Loadout, Ready, Live

1. With one player, Waiting turns into Loadout at once (20 s). "Pick your monster": press **Pick** on a card. Each card shows its attack; every monster has one starter attack today. Then press **READY**.
2. With everyone ready, the loadout timer drops to 3 s. Expect Locked → Loading → Intro (8 s) → Countdown (3 s) → Live in the log (`[Match] Countdown -> Live`). Live is 4 minutes unless shortened.
3. **Grab the pumpkin and hold it for a few seconds.** A player with no grab or possession is "passive", and passive players earn nothing.
   - The pumpkin cannot be grabbed before Live; it unlocks at Live.
   - While you hold it, it glows warmer and redder (the Lit Fuse), and your line changes to "It's heating up!" and then "It's about to burst!".
4. Send `/spk short`. Expect `[Match] DEV: Live shortened to end in 20 s` (or 19 s) in the server log.

**Pass:** the Keep HUD shows the clock and score, and Live ends about 20 s after `/spk short`.

## 4. Results and rewards

1. Expect, in order: Ending → Outro → **Top 3** → **Scoreboard** → **Rewards** → Closed, about 27 s in all (longer only while the settlement is still saving).
2. The Rewards panel shows your placement and your own lines (XP, Coins, Mastery XP). Amounts are small because the match was shortened. If it says "Saving your rewards…", wait; it must change to the amounts or to an honest failure line.
3. The server log shows `[Match] settled 1400765970 (local: committed)`.

**Pass:** your rewards show once and come from the server's settlement.

## 5. Match → Hub

1. When Closed, choose either button:
   - **PLAY AGAIN:** the travel card says "Finding your next match…". You land on the Hub, and the Hub runs Current Game for you; you should travel to a new Match server without pressing anything. Repeat step 3 if you want a second match.
   - **Back to Spookside:** you return to the Hub.
   - **No press:** after 45 s the server returns you to the Hub itself.
2. On the Hub, `/spk status` shows a higher Level/XP. The HUD Coins rose by the amount on the Rewards panel.

**Pass:** you are back on the Hub with the rewards applied, with no duplicate payment and no kick.

## What to send back

- PASS or FAIL for steps 1–5, plus the first failing step's exact on-screen text and the server log lines around it (F9 → Server). Every `[Platform]`, `[Match]`, `[Gameplay]` and `[Analytics]` line is useful. On the dev universe, analytics prints event names only.
- Whether any screen was blank or stuck for more than 10 s.

## Known limits (not failures)

- The Hub plaza, the woods-gate stand-in and the orange objective ball are dev placeholders, not final art.
- UI uses the Midnight Paper & Ink tokens but is not Figma-approved. Cut corners and final type are pending.
- Daily rewards, playtime and challenges are off in this test ("Daily rewards aren't on in this test yet.").
- Ranked needs 8 accounts and stays locked.
