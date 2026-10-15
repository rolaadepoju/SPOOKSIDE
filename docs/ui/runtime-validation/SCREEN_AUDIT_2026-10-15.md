# Screen audit, 2026-10-15 (morning production run)

Ratings for the screens seen on 2026-10-15 in Studio (desktop, iPhone 17 Pro, iPhone 7 and iPad 10th
generation simulators) and in the live Roblox Player on the private dev universe. A screen not seen
today is listed as not reviewed, not rated.

- **PLAYER-READY**: nothing a closed-test player would trip on; final art or accepted Ink art.
- **REVIEW**: works and reads, with a known weakness listed.
- **TEMP**: carries a placeholder piece that must be replaced before launch.

| Screen | Rating | Notes |
|---|---|---|
| Hub plaza shell (corner card, Settings seal, gate ticket, four tabs) | PLAYER-READY | Phone tabs clipped their words ("REWARD", "RANKED"); fixed in 68bde7d (icon drops on narrow tabs). Desktop and iPad keep icons. |
| Locker (monster cards, EQUIPPED, attack card, Mastery candles) | PLAYER-READY | Live: Witch equipped and persisted; "1 of 10" → "2 of 10 candles lit" after a live round. |
| Monster Select | PLAYER-READY | Live: hover shows PREVIEW (Ghost) while "Witch selected" and the stamp stay; READY commits the Witch. Fits phone and tablet. |
| Keep HUD (score, timer, leader, carry pill, action chips / touch buttons) | PLAYER-READY | Desktop, iPhone 17 Pro, iPad. Dash and ability chips grey out on cooldown. |
| Pumpkin locator (new, fb76e13) | PLAYER-READY | One pumpkin-orange outline through walls while Live; hidden for the carrier and Hub plaza players. Live: grabbed in ~25 s from a back-street spawn (minutes before). |
| Top Keepers podium (3D stage) | PLAYER-READY | Two bugs fixed today: the figures were posed inside the backdrop (kit Place1-3 attachments, fd54f41) and every stage light sat ~600 studs above the stage (attachment WorldCFrame set before parenting, 4b6e3eb), so the podium had never been lit. Now warm and readable; ribbons clear CONTINUE on short screens (2d6385d). On a phone the title shrinks to clear the winner's head. |
| Scoreboard | PLAYER-READY | Clear and correct; the sheet now sizes to its rows (a one-player board was a mostly empty 760-high sheet). |
| Rewards ("Nice haunting!") desktop / tablet | PLAYER-READY | +XP slip, coin token, Mastery card, Account and Mastery band with the candle stamp ("CANDLE 2 LIT"). |
| Rewards on phones | PLAYER-READY | The prize row lost its fit scale and ran under the Mastery band (fixed cb49068); then the band left the row at its 0.4 floor (tiny prizes, "MASTE"). On a compact canvas the prizes now sit beside the band (71a6003): the row scales to ~0.6 and every word fits. |
| Rewards, empty haul ("No haul this time") | PLAYER-READY | Honest: "Grab the pumpkin to earn from a match!", no reward granted. |
| Gate transition card ("Back through the Gate / BACK IN TOWN") | REVIEW | Correct after a round; after PLAY NEXT it briefly covers the next loadout (the body really does return to the plaza while the round forms). |
| The First Knock prompts (KNOCK ON THE DOOR, E KNOCK, DASH THROUGH BEFORE IT SHUTS) | PLAYER-READY | iPhone 17 Pro: banner and touch controls fit; prompts follow the input mode. |
| Yard doors and roster choice (2-player) | PLAYER-READY | Per-player doors, CHOOSE prompts and lock bars verified with two clients; no cross-talk. |
| Graduation beat ("THE TOWN IS WAITING.") | PLAYER-READY | Only the graduating player sees it (two-client test). |
| Mastery door card on the rewards sheet | TEMP | Tagged `masteryDoor: FINAL_ART_REQUIRED`. |
| Map title cards (`TEMP_MapPresentation`) | TEMP | The generic title-card ScreenGui is still the TEMP presenter. |

**Not reviewed today:** Settings panel, Profile, Rewards book, Ranked tab (locked), Custom games,
Router loading card (seen only in passing), the feedback form (its relay is not deployed).

**Generic-looking elements still present:** the default Roblox
character sounds (footsteps, jump) on the gameplay body, since every SPOOKSIDE cue is silent until
audio is approved.
