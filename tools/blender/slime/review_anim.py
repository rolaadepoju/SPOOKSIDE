"""Slime animation review (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/slime/default/SS_Slime_Default_Anim.blend \
      --python tools/blender/slime/review_anim.py -- <out_dir> [strips|metrics|all]

strips  : per-clip key-pose strip (8 gameplay-camera frames [3/4-back-high] + 1 side view) -> strip_<clip>.png, anim_contact_sheet.png
metrics : carry gap on EVERY Carry/CarryRun frame (true-size Hero Pumpkin v2 at the carry point, gap = min distance to every
          non-hand/forearm vertex), stretch audit (max edge ratio vs rest per clip, flag > 1.5) -> anim_metrics.json,
          stretch_audit.md, carry_sheet.png
"""

import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :]
OUT = os.path.abspath(argv[0])
MODE = argv[1] if len(argv) > 1 else "all"
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
CARRY_C = Vector((0, -1.5, 8.6924))
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_Body"))
arm.animation_data_create()
DEV = "SS_Slime_SludgeSlide_Preview"
PRESENT = ("Select", "Ready", "TopKeepers", "Mastery")
KEYS = {
    "Idle": [0, 9, 18, 27, 36, 45, 54, 63], "Run": [0, 2, 4, 6, 8, 10, 12, 14], "Carry": [0, 10, 20, 30, 40, 50, 60, 70],
    "CarryRun": [0, 2, 4, 6, 8, 10, 12, 14], "SludgeSlide_Preview": [0, 3, 6, 10, 14, 18, 22, 26],
    "Select": [0, 15, 30, 48, 72, 84, 96, 108], "Ready": [0, 4, 6, 9, 12, 15, 20, 30], "TopKeepers": [0, 8, 15, 22, 30, 38, 45, 52],
    "Mastery": [0, 6, 12, 22, 34, 46, 58, 70],
}


def clip(name):
    a = bpy.data.actions["SS_Slime_" + name]
    arm.animation_data.action = a
    return a


def set_frame(f):
    scene.frame_set(f)
    bpy.context.view_layer.update()


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


CAMS = {
    "back34_high": ((-38, 42, 28.0), (0, 0, 4.2)),
    "front_high": ((0, -48, 30.0), (0, 0, 6.0)),
    "side": ((60, 0, 5.0), (0, 0, 5.0)),
    "front34": ((14, -46, 3.2), (0, 0, 4.4)),
    "front": ((0, -60, 4.4), (0, 0, 4.4)),
}


def shot(path, view, lines, w=400, h=480, ortho=13.0):
    clear_labels()
    for i, (txt, size) in enumerate(lines):
        lb = rv.label(txt, 0, z=-0.95 - i * 1.0, size=size)
        if view == "side":
            lb.rotation_euler = (math.radians(90), 0, math.radians(90))
            lb.location = (0, 0, -0.95 - i * 1.0)
    loc, tgt = CAMS[view]
    rv.camera(loc, tgt, ortho=ortho)
    rv.setup(w, h, "night")
    scene.display.shading.color_type = "TEXTURE"
    rv.render(path)


def strips():
    sheets = []
    for name, frames in KEYS.items():
        a = clip(name)
        paths = []
        dev = name == "SludgeSlide_Preview"
        for k, f in enumerate(frames + [frames[3]]):
            set_frame(f)
            view = "side" if k == len(frames) else ("front34" if name in PRESENT else "back34_high")
            lines = [(f"f{f}" + (" side" if view == "side" else ""), 0.55)]
            if dev:
                lines += [("DEV / ANIMATION PREVIEW", 0.42), ("gameplay PROPOSED, not implemented", 0.36)]
            p = os.path.join(OUT, f"_t{k}.png")
            shot(p, view, lines)
            paths.append(p)
        out = os.path.join(OUT, f"strip_{name}.png")
        rv.tile(paths, out, 9)
        for p in paths:
            os.remove(p)
        sheets.append(out)
        print("STRIP", name, [(m.frame, m.name) for m in a.pose_markers])
    rv.tile(sheets, os.path.join(OUT, "anim_contact_sheet.png"), 1)


# ---- metrics -------------------------------------------------------------------------------------------------------


def coords(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    ev.to_mesh_clear()
    m = np.array(obj.matrix_world)
    return a.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


def load_pumpkin():
    with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
    scene.collection.objects.link(root)
    ms = []
    for o in dst.objects:
        if o is not None and o.type == "MESH":
            scene.collection.objects.link(o)
            o.name = "PREVIEW_" + o.name
            o.parent = root
            ms.append(o)
    root.location = CARRY_C
    bpy.context.view_layer.update()
    return root, ms


def metrics():
    root, pm = load_pumpkin()
    vs, ts, off = [], [], 0
    for o in pm:
        c = coords(o)
        me = o.data
        me.calc_loop_triangles()
        t = np.empty(len(me.loop_triangles) * 3, np.int32)
        me.loop_triangles.foreach_get("vertices", t)
        vs.append(c)
        ts.append(t.reshape(-1, 3) + off)
        off += len(c)
    bvh = BVHTree.FromPolygons([Vector(v) for v in np.vstack(vs)], [tuple(int(i) for i in t) for t in np.vstack(ts)])
    gn = {g.index: g.name for g in body.vertex_groups}
    NV = len(body.data.vertices)
    W = {}
    for v in body.data.vertices:
        for g in v.groups:
            W.setdefault(gn[g.group], np.zeros(NV))[v.index] = g.weight

    def wsum(pred):
        t = np.zeros(NV)
        for n, w in W.items():
            if pred(n):
                t += w
        return t

    HANDFORE = wsum(lambda n: n.endswith(("Hand", "LowerArm"))) > 0.5
    HAND = wsum(lambda n: n.endswith("Hand")) > 0.5
    NONHAND = np.where(~HANDFORE)[0]
    ARM = wsum(lambda n: n.endswith(("UpperArm", "LowerArm", "Hand")) and not n.startswith("X_")) > 0.15
    ed = np.empty(len(body.data.edges) * 2, np.int32)
    body.data.edges.foreach_get("vertices", ed)
    ed = ed.reshape(-1, 2)
    arm.animation_data.action = None
    arm.data.pose_position = "REST"
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    REST = coords(body)
    arm.data.pose_position = "POSE"
    RL = np.linalg.norm(REST[ed[:, 0]] - REST[ed[:, 1]], axis=1)
    OK = RL > 0.2
    NOARM = OK & ~(ARM[ed[:, 0]] | ARM[ed[:, 1]])

    def gap_of(P):
        best, bh = 1e9, 1e9
        for i in NONHAND:
            loc = bvh.find_nearest(Vector(P[i]))
            if loc[0] is not None:
                best = min(best, loc[3])
        for i in np.where(HAND)[0]:
            loc = bvh.find_nearest(Vector(P[i]))
            if loc[0] is not None:
                bh = min(bh, loc[3])
        return best, bh

    res = {"clips": {}}
    carry_frames = {}
    for name in KEYS:
        a = clip(name)
        f0, f1 = int(a.frame_range[0]), int(a.frame_range[1])
        smax, snoarm, sf = 0.0, 0.0, 0
        allr = []
        gmin, gframe, hmax = 1e9, 0, 0.0
        for f in range(f0, f1 + 1):
            set_frame(f)
            P = coords(body)
            r = np.linalg.norm(P[ed[:, 0]] - P[ed[:, 1]], axis=1)[OK] / RL[OK]
            allr.append(r)
            if r.max() > smax:
                smax, sf = float(r.max()), f
            snoarm = max(snoarm, float((np.linalg.norm(P[ed[:, 0]] - P[ed[:, 1]], axis=1)[NOARM] / RL[NOARM]).max()))
            if name in ("Carry", "CarryRun"):
                g, h = gap_of(P)
                carry_frames[(name, f)] = g
                if g < gmin:
                    gmin, gframe = g, f
                hmax = max(hmax, h)
        rr = np.concatenate(allr)
        d = {"frames": [f0, f1], "stretch_max": round(smax, 3), "stretch_max_frame": sf, "stretch_p995": round(float(np.percentile(rr, 99.5)), 3),
             "stretch_max_excluding_arm_edges": round(snoarm, 3), "flag": smax > 1.5,
             "markers": [[m.frame, m.name] for m in a.pose_markers]}
        if name in ("Carry", "CarryRun"):
            d["carry_gap_min_nonhand"] = round(gmin, 3)
            d["carry_gap_min_frame"] = gframe
            d["hand_to_pumpkin_max"] = round(hmax, 3)
        res["clips"][name] = d
        print("METRIC", name, d)
    with open(os.path.join(OUT, "anim_metrics.json"), "w") as fh:
        json.dump(res, fh, indent=1)
    lines = ["# Slime stretch audit (max edge ratio vs rest; flag > 1.5)", "",
             "Edges with length > 0.2 at rest (shorter edges give meaningless ratios), every frame of each clip. `non-arm` excludes edges touching arm-weighted vertices "
             "(the known raised-arm goo-rib / armpit skinning is what dominates the raw max; see slime-production.md RIG).", "",
             "| Clip | frames | max | at f | p99.5 | max non-arm | flag | carry gap min (non-hand) |", "|---|---|---|---|---|---|---|---|"]
    for n, d in res["clips"].items():
        lines.append(f"| {n} | {d['frames'][0]}-{d['frames'][1]} | {d['stretch_max']} | {d['stretch_max_frame']} | {d['stretch_p995']} | "
                     f"{d['stretch_max_excluding_arm_edges']} | {'FLAG' if d['flag'] else 'ok'} | {d.get('carry_gap_min_nonhand', '')} |")
    with open(os.path.join(OUT, "stretch_audit.md"), "w") as fh:
        fh.write("\n".join(lines) + "\n")
    # carry sheet
    paths = []
    for name, fr in (("Carry", [0, 24, 48]), ("CarryRun", [0, 4, 8, 12])):
        clip(name)
        for f in fr:
            set_frame(f)
            for view in ("front_high", "back34_high"):
                p = os.path.join(OUT, f"_c{len(paths)}.png")
                shot(p, view, [(f"{name} f{f}  gap {carry_frames[(name, f)]:.2f}", 0.5)], w=420, h=500)
                paths.append(p)
    rv.tile(paths, os.path.join(OUT, "carry_sheet.png"), 6)
    for p in paths:
        os.remove(p)


def worst():
    res = json.load(open(os.path.join(OUT, "anim_metrics.json")))["clips"]
    paths = []
    for name in sys.argv_clips:
        f = res[name]["stretch_max_frame"]
        clip(name)
        set_frame(f)
        for view in ("front", "side", "back34_high"):
            p = os.path.join(OUT, f"_w{len(paths)}.png")
            shot(p, view, [(f"{name} f{f} x{res[name]['stretch_max']}", 0.45)], w=520, h=620, ortho=9.5 if name != "Carry" else 12)
            paths.append(p)
    rv.tile(paths, os.path.join(OUT, "worst_frames.png"), 6)
    for p in paths:
        os.remove(p)


sys.argv_clips = argv[2].split(",") if len(argv) > 2 else list(KEYS)
if MODE == "worst":
    worst()
if MODE in ("strips", "all"):
    strips()
if MODE in ("metrics", "all"):
    metrics()
