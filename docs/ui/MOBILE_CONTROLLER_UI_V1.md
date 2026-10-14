# Mobile and controller UI V1

**WIP, NOT APPROVED.** Platform rules for [Midnight Paper & Ink V1](MIDNIGHT_PAPER_AND_INK_V1.md). Builds on the overnight [INPUT_MATRIX](../ux/overnight-player-slice/INPUT_MATRIX.md) and the focus contracts in `src/shared/UX/FocusGraph.luau` and `SliceFocusMaps.luau` (unchanged). Previews: [M-HUB](previews/M-HUB.jpg), [M-HUD](previews/M-HUD.jpg), [M-LS](previews/M-LS.jpg), [M-PM30](previews/M-PM30.jpg), [M-ST](previews/M-ST.jpg), [CTRL-01](previews/CTRL-01.jpg).

## 1. Frames to check

| Class | Reference | Also check |
|---|---|---|
| Desktop 16:9 | 1920×1080 | 1366×768, 2560×1440 |
| Laptop 16:10 | 1440×900 | 1280×800 (rails lose one card) |
| Tablet landscape | 1180×820 | 1024×768 |
| Phone landscape (first-class) | 844×390 pt | 640×360, 932×430 |
| Console / TV | 1920×1080 at 10 ft | 5% title-safe |

## 2. Phone landscape

- **Nav moves to the top edge** as hanging bookmarks (56×64–72 pt). The left-bottom is Roblox's dynamic thumbstick and the right-bottom is Roblox's jump: neither may hold UI.
- **PLAY ticket sits right-middle** (300×92 pt) with the Current Game slip above it, clear of the jump button.
- **Keep HUD touch layout:** Grab/Throw 92 pt (candle; pumpkin fill while carrying) left of the jump button; Monster Attack 68 pt above the jump; **Dash 60 pt on the left**, above the thumbstick zone, so the two thumbs share the work. Cooldown is a candle ring plus whole seconds. This is a hypothesis: playtest it against a right-thumb arc and keep whichever has fewer mis-taps.
- Top-centre is status only: three compact plaques (you · timer · leader) and the objective line.
- Rails become 74×104 doorway cards; READY 64 pt tall bottom-right.
- Lists scroll with the primary action pinned (Settings DONE at the top-right of the sheet).
- Touch targets ≥ 44 pt, primary ≥ 56, hero ≥ 88, 8 pt between targets. No glyphs on phone.
- Nothing is hover-only; long-press is never the only way to see information.

## 3. Controller and TV

- **Focus visual:** the candle mat (shape-following, 9 px outset, glow) + lift + 0° tilt, plus the action's glyph on the focused control. Built with each selectable's `SelectionImageObject` or one follower frame tracking `GuiService.SelectedObject`; never Roblox's default box.
- **Initial focus** per screen = the primary action or the current pick (contracts in `SliceFocusMaps`): Hub → PLAY, first pick → current card, select → READY, results → Continue, settings → first row, errors → Try again.
- **Back:** B goes up exactly one level; at the Hub root it does nothing (base HUD). In gameplay B is Dash; any blocking menu suppresses gameplay input (already in `Kit.openModal`).
- **Shortcuts so the couch never digs through nav:** Hub Y = Locker, X = Rewards, ≡ = Menu; select Y = READY; rewards X = Claim all; LB/RB = monster or tab.
- **Glyph bar** at the bottom-centre of every menu (night strip, ≤ 4 entries).
- **TV safe area:** every interactive element inside 96×54; scrims bleed to the edge; no 1 px lines (2 u minimum; TV mode raises ink edges to 4).
- **Type:** TV column in [UI_TOKENS_V1](UI_TOKENS_V1.md) §3 is a variable mode, not a second layout.

## 4. Accessibility pass

| Requirement | How V1 meets it |
|---|---|
| UI scaling (80–140%) | Every frame is token-sized; check 80% and 140% for overlap per screen before approval |
| Reduced Motion | [UI_MOTION_V1](UI_MOTION_V1.md) §3 |
| Reduced Camera Shake | separate toggle; UI does nothing extra |
| Reduced Flash | no ink-darken frames, glows at 50%, no pulses |
| Controller focus | §3 |
| Keyboard | Esc = Back, Enter = primary, Tab/arrows move focus, keycap glyphs on primaries |
| Touch | §2 |
| Not colour alone | Locked = padlock + requirement; selected = stamp; ready = READY! stamp; owned = check stamp; error = octagon + words; success = check + words |
