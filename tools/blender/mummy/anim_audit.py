"""Mummy clip audit (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Default_Anim.blend \
      --python tools/blender/mummy/anim_audit.py -- <out.json> [clip,clip,...]

Per clip, per frame: max edge ratio vs rest (stretch: the whole body, and the arm/leg skin edges separately), the lowest
mesh vertex vs rest (ground), the arm-vs-lappet clipping (clip_mummy.measure, key frames only) and, for the carry clips, the
true-size Hero Pumpkin gap (>= 0.5 for every non-hand/forearm vertex, exact mesh-to-mesh; the pumpkin stays at the canonical
carry point, so the body's own root bounce counts), the hand gap and how much of the face the pumpkin hides from the front.
"""

import json
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_lib as al  # noqa: E402
import anim_pumpkin as apk  # noqa: E402
import clip_mummy as cm  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :]
OUT = os.path.abspath(argv[0])
ONLY = argv[1].split(",") if len(argv) > 1 else None
CARRY_CLIPS = ("SS_Mummy_Carry", "SS_Mummy_CarryRun")
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = bpy.data.objects["SS_Mummy_Default_Body"]
eyes = bpy.data.objects["SS_Mummy_Default_Eyes"]
me = body.data
NV = len(me.vertices)

gn = {g.index: g.name for g in body.vertex_groups}
W = {}
for v in me.vertices:
    for g in v.groups:
        W.setdefault(gn[g.group], np.zeros(NV))[v.index] = g.weight


def wsum(pred):
    t = np.zeros(NV)
    for n, w in W.items():
        if pred(n):
            t += w
    return t


HAND = wsum(lambda n: n.endswith("Hand")) > 0.5
HANDFORE = wsum(lambda n: n.endswith(("Hand", "LowerArm"))) > 0.5
LIMB = wsum(lambda n: n.endswith(("UpperArm", "LowerArm", "UpperLeg", "LowerLeg")) and not n.startswith("X_")) > 0.15
ed = np.empty(len(me.edges) * 2, np.int32)
me.edges.foreach_get("vertices", ed)
ed = ed.reshape(-1, 2)
lt = me.copy()
lt.calc_loop_triangles()
TRIS = np.empty(len(lt.loop_triangles) * 3, np.int32)
lt.loop_triangles.foreach_get("vertices", TRIS)
TRIS = TRIS.reshape(-1, 3)
bpy.data.meshes.remove(lt)

arm.animation_data_create()
arm.animation_data.action = None
for pb in arm.pose.bones:
    pb.matrix_basis = Matrix.Identity(4)
arm.data.pose_position = "REST"
bpy.context.view_layer.update()
REST = apk.coords(body)
arm.data.pose_position = "POSE"
bpy.context.view_layer.update()
REST_LEN = np.linalg.norm(REST[ed[:, 0]] - REST[ed[:, 1]], axis=1)
OK = REST_LEN > 0.05
LIMB_E = LIMB[ed[:, 0]] & LIMB[ed[:, 1]] & OK
REST_MINZ = float(REST[:, 2].min())
proot, pmeshes = apk.load_pumpkin()
PV, PT, off = [], [], 0
for o in pmeshes:
    c = apk.coords(o)
    m2 = o.data
    m2.calc_loop_triangles()
    t = np.empty(len(m2.loop_triangles) * 3, np.int32)
    m2.loop_triangles.foreach_get("vertices", t)
    PV.append(c)
    PT.append(t.reshape(-1, 3) + off)
    off += len(c)
PV, PT = np.vstack(PV), np.vstack(PT)
PTREE = BVHTree.FromPolygons([tuple(map(float, c)) for c in PV], [tuple(map(int, t)) for t in PT])
FRONT_DIR = Vector(al.cam_pos(0, 20)[0]) - Vector((0, 0, 3.6))
FRONT_DIR.normalize()


def mesh_gap(co, mask):
    best = 1e9
    for i in np.where(mask)[0]:
        d = PTREE.find_nearest(Vector(co[i]))[3]
        if d is not None and d < best:
            best = d
    sel = mask[TRIS[:, 0]] & mask[TRIS[:, 1]] & mask[TRIS[:, 2]]
    if sel.any():
        bt = BVHTree.FromPolygons([tuple(map(float, c)) for c in co], [tuple(map(int, t)) for t in TRIS[sel]])
        for p in PV[::3]:
            d = bt.find_nearest(Vector(p))[3]
            if d is not None and d < best:
                best = d
    return best


def face_hidden(eco):
    """Share of the face (eyes mesh) vertices whose ray toward the front-high camera meets the pumpkin."""
    pts = eco[:: max(1, len(eco) // 300)]
    hit = 0
    for p in pts:
        h = PTREE.ray_cast(Vector(p) + FRONT_DIR * 0.02, FRONT_DIR)
        hit += h[0] is not None
    return 100.0 * hit / len(pts)


def audit_frame(clip, f, do_clip):
    co = apk.coords(body)
    r = np.linalg.norm(co[ed[:, 0]] - co[ed[:, 1]], axis=1)[OK] / REST_LEN[OK]
    rl = np.linalg.norm(co[ed[LIMB_E, 0]] - co[ed[LIMB_E, 1]], axis=1) / REST_LEN[LIMB_E]
    out = {"f": f, "stretch": float(r.max()), "stretch_limb": float(rl.max()), "minz": float(co[:, 2].min()) - REST_MINZ}
    if clip in CARRY_CLIPS:
        out["gap"] = mesh_gap(co, ~HANDFORE)
        out["hand_gap"] = mesh_gap(co, HAND)
        out["face_hidden"] = face_hidden(apk.coords(eyes))
    if do_clip:
        m = cm.measure()
        out["cloth_in"] = [m["cloth_in"][0], m["cloth_in"][1]]
        out["solid_in"] = [m["solid_in"][0], m["solid_in"][1]]
        out["sep"] = m["sep"] if m["sep"] < 1e8 else None
    return out


def main():
    al.require_background()
    results = {}
    for act in sorted((a for a in bpy.data.actions if a.name.startswith("SS_Mummy_")), key=lambda a: a.name):
        if ONLY and act.name not in ONLY:
            continue
        arm.animation_data.action = act
        a, b = (int(x) for x in act.frame_range)
        keys = {int(round(kp.co.x)) for fc in al.fcurves(act) for kp in fc.keyframe_points}
        frames = []
        for f in range(a, b + 1):
            scene.frame_set(f)
            bpy.context.view_layer.update()
            frames.append(audit_frame(act.name, f, f in keys))
        results[act.name] = frames
        s = max(x["stretch"] for x in frames)
        sl = max(x["stretch_limb"] for x in frames)
        extra = ""
        if act.name in CARRY_CLIPS:
            extra = " gap_min=%.2f hand_min=%.2f face_hidden_max=%.1f%%" % (
                min(x["gap"] for x in frames), min(x["hand_gap"] for x in frames), max(x["face_hidden"] for x in frames))
        ci = max((x.get("cloth_in", [0, 0])[0] + x.get("solid_in", [0, 0])[0] for x in frames), default=0)
        print("AUDIT %-22s stretch=%.2f limb=%.2f minz=%.2f clipverts=%d%s" % (act.name, s, sl, min(x["minz"] for x in frames), ci, extra))
    arm.animation_data.action = None
    with open(OUT, "w") as fh:
        json.dump(results, fh)
    print("WROTE", OUT)


main()
