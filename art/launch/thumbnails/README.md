# Roblox experience thumbnails (launch sprint, Lane B)

**Status: private CANDIDATES.** Nothing here is uploaded to Roblox, posted or published. Picking, uploading and any game-page change need the owner's approval. Style: Crooked & Candlelit ([art bible](../../../docs/art/art-bible.md) §1, §5, §7, §9–§11). No image generators were used. Every figure, prop and building is a real game asset rendered in Blender. Everything else is hand-authored SVG.

All six are 1920×1080 (16:9) PNG.

| File | Hook | What it shows |
|---|---|---|
| `main_gameplay.png` | GRAB THE PUMPKIN! | The Werewolf runs the Hot Lit Fuse pumpkin overhead (real Carry pose, real carry point) across the Crooked Suburb plaza. The Ghost dives at it (Phase), the Witch reaches for it (Hex Gust), the Vampire crouches to burst in (Bat Burst) and the Skeleton charges (Run). |
| `who_are_you_picking.png` | WHO ARE YOU PICKING? | The five monsters in a crooked arc, each on a personality frame of a real action: Werewolf (Pounce wind-up), Witch (Hex Gust), Ghost (Idle, in front of the moon), Skeleton (Rattle), Vampire (Ready). Each is rimmed in its signal colour. |
| `keep_the_pumpkin.png` | KEEP THE PUMPKIN | The NearPop pumpkin sits dead centre on the paving, glowing, and every monster lunges for it: Werewolf (Pounce), Skeleton (Run), Vampire (Bat Burst hop), Ghost (Phase), Witch (Hex Gust). |
| `ranked.png` | RANKED | The Top Keepers stage under a cold moon in Ranked Deep teal and silver. The Vampire is on the top plinth (its real TopKeepers action), the Witch on two and the Werewolf on three. The new v2 badges **Diamond I** and **Spookside Legend** sit in the left column. |
| `monster_unlock.png` | UNLOCK YOUR MONSTER | The Monster Hall doors in their three real states. The Werewolf's door is OPEN (leaf at 96°, warm interior) and the Werewolf steps out (Run) down a candle path. The Witch's door is UNLOCK AVAILABLE (ajar at 22°). The Ghost's and the Skeleton's doors are LOCKED (iron lock bar, cold), with their monsters waiting beside them. |
| `friends_chaos.png` | BRING YOUR FRIENDS | Twelve monsters scramble across the plaza after a Vampire carrying the Lit pumpkin. Duplicates are real, because a full server shares five monsters. |
| `review/contact_sheet.png` | | All six together. |
| `review/small_sizes.png`, `review/small/<name>_{480,320}.png` | | Each one at 480×270 and 320×180 (Lanczos), the sizes Roblox shows in lists, 1:1 on a dark page. |

## Assets used

- **Monsters:** `art/blender/monsters/<m>/default/SS_<M>_Default.blend` (mesh, rig, textures) posed on single frames of the real actions in `SS_<M>_Default_Anim.blend`, via `la.monster` in `tools/blender/marketing/build_launch_art.py`. The monsters are Werewolf, Witch, Ghost, Skeleton and Vampire. The five unreleased monsters are not shown.
- **Pumpkin:** `art/blender/objective/SPK_HeroPumpkin_v2.blend`, in the Lit Fuse states Lit, Hot and NearPop (`la.pumpkin`). The carried pumpkin sits at `la.carry_point` (Config.CARRY_OFFSET).
- **Environment:** `art/blender/environment/crooked_suburb/CS_Kit2.blend` (plaza paving, houses C D E G H I K, the bell tower, trees, woods backdrop, lamps, string lights, pumpkin row, hay, cobble path).
- **Yard:** `art/blender/yard/YARD_Doors.blend` (the four Monster Hall doors) and `YARD_Props.blend` (the lock bar, the door interior and the candles).
- **Top Keepers:** `art/blender/top3/Top3Stage.blend` (floor, plinths, candles).
- **Logo:** `assets/ui/lettering/logo_spookside.png`, used unchanged. **Hooks:** the brand alphabet (`art/launch/source/lib/lettering.mjs`).
- **Rank badges:** `art/launch/ranked/v2/badges/512/rank_diamond_1_512.png` and `rank_spookside_legend_512.png` (the v2 ladder from the parallel lane, used as delivered). No superseded Wick/Ember/... badge is used.

**Render-only additions (not game assets):** the painted sky gradient, the big moon with the ghosted Curl, the cloud banks, a few sparks, the ground plane under the kit, light-only signal-colour tints at each monster's VFX socket (no VFX geometry), the warm bloom over the pumpkin and the door glows, the vignette, the top and foot shades, and the grain.

## Staging liberties

- Every layout is composed for the camera, not taken from a map. Monsters stand closer together than gameplay spacing.
- Each pose is one frame of a real action. No ability VFX are drawn.
- `keep_the_pumpkin`: the NearPop seam emission is pushed 1.8× past its in-game strength so the Lit Fuse reads at 320 px.
- `monster_unlock`: the doors are closed up and curved toward the camera (the Hall spaces them 18 apart, facing +X). The Skeleton's door is pushed to the far left edge. The plaques are left blank (the client writes "LEVEL n" in game). The locked monsters stand beside their doors. In game the display bodies stand at the doors.
- `ranked`: the stage's backdrop, arch and lanterns are hidden so the moon and the text column read clean. The Top Keepers stage is the end-of-match top three; it stands in here for competitive play.
- The kit's window and lamp emissive is raised 2× for night key art (`la.kit_emissive_boost`).

## Critique (art bible §11)

Process for each image: INITIAL (half-res) → review → one focused correction → FINAL.

- **main_gameplay.** Initial: the Ghost overlapped the Witch's hat into one blob, and the Werewolf's face sat in shadow. Corrected: the Ghost moved up into the clear sky diving at the pumpkin, the Witch turned toward the carrier, and a warm face light was added. Strengths: the game explains itself in one look (one carrier holding the glowing pumpkin up, four monsters coming for it), there is a real street with a bell tower and the moon, and the hook sits bottom-centre so the pumpkin owns the top. Weak: the Witch's hat is still dark teal on a dark street, the Skeleton is cropped at the right edge, and the foreground paving is busy.
- **who_are_you_picking.** Initial: the edge monsters were cropped. Corrected: the arc was pulled in. Strengths: the cleanest read of the set. Every face reads, from the carved glowing eyes to the Ghost silhouetted on the moon. Weak: the composition is a lineup (static by nature), the painted horizon behind the arc is plain, and the Witch's robe is low-contrast.
- **keep_the_pumpkin.** Initial: the Lit Fuse read as an ordinary pumpkin, and the Witch was hidden behind the Werewolf. Corrected: hotter seams and spill, a red-orange heat bloom, and the Witch moved to the back. Painted heat curls were tried and removed because they read as stray squiggles. Weak: there is no burst moment (the pumpkin is tense, not exploding), and the Skeleton is large on the right.
- **ranked.** Initial: the stage arch's pillar cut through the text and badge column. Corrected: the arch and lanterns were hidden. Strengths: teal and silver, the cold moon, a clear winner on top, and the new badges give the Ranked meaning. Weak: the stage reads as a "winner podium" more than "ranked queue"; that is the closest real asset. The two badges are busy at 320 px, where they read as two bright medallions.
- **monster_unlock.** Initial: the Werewolf's face was backlit by the doorway. Corrected: a warm front fill. Strengths: open vs ajar vs locked reads at a glance, the lit doorway is the focal point, and the lock bar is visible. Weak: the ajar Witch door gives off little warmth, the Skeleton's door is barely visible at the far left, and the plaques are blank.
- **friends_chaos.** Strengths: crowd energy, every monster type present, real duplicates, a carrier in the middle. Weak: dense right side (two Skeletons and a Ghost overlap), and the Vampire carrier's pumpkin touches the hook. At 320 px it reads as "lots of monsters", which is the point, but no single face leads.

**Small-size check (`review/small_sizes.png`):** at 320×180 every hook is still legible, and the pumpkin, the Ghost and the lit doorway carry their images. RANKED is the smallest hook. Its badges shrink to two small bright medallions, so the word and the moon do the work. `friends_chaos` turns into a mass of shapes at 320, so it is better as a carousel image than a list thumbnail. `ranked` also floats its stage on a dark teal mist with no ground beyond it, which reads as a stage but not a place.

Cheap or AI look: the faceted kit and authored lighting keep it custom. The figures carry the painted-vinyl finish, and nothing is random. The risk is the "clean 3D preview" feel next to painted front-page art.

## Best picks

- **MAIN: `main_gameplay.png`.** It is the only one that shows the actual game rule (one monster holds the pumpkin, everyone hunts it), and it survives 320×180: an orange pumpkin held high, a white Ghost diving in and a big yellow hook.
- **RANKED: `ranked.png`.** It is the only competitive-toned piece, in Ranked Deep teal, silver and moon, and it carries the real v2 badges.
- **ROSTER: `who_are_you_picking.png`.** It has the best face readability of the set. All five monsters are separated by rims, and the Ghost on the moon is an iconic centre.
- Rotation after those: `keep_the_pumpkin`, `monster_unlock`, `friends_chaos`.

## Owner checks before use

- **The Vampire** appears in every thumbnail but one (the brief asked for it). The project docs mark it **DEV-ONLY** (`production-test.project.json`, `SS_VampireTest`). The draft game page copy (`docs/marketing/launch-art/2026-10-15/Game_Page_Copy.md`) says "four launch monsters". Do not use these while the Vampire is not live. `monster_unlock` has no Vampire.
- **Ranked** is not listed as a shipped player-facing feature in that page copy. Hold `ranked.png` until it is.
- No player count is printed anywhere (16 is a target, per the page-copy notes).

## Rebuild

```
# 1. 3D layers (pip bpy 5.2, Cycles CPU; ~9 min per scene at 100% / 64 samples on 3 threads)
python art/launch/source/thumbnails/render_thumbs.py all --samples 64
#    quick look: --preview --pct 30 --samples 16  (writes *_preview.png; compose with --preview)
# 2. composite (Playwright Chromium)
node art/launch/source/thumbnails/compose.mjs
# 3. review sheets (Pillow)
python3 art/launch/source/thumbnails/review.py
```

Sources: `art/launch/source/thumbnails/render_thumbs.py` (scenes; writes `renders/<scene>.png` RGBA plus `<scene>.json` with the projected pumpkin and door points the compositor uses for the glows), `compose.mjs` (sky, moon, glows, logo, hooks, grain; picks up the v2 badges if present), `review.py`. Every source `.blend` is opened read-only and nothing is saved back.
