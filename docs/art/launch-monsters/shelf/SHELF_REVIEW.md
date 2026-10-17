# Family shelf review (10 monsters, rest pose, native scale)

Renders: `shelf_night.png`, `shelf_studio.png` (3600 px), `silhouettes_64px.png` / `_x4.png` (front, 64 px for the tallest), numbers in `proportions.txt`. Script: `tools/blender/launch_monsters/family_shelf.py` (read-only). All 25 new-monster images load (non-zero size). Head % is only measurable where vertex groups exist (Werewolf 26, Ghost 16, Skeleton 32, Vampire 39); read the rest by eye. Honest read from eyeballing the renders, not a playtest.

## Silhouette diversity
- Strong: Witch (cone hat), Ghost (tail curl), Vampire (bat ears + cape), Scarecrow (thin, hat, crow), Slime (low blob + arm).
- Weak cluster at 64 px: Werewolf, Mummy, Patchwork and Gargoyle are all wide, rounded, squat bruisers. Mummy and Patchwork read almost as one body (big shoulders, dangling arms, stubby legs). Gargoyle and Slime merge into dark lumps; Gargoyle wings vanish in front view.
- Skeleton and Ghost are close in size and mass (small round head, narrow torso) but separable by the tail.

## Scale consistency
- Heights sit in 5.4 to 7.0 units (Werewolf 5.4 smallest; Witch, Scarecrow, Slime, Vampire about 6.9 to 7.0). Fine for a lineup. Slime is as tall as the Witch, which is too tall for a blob; Gargoyle (6.4) is wide not tall.
- Widths vary 3.7 (Ghost) to 7.7 (Slime). Triangle counts 5.3k to 8.0k, consistent.

## Material family
- Shipped five and new five share the soft painted, rim-lit toy look. The new five are slightly more detailed and noisier in texture (stitching, patches), which is a good direction.
- Palette: heavy purple/teal use (Vampire, Scarecrow, Slime, Witch). Mummy and Skeleton are both beige and sit very close in value.

## Proportions and personality
- Head ratios vary from tiny (Ghost 16%) to oversized (Vampire 39%, Patchwork pumpkin and Mummy look 30%+). Good variety, but Mummy, Patchwork, Vampire, Scarecrow all lean on big expressive eyes plus a smirk; the cast risks one repeated cute-grumpy face.
- Personality is clearest on Witch, Vampire, Scarecrow, Slime. Mummy, Patchwork, Gargoyle read generic brutes.

## Accidental duplicates
- Mummy and Patchwork (pose, mass, arm hang). Skeleton and Mummy (beige, similar chunky hands/feet language).

## Biggest quality gaps (weakest first)
1. Patchwork: dark brown/black lower body is muddy, the armour blocks lose form at distance; closest to Mummy in shape.
2. Gargoyle: silhouette is a flat lump from the front, wings disappear, flat grey value.
3. Mummy: beige monolith, headcloth shape is the only hook; the draped ends are thin and hard to read small.
4. Scarecrow: texture seam artefacts (pinkish patches near the legs and torso in studio render); very thin legs vs. everything else.
5. Slime: widest figure (7.7), blends with Gargoyle at small size; interior is fine but silhouette has little character beyond the arm.
