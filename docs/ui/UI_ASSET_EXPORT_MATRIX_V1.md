# UI asset export matrix V1

**WIP, NOT APPROVED.** Every visual asset the V1 system needs, from design source to Roblox. **Every status is WIP:** nothing is approved, exported or uploaded (and nothing may be uploaded without explicit approval). Figma frames don't exist yet ([FIGMA_HANDOFF_V1](FIGMA_HANDOFF_V1.md)); the "Figma" columns name where each asset will live.

Abbreviations: **T** transparent · **9S** 9-slice · **Tint** colour-tintable via `ImageColor3` · **Anim** animated · **M / C** needs a mobile / controller variant. Roblox type: **Image** = image asset used by `ImageLabel`/`ImageButton` (9-slice via `ScaleType.Slice` + `SliceCenter`). Export: PNG-32 at 2× unless noted.

| Name | Category | Purpose | Source | Figma page · component | Size (1×) | Aspect | T | 9S | Roblox type | M | C | Anim | Tint | Export | Status |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Panel face | panel | major/compact panels, sheets | Figma (hand-inked edge) | 03 · Shape/Panel | 128×128, slice 24 | 1:1 | Y | Y | Image | N | N | N | Y (paper, shade) | PNG | WIP |
| Panel plate | panel | ink plate under panels | Figma | 03 · Shape/Panel/Plate | 128×128, slice 24 | 1:1 | Y | Y | Image | N | N | N | Y | PNG | WIP |
| Ticket face + plate | button | all buttons, challenge card | Figma | 03 · Shape/Ticket | 96×64, slice 16 | 3:2 | Y | Y | Image | N | N | N | Y (candle, paper, shade) | PNG | WIP |
| Gate Ticket face + plate + perforation | button | PLAY | Figma | 04 · HubPlayButton | 470×148, slice ends 60 | 3.2:1 | Y | Y (horizontal) | Image | Y (300×92) | N | N | Y (candle, disabled) | PNG | WIP |
| Plaque face + plate | HUD | HUD chips, currency, profile chip | Figma | 03 · Shape/Plaque | 64×64, slice 14 | 1:1 | Y | Y | Image | N | N | N | Y (night, pumpkin) | PNG | WIP |
| Doorway face + plate + window mask | card | monster cards, portraits, Top 3, crest | Figma | 03 · Shape/Doorway | 220×330, slice top 120 | 2:3 | Y | Y (vertical) | Image | Y (74×104) | N | N | Y | PNG | WIP |
| Ribbon face + plate | nav | Hub nav PC/TV, book tabs, name ribbons | Figma | 03 · Shape/Ribbon | 200×56, slice 20/40 | 3.6:1 | Y | Y | Image | N | N | N | Y | PNG | WIP |
| Bookmark face + plate | nav | phone Hub nav | Figma | 19 · Nav/Bookmark | 56×72 | 7:9 | Y | Y (vertical) | Image | Y | N | N | Y | PNG | WIP |
| Tag face + plate | toast/price | toasts, price tags | Figma | 03 · Shape/Tag | 96×56, slice 30/12 | 12:7 | Y | Y | Image | N | N | N | Y | PNG | WIP |
| Slip face | receipt | reward rows, tooltip | Figma | 03 · Shape/Slip | 128×64, slice 20 | 2:1 | Y | Y | Image | N | N | N | Y | PNG | WIP |
| Seal (circle) face + ring | button | icon buttons, touch buttons, round stamps | Figma | 03 · Shape/Seal | 96×96 | 1:1 | Y | N (scaled) | Image | Y (touch sizes) | N | N | Y | PNG | WIP |
| Focus mat (one per shape) | focus | candle focus ring + glow | Figma | 04 · FocusRing | per shape +18 | per shape | Y | Y | Image (`SelectionImageObject`) | N | Y | Y (fade) | N | PNG | WIP |
| Progress tube + cap | progress | XP, Mastery, Ranked, challenge bars | Figma | 04 · ProgressBar | 128×16, slice 8 | 8:1 | Y | Y | Image | N | N | N | Y (fill) | PNG | WIP |
| Toggle (lantern) parts | settings | on/off toggle | Figma | 04 · Toggle | 76×40 | 19:10 | Y | N | Image | Y | Y | Y (light) | N | PNG | WIP |
| Slider thumb | settings | slider | Figma | 04 · Slider | 30×32 | 1:1 | Y | N | Image | Y | Y | N | Y | PNG | WIP |
| Icon set (56) | icons | UI icons | `tools/ui-prototypes/src/icons.svg` → Figma | 03 · Icon/* | 24 / 32 / 48 optical | 1:1 | Y | N | Image (sprite sheet 512×512, 64 px cells) | N | Y (32) | N | Y | PNG sheet | WIP |
| Coin art | economy | Coins everywhere | icons.svg `coinart` → Figma | 03 · Economy/Coin | 24 / 48 / 96 | 1:1 | Y | N | Image | N | N | Y (earn spin, 6 frames) | N | PNG | WIP |
| XP lantern art | economy | XP | icons.svg `xpart` → Figma | 03 · Economy/XP | 24 / 48 / 96 | 1:1 | Y | N | Image | N | N | N | N | PNG | WIP |
| Level hex badge | progress | level number holder | Figma | 04 · LevelBadge | 44×44 | 1:1 | Y | N | Image (+ TextLabel) | N | N | N | N | PNG | WIP |
| Mastery candle (4 states) | progress | candles | Figma | 11 · MasteryCandle | 34×190, compact 14×30 | var | Y | N | Image sprite (unlit, lit, current, milestone) | N | N | Y (flame flicker 4 frames) | N | PNG sheet | WIP |
| Shelf | progress | Mastery shelf | Figma | 11 · Mastery/Shelf | 1580×60, slice 40 | wide | Y | Y | Image | N | N | N | N | PNG | WIP |
| Carved eyes loader | loading | loading, Coming soon, empty states | Figma | 03 · Motif/CarvedEyes | 64×28 | 16:7 | Y | N | Image sprite (blink 6 frames) | N | N | Y | Y | PNG sheet | WIP |
| The Curl | motif | PLAY stub, marketplace mark, Legend | Figma (traced from the Gate) | 03 · Motif/Curl | 64×64 | 1:1 | Y | N | Image | N | N | Y (loading spin, optional) | Y | PNG | WIP |
| Stamp frames (rect, round) | stamps | Ready, Picked, Claimed, 1st… (text stays localizable) | Figma | 04 · Stamp | 160×56, slice 16 · 96 round | var | Y | Y | Image + TextLabel | N | N | Y (stamp) | Y | PNG | WIP |
| Ink starburst | reward | 1st place, Level up, graduation | Figma | 09 · RewardBurst | 512×512 | 1:1 | Y | N | Image | N | N | Y (scale) | Y | PNG | WIP |
| Paper grain | texture | large paper sheets only (5%) | Figma / hand scan | 03 · Texture/Grain | 256×256 tile | 1:1 | Y | Tile | Image (`ScaleType.Tile`) | N | N | N | N | PNG | WIP |
| Scrim gradient | overlay | menu/results dim | Figma | 03 · ScreenDim | 256×256 radial | 1:1 | Y | N (stretch) | Image | N | N | N | N | PNG | WIP |
| Rank marks (10) | ranked | ladder | Figma | 16 · RankBadge | 96×96 (+48) | 1:1 | Y | N | Image | N | N | Y (promotion stamp) | N | PNG | WIP (concept) |
| Ranked crest | ranked | Ranked screen | Figma | 16 · Crest | 260×260 | 1:1 | Y | N | Image | N | N | N | N | PNG | WIP |
| Monster portraits (4) | portrait | cards, Top 3, scoreboard avatars | **Blender** beauty renders (approved), not the WIP review renders | 03 · Portrait/* | 512×640 | 4:5 | Y | N | Image | N | N | N | N | PNG | WIP (renders not approved) |
| Attack icons (4) | icons | attack identity | icons.svg | 03 · Icon/Attack/* | 24/48 | 1:1 | Y | N | Image | N | N | N | Y | PNG | WIP |
| Profile banners | cosmetic | profile header | Figma (per banner) | 15 · Banner/* | 1200×160 | 7.5:1 | N | N | Image | Y (crop) | N | N | N | PNG | WIP |
| Game Pass icon template | marketplace | TBD GAMEPASS | Figma | 14 · GamePassTemplate | 512×512 | 1:1 | N | N | Game Pass image | n/a | n/a | N | N | PNG | WIP (no product approved) |
| Developer Product icon template | marketplace | TBD PRODUCT | Figma | 14 · DevProductTemplate | 512×512 | 1:1 | N | N | Developer Product image | n/a | n/a | N | N | PNG | WIP (no product approved) |
| Featured / bundle tiles | marketplace | shop tiles (future) | Figma | 14 · ShopTiles | 1040×600 · 600×600 | var | N | N | Image | Y | N | N | N | PNG | WIP |
| Experience thumbnail | marketplace | Roblox listing | Figma + Blender lineup render | 14 · Thumbnail | 1920×1080 | 16:9 | N | N | Experience thumbnail | n/a | n/a | N | N | PNG/JPG | WIP |
| Notification dot | badge | nav dots | Figma | 04 · Dot | 14×14 | 1:1 | Y | N | Image | N | N | Y (pulse ≤ 1 Hz) | N | PNG | WIP |
| Input glyphs | input | keyboard/gamepad glyphs | Roblox (`UserInputService:GetImageForKeyCode` for gamepad, verify per platform) + Figma keycaps | 04 · Glyph | 30×30 | 1:1 | Y | N | Image | N | Y | N | N | PNG | WIP |
| Wordmark | brand | loading, thumbnail | hand-lettered art (not localized) | 03 · Brand/Wordmark | 1200×300 | 4:1 | Y | N | Image | Y | N | N | N | PNG | WIP (not drawn) |

DEV overlay is code-only (monospace text, stripes) and is never exported as art.
