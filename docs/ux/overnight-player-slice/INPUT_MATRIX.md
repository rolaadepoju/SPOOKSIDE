# Mobile and controller matrix (player slice)

Part of the [overnight player-slice spec](README.md). Global rules come from [RESPONSIVE_INPUT_MATRIX](../RESPONSIVE_INPUT_MATRIX.md) and [MIDNIGHT_PAPER_AND_INK](../MIDNIGHT_PAPER_AND_INK.md) §9 and §14; this page applies them to the slice's screens and adds what the runtime forces. Focus contracts are code: `src/shared/UX/SliceFocusMaps.luau`, validated by `FocusGraph` in `tests/PlayerSliceScreens.spec.luau` (every contract has a deterministic initial focus, links to real nodes, every node reachable, no trap, a declared Back).

## 1. Rules that apply to every slice screen

| Rule | Detail |
|---|---|
| **Deterministic initial focus** | Each interactive screen declares it (column below). Focus is set when the screen appears, before any input is read. |
| **Visible focus** | Candle-yellow ring following the cut corner + lift + 0° tilt, via each selectable's `SelectionImageObject` (never Roblox's default selection box). Shown whenever the last input was a gamepad or keyboard; on touch, focus is invisible but still tracked (a phone with a controller works). |
| **Back is declared** | Every contract states what Back does (close, move focus, run an action, or nothing with a reason on a server-timed screen). Back never starts travel by itself. |
| **No focus traps** | Every node can get back to the initial focus; validated in the specs. Closing a panel returns focus to the element that opened it. |
| **Held inputs don't leak** | A button already held when a screen appears is ignored until released (no accidental PICK, READY, skip or Play again from mashing through loading). |
| **Modal screens own the controller** | While `FTUE-02`, `LS-*`, `JIP-01`, `PM-*`, `ST-01` or `GRAD-01` is up, gameplay actions must not fire. Today they would: gameplay input is not gated by phase and **B is Dash** (OPS-16). Verify in Studio how the `GameplayInput` context can be suspended client-side under Server Authority; if it cannot, the runtime must gate actions outside `Live`. |
| **Glyphs follow the last input** | Keyboard keycaps, Xbox or PlayStation glyphs, or none on touch; they swap instantly, the layout never does. |
| **Landscape phone is first-class** | Designed at 844 × 390 pt and checked at 640 × 360 and 932 × 430. Safe area and Roblox's top-bar buttons are never covered. Primary actions bottom-right ≥ 56 pt; every target ≥ 44 pt with ≥ 8 pt gaps; movement bottom-left; status top-centre; nothing pressed often at the top edge. |
| **No hover-only information** | Every tooltip has a tap/focus equivalent (`?` notes open on tap or A). |
| **No tiny text** | Phone ≥ 13 pt, TV ≥ 22 px, desktop ≥ 12 px at UI Scale 0.8. |
| **Console menu** | Start stays Roblox's menu. View/Back opens our menu (verify on a device; disable automatic GUI selection so our focus system owns navigation). |

## 2. Gameplay bindings (runtime, `Input/InputBindings`)

| Action | Keyboard | Gamepad | Touch slot | Bound today? |
|---|---|---|---|---|
| Move | WASD | Left stick | Thumbstick | Built-in |
| Jump | Space | A | Jump | Built-in |
| Dash | Left Shift | **B** | Dash | Keyboard/pad yes; touch **no** |
| Grab / Throw (hold to charge) | E | X | Grab | Keyboard/pad yes; touch **no** |
| Monster Attack | Q | Y | Attack | Keyboard/pad yes; touch **no** |

Touch buttons exist as slots in data but are not bound until the production HUD exists (`InputContexts` comment). The Keep HUD (`HUD-K`) owns binding them. In the Hub there is no `GameplayInput` context at all, so **Y = PLAY** there cannot collide with the attack. In First Haunt the context exists, so Y stays the attack and PLAY is one press away through the View menu.

## 3. Screen matrix

| Screen | Initial focus | Focus order / links | Back | Desktop | Landscape phone | Console | Gameplay input while shown |
|---|---|---|---|---|---|---|---|
| `LD-01` / `LD-02` / `LD-04` / `LD-GRAD` | none | none | ignored | ignored | ignored | ignored | n/a (no character, or travelling) |
| `FTUE-02` first pick | `cards` (Werewolf for a new player) | cards ↔ PICK (down/up); cards left/right wrap | none: required, and nothing picks for the player (no auto-pick; runtime decision 2026-10-14) | Click card, click PICK; arrows + Enter | Fan of 4 cards fully visible; tap = focus; PICK ≥ 56 pt bottom-right | D-pad/stick through cards; A on a card focuses PICK; A on PICK commits | Must be suspended |
| `FTUE-L` lessons | none (L4 adds `help`) | `help` only | L4 Help card: close → lesson | Prompt glyphs = keyboard | Prompt beside its on-screen button; the button gets the carved ring; buttons appear progressively | Prompt glyphs = pad | Live (it is the lesson) |
| `BEG-01` Beginner menu | `play` | play → monster → road → settings → help | close → HUD | Click; Esc closes | PLAY ≥ 72 pt in the right thumb zone; menu tiles ≥ 72 pt | View opens with PLAY focused (Y stays the monster attack here) | Live in free roam; suspended while the menu is open |
| `HUB-01` Hub menu | `play` | play → settings → help (→ party) | close → HUD | Click; Esc closes | PLAY ≥ 72 pt above-left of Jump; Menu top-right | View opens; Y = PLAY from free roam | No context in the Hub |
| `CG-10` joining | PLAY keeps focus | none | ignored while in flight | n/a | Label fits inside PLAY | n/a | n/a |
| `HUB-11P` Play Again arrival (**not in the runtime**: the Hub runs `casual.join` at once on arrival, server-side) | `cancel` | single | action: cancel | Esc cancels | Cancel ≥ 56 pt bottom-right | B cancels | n/a |
| `LS-01` select | `rail` on the current pick | rail ↔ attack (up/down); rail ↔ READY (down/up); rail left/right through 8 cards (wraps) | none (server timer) | Click; arrows; Enter = READY | Hero left, attacks right column, rail bottom (swipe), READY ≥ 56 pt bottom-right | D-pad rail; up to attacks; X = READY anywhere | **Must be suspended** (B dashes otherwise) |
| `LS-03` ready (**not in the runtime**: READY cannot be undone; the server's ready only shortens the timer) | `change` | single | action: unready | Esc = Change | Change where READY was | B = Change | Must be suspended |
| `JIP-01` quick loadout | `jumpIn` | jumpIn ↔ change | action: jump in with the current pick (runtime) | Enter / click | Both ≥ 56 pt in the right thumb zone | A Jump in, X Change | Must be suspended until confirm |
| `MT-01` transition | none | none | ignored | n/a | Touch cluster hidden until GO! | n/a | Should be ignored until `Live` (OPS-16) |
| `HUD-K` Keep HUD | none | none | opens the pause-free menu (Esc / View) | WASD, Space, Shift, E, Q | Touch cluster bottom-right, stick bottom-left, strip top-centre; `MobileButtonSize` scales the cluster | Bindings above | Live |
| `PM-01` / `PM-05` / `PM-10` | none | none | ignored | Click/Enter advances (PM-05, PM-10); hold 0.5 s skips all | Tap anywhere outside buttons advances | A advances; hold A skips | Must be suspended |
| `PM-20` scoreboard | `ownRow` | ownRow ↔ continue | none (server-paced) | Enter = Continue | 16 rows fit without horizontal scroll; Continue bottom-right | A Continue | Must be suspended |
| `PM-30` rewards | `continue` | single | none (server-paced) | Enter advances a beat | Lines centre-left, Continue bottom-right | A advances; hold A skips | Must be suspended |
| `PM-40` decision | `primary` (Play again) | primary ↔ secondary | focus → secondary | Click; Enter = primary | Both ≥ 56 pt bottom-right, primary rightmost | A primary, B moves to secondary | Must be suspended |
| `PM-40-member` (future, OPS-40) | `leaveParty` | single | none (leader decides; auto-return) | Click | Bottom-right | A | Must be suspended |
| `BEG-04` | none: no choice, the next round starts on the same server by itself (`Match/MatchCycle`) | none | ignored | n/a | n/a | n/a | Must be suspended |
| `GRAD-00` / `LD-GRAD` | none | none | ignored (the server retries the trip itself) | ignored | ignored | ignored | Must be suspended |
| `GRAD-01` sequence | none | none | any button skips after 1 s | any key | tap | any button | Must be suspended |
| `ST-01` settings | first option of the tab (Sound → `master`) | vertical list; LB/RB tabs; Reset last | close → opener | Click, drag, arrows; Q/E tabs | Rows ≥ 48 pt; sliders with − / + ends ≥ 44 pt | D-pad; left/right adjusts in 10% steps | Suspended (overlay; the match keeps running) |

## 4. Phone layouts at a glance (844 × 390 pt, landscape)

```
HUB-01                                         LS-01
┌──────────────────────────────────────────┐  ┌──────────────────────────────────────────┐
│[Roblox] [chip Lv 7]           [Coins][≡] │  │ Choose your monster          Starts in 0:12│
│                                          │  │  HERO 3D (left 55%)      │ [Pounce ✓]      │
│                                          │  │  Werewolf · Hunchback…   │ [More coming]   │
│                    (world)               │  │                          │                 │
│                                Starting  │  │ [W][Wi][G][S][?][?] ‹swipe›    [ READY ]   │
│ (stick zone)              soon · 6/16    │  └──────────────────────────────────────────┘
│                          [  PLAY  ][Jmp] │
└──────────────────────────────────────────┘
HUD-K                                          PM-40
┌──────────────────────────────────────────┐  ┌──────────────────────────────────────────┐
│[Roblox]   [Lead 31][You 12]/45  2:10     │  │ Rewards summary (left)                   │
│                                          │  │                                          │
│            centre 60% × 60% clear        │  │                  Back to the Hub in 0:24 │
│                                    [Atk] │  │               [Back to Hub] [Play again] │
│ (stick)                     [Grb] [Dsh][Jmp]│ └──────────────────────────────────────────┘
└──────────────────────────────────────────┘
```

These sketches fix regions only; Figma owns every visual.
