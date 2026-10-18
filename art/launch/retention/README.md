# Retention / level reward presentation cards

**Launch image sprint, Lane E. WIP, not approved.** These are presentation images (results/toast hero art, store and social use). They are not wired into the runtime UI.

Seven mini-scene cards in one family. Each is 1200x900, with a 600x450 downscale.

| File | Moment | Edge | Scene |
|---|---|---|---|
| `cards/level_up.png` | Account level up | CANDLE | The hex ink Level badge with a candle edge and a candle chevron breaking out of its top. Its centre is an **empty recess** for the number. The real Moon Blue XP tally tag (`assets/ui/rewards/reward_xp_hero.png`) leans on it, with two crooked candles and a crescent. |
| `cards/daily_complete.png` | Daily challenge complete | PAPER | One torn slip pinned to a plank notice board, with tonight's teal crescent and the flame seal (challenge complete, per REWARDS_PRESENTATION_V1). |
| `cards/weekly_complete.png` | Weekly challenge complete | PAPER | Three slips fanned on the board, the full moon carved with the Curl, seven lit tally candles (the whole week) and the flame seal. |
| `cards/first_keep.png` | First Keep of the day | PAPER | The **real Hero Pumpkin render** (`art/launch/marketing/source/renders/endcard_pumpkin.png`) with the one ink outline, on a doorstep in the Crooked Suburb rooftops in its amber pool. A plum "1" wax seal sits beside it. |
| `cards/first_top_finish.png` | First top finish | PAPER | The Top Keepers stage redrawn in 2D from `Top3Stage.blend` and its renders: crimson scalloped valance and drapes, string lanterns, the crescent, and three plinths in the stage colours (purple, crimson/gold, teal/brown). All three are lit, and the centre one most. |
| `cards/mastery_candle.png` | New Mastery candle | CANDLE | The Mastery shrine: roof beam, posts, round moon window with the branch and Curl, and the curved shelf. The new candle is tall and brightest. Older candles are lit; the next ones are unlit lavender with bare wicks. A **blank plaque** on the shelf takes the level. |
| `cards/rank_promotion.png` | Rank promotion | CANDLE | Ranked teal night. The old badge goes on a small pedestal, then a silver rise with a candle chevron, then the new badge in a candle glow over the current Ranked `promotion_flourish`. **Baked with the v2 badges Gold II -> Gold I.** `cards/rank_promotion_empty.png` (+ `_600`) is the same card with empty badge slots. |

Other outputs:

- `retention_sheet.png` is the contact sheet on the night backdrop.
- `cards/slots/<moment>_slots.png` shows each card with its runtime slots drawn as dashed magenta boxes. It is for review only and never ships.
- `cards/slots.json` gives the slot coordinates in machine-readable form.

## Family rules

- **Card.** A crooked cut card in ink (`#1B1626`) with the top-left corner cut, on a hard ink plate offset down-right. The pixels outside the card and plate are **fully transparent**, so the card can be dropped over any results scrim. The contact sheet supplies its own night backdrop.
- **Night window.** The scene lives in a crooked window with a vignette and paper grain.
- **Edge = meaning.**
  - PAPER cards (bone title, paper-shade inner rule) are for earned items.
  - CANDLE cards (candle title, candle inner rule, warm glow clipped to the card) are for an important change: level up, new Mastery candle, rank promotion.
- **Text.**
  - The kicker sits on a pinned paper tab, in ink lettering.
  - The title is stamped in the brand alphabet (`lib/lettering.mjs`) and is ≤ 2 words.
  - Neither uses a system font.
- **The Curl** appears once per card as the small corner mark at bottom right. It also appears where it is the motif itself: the weekly moon and the shrine branch.
- **Not used:** no rarity colours, no rainbow, no neon, no numbers presented as data. The "1" seals on First Keep are part of the moment's meaning ("first"); they are not a stat.

## What is baked vs a slot

Coordinates are in 1200x900 card pixels. Halve them for `_600`.

| Slot | Cards | Box (x, y, w, h) | Runtime layer |
|---|---|---|---|
| `reward_line` | all | 330, 704, 540x72 (centre 600, 740) | The granted reward line on the blank paper slip, e.g. "+180 XP · Level 8" or "Signature emote unlocked". Builder Sans Bold, `ink/primary` on paper, one line, centred. Show only what the server granted; if nothing extra was granted, hide the slip or leave it blank. |
| `level_number` | level_up | 520, 260, 160x140 (centre 600, 330) | The new level number in the empty hex recess. Builder Sans ExtraBold in `candle/400` with an ink stroke (UIStroke), sized to about 90 px cap. A dotted candle-deep ring marks the recess edge. |
| `mastery_level` | mastery_candle | 544, 484, 126x46 | The Mastery level ("Mastery 5" / "M5") on the shelf plaque, ink on paper. The monster's name belongs in `reward_line`. |
| `rank_old_badge` | rank_promotion | 197, 197, 266x266 (centre 330, 330) | The previous rank badge (512 art scaled to 266), drawn at about 0.6 opacity. |
| `rank_new_badge` | rank_promotion | 637, 119, 386x386 (centre 830, 312) | The new rank badge (512 art scaled to 386), full opacity. It sits over the flourish and the glow. |

**Rank badges.** `art/launch/ranked/v2/badges/512/` landed while this lane was finishing, so `rank_promotion.png` bakes two real v2 badges: **Gold II (old, 0.6 opacity) -> Gold I (new)**. No superseded Wick/Ember/... badge is used.

- I chose a division promotion on purpose. In the v2 art the top division (I) carries extra candles and a ribbon, and the entry division (III) is plain. A tier promotion such as Gold I -> Platinum III therefore looks like a step down on this card.
- For a runtime that layers the badges itself, use `rank_promotion_empty.png`. It has dark recesses with dashed silver rings at the boxes above.
- To bake any other pair:

  ```
  node art/launch/source/retention/retention.mjs --rank-old art/launch/ranked/v2/badges/512/<old>.png --rank-new art/launch/ranked/v2/badges/512/<new>.png
  ```

  Each badge is drawn at 2.3x its slot radius. Any transparent square PNG works.

**How a runtime layers it.** Use the card PNG as an ImageLabel with a fixed 4:3 aspect (UIAspectRatioConstraint 1.333) and position the slot frames by scale. For example, `reward_line` is at Position {0.275, 0}, {0.782, 0} and Size {0.45, 0}, {0.08, 0}; derive the others from the table (x/1200, y/900). Text is set by the client from the server-granted reward view model only (`PostmatchView.rewards` / `RewardSceneView`). The card never implies a value.

## Real assets reused

- The XP tally tag `assets/ui/rewards/reward_xp_hero.png`.
- The white wax seal print `assets/ui/seal_wax.png`, tinted deep red for the flame seal.
- The Hero Pumpkin render `art/launch/marketing/source/renders/endcard_pumpkin.png`.
- The Ranked `art/launch/ranked/support/promotion_flourish_1024.png`, which is current and not superseded.
- The brand lettering, plus the candle/flame/crescent/Curl kit, from `art/launch/source/lib/`.

The Top Keepers stage and the Mastery shrine are hand-drawn 2D readings of `art/blender/top3/Top3Stage.blend` (`docs/art/review/top3/`) and `art/renders/mastery/`. The existing renders of those two are opaque, dim review renders that would not sit on the card cleanly, and no new 3D was rendered.

## Weak spots (honest)

- **Level Up.** The empty recess reads as a hole until the runtime fills it, so the PNG alone looks unfinished there. That is by design (no fake number), but the card is not a stand-alone marketing image.
- **The blank reward slip** on every card has the same problem: without runtime text it is a large empty paper strip. For store or social use, either add a real line or crop it off (the scene and title sit above y = 690).
- **Rank Promotion.** The candle chevron at the end of the silver rise is partly overlapped by the flourish's spikes and reads more like a hook than an arrow. With the Gold I badge in, the flourish spikes compete a little with its side candles. The baked pair is one example; a real runtime must show the player's actual old and new rank (use the empty variant).
- **First Keep.** The Hero Pumpkin render is the plain marketing render (no carved face), and its soft 3D shading is a different finish from the flat-ink 2D around it. The ink outline filter bridges that, but it is the one mixed-media card.
- **Top Finish.** The 2D plinths are a simplification of the Blender stage. The plinths are empty (no monster on top), which is deliberate because the card is player-agnostic, but it feels a little vacant. All three plinths are lit so it doesn't imply 1st place; the centre one is still the focus.
- **Mastery.** The new candle covers most of the moon window. Only seven candles are shown, not the full ten-candle shelf, and there is no monster in the shrine.
- **Daily vs Weekly** differ by kicker, moon and slip stack, but share the title COMPLETE! and the board. At 600 px they are distinguishable; at thumbnail size they are close.
- **Not checked yet:** contrast and legibility on phone sizes in Studio, and runtime placement of the slot text.

## Rebuild

```
node art/launch/source/retention/retention.mjs [--rank-old <png> --rank-new <png>]
```

- Needs Node and the pre-installed Chromium (Playwright, via `lib/render.mjs`). It takes about 25 s.
- It writes the cards, the `_600` files, the slot overlays, `slots.json` and the contact sheet here, and the SVG sources to `art/launch/source/retention/svg/`.
- The SVG sources reference the embedded prints by relative repo path instead of base64.
- Everything is seeded, so a rebuild is deterministic.
