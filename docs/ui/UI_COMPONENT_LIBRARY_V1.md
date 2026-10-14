# UI component library V1

**WIP, NOT APPROVED.** Every component in [Midnight Paper & Ink V1](MIDNIGHT_PAPER_AND_INK_V1.md), with its shape, states and Roblox build. Previews: [COMP-A](previews/COMP-A.jpg) (buttons, glyphs, HUD, toasts, stamps, banners), [COMP-B](previews/COMP-B.jpg) (cards, progress, rewards, settings, touch, rows, shop), [SHAPES](previews/SHAPES.jpg). Mockup source: [`tools/ui-prototypes/src/kit.mjs`](../../tools/ui-prototypes/src/kit.mjs) and [`parts.mjs`](../../tools/ui-prototypes/src/parts.mjs).

## 1. Building blocks

| Shape | Silhouette | Used by |
|---|---|---|
| **Panel** | one big chamfer top-right, a half-size one bottom-left | Panel, Modal, sheets, books, reward tile, Current Game slip |
| **Ticket** | chamfers top-left and bottom-right | every button; challenge card |
| **Gate Ticket** | ticket + semicircle bites at both ends + perforated stub | HubPlayButton only |
| **Plaque** | four small chamfers | HUD chips, currency chip, profile chip |
| **Doorway** | crooked pointed arch, apex at 47% | MonsterCard, MonsterHero frame, Top 3 stage, profile portrait, Ranked crest |
| **Ribbon** | rectangle with a V-notched tail | Hub nav (PC/TV), book category tabs, Top 3 name ribbons |
| **Bookmark** | vertical, V-notch at the bottom | Hub nav (phone, hanging from the top edge) |
| **Tag** | pointed left end | Toast, PriceTag |
| **Slip** | torn right edge | reward receipt lines, Tooltip |
| **Seal** | circle with an uneven ink ring | IconButton, TouchActionButton, stamps (round) |

**Roblox build (all shapes):** each shape is two 9-slice `ImageLabel`s exported from Figma: the *face* (fill + ink edge, tintable via `ImageColor3` for state fills) and the *plate* (same silhouette, solid, ink-tinted) offset by `plate/*`. `SliceCenter` keeps chamfers, bites and arches at fixed pixel size. Content sits in a sibling `Frame` with `UIPadding`; it never lives inside a tilted image. Rotated `GuiObject`s don't clip descendants reliably, so tilt the art layer only.

## 2. Components

| Component | Shape · material | Variants / states | Notes |
|---|---|---|---|
| **UiRoot** | n/a | Layers: World HUD (0) · HUD (10) · Menu (20) · Modal (30) · Toast (40) · Dev (90) | One `ScreenGui` per layer, `ScreenInsets = CoreUISafeInsets` (verify in Studio), `UIScale` = viewport fit × UI size setting |
| **SafeArea** | n/a | Desktop 32 · Phone 16 + device inset · TV 96×54 | Below the Roblox top bar always |
| **ScreenDim** | deep-moon radial scrim 55–86% | Menu · Modal · Results | Never fully black |
| **PrimaryButton** | Ticket · candle | Default · Hover · Pressed · Focused · Disabled (+reason) · Loading (carved eyes) | One per view; glyph left of label on console |
| **SecondaryButton** | Ticket · raised paper | same | |
| **QuietButton** | text + candle underline | Default · Focused · Disabled | Skip, Reset all, Details |
| **DangerButton** | Ticket · raised paper + rose-ink edge | same | Leave, Leave queue, Reset |
| **IconButton** | Seal | Default · Focused · Pressed · Disabled · With dot | Close, back, menu, help; 52 desktop / 44 phone |
| **HubPlayButton** | Gate Ticket · candle | Default · Focused · Joining · Next game · Closed (disabled + reason) | See §3 |
| **Panel / CompactPanel** | Panel · paper | Default · With banner | 32 / 20 padding |
| **Modal** | Panel · paper over Modal dim | Info · Decision · Error | One at a time; ≤ 2 actions |
| **HUDPanel** | Plaque · night glass (86%) | Default · Emphasis (candle text) · Objective (pumpkin edge) | Never paper during Live |
| **MonsterCard** | Doorway · raised paper | Default (tilted) · Focused · Picked · Picked+Focused · Coming soon (carved eyes) · Resting (flagged off) · Locked (future) | Portrait = approved render; tilt −1.2/+0.9° by index |
| **MonsterHero** | open stage with candle pool | per monster | Live 3D skin in game; render in mockups |
| **AttackBadge** | Panel · raised paper + signal stripe | Equipped · Eligible · Locked (Mastery n) · Coming soon | No numbers, no power bars |
| **NavButton** | Ribbon (PC/TV), Bookmark (phone) | Default · Focused (slides out) · With dot · Locked hint | |
| **CurrentGameCard** | Panel slip · paper, pinned above the ticket | Intermission · Loadout · Live JIP open · Live JIP closed · Postmatch · Next round · Joining · Unavailable | Dot + word + line; [CG-STATES](previews/CG-STATES.jpg) |
| **Countdown** | Plaque · night | Default · Last 30 s (candle) · Starting now | Server-deadline text from `UX/Countdown` |
| **LoadingCard / TravelCard** | full-screen night + carved eyes | Loading · Still loading · Long · Travel (Ranked/Custom only) | No "finding a server" for public Casual |
| **Toast** | Tag | Low · Medium · High | [NOTIFICATION_SYSTEM_V1](NOTIFICATION_SYSTEM_V1.md) |
| **ErrorBanner / SuccessBanner** | flat raised paper + tone bar + icon | Error · Warning · Success · Info · Network | Human copy, optional action |
| **Tabs** | Ribbon tabs on a book's edge | Default · Selected (candle) · Focused · Dot | LB/RB on console |
| **ScoreRow / LeaderboardRow** | flat row on a paper sheet | Default · Own (candle band + plate) · 1st/2nd/3rd (stamped place) · Left (60%) | 56 desktop / 24 phone compact |
| **RewardRow** | slip | XP · Coins · Mastery · Challenge | For long lists |
| **RewardCard** | Panel tile · raised paper | Revealed · New (stamp) · Locked (shade + requirement) · Claimed | |
| **RewardBurst** | ink starburst behind | 1st place, Level up, M10 | Reduced Flash: static |
| **Top3Podium** | three Doorway houses | 1st tallest with candles | [PM-10](previews/PM-10.jpg) |
| **SettingRow** | flat row on paper | Default · Focused (candle mat) · Read-only | |
| **Slider** | ink tube + candle house-shaped thumb | 0–100 in 5% steps | Stick/arrows step; drag on touch |
| **Toggle** | lantern switch | Off (paper, unlit) · On (ink, lit candle) | Always with On/Off word |
| **Stepper** | − value + seals | UI size 80–140% | |
| **FocusRing** | candle mat following the shape + glow | one per screen | `SelectionImageObject` per selectable, or one follower frame |
| **ControllerHint** | night bar of glyph + label | per screen | Glyphs swap live |
| **TouchActionButton** | Seal · night glass or candle (primary) | Ready · Cooldown (ring + seconds) · Pressed · Carrying (pumpkin fill) · Disabled | [M-HUD](previews/M-HUD.jpg) |
| **ProgressBar / XPBar** | rounded ink tube | XP (blue) · Mastery (candle) · Ranked (silver) · Gain segment (striped) | Numbers beside, always |
| **LevelBar / LevelBadge** | ink hexagon with candle outline | Default · Level up stamp | |
| **MasteryCandle** | wax candle | Unlit · Lit · Current (brightest) · Milestone | [MASTERY_UI_V1](MASTERY_UI_V1.md) |
| **ChallengeCard** | Ticket with stub | Active · Complete (Claim) · Claimed (stamp) · Expired · Monster-specific · Mode-specific | [CHALLENGE_UI_V1](CHALLENGE_UI_V1.md) |
| **CurrencyChip / CoinIcon** | Plaque · night | Default · Earn (+stamp) · Spend (−, never red) · Insufficient | [CURRENCY_UI_V1](CURRENCY_UI_V1.md) |
| **ProfileBanner / TitleBadge** | banner strip / ink label | Equipped · Locked | |
| **Stamp** | rough-ink rectangle or circle, rotated | Ready · Picked · Equipped · Owned · Claimed · New · Locked · Coming soon · Maxed · Level n · 1st/2nd/3rd | |
| **Locked/Owned/Equipped/New/ComingSoon overlays** | stamp or veil on a card | see §4 | |
| **PriceTag / PurchaseButton / ProductCard / ShopShelf** | Tag · candle / Panel | Coins · Robux (TBD) · Free · Mastery · Group · Owned · Equipped · Locked · Insufficient · Pending · Success | Framework only: [SHOP_VISUAL_FRAMEWORK_V1](SHOP_VISUAL_FRAMEWORK_V1.md) |
| **GamePass / DeveloperProduct thumbnail** | template | TBD only | [MARKETPLACE_ART_TEMPLATES_V1](MARKETPLACE_ART_TEMPLATES_V1.md) |
| **RankBadge / RankProgress** | 10 marks in 4 silhouettes | Locked · Current · Promotion · Demotion | Concept: [RANKED_VISUAL_SYSTEM_V1](RANKED_VISUAL_SYSTEM_V1.md) |
| **QueueCard / CustomLobbyCard** | Ticket / Panel | Waiting · Found · Cancelled / Open · Full · Closed | Future |
| **Tooltip** | Slip · paper, Patrick Hand title | Default | Never hover-only information |
| **ConfirmationDialog** | Modal | Leave match · Reset settings · Leave Ranked queue · Purchase | Only these |
| **NetworkStateBanner / ProfileStateBanner** | Banner | Reconnecting · Saving · Save paused · Read-only · Failed | |

`SegmentedSelector` is not in V1: nothing in P0 needs one (tabs and steppers cover it).

## 3. HubPlayButton (Gate Ticket) states

| Current Game state | Ticket label | Stub | Slip line |
|---|---|---|---|
| Intermission | PLAY | Admit one | Starting soon · 6/16 |
| Loadout | PLAY | Admit one | Picking monsters · 11/16 |
| Live, JIP open | PLAY | Admit one | In progress · 2:10 left |
| Live, JIP closed | NEXT GAME | Admit one | Last minute · 0:48 left / Next game right after |
| Postmatch | NEXT GAME | Admit one | Results are up / Next game in 0:25 |
| Next round open | PLAY | Admit one | New game · be first in |
| Joining (pressed) | Joining… + carved eyes | Admit one | Heading to Crooked Suburb |
| Unavailable | PLAY (disabled) | Closed | Matches are resting. Back soon. |

PLAY never searches for or travels to a Casual server: the Hub hosts the game. These labels follow the state names in the brief; the runtime state names come from the Casual refactor and must be mapped, not assumed.

## 4. State matrix (every small state, one treatment)

| State | Treatment (always more than colour) |
|---|---|
| default · hover · pressed | lift −3 / plate L · press +3,+4 / plate 1 / squash 0.97 |
| keyboard focused · controller focused | candle mat + glow + 0° tilt (+ glyph on console) |
| touch pressed | pressed + darker fill; no focus mat on touch |
| selected · equipped | candle notch/band + "Picked" / "Equipped" stamp |
| owned | moss "Owned" stamp + check |
| locked · mastery locked · level locked | padlock + requirement text ("Mastery 7", "Level 10"); art visible, desaturated |
| eligible | candle edge + "Eligible" label |
| unavailable · disabled | paper-shade, line-through-free label, reason line, still focusable |
| loading · saving · retrying | carved-eyes loader + verb ("Joining…", "Saving…", "Trying again…") |
| saved · success · completed | moss stamp + check |
| empty | carved-eyes illustration + one line + what to do next |
| error · warning | rose/amber tone bar + octagon/triangle icon + human sentence |
| new | teal "New" stamp with twinkle; clears on focus |
| claimable · claimed | candle "Claim" button + soft pulse ≤ 1 Hz · moss "Claimed" stamp |
| expired | paper-shade, struck title, "Expired" |
| maxed | candle-bright "Maxed" stamp |
| insufficient currency | price tag stays, rose-ink "Need 420 more Coins" line |
| purchase pending · successful | carved eyes "Buying…" · "Yours!" stamp + equip prompt |
| queue waiting · found · cancelled | ticket with timer · "Match found" stamp · quiet "Left the queue" toast |
| match joining | Gate Ticket Joining state |
| JIP open · closed | slip line + ticket label (§3) |
| next game queued | "You're in the next game" slip line + candle dot |
| profile loading · ready · read-only | loader steps · "Save opened" stamp · info banner "Read-only save" |
| content unavailable · coming soon | "Resting" ribbon / carved-eyes veil + "Coming soon" |
