"""Werewolf Pass J: gameplay-camera review (background Blender, never saves).

  blender -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend \
      --python tools/blender/werewolf/camera_review.py

Four werewolves in different poses (one carrying the pumpkin at the contract carry point, radius
1.25), plus player stand-ins, under night lighting, seen from:
  j1_follow  Roblox-like follow camera behind the local player (~13 studs back, 5 up, vFOV 70)
  j1_wide    a high wide view (~35 studs) of the whole cluster
  j1_back    from behind the werewolves (no eyes visible: does the silhouette alone still read?)
Checks: Werewolf vs Werewolf separation, pumpkin overlap with ears/hump/crest, readability of the
carrier, value separation from the ground at night.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import poses  # noqa: E402
import render_review as rr  # noqa: E402

CARRY = Vector((0, -1.5, 8.69))  # Blender space, relative to the werewolf origin (rig contract)
PUMPKIN_R = 1.25


def flat_mat(name, rgb, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.7
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def sphere(name, center, radii, mat, segs=20, rings=12):
    bm = bmesh.new()
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    for v in geom["verts"]:
        v.co = Vector(center) + Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth = True
    return obj


def player(location, yaw, mat):
    parts = [sphere("P_body", (0, 0, 2.6), (0.9, 0.55, 1.3), mat), sphere("P_head", (0, 0, 4.6), (0.62, 0.62, 0.62), mat),
             sphere("P_legL", (0.45, 0, 0.9), (0.32, 0.32, 0.9), mat), sphere("P_legR", (-0.45, 0, 0.9), (0.32, 0.32, 0.9), mat)]
    for p in parts:
        p.location = location
        p.rotation_euler = (0, 0, math.radians(yaw))


def duplicate_wolf(src_arm, kids):
    bpy.ops.object.select_all(action="DESELECT")
    src_arm.select_set(True)
    for k in kids:
        k.select_set(True)
    bpy.context.view_layer.objects.active = src_arm
    bpy.ops.object.duplicate(linked=False)
    return next(o for o in bpy.context.selected_objects if o.type == "ARMATURE")


def main():
    if not bpy.app.background:
        raise SystemExit("camera_review.py: background Blender only")
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
    scene.view_settings.view_transform = "AgX"
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.03, 0.04, 0.08, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
    base = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    kids = [o for o in bpy.data.objects if o.parent == base and o.type == "MESH"]
    layout = [((0, 0, 0), 0, "rest", True), ((-5.5, 3.0, 0), 25, "crouch", False), ((5.0, 4.5, 0), -20, "pounce_anticipation", False), ((1.5, 9.0, 0), 10, "arms_forward", False)]
    wolves = [base] + [duplicate_wolf(base, kids) for _ in layout[1:]]
    pumpkin_mat = flat_mat("Pumpkin", (0.9, 0.32, 0.03), emission=0.6)
    for arm, (loc, yaw, pose, carry) in zip(wolves, layout):
        arm.location = loc
        arm.rotation_euler = (0, 0, math.radians(yaw))
        bpy.context.view_layer.update()
        poses.apply(pose, arm)
        if carry:
            c = arm.matrix_world @ CARRY
            sphere("Pumpkin", c, (PUMPKIN_R, PUMPKIN_R, PUMPKIN_R * 0.85), pumpkin_mat)
    player_mat = flat_mat("PlayerClay", (0.35, 0.45, 0.65))
    player((1.0, -9.0, 0), 180, player_mat)  # local player, facing the pack
    player((-4.0, -6.5, 0), 160, player_mat)
    ground_mat = flat_mat("Ground", (0.09, 0.1, 0.09))
    g = rr.ground()
    g.data.materials.append(ground_mat)
    for name, kind, loc, energy, color in [("Moon", "SUN", (-7, -8, 12), 2.5, (0.62, 0.72, 1.0)), ("Lamp", "POINT", (6, -3, 6), 1800, (1.0, 0.6, 0.3))]:
        data = bpy.data.lights.new(name, kind)
        data.energy, data.color = energy, color
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    views = {
        "follow": ((1.5, -22.0, 7.5), (0.5, 2.0, 3.5), 70),
        "wide": ((22, -24, 26), (0, 3, 2), 40),
        "back": ((-3, 24, 7), (0, 3, 3.5), 60),
    }
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    for tag, (loc, target, vfov) in views.items():
        cam = rr.camera(loc, target)
        cam.data.sensor_fit = "VERTICAL"
        cam.data.angle = math.radians(vfov)
        rr.render(os.path.join(rr.RENDERS, f"j1_{tag}.png"))
    print("CAMREVIEW done")


main()
