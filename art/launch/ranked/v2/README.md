# Ranked badge ladder v2 (canonical)

**Supersedes `art/launch/ranked/` (Unranked, Wick, Ember, Lantern, Moonlit, Hexed, Haunted, Crowned).** That set used an invented ladder; this one follows the ladder locked in `src/shared/Ranked/RankedMath.luau` and `docs/architecture/RANKED_SYSTEM.md`. Style: Crooked & Candlelit (`docs/art/art-bible.md`) and Midnight Paper & Ink (`docs/ui/UI_TOKENS_V1.md`, `docs/ui/RANKED_VISUAL_SYSTEM_V1.md`). Image candidates only: nothing is uploaded or wired into the game.

## The ladder (ascending, 18 ranks)

Bronze III, II, I · Silver III, II, I · Gold III, II, I · Platinum III, II, I · Diamond III, II, I · Master · Nightmare · Spookside Legend

## Division advancement rule

**III is the entry division of a tier and I is the top.** You read the step from the structure of the drawing, not from a numeral:

| Division | Structure |
|---|---|
| III (entry) | the bare tier seal with its crescent, one wide painted rim |
| II | adds a **candle crest** on a sconce cup on top of the seal, and a **second rim ring** (lit inner band) |
| I (top) | adds a **crown of three candles** with two curls between them, the second rim ring, and a **ribbon** across the foot |

You can still tell the three divisions apart at 32 px: no crest, then one spire, then a three-candle crown with a ribbon (see the flat-ink silhouette rows). The art carries no numerals. The sheets and the UI text show the numerals.

## Tier materials and shapes

Each tier has its own outer silhouette so the ladder reads without colour. The materials are painted with a single soft light-to-shade gradient. They never use chrome, glitter or neon.

| Tier | Silhouette | Material (rim / face / crescent) |
|---|---|---|
| Bronze | plain crooked round seal | copper `#D08A45` rim, warm brown face, peach crescent |
| Silver | round seal with soft wax-seal scallops | silver `#C9CFE0` rim, night-blue face, pale moon crescent |
| Gold | round seal with twelve soft crooked points (a candlelit sun seal) | candle `#F6C55E` / candle deep `#C98E2A` rim, plum face, candle-bright crescent |
| Platinum | eight-point cut star seal, blunt points, teal rivets on the points | pale teal-silver rim, teal-deep face, teal `#5BB8B0` accents |
| Diamond | eight-point cut star seal, long sharp points, faceted rim and face | moonlit glass: pale lavender rim, lavender/teal painted facets, bone crescent |
| Master | the crescent moon itself, with a candelabra of three candles standing in its cradle | moon-text lavender rim, bone moon face, a warm candlelit patch painted on the face |
| Nightmare | an ink mask with carved candle eyes, curled candle horns and a stitched grin (cute-creepy) | plum rim, ink-plum face, candle eyes |
| Spookside Legend | full moon carved with the Curl, a five-candle crown, a plum ribbon and a ring of opaque sparks (full drawing) | candle-gold double rim, bone moon face, plum ribbon |

Shared family DNA: an ink edge, an ink plate dropped under each piece, a painted rim band, a carved inner ink line, a dark painted face (or a bone moon face for the top two moons) and bone candles with curled flames. The doc rules hold: no shields, no wings, no laurels. The doc lists Bronze, Silver and Gold all as round seals. Here Silver and Gold vary the round seal's edge (scallops, soft points), so the three still share a round family but stay apart in silhouette at 64 px and up.

## Sizes and files

- `badges/{32,64,128,512}/rank_<id>_<px>.png`, transparent. The ids are `bronze_3 bronze_2 bronze_1 silver_3 … diamond_1 master nightmare spookside_legend` (the number is the numeral: `bronze_3` is Bronze III, the entry division).
- The 32 and 64 px sizes use the `small` drawing: thicker ink, bigger flames, a wider rim, and no grain, craters, sparks, curls or facet lines. The 128 and 512 px sizes use the `full` drawing.
- Every badge shares one framing: the seal body has the same size and position in every division seal, and the crests use the head room above it. Rows of badges line up in the UI.
- `source/rank_<id>.svg` (full) and `source/rank_<id>_small.svg` (small).
- `sheets/ladder_sheet.png`: all 18 ascending, with names in the brand lettering. The numerals are drawn with the brand I glyph.
- `sheets/sheet_32px.png` and `sheet_64px.png` show the real PNGs at 1x on night, Ranked Deep and paper, plus a flat-ink silhouette row. The `_x4` versions are nearest-neighbour blow-ups.
- `sheets/ui_test_dark.png` is a Ranked header (128), profile chips (64) and a results list (32) on night `#151827` and Ranked Deep `#13283A`.
- `sheets/ui_test_paper.png` is the same on paper `#EFE3CA` and bone with ink text, plus a flat-ink silhouette row at 64 px.

## Rebuild

```
node art/launch/source/ranked_v2/ladder.mjs
```

The script uses the shared libraries in `art/launch/source/lib/` and does not modify them. `ranked_v2/render.mjs` is a copy of `lib/render.mjs` with an `htmlToPng` added for the nearest-neighbour blow-ups. It needs Playwright Chromium. The output is deterministic.

## Honest weak spots

- **Round tiers at 32 px:** Bronze III, Silver III and Gold III have nearly identical flat silhouettes at 32 px (the scallops and points are about a pixel). At that size the tier reads from colour: copper on brown, silver on blue, gold on plum. Bronze and Gold are the closest pair. At 64 px the edges separate them.
- **Crests change the height:** a II or I badge is taller than a III, by design. In a tight 32 px row, the III badges look smaller because their seal does not fill the square.
- **Diamond:** the faceted face is the busiest drawing. On the pale facets the crescent has less contrast than on the other tiers.
- **No soft halos:** the soft semi-transparent halos behind Master and Spookside Legend were removed after lead review, because they read as a grey smear at 32/64 px and on paper. Each edge is now crisp ink. Master's candlelight is an opaque warm patch painted inside the moon face; its edge is hard, which reads as painted but is a little flat at 512. Legend keeps only opaque sparks outside its edge (full drawing only).
- **Plain pieces:** the sconce cups and ribbons are serviceable but plain. They are the most generic shapes in the set.
- **Master at 32 px:** the three cradle candles read as a few bright dots. The crescent silhouette carries the read.
- **Not yet verified in a game UI:** these are vector-drawn launch images. They have not been checked in Roblox Studio or on a device.
