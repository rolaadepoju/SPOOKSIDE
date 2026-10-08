"""Measure the gap between the posed werewolf mesh and the carried pumpkin, per pose.

  blender -b --factory-startup <skin.blend> --python tools/blender/werewolf/carry_clearance.py

The pumpkin rides the gameplay carry point (Blender (0, -1.5, 8.69) relative to the root, radius
1.25). The carry point follows the HumanoidRootPart position but not the visual pose, so posed
geometry (raised arms, pitched head) can approach it. Prints gap = min distance - radius per pose;
the validator's rest-pose rule is gap >= 0.5.
"""
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import poses  # noqa: E402

CARRY = Vector((0, -1.5, 8.69))
RADIUS = 1.25


def main():
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
    for name in poses.POSES:
        poses.apply(name, arm)
        # the carry point follows the root's translation only (gameplay), not its pose rotation
        root = arm.pose.bones["HumanoidRootPart"]
        carry = CARRY + (arm.matrix_world @ root.head - arm.matrix_world @ root.bone.head_local)
        best, where = 1e9, None
        dg = bpy.context.evaluated_depsgraph_get()
        for o in meshes:
            ev = o.evaluated_get(dg)
            mesh = ev.to_mesh()
            for v in mesh.vertices:
                p = ev.matrix_world @ v.co
                d = (p - carry).length
                if d < best:
                    best, where = d, p
            ev.to_mesh_clear()
        gap = best - RADIUS
        print(f"CARRY {name:22s} gap={gap:5.2f} {'OK' if gap >= 0.5 else 'LOW' if gap > 0 else 'OVERLAP'} nearest=({where.x:.2f},{where.y:.2f},{where.z:.2f})")


main()
