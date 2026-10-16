"""Vampire round 5 review renders (background Blender only).

  blender -b --factory-startup --python tools/blender/vampire/review_vampire_r5.py

Opens art/blender/monsters/vampire/explore/SS_Vampire_R3.blend (or R4), loads the four shipped monsters at
rest pose WITH their own materials (read only), measures proportions from their vertex weights, and writes to
docs/art/vampire/review/<tag>/ : lineups (full, 64 px, 48 px), silhouette views, shaded front/34/side/back, carry
checks with clearance numbers, the family lineup (shipped materials), a proportion chart, a material close-up
sheet, an r4-vs-r5 comparison and a contact sheet. Vampire paint = vertex colours (render_review.py method).
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import review_vampire as rv  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
TAG = argv[0] if argv else "r5"
ROOT_NAME = "SS_Vampire_R5"
BLEND_IN = os.path.join(rv.REPO, "art", "blender", "monsters", "vampire", "explore", "SS_Vampire_R5.blend")
R2_BLEND = os.path.join(rv.REPO, "art", "blender", "monsters", "vampire", "explore", "SS_Vampire_R4.blend")
OUT = os.path.join(rv.REPO, "docs", "art", "vampire", "review", TAG)
CARRY = rv.CARRY
NAMES = ["Ghost", "Werewolf", "Witch", "Skeleton"]


def set_vertex_mode(on):
    sh = bpy.context.scene.display.shading
    sh.color_type = "VERTEX" if on else "TEXTURE"


def load_ref(monster):
    """Shipped monster at rest pose with its materials, plus measured proportions from vertex weights."""
    path = os.path.join(rv.REPO, "art", "blender", "monsters", monster.lower(), "default", f"SS_{monster}_Default.blend")
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    loaded = [o for o in dst.objects if o is not None]
    for o in loaded:
        bpy.context.scene.collection.objects.link(o)
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
            o.animation_data_clear()
    bpy.context.view_layer.update()
    root = bpy.data.objects.new(f"REF_{monster}", None)
    bpy.context.scene.collection.objects.link(root)
    dg = bpy.context.evaluated_depsgraph_get()
    zs, head, leg = [], [], []
    for o in loaded:
        if o.type != "MESH":
            continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        me.transform(o.matrix_world)
        names = [g.name for g in o.vertex_groups]
        for i, v in enumerate(o.data.vertices):
            co = me.vertices[i].co
            zs.append(co.z)
            w_head = w_leg = 0.0
            for g in v.groups:
                n = names[g.group]
                if n == "Head":
                    w_head += g.weight
                if "Leg" in n or "Foot" in n:
                    w_leg += g.weight
            if w_head > 0.5:
                head.append(co.z)
            if w_leg > 0.5:
                leg.append(co.z)
        new = bpy.data.objects.new("REF_" + o.name, me)
        bpy.context.scene.collection.objects.link(new)
        new.parent = root
    for o in loaded:
        bpy.data.objects.remove(o, do_unlink=True)
    total = max(zs) - min(zs)
    m = {
        "total": total,
        "head_min": min(head) if head else None,
        "head_max": max(head) if head else None,
        "leg_top": max(leg) if leg else 0.0,
    }
    print("MEASURE", monster, {k: (round(v, 2) if v is not None else None) for k, v in m.items()})
    root["metrics"] = str(m)
    return root, m


def arr_of(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    return a


def save_arr(a, path):
    h, w = a.shape[:2]
    img = bpy.data.images.new("tmp_save", w, h, alpha=True)
    img.pixels = a.ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def render_arr(tmp, transparent=False):
    bpy.context.scene.render.film_transparent = transparent
    bpy.context.scene.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    return arr_of(tmp)


def over(top, bottom):
    a = top[..., 3:4]
    out = top * a + bottom * (1 - a)
    out[..., 3] = 1.0
    return out


def set_group(visible_roots, all_roots):
    for r in all_roots:
        rv.show(r, r in visible_roots)


def main():
    rv.require_background()
    os.makedirs(OUT, exist_ok=True)
    tmp = os.path.join(OUT, "_tmp.png")
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    scene = bpy.context.scene
    vamp = bpy.data.objects[ROOT_NAME]
    refs, metrics = {}, {}
    for m in NAMES:
        refs[m], metrics[m] = load_ref(m)
    vmet = {"total": 0.0, "head_min": vamp["head_zmin"], "head_max": vamp["head_zmax"], "leg_top": vamp["leg_top"]}
    bpy.context.view_layer.update()
    vz = [c.matrix_world @ v.co for c in vamp.children for v in c.data.vertices]
    vmet["total"] = max(v.z for v in vz) - min(v.z for v in vz)
    metrics["Vampire"] = vmet
    print("MEASURE Vampire", {k: round(v, 2) for k, v in vmet.items()})
    order = NAMES + ["Vampire"]
    roots = dict(refs)
    roots["Vampire"] = vamp
    allr = list(roots.values())

    # ---------------- silhouettes: lineup full, 64 px, 48 px ----------------
    n = len(order)
    sp = rv.SPACING
    for i, name in enumerate(order):
        x = (i - (n - 1) / 2) * sp
        roots[name].location = (x, 0, 0)
        roots[name].rotation_euler = (0, 0, 0)
        rv.show(roots[name], True)
        rv.label(name, x)
    rv.ground_strip(n * sp)
    width = n * sp
    rv.camera((0, -80, 2.9), (0, 0, 2.9), ortho=width)
    rv.setup(2400, int(2400 * 11.0 / width), "silhouette")
    rv.render(os.path.join(OUT, f"{TAG}_lineup_front.png"))
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)
    rv.ground_strip(0.001)
    sheets = []
    for px in (64, 48):
        w_px = int(width * px / 6.6)
        rv.setup(w_px, int(w_px * 11.0 / width), "silhouette")
        p = os.path.join(OUT, f"{TAG}_thumbs_{px}px.png")
        rv.render(p)
        rv.upscale_nearest(p, os.path.join(OUT, f"{TAG}_thumbs_{px}px_x4.png"), 4)
        sheets.append(os.path.join(OUT, f"{TAG}_thumbs_{px}px_x4.png"))
    rv.tile(sheets, os.path.join(OUT, f"{TAG}_thumbs_sheet.png"), 1)
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)

    # vampire silhouette views (front, 3/4, side, back) with no face detail
    for r in refs.values():
        rv.show(r, False)
    vamp.location = (0, 0, 0)
    sil = []
    for tag, yaw in (("front", 0), ("34", -35), ("side", -90), ("back", 180)):
        vamp.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.0), (0, 0, 3.0), ortho=8.4)
        rv.setup(520, 640, "silhouette")
        p = os.path.join(OUT, f"{TAG}_sil_{tag}.png")
        rv.render(p)
        sil.append(p)
    rv.tile(sil, os.path.join(OUT, f"{TAG}_silhouette_views.png"), 4)
    for p in sil:
        os.remove(p)

    # ---------------- shaded views (vertex-painted gradients) ----------------
    tiles = []
    for tag, yaw in (("shaded_front", 0), ("shaded_34", -35), ("shaded_side", -90), ("shaded_back", 180)):
        vamp.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.1), (0, 0, 3.1), ortho=8.6)
        rv.setup(700, 860, "shaded")
        set_vertex_mode(True)
        p = os.path.join(OUT, f"{TAG}_{tag}.png")
        rv.render(p)
        tiles.append(p)

    # ---------------- carry check ----------------
    vamp.rotation_euler = (0, 0, 0)
    pm = rv.flat_mat("M_Pumpkin_Preview", "#E8741C")
    zm = rv.flat_mat("M_ClearZone_Preview", "#3FB6B0")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)
    for v in bm.verts:
        v.co = CARRY + Vector((v.co.x * 1.25, v.co.y * 1.25, v.co.z * 1.06))
    me = bpy.data.meshes.new("Pumpkin")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(pm)
    scene.collection.objects.link(bpy.data.objects.new("PREVIEW_Pumpkin", me))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.75)
    for v in bm.verts:
        v.co += CARRY
    me2 = bpy.data.meshes.new("Zone")
    bm.to_mesh(me2)
    bm.free()
    me2.materials.append(zm)
    zone = bpy.data.objects.new("PREVIEW_Zone", me2)
    scene.collection.objects.link(zone)
    zone.modifiers.new("wf", "WIREFRAME").thickness = 0.025
    lines = []
    for part, name in (("head", "face/head"), ("hair", "hair curl"), ("ears", "ears"), ("collar", "collar"), ("cape", "capelet")):
        d = vamp.get("clear_" + part)
        if d is not None:
            lines.append(f"{name} {d - 1.25:.2f}")
    note = "gap to pumpkin surface (studs): " + ", ".join(lines)
    print("CARRY", note)
    carry_tiles = []
    for tag, cam, rot in (("carry_front", (0, -60, 5.2), 0), ("carry_side", (60, 0, 5.2), 90), ("carry_34", (34, -50, 5.2), 0)):
        rv.camera(cam, (0, 0, 5.2), ortho=13.0)
        rv.setup(700, 860, "shaded")
        set_vertex_mode(True)
        ob = rv.label(note, 0, z=-0.7, size=0.36)
        ob.rotation_euler = (math.radians(90), 0, math.radians(rot))
        if tag == "carry_34":
            ob.rotation_euler = (math.radians(90), 0, math.radians(34))
        p = os.path.join(OUT, f"{TAG}_{tag}.png")
        rv.render(p)
        bpy.data.objects.remove(ob, do_unlink=True)
        carry_tiles.append(p)
    for ob in [o for o in bpy.data.objects if o.name.startswith("PREVIEW")]:
        bpy.data.objects.remove(ob, do_unlink=True)

    # ---------------- family lineup with shipped materials (two passes composited) ----------------
    figs = [roots[m] for m in order]
    for i, root in enumerate(figs):
        root.location = ((i - (len(figs) - 1) / 2) * 5.6, 0, 0)
        root.rotation_euler = (0, 0, math.radians(-20))
    cam_args = dict(ortho=len(figs) * 5.6)
    rv.camera((0, -60, 3.4), (0, 0, 3.4), **cam_args)
    rv.setup(2400, 700, "night")
    set_group(figs[:-1], allr)
    set_vertex_mode(False)
    bottom = render_arr(tmp, False)
    set_group([vamp], allr)
    set_vertex_mode(True)
    top = render_arr(tmp, True)
    fam = over(top, bottom)
    save_arr(fam, os.path.join(OUT, f"{TAG}_family_lineup.png"))
    save_arr(fam, os.path.join(OUT, f"{TAG}_shelf.png"))

    # ---------------- proportion chart ----------------
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)
    for i, name in enumerate(order):
        roots[name].location = ((i - (n - 1) / 2) * 7.0, 0, 0)
        roots[name].rotation_euler = (0, 0, 0)
        rv.show(roots[name], True)
        for c in roots[name].children:
            c.color = (0.62, 0.6, 0.68, 1)
    bar_objs = []

    def quad(x0, x1, z0, z1, y, rgba):
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in ((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1))]
        bm.faces.new(vs)
        me = bpy.data.meshes.new("bar")
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new("BAR", me)
        ob.color = rgba
        scene.collection.objects.link(ob)
        bar_objs.append(ob)

    for i, name in enumerate(order):
        x = (i - (n - 1) / 2) * 7.0
        m = metrics[name]
        total = m["total"]
        quad(x - 3.3, x - 3.1, 0, total, -3, (0.2, 0.2, 0.25, 1))  # total height bar
        quad(x - 3.0, x - 2.8, 0, m["leg_top"], -3, (0.1, 0.55, 0.6, 1))  # leg bar
        if m["head_min"] is not None:
            quad(x + 2.8, x + 3.0, m["head_min"], m["head_max"], -3, (1.0, 0.6, 0.1, 1))  # head bar
            quad(x - 3.3, x + 3.0, m["head_max"] - 0.015, m["head_max"] + 0.015, -3, (1.0, 0.6, 0.1, 1))
            quad(x - 3.3, x + 3.0, m["head_min"] - 0.015, m["head_min"] + 0.015, -3, (1.0, 0.6, 0.1, 1))
        if m["leg_top"] > 0.05:
            quad(x - 3.3, x + 3.0, m["leg_top"] - 0.015, m["leg_top"] + 0.015, -3, (0.1, 0.55, 0.6, 1))
        quad(x - 3.3, x + 3.0, total - 0.015, total + 0.015, -3, (0.2, 0.2, 0.25, 1))
        hr = (m["head_max"] - m["head_min"]) / total * 100 if m["head_min"] is not None else 0
        lr = m["leg_top"] / total * 100
        t = rv.label(f"{name}  H {total:.1f}", x, z=-0.8, size=0.5)
        t.color = (0, 0, 0, 1)
        t2 = rv.label(f"head {hr:.0f}%   leg {lr:.0f}%", x, z=-1.55, size=0.5)
        t2.color = (0, 0, 0, 1)
        print(f"RATIO {name}: total {total:.2f} head {hr:.0f}% leg {lr:.0f}%")
    rv.camera((0, -80, 2.7), (0, 0, 2.7), ortho=n * 7.0)
    rv.setup(2800, int(2800 * 10.4 / (n * 7.0)), "shaded")
    sh = scene.display.shading
    sh.light = "FLAT"
    sh.color_type = "OBJECT"
    sh.show_cavity = False
    sh.show_specular_highlight = False
    scene.world.color = (0.95, 0.94, 0.92)
    rv.render(os.path.join(OUT, f"{TAG}_proportions.png"))
    for ob in bar_objs + [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)

    # ---------------- material close-ups: heads and shoulders ----------------
    cl = []
    for name in order:
        for r in allr:
            rv.show(r, r is roots[name])
        r = roots[name]
        r.location = (0, 0, 0)
        r.rotation_euler = (0, 0, math.radians(-15))
        m = metrics[name]
        zc = (m["head_min"] + m["head_max"]) / 2 - 0.2 if (m["head_min"] is not None and name != "Witch") else m["total"] * 0.62
        if name == "Witch":
            zc = 3.1
        rv.camera((0, -40, zc), (0, 0, zc), ortho=5.0)
        rv.setup(560, 560, "shaded")
        set_vertex_mode(name == "Vampire")
        p = os.path.join(OUT, f"{TAG}_closeup_{name}.png")
        rv.render(p)
        cl.append(p)
    order_cl = [cl[4], cl[1], cl[2], cl[3], cl[0]]
    rv.tile(order_cl, os.path.join(OUT, f"{TAG}_material_closeup.png"), 5)
    for p in cl:
        os.remove(p)

    # ---------------- r4 vs r5, same camera ----------------
    if os.path.exists(R2_BLEND):
        with bpy.data.libraries.load(R2_BLEND, link=False) as (src, dst):
            dst.objects = [o for o in src.objects if o.startswith("SS_Vampire_R4")]
        r2roots = []
        for o in dst.objects:
            scene.collection.objects.link(o)
            if o.parent is None:
                r2roots.append(o)
        r2 = r2roots[0]
        r2.location = (-3.4, 0, 0)
        for r in allr:
            rv.show(r, False)
        rv.show(r2, True)
        vamp.location = (3.4, 0, 0)
        vamp.rotation_euler = (0, 0, 0)
        rv.camera((0, -60, 3.2), (0, 0, 3.2), ortho=9.6)
        rv.setup(1600, 900, "shaded")
        set_vertex_mode(True)
        bottom = render_arr(tmp, False)
        rv.show(r2, False)
        rv.show(vamp, True)
        set_vertex_mode(True)
        top = render_arr(tmp, True)
        save_arr(over(top, bottom), os.path.join(OUT, f"{TAG}_compare.png"))
        vamp.location = (0, 0, 0)

    # ---------------- face compare: r3b, r4 and r5 head crops, same camera size ----------------
    R3B_BLEND = os.path.join(rv.REPO, "art", "blender", "monsters", "vampire", "explore", "SS_Vampire_R3b.blend")
    r3b = None
    if os.path.exists(R3B_BLEND):
        with bpy.data.libraries.load(R3B_BLEND, link=False) as (src, dst):
            dst.objects = [o for o in src.objects if o.startswith("SS_Vampire_R3b")]
        for o in dst.objects:
            scene.collection.objects.link(o)
            if o.parent is None:
                r3b = o
    crops = []
    for label, obj, zc in (("r3b", r3b, 4.5), ("r4", r2, 4.95), ("r5", vamp, 5.2)):
        if obj is None:
            continue
        for r in allr + [x for x in (r3b, r2) if x is not None]:
            rv.show(r, r is obj)
        obj.location = (0, 0, 0)
        obj.rotation_euler = (0, 0, 0)
        rv.camera((0, -60, zc), (0, 0, zc), ortho=4.4)
        rv.setup(640, 640, "shaded")
        set_vertex_mode(True)
        p = os.path.join(OUT, f"_face_{label}.png")
        rv.render(p)
        crops.append(p)
    rv.tile(crops, os.path.join(OUT, f"{TAG}_face_compare.png"), len(crops))
    for p in crops:
        os.remove(p)
    for r in allr:
        rv.show(r, False)
    rv.show(vamp, True)

    rv.tile(tiles + carry_tiles[:2],os.path.join(OUT, f"{TAG}_contact_sheet.png"), 3)
    if os.path.exists(tmp):
        os.remove(tmp)


if __name__ == "__main__":
    main()
