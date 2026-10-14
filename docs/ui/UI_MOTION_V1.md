# Motion V1: Ink Snap

**WIP, NOT APPROVED.** UI motion for [Midnight Paper & Ink V1](MIDNIGHT_PAPER_AND_INK_V1.md). Gameplay impact (Ink Snap on hits) is the art bible's; this page is its UI half. Durations are `TweenService` values; Reduced Motion and Reduced Flash rules are mandatory.

## 1. Feel

Snappy, physical, slightly elastic, storybook. Things are **paper being placed** and **ink being stamped**: they arrive fast with a small overshoot, settle, and leave faster than they came. Never floaty, never constant bouncing, never casino flashing.

## 2. Tokens and events

| Event | Motion | Duration · easing |
|---|---|---|
| Button hover | lift −3 u, plate grows S→L | 90 ms · Quad Out |
| Button press | translate (+3,+4), plate → 1 u, scale 0.97, fill → pressed | 70 ms in · Quad In; 140 ms out · Back Out (overshoot 1.2) |
| Focus change | candle mat fades in + card straightens to 0° + lift | 110 ms · Quad Out |
| Panel enter | slides 24 u from its edge + fades, plate lands last (30 ms later) | 200 ms · Quint Out |
| Panel exit | reverse, no overshoot | 140 ms · Quad In |
| Modal open | scale 0.96 → 1.0 + fade, scrim 0 → 70% | 180 ms · Back Out (small) |
| Modal close | fade + scale 0.98 | 120 ms · Quad In |
| Monster selection | card straightens, lifts, hero swaps with a 2-frame ink wipe | 160 ms |
| Ready lock | READY! stamp: scale 1.25 → 1.0, one ink-darken frame, settle rotate −5° | 180 ms + 60 ms settle · Back Out |
| Score gain | number counts up, then a tiny squash 1.06 → 1.0 on the plaque | count 300–600 ms · Quint Out |
| Leader change | leader plaque flips (scaleY 1 → 0 → 1) with the new name | 220 ms |
| Reward reveal | tile drops 12 u + fades in, amount counts, stamp lands | 240 ms + count + 180 ms |
| Level up | XP bar fills, LEVEL n stamp, bar resets from the remainder | ≤ 1.2 s total |
| Mastery candle light | wick sparks, flame grows 0 → 1 with one flicker | 400 ms |
| Error | component shakes ±4 u twice + rose tone bar slides in | 180 ms |
| Success | moss stamp lands | 180 ms |
| Toast | slides in from its edge + fades; out = fade | 160 ms in · 120 ms out |
| Top 3 reveal | 3rd, 2nd doorways rise 40 u; 1st rises, candles light one by one | ≈ 4 s total, skippable |
| Scoreboard reveal | sheet slides up, rows deal in 25 ms apart (max 400 ms) | 400 ms |
| Match start | 3 · 2 · 1 stamps on the server deadline, GO! | per second |
| Match end | TIME! stamp, input stops, 1.5 s hold | 180 ms stamp |

Rules: one focal animation per view; every animation interruptible (a skip jumps to the end state); countdowns follow the server deadline and snap forward, never replay; nothing in UI pulses faster than 1 Hz (claimable glow, current candle) and nothing anywhere exceeds 3 Hz.

## 3. Reduced Motion

- Slides and drops → 120 ms fades in place.
- Overshoots → none; scale changes capped at 1.02.
- Card tilts stay static (no tilt animation); focus straightening is instant.
- Count-ups → final value with one stamp.
- Top 3 → all three doorways shown at once, candles already lit.
- Hero swap ink wipe → cross-fade.

## 4. Reduced Flash

- No ink-darken frame on stamps.
- Glows at 50% strength; no pulsing (claimable and current candle are static glows).
- Starbursts and the winner's candle pool are static.
- Error shake still allowed (it is motion, not flash) unless Reduced Motion is also on.
