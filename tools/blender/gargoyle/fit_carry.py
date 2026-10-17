"""Fits the Gargoyle carry / throw-prep arm poses to the Hero Pumpkin (background Blender, never saves).

  blender -b --factory-startup <rig.blend> --python tools/blender/gargoyle/fit_carry.py -- carry|throw_prep [iters]

Random-restart coordinate descent over per-side (upper, lower, hand) directions and (shoulder, elbow, wrist) translations
so that each fist surface ends 0.03-0.1 stud from the pumpkin (radius 1.25 at the carry point), no arm vertex enters the
head or the face column, with the smallest total telescoping. Prints POSES-ready dicts.
"""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree
import gargoyle_poses as gp

mode = sys.argv[sys.argv.index("--") + 1]
iters = int(sys.argv[sys.argv.index("--") + 2]) if len(sys.argv) > sys.argv.index("--") + 2 else 600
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
BASE = {
    "carry": {"UpperTorso": gp.D(-3), "Head": gp.D(-8)},
    "throw_prep": {"UpperTorso": gp.D(-8, 0, 16), "Head": gp.D(-6, 0, -12)},
}[mode]


def unit(az, el):
    a, e = math.radians(az), math.radians(el)
    return Vector((math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)))


def side_spec(p, sg):
    u, l, h = unit(p[0], p[1]), unit(p[2], p[3]), unit(p[4], p[5])
    f = (lambda v: Vector((v.x * sg, v.y, v.z)))
    su, sl, sh = p[6], p[7], p[8]
    n = "Left" if sg > 0 else "Right"
    dirs = {n + "UpperArm": tuple(f(u)), n + "LowerArm": tuple(f(l)), n + "Hand": tuple(f(h))}
    shift = {n + "UpperArm": (0, 0, su), n + "LowerArm": tuple(f(u) * 0 + f(l) * sl), n + "Hand": tuple(f(h) * sh)}
    return dirs, shift


def build(P):
    spec = dict(BASE)
    spec["__shift__"] = {}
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
    kd = KDTree(len(HEAD)); [kd.insert(co[i], i) for i in HEAD]; kd.balance()
    cost, info = 0.0, {}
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
                cost += 0.05  # in front of the face
            pen = 1.25 - (v - C).length
            if pen > 0.04 and i not in HAND[k]:
                cost += pen * 30
        p = P[k]
        cost += 1.5 * (p[6] + p[7] + p[8])
    return cost, info


CAP = (1.1, 0.7, 0.5)  # max shoulder lift / elbow / wrist telescoping (studs)
random.seed(5)
P = {k: [90 if k == "L" else 90, 25, 140, 35, 120, 60, 0.8, 0.3, 0.2] for k in "LR"}
P["L"] = [-10, 55, -127, 60, -127, 65, 1.1, 0.7, 0.5]
P["R"] = [-10, 55, -127, 60, -127, 65, 1.1, 0.7, 0.5]
print("START", evaluate(P))
best, binfo = evaluate(P)
step = 20.0
for it in range(iters):
    Q = {k: list(v) for k, v in P.items()}
    k = random.choice("LR")
    for _ in range(random.randint(1, 3)):
        j = random.randrange(9)
        if j < 6:
            Q[k][j] += random.gauss(0, step)
        else:
            Q[k][j] = min(CAP[j - 6], max(0.0, Q[k][j] + random.gauss(0, 0.15)))
    c, info = evaluate(Q)
    if c < best:
        best, P, binfo = c, Q, info
    if it % 1000 == 999:
        step = max(4.0, step * 0.6)
        print("ITER", it, round(best, 3), {k: round(v, 3) for k, v in binfo.items()})
print("FIT", mode, round(best, 3), {k: round(v, 3) for k, v in binfo.items()})
for k in "LR":
    d, s = side_spec(P[k], 1 if k == "L" else -1)
    print("FITSIDE", k, [round(x, 1) for x in P[k]])
print("FITSPEC", mode, build(P))
