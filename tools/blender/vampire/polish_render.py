"""Vampire polish renders (background Blender only, never saves). Same Workbench review lighting as review_final.py.

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default_Anim.blend \
      --python tools/blender/vampire/polish_render.py -- <mode> <out_dir> [prefix]

modes:
  heads    the head and collar, front / 3/4 / back / side close-ups tiled   -> <prefix>heads.png
  views    full body front, 3/4, side, back                                  -> <prefix>views.png
  frames   <clip> f0,f1,... full body frames of a clip                      (extra args: clip frames [side|front|34])
  legs     lower body close-ups of a clip's frames                          (extra args: clip frames)
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
MODE, OUT = argv[0], os.path.abspath(argv[1])
PREFIX = argv[2] if len(argv) > 2 and MODE in ("heads", "views") else ""
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene


def arm():
    return next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)


def pose(clip, frame):
    a = arm()
    if a is None:
        return
    a.animation_data_create()
    a.animation_data.action = bpy.data.actions[clip] if clip else None
    scene.frame_set(frame)
    bpy.context.view_layer.update()


def shoot(path, w, h, cam_loc, target, ortho, mode="night", rot_z=0.0):
    a = arm()
    if a is not None:
        pass
    rv.camera(cam_loc, target, ortho=ortho)
    rv.setup(w, h, mode)
    scene.display.shading.color_type = os.environ.get("POLISH_COLOR", "TEXTURE")
    rv.render(path)


def cam_at(az_deg, dist=60.0, z=3.4):
    az = math.radians(az_deg)
    return (math.sin(az) * dist, -math.cos(az) * dist, z)


def clean(paths):
    for p in paths:
        os.remove(p)


def heads():
    ps = []
    for i, az in enumerate((0, 35, 90, 145, 180)):
        p = os.path.join(OUT, f"_h{i}.png")
        shoot(p, 600, 600, cam_at(az, z=5.2), (0, 0, 5.2), 4.8)
        ps.append(p)
    rv.tile(ps, os.path.join(OUT, PREFIX + "heads.png"), 5)
    clean(ps)


def views():
    ps = []
    for i, az in enumerate((0, 35, 90, 180)):
        p = os.path.join(OUT, f"_v{i}.png")
        shoot(p, 560, 760, cam_at(az, z=3.4), (0, 0, 3.4), 8.2)
        ps.append(p)
    rv.tile(ps, os.path.join(OUT, PREFIX + "views.png"), 4)
    clean(ps)


def frames(zoom_legs=False):
    clip = argv[2]
    fr = [int(x) for x in argv[3].split(",")]
    az = {"front": 0, "34": 35, "side": 90}.get(argv[4] if len(argv) > 4 else "34", 35)
    ps = []
    for f in fr:
        pose(clip, f)
        p = os.path.join(OUT, f"_f{f}.png")
        if zoom_legs:
            shoot(p, 520, 520, cam_at(az, z=1.4), (0, 0, 1.4), 4.2)
        else:
            zz, oo = float(os.environ.get("FRAME_Z", 2.9)), float(os.environ.get("FRAME_ORTHO", 10.4))
            shoot(p, 520, 640, cam_at(az, z=zz), (0, 0, zz), oo)
        ps.append(p)
    rv.tile(ps, os.path.join(OUT, PREFIX + (f"legs_{clip}" if zoom_legs else f"frames_{clip}") + ".png"), min(len(ps), 6))
    clean(ps)


if MODE == "heads":
    heads()
elif MODE == "views":
    views()
elif MODE == "frames":
    frames()
elif MODE == "legs":
    frames(True)
