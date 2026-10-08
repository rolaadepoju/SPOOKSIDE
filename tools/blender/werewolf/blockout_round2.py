"""Werewolf Pass A, round 2: refine the strongest round-1 direction (V4 Crescent) and compare.

Background Blender only:
  blender -b --factory-startup --python tools/blender/werewolf/blockout_round2.py

Round-1 critique (docs/art/werewolf/werewolf-production.md): every variant read as gorilla/bear,
ears and snout too weak, legs read as stacked R15 capsules, V4's hump hid the head from the front.
Round 2 keeps V4's crescent mass but: lowers the hump so tall outward ears break above it, pushes the
snout, adds carved fur-clump silhouette breakers, haunch legs under a fur skirt and a low tail with
a curl tip. Bodies are voxel-remeshed + smoothed into one sculpted mass; accents stay sharp.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blockout_variants as bv  # noqa: E402

BLEND_OUT = os.path.join(bv.REPO, "art", "blender", "monsters", "werewolf", "explore", "SS_Werewolf_PassA_Round2.blend")


def hunter_body(bm, low=False):
    dz = -0.25 if low else 0.0
    bv.ellipsoid(bm, (0, 0.4, 4.6 + dz * 0.4), (1.3, 0.95, 0.85), rot=(30, 0, 0))  # crescent hump
    bv.ellipsoid(bm, (0, -0.45, 3.55), (1.2, 0.8, 0.95))  # chest
    bv.ellipsoid(bm, (0, -0.05, 2.65), (0.8, 0.6, 0.55))  # belly
    bv.ellipsoid(bm, (0, 0.15, 2.15), (0.85, 0.65, 0.45))  # pelvis
    bv.ellipsoid(bm, (0, -0.7, 4.15 + dz), (0.5, 0.45, 0.45))  # neck bridge
    bv.ellipsoid(bm, (0, -0.95, 4.35 + dz), (0.58, 0.55, 0.52))  # head
    bv.ellipsoid(bm, (0, -1.33, 4.15 + dz), (0.32, 0.4, 0.27))  # muzzle (tip ~ -1.73)
    bv.ellipsoid(bm, (0, -1.15, 3.92 + dz), (0.3, 0.32, 0.2))  # jaw
    hand_z = 1.3 if low else 1.55
    for s in (1, -1):
        bv.ellipsoid(bm, (1.2 * s, -0.15, 4.1), (0.75, 0.7, 0.65))  # shoulder mass
        bv.ellipsoid(bm, (1.45 * s, -0.15, 3.35), (0.5, 0.5, 0.62))  # upper arm
        bv.ellipsoid(bm, (1.55 * s, -0.35, 2.5 - (0.15 if low else 0)), (0.62, 0.62, 0.8))  # forearm
        bv.ellipsoid(bm, (1.6 * s, -0.5, hand_z), (0.6, 0.55, 0.42))  # hand
        bv.ellipsoid(bm, (0.6 * s, 0.25, 1.7), (0.55, 0.62, 0.6), rot=(15, 0, 0))  # haunch
        bv.ellipsoid(bm, (0.52 * s, 0.25, 0.8), (0.3, 0.32, 0.5))  # shin
        bv.ellipsoid(bm, (0.52 * s, -0.2, 0.18), (0.4, 0.62, 0.18))  # paw
    bv.chain(bm, [(0, 0.75, 2.3), (0, 1.3, 2.0), (0, 1.85, 1.75), (0, 2.3, 1.85), (0, 2.5, 2.25), (0, 2.35, 2.6), (0, 2.1, 2.55)], 0.5, 0.15)


def hunter_accents(bm, low=False):
    dz = -0.25 if low else 0.0
    hand_z = 1.3 if low else 1.55
    for s in (1, -1):
        bv.cone(bm, (0.38 * s, -0.85, 4.72 + dz), (0.78 * s, -0.62, 5.85 + dz * 0.5), 0.26)  # ears: tall, outward
        bv.cone(bm, (0.48 * s, -0.85, 4.2 + dz), (0.98 * s, -0.68, 4.02 + dz), 0.19)  # cheek ruff
        bv.cone(bm, (0.48 * s, -0.78, 3.98 + dz), (0.86 * s, -0.55, 3.72 + dz), 0.17)
        bv.cone(bm, (1.45 * s, 0.05, 4.4), (1.98 * s, 0.45, 4.62), 0.3)  # shoulder clumps
        bv.cone(bm, (1.1 * s, 0.5, 4.85), (1.42 * s, 1.1, 5.02), 0.3)
        bv.cone(bm, (1.75 * s, 0.0, 2.95), (2.12 * s, 0.38, 2.78), 0.18)  # elbow tufts
        bv.cone(bm, (0.85 * s, 0.35, 2.05), (1.12 * s, 0.55, 1.62), 0.22)  # hip skirt clumps
        bv.claws(bm, (1.6 * s, -0.5, hand_z - 0.15), s, size=0.45)
    bv.cone(bm, (0, 0.95, 4.95), (0, 1.45, 5.05), 0.3)  # back ridge clumps
    bv.cone(bm, (0, 1.2, 4.4), (0, 1.75, 4.35), 0.28)
    bv.cone(bm, (0, 0.2, 2.15), (0, 0.15, 1.65), 0.25)  # front skirt clump


def sculpt_object(name, body_fn, accent_fn, voxel=0.05):
    bm = bmesh.new()
    body_fn(bm)
    mesh = bpy.data.meshes.new(name + "_Body")
    bm.to_mesh(mesh)
    bm.free()
    body = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(body)
    remesh = body.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = voxel
    smooth = body.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = 0.8
    smooth.iterations = 12
    depsgraph = bpy.context.evaluated_depsgraph_get()
    evaluated = body.evaluated_get(depsgraph)
    baked = bpy.data.meshes.new_from_object(evaluated)
    body.modifiers.clear()
    body.data = baked
    bm = bmesh.new()
    bm.from_mesh(body.data)
    accent_fn(bm)
    bm.to_mesh(body.data)
    bm.free()
    return body


def legacy(name, fn):
    bm = bmesh.new()
    fn(bm)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    bv.require_background()
    bv.reset_scene()
    objs = [
        legacy("SS_Werewolf_V4_Crescent", bv.v4_crescent),
        sculpt_object("SS_Werewolf_V6_Hunter", hunter_body, hunter_accents),
        sculpt_object("SS_Werewolf_V7_Prowler", lambda bm: hunter_body(bm, low=True), lambda bm: hunter_accents(bm, low=True)),
    ]
    bv.contract_report(objs)
    row = bv.SPACING * len(objs)
    front = bv.camera("Cam_Front", (0, -60, 3.0), (90, 0, 0), ortho_scale=row)
    views = [("front", 0), ("34", -40), ("side", -90)]
    bv.setup_render(1500, 560, "silhouette")
    for tag, yaw in views:
        bv.place(objs, yaw)
        bpy.context.scene.camera = front
        bv.render(os.path.join(bv.RENDERS, f"passA2_silhouette_{tag}.png"))
    bv.setup_render(1500, 560, "shaded")
    for tag, yaw in views:
        bv.place(objs, yaw)
        bv.render(os.path.join(bv.RENDERS, f"passA2_shaded_{tag}.png"))
    bv.place(objs, -25)
    g = bv.ground()
    bv.camera("Cam_Gameplay", (0, -26, 10), (72, 0, 0), lens=18)
    bv.setup_render(1280, 720, "night")
    bv.render(os.path.join(bv.RENDERS, "passA2_gameplay.png"))
    bpy.data.objects.remove(g, do_unlink=True)
    bv.place(objs, -40)
    bpy.context.scene.camera = front
    bv.setup_render(240, 90, "silhouette")
    bv.render(os.path.join(bv.RENDERS, "passA2_thumb.png"))
    bv.place(objs, 0)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
