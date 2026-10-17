"""Gargoyle review renders (background Blender only; never saves the blend).

  blender -b --factory-startup --python tools/blender/gargoyle/review_gargoyle.py -- blockout
  blender -b --factory-startup --python tools/blender/gargoyle/review_gargoyle.py -- final

blockout: opens art/blender/monsters/gargoyle/explore/SS_Gargoyle_Blockout.blend, writes docs/art/gargoyle/review/blockout/.
final:    opens art/blender/monsters/gargoyle/default/SS_Gargoyle_Mesh.blend (textured), writes
          docs/art/gargoyle/review/final/.
Both write: silhouettes_64px.png (+ _x4, + silhouettes_big.png) in the polish_review `sil` method (Ghost, Werewolf,
Witch, Skeleton, Vampire, Gargoyle), the family shelf (shelf_textured.png night, shelf_textured_studio.png; the
review_final.py camera), silhouette_views.png, shaded_front / _34 / _side / _back.png, Hero Pumpkin carry_front /
_side / _34.png with the gap written on the image (gap measured with the monster at the origin, arms down; the carry
shots swing the arms up with a bone-free rotation, see blockout_gargoyle.arm_pose_point), and contact_sheet.png.
final also writes head_compare.png (Werewolf, Vampire and Gargoyle heads at one camera size).
Helpers come from tools/blender/vampire (review_vampire, review_vampire_r5.load_ref), never rewritten here.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
MODE = argv[0] if argv else "blockout"
sys.argv = [sys.argv[0]]  # keep review_vampire_r5's module-level argv parse neutral
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
sys.path.insert(0, HERE)
import blockout_gargoyle as bg  # noqa: E402
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

BLEND_BLOCKOUT = os.path.join(REPO, "art", "blender", "monsters", "gargoyle", "explore", "SS_Gargoyle_Blockout.blend")
BLEND_FINAL = os.path.join(REPO, "art", "blender", "monsters", "gargoyle", "default", "SS_Gargoyle_Mesh.blend")
PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]
CARRY = rv.CARRY
RADIUS = 1.25
scene = None
OUT = ""
SHADE = "MATERIAL"  # "TEXTURE" for the final


def world_verts(root):
    bpy.context.view_layer.update()
    return [c.matrix_world @ v.co for c in root.children for v in c.data.vertices]


def clear_labels():
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)


def dark_label(text, x, z, size, rot_z=0.0):
    ob = rv.label(text, x, z=z, size=size)
    ob.rotation_euler = (math.radians(90), 0, math.radians(rot_z))
    ob.data.materials.append(rv.flat_mat("M_Label_Ink", "#1A1522"))
    return ob


def place(roots, order, spacing, yaw=0.0):
    n = len(order)
    for i, name in enumerate(order):
        roots[name].location = ((i - (n - 1) / 2) * spacing, 0, 0)
        roots[name].rotation_euler = (0, 0, math.radians(yaw))
        rv.show(roots[name], True)
    return n * spacing


def measure(root, name):
    vs = world_verts(root)
    lo_z, hi_z = min(v.z for v in vs), max(v.z for v in vs)
    near, where = min(((v - CARRY).length, v) for v in vs)
    tris = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in root.children)
    print(
        f"MEASURE {name} total {hi_z - lo_z:.2f} top {hi_z:.2f} width {max(v.x for v in vs) - min(v.x for v in vs):.2f} "
        f"front {min(v.y for v in vs):.2f} tris {tris} carryGap {near - RADIUS:.2f} "
        f"nearest ({where.x:.2f},{where.y:.2f},{where.z:.2f})"
    )
    return near - RADIUS, where


def place_pumpkin():
    """Append the real Hero Pumpkin, scale it to radius 1.25 and centre it on the carry point."""
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    objs = [o for o in dst.objects if o is not None]
    for o in objs:
        scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    meshes = [o for o in objs if o.type == "MESH"]
    for o in objs:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    body = next(o for o in meshes if o.name.endswith("_Body"))
    vs = [body.matrix_world @ v.co for v in body.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    r = (hi.x - lo.x) / 2
    centre = (lo + hi) / 2
    k = RADIUS / r
    root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
    scene.collection.objects.link(root)
    root.location = CARRY
    root.scale = (k, k, k)
    for o in meshes:
        if o.parent is None or o.parent not in meshes:
            world = o.matrix_world.copy()
            o.parent = root
            o.matrix_parent_inverse = Matrix.Identity(4)
            o.matrix_basis = Matrix.Translation(-centre) @ world
    bpy.context.view_layer.update()
    return root, meshes


def pumpkin_visible(meshes, on):
    for o in meshes:
        o.hide_render = o.hide_viewport = not on


def final_root():
    body = bpy.data.objects["SS_Gargoyle_Default_Body"]
    eyes = bpy.data.objects["SS_Gargoyle_Default_Eyes"]
    root = bpy.data.objects.new("GARG_ROOT", None)
    scene.collection.objects.link(root)
    for o in (body, eyes):
        o.parent = root
    return root


def final_carry_root(root):
    """The carry-check copy: the arm vertex groups swung up (bone-free), eyes shared."""
    body = bpy.data.objects["SS_Gargoyle_Default_Body"]
    me = body.data.copy()
    names = {vg.index: vg.name for vg in body.vertex_groups}
    for v in me.vertices:
        if not v.groups:
            continue
        g = max(v.groups, key=lambda e: e.weight)
        nm = names[g.group]
        if "arm" in nm:
            v.co = bg.arm_pose_point(v.co, 1 if nm.endswith("+") else -1)
    cr = bpy.data.objects.new("GARG_CARRY_ROOT", None)
    scene.collection.objects.link(cr)
    bo = bpy.data.objects.new("GARG_CARRY_Body", me)
    scene.collection.objects.link(bo)
    bo.parent = cr
    eo = bpy.data.objects["SS_Gargoyle_Default_Eyes"].copy()
    scene.collection.objects.link(eo)
    eo.parent = cr
    return cr


def textured():
    scene.display.shading.color_type = SHADE


# ---------------------------------------------------------------------------------------------------------------


def run(g, carry_root):
    rv.show(g, True)
    rv.show(carry_root, False)
    g.location = (0, 0, 0)
    g.rotation_euler = (0, 0, 0)
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    gap, where = measure(g, "Gargoyle")
    order = NAMES + ["Gargoyle"]
    allr = dict(refs)
    allr["Gargoyle"] = g

    # ---- 64 px silhouette lineup (polish_review `sil` method, six figures) ----
    width = place(allr, order, 6.2)
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width + 3.0)
    w64 = int(round((width + 3.0) * 64 / 6.6))
    rv.setup(w64, int(round(w64 * 80 / 256)), "silhouette")
    p = os.path.join(OUT, "silhouettes_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "silhouettes_64px_x4.png"), 4)
    for i, name in enumerate(order):
        rv.label(name, (i - (len(order) - 1) / 2) * 6.2, z=-1.0, size=0.5)
    rv.setup(2160, 675, "silhouette")
    rv.render(os.path.join(OUT, "silhouettes_big.png"))
    clear_labels()

    # ---- family shelf: the review_final.py camera, scale and lighting ----
    place(allr, order, 6.2, yaw=-20)
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width + 3.0)
    for tag, mode in (("shelf_textured", "night"), ("shelf_textured_studio", "studio")):
        rv.setup(2400, 700, mode)
        scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.join(OUT, tag + ".png"))

    # ---- head close-ups at one camera size (final only) ----
    if MODE == "final":
        crops = []
        for name, obj, zc in (
            ("Werewolf", refs["Werewolf"], 4.0),
            ("Vampire", refs["Vampire"], 5.1),
            ("Gargoyle", g, 4.3),
        ):
            for r in list(allr.values()):
                r.location = (0, 0, 0)
                r.rotation_euler = (0, 0, 0)
                rv.show(r, r is obj)
            rv.camera((0, -60, zc), (0, 0, zc), ortho=4.6)
            rv.setup(700, 700, "night")
            scene.display.shading.color_type = "TEXTURE"
            pp = os.path.join(OUT, f"_h_{name}.png")
            rv.render(pp)
            crops.append(pp)
        rv.tile(crops, os.path.join(OUT, "head_compare.png"), 3)
        for pp in crops:
            os.remove(pp)

    # ---- the gargoyle alone: silhouette views and shaded views ----
    for m in NAMES:
        rv.show(refs[m], False)
    rv.show(g, True)
    g.location = (0, 0, 0)
    sil = []
    for tag, yaw in (("front", 0), ("34", -35), ("side", -90), ("back", 180)):
        g.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.2), (0, 0, 3.2), ortho=8.8)
        rv.setup(520, 640, "silhouette")
        pp = os.path.join(OUT, f"_sil_{tag}.png")
        rv.render(pp)
        sil.append(pp)
    rv.tile(sil, os.path.join(OUT, "silhouette_views.png"), 4)
    for pp in sil:
        os.remove(pp)
    tiles = []
    for tag, yaw in (("shaded_front", 0), ("shaded_34", -35), ("shaded_side", -90), ("shaded_back", 180)):
        g.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.3), (0, 0, 3.3), ortho=9.0)
        rv.setup(700, 860, "shaded")
        scene.display.shading.color_type = SHADE
        pp = os.path.join(OUT, f"{tag}.png")
        rv.render(pp)
        tiles.append(pp)

    # ---- Hero Pumpkin carry: the real pumpkin at rv.CARRY, radius 1.25, gap printed ----
    rv.show(g, False)
    rv.show(carry_root, True)
    carry_root.location = (0, 0, 0)
    carry_root.rotation_euler = (0, 0, 0)
    proot, pmeshes = place_pumpkin()
    cgap, cwhere = measure(carry_root, "Gargoyle arms-up")
    note = (
        f"carry gap {gap:.2f} studs (rule >= 0.50), measured at rest   arms-up check pose gap {cgap:.2f}"
    )
    print("CARRY", note)
    for tag, cam, rot in (
        ("carry_front", (0, -60, 5.4), 0),
        ("carry_side", (60, 0, 5.4), 90),
        ("carry_34", (34, -50, 5.4), 34),
    ):
        rv.camera(cam, (0, 0, 5.4), ortho=13.6)
        rv.setup(700, 860, "night")
        scene.display.shading.color_type = SHADE
        lb = dark_label(note, 0, -0.9, 0.3, rot)
        pp = os.path.join(OUT, f"{tag}.png")
        rv.render(pp)
        bpy.data.objects.remove(lb, do_unlink=True)
        tiles.append(pp)
    pumpkin_visible(pmeshes, False)
    rv.show(carry_root, False)
    rv.show(g, True)
    g.rotation_euler = (0, 0, 0)

    # ---- contact sheet: shaded 4, carry 3, silhouette front ----
    rv.camera((0, -60, 3.3), (0, 0, 3.3), ortho=9.0)
    rv.setup(700, 860, "silhouette")
    pp = os.path.join(OUT, "_sil_front_sheet.png")
    rv.render(pp)
    tiles.append(pp)
    rv.tile(tiles, os.path.join(OUT, "contact_sheet.png"), 4)
    os.remove(pp)


def main():
    global scene, OUT, SHADE
    rv.require_background()
    if MODE == "blockout":
        OUT = os.path.join(REPO, "docs", "art", "gargoyle", "review", "blockout")
        bpy.ops.wm.open_mainfile(filepath=BLEND_BLOCKOUT)
        scene = bpy.context.scene
        g = next(o for o in bpy.data.objects if o.name == "SS_Gargoyle_A_Perch")
        carry_root = bg.build_blockout(carry=True, name="SS_Gargoyle_A_Carry")
    elif MODE == "final":
        OUT = os.path.join(REPO, "docs", "art", "gargoyle", "review", "final")
        SHADE = "TEXTURE"
        bpy.ops.wm.open_mainfile(filepath=BLEND_FINAL)
        scene = bpy.context.scene
        g = final_root()
        carry_root = final_carry_root(g)
    else:
        raise SystemExit(f"unknown mode {MODE}")
    os.makedirs(OUT, exist_ok=True)
    run(g, carry_root)


if __name__ == "__main__":
    main()
