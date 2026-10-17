"""Mummy headcloth clearance + carry gap measurements over the test poses (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Default.blend \
      --python tools/blender/mummy/clip_mummy.py -- [pose,pose,...] [--fit]

Per pose prints how deep the headcloth shell sinks into the arms, hands and belly (and the arms/hands/belly into the
headcloth): number of vertices inside the other solid and the deepest/summed penetration in studs. `--fit` searches
X_Headcloth_L/R swing angles (the lappets lag and swing) for the least penetration and prints the chosen angles.
Library use: `measure()`, `fit_cloth()`, `carry_gap()`.
"""

import itertools
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mummy_poses as mp  # noqa: E402
import rig_mummy as rm  # noqa: E402

RAYS = [Vector(d).normalized() for d in ((1, 0.013, 0.007), (0.011, 1, 0.017), (0.019, 0.003, 1))]
CARRY = Vector((0, -1.5, 8.69))
RADIUS = 1.25
_STATE = {}


def inside(point, tree):
    votes = 0
    for d in RAYS:
        origin, n = point.copy(), 0
        for _ in range(48):
            hit, _nrm, _i, _dist = tree.ray_cast(origin, d)
            if hit is None:
                break
            n += 1
            origin = hit + d * 1e-4
        votes += n % 2
    return votes >= 2


def setup():
    if _STATE:
        return _STATE
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = bpy.data.objects["SS_Mummy_Default_Body"]
    me = body.data
    isl = rm.islands(me)
    pa = me.attributes["part"].data
    info = {}
    for vi, root in enumerate(isl):
        info.setdefault(root, []).append(vi)
    vpart = {}
    for poly in me.polygons:
        for vi in poly.vertices:
            vpart[vi] = rm.PARTS[pa[poly.index].value]
    biggest = max(info, key=lambda r: len(info[r]))
    klass = {}
    for root, vs in info.items():
        c = sum((me.vertices[i].co for i in vs), Vector()) / len(vs)
        klass[root] = rm.classify(vpart[vs[0]], c, root == biggest)
    polys = {}
    for poly in me.polygons:
        polys.setdefault(isl[poly.vertices[0]], []).append(tuple(poly.vertices))
    belly = max((r for r, k in klass.items() if k == "torso"), key=lambda r: len(info[r]))
    _STATE.update(arm=arm, body=body, isl=isl, info=info, klass=klass, polys=polys, biggest=belly)
    return _STATE


def eval_coords(body):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = ev.to_mesh()
    coords = [v.co.copy() for v in me.vertices]
    ev.to_mesh_clear()
    return coords


def measure():
    """-> dict(cloth_in: (n, max, sum), solid_in: (n, max, sum))."""
    s = setup()
    coords = eval_coords(s["body"])
    solid_roots = [r for r, k in s["klass"].items() if k in ("arm", "hand") or r == s["biggest"]]
    cloth_root = next(r for r, k in s["klass"].items() if k == "cloth")
    trees = {r: BVHTree.FromPolygons(coords, s["polys"][r]) for r in solid_roots + [cloth_root]}
    cloth_idx = s["info"][cloth_root]
    n1 = 0
    sep = 1e9
    mx1 = tot1 = 0.0
    for vi in cloth_idx:
        p = coords[vi]
        for r in solid_roots:
            if inside(p, trees[r]):
                hit = trees[r].find_nearest(p)
                d = (hit[0] - p).length if hit[0] is not None else 0.0
                n1 += 1
                mx1, tot1 = max(mx1, d), tot1 + d
                break
            hit = trees[r].find_nearest(p)
            if hit[0] is not None and s["klass"][r] != "torso":
                sep = min(sep, (hit[0] - p).length)
    n2 = 0
    mx2 = tot2 = 0.0
    for r in solid_roots:
        for vi in s["info"][r]:
            p = coords[vi]
            if inside(p, trees[cloth_root]):
                hit = trees[cloth_root].find_nearest(p)
                d = (hit[0] - p).length if hit[0] is not None else 0.0
                n2 += 1
                mx2, tot2 = max(mx2, d), tot2 + d
    return {"cloth_in": (n1, mx1, tot1), "solid_in": (n2, mx2, tot2), "sep": sep}


def score(m):
    return m["cloth_in"][2] + m["solid_in"][2]


CAND_RX = (-75, -60, -45, -30, -15, 0, 15, 30)
CAND_RY = (0, 10, 20, 30, 45, 60, 75, 90, 110)


def fit_cloth(pose, extra=None):
    """Least-penetration X_Headcloth swing for a pose. -> (extra dict, measure)."""
    s = setup()
    base = dict(extra or {})
    best = None
    for rx, ry in itertools.product(CAND_RX, CAND_RY):
        ex = dict(base)
        ex["X_Headcloth_L"] = mp.D(rx, ry, 0)
        ex["X_Headcloth_R"] = mp.D(rx, -ry, 0)
        mp.apply(pose, s["arm"], ex)
        m = measure()
        sc = score(m) + 0.0008 * (abs(rx) + ry) - 0.3 * min(m["sep"], 0.3)
        if best is None or sc < best[0]:
            best = (sc, ex, m)
        if score(m) == 0.0 and rx == 0 and ry == 0:
            break
    return best[1], best[2]


def carry_gap(meshes=None):
    s = setup()
    arm = s["arm"]
    meshes = meshes or [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
    root = arm.pose.bones["HumanoidRootPart"]
    carry = CARRY + (arm.matrix_world @ root.head - arm.matrix_world @ root.bone.head_local)
    dg = bpy.context.evaluated_depsgraph_get()
    best = 1e9
    for o in meshes:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        for v in me.vertices:
            best = min(best, (ev.matrix_world @ v.co - carry).length)
        ev.to_mesh_clear()
    return best - RADIUS


def main():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    fit = "--fit" in argv
    names = [a for a in argv if not a.startswith("--")]
    names = names[0].split(",") if names else list(mp.POSES)
    s = setup()
    for name in names:
        mp.apply(name, s["arm"])
        m = measure()
        line = f"CLIP {name:14s} cloth_in n={m['cloth_in'][0]:3d} max={m['cloth_in'][1]:.2f} sum={m['cloth_in'][2]:.2f}  solid_in n={m['solid_in'][0]:3d} max={m['solid_in'][1]:.2f} sum={m['solid_in'][2]:.2f}  carry_gap={carry_gap():.2f}"
        print(line)
        if fit:
            ex, m2 = fit_cloth(name)
            print(
                f"FIT  {name:14s} L={ex['X_Headcloth_L'][1]} R={ex['X_Headcloth_R'][1]}  cloth_in n={m2['cloth_in'][0]} max={m2['cloth_in'][1]:.2f}  solid_in n={m2['solid_in'][0]} max={m2['solid_in'][1]:.2f}"
            )


if __name__ == "__main__":
    main()
