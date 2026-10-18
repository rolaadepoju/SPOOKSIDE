"""Gargoyle carry fit for the animation set (background Blender only, never saves).

  blender -b --factory-startup <rig.blend> --python tools/blender/gargoyle/fit_carry_anim.py -- [iters] [seed]

Like fit_carry.py but: the shoulder lift may also reach forward, the torso/head lean is fitted, and elbow/wrist
telescoping is penalised hard (shoulder lift is cheap). Prints a POSES-ready dict and the telescoping split.
"""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
import gargoyle_poses as gp

a = sys.argv[sys.argv.index("--") + 1:]
iters = int(a[0]) if a else 1500
seed = int(a[1]) if len(a) > 1 else 5
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
body = bpy.data.objects["SS_Gargoyle_Default_Body"]
C = Vector((0, -1.5, 8.69))
vg = {v.name: v.index for v in body.vertex_groups}


def sel(names, w=0.5):
    ids = {vg[n] for n in names if n in vg}
    return [v.index for v in body.data.vertices if any(g.group in ids and g.weight > w for g in v.groups)]


HAND = {"L": sel(["LeftHand"]), "R": sel(["RightHand"])}
ARM = {"L": sel(["LeftUpperArm", "LeftLowerArm", "LeftHand"]), "R": sel(["RightUpperArm", "RightLowerArm", "RightHand"])}
HEAD = sel(["Head"])
_ed = np.empty(len(body.data.edges) * 2, np.int32); body.data.edges.foreach_get("vertices", _ed); ED = _ed.reshape(-1, 2)
gp.apply("rest", arm)


def _co():
    ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh()
    a = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", a); ev.to_mesh_clear()
    return a.reshape(-1, 3)


_R = _co(); _RL = np.linalg.norm(_R[ED[:, 0]] - _R[ED[:, 1]], axis=1); _OK = _RL > 0.05
STRETCH_W = float(os.environ.get("STRETCH_W", "0"))


def unit(az, el):
    a, e = math.radians(az), math.radians(el)
    return Vector((math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)))


def side_spec(p, sg):
    u, l, h = unit(p[0], p[1]), unit(p[2], p[3]), unit(p[4], p[5])
    f = lambda v: Vector((v.x * sg, v.y, v.z))
    n = "Left" if sg > 0 else "Right"
    dirs = {n + "UpperArm": tuple(f(u)), n + "LowerArm": tuple(f(l)), n + "Hand": tuple(f(h))}
    shift = {n + "UpperArm": (0, p[9], p[6]), n + "LowerArm": tuple(f(l) * p[7]), n + "Hand": tuple(f(h) * p[8])}
    return dirs, shift


def build(P):
    spec = {"UpperTorso": gp.D(P["T"][0]), "Head": gp.D(P["T"][1]), "__shift__": {}}
    for sg, key in ((1, "L"), (-1, "R")):
        d, s = side_spec(P[key], sg)
        spec.update(d)
        spec["__shift__"].update(s)
    return spec


def evaluate(P):
    gp.POSES["_fit"] = build(P)
    gp.apply("_fit", arm)
    ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    co = [v.co.copy() for v in me.vertices]
    ev.to_mesh_clear()
    _P = np.array([tuple(c) for c in co]); _r = (np.linalg.norm(_P[ED[:, 0]] - _P[ED[:, 1]], axis=1)[_OK] / _RL[_OK]).max()
    _pen = STRETCH_W * max(0.0, _r - 2.0)
    kd = KDTree(len(HEAD)); [kd.insert(co[i], i) for i in HEAD]; kd.balance()
    cost, info = _pen, {}
    for k in "LR":
        dh = min((co[i] - C).length for i in HAND[k]) - 1.25
        info[k] = dh
        cost += 60 * (max(0, dh - 0.07) ** 2 + max(0, 0.02 - dh) ** 2 * 4)
        for i in ARM[k]:
            d = kd.find(co[i])[2]
            if d < 0.3:
                cost += (0.3 - d) ** 2 * 40
            v = co[i]
            if abs(v.x) < 1.5 and v.y < -0.9 and 2.9 < v.z < 5.7:
                cost += 0.05
            pen = 1.25 - (v - C).length
            if pen > 0.04 and i not in HAND[k]:
                cost += pen * 30
        p = P[k]
        cost += 0.6 * math.hypot(p[6], p[9]) + 4.0 * p[7] + 5.0 * p[8]
    return cost, info


CAP = {6: 1.4, 7: 0.5, 8: 0.3}
random.seed(seed)
P = {k: [-10, 55, -127, 60, -127, 65, 1.1, 0.3, 0.1, 0.0] for k in "LR"}
P["T"] = [6.0, -8.0]
best, binfo = evaluate(P)
step = 20.0
for it in range(iters):
    Q = {k: list(v) for k, v in P.items()}
    k = random.choice("LRT")
    for _ in range(random.randint(1, 3)):
        if k == "T":
            j = random.randrange(2)
            lo, hi = ((-8.0, 28.0), (-22.0, 4.0))[j]
            Q[k][j] = max(lo, min(hi, Q[k][j] + random.gauss(0, step * 0.4)))
            continue
        j = random.randrange(10)
        if j < 6:
            Q[k][j] += random.gauss(0, step)
        elif j == 9:
            Q[k][j] = min(1.0, max(-0.3, Q[k][j] + random.gauss(0, 0.12)))
        else:
            Q[k][j] = min(CAP[j], max(0.0, Q[k][j] + random.gauss(0, 0.12)))
    c, info = evaluate(Q)
    if c < best:
        best, P, binfo = c, Q, info
    if it % 500 == 499:
        step = max(4.0, step * 0.7)
        print("ITER", it, round(best, 3), {k: round(v, 3) for k, v in binfo.items()}, flush=True)
print("FIT", round(best, 3), {k: round(v, 3) for k, v in binfo.items()})
for k in "LR":
    print("FITSIDE", k, [round(x, 2) for x in P[k]], "shoulder", round(math.hypot(P[k][6], P[k][9]), 2), "elbow", round(P[k][7], 2), "wrist", round(P[k][8], 2))
print("TORSO", P["T"])
print("FITSPEC", build(P))
