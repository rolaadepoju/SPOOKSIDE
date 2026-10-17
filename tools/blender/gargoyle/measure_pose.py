"""Prints the lowest body point and the lowest fist/foot point of poses (background Blender).
blender -b <rig.blend> --python measure_pose.py -- pose[,pose...]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy
import gargoyle_poses as gp
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
body = bpy.data.objects["SS_Gargoyle_Default_Body"]
hand = {body.vertex_groups[n].index for n in ("LeftHand", "RightHand") if n in body.vertex_groups}
foot = {body.vertex_groups[n].index for n in ("LeftFoot", "RightFoot") if n in body.vertex_groups}
for pose in sys.argv[sys.argv.index("--") + 1].split(","):
    gp.apply(pose, arm)
    ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    src = body.data
    def low(gs):
        z = [me.vertices[v.index].co.z for v in src.vertices if any(g.group in gs and g.weight > 0.6 for g in v.groups)]
        return round(min(z), 2)
    print("MEAS", pose, "all", round(min(v.co.z for v in me.vertices), 2), "hand", low(hand), "foot", low(foot))
    ev.to_mesh_clear()
