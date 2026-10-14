# Icon direction V1

**WIP, NOT APPROVED.** The SPOOKSIDE icon family: 56 icons drawn for V1 in [`tools/ui-prototypes/src/icons.svg`](../../tools/ui-prototypes/src/icons.svg). Preview: [ICONS](previews/ICONS.jpg).

## Style

- 24 u grid; 2.2 u ink stroke (2.4–2.8 for small actions like back/close/ready); round caps and joins.
- **Never perfectly straight:** coordinates are nudged so lines lean a hair, like a confident hand with a brush pen.
- Simple silhouettes; one idea per icon; filled shapes only where mass reads better (play, coin, pumpkin, new, completed, soon).
- Carved, not cute: no faces on utility icons. Faces belong to monsters.
- `currentColor` for tinting; the "carved" inner cut on filled icons (pumpkin ribs, completed check) uses `--icon-cut` so it matches the surface.
- Economy art (Coin, XP lantern) is full colour and **not** tintable.
- Sizes: 24 (phone/desktop UI), 32 (TV), 48+ (tiles). Draw TV and tile sizes as optical variants in Figma, don't just scale.
- Emoji are never final art.

## Set (V1)

| Group | Icons |
|---|---|
| Navigation | play, curl, locker, rewards, challenges, mastery, profile, settings, ranked, custom, shop, party, menu |
| Actions / states | back, close, ready, lock, unlock, owned, equipped, soon (carved eyes), retry, new, claim, completed, warning, success, error, info, help |
| Progress / economy | level, xp (+ full-colour `xpart`), coin (+ `coinart`), score, timer, pumpkin |
| Gameplay | grab, throw, dash, attack, jump |
| Attacks | pounce (Werewolf), hexgust (Witch), phaseglide (Ghost), rattle (Skeleton) |
| Settings / input | audio, music, sfx, ambience, motion, flash, shake, scale, controller, keyboard, touch |

## Known weak spots (fix in the Figma pass)

- `sfx` (bell) and `ambience` (wind) could be confused with notifications and Hex Gust; consider a speaker-with-spark for SFX and a cricket/leaf for ambience.
- `attack` (generic claw) and `pounce` overlap for Werewolf players; the HUD should always use the monster's own attack icon.
- `level` (flag) is weak as a metaphor; the hex badge with the number carries Level, so the flag may be dropped.
- `rattle` reads as crossbones (pirate). Try a falling-apart ribcage.
