"""Close-ups of chosen clip frames at the gameplay camera (and a front/side view), to judge shoulder and elbow pinches by eye.

  blender -b --factory-startup <Anim.blend> --python tools/blender/mummy/closeup_anim.py -- <out.png> Clip:frame [Clip:frame ...]
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_lib as al  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1 :]
out = os.path.abspath(args[0])
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
arm.animation_data_create()
al.setup_scene(420, 420)
tmp, rows = [], []
for spec in args[1:]:
    clip, f = spec.split(":")
    arm.animation_data.action = bpy.data.actions["SS_Mummy_" + clip]
    bpy.context.scene.frame_set(int(f))
    bpy.context.view_layer.update()
    paths = []
    for tag, cam in (("gameplay", al.cam_pos(150, 28, tgt=(0, 0, 3.8))), ("front", al.cam_pos(32, -5, tgt=(0, 0, 3.8))), ("side", al.cam_pos(-90, 8, tgt=(0, 0, 3.8)))):
        al.set_camera(cam, 5.6)
        al.label(["%s f%s %s" % (clip, f, tag)], size=0.22)
        p = out + f"_{clip}_{f}_{tag}.png"
        al.render(p)
        paths.append(p)
    rows.append(al.tile(paths, out + f"_r_{clip}_{f}.png", 3))
    tmp += paths
al.tile(rows, out, 1)
for p in tmp + rows:
    os.remove(p)
