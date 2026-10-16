"""Contact sheet of poses or clip frames (background Blender only, never saves).

  blender -b --factory-startup <skin.blend> --python tools/blender/vampire/contact_vampire.py -- <out.png> <view> <cols> <spec>...

spec: a pose name from vampire_poses, or "Clip@frame" (needs the animation blend: the action is evaluated at the
frame). view: front, 34, side, back. Tiles are 400x520, Workbench review lighting with the baked textures.
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "werewolf"))
import render_review as rr  # noqa: E402
import vampire_poses as vp  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :]
OUT, VIEW, COLS, SPECS = argv[0], argv[1], int(argv[2]), argv[3:]
TW, TH = 400, 520


def read(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    return a


def main():
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    tmp = OUT + ".tmp.png"
    tiles = []
    for spec in SPECS:
        if "@" in spec:
            clip, frame = spec.split("@")
            arm.animation_data_create()
            arm.animation_data.action = bpy.data.actions[clip]
            bpy.context.scene.frame_set(int(frame))
            bpy.context.view_layer.update()
        else:
            if arm.animation_data:
                arm.animation_data.action = None
            vp.apply(spec, arm)
        root = arm.pose.bones["HumanoidRootPart"]
        off = arm.matrix_world @ root.head - arm.matrix_world @ root.bone.head_local
        for c in [o for o in bpy.data.objects if o.name.startswith("ReviewCam")]:
            bpy.data.objects.remove(c, do_unlink=True)
        rr.setup(TW, TH, "studio")
        ang = {"front": 0, "34": 35, "side": 90, "back": 180}[VIEW]
        loc, tgt = rr.orbit(ang, distance=12, height=3.6, target_z=3.5)
        rr.camera(Vector3(loc) + Vector3((off.x, off.y, 0)), Vector3(tgt) + Vector3((off.x, off.y, 0)), lens=50)
        bpy.context.scene.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        tiles.append(read(tmp))
    os.remove(tmp)
    rows = (len(tiles) + COLS - 1) // COLS
    sheet = np.ones((rows * TH, COLS * TW, 4), dtype=np.float32)
    for i, t in enumerate(tiles):
        r, c = divmod(i, COLS)
        sheet[(rows - 1 - r) * TH : (rows - r) * TH, c * TW : (c + 1) * TW] = t
    img = bpy.data.images.new("sheet", COLS * TW, rows * TH, alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = OUT
    img.file_format = "PNG"
    img.save()
    print("sheet", OUT)


from mathutils import Vector as Vector3  # noqa: E402

main()


