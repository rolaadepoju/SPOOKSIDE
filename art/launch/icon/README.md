# SPOOKSIDE game icon / PFP (launch lane A)

**Status: private candidates.** Nothing here has been uploaded, published or posted. Uploading the icon to Roblox or setting it as a profile picture needs the owner's approval.

No image generators were used. Everything is the game's real Blender assets rendered in Cycles, plus hand-authored SVG (sky, moon, glow, grain) and the existing logo PNG.

## Files

| File | What it is |
|---|---|
| `spookside_icon_1024.png` | **Final master.** The Roblox experience icon at 1024, opaque, with the logo. |
| `spookside_icon_512.png` | The Roblox upload size (512x512, Lanczos down from the master). |
| `spookside_pfp_1024.png`, `spookside_pfp_400.png` | TikTok / Discord / group avatar: the same scene, closer in, no text, safe inside the inscribed circle. |
| `pfp_circle_preview.png` | The avatar circle-cropped the way TikTok and Discord show it (transparent outside the circle). |
| `concepts/concept_1..4.png`, `concepts/concepts_sheet.png` | The four concept directions at 1024 (preview-quality layers), and the contact sheet with each at 64 and 32 px. |
| `review/readability_sheet.png` | The final on dark and light backgrounds: the icon at 150 (square and Roblox-rounded), 64, 50 and 32; the PFP circle at 64 and 40; 4x nearest-neighbour blow-ups; safe-area overlays. |
| `review/icon_{150,64,50,32}.png` (+ `_x4`), `icon_150_rounded.png`, `pfp_circle_{64,40}.png` (+ `_x4`), `icon_safe_area.png`, `pfp_safe_area.png` | The pieces of the sheet. |
| `source/renders/*.png` | The transparent 3D layers. `final_figures.png` and `final_town.png` are full quality (1146 px, 96 samples, denoised); `c*_preview.png` are the concept layers (512 px, 16 samples). |

Sources (in `art/launch/source/icon/`):
- `render_icon.py`: the Blender (bpy) script for every 3D layer.
- `compose_icon.mjs`: the Node compositor (concepts, finals, review sheet).

## Assets used

- Hero Pumpkin v2, `art/blender/objective/SPK_HeroPumpkin_v2.blend`, in its **Hot** Lit Fuse state (the emissive seams and the inner glow light, through `build_launch_art.pumpkin`).
- Default skins posed on single frames of their real actions, from `art/blender/monsters/<m>/default/SS_<M>_Default.blend` and the `_Anim` actions:
  - Werewolf `Carry` f30, holding the pumpkin at the real carry point (`Config.CARRY_OFFSET`).
  - Witch `HexGust` f6.
  - Vampire `Select` f12.
  - Ghost `Phase` f10.
  - The concepts also use Werewolf Pounce/Idle, Witch HexGust f26, Ghost Idle and Vampire Ready.
- Crooked Suburb kit 2, `art/blender/environment/crooked_suburb/CS_Kit2.blend`: `CS_House_G`, `CS_House_K`, `CS_House_C`, `CS_BellTower2` (town layer; window emissive raised x3 with `kit_emissive_boost`). Concept 2 also uses `CS_PumpkinShrine2`.
- Logo: `assets/ui/lettering/logo_spookside.png`, unchanged.
- Render-only (not game assets): the sky gradient, the painted moon with its faint carved curl, sparkles, amber halo and pools, the floor band, vignette, grain, and (concepts 1 and 3) painted rooftops and a tower.
- The Skeleton is left out. Five figures did not stay clean at 64 px.

## Concepts and critique

| # | Direction | Verdict |
|---|---|---|
| 1 | **The huddle.** The Hot pumpkin big and low in front; the Werewolf, Witch, Ghost and Vampire faces ring it, with the moon behind the witch hat. | Biggest faces and the most "collectible figures" feel. At 64 px it turns into a warm brown cluster: the pumpkin sits low behind the logo, and there is no single graphic shape. The town barely shows. |
| 2 | **The shrine under the moon.** The pumpkin in the town's real Pumpkin Shrine cage, with the moon right behind it, the bell tower and houses behind, and the monsters flanking. | The best place and brand atmosphere, and a strong small read (an orange shape in a white disc). The monsters are small and the Werewolf and Witch are dark, so it says "place" more than "monsters". |
| 3 | **The carry.** The Werewolf holds the pumpkin overhead (the real Carry pose), set against the moon. The Witch, Ghost and Vampire reach in. | **Picked.** The same strong pumpkin-in-moon graphic as 2, plus the game's verb ("keep the pumpkin") and three readable faces. In the concept, the white Ghost on the white moon lost its shape and the town was weak. |
| 4 | **The pumpkin moon.** A giant pumpkin hangs in the sky over the kit town, and the monsters look up at it from the street. | The most poetic, but the monsters are seen from behind and read as mush. It loses every face, and faces are what sell the roster. |

**Why 3:**
- **64 px silhouette:** a saturated orange pumpkin inside a pale disc, with raised arms under it. It is the highest-contrast single shape of the four and still reads at 32 px.
- **Focal clarity:** the pumpkin is the one warm, bright thing, at the optical centre.
- **Brand:** it is the core loop (carry / keep the pumpkin). It has carved-light eyes on four monsters, the moon and the crooked town, and it is cute-creepy rather than horror.

**The one correction pass (concept 3 to final):**
1. The group was tightened inside the 10% margin.
2. The Ghost was moved off the moon onto the dark sky and the bell tower, so it keeps its shape.
3. The painted rooftops were replaced by the real kit town layer.
4. An amber halo was laid over the moon around the pumpkin.
5. The pumpkin's real seam glow was kept. A warm downlight placed just under the held pumpkin cut a hard bright band across its underside, so it was replaced by a soft, unshadowed warm front light.
6. A curl wisp that read as a stray glyph was dropped.
7. The bottom darkening under the logo was lightened.

**Lead review correction (second pass, on the final):**
1. **Moon:** the near-white moon out-shone the pumpkin at 50 and 64 px. It is now a mid lavender (`#858BB3` face, ink edge kept, halo dimmed), clearly darker than the pumpkin's lit side. The concepts keep the bright moon.
2. **Pumpkin glow:** the amber halo was pushed up (an amber glow at 0.95 plus a candle-yellow core and a 0.9 screen bloom). The pumpkin stays in the Hot state, with no red NearPop.
3. **The gap:** the pumpkin is 0.75 studs lower than the carry point and scaled from 1.2 to 1.32. It now rests in the hands and on the Werewolf's head, which closes the gap where the moon showed through as a white bar or "mouth" at small sizes.
4. **Witch rim:** she gets two cool rim lights (a teal area light from behind-left and a moonlight on the hat), so the hat separates from the night at 64 px.

## Icon vs PFP

- **Icon** keeps the logo at 600 px wide, bottom centre, inside the safe area, over a soft dark foot. It is readable at 150 px, roughly readable at 64, and texture at 50 and below. Roblox shows the game name next to the icon anyway, so the art carries the small sizes.
- **PFP drops the text.**
  - At 40 to 64 px in a circle, the logo would be an illegible white smear taking about a quarter of the circle.
  - TikTok, Discord and Roblox groups all print the account name beside the avatar.
  - The freed space goes to a closer framing: the pumpkin, the moon and all four faces sit inside the inscribed circle (see `review/pfp_safe_area.png`).

## Known weak spots (honest)

- **Witch.** Even with the added rim, her robe stays dark teal on the night. At 64 px the hat now separates, but the robe still merges with the ground.
- **Werewolf face.** The pumpkin now sits right on its head, so the face is under it and partly shadowed, brown on dark. It is the weakest face of the four. This is the price of closing the moon gap.
- **Brightest value.** The pumpkin is now the warmest and most saturated shape at every size. The Ghost's white body is still about as bright in value; it is a character, so it was kept.
- **Moon under the halo.** The amber halo warms the middle of the moon, so it reads as a lavender-to-amber disc rather than a clean cool moon. That is deliberate (it frames the pumpkin), but it is less "moonlit" than the concepts.
- **Logo at small size.** It is legible at 150 px and degrades below 64, which is expected for a wordmark. Roblox also overlays nothing on the icon, so this is acceptable.
- **Vampire edge.** The Vampire's right arm touches the edge of the 10% margin; Roblox's corner rounding does not reach it.
- **Single action frames.** Each pose is a single frame of a real action, not a pose authored for key art. The Witch's HexGust hand and the Vampire's Select pose are a little stiff.
- **Not painted over.** It is a 3D render composite. An artist paint-over (rim accents, a warmer key on the Werewolf's face) would lift it further.
- **Concept quality.** The concept images use 16-sample preview layers, which are noisy at 1024. Only the final was rendered at full quality.

## Rebuild

```
PY=<bpy venv python>                       # pip bpy 5.2; Cycles CPU only (EEVEE crashes without a GPU)
PYTHONDONTWRITEBYTECODE=1 $PY art/launch/source/icon/render_icon.py concepts --preview   # concept layers (~1 min)
PYTHONDONTWRITEBYTECODE=1 $PY art/launch/source/icon/render_icon.py finals               # final layers (~8 min on 2 threads)
node art/launch/source/icon/compose_icon.mjs concepts --preview
node art/launch/source/icon/compose_icon.mjs final review
```

- `PYTHONDONTWRITEBYTECODE=1` keeps `tools/blender/__pycache__` untouched.
- The compositor needs Playwright Chromium (through `art/launch/source/lib/render.mjs`) and ImageMagick `convert`, used for the downscales, circle and rounded crops, and nearest-neighbour blow-ups.
