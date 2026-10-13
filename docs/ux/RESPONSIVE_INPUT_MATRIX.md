# Responsive and input matrix

How every major screen works with mouse and keyboard, touch, and a controller on a TV, plus the shared rules behind it. Back to [UX_SPEC_INDEX](UX_SPEC_INDEX.md). Canonical requirements: [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) (LOCKED: PC, mobile and console are first-class; gameplay reads actions, never devices). Sizes and safe areas: [MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §3.2, §14. Figma pages 26–27 ([FIGMA_FILE_PLAN](FIGMA_FILE_PLAN.md)).

## 1. Platform classes and input switching (SPEC)

- Layout class (phone, tablet, desktop, console/TV) comes from the screen and ten-foot detection ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §14.1). **Input mode** comes from the **last input used** and can change any time.
- Switching input mode swaps glyphs and focus visuals instantly, never the layout mid-screen (layout changes only on screen size changes).
- Hybrid cases: a tablet with a keyboard keeps the tablet layout with keyboard glyphs; a PC with a gamepad shows focus rings and gamepad glyphs on the desktop layout; a phone with a controller uses the phone layout with focus navigation (every phone screen therefore has a focus order too).
- Nothing depends on hover, right-click, cursor precision, multi-touch gestures beyond drag/swipe, or keyboard-only shortcuts (LOCKED, [SCREEN_STATE_CONTRACTS](SCREEN_STATE_CONTRACTS.md)).

## 2. Global rules per input

### 2.1 Desktop (mouse + keyboard)

- Pointer first; hover adds polish only.
- Keyboard: Esc = back/close, Enter = primary, Tab/arrows move focus (shows the focus ring), Q/E switch tabs. Shortcuts are listed in Help → Controls.
- Scroll wheel scrolls rails and lists; Shift+wheel scrolls horizontal rails.
- Gameplay bindings from `Input/InputBindings` (WASD, Space, Left Shift, E, Q; TUNABLE).

### 2.2 Mobile and tablet (touch first)

- **Landscape only** (orientation assumption, SPEC).
- Touch targets ≥ 44 pt (LOCKED); primary actions ≥ 56 pt; ≥ 8 pt between targets.
- Thumb zones: primary actions bottom-right, movement bottom-left, status top-centre. Nothing frequently pressed at the top edge.
- Safe areas: device insets and Roblox's own buttons are never covered ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §14.2).
- **The HUD never covers gameplay**: the centre 60% × 60% of the screen holds no persistent UI during matches; transient notes sit at top-centre for ≤ 3 s.
- Gestures: tap, drag (camera, rails, preview rotate), swipe (rails, tabs). No long-press-only actions except "hold to skip" (which also has a button).
- Tablet uses the tablet type scale and the desktop layout grid where it fits; it is never a stretched phone layout.
- Mobile layouts are designed separately in Figma, never scaled-down desktop frames.

### 2.3 Console / TV (full controller)

- No cursor anywhere; every screen has a focus order, an initial focus and a back target.
- **A** confirm · **B** back one level (always) · **X** secondary/context · **Y** tertiary (in the Hub: PLAY shortcut) · **LB/RB** tabs or rail jumps · **LT/RT** page long lists · **left stick/D-pad** focus · **right stick** rotate previews, scroll long text.
- Menu/Start stays Roblox's menu. The Hub menu toggle on View/Select is a RECOMMENDATION to verify on device ([HUB_UX](HUB_UX.md) §3.2).
- TV readability: text at TV sizes, 5% title-safe margins, 2 u minimum line weights.
- Haptics are supplementary only (§6).

### 2.4 Gameplay bindings (working defaults, TUNABLE, [CROSS_PLATFORM_REQUIREMENTS](../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §2)

| Action | Keyboard/mouse | Gamepad | Touch |
|---|---|---|---|
| Move | WASD | Left stick | Thumbstick (bottom-left, dynamic origin) |
| Jump | Space | A | Jump (largest button, bottom-right) |
| Dash | Left Shift | B | Dash (left of Jump) |
| Grab / Throw (hold to charge) | E | X | Grab (above-left of Jump); a charge ring fills around it while held |
| Monster Attack | Q | Y | Attack (above Jump); cooldown ring and attack icon |
| Camera | Mouse | Right stick | Drag on free screen area |

Touch button layout is Figma-owned (page 21); `MobileButtonSize` scales the cluster (Small / Default / Large). In the Hub, A/Space is still Jump; the Grab binding is "interact" with proximity prompts; Y is the PLAY shortcut.

## 3. Screen matrix

Columns: how to **open**, **navigate**, the **primary** action, **back**, and **notes** per input. "Focus start" is the initial focus for controller and keyboard.

| Screen | Desktop | Mobile | Console | Focus start |
|---|---|---|---|---|
| **Hub free roam** (`HUB-01`) | WASD/mouse; click HUD; E at prompts | Stick + drag; tap HUD; tap prompts | Sticks; Y = PLAY; View = Hub menu; X at prompts | n/a |
| **Hub menu** | Left rail always visible; click | Menu button → PocketBook tiles | View → TabBar; LB/RB sections; B closes | Play section |
| **PLAY / Current Game** (`CG-*`) | Click PLAY or walk into the Gate | Tap PLAY (thumb zone) | Y anywhere in the Hub, or A on PLAY in the menu | PLAY |
| **More ways to play** | Click chip → panel | Tap chip → sheet | From the menu's Play section | Current Game |
| **Monster + Attack Select** (`LS-*`) | Click cards; arrows move; Enter Ready | Swipe rail; tap card; tap attack; READY bottom-right | D-pad rail; down to attacks; up to skins; Y grid; A select; X = READY | Current pick |
| **Quick loadout** (`JIP-01`) | Click Jump in / Change | Two buttons in the thumb zone | A Jump in / X Change | Jump in |
| **Locker** (`LK-*`) | Category list left; grid; drag to rotate | Tabs top; grid; Preview full-screen | LB/RB categories; A equip; X preview; right stick rotate | First owned item in the current category |
| **Mastery** (`MA-*`) | Click monster → shrine | Grid → shrine; reward details as bottom sheet | Grid focus; A open; candles by D-pad | Most-played monster |
| **Daily** (`DR-*`) | Click Claim | Tap Claim | A on Claim | Claim (if claimable) else Close |
| **Playtime** (`PT-*`) | Click Claim; hover `?` or click it | Tap; `?` opens a note | A; X opens the note | Claim if ready |
| **Challenges** (`CH-*`) | Tabs; Claim per card; Claim all | Same | LB/RB tabs; A claim; Y claim all | First claimable card, else first card |
| **Battle Pass** (`BP-*`) | Wheel/drag horizontal; click tiles | Swipe; tap tiles | LB/RB ±5 tiers; LT/RT page; A claim; Y claim all | Current tier |
| **Perks** (`PRM-*`, `GRP-*`) | Click | Tap | A | The actionable card |
| **Ranked panel** (`RK-*`) | Click Find match / Cancel | Tap | A find; B (in panel) cancel | Find match / Cancel |
| **Match found** (`RK-06`) | No input | No input | No input | n/a |
| **Customs: join code** (`CU-02`) | Type/paste; Enter | On-screen keyboard; big boxes | System keyboard on focus; D-pad between boxes | First empty box |
| **Customs: create** (`CU-03`) | Click steppers/toggles | Tap steppers/toggles | D-pad; left/right changes a value | Mode card |
| **Party** (`PA-*`) | Party panel bottom-left | Inside Menu | Menu → Party tab | Invite |
| **Party invite toast** (`PA-03`) | Click Join / No thanks | Tap | A / B when no menu is open; else via Party tab | (does not steal focus) |
| **Profile / stats** (`PF-*`) | Tabs; scroll | Tabs; vertical scroll; tables become cards | LB/RB tabs; right stick scrolls | Overview |
| **Leaderboards** (`LB-01`) | Dropdown chips; scroll | Chips; scroll | LB/RB ecosystem; X filters; LT/RT page | Own row |
| **Settings** (`ST-*`) | Click; drag sliders | Tap; drag sliders; steppers | D-pad; left/right adjusts (5% steps) | First option of the tab |
| **Help** (`HLP-*`) | Click | Tap | A | Controls card for the active input |
| **FTUE prompts** (`FTUE-*`) | Keyboard glyphs | The on-screen button glows | Gamepad glyphs | n/a |
| **Graduation** (`GRAD-*`) | Any key skips after 2 s | Tap skips | Any button skips | n/a |
| **Top 3 / scoreboard / rewards** (`PM-*`) | Click/Enter advances; hold to skip | Tap anywhere advances; hold to skip | A advances; hold A skips; LB/RB scoreboard↔rewards | Own row (scoreboard) |
| **Post-match decision** (`PM-40`) | Click buttons | Buttons in thumb zone | A primary, B secondary | Primary |
| **Modal card** | Enter / Esc | Buttons; tap scrim closes (if allowed) | A / B | Primary (destructive: secondary) |

## 4. Back behaviour (SPEC)

| Context | Back does |
|---|---|
| Sub-screen (e.g. a monster's shrine) | Up one level (Mastery index) |
| Top of a menu section | Close the menu, return to the Hub view |
| Modal | Secondary action (or close) |
| Ranked searching panel | Cancels the queue directly, no confirm (cheap and reversible). Outside the panel B never cancels the queue |
| Monster + Attack Select during a match timer | Nothing (there is no "back" from a match loadout); B un-readies if ready |
| Results | Advances nothing; B is the secondary decision only at `PM-40` |
| FTUE | B never skips lessons; it skips only the camera reveal and graduation sequences |

## 5. Text and target sizes (summary)

| | Phone | Tablet | Desktop | TV |
|---|---|---|---|---|
| Minimum text | 13 pt | 14 | 12 px (after UI scale) | 22 u |
| Body | 15 pt | 16 | 18 | 26 |
| Minimum target | 44 pt | 44 pt | 36 px (pointer) | focus-based, 56 u tall rows |
| Primary action | ≥ 56 pt | ≥ 56 pt | 64 px | 72 u |

UI Scale (80–140%) applies on top; every frame is checked at 80% and 140% ([MIDNIGHT_PAPER_AND_INK](MIDNIGHT_PAPER_AND_INK.md) §15).

## 6. Haptics (SPEC)

Supplementary only (LOCKED). Light tick on claim success and level up; medium on being heavy-hit and on the Lit Fuse burst; none on UI navigation. Off when the Haptics setting is off. Never the only signal for anything.

## 7. Device verification set (RECOMMENDATION)

Studio emulation is not sufficient evidence for phone UX ([PROJECT_STATE.md](../../PROJECT_STATE.md) "Real phones"). Before Early Access, check each implemented screen on: a lower-end Android phone (≈ 640×360 pt), a modern iPhone (≈ 844×390 pt), an iPad (≈ 1180×820 pt), a 1366×768 laptop, a 1440p desktop, and a console on a TV at couch distance with a controller only.
