# P0 screen review V1

> Superseded (2026-10-19): the four monsters here are the starter four; the launch roster is exactly ten monsters (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime); the Vampire is a launch monster, not DEV-only; the six non-starter monsters cost 600 Coins each. See docs/decisions/DECISION_LOG.md and docs/LAUNCH_DASHBOARD.md.

**WIP, NOT APPROVED.** One entry per P0 screen in [Midnight Paper & Ink V1](MIDNIGHT_PAPER_AND_INK_V1.md). Structure, copy keys and focus contracts come from the [overnight player-slice pack](../ux/overnight-player-slice/README.md) and its runtime-alignment notes; this page adds the visual layer. Worlds behind the UI are placeholder composites of WIP renders; in game they are the real 3D scene. Back to [00_HOME](../00_HOME.md).

## Screens

| # | Screen | Preview | First read → second → third | Decisions |
|---|---|---|---|---|
| 1 | Loading / Profile ready (`LD-01`) | [LD-01](previews/LD-01.jpg) · [LD-01b](previews/LD-01b.jpg) | wordmark → carved-eyes loader + flavour line → step list | Steps tell the truth (town, save, monsters). "Save opened" card only after a slow load (> 3 s); fast loads go straight to the Hub. |
| 2 | First monster choice (`FTUE-02`) | [FTUE-02](previews/FTUE-02.jpg) | "Pick your monster" → four doorway cards → PICK | Four big cards are right *here* (first pick is the launch four). Required: no Back, no auto-pick. |
| 3 | Beginner tutorial prompt | [BEG-01](previews/BEG-01.jpg) | lesson note (verb + object) → world arrow → glyph | One lesson at a time as a pinned ink note; "Lesson 4" in Patrick Hand, never "Step 4 of 10". |
| 4 | Beginner HUD (`BEG-01`) | [BEG-01](previews/BEG-01.jpg) | your score → Road to Spookside chip → action hint | Coins hidden in First Haunt; the only goal shown is Level 5. |
| 5 | Level 5 graduation (`GRAD-01`) | [GRAD-01](previews/GRAD-01.jpg) | WELCOME TO SPOOKSIDE stamp → the four monsters → what's open → LET'S GO | ≤ 12 s, skip after 2 s, interrupted ≤ 5 s. Unlock list only shows what the runtime opens. No invented gift. |
| 6 | Hub HUD (`HUB-01`) | [HUB-01](previews/HUB-01.jpg) | PLAY ticket → Current Game slip → profile chip → nav | Two corners and one edge; the centre third is the Gate and the crowd. |
| 7 | Hub navigation | [HUB-01](previews/HUB-01.jpg) · [M-HUB](previews/M-HUB.jpg) | ribbons from the left edge (PC/TV), bookmarks from the top edge (phone) | Locker, Rewards, Profile, Ranked (with lock + level), Settings. Shop and Custom absent until real. |
| 8 | Current Game (`CG-*`) | [CG-STATES](previews/CG-STATES.jpg) | slip state word + dot → line → ticket label | 8 states incl. JIP closed = NEXT GAME. Never "finding a Casual server". |
| 9 | Monster select (`LS-01`) | [LS-01](previews/LS-01.jpg) · [LS-SCALE](previews/LS-SCALE.jpg) | hero + name → attack badge → rail → READY | Hero stage + info column never change; only the rail scales (4 → 8 → paged 12 → Monster Book 20+). One attack shown as identity, not a choice. |
| 10 | Ready (`LS-03`) | [LS-03](previews/LS-03.jpg) | READY! stamp → Change → ready count | READY becomes a stamp, not a disabled button. |
| 11 | Keep HUD (`HUD-K`) | [HUD-K](previews/HUD-K.jpg) · [carry](previews/HUD-K-carry.jpg) · [final](previews/HUD-K-final.jpg) | timer → you vs leader → objective line → actions | One top strip. Lit Fuse shown only as a 3-step stage (Spark/Lit/Hot) on the objective line when *you* carry; no number. |
| 12 | Ending (`PM-01`) | [PM-01](previews/PM-01.jpg) | TIME! stamp → who kept it | No white flash. |
| 13 | Top 3 (`PM-10`) | [PM-10](previews/PM-10.jpg) | 1st doorway with candles → 2nd/3rd → your place | Crooked doorway stage, stamped ranks, ribbons. ≈ 4 s reveal, skippable at once. |
| 14 | Scoreboard (`PM-20`) | [PM-20](previews/PM-20.jpg) | your row (candle band) → top 3 stamps → the rest | Ledger on paper. 16 rows fit desktop; phone uses 24 pt compact rows. |
| 15 | Rewards (`PM-30`) | [PM-30](previews/PM-30.jpg) | reward tiles → Level stamp → Mastery bar → challenge → Play again | Only granted rewards appear. Any press finishes all count-ups. |
| 16 | Locker (`LK-01`) | [LK-01](previews/LK-01.jpg) | monster → skin grid → preview + requirement | Craft class labels, no rarity. Mastery skins say "earned, not bought". |
| 17 | Rewards / Challenges (`RW-01`) | [RW-01](previews/RW-01.jpg) | claimable → in progress → reset timers | One Claim all; Werewolf-only challenge marked with the monster. |
| 18 | Profile (`PF-01`) | [PF-01](previews/PF-01.jpg) | portrait + name + title → record → Mastery | Public-friendly numbers only, no spreadsheet. |
| 19 | Settings (`ST-01`) | [ST-01](previews/ST-01.jpg) · [M-ST](previews/M-ST.jpg) | list → focused row → DONE | One list of 8, no tabs; changes apply live. |
| 20 | Ranked locked / eligibility (`RK-00`) | [RK-00](previews/RK-00.jpg) | "Ranked opens at Level 10" → requirement bars → ladder | Ranked theme = variable mode (teal-deep + silver), not new components. Requirement names match `RankedEligibility`. |
| 21 | Error / retry | [ERR-01](previews/ERR-01.jpg) · [NOTIF](previews/NOTIF.jpg) | what happened → what's safe → action | Connection modal is the only in-match modal. |
| 22 | Connection / profile error | [ERR-02](previews/ERR-02.jpg) | headline → reassurance → Try again | "Play without saving" is a product decision, flagged on the frame. |

## Design review standard, answered honestly

| Question | Answer |
|---|---|
| Good in a TikTok clip? | HUD, Top 3 and graduation: yes. The HUD strip is small and high-contrast; Top 3 and graduation are built to be screenshotted. |
| Kid understands the action in one second? | PLAY, PICK, READY, Claim: yes (one candle object per view). Lit Fuse stage: probably; needs the playtest. |
| Polished on a phone? | Phone frames exist for Hub, HUD, select, rewards, settings ([19 MOBILE](MOBILE_CONTROLLER_UI_V1.md)). Locker, Profile and Challenges have no phone frame yet. |
| Works from a couch? | Hub has a TV safe-area and focus map ([CTRL-01](previews/CTRL-01.jpg)); other screens need TV-scale passes. |
| Hand-authored? | Shapes, stamps and plates: yes. The world placeholders are flat and generic; they are not the product. |
| Unmistakably SPOOKSIDE? | With the Gate Ticket, doorways, candles and carved eyes visible: yes. Plain list screens (Settings) lean on the paper material alone and are the weakest. |
| Avoids the AI-concept look? | Mostly. Risk: hand-cut edges come from a noise filter in the mockups; the real 9-slices must be actually hand-inked in Figma/Procreate or they'll look procedurally wobbly. |
| Could ship publicly? | Not yet. Needs approved portraits (current renders show topology), real 9-slice art, a TV pass on every screen and the open questions in [MIDNIGHT_PAPER_AND_INK_V1](MIDNIGHT_PAPER_AND_INK_V1.md) §7. |
