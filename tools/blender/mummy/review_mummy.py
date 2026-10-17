"""Mummy review renders (background Blender only, never saves):

  blender -b --factory-startup <mummy.blend> --python tools/blender/mummy/review_mummy.py -- <stage> <out_dir>

stage "blockout": the blend has no UVs or textures, so a quick 1k image is baked from the "Col" vertex paint
  (Cycles emission bake) just for display; the render look is identical to the final one.
stage "final": the real textures in the blend are used.
Writes: lineup_64px.png (+ _x4), lineup_big.png, lineup_side.png, shelf_textured(.png/_studio.png), front/34/side/back,
carry_front/side/34 (gap printed), head_compare.png, contact_sheet.png.
The four shipped monsters and the Vampire come from tools/blender/vampire/review_vampire_r5.load_ref (read only).
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
STAGE, OUT = argv[0], os.path.abspath(argv[1])
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

REPO = rv.REPO
NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]
CARRY = rv.CARRY
PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
scene = bpy.context.scene
os.makedirs(OUT, exist_ok=True)


def quick_texture(ob, size, emissive=False):
    """Display-only texture of the Col vertex paint (blockout stage)."""
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new("q_" + ob.name, size, size, alpha=False)
    mat = bpy.data.materials.new("Q_" + ob.name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_name = "Col"
    nt.links.new(at.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.nodes.active = tex
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.render.bake.margin = 6
    scene.render.bake.use_selected_to_active = False
    bpy.ops.object.bake(type="EMIT")
    final = bpy.data.materials.new("M_Q_" + ob.name)
    final.use_nodes = True
    nt2 = final.node_tree
    t2 = nt2.nodes.new("ShaderNodeTexImage")
    t2.image = img
    b = nt2.nodes["Principled BSDF"]
    nt2.links.new(t2.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.7
    nt2.nodes.active = t2
    ob.data.materials.clear()
    ob.data.materials.append(final)


def mummy_root():
    root = bpy.data.objects.new("MUM_ROOT", None)
    scene.collection.objects.link(root)
    for name in ("SS_Mummy_Default_Body", "SS_Mummy_Default_Eyes"):
        bpy.data.objects[name].parent = root
    return root


def vis(roots, shown):
    for r in roots:
        for c in [r] + list(r.children_recursive):
            c.hide_render = c.hide_viewport = r not in shown


def verts_of(root):
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for c in root.children_recursive:
        if c.type == "MESH":
            out += [c.matrix_world @ v.co for v in c.data.vertices]
    return out


def pumpkin_obj():
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    objs = [o for o in dst.objects if o is not None]
    root = bpy.data.objects.new("PREVIEW_Pumpkin", None)
    scene.collection.objects.link(root)
    for o in objs:
        scene.collection.objects.link(o)
        o.parent = root
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (mn + mx) / 2
    s = 2.5 / (mx.x - mn.x)  # radius about 1.25
    for o in objs:
        o.location -= ctr
    # children keep local offsets; scale and place the empty
    root.scale = (s, s, s)
    root.location = CARRY
    print("PUMPKIN size", [round(v, 2) for v in (mx - mn)], "scale", round(s, 3))
    return root


def main():
    rv.require_background()
    mum = None
    if STAGE == "blockout":
        quick_texture(bpy.data.objects["SS_Mummy_Default_Body"], 1024)
        quick_texture(bpy.data.objects["SS_Mummy_Default_Eyes"], 256)
    mum = mummy_root()
    refs = {m: rr5.load_ref(m)[0] for m in NAMES}
    order = NAMES + ["Mummy"]
    roots = dict(refs)
    roots["Mummy"] = mum
    allr = list(roots.values())
    sp = 6.2
    scene.render.engine = "BLENDER_WORKBENCH"

    def textured():
        scene.display.shading.color_type = "TEXTURE"

    # ---- 64 px lineup, big silhouette lineup ----
    for i, m in enumerate(order):
        roots[m].location = ((i - (len(order) - 1) / 2) * sp, 0, 0)
        roots[m].rotation_euler = (0, 0, 0)
    vis(allr, set(allr))
    width = sp * len(order) + 3
    rv.camera((0, -60, 3.5), (0, 0, 3.5), ortho=width)
    px = 10.0
    wpx = int(width * px)
    rv.setup(wpx, 88, "silhouette")
    p = os.path.join(OUT, "lineup_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "lineup_64px_x4.png"), 4)
    rv.setup(2000, int(2000 * 8.8 / width), "silhouette")
    rv.render(os.path.join(OUT, "lineup_big.png"))
    # side silhouettes (Mummy alone with the Skeleton and Vampire for scale)
    vis(allr, {mum})
    mum.location = (0, 0, 0)
    rv.camera((60, 0, 3.4), (0, 0, 3.4), ortho=9.0)
    rv.setup(900, 800, "silhouette")
    rv.render(os.path.join(OUT, "lineup_side.png"))

    # ---- shelf ----
    for i, m in enumerate(order):
        roots[m].location = ((i - (len(order) - 1) / 2) * sp, 0, 0)
        roots[m].rotation_euler = (0, 0, math.radians(-20))
    vis(allr, set(allr))
    rv.camera((0, -60, 3.5), (0, 0, 3.5), ortho=width)
    for tag, mode in (("shelf_textured", "night"), ("shelf_textured_studio", "studio")):
        rv.setup(2400, 700, mode)
        textured()
        rv.render(os.path.join(OUT, tag + ".png"))

    # ---- mummy views ----
    for r in allr:
        r.location = (0, 0, 0)
        r.rotation_euler = (0, 0, 0)
    vis(allr, {mum})
    tiles = {}
    for tag, yaw in (("front", 0), ("34", -38), ("side", -90), ("back", 180)):
        mum.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=8.4)
        rv.setup(600, 760, "night")
        textured()
        pth = os.path.join(OUT, tag + ".png")
        rv.render(pth)
        tiles[tag] = pth
    mum.rotation_euler = (0, 0, 0)

    # ---- carry ----
    pump = pumpkin_obj()
    bpy.context.view_layer.update()
    gap = min((v - CARRY).length for v in verts_of(mum)) - 1.25
    # pumpkin real surface clearance (nearest mummy vertex to any pumpkin vertex)
    pv = [o.matrix_world @ v.co for o in pump.children_recursive if o.type == "MESH" for v in o.data.vertices]
    mv = verts_of(mum)
    pa, ma = np.array([[p.x, p.y, p.z] for p in pv]), np.array([[m.x, m.y, m.z] for m in mv])
    real = min(float(np.min(np.linalg.norm(ma - q, axis=1))) for q in pa[:: max(1, len(pa) // 400)])
    print(f"CARRYGAP {gap:.3f} (to carry point minus 1.25); real surface gap {real:.3f}")
    for tag, cam, yaw in (("carry_front", (0, -60, 4.6), 0), ("carry_side", (60, 0, 4.6), 0), ("carry_34", (math.sin(math.radians(38)) * 60, -math.cos(math.radians(38)) * 60, 4.6), 0)):
        for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
            bpy.data.objects.remove(o, do_unlink=True)
        lb = rv.label(f"carry gap {gap:.2f} (needs >= 0.5)", 0, z=-0.9, size=0.5)
        if tag == "carry_side":
            lb.rotation_euler = (math.radians(90), 0, math.radians(90))
        elif tag == "carry_34":
            lb.rotation_euler = (math.radians(90), 0, math.radians(38))
        rv.camera(cam, (0, 0, 4.6), ortho=11.6)
        rv.setup(600, 760, "night")
        textured()
        pth = os.path.join(OUT, tag + ".png")
        rv.render(pth)
        tiles[tag] = pth
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    for o in [pump] + list(pump.children):
        o.hide_render = o.hide_viewport = True

    # ---- head compare (Vampire vs Mummy, same camera size) ----
    crops = []
    for name, root, zc in (("Vampire", refs["Vampire"], 5.1), ("Mummy", mum, 4.9)):
        vis(allr, {root})
        rv.camera((0, -60, zc), (0, 0, zc), ortho=4.6)
        rv.setup(700, 700, "night")
        textured()
        pth = os.path.join(OUT, f"_h_{name}.png")
        rv.render(pth)
        crops.append(pth)
    rv.tile(crops, os.path.join(OUT, "head_compare.png"), 2)
    # ---- contact sheet ----
    order_t = ["front", "34", "side", "back", "carry_front", "carry_34", "carry_side"]
    paths = [tiles[k] for k in order_t]
    # 8th tile: mummy head close-up at tile size
    vis(allr, {mum})
    rv.camera((0, -60, 4.7), (0, 0, 4.7), ortho=4.6)
    rv.setup(600, 760, "night")
    textured()
    hp = os.path.join(OUT, "_head_tile.png")
    rv.render(hp)
    paths.append(hp)
    rv.tile(paths, os.path.join(OUT, "contact_sheet.png"), 4)
    for f in os.listdir(OUT):
        if f.startswith("_"):
            os.remove(os.path.join(OUT, f))
    print("REVIEW DONE", OUT)


main()
