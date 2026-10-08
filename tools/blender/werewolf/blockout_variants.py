"""Werewolf Pass A: rough silhouette blockout variations + review renders.

Background Blender only:
  blender -b --factory-startup --python tools/blender/werewolf/blockout_variants.py

Builds five deliberately different blockouts from simple forms around the frozen gameplay rig
(no rig changes: the hunch is expressed by mesh mass, the skeleton stays upright), lines them up,
and renders:
  passA_silhouette_{front,34,side}.png   flat black on white (orthographic)
  passA_shaded_{front,34}.png            studio-lit grey forms
  passA_gameplay.png                     perspective camera at gameplay distance, night-ish grey
  passA_thumb.png                        whole row at phone/thumbnail size
Writes art/blender/monsters/werewolf/explore/SS_Werewolf_PassA_Silhouettes.blend.

Blender coordinates: 1 BU = 1 stud, Z up, character faces -Y, origin on the ground under the root.
Contract limits checked here (rig contract section 10 / validator): front reach y >= -1.76,
width <= 6.31, height <= 8.19, no geometry within 1.75 of the carry point (0, -1.5, 8.69).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
RENDERS = os.path.join(REPO, "art", "renders", "werewolf")
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "werewolf", "explore", "SS_Werewolf_PassA_Silhouettes.blend")

SPACING = 7.5


def require_background():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b --factory-startup, never in a live Blender session")


def reset_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


# ---- shape vocabulary -------------------------------------------------------------------------

def ellipsoid(bm, center, radii, rot=(0, 0, 0), segs=20, rings=12):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    m = Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    for v in geom["verts"]:
        v.co = m @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))


def cone(bm, base, tip, r_base, r_tip=0.0, segs=10):
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation((base + tip) / 2) @ rot
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r_base, radius2=max(r_tip, 0.001), depth=axis.length, matrix=m)


def chain(bm, points, r_start, r_end):
    """Tapered tube from ellipsoid beads along a polyline (tails, curls)."""
    pts = [Vector(p) for p in points]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    walked = 0.0
    for a, b in zip(pts, pts[1:]):
        seg = (b - a).length
        steps = max(2, int(seg / 0.12))
        for i in range(steps):
            t = (walked + seg * i / steps) / total
            r = r_start + (r_end - r_start) * t
            ellipsoid(bm, a + (b - a) * (i / steps), (r, r, r), segs=10, rings=6)
        walked += seg


def claws(bm, hand, side, forward=-1.0, down=-0.35, count=3, size=0.32):
    for i in range(count):
        dx = (i - (count - 1) / 2) * 0.24
        base = Vector(hand) + Vector((dx, forward * 0.35, down * 0.5))
        tip = base + Vector((dx * 0.3, forward * size * 0.6, -size))
        cone(bm, base, tip, 0.09, 0.0, segs=6)


def mirror(fn, *args, **kwargs):
    """Call fn for the left (+x) side and the mirrored right side. args hold points with x first."""
    for s in (1, -1):
        mirrored = [((a[0] * s,) + tuple(a[1:])) if isinstance(a, tuple) else a for a in args]
        fn(*mirrored, **kwargs)


# ---- the five variants ------------------------------------------------------------------------

def v1_gorilla(bm):
    ellipsoid(bm, (0, 0.15, 4.05), (1.55, 1.05, 1.25), rot=(25, 0, 0))
    ellipsoid(bm, (0, -0.35, 3.35), (1.15, 0.75, 0.9))
    ellipsoid(bm, (0, 0.05, 2.35), (0.85, 0.65, 0.6))
    ellipsoid(bm, (0, -0.85, 4.3), (0.62, 0.6, 0.55))
    ellipsoid(bm, (0, -1.3, 4.12), (0.32, 0.4, 0.3))
    for s in (1, -1):
        cone(bm, (0.4 * s, -0.7, 4.75), (0.55 * s, -0.55, 5.45), 0.22)
        ellipsoid(bm, (1.5 * s, -0.05, 3.6), (0.55, 0.55, 0.75))
        ellipsoid(bm, (1.62 * s, -0.25, 2.45), (0.6, 0.6, 0.8))
        ellipsoid(bm, (1.66 * s, -0.35, 1.45), (0.55, 0.5, 0.4))
        claws(bm, (1.66 * s, -0.35, 1.3), s)
        ellipsoid(bm, (0.6 * s, 0.15, 1.75), (0.5, 0.55, 0.6))
        ellipsoid(bm, (0.55 * s, 0.05, 0.85), (0.35, 0.38, 0.5))
        ellipsoid(bm, (0.55 * s, -0.25, 0.2), (0.4, 0.6, 0.2))
    chain(bm, [(0, 0.7, 2.4), (0, 1.3, 2.5), (0, 1.8, 2.9), (0, 2.0, 3.4), (0, 1.8, 3.8)], 0.38, 0.15)


def v2_barrel(bm):
    ellipsoid(bm, (0, -0.1, 3.5), (1.35, 1.0, 1.25))
    ellipsoid(bm, (0, 0.0, 2.3), (0.9, 0.7, 0.55))
    ellipsoid(bm, (0, -0.72, 4.75), (0.6, 0.6, 0.55))
    ellipsoid(bm, (0, -1.28, 4.58), (0.35, 0.4, 0.3))
    for s in (1, -1):
        cone(bm, (0.38 * s, -0.6, 5.2), (0.5 * s, -0.55, 5.85), 0.2)
        ellipsoid(bm, (1.55 * s, -0.05, 3.7), (0.5, 0.5, 0.65))
        ellipsoid(bm, (1.6 * s, -0.15, 2.85), (0.5, 0.5, 0.6))
        ellipsoid(bm, (1.6 * s, -0.25, 2.1), (0.48, 0.45, 0.38))
        claws(bm, (1.6 * s, -0.25, 1.95), s)
        ellipsoid(bm, (0.6 * s, 0.05, 1.7), (0.55, 0.6, 0.6))
        ellipsoid(bm, (0.55 * s, 0.0, 0.85), (0.42, 0.42, 0.5))
        ellipsoid(bm, (0.55 * s, -0.25, 0.2), (0.42, 0.6, 0.2))
    chain(bm, [(0, 0.7, 2.4), (0, 1.25, 2.3), (0, 1.6, 2.6), (0, 1.75, 3.0)], 0.5, 0.25)


def v3_stalker(bm):
    ellipsoid(bm, (0, 0.1, 3.65), (1.0, 0.75, 1.35), rot=(35, 0, 0))
    ellipsoid(bm, (0, 0.05, 2.4), (0.7, 0.55, 0.55))
    ellipsoid(bm, (0, -0.9, 4.45), (0.5, 0.55, 0.48))
    ellipsoid(bm, (0, -1.4, 4.3), (0.25, 0.36, 0.22))
    for s in (1, -1):
        cone(bm, (0.32 * s, -0.8, 4.85), (0.45 * s, -0.7, 5.75), 0.18)
        ellipsoid(bm, (1.3 * s, -0.1, 3.5), (0.38, 0.38, 0.8))
        ellipsoid(bm, (1.45 * s, -0.3, 2.2), (0.33, 0.33, 0.85))
        ellipsoid(bm, (1.5 * s, -0.4, 1.1), (0.38, 0.35, 0.3))
        claws(bm, (1.5 * s, -0.4, 0.95), s, size=0.38)
        ellipsoid(bm, (0.5 * s, 0.15, 1.7), (0.38, 0.45, 0.65))
        ellipsoid(bm, (0.48 * s, 0.1, 0.8), (0.26, 0.28, 0.6))
        ellipsoid(bm, (0.48 * s, -0.25, 0.15), (0.3, 0.55, 0.15))
    chain(bm, [(0, 0.6, 2.5), (0, 1.4, 2.3), (0, 2.2, 2.1), (0, 2.8, 2.0)], 0.25, 0.08)


def v4_crescent(bm):
    ellipsoid(bm, (0, 0.35, 4.55), (1.35, 0.95, 0.95), rot=(35, 0, 0))  # crescent hump
    ellipsoid(bm, (0, -0.4, 3.5), (1.25, 0.8, 0.95))  # chest
    ellipsoid(bm, (0, 0.1, 2.25), (0.85, 0.6, 0.5))  # small hips
    ellipsoid(bm, (0, -0.9, 4.05), (0.6, 0.58, 0.55))  # head low and forward
    ellipsoid(bm, (0, -1.35, 3.9), (0.33, 0.38, 0.28))  # snout
    for s in (1, -1):
        cone(bm, (0.35 * s, -0.75, 4.5), (0.65 * s, -0.35, 5.05), 0.22)  # ears swept back
        ellipsoid(bm, (1.25 * s, -0.1, 4.05), (0.7, 0.7, 0.65))  # shoulder caps
        ellipsoid(bm, (1.45 * s, -0.15, 3.3), (0.5, 0.5, 0.6))
        ellipsoid(bm, (1.55 * s, -0.35, 2.55), (0.65, 0.65, 0.8))  # popeye forearm
        ellipsoid(bm, (1.6 * s, -0.5, 1.6), (0.62, 0.55, 0.42))  # big hands
        claws(bm, (1.6 * s, -0.5, 1.45), s, size=0.4)
        ellipsoid(bm, (0.55 * s, 0.15, 1.65), (0.5, 0.55, 0.55))
        ellipsoid(bm, (0.5 * s, 0.15, 0.85), (0.33, 0.36, 0.45))
        ellipsoid(bm, (0.5 * s, -0.25, 0.18), (0.42, 0.62, 0.18))
    chain(bm, [(0, 0.7, 2.35), (0, 1.25, 2.3), (0, 1.75, 2.6), (0, 2.0, 3.2), (0, 1.85, 3.7), (0, 1.5, 3.8), (0, 1.45, 3.5)], 0.45, 0.12)


def v5_mane(bm):
    ellipsoid(bm, (0, 0.0, 4.2), (1.75, 1.1, 0.8))  # mane collar
    ellipsoid(bm, (0, -0.1, 3.5), (1.1, 0.75, 0.75))
    ellipsoid(bm, (0, 0.0, 2.6), (0.6, 0.5, 0.6))  # narrow waist
    ellipsoid(bm, (0, -0.85, 4.4), (0.58, 0.58, 0.52))
    ellipsoid(bm, (0, -1.32, 4.25), (0.3, 0.38, 0.27))
    for s in (1, -1):
        cone(bm, (0.38 * s, -0.75, 4.85), (0.5 * s, -0.6, 5.6), 0.2)
        ellipsoid(bm, (1.55 * s, 0.0, 3.4), (0.48, 0.48, 0.7))
        ellipsoid(bm, (1.58 * s, -0.2, 2.45), (0.5, 0.5, 0.65))
        ellipsoid(bm, (1.6 * s, -0.3, 1.75), (0.5, 0.45, 0.38))
        claws(bm, (1.6 * s, -0.3, 1.6), s)
        ellipsoid(bm, (0.55 * s, 0.1, 1.75), (0.45, 0.5, 0.6))
        ellipsoid(bm, (0.5 * s, 0.05, 0.85), (0.32, 0.34, 0.5))
        ellipsoid(bm, (0.5 * s, -0.25, 0.18), (0.38, 0.58, 0.18))
    chain(bm, [(0, 0.6, 2.5), (0, 1.2, 2.6), (0, 1.7, 3.0), (0, 1.8, 3.5)], 0.35, 0.15)


VARIANTS = [
    ("V1_Gorilla", v1_gorilla),
    ("V2_Barrel", v2_barrel),
    ("V3_Stalker", v3_stalker),
    ("V4_Crescent", v4_crescent),
    ("V5_Mane", v5_mane),
]


def build_variants():
    objs = []
    for index, (name, fn) in enumerate(VARIANTS):
        bm = bmesh.new()
        fn(bm)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new("SS_Werewolf_" + name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        objs.append(obj)
    return objs


def contract_report(objs):
    carry = Vector((0, -1.5, 8.69))
    for obj in objs:
        vs = [v.co for v in obj.data.vertices]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        near = min((v - carry).length for v in vs)
        ok = lo.y >= -1.76 and hi.x - lo.x <= 6.31 and hi.z <= 8.19 and near >= 1.75
        print(f"CONTRACT {obj.name}: front {lo.y:.2f} width {hi.x - lo.x:.2f} top {hi.z:.2f} carryDist {near:.2f} -> {'OK' if ok else 'VIOLATION'}")


def place(objs, yaw_deg):
    n = len(objs)
    for i, obj in enumerate(objs):
        obj.location = ((i - (n - 1) / 2) * SPACING, 0, 0)
        obj.rotation_euler = (0, 0, math.radians(yaw_deg))


def setup_render(width, height, mode):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    shading = scene.display.shading
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    if mode == "silhouette":
        shading.light = "FLAT"
        shading.color_type = "SINGLE"
        shading.single_color = (0.0, 0.0, 0.0)
        scene.world.color = (1.0, 1.0, 1.0)
        shading.show_cavity = False
    elif mode == "shaded":
        shading.light = "STUDIO"
        shading.color_type = "SINGLE"
        shading.single_color = (0.55, 0.52, 0.5)
        scene.world.color = (0.82, 0.82, 0.85)
        shading.show_cavity = True
    elif mode == "night":
        shading.light = "STUDIO"
        shading.color_type = "SINGLE"
        shading.single_color = (0.22, 0.18, 0.16)
        scene.world.color = (0.09, 0.08, 0.13)
        shading.show_cavity = False
    scene.view_settings.view_transform = "Standard"


def camera(name, location, rotation_deg, ortho_scale=None, lens=None):
    cam_data = bpy.data.cameras.new(name)
    if ortho_scale:
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = ortho_scale
    else:
        cam_data.lens = lens or 24
    cam = bpy.data.objects.new(name, cam_data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = location
    cam.rotation_euler = [math.radians(a) for a in rotation_deg]
    bpy.context.scene.camera = cam
    return cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def ground():
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=60)
    mesh = bpy.data.meshes.new("Ground")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("SS_Ground_DoNotExport", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    require_background()
    os.makedirs(RENDERS, exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    reset_scene()
    objs = build_variants()
    contract_report(objs)
    row_width = SPACING * len(objs)
    front = camera("Cam_Front", (0, -60, 3.0), (90, 0, 0), ortho_scale=row_width)
    views = [("front", 0), ("34", -40), ("side", -90)]
    setup_render(2400, 520, "silhouette")
    for tag, yaw in views:
        place(objs, yaw)
        bpy.context.scene.camera = front
        render(os.path.join(RENDERS, f"passA_silhouette_{tag}.png"))
    setup_render(2400, 520, "shaded")
    for tag, yaw in views[:2]:
        place(objs, yaw)
        render(os.path.join(RENDERS, f"passA_shaded_{tag}.png"))
    # Gameplay distance: ground plane, perspective, night-ish value, characters ~22 studs away.
    place(objs, -25)
    g = ground()
    camera("Cam_Gameplay", (0, -34, 11), (74, 0, 0), lens=18)
    setup_render(1280, 720, "night")
    render(os.path.join(RENDERS, "passA_gameplay.png"))
    bpy.data.objects.remove(g, do_unlink=True)
    # Thumbnail: the silhouette row at phone size (~60 px per character).
    place(objs, -40)
    bpy.context.scene.camera = front
    setup_render(360, 78, "silhouette")
    render(os.path.join(RENDERS, "passA_thumb.png"))
    place(objs, 0)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
