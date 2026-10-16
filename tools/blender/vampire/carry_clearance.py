"""Carry clearance of the posed Vampire (the werewolf carry_clearance.py approach, background Blender only).

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default.blend \
      --python tools/blender/vampire/carry_clearance.py -- [pose,pose,...]

The pumpkin rides the gameplay carry point (Blender (0, -1.5, 8.69) relative to the root, radius 1.25); it follows
the HumanoidRootPart translation but not the visual pose. Prints gap = min distance - radius per pose (rule: rest
gap >= 0.5). Default poses: rest, idle, carry and the Bat Burst key poses.
"""

import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import vampire_poses as vp  # noqa: E402

CARRY = Vector((0, -1.5, 8.69))
RADIUS = 1.25
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []


def measure(arm, meshes):
    root = arm.pose.bones["HumanoidRootPart"]
    carry = CARRY + (arm.matrix_world @ root.head - arm.matrix_world @ root.bone.head_local)
    best, where = 1e9, None
    dg = bpy.context.evaluated_depsgraph_get()
    for o in meshes:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        for v in me.vertices:
            p = ev.matrix_world @ v.co
            d = (p - carry).length
            if d < best:
                best, where = d, p
        ev.to_mesh_clear()
    return best - RADIUS, where


def main():
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
    names = argv[0].split(",") if argv else [
        "rest", "idle_a", "idle_b", "carry_a", "carry_b", "run_contact_l", "run_push_l", "burst_crouch", "burst_launch",
        "burst_flight", "burst_land", "select_b", "top_b", "mastery_b", "stress_arms_up", "stress_headturn", "stress_crouch",
    ]
    for name in names:
        vp.apply(name, arm)
        gap, where = measure(arm, meshes)
        tag = "OK" if gap >= 0.5 else "LOW" if gap > 0 else "OVERLAP"
        print(f"CARRY {name:18s} gap={gap:5.2f} {tag} nearest=({where.x:.2f},{where.y:.2f},{where.z:.2f})")


main()
