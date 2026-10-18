"""Mummy clip review sheets (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Default_Anim.blend \
      --python tools/blender/mummy/review_anim.py -- <out_dir> <audit.json> [clip,clip,...]

Writes <out_dir>/<clip>_strip.png (6-10 key frames from the 3/4-back-high gameplay camera, a front row for the menu
clips, plus one side row), carry_sheet.png (Carry and CarryRun with the true-size Hero Pumpkin and the gap printed) and
anim_contact_sheet.png (every clip, six frames each). Frame numbers and pose markers are printed on the tiles. The
audit.json comes from anim_audit.py.
"""

import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_lib as al  # noqa: E402
import anim_pumpkin as apk  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :]
OUT = os.path.abspath(argv[0])
AUDIT = json.load(open(argv[1])) if len(argv) > 1 and os.path.exists(argv[1]) else {}
ONLY = argv[2].split(",") if len(argv) > 2 else None
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
arm.animation_data_create()
CARRY_CLIPS = ("SS_Mummy_Carry", "SS_Mummy_CarryRun")
MENU_CLIPS = ("SS_Mummy_Select", "SS_Mummy_Ready", "SS_Mummy_TopKeepers", "SS_Mummy_Mastery")
proot, pmeshes = apk.load_pumpkin()
apk.show_pumpkin(proot, pmeshes, False)
al.setup_scene(300, 380)


def key_frames(act):
    return sorted({int(round(kp.co.x)) for fc in al.fcurves(act) for kp in fc.keyframe_points})


def pick(frames, n):
    if len(frames) <= n:
        return frames
    step = (len(frames) - 1) / (n - 1)
    return sorted({frames[round(i * step)] for i in range(n)})


def tile_frames(act, frames, view, path_prefix, ortho, lines_for, size=(300, 380)):
    al.setup_scene(*size)
    paths = []
    marks = {}
    for m in act.pose_markers:
        marks.setdefault(int(m.frame), []).append(m.name)
    for f in frames:
        scene.frame_set(f)
        bpy.context.view_layer.update()
        al.set_camera(view, ortho)
        al.label(lines_for(f, marks), size=0.32)
        p = f"{path_prefix}_{view if isinstance(view, str) else 'v'}_{f:03d}.png"
        al.render(p)
        paths.append(p)
    al.clear_labels()
    return paths


def lines(act):
    def fn(f, marks):
        out = ["f%d  %s" % (f, " ".join(marks.get(f, [])))]
        return out

    return fn


def clip_strip(act):
    arm.animation_data.action = act
    kf = key_frames(act)
    frames = pick(kf, 10)
    base = os.path.join(OUT, "_" + act.name)
    rows = []
    views = [("gameplay", al.VIEWS["gameplay"][0] and "gameplay")]
    framing = (al.cam_pos(150, 28, tgt=(0, 0, 3.4)), 9.8)
    paths = []
    ptr = tile_frames(act, frames, framing[0], base + "_g", framing[1], lines(act))
    paths += ptr
    if act.name in MENU_CLIPS:
        paths += tile_frames(act, frames, al.cam_pos(32, -5, tgt=(0, 0, 3.4)), base + "_f", 9.8, lambda f, m: ["front f%d" % f])
    paths += tile_frames(act, frames, al.cam_pos(-90, 6, tgt=(0, 0, 3.4)), base + "_s", 9.8, lambda f, m: ["side f%d" % f])
    cols = len(frames)
    # pad each row to the same number of columns by tiling per row
    rows_n = len(paths) // cols
    row_imgs = []
    for r in range(rows_n):
        row_imgs.append(al.tile(paths[r * cols : (r + 1) * cols], base + f"_row{r}.png", cols))
    out = os.path.join(OUT, act.name.replace("SS_Mummy_", "") + "_strip.png")
    al.tile(row_imgs, out, 1)
    for p in paths + row_imgs:
        os.remove(p)
    print("STRIP", out, frames)
    return frames


def carry_sheet():
    apk.show_pumpkin(proot, pmeshes, True)
    cells = []
    plan = [("SS_Mummy_Carry", [0, 36]), ("SS_Mummy_CarryRun", [0, 2, 4, 6, 8, 10])]
    views = [("gameplay", al.cam_pos(150, 28, tgt=(0, 0, 5.0)), 13.5), ("front", al.cam_pos(0, 20, tgt=(0, 0, 5.0)), 13.5), ("side", al.cam_pos(-90, 8, tgt=(0, 0, 5.0)), 13.5)]
    frames = [(c, f) for c, fs in plan for f in fs]
    rowpaths = []
    for vname, cam, ortho in views:
        paths = []
        for clip, f in frames:
            act = bpy.data.actions[clip]
            arm.animation_data.action = act
            scene.frame_set(f)
            bpy.context.view_layer.update()
            al.setup_scene(260, 380)
            al.set_camera(cam, ortho)
            rec = AUDIT.get(clip, [])
            rec = next((x for x in rec if x["f"] == f), None)
            txt = ["%s f%d %s" % (clip.replace("SS_Mummy_", ""), f, vname)]
            if rec and "gap" in rec:
                txt.append("gap %.2f  hands %.2f  face hid %.0f%%" % (rec["gap"], rec["hand_gap"], rec["face_hidden"]))
            al.label(txt, size=0.3)
            p = os.path.join(OUT, f"_c_{vname}_{clip}_{f}.png")
            al.render(p)
            paths.append(p)
        rowpaths.append(al.tile(paths, os.path.join(OUT, f"_crow_{vname}.png"), len(paths)))
        for p in paths:
            os.remove(p)
    out = os.path.join(OUT, "carry_sheet.png")
    al.tile(rowpaths, out, 1)
    for p in rowpaths:
        os.remove(p)
    apk.show_pumpkin(proot, pmeshes, False)
    print("CARRY SHEET", out)


def contact_sheet():
    rows = []
    cam, ortho = al.cam_pos(150, 28, tgt=(0, 0, 3.4)), 9.8
    for act in sorted((a for a in bpy.data.actions if a.name.startswith("SS_Mummy_")), key=lambda a: a.name):
        arm.animation_data.action = act
        frames = pick(key_frames(act), 8)
        al.setup_scene(200, 250)
        paths = []
        carry = act.name in CARRY_CLIPS
        apk.show_pumpkin(proot, pmeshes, carry)
        for f in frames:
            scene.frame_set(f)
            bpy.context.view_layer.update()
            if carry:
                al.set_camera(al.cam_pos(150, 28, tgt=(0, 0, 5.0)), 13.5)
            else:
                al.set_camera(cam, ortho)
            al.label(["%s f%d" % (act.name.replace("SS_Mummy_", ""), f)], size=0.4)
            p = os.path.join(OUT, f"_k_{act.name}_{f}.png")
            al.render(p)
            paths.append(p)
        rows.append(al.tile(paths, os.path.join(OUT, f"_krow_{act.name}.png"), 8))
        for p in paths:
            os.remove(p)
    out = os.path.join(OUT, "anim_contact_sheet.png")
    al.tile(rows, out, 1)
    for p in rows:
        os.remove(p)
    apk.show_pumpkin(proot, pmeshes, False)
    print("CONTACT", out)


def main():
    al.require_background()
    acts = sorted((a for a in bpy.data.actions if a.name.startswith("SS_Mummy_")), key=lambda a: a.name)
    for act in acts:
        if ONLY and act.name not in ONLY:
            continue
        clip_strip(act)
    if not ONLY or any(c in ONLY for c in CARRY_CLIPS):
        carry_sheet()
    if not ONLY:
        contact_sheet()


main()
