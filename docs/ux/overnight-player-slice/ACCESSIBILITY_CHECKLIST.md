# Accessibility checklist (player slice)

Part of the [overnight player-slice spec](README.md). Use it as the review gate for every slice screen before it is called done, alongside the definition of done in [UX IMPLEMENTATION_HANDOFF](../IMPLEMENTATION_HANDOFF.md) §5. Sources: [CROSS_PLATFORM_REQUIREMENTS](../../architecture/CROSS_PLATFORM_REQUIREMENTS.md) §4 and §7 (LOCKED), [MIDNIGHT_PAPER_AND_INK](../MIDNIGHT_PAPER_AND_INK.md) §2.2, §12.4, §15, art bible §6 (no white flashes, nothing above 3 Hz). Audience: mostly 9–15, mobile first.

**Precondition (not met today):** settings must actually reach the client. `PresentationSettings.set` has no caller, so every player runs on defaults and none of the settings below take effect yet (OPS-08). Until the client settings loader exists, any "honours Reduced X" check below **fails by definition**, whatever the screen does.

## 1. Per-setting behaviour

| Setting (player label → key) | Must change | Where it matters most in the slice |
|---|---|---|
| **Reduced motion** → `ReducedCameraMotion` (also drives UI motion in the slice) | Camera glides → cuts or held stills; FOV punch off; slides → 150 ms fades; card flips → cross-fades; tilt animations stop (static tilt stays); count-ups → final value with one stamp; scale effects capped at 1.02; ink wipes → fades | `MT-01` intro, `GRAD-01` crossing, `PM-10` podium orbit, `PM-30` count-ups, `LS-01` card turns |
| **Camera shake** → `CameraShake` 0–100% | Scales every camera impulse; 0% = none (Reduced motion forces 0). Today 0% also turns cinematic glides into cuts (OPS-38); shake should only scale shake | Ink Snap impacts, Lit Fuse burst, heavy hits |
| **Reduced flash** → `ReducedFlash` | No ink-darken frame on stamps; glows at 50%; no pulsing (static glow); Ink Snap grade and light pulse off (I in `Effects`) | `PM-01` stamp, level-up stamps, claim glows, Lit Fuse burst, `JIP` shimmer |
| **Subtitles** → `Subtitles` | A caption line for every meaningful sound: bell, countdown ticks, last-30-s sting, Lit Fuse heat and burst, crowd/lanterns in graduation | `HUD-K`, `MT-01`, `GRAD-01`, `PM-*` |
| **UI size** → `UIScale` 0.8–1.4 | Multiplies every ScreenGui on top of automatic scaling; panels clamp so Close, tabs and primary buttons stay on screen | Every screen; check at 0.8 and 1.4 |
| **Button size** → `MobileButtonSize` | Scales the touch cluster (Small / Default / Large) without overlapping the stick zone or each other | `HUD-K`, Yard lessons |
| **Volumes** → Master / Music / SFX / Ambience | Each bus scales independently; Master multiplies all; 0 = silent | Everywhere (Ambience key is missing, C-22) |
| **Controller navigation** (always on) | Focus visible, deterministic initial focus, Back declared, no traps (`SliceFocusMaps` specs) | Every interactive screen |

## 2. Per-screen checklist

Tick every box for every screen in D (desktop), P (phone landscape) and C (console/TV) before calling it done.

- [ ] **Contrast**: text ≥ 4.5:1, large text and meaningful graphics ≥ 3:1, in every state (MIDNIGHT §2.2 table; re-run it if a token changes).
- [ ] **Not colour alone**: every state also changes shape, icon or text (own row "You", carrier icon, check stamps, lock seals, disabled reasons).
- [ ] **Objective orange** is used only for the pumpkin, the carrier marker and score-while-carrying during play; signal colours (Pounce red, Hex Gust magenta, Rattle yellow, Phase cyan) never used for HUD chrome.
- [ ] **No numeric heat**: Lit Fuse heat appears only on the pumpkin itself.
- [ ] **Text sizes** at UI Scale 0.8: phone ≥ 13 pt, TV ≥ 22 px, desktop ≥ 12 px; display stamps ≤ 4 words.
- [ ] **Localization room**: +35% length fits by wrapping to two lines, never by shrinking type.
- [ ] **Targets**: touch ≥ 44 pt (primary ≥ 56 pt), ≥ 8 pt apart; nothing frequently pressed at the top edge; nothing under the thumbs that the player must read.
- [ ] **Safe areas**: inside the device safe area and clear of Roblox's top-bar buttons; TV title-safe 5%.
- [ ] **Focus**: initial focus set on appear; ring visible on every surface; Back does what the contract says; focus returns to the opener on close.
- [ ] **No hover-only info**; no right-click; no multi-touch gestures beyond drag/swipe; hold-to-skip also has a tap/press path.
- [ ] **Motion**: one focal animation at a time; UI pulses ≤ 1 Hz; nothing anywhere > 3 Hz; Reduced motion variant defined.
- [ ] **Flash**: no white full-screen flash ever; Reduced flash variant defined.
- [ ] **Sound twins**: every meaningful sound has a visual equivalent and a caption with Subtitles on.
- [ ] **Haptics** (when added): supplementary only, never the only signal; off with the setting.
- [ ] **Time pressure is visible and fair**: every timer is text from a server deadline; a screen that times out says what will happen ("We picked for you", "Back to the Hub in 0:24").
- [ ] **No reading required to progress**: results advance on their own; lessons complete on action; nothing waits on a paragraph.
- [ ] **Errors**: plain words, nothing lost said explicitly, no blame, no all-caps alarms ([SCREENS_4](SCREENS_4_SETTINGS_AND_ERRORS.md)).
- [ ] **Inputs don't leak**: held buttons ignored across screen changes; gameplay actions suspended under modal screens (OPS-16).

## 3. Screen-specific risks to check first

| Screen | Risk | Check |
|---|---|---|
| `PM-20` scoreboard | 16 rows on a 640 × 360 phone | Compact rows (18 pt, 13 pt text) fit with the header and the safe area; names truncate at 14 characters with an ellipsis |
| `HUD-K` | Score strip vs Roblox top-bar buttons on small phones | Strip sits below the top-bar inset; never overlaps the chat or menu buttons |
| `LS-01` | Hero preview hides the timer at UI Scale 1.4 | Timer stays top-right inside the safe area at 1.4 |
| `GRAD-01` | Fast camera crossing for motion-sensitive players | Reduced motion: held still + cut; total ≤ 8 s; skippable after 1 s |
| `MT-01` | Title-card fades and lantern tweens ignore settings today (OPS-26) | Honour Reduced motion and Reduced flash once settings load |
| `FTUE-L` | Prompt notes under the thumbs on phones | Notes sit beside the button, never under it; L1 arrow points at the button |
| `ST-01` | Settings panel grows past the screen at UI Scale 1.4 | The panel's own scale clamps; Close always reachable |
| Lit Fuse | Rapid heat pulse | Pulse ≤ 3 Hz at maximum heat (greybox fix); Reduced flash: steady glow steps |

## 4. Not in the slice (recorded so nobody assumes them)

Colour-blind modes (no setting exists; the slice relies on shape + text instead of colour), voice chat / VO (no Voice bus), text-to-speech, remapping (sanitize exists, no save path), language selection, aim assist tuning, hold/toggle options. Each needs a decision before it appears in Settings.
