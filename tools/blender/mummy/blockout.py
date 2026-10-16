"""Mummy silhouette BLOCKOUT (stage 1, review art only; not production art).

Background Blender only:
  blender -b --factory-startup --python tools/blender/mummy/blockout.py

Builds three concept directions from simple primitives at the rig-contract scale, prints a contract
report, saves art/blender/mummy/Mummy_Blockout.blend and then renders the review images into
docs/art/mummy/ with the same Workbench look as tools/blender/vampire/review_vampire.py:
  mummy_lineup_front.png        black fills on light: Ghost / Werewolf / Witch / Skeleton / Vampire
                                and the three Mummy directions A / B / C
  mummy_lineup_front_64px.png   the same lineup at about 64 px per figure, plus a x4 nearest copy
  mummy_lineup_side.png         side silhouettes of A / B / C
  mummy_<V>_{front,side,back,34}.png   shaded, palette colours, per direction
  mummy_<V>_carry_{front,side}.png     pumpkin at the carry anchor + the 1.75 clearance wireframe
  mummy_contact_sheet.png       the per-direction renders tiled (columns A, B, C)
The production monsters are read from their Default .blend files (read only; nothing is saved back,
and the Mummy .blend is saved BEFORE they are brought in).

Blender coordinates: 1 BU = 1 stud, Z up, the character faces -Y, origin on the ground under the
root. Contract limits (rig contract section 10): front reach y >= -1.76, width <= 6.31, height <=
8.19, minimum width 1.79, nothing within 1.75 of the carry point (0, -1.5, 8.69).
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND_OUT = os.path.join(REPO, "art", "blender", "mummy", "Mummy_Blockout.blend")
OUT = os.path.join(REPO, "docs", "art", "mummy")
REFS = ["Ghost", "Werewolf", "Witch", "Skeleton", "Vampire"]
VARS = [("A", "A_Spool"), ("B", "B_BowBundle"), ("C", "C_Headcloth")]
CARRY = Vector((0, -1.5, 8.69))
CLEAR_R = 1.75
SPACING = 6.6

# Palette (sRGB hex). Linen is TEA-DYED OCHRE, not bone: the Skeleton owns bone-cream. Plum shadow
# bands, a candle-amber ember eye, a verdigris bead. No red, magenta, yellow-signal, cyan or
# pumpkin orange (gameplay signal colours, art bible section 5).
PALETTE = {
    "linen": "#D9BE8C",  # tea-dyed linen, the 60 percent mass
    "shade": "#6B4A5E",  # plum-brown wrap bands and shadow side
    "ink": "#2A1B33",  # ink-plum gaps, face slit, hands
    "eyes": "#FFB347",  # carved-light ember
    "accent": "#3E8E8A",  # verdigris bead / sash, the 10 percent
}
PARTS = list(PALETTE)


def hex_to_linear(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def require_background():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b --factory-startup, never in a live Blender session")


def reset_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


# ---- shape vocabulary -------------------------------------------------------------------------


def ellipsoid(bm, center, radii, rot=(0, 0, 0), segs=20, rings=12):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    m = (
        Matrix.Translation(Vector(center))
        @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    )
    for v in geom["verts"]:
        v.co = m @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))


def cone(bm, base, tip, r_base, r_tip=0.0, segs=12):
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation((base + tip) / 2) @ rot
    bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segs, radius1=r_base, radius2=max(r_tip, 0.001),
        depth=axis.length, matrix=m,
    )


def limb(bm, a, b, r_a, r_b, segs=12):
    """A chunky limb piece between two points (cone plus end balls)."""
    cone(bm, a, b, r_a, r_b, segs=segs)
    ellipsoid(bm, a, (r_a,) * 3, segs=12, rings=8)
    ellipsoid(bm, b, (r_b,) * 3, segs=12, rings=8)


def ribbon(bm, points, width, r_start, r_end, plane="yz"):
    """A flat bandage ribbon: tapered beads along a polyline, thin across the plane normal.
    plane 'yz' keeps the ribbon's faces toward +-X (a tail seen from the side); 'xz' toward +-Y (a
    streamer seen from the front)."""
    pts = [Vector(p) for p in points]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    walked = 0.0
    for a, b in zip(pts, pts[1:]):
        seg = (b - a).length
        steps = max(2, int(seg / 0.09))
        for i in range(steps):
            t = (walked + seg * i / steps) / total
            r = (r_start + (r_end - r_start) * t) * width
            c = a + (b - a) * (i / steps)
            radii = (r * 0.38, r, r) if plane == "yz" else (r, r * 0.38, r)
            ellipsoid(bm, c, radii, segs=10, rings=6)
        walked += seg


def band(bm, center, rx, ry, z_thick=0.16, tilt=(0, 0, 0)):
    """A flat wrap band: a flattened ellipsoid hugging a body at `center`."""
    ellipsoid(bm, center, (rx, ry, z_thick), rot=tilt, segs=18, rings=6)


def prism(bm, bottom, top):
    """Convex hull of a bottom polygon and a top polygon (lists of 3D points)."""
    verts = [bm.verts.new(Vector(p)) for p in list(bottom) + list(top)]
    bmesh.ops.convex_hull(bm, input=verts)


# ---- the three directions ---------------------------------------------------------------------


def legs(P, spread=0.85, hip=1.7, foot_len=0.95):
    """Two short, wrapped, chunky legs with wide mitten feet. Shared by A/B/C."""
    for s in (-1, 1):
        limb(P["linen"], (s * spread * 0.9, 0.1, hip), (s * spread, -0.1, 0.55), 0.62, 0.58)
        ellipsoid(P["linen"], (s * spread, -0.35, 0.4), (0.75, foot_len, 0.42))
        band(P["shade"], (s * spread * 0.95, 0.0, 1.15), 0.68, 0.66, 0.1)


def eye_and_face(P, head, r_face=0.8, lean=0.0):
    """One ember eye in a dark slit; the other socket is covered by a linen bump."""
    hx, hy, hz = head
    ellipsoid(P["ink"], (hx + 0.05, hy - 0.98, hz - 0.02), (r_face, 0.36, 0.55))
    ellipsoid(P["eyes"], (hx - 0.32, hy - 1.28, hz + 0.1), (0.27, 0.12, 0.3))
    ellipsoid(P["linen"], (hx + 0.38, hy - 1.2, hz + 0.12), (0.34, 0.14, 0.3))


def side_streamer(P, side=1, drop=2.0):
    """A bandage end looping out from the shoulder in the XZ plane: the front-view readability
    anchor (a curl one to two body widths from the torso)."""
    s = side
    pts = [
        (s * 1.5, 0.0, 4.6),
        (s * 2.2, -0.1, 4.45),
        (s * 2.7, -0.1, 3.95),
        (s * 2.7, -0.1, 3.4),
        (s * 2.3, -0.1, 3.15),
        (s * 2.05, -0.1, 3.5),
    ]
    ribbon(P["linen"], pts, 0.3, 1.0, 0.75, plane="xz")
    ellipsoid(P["shade"], (s * 2.05, -0.1, 3.5), (0.2, 0.14, 0.2))


def back_tail(P, tall=1.0):
    """The long loose tail: out of the lower back, up and over into a spiral Curl (side read)."""
    pts = [
        (0.3, 1.3, 2.3),
        (0.3, 2.1, 1.9),
        (0.2, 2.9, 2.3),
        (0.1, 3.2, 3.1 * tall),
        (-0.1, 2.9, 3.9 * tall),
        (-0.3, 2.3, 4.0 * tall),
        (-0.3, 2.1, 3.5 * tall),
    ]
    ribbon(P["linen"], pts, 0.55, 1.0, 0.8, plane="yz")
    ellipsoid(P["shade"], (-0.3, 2.15, 3.5 * tall), (0.14, 0.24, 0.24))


def arms(P, shoulder_z=3.9, reach=-1.0, drop=2.5, sx=1.85):
    for s in (-1, 1):
        limb(P["linen"], (s * sx, 0.0, shoulder_z), (s * (sx + 0.35), reach, drop), 0.5, 0.46)
        ellipsoid(P["ink"], (s * (sx + 0.35), reach - 0.05, drop - 0.2), (0.52, 0.52, 0.52))
        band(P["shade"], (s * (sx + 0.1), reach * 0.45, (shoulder_z + drop) / 2 + 0.2), 0.68, 0.66, 0.1)


def build_A(P):
    """A: SPOOL. A bobbin torso with two flange discs, a yarn-ball head, tail and a side streamer."""
    legs(P)
    ellipsoid(P["linen"], (0, 0.05, 2.95), (1.25, 1.15, 1.2))  # the core
    ellipsoid(P["shade"], (0, 0.05, 1.7), (1.95, 1.75, 0.3))  # lower flange
    ellipsoid(P["shade"], (0, 0.05, 4.1), (1.95, 1.75, 0.3))  # upper flange
    band(P["linen"], (0, 0.05, 2.5), 1.34, 1.24, 0.1)
    band(P["linen"], (0, 0.05, 3.3), 1.34, 1.24, 0.1)
    head = (0.05, -0.1, 5.35)
    ellipsoid(P["linen"], head, (1.4, 1.35, 1.35))
    for dz, tilt in ((-0.45, (8, 0, 0)), (0.0, (-6, 0, 6)), (0.5, (10, 0, -8))):
        band(P["shade"], (head[0], head[1], head[2] + dz), 1.46, 1.4, 0.07, tilt=tilt)
    eye_and_face(P, head, 0.72)
    ellipsoid(P["linen"], (0.15, -0.1, 6.7), (0.5, 0.45, 0.28))  # a yarn knot on top
    arms(P, shoulder_z=4.0, drop=2.55, sx=1.95)
    side_streamer(P, 1)
    back_tail(P)
    ellipsoid(P["accent"], (0.0, -1.2, 3.1), (0.3, 0.2, 0.3))  # verdigris bead on the belly


def build_B(P):
    """B: BOW BUNDLE. A lumpy egg, a leaning head and a big loose bow of linen on top."""
    legs(P, spread=0.9)
    ellipsoid(P["linen"], (0, 0.0, 3.0), (1.8, 1.55, 1.75), rot=(0, 7, 0))
    for dz, tilt in ((-0.8, (0, 8, 0)), (0.0, (0, 8, 0)), (0.85, (0, 8, 0))):
        band(P["shade"], (0.1, 0.0, 3.0 + dz), 1.76 - abs(dz) * 0.18, 1.52 - abs(dz) * 0.15, 0.1, tilt=tilt)
    head = (0.3, -0.2, 5.1)
    ellipsoid(P["linen"], head, (1.3, 1.2, 1.2), rot=(0, 10, 0))
    band(P["shade"], (head[0], head[1], head[2] + 0.3), 1.34, 1.24, 0.07, tilt=(0, 10, 0))
    eye_and_face(P, head, 0.7)
    knot = (0.3, -1.05, 4.1)
    ellipsoid(P["accent"], knot, (0.34, 0.3, 0.32))
    ellipsoid(P["linen"], (knot[0] - 1.15, knot[1], knot[2] - 0.15), (1.1, 0.28, 0.5), rot=(0, -25, 0))
    ellipsoid(P["linen"], (knot[0] + 1.15, knot[1], knot[2] - 0.3), (1.1, 0.28, 0.46), rot=(0, 30, 0))
    ellipsoid(P["linen"], (knot[0] - 0.2, knot[1] - 0.1, knot[2] - 0.9), (0.28, 0.25, 0.7), rot=(0, 8, 0))
    ellipsoid(P["linen"], (head[0] + 0.5, head[1], 6.35), (0.45, 0.42, 0.3))  # one small top knot
    arms(P, shoulder_z=3.95, drop=2.5, sx=1.95)
    side_streamer(P, -1)
    back_tail(P, tall=1.05)


def build_C(P):
    """C: HEADCLOTH. A squat barrel and a flat-topped, flared headcloth with two lappets: a
    trapezoid head that no other monster has."""
    legs(P, spread=0.9)
    ellipsoid(P["linen"], (0, 0.05, 2.95), (1.8, 1.5, 1.6), rot=(0, -5, 0))
    for dz in (-0.75, 0.0, 0.75):
        band(P["shade"], (0, 0.05, 2.95 + dz), 1.78 - abs(dz) * 0.2, 1.48 - abs(dz) * 0.15, 0.1)
    ellipsoid(P["accent"], (-0.9, -1.35, 3.1), (0.28, 0.2, 0.28))  # a verdigris scarab bead
    head = (0.1, -0.1, 5.0)
    ellipsoid(P["linen"], head, (1.15, 1.05, 1.1))
    # The flared headcloth: a trapezoid prism, wide at the shoulders, flat on top.
    top_z, bot_z = 6.55, 4.0
    prism(
        P["shade"],
        [(-2.05, -0.55, bot_z), (2.05, -0.55, bot_z), (2.05, 1.15, bot_z), (-2.05, 1.15, bot_z)],
        [(-1.0, -0.85, top_z), (1.0, -0.85, top_z), (1.0, 0.95, top_z), (-1.0, 0.95, top_z)],
    )
    ellipsoid(P["shade"], (0, 0.05, top_z - 0.05), (1.15, 1.0, 0.32))  # softened crown
    for s_ in (-1, 1):  # lappets: cloth hanging in front of each shoulder
        limb(P["linen"], (s_ * 1.55, -0.55, 4.6), (s_ * 1.85, -0.5, 3.6), 0.5, 0.4)
        ellipsoid(P["shade"], (s_ * 1.85, -0.5, 3.55), (0.4, 0.3, 0.22))
    # Face opening in front of the cloth, then the linen cheeks of the lappets over the prism edge.
    prism(
        P["linen"],
        [(-1.55, -0.95, bot_z + 0.1), (1.55, -0.95, bot_z + 0.1), (1.55, -0.55, bot_z + 0.1), (-1.55, -0.55, bot_z + 0.1)],
        [(-0.95, -1.12, top_z - 0.15), (0.95, -1.12, top_z - 0.15), (0.95, -0.7, top_z - 0.15), (-0.95, -0.7, top_z - 0.15)],
    )
    ellipsoid(P["ink"], (head[0] + 0.05, head[1] - 1.02, head[2] + 0.05), (0.72, 0.3, 0.62))
    ellipsoid(P["eyes"], (head[0] - 0.3, head[1] - 1.26, head[2] + 0.12), (0.26, 0.1, 0.29))
    ellipsoid(P["linen"], (head[0] + 0.38, head[1] - 1.22, head[2] + 0.14), (0.33, 0.12, 0.3))
    # Cloth stripes on the headcloth front (plum bands across the linen).
    for z in (5.35, 5.85):
        ellipsoid(P["shade"], (0.1, -1.0, z), (1.0, 0.22, 0.08))
    arms(P, shoulder_z=3.95, drop=2.5, sx=1.95)
    side_streamer(P, 1)
    back_tail(P)


BUILDERS = {"A": build_A, "B": build_B, "C": build_C}


# ---- scene building and the contract report ----------------------------------------------------


def make_materials():
    mats = {}
    for name, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Mummy_" + name)
        m.diffuse_color = hex_to_linear(hx)
        mats[name] = m
    return mats


def build_variant(key, full, mats):
    root = bpy.data.objects.new(f"SS_Mummy_{full}", None)
    bpy.context.scene.collection.objects.link(root)
    bms = {name: bmesh.new() for name in PARTS}
    BUILDERS[key](bms)
    for name, bm in bms.items():
        if not bm.verts:
            bm.free()
            continue
        me = bpy.data.meshes.new(f"SS_Mummy_{full}_{name}")
        bm.to_mesh(me)
        bm.free()
        for poly in me.polygons:
            poly.use_smooth = True
        me.materials.append(mats[name])
        ob = bpy.data.objects.new(f"SS_Mummy_{full}_{name}", me)
        bpy.context.scene.collection.objects.link(ob)
        ob.parent = root
    return root


def verts_world(root):
    out = []
    for c in root.children:
        out += [c.matrix_world @ v.co for v in c.data.vertices]
    return out


def contract_report(key, root):
    vs = verts_world(root)
    xs, ys, zs = [v.x for v in vs], [v.y for v in vs], [v.z for v in vs]
    clear = min((v - CARRY).length for v in vs)
    tris = sum(len(p.vertices) - 2 for c in root.children for p in c.data.polygons)
    lines = [
        f"Variant {key}:",
        f"  width  {max(xs) - min(xs):.2f}  (limit 1.79 to 6.31)   x {min(xs):.2f}..{max(xs):.2f}",
        f"  front  y {min(ys):.2f}  (limit >= -1.76)   back y {max(ys):.2f}",
        f"  height {max(zs):.2f}  (limit <= 8.19)   ground {min(zs):.2f}",
        f"  carry clearance {clear:.2f}  (limit >= {CLEAR_R})",
        f"  triangles about {tris}  (blockout only; production budget is 6,000)",
    ]
    print("\n".join(lines))
    return {
        "width": max(xs) - min(xs),
        "front": min(ys),
        "height": max(zs),
        "clear": clear,
        "tris": tris,
        "ground": min(zs),
    }


# ---- review rendering --------------------------------------------------------------------------


def flat_mat(name, hx):
    m = bpy.data.materials.new(name)
    m.diffuse_color = hex_to_linear(hx)
    return m


def import_reference(monster, mat):
    """Bring a production monster in at rest pose as plain baked meshes under an empty."""
    path = os.path.join(
        REPO, "art", "blender", "monsters", monster.lower(), "default", f"SS_{monster}_Default.blend"
    )
    if not os.path.exists(path):
        print("REF missing", path)
        return None
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects]
    loaded = [o for o in dst.objects if o is not None]
    for o in loaded:
        bpy.context.scene.collection.objects.link(o)
    for o in loaded:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
            o.animation_data_clear()
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    root = bpy.data.objects.new(f"REF_{monster}", None)
    bpy.context.scene.collection.objects.link(root)
    for o in loaded:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(ev)
        me.transform(o.matrix_world)
        me.materials.append(mat)
        new = bpy.data.objects.new(f"REF_{monster}_{o.name}", me)
        bpy.context.scene.collection.objects.link(new)
        new.parent = root
    for o in loaded:
        bpy.data.objects.remove(o, do_unlink=True)
    vs = [c.matrix_world @ v.co for c in root.children for v in c.data.vertices]
    print(
        f"REF {monster}: x {min(v.x for v in vs):.2f}..{max(v.x for v in vs):.2f} "
        f"y {min(v.y for v in vs):.2f}..{max(v.y for v in vs):.2f} "
        f"z {min(v.z for v in vs):.2f}..{max(v.z for v in vs):.2f}"
    )
    return root


def setup(width, height, mode):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    shading = scene.display.shading
    scene.view_settings.view_transform = "Standard"
    if mode == "silhouette":
        shading.light = "FLAT"
        shading.color_type = "SINGLE"
        shading.single_color = (0, 0, 0)
        scene.world.color = (0.94, 0.93, 0.92)
        shading.show_cavity = False
        shading.show_specular_highlight = False
    else:
        shading.light = "STUDIO"
        shading.color_type = "MATERIAL"
        shading.show_cavity = True
        shading.cavity_type = "BOTH"
        shading.cavity_ridge_factor = 0.6
        shading.cavity_valley_factor = 1.0
        shading.show_specular_highlight = True
        scene.world.color = (0.24, 0.22, 0.3) if mode == "night" else (0.62, 0.6, 0.66)


def camera(location, target, ortho=None, lens=50):
    for c in [o for o in bpy.data.objects if o.name.startswith("ReviewCam")]:
        bpy.data.objects.remove(c, do_unlink=True)
    data = bpy.data.cameras.new("ReviewCam")
    if ortho:
        data.type = "ORTHO"
        data.ortho_scale = ortho
    else:
        data.lens = lens
    cam = bpy.data.objects.new("ReviewCam", data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = Vector(location)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def show(root, visible):
    for c in root.children:
        c.hide_render = not visible
        c.hide_viewport = not visible


def label(text, x, z=-1.2, size=0.62):
    cu = bpy.data.curves.new("lbl_" + text, "FONT")
    cu.body = text
    cu.size = size
    cu.align_x = "CENTER"
    ob = bpy.data.objects.new("LBL_" + text, cu)
    bpy.context.scene.collection.objects.link(ob)
    ob.rotation_euler = (math.radians(90), 0, 0)
    ob.location = (x, 0, z)
    return ob


def ground_strip(width):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= width
        v.co.y *= 0.2
        v.co.z *= 0.06
    me = bpy.data.meshes.new("LineupGround")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("LBL_Ground", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = (0, 0, -0.03)
    return ob


def tile(paths, out, cols):
    imgs = []
    for p in paths:
        img = bpy.data.images.load(p)
        w, h = img.size
        imgs.append(np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4))
        bpy.data.images.remove(img)
    th = max(t.shape[0] for t in imgs)
    tw = max(t.shape[1] for t in imgs)
    rows = (len(imgs) + cols - 1) // cols
    sheet = np.ones((rows * th, cols * tw, 4), dtype=np.float32)
    for i, t in enumerate(imgs):
        r, c = divmod(i, cols)
        y0 = (rows - 1 - r) * th
        sheet[y0 : y0 + t.shape[0], c * tw : c * tw + t.shape[1]] = t
    img = bpy.data.images.new("sheet", cols * tw, rows * th, alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    print("sheet", out)


def upscale_nearest(src, out, k):
    img = bpy.data.images.load(src)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    px = np.repeat(np.repeat(px, k, axis=0), k, axis=1)
    big = bpy.data.images.new("big", w * k, h * k, alpha=True)
    big.pixels = px.ravel()
    big.filepath_raw = out
    big.file_format = "PNG"
    big.save()
    print("upscaled", out)


def render_review(mummies):
    scene = bpy.context.scene
    os.makedirs(OUT, exist_ok=True)
    ref_mat = flat_mat("M_Ref_Grey", "#8A8794")
    refs = {}
    for m in REFS:
        r = import_reference(m, ref_mat)
        if r is not None:
            refs[m] = r

    # ---- front silhouette lineup: the five production monsters + A/B/C ----
    order = [(m, refs[m]) for m in REFS if m in refs] + [
        (f"Mummy {k}", mummies[k]) for k, _ in VARS
    ]
    n = len(order)
    for i, (name, root) in enumerate(order):
        x = (i - (n - 1) / 2) * SPACING
        root.location = (x, 0, 0)
        root.rotation_euler = (0, 0, 0)
        show(root, True)
        label(name, x)
    ground_strip(n * SPACING)
    width = n * SPACING
    camera((0, -80, 2.9), (0, 0, 2.9), ortho=width)
    setup(3200, int(3200 * 11.0 / width), "silhouette")
    render(os.path.join(OUT, "mummy_lineup_front.png"))
    px_per_stud = 64 / 6.6
    w_px = int(width * px_per_stud)
    setup(w_px, int(w_px * 11.0 / width), "silhouette")
    p64 = os.path.join(OUT, "mummy_lineup_front_64px.png")
    render(p64)
    upscale_nearest(p64, os.path.join(OUT, "mummy_lineup_front_64px_x4.png"), 4)
    # The side lineup: the five production monsters and the three Mummies seen from +X.
    for root in [r for _, r in order]:
        root.location = (0, 0, 0)
    for i, (name, root) in enumerate(order):
        root.location = (0, (i - (n - 1) / 2) * SPACING, 0)
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)
    # camera on +X looks toward -X: screen right is +Y and the figures (facing -Y) face left
    camera((80, 0, 2.9), (0, 0, 2.9), ortho=width)
    setup(3200, int(3200 * 11.0 / width), "silhouette")
    render(os.path.join(OUT, "mummy_lineup_side.png"))

    # ---- per-variant shaded renders: front, side, back, 3/4, and the carry checks ----
    for _, root in order:
        show(root, False)
        root.location = (0, 0, 0)
    pumpkin_mat = flat_mat("M_Pumpkin_Preview", "#E8741C")
    zone_mat = flat_mat("M_ClearZone_Preview", "#3FB6B0")
    tiles = {k: [] for k, _ in VARS}
    for k, _ in VARS:
        for kk, r in mummies.items():
            show(r, kk == k)
        root = mummies[k]
        root.location = (0, 0, 0)
        for tag, yaw in (("front", 0), ("side", 90), ("back", 180), ("34", -35)):
            root.rotation_euler = (0, 0, math.radians(yaw))
            camera((0, -60, 3.5), (0, 0, 3.5), ortho=9.6)
            setup(600, 760, "shaded")
            path = os.path.join(OUT, f"mummy_{k}_{tag}.png")
            render(path)
            tiles[k].append(path)
        root.rotation_euler = (0, 0, 0)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)
        for v in bm.verts:
            v.co = CARRY + Vector((v.co.x * 1.25, v.co.y * 1.25, v.co.z * 1.06))
        me = bpy.data.meshes.new("Pumpkin")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(pumpkin_mat)
        pump = bpy.data.objects.new("PREVIEW_Pumpkin", me)
        scene.collection.objects.link(pump)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=CLEAR_R)
        for v in bm.verts:
            v.co += CARRY
        me2 = bpy.data.meshes.new("Zone")
        bm.to_mesh(me2)
        bm.free()
        me2.materials.append(zone_mat)
        zone = bpy.data.objects.new("PREVIEW_Zone", me2)
        scene.collection.objects.link(zone)
        wf = zone.modifiers.new("wf", "WIREFRAME")
        wf.thickness = 0.025
        for tag, cam_loc in (("carry_front", (0, -60, 4.6)), ("carry_side", (60, 0, 4.6))):
            camera(cam_loc, (0, 0, 4.6), ortho=11.6)
            setup(600, 760, "shaded")
            path = os.path.join(OUT, f"mummy_{k}_{tag}.png")
            render(path)
        bpy.data.objects.remove(pump, do_unlink=True)
        bpy.data.objects.remove(zone, do_unlink=True)

    # contact sheet: columns A B C, rows front / side / back / 3-4
    paths = []
    for row in range(4):
        for k, _ in VARS:
            paths.append(tiles[k][row])
    tile(paths, os.path.join(OUT, "mummy_contact_sheet.png"), 3)


def main():
    require_background()
    reset_scene()
    mats = make_materials()
    mummies = {}
    report = {}
    for k, full in VARS:
        mummies[k] = build_variant(k, full, mats)
        report[k] = contract_report(k, mummies[k])
    # Present them side by side in the saved file (the review moves them around anyway).
    for i, (k, _) in enumerate(VARS):
        mummies[k].location = ((i - 1) * 7.0, 0, 0)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)
    for k, _ in VARS:
        mummies[k].location = (0, 0, 0)
    if "--no-render" not in sys.argv:
        render_review(mummies)  # the .blend is NOT saved again: references stay out of it


if __name__ == "__main__":
    main()
