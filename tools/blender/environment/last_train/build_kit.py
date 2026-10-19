"""Last Train environment kit. Background Blender only:

  blender -b --factory-startup --python tools/blender/environment/last_train/build_kit.py
  blender -b --factory-startup --python tools/blender/environment/last_train/build_kit.py -- --only core --no-save --no-review

Builds the kit on one painted-gradient atlas (lt_common.py, sharing the Crooked Suburb pass-2
machinery): core pieces (lt_core.py: depots, platforms, buildings, the turntable, engine, tender and
signal gantry, spawn pods) and tiered dressing (lt_dressing.py). Writes:
  art/blender/environment/last_train/LT_Kit.blend            (source, LFS)
  art/textures/environment/last_train/LT_Kit_*.png            (atlas, LFS)
  art/export/environment/last_train/<asset>.fbx               (gitignored)
  art/export/environment/last_train/LT_Kit_Pack_NoMat.fbx     (every asset but the atlas carrier,
                                                               no material: one 3D Importer row)
  docs/art/last_train/review/*.png                            (review renders, LFS)
  assets/environment/last_train/manifest.json                 (validation, tiers, import data)
Then `node tools/blender/environment/last_train/kit-manifest.mjs` regenerates the map's Kit.luau.
"""

import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import lt_common as L  # noqa: E402
import validate_skin  # noqa: E402
from lt_common import C  # noqa: E402


def args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    only = None
    if "--only" in argv:
        only = set(argv[argv.index("--only") + 1].split(","))
    return only, "--no-save" in argv, "--no-review" in argv


def main():
    if not bpy.app.background:
        raise SystemExit("build_kit.py: run in background Blender only (blender -b --factory-startup)")
    only, no_save, no_review = args()
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    color, rough, emit = C.build_atlas()
    mat = C.kit_material(
        C.save_image("LT_Kit_Color", color, True),
        C.save_image("LT_Kit_Roughness", rough, False),
        C.save_image("LT_Kit_Emissive", emit, True),
    )
    import lt_core
    import lt_dressing

    groups = {"core": lt_core.build_core, "dressing": lt_dressing.build_dressing}
    assets, built = [], {}
    for gname, fn in groups.items():
        if only and gname not in only:
            continue
        group = fn()
        built[gname] = [a.name for a in group]
        assets += group
    report, objects, by_name = [], {}, {}
    for asset in assets:
        obj = C.finalize(asset, mat)
        entry = C.validate(obj, asset, validate_skin.inward_islands)
        entry["role"] = asset.role
        entry["tier"] = asset.tier
        entry["note"] = asset.note
        if asset.pivot == "ground":
            # Ground pieces dip below z 0 on purpose (gameplay collision stays the flat floor).
            entry["problems"] = [p for p in entry["problems"] if not p.startswith("base at z")]
            entry["result"] = "PASS" if not entry["problems"] else "FAIL"
        report.append(entry)
        objects[asset.name] = obj
        by_name[asset.name] = asset
        C.export_fbx([obj], asset.name + ".fbx")
        print(f"LT {entry['result']} {asset.name}: {entry['triangles']} tris, {entry['sizeStuds']} studs {entry['problems']}")
    if not only:
        # Import route: LT_Puddle.fbx carries the material (the 3D Importer uploads the three atlas
        # maps once); every other mesh comes in through one material-free pack (UVs kept) and gets
        # the shared SurfaceAppearance LT_KitAtlas in Studio (owner step, docs/maps/LAST_TRAIN.md).
        carrier = "LT_Puddle"
        rest = [o for n, o in objects.items() if n != carrier]
        for o in rest:
            o.data.materials.clear()
        C.export_fbx(rest, "LT_Kit_Pack_NoMat.fbx")
        for o in rest:
            o.data.materials.append(mat)

    if not no_review:
        import lt_review

        C.setup_render_scene()
        lt_review.render_all(objects)

    failed = [e["name"] for e in report if e["result"] != "PASS"]
    total = sum(e["triangles"] for e in report)
    print(f"LT DONE {len(report)} assets, {total} tris, {len(failed)} failed: {failed}")
    if no_save or only:
        return
    os.makedirs(os.path.dirname(L.BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=L.BLEND)
    os.makedirs(os.path.dirname(L.MANIFEST), exist_ok=True)
    tiers = {"LOW": [], "MEDIUM": [], "HIGH": []}
    for e in report:
        if e["role"] == "dressing":
            tiers[e["tier"]].append(e["name"])
    with open(L.MANIFEST, "w", encoding="utf-8") as fh:
        json.dump(
            {
                "kit": "last_train",
                "pass": 1,
                "source": os.path.relpath(L.BLEND, L.REPO).replace("\\", "/"),
                "builder": "tools/blender/environment/last_train/build_kit.py",
                "material": {
                    "name": "M_LT_Kit",
                    "atlas": C.ATLAS,
                    "grid": C.GRID,
                    "color": "art/textures/environment/last_train/LT_Kit_Color.png",
                    "roughness": "art/textures/environment/last_train/LT_Kit_Roughness.png",
                    "emissive": "art/textures/environment/last_train/LT_Kit_Emissive.png",
                    "swatches": [s[0] for s in L.SWATCHES],
                },
                "groups": built,
                # LOW drops only dressing: every core piece (collision, objective, team and landmark
                # readability) is always built. Dressing tiers are cumulative from LOW upward.
                "quality": {
                    "core": "always built at every quality level",
                    "LOW": "core + dressing tier LOW",
                    "MEDIUM": "core + dressing tiers LOW and MEDIUM",
                    "HIGH": "core + dressing tiers LOW, MEDIUM and HIGH",
                    "tiers": tiers,
                },
                "assets": report,
            },
            fh,
            indent=2,
        )


if __name__ == "__main__":
    main()
