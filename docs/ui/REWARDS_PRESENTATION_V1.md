# Rewards presentation V1

**WIP, NOT APPROVED.** How SPOOKSIDE shows what you earned. Previews: [PM-30](previews/PM-30.jpg), [M-PM30](previews/M-PM30.jpg), reward cards in [COMP-B](previews/COMP-B.jpg).

## Principles

1. **Only what the server granted.** The client never predicts or rounds up a reward. If a reward type isn't granted by the runtime, its card does not exist.
2. **Satisfying, not extracting.** Count-ups, stamps and one candle light; no rarity fireworks, no loot-box language, no "claim" spam, no fake urgency, no casino sounds.
3. **Fast.** Each step ≤ 0.8 s, the whole sequence ≤ 4 s, and any press finishes everything instantly.
4. **Open.** Every reward is visible before you earn it (Mastery shelf, challenge cards); nothing is a mystery box.

## Order on the results sheet

XP counts up → Level stamp (if any) → Coins → Mastery bar fills and candle lights (if a level was reached) → challenge ticks → unlocks (Title, Stamp, Banner, Finish, attack eligibility) as New tiles.

## Reward types

| Reward | Tile art | Amount line | Extra |
|---|---|---|---|
| XP | lantern (`xpart`) | +180 | Level bar under the tiles; overflow fills, stamps LEVEL n, restarts from the remainder |
| Coins | coin (`coinart`) | +120 | Coin chip stamps "+120" when the Hub returns |
| Level up | stamp "Level 8" on the XP tile | n/a | Medium toast in the Hub if missed |
| Mastery progress | candles | +180 Werewolf Mastery | bar in candle colour with numbers |
| Mastery level up | candle lights on the tile | Mastery 5 | names the reward: "Signature emote" |
| Challenge progress | challenge ticket row | 47 / 60 | no tile unless completed |
| Challenge complete | flame seal | Claim | one press; Claim all on the Challenges screen |
| Cosmetic unlocked | the item's art | name | New stamp; Equip shortcut |
| Attack eligibility | attack icon + signal stripe | Eligible | "New attack slot", never "more power" |
| Title / Stamp / Banner | ink label / round stamp / banner swatch | Unlocked | New stamp |
| Multiple rewards | tiles in one row, max 5 | n/a | 6+ collapses into "+3 more" opening a list |

## Level and XP

Level is a hex ink badge with a candle outline (Hub profile chip, results, profile). XP is Moon Blue. Level never dominates a screen: on the Hub it's a 30 px badge. Max level state (if one exists later): the bar is replaced by a candle-bright "Maxed" stamp.

## Rewards V2: the prize scene, the Coin and the XP tag (2026-10-15)

**Built in code; the prints are rendered and pending upload.** Until the lead uploads them, every print keeps a TEMP stand-in in the same slot.

**The scene** is `Shared/UX/RewardSceneView` (pure, specs in `tests/RewardScene.spec.luau`), played by `Screens/Match/Postmatch.rewards`.

- **Order and motion:**
  1. A dark crooked prize board settles (WOOD_HEAVY).
  2. The Account XP tally tag lands (PAPER_SETTLE), and the Level stamp follows it.
  3. The Coin stamps down (INK_SNAP).
  4. The Mastery artifact appears.
  5. Each amount counts up once its prize is down.
  6. CONTINUE / PLAY NEXT come in at the scene's end.
- **Timing.** Each step is ≤ 0.8 s and the whole scene is ≤ 4 s for any number of prizes; the spacing compresses. Reduced Motion puts every beat at 0.
- **Data flow is unchanged.** `PostmatchView.rewards` still decides what was earned. The scene only reorders for presentation (XP → Coins → Mastery → the rest) and never edits the view.
- **Board size.** `RewardSceneView.board` sizes the board around the scaled prize row. That covers desktop (row centred under the title) and phone/tablet (row beside the progress band at its fit scale, the layout from 71a6003 / cb49068). The row now starts at `ROW_Y = 124` so the board's candles have room under the title.
- **Numbers.** Every amount sits on paper: the Coin's tag on its string, and the XP chip under the tag. They are set in Builder Sans (`Theme.type.score`), so they stay legible on the dark board.
- **Mastery.**
  - The Mastery artifact and the candle ignition in the Mastery band are owned by the Mastery presentation.
  - `RewardArtifacts`' mastery branch is marked **MASTERY ARTIFACT SLOT**. Its entrance is the scene's `appear` beat; `Postmatch`'s `arrive` lands it like paper until the Mastery presentation replaces that.

**The prints** come from `tools/blender/ui/build_reward_art.py` (background Blender). Each is modelled, rendered on a transparent film and finished with the one ink outline, then written to `assets/ui/rewards/`:

| Print | Size | Use |
|---|---|---|
| `reward_coin_icon` | 128² | `Ink/Icons` "coin": the HUD corner Coins (`Pieces.coins`) and every coin chip |
| `reward_coin_hero` | 512² | the Coin on the prize board |
| `reward_xp_icon` | 128² | `Ink/Icons` "xp" |
| `reward_xp_hero` | 512² | the XP tally tag on the prize board |
| `reward_board` | 1024×512 | the prize board, a 9-slice (200, 160, 824, 400; SliceScale 0.5): the candles stay in the corners |

- **The SPOOKSIDE Coin.**
  - A chunky, slightly crooked brass coin with a nicked edge and a softly hammered copper-brass rim.
  - The **teal patina field** keeps the identity from [CURRENCY_UI_V1](CURRENCY_UI_V1.md).
  - The **town mark** is embossed on it: a crooked little house whose chimney smoke rolls into the Curl, plus a **punched crescent**.
  - It is not Robux, and not a gold disc with a letter.
  - The icon still reads at 16–32 px as a ringed teal coin with an ink edge (`docs/art/review/rewards/RewardArt_Review.png`).
- **The Account XP tally tag.**
  - A parchment tag on a string: brass eyelet, torn bottom, curled corner.
  - The town seal is stamped in Moon Blue ink (`#2F5FA8`, the XP accent): three crooked rooftops under the Curl, with a tally of strokes beneath.
  - Its silhouette is a tag, never a disc: it can't be confused with the Coin, and it is paper, not the Mastery candle.
- **Registry.** All five prints are listed in `assets/ui/ui_art.json`. `tools/ui-art/generate.mjs` lists them as rendered prints and `--check` verifies their files and sizes. They are also in `Ink/Art` with **id 0** (pending upload; ui-static-checks rule 12).

**Render critique.**

- Pass 1: the tag's printed face fell on the edge material because the outline winds clockwise, so it showed blank. The house read as a generic "home" icon. The flames rendered white.
- Pass 2: the face was assigned by height. The house is crooked with a taller, bent chimney and a bigger Curl. The flame is amber.
- Still: the coin's edge is flat-shaded, and the house is still close to a UI "home" glyph at 128 px.

**Needs Studio / phone:**

- The upload itself.
- The board's 9-slice at phone sizes.
- The stamp's feel.
- Prize legibility on the board at the row's 0.4 floor.
- The Level stamp's place in the row.
