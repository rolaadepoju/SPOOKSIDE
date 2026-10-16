"""M2 quality gate renders (background Blender only, never saves):

  blender -b --factory-startup <vampire.blend> --python tools/blender/vampire/review_final.py -- <out_dir> [prefix]

Loads the four shipped monsters at rest pose WITH their own baked textures (read only), places the textured Vampire
beside them in the Workbench review lighting of the earlier rounds, and writes
  <out>/shelf_textured.png        five monsters, night review lighting
  <out>/shelf_textured_studio.png the same, studio grey lighting
  <out>/head_compare.png          Werewolf, Witch and Vampire head close-ups, one camera size
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = argv[0]
PREFIX = argv[1] if len(argv) > 1 else ""
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton"]


def set_visible(roots, vis):
    for r in roots:
        for c in [r] + list(r.children_recursive):
            c.hide_render = c.hide_viewport = c not in vis_set(vis, r)


def vis_set(vis, r):
    return set([r] + list(r.children_recursive)) if r in vis else set()


def vamp_root():
    root = bpy.data.objects.new("VAMP_ROOT", None)
    bpy.context.scene.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o.parent is None and o is not root and not o.name.startswith(("REF_", "LBL_", "ReviewCam")):
            o.parent = root
    return root


def main():
    os.makedirs(OUT, exist_ok=True)
    scene = bpy.context.scene
    vamp = vamp_root()
    refs, mets = {}, {}
    for m in NAMES:
        refs[m], mets[m] = rr5.load_ref(m)
    order = NAMES + ["Vampire"]
    roots = dict(refs)
    roots["Vampire"] = vamp
    allr = list(roots.values())
    sp = 5.6
    figs = [roots[m] for m in order]
    for i, r in enumerate(figs):
        r.location = ((i - (len(figs) - 1) / 2) * sp, 0, 0)
        r.rotation_euler = (0, 0, math.radians(-20))
    set_visible(allr, set(allr))
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=len(figs) * sp)
    for tag, mode in (("shelf_textured", "night"), ("shelf_textured_studio", "studio")):
        rv.setup(2400, 700, mode)
        scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.join(OUT, PREFIX + tag + ".png"))
    # head close-ups, front, same size
    crops = []
    for name, obj, zc in (("Werewolf", refs["Werewolf"], None), ("Witch", refs["Witch"], None), ("Vampire", vamp, None)):
        for r in allr:
            r.location = (0, 0, 0)
            r.rotation_euler = (0, 0, 0)
        set_visible(allr, {obj})
        if name == "Vampire":
            zc = 5.1
        elif name == "Witch":
            zc = 4.3
        else:
            m = mets[name]
            zc = (m["head_min"] + m["head_max"]) / 2
        rv.camera((0, -60, zc), (0, 0, zc), ortho=4.6)
        rv.setup(700, 700, "night")
        scene.display.shading.color_type = "TEXTURE"
        p = os.path.join(OUT, f"_h_{name}.png")
        rv.render(p)
        crops.append(p)
    rv.tile(crops, os.path.join(OUT, PREFIX + "head_compare.png"), 3)
    for p in crops:
        os.remove(p)


main()

