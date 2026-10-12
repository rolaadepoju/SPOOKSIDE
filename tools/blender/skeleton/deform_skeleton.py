"""Skeleton deformation pass (background Blender, never saves the .blend).

  blender -b --factory-startup art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend \
      --python tools/blender/skeleton/deform_skeleton.py

The Skeleton is rigid: every chunk is weighted 1.0 to one bone, so edge stretch (the Witch metric,
posed / rest) must stay at 1.00 in every pose; anything else is a weighting bug. Its real
deformation risk is chunks driving into each other at the joints, so each pose also counts
triangle overlaps between chunks on different bones (BVH overlap), reported as NEW against rest
(chunks that already touch at rest, such as teeth seated in the jaw, are not new).

Poses: the rig-fit suite, Rattle brace, victory, plus R15 extremes the clips avoid but physics can
reach (arms straight up, shoulders back, legs split). Output: DEFORM lines and
art/renders/skeleton/deform_poses.png (textured, neutral rig, face expressions per pose).
"""

import os
import shutil
import sys

import bpy
import numpy as np
from mathutils import Matrix
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import deform_witch as dw  # noqa: E402
import review_witch as rv  # noqa: E402
import skeleton_face as sf  # noqa: E402
import skeleton_rigfit as fit  # noqa: E402

poses = fit.poses
EXTREMES = {
    "x_arms_up": poses.merge(poses.arms((0.25, 0, 0.97), (0.2, 0, 0.98))),
    "x_shoulders_back": poses.merge(poses.arms((0.6, 0.75, -0.25), (0.5, 0.85, 0.1))),
    "x_legs_split": poses.merge(poses.legs((0, -0.75, -0.66), (0, 0.2, -0.98), (0, 0.7, -0.71), (0, 0.9, -0.43))),
}
FACE = {"idle": "stubborn", "run": "grit", "carry": "victory", "carry_wobble": "victory", "throw": "grit",
        "rattle_brace": "collapse", "rattle_brace_open": "collapse", "hit": "hit", "ragdoll": "hit",
        "ragdoll_extreme": "collapse", "getup": "grit", "victory": "victory"}
NEW_OVERLAP_LIMIT = 0  # pairs of bones whose chunks newly intersect


def bone_groups(obj):
    """Vertex index arrays per bone (each vertex is rigid, so its single group is its bone)."""
    names = {g.index: g.name for g in obj.vertex_groups}
    out = {}
    for v in obj.data.vertices:
        g = max(v.groups, key=lambda e: e.weight)
        out.setdefault(names[g.group], []).append(v.index)
    return out


def bone_trees(obj, groups):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    m = ev.to_mesh()
    co = [ev.matrix_world @ v.co for v in m.vertices]
    polys = [tuple(p.vertices) for p in m.polygons]
    ev.to_mesh_clear()
    trees = {}
    for bone, idx in groups.items():
        keep = set(idx)
        remap = {v: i for i, v in enumerate(idx)}
        faces = [tuple(remap[v] for v in p) for p in polys if all(v in keep for v in p)]
        if faces:
            trees[bone] = BVHTree.FromPolygons([co[v] for v in idx], faces)
    return trees


def overlaps(trees):
    names = sorted(trees)
    hits = {}
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            n = len(trees[a].overlap(trees[b]))
            if n:
                hits[(a, b)] = n
    return hits


def main():
    if not bpy.app.background:
        raise SystemExit("deform_skeleton.py: run in background Blender only")
    for b in ("X_Jaw", "X_Brow", "X_Eye_L", "X_Eye_R"):
        if b not in poses.ORDER:
            poses.ORDER.append(b)
    fit.S_POSES.update(EXTREMES)
    arm = bpy.data.objects["SS_Skeleton_Default_Rig"]
    body = bpy.data.objects["SS_Skeleton_Default_Body"]
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    edges = np.array([tuple(e.vertices) for e in body.data.edges])
    rest_co = dw.edges_world(body)
    groups = bone_groups(body)
    rest_hits = overlaps(bone_trees(body, groups))
    print("REST_TOUCH", " ".join(f"{a}/{b}={n}" for (a, b), n in sorted(rest_hits.items())) or "none")

    world, lights = rv.RIGS["neutral"]
    for n, k, loc, e, c, s in lights:
        rv.light(n, k, loc, (0, 0, 3.4), e, c, s)
    rv.setup(480, 640, world)
    os.makedirs(fit.TILES, exist_ok=True)
    tiles, worst_stretch, flagged = [], 0.0, []
    for name in [p for p in fit.S_POSES if p != "rest"]:
        face = FACE.get(name)
        if face:
            sf.apply_expr(arm, face, body=name)
        else:
            fit.apply_pose(arm, name)
        p1, p99, lo, hi, mid = dw.stretch(body, rest_co, edges)
        worst_stretch = max(worst_stretch, abs(hi - 1), abs(1 - lo))
        new = {k: n for k, n in overlaps(bone_trees(body, groups)).items() if k not in rest_hits}
        flag = "OK" if len(new) <= NEW_OVERLAP_LIMIT else "CHECK"
        if new:
            flagged.append(name)
        print(f"DEFORM {name:18s} stretch min={lo:.3f} max={hi:.3f} new_overlaps={len(new)} {flag} "
              + " ".join(f"{a}/{b}={n}" for (a, b), n in sorted(new.items())))
        if not os.environ.get("SS_NO_RENDER"):
            root = arm.pose.bones["HumanoidRootPart"].head
            rv.camera((root.x - 9, root.y - 11, 6.6), (root.x, root.y, 3.0), lens=40)
            tiles.append(os.path.join(fit.TILES, f"skdf_{name}.png"))
            rv.render(tiles[-1])
    if tiles:
        fit.contact_sheet(tiles, 8, os.path.join(fit.RENDERS, "deform_poses.png"))
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    if not os.environ.get("SS_TILES"):
        shutil.rmtree(fit.TILES, ignore_errors=True)
    print(f"DEFORM_DONE max_stretch_dev={worst_stretch:.4f} flagged={','.join(flagged) or 'none'}")


if __name__ == "__main__":
    main()
