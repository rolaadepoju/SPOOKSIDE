# Coin finishes (nine monster skins, `<monster>_skin_alt`)

Status: AUTHORED and verified in background Blender only. NOT uploaded; no asset ids; no Studio check yet. Review sheet: `COIN_FINISHES_SHEET.png` (night look, default left / finish right per monster, 3/4 above back) and `COIN_FINISHES_SHEET_STUDIO.png` (neutral light).

| Monster | Finish | Folder |
|---|---|---|
| werewolf | Rainwalker | `docs/art/werewolf/skins/` |
| witch | Tea & Ink | `docs/art/witch/skins/` |
| ghost | Moonwash | `docs/art/ghost/skins/` |
| skeleton | Aged Ivory (kintsugi) | `docs/art/skeleton/skins/` |
| mummy | Tea-Stained Linen | `docs/art/mummy/skins/` |
| patchwork | Sunday Stitch | `docs/art/patchwork/skins/` |
| scarecrow | Blue Harvest | `docs/art/scarecrow/skins/` |
| gargoyle | Mossed Slate | `docs/art/gargoyle/skins/` |
| slime | Blackberry | `docs/art/slime/skins/` |

Vampire already ships Velvet Moth (`docs/art/vampire/skins/README.md`), whose method these reuse.

## Tools

- `tools/blender/skins/`: `build_finish.py` (build), `finish_defs.py` (palettes), `finish_details.py` (motifs), `finish_lib.py` / `finish_core.py` (maths, bake), `render_finish.py`, `contact_sheet.py`, `validate_finish.sh` + `mesh_hash_cli.py` (proof), `analyze.py` (default palette), `run_all.sh`.
- `tools/skins/build-finish-templates.mjs`: after the owner uploads the 18 PNGs, turns a `{pngFileName: assetId}` map into `assets/skins/SS_<M>_Skin_Alt_FBX.rbxmx` (default template with only the body ColorMap/RoughnessMap swapped and TexturePack dropped, like `SS_Vampire_Skin_Alt_FBX`). `--check` validates; refuses missing/zero/duplicate ids.
- Upload list: `assets/skin_manifests/coin_finishes_upload.json`.

## Upload checklist (the owner, under RolaWorks)

1. Upload each PNG in the manifest as an Image (Color then Roughness).
2. Write `{ "SS_Werewolf_Skin_Alt_Color.png": "<id>", ... }` to a map file.
3. `node tools/skins/build-finish-templates.mjs map.json` (add `--out <dir>` to preview), then mount the templates and run the Studio checks (SkinValidator, night read, carry glow).
4. The catalog entries stay PLANNED until then.

## Open items

- Studio import and night/pumpkin-glow reads are not done; renders are Blender approximations.
- Skeleton, Mummy and Ghost were strengthened after the lead art review; re-check them in Studio at gameplay distance.
- Roblox PBR here is colour plus roughness only, so wet/gloss reads through roughness, not metalness.
