"""Scarecrow final render set (background Blender only; never saves the .blend).

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Mesh.blend \
      --python tools/blender/scarecrow/review_final_scarecrow.py -- <out_dir>

front / three_quarter / side / back, 64 px lineup (+x4), textured family shelf (night + studio), material close-up
(Scarecrow head next to the Vampire head, plus a cuff/coat/straw area), Hero Pumpkin carry (front, side, 3/4,
front-high, gap printed), hero_34.png (EEVEE, staged per docs/art/launch-monsters/REFERENCE_PRESENTATION.md) and
contact_sheet.png. Helpers come from tools/blender/vampire (read only).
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
OUT = os.path.abspath(argv[0])
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]
PUMPKIN_BLEND = os.path.join(rv.REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene

MAIN = bpy.data.objects.new("SCARECROW_ROOT", None)
scene.collection.objects.link(MAIN)
for _o in list(bpy.data.objects):
    if _o.name.startswith("SS_Scarecrow_Default"):
        _o.parent = MAIN


def family(root):
    return [root] + list(root.children_recursive)


def show_only(roots, keep):
    keepset = set()
    for r in keep:
        keepset.update(family(r))
    for r in roots:
        for c in family(r):
            c.hide_render = c.hide_viewport = c not in keepset


def place(root, x, yaw=0.0):
    root.location = (x, 0, 0)
    root.rotation_euler = (0, 0, math.radians(yaw))


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


def world_verts(root):
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in root.children_recursive:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        out += [ev.matrix_world @ v.co for v in me.vertices]
        ev.to_mesh_clear()
    return out


def tex_mode():
    scene.display.shading.color_type = "TEXTURE"


def views():
    tiles = []
    for name, yaw in (("front", 0), ("three_quarter", -38), ("side", -90), ("back", 180)):
        place(MAIN, 0, yaw)
        rv.camera((0, -60, 3.5), (0, 0, 3.5), ortho=9.4)
        rv.setup(640, 800, "night")
        tex_mode()
        p = os.path.join(OUT, f"{name}.png")
        rv.render(p)
        tiles.append(p)
    rv.tile(tiles, os.path.join(OUT, "views_textured.png"), 4)
    place(MAIN, 0, 0)


def lineup_and_shelf(refs):
    order = NAMES + ["Scarecrow"]
    roots = dict(refs)
    roots["Scarecrow"] = MAIN
    allr = list(roots.values())
    sp = 5.8
    for i, m in enumerate(order):
        place(roots[m], (i - (len(order) - 1) / 2) * sp)
    show_only(allr, allr)
    width = sp * len(order)
    rv.camera((0, -60, 3.6), (0, 0, 3.6), ortho=width)
    rv.setup(310, 94, "silhouette")  # ~8.9 px per stud: the figures are about 64 px tall
    p = os.path.join(OUT, "silhouettes_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "silhouettes_64px_x4.png"), 4)
    rv.setup(2000, 560, "silhouette")
    rv.render(os.path.join(OUT, "silhouettes_big.png"))
    for m in order:
        roots[m].rotation_euler = (0, 0, math.radians(-20))
    for tag, mode in (("shelf_textured", "night"), ("shelf_textured_studio", "studio")):
        rv.setup(2400, 700, mode)
        tex_mode()
        rv.render(os.path.join(OUT, tag + ".png"))
    for m in order:
        roots[m].rotation_euler = (0, 0, 0)
    return roots


def material_closeup(roots):
    allr = list(roots.values())
    tiles = []
    for r in allr:
        place(r, 0, 0)
    for label, obj, cx, cz, ortho in (
        ("Vampire", roots["Vampire"], 0.0, 5.1, 5.4),
        ("Scarecrow", MAIN, 0.0, 5.65, 5.4),
        ("Scarecrow cuff", MAIN, -1.2, 2.9, 3.4),
        ("Scarecrow crow", MAIN, 2.2, 4.9, 2.6),
    ):
        show_only(allr, [obj])
        rv.camera((cx, -60, cz), (cx, 0, cz), ortho=ortho)
        rv.setup(700, 700, "night")
        tex_mode()
        p = os.path.join(OUT, f"_m_{label.replace(' ', '_')}.png")
        rv.render(p)
        tiles.append(p)
    rv.tile(tiles, os.path.join(OUT, "material_closeup.png"), 4)
    for p in tiles:
        os.remove(p)


def head_compare(roots):
    allr = list(roots.values())
    for r in allr:
        place(r, 0, 0)
    tiles = []
    for name, obj, zc in (("Werewolf", roots["Werewolf"], 4.0), ("Witch", roots["Witch"], 4.6), ("Vampire", roots["Vampire"], 5.1), ("Scarecrow", MAIN, 5.6)):
        show_only(allr, [obj])
        rv.camera((0, -60, zc), (0, 0, zc), ortho=5.4)
        rv.setup(700, 700, "night")
        tex_mode()
        p = os.path.join(OUT, f"_h_{name}.png")
        rv.render(p)
        tiles.append(p)
    rv.tile(tiles, os.path.join(OUT, "head_compare.png"), 4)
    for p in tiles:
        os.remove(p)


def append_pumpkin():
    with bpy.data.libraries.load(PUMPKIN_BLEND, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith("SPK_HeroPumpkin_v2")]
    objs = [o for o in dst.objects if o is not None]
    root = bpy.data.objects.new("PREVIEW_Pumpkin", None)
    scene.collection.objects.link(root)
    for o in objs:
        scene.collection.objects.link(o)
        o.parent = root
    body = next(o for o in objs if o.name.endswith("Body"))
    s = 1.25 / (max(body.dimensions.x, body.dimensions.y) / 2)
    root.scale = (s, s, s)
    root.location = rv.CARRY
    bpy.context.view_layer.update()
    return root


def carry():
    pump = append_pumpkin()
    verts = world_verts(MAIN)
    near = min((v - rv.CARRY).length for v in verts)
    gap = near - 1.25
    pv = world_verts(pump)
    true_gap = min((a - b).length for a in verts for b in pv[:: max(1, len(pv) // 400)])
    print(f"CARRYGAP rule {gap:.3f} (nearest vertex {near:.3f} - 1.25), mesh-to-mesh {true_gap:.3f}")
    paths = []
    for view, yaw in (("front", 0), ("side", -90), ("three_quarter", -38)):
        clear_labels()
        place(MAIN, 0, yaw)
        c = Vector(rv.CARRY)
        ya = math.radians(yaw)
        pump.location = (c.x * math.cos(ya) - c.y * math.sin(ya), c.x * math.sin(ya) + c.y * math.cos(ya), c.z)
        pump.rotation_euler = (0, 0, ya)
        bpy.context.view_layer.update()
        rv.label(f"carry {view}  gap {gap:.2f}", 0, z=-0.95, size=0.45)
        rv.camera((0, -60, 4.4), (0, 0, 4.4), ortho=11.0)
        rv.setup(640, 800, "night")
        tex_mode()
        p = os.path.join(OUT, f"_c_{view}.png")
        rv.render(p)
        paths.append(p)
    clear_labels()
    place(MAIN, 0, 0)
    pump.rotation_euler = (0, 0, 0)
    pump.location = rv.CARRY
    rv.label(f"front-high  gap {gap:.2f}", 0, z=-0.95, size=0.45)
    rv.camera((0, -34, 22), (0, 0, 4.4), ortho=11.0)
    rv.setup(640, 800, "night")
    tex_mode()
    p = os.path.join(OUT, "_c_high.png")
    rv.render(p)
    paths.append(p)
    rv.tile(paths, os.path.join(OUT, "carry_clearance.png"), 4)
    for p in paths:
        os.remove(p)
    clear_labels()
    for c in list(pump.children):
        bpy.data.objects.remove(c, do_unlink=True)
    bpy.data.objects.remove(pump, do_unlink=True)
    return gap


# ---- hero_34: EEVEE, staged per REFERENCE_PRESENTATION.md ----------------------------------------------------


def stage_mat(name, hx, rough=0.8):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = rv.lin(hx) if len(rv.lin(hx)) == 4 else (*rv.lin(hx), 1.0)
    b.inputs["Roughness"].default_value = rough
    return m


def add_box(name, center, half, rot, mat):
    import bmesh

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    for v in bm.verts:
        v.co.x *= half[0]
        v.co.y *= half[1]
        v.co.z *= half[2]
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    scene.collection.objects.link(o)
    o.location = center
    o.rotation_euler = tuple(math.radians(a) for a in rot)
    return o


def add_light(name, kind, loc, target, energy, color, size):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = color
    if kind == "AREA":
        ld.size = size
    else:
        ld.shadow_soft_size = size
    o = bpy.data.objects.new(name, ld)
    scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def hero_34(allr):
    show_only(allr, [MAIN])
    place(MAIN, 0, 0)
    stage = []
    wood = stage_mat("STAGE_Wood", "#5B4636", 0.85)
    rim = stage_mat("STAGE_Rim", "#E0A24A", 0.5)
    back = stage_mat("STAGE_Backdrop", "#1C1226", 0.95)
    slat = stage_mat("STAGE_Slat", "#4A3558", 0.8)
    # crooked stump plinth: stacked, slightly skewed discs (low-poly boxes cut to a stump) with an amber rim
    for i, (cz, hw, rot) in enumerate(((-0.4, 2.7, 4), (-0.7, 2.9, -3))):
        stage.append(add_box(f"STAGE_Stump{i}", (0.0, 0.0, cz), (hw, hw, 0.28), (0, 0, 20 + rot), wood))
    stage.append(add_box("STAGE_Rim", (0.0, 0.0, -0.1), (2.5, 2.5, 0.05), (0, 0, 12), rim))
    stage.append(add_box("STAGE_Floor", (0.0, 4.0, -1.2), (90, 90, 0.2), (0, 0, 0), back))
    stage.append(add_box("STAGE_Backdrop", (0.0, 14.0, 6.0), (90, 0.3, 40), (0, 0, 0), back))
    # one slanted wood-slat fan behind the head
    for i in range(7):
        a = -54 + i * 18
        ar = math.radians(a)
        stage.append(
            add_box(f"STAGE_Slat{i}", (math.sin(ar) * 3.2, 4.4, 3.6 + math.cos(ar) * 3.2), (0.45, 0.1, 3.2), (0, a, 0), slat)
        )
    # lighting: amber key from low front (candle), teal moon rim from behind, plum fill
    add_light("KEY", "AREA", (-3.5, -8.0, 2.2), (0, 0, 4.4), 1500, (1.0, 0.62, 0.25), 6.0)
    add_light("RIM", "AREA", (6.5, 8.0, 8.5), (0, 0, 4.5), 2400, (0.25, 0.8, 0.85), 5.0)
    add_light("FILL", "AREA", (9.0, -8.0, 6.0), (0, 0, 4.0), 700, (0.55, 0.35, 0.75), 8.0)
    scene.world = scene.world or bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.05, 0.03, 0.08, 1.0)
    bg.inputs["Strength"].default_value = 1.0
    scene.render.resolution_x, scene.render.resolution_y = 2400, 1200
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    print("HERO engine", scene.render.engine)
    # 3/4 camera, a little below eye height, the monster about 55% of the frame height
    cam = bpy.data.cameras.new("HeroCam")
    cam.lens = 60
    co = bpy.data.objects.new("ReviewCam", cam)
    scene.collection.objects.link(co)
    co.location = (23.0, -33.0, 2.4)
    co.rotation_euler = (Vector((0, 0, 3.4)) - co.location).to_track_quat("-Z", "Y").to_euler()
    for old in [o for o in bpy.data.objects if o.name == "ReviewCam" and o is not co]:
        bpy.data.objects.remove(old, do_unlink=True)
    scene.camera = co
    scene.render.filepath = os.path.join(OUT, "hero_34.png")
    bpy.ops.render.render(write_still=True)
    print("rendered hero_34")
    for o in stage + [o for o in bpy.data.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o, do_unlink=True)
    place(MAIN, 0, 0)


def contact():
    names = ["hero_34", "views_textured", "silhouettes_64px_x4", "shelf_textured", "head_compare", "material_closeup", "carry_clearance"]
    rows = []
    width = 2400
    for n in names:
        img = bpy.data.images.load(os.path.join(OUT, n + ".png"))
        w, h = img.size
        a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
        nh = int(h * width / w)
        ys = (np.arange(nh) * (h / nh)).astype(int)
        xs = (np.arange(width) * (w / width)).astype(int)
        rows.append(a[ys][:, xs])
        bpy.data.images.remove(img)
    sheet = np.concatenate(rows[::-1], axis=0)
    img = bpy.data.images.new("contact", width, sheet.shape[0], alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = os.path.join(OUT, "contact_sheet.png")
    img.file_format = "PNG"
    img.save()


rv.require_background()
refs = {m: rr5.load_ref(m)[0] for m in NAMES}
vs = world_verts(MAIN)
tris = sum(len(p.vertices) - 2 for o in MAIN.children for p in o.data.polygons)
zmax = max(v.z for v in vs)
print(f"MEASURE scarecrow tris {tris} height {zmax - min(v.z for v in vs):.2f}")
allr = list(refs.values()) + [MAIN]
show_only(allr, [MAIN])
views()
roots = lineup_and_shelf(refs)
material_closeup(roots)
head_compare(roots)
show_only(allr, [MAIN])
carry()
hero_34(allr)
contact()
