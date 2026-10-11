"""Witch deformation pass (background Blender, never saves the .blend).

  blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default.blend \
      --python tools/blender/witch/deform_witch.py -- <out_dir>

For every rig-fit / Hex Gust / ragdoll pose plus two R15 extremes the Witch's clips avoid but
physics can reach (arms straight up, shoulders at their limit), measures edge stretch on the final
skinned mesh against rest (posed / rest length): p99 and max, with where the worst edge sits. Renders
the textured body (EEVEE, neutral rig) in each pose, 3/4 front and 3/4 back.
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_witch as bw  # noqa: E402
import poses  # noqa: E402
import review_witch as rv  # noqa: E402
import witch_rigfit as rf  # noqa: E402

EXTREMES = {
    "x_arms_up": poses.merge(poses.arms((0.25, 0, 0.97), (0.2, 0, 0.98))),
    "x_shoulders_back": poses.merge(poses.arms((0.6, 0.75, -0.25), (0.5, 0.85, 0.1))),
    "x_legs_split": poses.merge(poses.legs((0, -0.75, -0.66), (0, 0.2, -0.98), (0, 0.7, -0.71), (0, 0.9, -0.43))),
}
FACE = {"hex_anticipation": ("focus", "fist"), "hex_release": ("casting", "splay"), "hex_follow": ("casting", "open"),
        "hit": ("hit", "claw"), "carry": ("victory", "open"), "throw": ("menace", "claw"), "ragdoll": ("hit", "open")}
FINGERS = rv.FINGERS


def edges_world(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    m = ev.to_mesh()
    co = np.array([tuple(ev.matrix_world @ v.co) for v in m.vertices])
    ev.to_mesh_clear()
    return co


def stretch(obj, rest_co, edges):
    co = edges_world(obj)
    rest = np.linalg.norm(rest_co[edges[:, 0]] - rest_co[edges[:, 1]], axis=1)
    now = np.linalg.norm(co[edges[:, 0]] - co[edges[:, 1]], axis=1)
    ok = rest > 0.03  # micro-edges (crescent tips, inner sweep bends) inflate ratios without visible stretch
    ratio = now[ok] / rest[ok]
    worst = np.argmax(np.abs(np.log(ratio)))
    mid = (rest_co[edges[ok][worst, 0]] + rest_co[edges[ok][worst, 1]]) / 2
    return np.percentile(ratio, 1), np.percentile(ratio, 99), ratio.min(), ratio.max(), mid


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out, exist_ok=True)
    poses.ORDER.extend(["X_Hat_01", "X_Hat_02", "X_Hat_03"])
    arm = bpy.data.objects["SS_Witch_Default_Rig"]
    body = bpy.data.objects["SS_Witch_Default_Body"]
    rf.W_POSES.update(EXTREMES)
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    edges = np.array([tuple(e.vertices) for e in body.data.edges])
    rest_co = edges_world(body)
    world, lights = rv.RIGS["neutral"]
    for n, k, loc, e, c, s in lights:
        rv.light(n, k, loc, (0, 0, 3.4), e, c, s)
    rv.setup(560, 700, world)
    names = ["walk", "run", "carry", "throw", "hex_anticipation", "hex_release", "hex_follow", "hit", "ragdoll", "getup"] + list(EXTREMES)
    for name in names:
        rf.apply_pose(arm, name)
        face, hand = FACE.get(name, ("idle", "open"))
        bw.apply_face(arm, face)
        bw.apply_hand(arm, hand, FINGERS)
        p1, p99, lo, hi, mid = stretch(body, rest_co, edges)
        flag = "OK" if 0.55 <= lo and hi <= 1.8 else "CHECK"
        print(f"DEFORM {name:18s} p1={p1:.2f} p99={p99:.2f} min={lo:.2f} max={hi:.2f} worst@({mid[0]:.2f},{mid[1]:.2f},{mid[2]:.2f}) {flag}")
        root = arm.pose.bones["HumanoidRootPart"].head
        for tag, off in (("f", (-8, -11, 3.5)), ("b", (7, 10, 3.5))):
            rv.camera((root.x + off[0], root.y + off[1], 3.2 + off[2]), (root.x, root.y, 3.0), lens=40)
            if not os.environ.get("SS_NO_RENDER"):
                rv.render(os.path.join(out, f"df_{name}_{tag}.png"))
    print("DEFORM_DONE", out)


if __name__ == "__main__":
    main()
