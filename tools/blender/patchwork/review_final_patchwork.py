"""Patchwork final review renders (background Blender only, never saves).

  blender -b --factory-startup --python tools/blender/patchwork/review_final_patchwork.py [-- <out_dir>]

Opens art/blender/monsters/patchwork/default/SS_Patchwork_Mesh.blend (textured) and the five shipped monsters at rest
(read only) and writes to docs/art/patchwork/review/final/: front/34/side/back, lineup_64px(+x4, big), shelf_night,
shelf_studio, head_compare (Vampire head, Patchwork head, Patchwork cloth+wood area), carry_front/side/34/_views
(real Hero Pumpkin, gap printed), contact_sheet.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
import review_patchwork as rp  # noqa: E402

rv, rr5 = rp.rv, rp.rr5
REPO = rp.REPO
BLEND_IN = os.path.join(REPO, "art", "blender", "monsters", "patchwork", "default", "SS_Patchwork_Mesh.blend")
OUT = os.path.abspath(argv[0]) if argv else os.path.join(REPO, "docs", "art", "patchwork", "review", "final")
CARRY = rp.CARRY
NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]


def main():
    rv.require_background()
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    scene = bpy.context.scene
    patch = bpy.data.objects["SS_Patchwork_Default"]
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    allr = [patch] + list(refs.values())
    patch.location = (0, 0, 0)
    bpy.context.view_layer.update()
    vs = rp.world_verts(patch)
    near = min(vs, key=lambda v: (v - CARRY).length)
    gap = (near - CARRY).length - rp.PUMPKIN_R
    tris = 0
    for c in patch.children:
        c.data.calc_loop_triangles()
        tris += len(c.data.loop_triangles)
    print(f"PATCHWORK tris {tris} carryGap {gap:.2f} nearest ({near.x:.2f},{near.y:.2f},{near.z:.2f})")

    # ---- single views ----
    rp.vis(allr, {patch})
    views = []
    for tag, yaw in (("front", 0), ("34", -35), ("side", -90), ("back", 180)):
        patch.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=9.0)
        rv.setup(700, 860, "night")
        scene.display.shading.color_type = "TEXTURE"
        p = os.path.join(OUT, f"{tag}.png")
        rv.render(p)
        views.append(p)
    rv.tile(views, os.path.join(OUT, "views.png"), 4)

    # ---- 64 px lineup ----
    order = NAMES + ["Patchwork"]
    roots = dict(refs)
    roots["Patchwork"] = patch
    sp = 6.6
    for i, m in enumerate(order):
        roots[m].location = ((i - (len(order) - 1) / 2) * sp, 0, 0)
        roots[m].rotation_euler = (0, 0, 0)
    rp.vis(allr, set(roots.values()))
    width = sp * len(order)
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width + 2)
    px = 64 / 6.6
    rv.setup(int((width + 2) * px), int(11.0 * px * (width + 2) / width), "silhouette")
    p64 = os.path.join(OUT, "lineup_64px.png")
    rv.render(p64)
    rv.upscale_nearest(p64, os.path.join(OUT, "lineup_64px_x4.png"), 4)
    for i, m in enumerate(order):
        rv.label(m, (i - (len(order) - 1) / 2) * sp, z=-1.0, size=0.6)
    rv.ground_strip(width)
    rv.setup(2100, int(2100 * 11.0 / width), "silhouette")
    rv.render(os.path.join(OUT, "lineup_big.png"))
    rp.clear_labels()

    # ---- textured family shelf ----
    for m in order:
        roots[m].rotation_euler = (0, 0, math.radians(-20))
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width)
    for tag, mode in (("shelf_night", "night"), ("shelf_studio", "studio")):
        rv.setup(2400, 700, mode)
        scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.join(OUT, tag + ".png"))

    # ---- material close-up: Vampire head, Patchwork head, Patchwork chest + wood arm ----
    crops = []
    for name, obj, zc, xc, ortho in (("Vampire", refs["Vampire"], 5.1, 0.0, 4.6), ("PatchworkHead", patch, 4.8, 0.3, 4.6), ("PatchworkBody", patch, 2.1, -0.9, 4.6)):
        for r in allr:
            r.location = (0, 0, 0)
            r.rotation_euler = (0, 0, 0)
        rp.vis(allr, {obj})
        rv.camera((xc, -60, zc), (xc, 0, zc), ortho=ortho)
        rv.setup(700, 700, "night")
        scene.display.shading.color_type = "TEXTURE"
        p = os.path.join(OUT, f"_h_{name}.png")
        rv.render(p)
        crops.append(p)
    rv.tile(crops, os.path.join(OUT, "head_compare.png"), 3)
    for p in crops:
        os.remove(p)

    # ---- Hero Pumpkin carry ----
    for r in allr:
        r.location = (0, 0, 0)
        r.rotation_euler = (0, 0, 0)
    rp.vis(allr, {patch})
    pump = rp.load_pumpkin()
    note = f"carry gap {gap:.2f} studs (nearest vertex {near.x:.2f}, {near.y:.2f}, {near.z:.2f})"
    carry = []
    for tag, cam, rot in (("front", (0, -60, 5.0), 0), ("side", (60, 0, 5.0), 90), ("34", (34, -50, 5.0), 34)):
        rv.camera(cam, (0, 0, 5.0), ortho=12.6)
        rv.setup(700, 860, "night")
        scene.display.shading.color_type = "TEXTURE"
        lb = rv.label(note, 0, z=-0.9, size=0.4)
        lb.rotation_euler = (math.radians(90), 0, math.radians(rot))
        p = os.path.join(OUT, f"carry_{tag}.png")
        rv.render(p)
        rp.clear_labels()
        carry.append(p)
    rv.tile(carry, os.path.join(OUT, "carry_views.png"), 3)
    for o in [pump] + list(pump.children):
        bpy.data.objects.remove(o, do_unlink=True)
    rv.tile([views[0], views[1], views[2], views[3], carry[0], carry[2]], os.path.join(OUT, "contact_sheet.png"), 3)
    print("done", OUT)


if __name__ == "__main__":
    main()
