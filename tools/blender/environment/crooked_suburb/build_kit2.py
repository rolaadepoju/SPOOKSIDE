"""Crooked Suburb environment kit, pass 2 (art pass). Background Blender only:

  blender -b --factory-startup --python tools/blender/environment/crooked_suburb/build_kit2.py
  blender -b --factory-startup --python tools/blender/environment/crooked_suburb/build_kit2.py -- --only houses --no-save
  blender -b --factory-startup --python tools/blender/environment/crooked_suburb/build_kit2.py -- --patch CS_Path_Dirt,CS_Ground_A

Builds the pass-2 kit on the CS_Kit2 atlas (kit2_common.py): house variants (kit2_houses.py),
hero upgrades, ground art, district dressing and the woods (kit2_world.py). Writes:
  art/blender/environment/crooked_suburb/CS_Kit2.blend            (source, LFS)
  art/textures/environment/crooked_suburb/CS_Kit2_*.png            (atlas, LFS)
  art/export/environment/crooked_suburb/pass2/<asset>.fbx          (gitignored)
  art/export/environment/crooked_suburb/pass2/CS_Kit2_Pack_NoMat.fbx  (every asset but the atlas
                                                                    carrier CS_Puddle, no material:
                                                                    one 3D Importer row)
  art/export/environment/crooked_suburb/pass2/CS_Kit2_Patch_NoMat.fbx (--patch A,B: re-import set)
  art/renders/environment/crooked_suburb/pass2/*.png               (review renders, LFS)
  assets/environment/crooked_suburb/manifest2.json                 (validation + import data)
"""

import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.abspath(os.path.join(HERE, "..", "..")))

import validate_skin  # noqa: E402
import kit2_common as C  # noqa: E402
import kit2_houses  # noqa: E402


def args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    only = None
    if "--only" in argv:
        only = set(argv[argv.index("--only") + 1].split(","))
    patch = None
    if "--patch" in argv:  # a material-free pack of just these assets (re-import after a change)
        patch = argv[argv.index("--patch") + 1].split(",")
    return only, "--no-save" in argv, patch


def groups():
    def world(fn):
        def run():
            import kit2_world

            return getattr(kit2_world, fn)()

        return run

    return {
        "houses": kit2_houses.build_houses,
        "heroes": world("build_heroes"),
        "ground": world("build_ground"),
        "dressing": world("build_dressing"),
        "woods": world("build_woods"),
    }


def main():
    if not bpy.app.background:
        raise SystemExit("build_kit2.py: run in background Blender only (blender -b --factory-startup)")
    only, no_save, patch = args()
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    color, rough, emit = C.build_atlas()
    mat = C.kit_material(
        C.save_image("CS_Kit2_Color", color, True),
        C.save_image("CS_Kit2_Roughness", rough, False),
        C.save_image("CS_Kit2_Emissive", emit, True),
    )
    assets = []
    built = {}
    for gname, fn in groups().items():
        if only and gname not in only:
            continue
        group = fn()
        built[gname] = [a.name for a in group]
        assets += group
    report, objects = [], {}
    for asset in assets:
        obj = C.finalize(asset, mat)
        entry = C.validate(obj, asset, validate_skin.inward_islands)
        report.append(entry)
        objects[asset.name] = obj
        C.export_fbx([obj], asset.name + ".fbx")
        print(f"KIT2 {entry['result']} {asset.name}: {entry['triangles']} tris, {entry['sizeStuds']} studs {entry['problems']}")
    if not only:
        # Import route (docs/art/environment/crooked-suburb-kit.md): CS_Puddle.fbx carries the
        # material, so the 3D Importer uploads the three atlas maps once; every other mesh comes in
        # through one material-free pack (UVs kept) and gets the shared SurfaceAppearance in Studio.
        carrier = "CS_Puddle"
        rest = [o for n, o in objects.items() if n != carrier]
        for o in rest:
            o.data.materials.clear()
        C.export_fbx(rest, "CS_Kit2_Pack_NoMat.fbx")
        for o in rest:
            o.data.materials.append(mat)
        if patch:
            picked = [objects[n] for n in patch]
            for o in picked:
                o.data.materials.clear()
            C.export_fbx(picked, "CS_Kit2_Patch_NoMat.fbx")
            for o in picked:
                o.data.materials.append(mat)

    import kit2_review

    C.setup_render_scene()
    kit2_review.render_all(objects, built)

    failed = [e["name"] for e in report if e["result"] != "PASS"]
    print(f"KIT2 DONE {len(report)} assets, {len(failed)} failed: {failed}")
    if no_save or only:
        return
    os.makedirs(os.path.dirname(C.BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=C.BLEND)
    with open(C.MANIFEST, "w", encoding="utf-8") as fh:
        json.dump(
            {
                "kit": "crooked_suburb",
                "pass": 2,
                "source": os.path.relpath(C.BLEND, C.REPO).replace("\\", "/"),
                "builder": "tools/blender/environment/crooked_suburb/build_kit2.py",
                "material": {
                    "name": "M_CS_Kit2",
                    "atlas": C.ATLAS,
                    "grid": C.GRID,
                    "color": "art/textures/environment/crooked_suburb/CS_Kit2_Color.png",
                    "roughness": "art/textures/environment/crooked_suburb/CS_Kit2_Roughness.png",
                    "emissive": "art/textures/environment/crooked_suburb/CS_Kit2_Emissive.png",
                    "swatches": [s[0] for s in C.SWATCHES],
                },
                "groups": built,
                "assets": report,
            },
            fh,
            indent=2,
        )


if __name__ == "__main__":
    main()
