# UI visual audit V1: the runtime UI as it is today

> **TEMP_FONT (2026-10-14):** Merriweather is a temporary display stand-in, not SPOOKSIDE branding. SPOOKSIDE will have its own display typeface; see [SPOOKSIDE_DISPLAY_TYPEFACE](SPOOKSIDE_DISPLAY_TYPEFACE.md).


Audit of the provisional runtime UI on `integration/full-production` at `1674e8d` (`src/client/UI/`: `Theme.luau`, `Kit.luau`, `Screens/*`). Source-only: nothing was run in Studio for this audit, so every finding comes from the code, its sizes and its strings. Part of the [Midnight Paper & Ink V1](MIDNIGHT_PAPER_AND_INK_V1.md) pass. Back to [00_HOME](../00_HOME.md).

**Short version:** the runtime UI is honest and functional, and it was explicitly built as TEMP. Visually it has no identity. With the logo hidden, a screenshot reads as "a Roblox game with a dark theme". Every surface is the same 4 px-radius plum rectangle with a bone stroke. The only thing that says SPOOKSIDE is the blackletter stamp, and that is the least readable element on screen.

Ranking: **P0** harms visual identity · **P1** harms usability · **P2** polish.

## P0: identity

| # | Finding | Where | Why it matters | V1 answer |
|---|---|---|---|---|
| P0-1 | **One shape for everything.** `Kit.card` and `Kit.button` both make a 4 px `UICorner` rectangle with a 2 px bone stroke and a 4 px shadow. Panels, chips, buttons, monster cards, podium blocks and the XP track are the same object at different sizes. | `Kit.luau` `card`, `button`, `bar` | Shape is the strongest identity carrier in a moving clip. A single rounded rectangle is the default Roblox look the art bible rejects. | Shape vocabulary per role: cut-paper panel, ticket button, night plaque, doorway card, ribbon, tag, slip ([UI_COMPONENT_LIBRARY_V1](UI_COMPONENT_LIBRARY_V1.md) §1). |
| P0-2 | **Purple inside purple.** Default card fill is `plum800`, raised is `plum700`, disabled falls back to `plum800`, the menu buttons are `plum700` on `plum800` cards on a plum-tinted world. | `Theme.color`, `Kit.button` | Plum everywhere flattens hierarchy, makes candle the only contrast, and reads as "generic dark mode". | Plum demoted to atmosphere only. Menus are **paper** (light) with ink text; the HUD is **night** (blue-ink, low chroma) ([UI_TOKENS_V1](UI_TOKENS_V1.md) §1). |
| P0-3 | **Blackletter for the loudest words.** `Kit.stamp` sets MATCH stamps, LEVEL UP and WELCOME TO SPOOKSIDE in Grenze Gotisch 72 with a 3 px stroke. | `Theme.font.display`, `Kit.stamp` | Blackletter caps are hard for 9-year-olds at a glance, and read medieval/gothic, which the brief rules out. The most important moments are the least legible. | Merriweather Black for display; Grenze Gotisch retired ([MIDNIGHT_PAPER_AND_INK_V1](MIDNIGHT_PAPER_AND_INK_V1.md) §3). |
| P0-4 | **PLAY is a stretched primary button.** A 420×190 card holding a full-width 72 px candle rectangle and two lines of caption. It looks like every other primary, just wider. | `HubScreen` play card | The single most important action in the game has no shape of its own. | Gate Ticket: a candle admission ticket with bites, a perforated stub and the Curl ([P0_SCREEN_REVIEW_V1](P0_SCREEN_REVIEW_V1.md) HUB-01, `EXP-PLAY`). |
| P0-5 | **Hub nav is a simulator sidebar.** Profile chip 360×132, loadout card 360×54 and five 220×46 stacked buttons form a 520 px-tall column down the left edge. | `HubScreen` | The Hub should feel like a place first. A stack of identical buttons framing the screen edge is the generic simulator layout. | Slim paper ribbons peeking from the left edge (desktop/TV), bookmarks hanging from the top edge (phone). |
| P0-6 | **The podium is three boxes.** Top 3 = three cards of 240×240/200 in a row. | `MatchScreens.podium` | Top 3 is the screenshot moment. Three boxes don't get shared. | Crooked doorway stage, candles on 1st, stamped ranks, ribbons with names (`PM-10`). |
| P0-7 | **Monster cards are rectangles with a Pick button.** 200×330 (match) and 220×380 (first pick) cards with text and a 172×44 "Pick" button inside each. | `MatchScreens.loadoutSelect`, `BeginnerScreens` | The monsters are the product; their cards carry no silhouette, no portrait shape, no personality. Four buttons labelled Pick is noise. | Doorway card (arched tarot) with the render inside; one PICK/READY action for the screen. |
| P0-8 | **No material language.** No paper, no ink, no carved light, no Curl: the art bible's Crooked & Candlelit vocabulary is absent from the UI. | everywhere | Without it the UI and the world look like two different games. | Paper sheets, ink plates, carved-eyes loader, Curl on PLAY and progress caps. |

## P1: usability

| # | Finding | Where | V1 answer |
|---|---|---|---|
| P1-1 | **Toggles are a button labelled "Switch".** The state lives in a text label next to it, so the control never shows its own state. | `SettingsPanel` (110×44 "Switch") | Lantern toggle that shows On/Off in shape, fill and word. |
| P1-2 | **Settings has 10 rows with overlapping meaning.** "Reduced motion" and "Reduced camera motion" are both toggles, plus a separate "Camera shake" unit; "Menu sounds" is a fifth volume. | `SettingsPanel` rows | P0 list of 8: Master, Music, Effects, Ambience, Reduced motion, Reduced camera shake, Reduced flash, UI size ([UI_COPY_REVIEW_V1](UI_COPY_REVIEW_V1.md)). Menu sounds folds into Effects until someone asks. |
| P1-3 | **A text "Settings" button sits on the match HUD.** 130×44 at top-right during Live play. | `MatchScreens.start` | Small night menu seal (icon button) in the corner. |
| P1-4 | **Keep HUD fragments.** Timer 150×60 top-centre, a 420×92 card bottom-centre, a 280×140 "Top keepers" list top-right and a carrier line 600×34 near the bottom: four places to look. | `MatchScreens.keepHud` | One top-centre strip (you · timer · leader) plus the objective line under it; actions bottom-right. |
| P1-5 | **Coins compete with the player name.** The profile chip stacks name, level, XP bar and "… Coins" in amber. | `HubScreen` | Coins move to a small separate chip top-right; level becomes a hex badge. |
| P1-6 | **Disabled = grey plum.** `setEnabled(false)` swaps fill to `plum800` and text to `bone500`, with no reason shown. | `Kit.button` | Disabled keeps its shape, desaturates to paper-shade, stays focusable and always shows its reason. |
| P1-7 | **Focus is the default Roblox selection box.** `Kit.focus` sets `GuiService.SelectedObject` without a `SelectionImageObject`. | `Kit.focus` | Candle mat (shape-following, glowing) + lift + 0° tilt + input glyph. |
| P1-8 | **No input glyphs anywhere.** Console and keyboard players get no hint which button does what. | all screens | Live-swapping glyphs on primary actions and the HUD action stack. |
| P1-9 | **Text-only error lines.** Errors are a caption under PLAY (`playDetail`), with no icon or tone. | `HubScreen` refusals | Banners and toasts with an icon per tone and human copy. |
| P1-10 | **Phone compact mode shrinks the desktop layout.** `Kit.compact` swaps sizes but keeps the same structure; the left column was sized to "just fit" 550 px. | `Kit.whenCompact`, `HubScreen` comment | Phone has its own layout: top-edge nav, ticket right-middle clear of the Roblox jump button, Dash on the left in match. |

## P2: polish

| # | Finding | V1 answer |
|---|---|---|
| P2-1 | Shadows are 80% `ink950` offset 4 px under rounded corners: reads as a soft generic shadow. | Hard ink plate, shape-matched, 3–6 px down-right. |
| P2-2 | Progress bar is a teal track with a candle fill: no numbers on the bar, no end-cap. | XP = moon blue, Mastery = candle; numbers always shown beside the bar. |
| P2-3 | One stamp animation, overshoot from 1.35 then fade; same for every celebration. | Ink Snap motion tokens per event ([UI_MOTION_V1](UI_MOTION_V1.md)). |
| P2-4 | Loading/travel card is a sentence on a dark card with an eye pair. | Carved-eyes loader + flavour line + steps. |
| P2-5 | Copy drift: "You can change any time in the Locker." (runtime) vs "Switch any time between matches." (copy deck); "Back to Spookside" vs "Back to Hub". | [UI_COPY_REVIEW_V1](UI_COPY_REVIEW_V1.md). |
| P2-6 | No empty states (Rewards: "Daily rewards aren't on in this test yet."). | Empty states with an illustration line and what to do next. |

## What is good and must survive

- **Server-deadline countdowns** (`Countdown`) and the **focus contracts** (`FocusGraph`, `SliceFocusMaps`): the visual layer changes, the contracts don't.
- **Modal input capture** in `Kit.openModal`: menus suppress gameplay, B is Back in menus and Dash in play. V1 keeps this behaviour exactly.
- **Reduced Motion short-circuits every tween.** Keep.
- **No dead buttons**: the Hub only shows destinations that exist. Keep, and extend: V1 never shows a menu entry without a screen.
- The token **names** in `Theme.luau` map one-to-one to V1 roles, so the swap is a token file plus 9-slice art, not a rewrite.

## 3D world visibility

Computed from the frame sizes at 1920×1080: the runtime Hub covers about 10% of the screen (chip 360×132, loadout 360×54, menu 220×262, play card 420×190). The V1 Hub covers about 11–12% (profile chip, coin chip, visible ribbon ends, Current Game slip and ticket). V1 is **not** smaller; the improvement is that the UI sits in two corners and one edge instead of a full-height column, and the centre third stays clear for the Gate and the crowd. Menus keep a 60–70% scrim so the town stays visible behind them.
