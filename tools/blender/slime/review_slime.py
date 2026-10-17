"""Slime blockout review renders (background Blender only, never saves the blend).

  blender -b --factory-startup --python tools/blender/slime/review_slime.py -- concept
  blender -b --factory-startup --python tools/blender/slime/review_slime.py -- blockout <VariantName>

Opens art/blender/monsters/slime/explore/SS_Slime_Blockout.blend and writes to docs/art/slime/review/blockout/:
  concept   concept_silhouettes.png  the Ghost (shipped, read only) and the three options as flat black shapes,
                                     front and side, plus concept_64px_x4.png (front row at about 64 px)
  blockout  silhouettes_64px.png / _x4   Ghost, Werewolf, Witch, Skeleton, Vampire, Slime (polish_review sil method)
            silhouettes_big.png
            family_shelf.png / family_shelf_studio.png   review_final.py camera, scale and lighting
            shaded_front/34/side/back.png, views.png
            carry_front/side/34/back34_high.png (the real Hero Pumpkin v2 at rv.CARRY, gap printed), carry.png
            contact_sheet.png
Reuses the Vampire review helpers (tools/blender/vampire): rv.setup/camera/render/tile/upscale_nearest/label and
review_vampire_r5.load_ref for the shipped monsters at rest with their textures.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
MODE = argv[0] if argv else "blockout"
CHOSEN = argv[1] if len(argv) > 1 else "D_MeltLean"
sys.argv = [sys.argv[0], "--", "final"]
sys.path.insert(0, HERE)
import blockout_slime as bo  # noqa: E402
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

BLEND_IN = os.path.join(REPO, "art", "blender", "monsters", "slime", "explore", "SS_Slime_Blockout.blend")
PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
FINAL = MODE == "final"
if FINAL:
    BLEND_IN = os.path.join(REPO, "art", "blender", "monsters", "slime", "default", "SS_Slime_Mesh.blend")
    CHOSEN = "Final"
OUT = os.path.join(REPO, "docs", "art", "slime", "review", "final" if FINAL else "blockout")
NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]
VARIANTS = ["Final"] if FINAL else ["A_MeltScoop", "B_BreakingWave", "C_SlumpedStack", "D_MeltLean"]


def vis(all_roots, shown):
    for r in all_roots:
        for c in [r] + list(r.children_recursive):
            c.hide_render = c.hide_viewport = r not in shown


def clear_labels():
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)


def world_verts(root):
    return [c.matrix_world @ v.co for c in root.children if c.type == "MESH" for v in c.data.vertices]


def load_pumpkin():
    """The real Hero Pumpkin v2 (read only), scaled to radius 1.25, its body centre at rv.CARRY."""
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = [n for n in src.objects]
        dst.materials = list(src.materials)
    root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
    bpy.context.scene.collection.objects.link(root)
    meshes = []
    for o in dst.objects:
        if o is None or o.type != "MESH":
            continue
        bpy.context.scene.collection.objects.link(o)
        o.name = "PREVIEW_" + o.name
        o.parent = root
        meshes.append(o)
    body = next(o for o in meshes if o.name.endswith("Body"))
    xs = [body.matrix_world @ v.co for v in body.data.vertices]
    lo = Vector((min(v.x for v in xs), min(v.y for v in xs), min(v.z for v in xs)))
    hi = Vector((max(v.x for v in xs), max(v.y for v in xs), max(v.z for v in xs)))
    radius = max(hi.x - lo.x, hi.y - lo.y) / 2
    s = 1.25 / radius
    centre = (lo + hi) / 2
    root.scale = (s, s, s)
    root.location = rv.CARRY - centre * s
    return root


def carry_arms(slime):
    """Review-only: two thick tapered goo tendrils rise from the shoulders and cup the pumpkin (a stand-in pose)."""
    bm = bmesh.new()
    for s in (1.0, -1.0):
        pts = [(s * 1.9, -0.6, 3.0), (s * 2.75, -0.9, 4.6), (s * 2.7, -1.3, 6.5), (s * 2.0, -1.5, 7.7), (s * 1.0, -1.5, 8.05)]
        bo.chain(bm, pts, 1.0, 0.5, step=0.08)
        bo.ellipsoid(bm, (s * 0.95, -1.5, 8.0), (0.75, 0.65, 0.5), segs=14, rings=8)  # the cupping palm
    me = bpy.data.meshes.new("PREVIEW_carry_arms")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("PREVIEW_carry_arms", me)
    bpy.context.scene.collection.objects.link(ob)
    bo.remesh_goo(ob, 0.09, 6, 10**9)
    mat = bpy.data.materials.new("PREVIEW_arm")
    mat.diffuse_color = (0.05, 0.3, 0.28, 1.0)
    ob.data.materials.append(mat)
    return ob


def lineup(slime):
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    order = NAMES + ["Slime"]
    roots = dict(refs)
    roots["Slime"] = slime
    allr = list(roots.values())
    sp = 5.6
    for i, m in enumerate(order):
        roots[m].location = ((i - (len(order) - 1) / 2) * sp, 0, 0)
        roots[m].rotation_euler = (0, 0, 0)
    vis(allr, set(allr))
    return roots, allr, sp * len(order) + 1.6


def concept():
    """Flat black shapes: the Ghost and the three options, front then side."""
    ghost = rr5.load_ref("Ghost")[0]
    roots = [ghost] + [bpy.data.objects["SS_Slime_" + v] for v in VARIANTS]
    names = ["Ghost (shipped)"] + VARIANTS
    sp = 7.4
    width = sp * len(roots)
    paths = []
    for view, cam in (("front", (0, -60, 3.2)), ("side", (60, 0, 3.2))):
        clear_labels()
        for i, r in enumerate(roots):
            if view == "front":
                r.location = ((i - (len(roots) - 1) / 2) * sp, 0, 0)
                r.rotation_euler = (0, 0, 0)
                rv.label(names[i], r.location.x, z=-1.1, size=0.6)
            else:
                # camera on +X looks toward -X: screen right is +Y, so spread the figures along Y
                r.location = (0, (i - (len(roots) - 1) / 2) * sp, 0)
                r.rotation_euler = (0, 0, 0)
                lb = rv.label(names[i], 0, z=-1.1, size=0.6)
                lb.location = (0, r.location.y, -1.1)
                lb.rotation_euler = (math.radians(90), 0, math.radians(90))
        rv.ground_strip(width if view == "front" else 0.001)
        rv.camera(cam, (0, 0, 3.2), ortho=width)
        rv.setup(2400, int(2400 * 9.6 / width), "silhouette")
        p = os.path.join(OUT, f"_concept_{view}.png")
        rv.render(p)
        paths.append(p)
        for ob in [o for o in bpy.data.objects if o.name == "LBL_Ground"]:
            bpy.data.objects.remove(ob, do_unlink=True)
    rv.tile(paths, os.path.join(OUT, "concept_silhouettes.png"), 1)
    # the front row at phone size: about 64 px per 7 studs
    clear_labels()
    for i, r in enumerate(roots):
        r.location = ((i - (len(roots) - 1) / 2) * sp, 0, 0)
        r.rotation_euler = (0, 0, 0)
    rv.camera((0, -60, 3.2), (0, 0, 3.2), ortho=width)
    w_px = int(width * 64 / 7.0)
    rv.setup(w_px, int(w_px * 9.6 / width), "silhouette")
    p = os.path.join(OUT, "concept_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "concept_64px_x4.png"), 4)
    for p in paths:
        os.remove(p)


def blockout():
    slime = bpy.data.objects["SS_Slime_" + CHOSEN]
    for v in VARIANTS:
        if v != CHOSEN:
            r = bpy.data.objects["SS_Slime_" + v]
            vis([r], set())
    roots, allr, width = lineup(slime)
    order = NAMES + ["Slime"]

    # ---- 64 px silhouettes (polish_review sil method: ortho, 64 px per 7 studs, x4 nearest copy) ----
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=width)
    w_px = int(round(width * 64 / 7.0))
    rv.setup(w_px, int(round(w_px * 8.75 / width)), "silhouette")
    p = os.path.join(OUT, "silhouettes_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "silhouettes_64px_x4.png"), 4)
    for i, m in enumerate(order):
        rv.label(m, roots[m].location.x, z=-0.9, size=0.55)
    rv.setup(2160, int(2160 * 8.75 / width), "silhouette")
    rv.render(os.path.join(OUT, "silhouettes_big.png"))
    clear_labels()

    # ---- family shelf: review_final.py camera, scale and lighting ----
    sp = 5.6
    figs = [roots[m] for m in order]
    for i, r in enumerate(figs):
        r.location = ((i - (len(figs) - 1) / 2) * sp, 0, 0)
        r.rotation_euler = (0, 0, math.radians(-20))
    rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=len(figs) * sp)
    for tag, mode in (("family_shelf", "night"), ("family_shelf_studio", "studio")):
        rv.setup(int(2400 * len(figs) / 5), 700, mode)
        bpy.context.scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.join(OUT, tag + ".png"))

    # ---- shaded views of the Slime alone ----
    vis(allr, {slime})
    slime.location = (0, 0, 0)
    tiles = []
    for tag, yaw in (("front", 0), ("34", -35), ("side", -90), ("back", 180)):
        slime.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.1), (0, 0, 3.1), ortho=8.6)
        rv.setup(700, 860, "shaded")
        bpy.context.scene.display.shading.color_type = "TEXTURE" if FINAL else "MATERIAL"
        p = os.path.join(OUT, f"shaded_{tag}.png")
        rv.render(p)
        tiles.append(p)
    rv.tile(tiles, os.path.join(OUT, "views.png"), 4)

    # ---- Hero Pumpkin carry: the real pumpkin at rv.CARRY, the gap printed on every tile ----
    slime.rotation_euler = (0, 0, 0)
    bpy.context.view_layer.update()
    vs = world_verts(slime)
    near = min((v - rv.CARRY).length for v in vs)
    gap = near - 1.25
    nearest = min(vs, key=lambda v: (v - rv.CARRY).length)
    print(f"CARRYGAP {CHOSEN} nearest {near:.3f} gap {gap:.3f} at ({nearest.x:.2f}, {nearest.y:.2f}, {nearest.z:.2f})")
    pump = load_pumpkin()
    carry_arms(slime)
    carry_tiles = []
    views = (
        ("carry_front", (0, -60, 5.0), 0),
        ("carry_side", (60, 0, 5.0), 90),
        ("carry_34", (34, -50, 5.0), 34),
        ("carry_back34_high", (-38, 42, 28.0), 180 - 42),
        ("carry_front_high", (0, -48, 30.0), 0),
    )
    for tag, cam, rot in views:
        clear_labels()
        lb = rv.label(f"gap to pumpkin {gap:.2f} (rule >= 0.5)", 0, z=-0.9, size=0.42)
        lb.rotation_euler = (math.radians(90), 0, math.radians(rot))
        rv.camera(cam, (0, 0, 4.6), ortho=12.6)
        rv.setup(700, 860, "night")
        bpy.context.scene.display.shading.color_type = "TEXTURE"
        p = os.path.join(OUT, f"{tag}.png")
        rv.render(p)
        carry_tiles.append(p)
    clear_labels()
    rv.tile(carry_tiles[:3], os.path.join(OUT, "carry.png"), 3)
    for o in [o for o in bpy.data.objects if o.name.startswith("PREVIEW_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    rv.tile(tiles + carry_tiles[:2], os.path.join(OUT, "contact_sheet.png"), 3)

    # numbers for the production log
    lo_z = min(v.z for v in vs)
    hi_z = max(v.z for v in vs)
    lo_x, hi_x = min(v.x for v in vs), max(v.x for v in vs)
    lo_y, hi_y = min(v.y for v in vs), max(v.y for v in vs)
    tris = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in slime.children if c.type == "MESH")
    print(
        f"NUMBERS {CHOSEN}: height {hi_z - lo_z:.2f} (z {lo_z:.2f}..{hi_z:.2f}) width {hi_x - lo_x:.2f} "
        f"(x {lo_x:.2f}..{hi_x:.2f}) depth y {lo_y:.2f}..{hi_y:.2f} tris {tris} carry gap {gap:.2f}"
    )
    with open(os.path.join(OUT, "numbers.txt"), "w", encoding="utf-8") as f:
        f.write(
            f"{CHOSEN}\nheight {hi_z - lo_z:.2f} (z {lo_z:.2f}..{hi_z:.2f})\nwidth {hi_x - lo_x:.2f} (x {lo_x:.2f}..{hi_x:.2f})\n"
            f"front {lo_y:.2f} back {hi_y:.2f}\nblockout tris {tris}\ncarry: nearest vertex {near:.2f}, gap {gap:.2f} "
            f"(rule >= 0.5) at ({nearest.x:.2f}, {nearest.y:.2f}, {nearest.z:.2f})\n"
        )


def main():
    rv.require_background()
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    if FINAL:
        root = bpy.data.objects.new("SS_Slime_Final", None)
        bpy.context.scene.collection.objects.link(root)
        for o in list(bpy.data.objects):
            if o is not root and o.parent is None:
                o.parent = root
    for v in VARIANTS:
        r = bpy.data.objects["SS_Slime_" + v]
        r.location = (0, 0, 0)
    if MODE == "concept":
        concept()
    else:
        blockout()


main()
