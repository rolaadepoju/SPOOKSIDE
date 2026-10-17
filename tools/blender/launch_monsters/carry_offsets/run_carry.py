"""Carry-offset study for one launch monster (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/<m>/default/SS_<M>_Default.blend \
      --python tools/blender/launch_monsters/carry_offsets/run_carry.py -- <monster> <out_dir> <d,d,...> [iters] [sheetname]

For every d the two-hand hold is fitted at the runtime carry point (0, 0, 7.91 - d), measured and rendered from the
front-high and 3/4-back-high gameplay cameras into <out_dir>/<monster>_<sheetname>.png (columns = d, rows = cameras).
Prints one `RESULT {json}` line per d. The monster's .blend is only read.
"""

import importlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :]
NAME = argv[0].lower()
OUT = os.path.abspath(argv[1])
DS = [float(x) for x in argv[2].split(",")]
ITERS = int(argv[3]) if len(argv) > 3 else 300
SHEET = argv[4] if len(argv) > 4 else "carry_sheet"
os.makedirs(OUT, exist_ok=True)

import bpy  # noqa: E402
import carry_lib as cl  # noqa: E402
from mathutils import Vector  # noqa: E402

sys.path.insert(0, os.path.join(cl.REPO, "tools", "blender", NAME))
MODS = {"gargoyle": "gargoyle_poses", "patchwork": "patchwork_poses", "mummy": "mummy_poses", "scarecrow": "scarecrow_poses", "slime": "slime_poses"}
mod = importlib.import_module(MODS[NAME])
rig = cl.Rig(mod)
pump = cl.Pumpkin()
CAP_TELE = (1.1, 0.7, 0.5)
TMP = os.path.join(OUT, "_tmp_%s_%s" % (NAME, SHEET))
os.makedirs(TMP, exist_ok=True)


def fit_slime(C, d):
    """Slime: stretchy goo arms; the reach solver aims the hand centre at T, cup = into the pumpkin. Fit (elevation,
    stand-off, bow x, bow z) of a symmetric hold so the hands sit ~0.05 off the pumpkin."""
    import random

    from mathutils import Vector as V

    rng = random.Random(4)
    base = {k: v for k, v in mod.POSES["carry"].items() if not k.startswith("__reach")}

    def build(p):
        el, dist, bx, bz, lift = p
        spec = dict(base)
        for side, sg in (("Left", 1), ("Right", -1)):
            n = V((sg * math.cos(math.radians(el)), 0, -math.sin(math.radians(el))))
            T = C + n * dist
            cup = (-n + V((0, 0, 0.0))).normalized()
            spec["__reach_" + side] = {"T": T, "bow": V((sg * bx, -0.2, bz)), "cup": cup}
        return spec

    def cost(p):
        mod.POSES["_fit"] = build(p)
        mod.apply("_fit", rig.arm)
        co = rig.coords(rig.body)
        m = cl.measure(rig, C, co)
        c = 0.0
        for k in ("handL", "handR"):
            c += 80 * (max(0.0, m[k] - 0.06) ** 2 + 4 * max(0.0, 0.0 - m[k]) ** 2)
        c += 30 * max(0.0, 0.0 - m["arm_gap"]) ** 2
        c += 0.5 * max(0.0, m["stretch"] - 1.3)
        c += 5 * max(0.0, -m["body_gap"]) ** 2
        return c, m

    best = None
    for start in ([40, 2.0, 0.9, 0.0, 0], [20, 2.2, 0.6, 0.5, 0], [60, 1.8, 1.2, -0.3, 0]):
        p = list(start)
        cur, m = cost(p)
        step = [12, 0.25, 0.3, 0.3, 0]
        for it in range(ITERS):
            q = list(p)
            j = rng.randrange(4)
            q[j] += rng.gauss(0, step[j])
            c2, m2 = cost(q)
            if c2 < cur:
                cur, p, m = c2, q, m2
            if it % 100 == 99:
                step = [max(2, s * 0.6) for s in step]
        if best is None or cur < best[0]:
            best = (cur, p)
    mod.POSES["_fit"] = build(best[1])
    mod.apply("_fit", rig.arm)
    return {"params": [round(x, 3) for x in best[1]], "telescoped": "goo arms stretch by design (reach solver extends UpperArm/LowerArm)"}


def fit_dir(C, d):
    notes = {}
    out = None
    for cap in ((0.0, 0.0, 0.0), CAP_TELE):
        fit = cl.ArmFit(rig, cap=cap)
        cost, P, g, info, mx = fit.fit(C, iters=ITERS, restarts=3)
        sp, co, _ = fit.evaluate(P, g, C)
        m = cl.measure(rig, C, co)
        notes["cap%s" % ("0" if cap[0] == 0 else "T")] = {"handL": round(m["handL"], 3), "handR": round(m["handR"], 3), "stretch": round(m["stretch"], 3)}
        out = (fit, P, g, sp, cap)
        if max(m["handL"], m["handR"]) <= 0.15:
            break
    fit, P, g, sp, cap = out
    notes["torso_head_pitch"] = [round(g[0], 1), round(g[1], 1)]
    tel = {s: [round(min(max(P[s][7], 0), cap[0]), 2), round(min(max(P[s][8], 0), cap[1]), 2), round(min(max(P[s][9], 0), cap[2]), 2)] for s in P}
    notes["telescoping_shrug_ext1_ext2"] = tel
    notes["telescoped"] = bool(cap[0] > 0 and any(sum(v) > 0.02 for v in tel.values()))
    cl.apply_spec(mod, rig.arm, sp)
    return notes


results, tiles = [], {v: [] for v in cl.CAMS}
for d in DS:
    C = Vector((0, 0, 7.91 - d))
    pump.move(C)
    pump.show(True)
    notes = fit_slime(C, d) if NAME == "slime" else fit_dir(C, d)
    cl.upd()
    m = cl.measure(rig, C)
    vis = cl.visibility(rig, pump, TMP)
    # arm-only face obstruction: eyes visible with the pumpkin hidden, vs eyes alone, is in vis["eyes_vs_alone"]
    res = {"monster": NAME, "d": d, "centre_z": round(C.z, 2), **{k: round(v, 3) for k, v in m.items()}, "vis": {k: {a: (round(b, 1) if b is not None else None) for a, b in v.items()} for k, v in vis.items()}, "notes": notes}
    print("RESULT " + json.dumps(res))
    results.append(res)
    lines = [
        f"d={d:g}  centre z {C.z:.2f}  hands L {m['handL']:.2f} R {m['handR']:.2f}",
        f"stretch {m['stretch']:.2f}  head gap {m['head_gap']:.2f}  body {m['body_gap']:.2f}  arm {m['arm_gap']:.2f}",
    ]
    for v in cl.CAMS:
        r = vis[v]
        fb = r["face_by_pumpkin"]
        l2 = lines + [f"pumpkin visible {r['pump_vis']:.0f}%  face hidden by pumpkin " + (f"{fb:.0f}%" if fb is not None else "n/a (not in view)")]
        p = os.path.join(TMP, f"_t_{v}_{d:g}.png")
        cl.shaded(p, v, l2)
        tiles[v].append(p)

paths = [p for v in cl.CAMS for p in tiles[v]]
cl.rv.tile(paths, os.path.join(OUT, f"{NAME}_{SHEET}.png"), len(DS))
for p in paths:
    os.remove(p)
try:
    os.rmdir(TMP)
except OSError:
    pass
