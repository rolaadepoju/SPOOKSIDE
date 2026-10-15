# Midnight Paper & Ink V1

> **TEMP_FONT (2026-10-14):** Merriweather is a temporary display stand-in, not SPOOKSIDE branding. SPOOKSIDE will have its own display typeface; see [SPOOKSIDE_DISPLAY_TYPEFACE](SPOOKSIDE_DISPLAY_TYPEFACE.md).


**Status: WIP, NOT APPROVED.** SPOOKSIDE's production UI language, V1. It refines and partly supersedes [docs/ux/MIDNIGHT_PAPER_AND_INK.md](../ux/MIDNIGHT_PAPER_AND_INK.md) (the earlier system spec). Where the two disagree, this page wins once approved; the differences are listed in §6. Back to [00_HOME](../00_HOME.md).

Visual source: the static mockup board in [`tools/ui-prototypes/`](../../tools/ui-prototypes/) (41 frames), rendered to [docs/ui/previews/](previews/). Figma stays the intended source of truth; see [FIGMA_HANDOFF_V1](FIGMA_HANDOFF_V1.md) for why the frames are not in Figma yet.

## 1. The idea in one line

**Paper in the hand, ink on the night.** Menus are storybook paper sheets you hold up in front of the town. The HUD is ink stamped onto the night. Candle light is the only UI colour that glows, so it always means *act here* or *this is you*.

![Hub](previews/HUB-01.jpg)

## 2. Five rules

1. **Two materials, never a third.** *Paper* (bone sheets, ink text) for anything you read or choose. *Night* (blue-ink plaques, bone text) for anything you glance at while playing. No purple panels: plum is the sky and the vignette, never a surface.
2. **Cut paper on an ink plate.** Every raised element is a cut shape on a hard, unblurred ink plate offset down-right, like a slightly misregistered print. Edges are hand-cut (≈2 u wobble), never vector-perfect. Each role has its own silhouette: panel, ticket, plaque, doorway, ribbon, tag, slip.
3. **Candle means act.** Candle fills the one primary action per view, the focus mat, the selected notch and the player's own row. Nothing else glows. Pumpkin orange belongs to the objective only.
4. **Stamped, not floated.** State changes land as ink stamps (READY!, PICKED, CLAIMED, 1ST) with a short overshoot. Every state also changes shape, icon or words; colour is never alone.
5. **Readable first.** Body text is plain Builder Sans. Display type is Merriweather Black at ≤ 4 words. Texture lives in shapes and illustrations, never behind text.

## 3. What makes it SPOOKSIDE (the logo-hidden test)

With the logo hidden, these should still identify the game in a screenshot:

| Signature | Where it shows |
|---|---|
| **The Gate Ticket** (candle ticket with bites, perforated stub, the Curl) | PLAY, Current Game |
| **The doorway card** (crooked arch, apex left of centre) | every monster card, the Top 3 stage, the Ranked crest, the profile portrait |
| **Ink plate** under cut paper | every button, panel and tile |
| **Carved eyes** (two candle crescents) | loading, Coming Soon, empty and error states |
| **The Curl** (the Gate's spiral) | PLAY stub, PLAY icon, Spookside Legend, marketplace corner mark |
| **Candles** | Mastery (10 candles on a crooked shelf), the winner's doorway, the focus glow |
| **Ribbons and bookmarks** | Hub nav (from the left edge on PC/TV, hanging from the top on phone), book category tabs |

## 4. Type

| Family | Roblox | Role | Rule |
|---|---|---|---|
| **Merriweather Black** | `Enum.Font.Merriweather` (verify weight 900 via `Font.new` in Studio) | Display, Hero, Title, Rank Label, stamps | ≤ 4 words in caps; sentence case for titles |
| **Builder Sans** | `BuilderSans` family (Medium/Bold/ExtraBold) | Every functional word and every number | Tabular digits for HUD numbers; Figtree stands in for it in the mockups |
| **Patrick Hand** | `Enum.Font.PatrickHand` | The margin note: flavour lines, lesson numbers | One line max, never instructions |

**Grenze Gotisch is retired** from player-facing text. It is blackletter: caps are slow to read at phone size, and it reads medieval/gothic, which this brief rules out. Full scale: [UI_TOKENS_V1](UI_TOKENS_V1.md) §3.

## 5. Reference principles

Not a fresh web study: these are principles from widely known games and print traditions, stated so they can be interpreted rather than copied.

| Principle | Seen in | Why it works | SPOOKSIDE's version |
|---|---|---|---|
| A HUD that lives in the corners and one strip, and leaves the centre to the world | competitive party brawlers, hero shooters | Moving clips stay readable; the eye returns to one place for state | One top-centre strip (you · timer · leader), objective line, actions in one corner |
| Menus as physical objects | card and board games, storybook adventure games | Objects carry identity better than flat panels and are easy to read as "a thing I can pick up" | Paper sheets, tickets, tags, ribbons, doorways |
| One primary colour that always means act | well-made console UIs | Players learn it in one session; nothing else competes | Candle |
| Characters sell the menu | collectible character games | A roster screen is a character showcase, not a spreadsheet | Hero stage + doorway rail; attack shown as identity, not stats |
| Print-making imperfection (misregistration, stamped ink) | risograph, woodcut, letterpress | Warmth and hand-made feel without photo textures | Ink plates, stamped states, hand-cut edges |
| Celebrations that respect your time | good mobile results flows | Skippable reveals keep the reward feeling earned, not extracted | Top 3 ≈ 4 s, rewards ≤ 0.8 s per step, any press finishes |

## 6. Changes from the earlier spec

| Earlier ([docs/ux/MIDNIGHT_PAPER_AND_INK.md](../ux/MIDNIGHT_PAPER_AND_INK.md)) | V1 | Why |
|---|---|---|
| Card surface `plum-800`, raised `plum-700` | Paper (`#EFE3CA`) for menus; Night (`#151827`) for HUD | Purple-in-purple flattened hierarchy (audit P0-2) |
| Display font Grenze Gotisch | Merriweather Black | Legibility for ages 9–15; not medieval |
| Rarity frames Common/Rare/Epic/Legendary (§10) | **Removed.** Skin *craft classes* (Finish, Costume, Remake, Heirloom) are labels, not loot tiers | Brief: no rarity tiers |
| `Btn/HUDPlay` = oversized primary | Gate Ticket | PLAY needs its own shape |
| Hub rail of tilted cards; phone PocketBook menu | Left-edge ribbons (PC/TV), top-edge bookmarks (phone) | Smaller, more physical; phone nav must avoid the thumbstick |
| Account XP = candle fill | XP = Moon Blue; Mastery = candle | Separates the two progress systems at a glance |
| Coin colour amber | Coin = copper rim + patina face + crescent stamp | Distinct from candle CTAs and the pumpkin |
| Battle Pass intro modal allowed | Not part of launch | Brief |

Unchanged and still binding: 4-unit grid, contrast floors, reserved pumpkin orange, colour-never-alone, one modal at a time, focus rules, Reduced Motion/Flash behaviour, shippable-fonts-only rule.

## 7. Open questions for review

1. Coin identity: copper + patina is deliberately not gold. If playtesters don't read it as money in one second, fall back to warm brass with the same crescent stamp.
2. Phone Dash on the left thumb: ergonomic theory, needs a playtest. Fallback is a right-thumb arc.
3. Merriweather Black at 900: confirm the weight exists in Roblox's family; if only Bold ships, raise display sizes ~6%.
