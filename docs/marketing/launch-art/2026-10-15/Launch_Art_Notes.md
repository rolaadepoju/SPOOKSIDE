# Launch art candidates (2026-10-15)

> Superseded (2026-10-19): this art set shows the four starter monsters only; the launch roster is exactly ten monsters (Werewolf, Witch, Ghost, Skeleton, Vampire, Mummy, Patchwork, Scarecrow, Gargoyle, Slime); the Vampire is a launch monster, not DEV-only; the six non-starter monsters cost 600 Coins each. See docs/decisions/DECISION_LOG.md and docs/LAUNCH_DASHBOARD.md.

**Status: private CANDIDATES.** Nothing here has been uploaded to Roblox or published. Picking, uploading and any page change need the owner's approval.

Built by `tools/blender/marketing/build_launch_art.py` in background Blender 5.2 (`blender -b --factory-startup --python tools/blender/marketing/build_launch_art.py -- all`; add `--preview` for half-size test renders). EEVEE, AgX. Icons render at 1024 and are delivered at 512. Thumbnails render at 1920 x 1080. No image generators were used and no outside art was copied.

## Files

| File | Size | Shows |
|---|---|---|
| `icon_A.png` | 512 | The Werewolf holding the hero pumpkin overhead in its real Carry pose and at the gameplay carry point. The pumpkin is in the Lit Fuse NearPop state, with a Pounce-red rim. |
| `icon_B.png` | 512 | The Ghost (Idle pose) peeking over the hero pumpkin (Lit state): big carved eyes and the curl tail. |
| `icon_C.png` | 512 | The Witch (Hex Gust pose) with her crooked hat against a moon disc, the casting hand out and the pumpkin in front. |
| `thumb_keep_chaos.png` | 1920x1080 | KEEP CHAOS. On the Crooked Suburb plaza the Werewolf carries the Lit Fuse pumpkin. The Witch casts (Hex Gust pose), the Skeleton charges (Run) and the Ghost dives in (Phase). |
| `thumb_roster.png` | 1920x1080 | MONSTER ROSTER. The four launch monsters in their ability poses (Pounce, Hex Gust, Phase, Rattle) before the Hub gate. Each has a rim light in its gameplay signal colour (red, magenta, cyan, yellow), with the hero pumpkin centre. |
| `thumb_mastery.png` | 1920x1080 | MASTERY. The Candle Moon shrine with the Witch on the dais, seven of ten candles lit and the moon glass glowing. |
| `thumb_yard.png` | 1920x1080 | THE YARD. The four Monster Hall doors with each monster at its own door. The Ghost door is open (the SELECTED state) and the Ghost floats out. Candles line the path. |
| `_review/icon_*_64px.png`, `_50px.png`, `_64px_x4.png` | | Downscaled readability checks. The x4 file is a nearest-neighbour blow-up of the 64 px version. |

Logo lettering: `assets/ui/lettering/logo_spookside.png` is overlaid on the thumbnails only, top centre (top right on Mastery), clear of Roblox's corner overlays. Icons carry no text, because lettering does not read at 50 px.

## Real assets used

- `art/blender/objective/SPK_HeroPumpkin_v2.blend`: the hero pumpkin. The Lit Fuse glow is its own emissive-seam mask, driven by the build script's state values (Normal, Lit, Hot, NearPop).
- `art/blender/monsters/<m>/default/SS_<M>_Default.blend`: mesh, rig and textures. Poses come from the real actions in `SS_<M>_Default_Anim.blend` (Carry, Idle, Run, Pounce, HexGust, Phase, Rattle), applied to the default rig. The meshes come from the non-Anim file because the Witch mesh in the `_Anim` file renders with dark teal patches against the current textures. The non-Anim mesh renders clean. This looks like a UV/texture mismatch in the `_Anim` copy (the existing `docs/art/review/hero-pumpkin/HeroPumpkin_GameplayScale.png` shows the same patches). Worth a check by the art owner; this pass did not investigate it further.
- `art/blender/mastery/MasteryShrine.blend`: shrine, candles, flame template and the sockets. Wax colours match the shrine's own review stand-ins.
- `art/blender/hub/HUB_Gate.blend`, `art/blender/yard/YARD_Doors.blend`, `YARD_Props.blend` (candles).
- `art/blender/environment/crooked_suburb/CS_Kit2.blend`: plaza paving, houses, bell tower, trees, woods backdrop, lamps, string lights, pumpkin row, hay, leaf pile and cobble path.
- `spooky_rig` carry point (Config.CARRY_OFFSET) for the carried pumpkin.

**Render-only additions (not game assets):** the sky gradient, a flat moon disc, the icon backdrop card and floor, a ground plane under the kit tiles, coloured lights (ability tints are light only; no VFX geometry was invented), light volumetric haze and a numpy post pass (bloom, vignette, the logo overlay).

**Staging liberties:**
- The Yard doors are closed up to 10.5 studs apart (18 in the Monster Hall).
- Thumbnail layouts are composed for the camera, not taken from the game's maps.
- Ability poses are single frames of the real actions. No ability VFX are shown.

## Critique and passes

Every piece got at least two render-look-fix passes, and the icons were checked at 64 and 50 px.

- **Pass 1 issues, all fixed:**
  - The camera had a roll bug (a tilted horizon).
  - There was a hard horizon line behind the icons. It was replaced by a radial-glow cyc whose foot fades to black.
  - The Witch had texture patches (switched to the non-Anim mesh).
  - The Lit Fuse inner light was shadowed by the pumpkin's own shell, so it gave no spill.
  - Monsters faced away.
  - The Yard doors were mis-placed because of stale transforms on fresh appends.
  - The Mastery flames were missing, again because of stale sockets.
  - EEVEE ran out of shadow buffer.
- **icon_A:**
  - Strong, gameplay-true silhouette: a monster carrying the pumpkin. At 64 px the pumpkin and the raised arms read.
  - Weak: the wolf's face is small and looks up, and brown on dark is low contrast. Raising the warm fill washed out the pumpkin, so the fill was pulled back.
- **icon_B:**
  - The clearest at 50 px: a big white shape, two carved glowing eyes and the orange pumpkin. Cute-creepy and on brand.
  - Weak: the Idle hand pose reads as a fist, a faint floor seam remains, and there is no moon or other SPOOKSIDE setting cue.
- **icon_C:**
  - After pass 3 (a bigger moon behind the hat, a stronger moon rim) the crooked hat silhouette reads at 64 px. It has the most "brand" atmosphere.
  - Weak: the hat and robe are dark teal on a dark background, and the casting hand is a pale blob at small size.
- **thumb_keep_chaos:**
  - Busy in the right way. The pumpkin is the focal point, and all four monsters are present with a readable setting.
  - Weak: the Witch is seen from behind and her face is hidden. The Skeleton overlaps the Ghost. The Lit Fuse glow is subtle. The far houses read as dark cut-outs with bright windows.
- **thumb_roster:**
  - The cleanest of the four. Every face reads, the signal-colour rims separate the monsters, and the lineup is easy to follow.
  - Weak: the composition is static and symmetrical, and the foreground paving is busy.
- **thumb_mastery:**
  - Candles plus moon plus monster read as a progression shrine.
  - Weak: candles occlude the Witch's casting hand. The floor is plain. It means little without context ("what are the candles?"), so it is best as a secondary thumbnail.
- **thumb_yard:**
  - The doors carry the progression identity, and one open door with its monster is a clear "pick yours" message.
  - Weak: there is no First Knock door. The Yard has its own art; the knock door is in `FK_Props.blend` but was not staged, so the "First Knock" half of the theme is only implied. The edge monsters are dimmer.
- **Cheap or AI look:** the faceted kit, clean materials and authored lighting keep it from looking generated. The main risk is that EEVEE renders read slightly "3D preview" next to Roblox front-page art. A painted-over key art pass by an artist would lift the best two.

## Recommended picks

- **Icon: icon_B (Ghost + pumpkin).** It has the best 50 px read and is the most likeable face. Runner-up: icon_C, the most atmospheric, which would be stronger with a brighter hat rim.
- **Thumbnail lead: thumb_roster.** It shows exactly what you play as. Rotation order after it: `thumb_keep_chaos`, `thumb_yard`, `thumb_mastery`.
