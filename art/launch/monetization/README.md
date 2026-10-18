# Launch monetization presentation art (Lane D)

**Status: CANDIDATES, not approved.** Nothing here is uploaded, published or wired into the game. No prices are drawn anywhere: Robux prices are tunable (`src/shared/Economy/CoinPacks.luau`) and belong to the live UI, never to baked art. Style: Crooked & Candlelit ([art bible](../../../docs/art/art-bible.md) §1, §4, §5, §8, §10), UI pieces in Midnight Paper & Ink ([V1](../../../docs/ui/MIDNIGHT_PAPER_AND_INK_V1.md), [tokens](../../../docs/ui/UI_TOKENS_V1.md), [shop framework](../../../docs/ui/SHOP_VISUAL_FRAMEWORK_V1.md)).

## Files

| Path | What |
|---|---|
| `coin_packs/<pack>_render.png` | POCKET, POUCH, STASH, HAUL, VAULT: transparent hero render, 1024², real contact shadow, trimmed and centred |
| `coin_packs/<pack>_card.png` | 768×1024 presentation card (transparent outside the card): the pack on the shop counter in a candle pool, its name, the coin amount, a five-step coin-stack ladder |
| `coin_packs/coin_packs_lineup.png` | 2400×1100 (opaque): all five on one counter, paper tags with name + amount |
| `coin_packs/icons/<pack>_128.png` | 128 px icon per pack (transparent outside the tile) |
| `founder/founder_concept_1.png` | concept 1, "the certificate" (1024²) |
| `founder/founder_concept_2.png` | concept 2, "the lantern crest" (1024²) |
| `founder/founder_bundle_final.png` | final, 1024² |
| `founder/founder_banner.png` | final, 16:9 store/announcement banner, 1920×1080 |
| `founder/founder_seal_512.png` (+ `source/founder_seal.svg`) | the First Night seal mark, transparent |
| `premium_frame/premium_frame.png` | 1024×1280 reusable frame, **empty transparent window** |
| `premium_frame/premium_frame_back.png` | 1024×1280 backing plate (sits behind the render, inside the window) |
| `premium_frame/label_<type>.png` | 900×200 ribbons: `premium_skin`, `premium_emote`, `ready_animation`, `result_pose`, `theme_bundle` |
| `premium_frame/premium_frame_demo.png` | ONE demo composite: back + Curtain Call render + frame + PREMIUM SKIN ribbon + name tag (the frame files themselves carry no render) |
| `premium_frame/source/*.svg` | editable SVGs of the frame, back plate and every ribbon |
| `_layers/` | the raw 3D layers (Cycles, transparent film) + `layers.json` / `lineup_boxes.json` placement data |
| `_review/initial/` | the INITIAL round of the cards and lineup (composited over low-res preview stand-in layers), kept for the review record |

## Assets used (all real, all read-only)

- `art/blender/store/shop_kit/ShopKit.blend`: `SHOP_Coin_<Pack>` + `_Lid` + `_Spill` for all five packs and `SHOP_Coin_Single`, rendered with their own `M_CS_Kit2` material (the CS_KitAtlas2 colour / emissive / roughness maps in `art/textures/environment/crooked_suburb/`; the script refuses to render if one does not resolve). Lids are left as modelled (Stash and Vault open). The kit file stores its pieces render-hidden; the script un-hides only the parts it renders, in memory.
- `art/blender/vampire/skins/Vampire_CurtainCall.blend` (body, eyes, monocle/chain/bow accessory) with its maps from `art/blender/vampire/skins/export/` (the .blend stores absolute Windows paths; they are re-pointed by file name in memory), posed on frame 18 of its real `SS_Vampire_TopKeepers` action from `art/blender/monsters/vampire/default/SS_Vampire_Default_Anim.blend`: an arms-out bow, which fits the skin's name.
- `art/launch/marketing/source/renders/endcard_pumpkin.png`: the Hero Pumpkin v2 render (Hot Lit Fuse) from the marketing lane, feathered with a radial mask (shadow-catcher veil).
- `assets/ui/lettering/logo_spookside.png`, unchanged (banner only).
- `art/launch/source/lib/` (lettering, shapes, kit palette, render). Digits: `art/launch/source/monetization/digits.mjs` draws 0–9 and the comma by hand in the brand stroke, because the brand alphabet has no digits.

## Design rationale

**Coin packs.** The five packs differ in *kind* of object (drawstring pouch → velvet pouch → lockbox → sack → iron-banded chest), as the shop design intends, so escalation is carried three ways: (1) the object itself, (2) its size in the card window (a height ladder: POCKET sits small, VAULT fills the window), (3) a five-step coin-stack ladder at the card foot, with this pack's step and the ones below filled in copper/patina and the rest as paper ghosts. The candle pool on the counter warms a little per tier. No gold glitter, rays, "BEST VALUE" or rarity colour: the shop framework bans all of them. Coin colour follows UI V1 §6 (copper rim, patina face), so the hand-drawn amount is copper, not candle (candle means *act*, and the price/BUY ticket is the live UI's job). The lineup puts all five on the shop counter at a normalised height ladder (1.0 : 1.32 : 1.62 : 2.0 : 2.45), not true kit scale: at the tray's uniform scale POCKET is a speck next to VAULT.

**Founder / First Night.** What the docs actually define: the founder reward is the **First Night stamp + First Night title**, earned by reaching Level 2 in the first 60 days, **never sold, never re-run** ([PREMIUM_AND_GROUP_REWARDS §4](../../../docs/content/PREMIUM_AND_GROUP_REWARDS.md), decision C-19); the source stamp is "the First Night lantern" (COSMETIC_SYSTEM_PLAN §5). `assets/monetization/products.json` lists a "Founder's Pack" only as a game-pass *candidate with no implemented content*. So the art invents no items: it shows a paper certificate (FOUNDER, ruled lines where the name and title would print, no fake text), the wax seal, and the First Night lantern in a doorway crest with the moon, the lit Hero Pumpkin and two candles. Nothing implies gameplay power. **Copy warning:** because the real reward is free and never sold, the "bundle"/"store banner" must not be used with purchase copy unless the owner reverses C-19; as delivered it works as the reward's announcement and claim art.
- Concept 1 (certificate) is clear but static and reads like a diploma. Concept 2 (crest) has the stronger silhouette and mood but loses the certificate. The final keeps the crest from 2 and tucks the certificate + seal from 1 in front.
- The seal: plum wax (not red: red is the Pounce signal), a hand-pressed ring with irregular ticks, a pressed crescent and the lit lantern.

**Premium frame.** The doorway arch is a Midnight Paper & Ink signature ("the doorway card, crooked arch, apex left of centre"), so the premium frame is the doorway made special rather than a rarity border: an ink-blue jamb with a flat-painted champagne gilt bead (Curtain Call's own trim colour `#D2B87E`, no metal gradient), a keystone with the crescent, one Curl finial (the only Curl), two lit candles on gilt brackets and a heavy sill that carries the label ribbon. The backing plate is a generic stage (teal drapes and valance, a dimmed moon high behind the apex, a candle-lit floor) so it suits any monster, emote or bundle.

### Frame layout spec (px, in the 1024×1280 frame)

| Item | Value |
|---|---|
| Window (bounding box of the opening) | x 168–856, y 150–1092 (688×942); arch apex at x 430, y 150; left shoulder springs at y 470, right at y 540 |
| Feet / ground contact | **(512, 1046)**: put the lowest point of the figure (not its shadow) here |
| Safe area for the figure | x 206–818, y 250–1046 (612×796). The head may only rise above y 470 near the apex (x ≈ 330–600) |
| Backing plate | same canvas, fills the opening plus ~20 px under the frame (no gap at any edge) |
| Label ribbon | 900×200 PNG, centred at (512, 1176), i.e. placed at x 62, y 1076 |
| Optional name tag | the demo pins a paper tag on the right shoulder (x 640–912, y 172–276); not part of the frame |
| Layer order | `premium_frame_back` → render (clip it to the opening; `BACK_D` in `monetization.mjs`) → `premium_frame` → `label_<type>` |

A new ribbon text: `ribbonSvg(text, seed)` in `art/launch/source/monetization/monetization.mjs` (brand alphabet A–Z only; the text is auto-fitted to 600 px).

## Review log (INITIAL → one correction → FINAL)

- **Cards:** escalation was weak (VAULT no bigger than STASH, POCKET's window mostly empty), the coin-stack ladder was invisible, the amount's coin glyph was too small → a height ladder per tier, larger copper/patina stacks with paper ghosts, a bigger coin. Then, on the finals, a hard shadow edge from the trim crop → `post_layers.py` feathers the outer 7 %.
- **Lineup:** tags collided in pairs, the moon hid behind the VAULT lid → narrower tags, moon moved to the open sky.
- **Icons:** muddy at 128 (dark tile, small pack) → lighter tile, stronger candle pool, bigger pack.
- **Founder:** concepts reviewed side by side (see rationale); the first final put the seal over FIRST NIGHT → seal moved to the certificate's other corner, lettering refit.
- **Frame:** the arch read as a round tombstone, the candles were thin, the moon sat bright behind the head, and grain bled 2–4 % alpha into the "empty" window → crooked doorway (apex left, right shoulder lower), keystone + gilt studs, bigger candles, a dimmed moon set higher, the grain filter clipped to its shape (window alpha now 0, verified by pixel probe).

## Weak spots (honest)

- The shop-kit meshes are mid/low-poly with faceted coins; rendered close at 1024 the facets and the simple atlas shading show. This is faithful to what the game shows, but these are not "hero" quality sculpts. HAUL and STASH read similar in mass in their solo renders; the card ladder and size step carry the difference.
- Lighting is a render-only three-point candle/moon/teal rig (Standard view transform); the in-game shop lighting will differ.
- The founder pieces lean on the marketing lane's pumpkin render (no carved face on the v2 pumpkin, faithful to the asset).
- Digits are launch-art-only hand drawings, not brand glyphs.
- The left founder-crest candle in the square final is mostly hidden behind the certificate.
- In the demo the feet land about 40 px above the spec's feet line: the placement uses the alpha box, which includes the darkest part of the contact shadow. Place by the figure's own mesh bounds for exact contact.
- The backing plate's moon may sit behind a tall figure's head; dim it further (or remove) for pale-headed monsters.
- Not checked in Studio, on a phone, or against the live shop UI. Finals use 40–48 Cycles samples with denoising (four shared cores), so fine shadow areas can look slightly smeared.

## Rebuild

```
# 3D layers (pip bpy 5.2; Cycles CPU)
PYTHONDONTWRITEBYTECODE=1 python art/launch/source/monetization/render_monetization.py packs coin lineup vampire:TopKeepers:18 lineup_proj
python3 art/launch/source/monetization/post_layers.py          # Pillow: trims/centres pack renders, writes layers.json
node art/launch/source/monetization/monetization.mjs            # every 2D piece (or: cards lineup icons founder frame)
```

`--preview` on the Blender script renders 35 % / 16 samples into `_layers/*_preview.png`; `post_layers.py --preview` turns those into stand-in layers for layout work (never over a final).
