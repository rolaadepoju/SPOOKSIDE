"""Patchwork blockout review renders (background Blender only, never saves the blend).

  blender -b --factory-startup --python tools/blender/patchwork/review_patchwork.py [-- <out_dir>]

Opens art/blender/monsters/patchwork/explore/SS_Patchwork_Blockout.blend, loads the five shipped monsters at rest
with their textures (read only, review_vampire_r5.load_ref) and writes to docs/art/patchwork/review/blockout/:
  silhouette_options.png            A / B / C flat black, front and side
  lineup_64px.png, lineup_64px_x4.png, lineup_big.png   Ghost, Werewolf, Witch, Skeleton, Vampire, Patchwork
  shelf_night.png, shelf_studio.png the review_final.py family shelf (same camera, scale and lighting)
  shaded_front/34/side/back.png, shaded_views.png        review lighting, flat palette colours
  carry_front/side/34.png, carry_views.png               the real Hero Pumpkin at the carry point, gap printed
  contact_sheet.png
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

BLEND_IN = os.path.join(REPO, "art", "blender", "monsters", "patchwork", "explore", "SS_Patchwork_Blockout.blend")
OUT = os.path.abspath(argv[0]) if argv else os.path.join(REPO, "docs", "art", "patchwork", "review", "blockout")
PUMPKIN_BLEND = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]
CARRY = rv.CARRY
PUMPKIN_R = 1.25


def vis(roots, shown):
    for r in roots:
        for c in [r] + list(r.children_recursive):
            c.hide_render = c.hide_viewport = r not in shown


def clear_labels():
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)


def world_verts(root):
    return [c.matrix_world @ v.co for c in root.children if c.type == "MESH" for v in c.data.vertices]


def load_pumpkin():
    """The real Hero Pumpkin (read only), scaled to radius 1.25 and centred on the carry point; preview colours."""
    with bpy.data.libraries.load(PUMPKIN_BLEND, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith("SPK_HeroPumpkin")]
    root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
    bpy.context.scene.collection.objects.link(root)
    body_mat = rv.flat_mat("M_Pumpkin_Preview", "#E8741C")
    stem_mat = rv.flat_mat("M_PumpkinStem_Preview", "#4F6B3A")
    objs = [o for o in dst.objects if o is not None]
    for o in objs:
        bpy.context.scene.collection.objects.link(o)
        o.parent = root
        o.data.materials.clear()
        o.data.materials.append(stem_mat if "Stem" in o.name else body_mat)
    body = next(o for o in objs if "Body" in o.name)
    vs = [body.matrix_world @ v.co for v in body.data.vertices]
    cx = (min(v.x for v in vs) + max(v.x for v in vs)) / 2
    cy = (min(v.y for v in vs) + max(v.y for v in vs)) / 2
    cz = (min(v.z for v in vs) + max(v.z for v in vs)) / 2
    r_h = max(math.hypot(v.x - cx, v.y - cy) for v in vs)
    s = PUMPKIN_R / r_h
    for o in objs:
        o.location = (o.location - Vector((cx, cy, cz))) * s
        o.scale = (s, s, s)
    root.location = CARRY
    print(f"PUMPKIN scale {s:.3f} (source radius {r_h:.2f})")
    return root


def main():
    rv.require_background()
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    scene = bpy.context.scene
    sils = {k: bpy.data.objects["SS_Patchwork_Sil_" + k] for k in "ABC"}
    patch = bpy.data.objects["SS_Patchwork_Blockout"]
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    allr = list(sils.values()) + [patch] + list(refs.values())
    vs = world_verts(patch)
    height = max(v.z for v in vs) - min(v.z for v in vs)
    near = min(vs, key=lambda v: (v - CARRY).length)
    gap = (near - CARRY).length - PUMPKIN_R
    tris = 0
    for c in patch.children:
        c.data.calc_loop_triangles()
        tris += len(c.data.loop_triangles)
    print(f"PATCHWORK height {height:.2f} width {max(v.x for v in vs) - min(v.x for v in vs):.2f} tris {tris} carryGap {gap:.2f}")

    # ---- step 1: silhouette options, flat black, front and side ----
    for r in allr:
        r.location = (0, 0, 0)
        r.rotation_euler = (0, 0, 0)
    vis(allr, set(sils.values()))
    for i, k in enumerate("ABC"):
        sils[k].location = ((i - 1) * 8.0, 0, 0)
        rv.label(f"{k}", (i - 1) * 8.0, z=-1.1, size=0.7)
    rv.ground_strip(26)
    rv.camera((0, -80, 3.2), (0, 0, 3.2), ortho=26)
    rv.setup(1800, int(1800 * 10.5 / 26), "silhouette")
    front = os.path.join(OUT, "_sil_front.png")
    rv.render(front)
    clear_labels()
    for i, k in enumerate("ABC"):
        sils[k].location = (0, (i - 1) * 8.0, 0)
    rv.camera((80, 0, 3.2), (0, 0, 3.2), ortho=26)
    side = os.path.join(OUT, "_sil_side.png")
    rv.render(side)
    rv.tile([front, side], os.path.join(OUT, "silhouette_options.png"), 1)
    os.remove(front)
    os.remove(side)
    for ob in [o for o in bpy.data.objects if o.name == "LBL_Ground"]:
        bpy.data.objects.remove(ob, do_unlink=True)

    # ---- step 3: the family lineup at 64 px per figure height (+ x4 nearest) and a big copy ----
    order = NAMES + ["Patchwork"]
    roots = dict(refs)
    roots["Patchwork"] = patch
    sp = 5.6
    for i, m in enumerate(order):
        roots[m].location = ((i - (len(order) - 1) / 2) * sp, 0, 0)
        roots[m].rotation_euler = (0, 0, 0)
    vis(allr, set(roots.values()))
    width = sp * len(order)
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width)
    px = 64 / 6.6
    rv.setup(int(width * px), int(11.0 * px), "silhouette")
    p64 = os.path.join(OUT, "lineup_64px.png")
    rv.render(p64)
    rv.upscale_nearest(p64, os.path.join(OUT, "lineup_64px_x4.png"), 4)
    for i, m in enumerate(order):
        rv.label(m, (i - (len(order) - 1) / 2) * sp, z=-1.0, size=0.6)
    rv.ground_strip(width)
    rv.setup(2100, int(2100 * 11.0 / width), "silhouette")
    rv.render(os.path.join(OUT, "lineup_big.png"))
    clear_labels()

    # ---- step 4: family shelf, the review_final.py camera and lighting ----
    for i, m in enumerate(order):
        roots[m].rotation_euler = (0, 0, math.radians(-20))
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width)
    for tag, mode in (("shelf_night", "night"), ("shelf_studio", "studio")):
        rv.setup(2400, 700, mode)
        scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.join(OUT, tag + ".png"))

    # ---- shaded views of the blockout ----
    vis(allr, {patch})
    patch.location = (0, 0, 0)
    shaded = []
    for tag, yaw in (("front", 0), ("34", -35), ("side", -90), ("back", 180)):
        patch.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=9.0)
        rv.setup(700, 860, "shaded")
        scene.display.shading.color_type = "MATERIAL"
        p = os.path.join(OUT, f"shaded_{tag}.png")
        rv.render(p)
        shaded.append(p)
    rv.tile(shaded, os.path.join(OUT, "shaded_views.png"), 4)

    # ---- Hero Pumpkin carry check with the gap printed ----
    patch.rotation_euler = (0, 0, 0)
    pump = load_pumpkin()
    note = f"carry gap {gap:.2f} studs (nearest vertex {near.x:.2f}, {near.y:.2f}, {near.z:.2f})"
    print("CARRY", note)
    carry = []
    for tag, cam, rot in (("front", (0, -60, 5.0), 0), ("side", (60, 0, 5.0), 90), ("34", (34, -50, 5.0), 34)):
        rv.camera(cam, (0, 0, 5.0), ortho=12.6)
        rv.setup(700, 860, "shaded")
        scene.display.shading.color_type = "MATERIAL"
        lb = rv.label(note, 0, z=-0.9, size=0.4)
        lb.rotation_euler = (math.radians(90), 0, math.radians(rot))
        p = os.path.join(OUT, f"carry_{tag}.png")
        rv.render(p)
        clear_labels()
        carry.append(p)
    rv.tile(carry, os.path.join(OUT, "carry_views.png"), 3)
    for o in [pump] + list(pump.children):
        bpy.data.objects.remove(o, do_unlink=True)

    rv.tile(shaded[:2] + carry[:1] + shaded[2:] + carry[1:2], os.path.join(OUT, "contact_sheet.png"), 3)
    print("done", OUT)


if __name__ == "__main__":
    main()
