"""Ghost deformation pass (background Blender, never saves the .blend).

  blender -b --factory-startup art/blender/monsters/ghost/default/SS_Ghost_Default.blend \
      --python tools/blender/ghost/deform_ghost.py -- <out_dir>

Edge stretch (posed / rest, micro-edges < 0.03 ignored) on the final body for every rig-fit pose plus
physics extremes (arms straight up, legs split: the legs must barely move the tail), and textured
renders from the tail side. Same metric as tools/blender/witch/deform_witch.py.
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import build_ghost as bg  # noqa: E402
import deform_witch as dw  # noqa: E402
import ghost_rigfit as gr  # noqa: E402
import poses  # noqa: E402
import review_witch as rv  # noqa: E402

FACE = {"idle": "sly", "locomotion": "thief", "carry": "victory", "phase_anticipation": "grab", "phase_glide": "phase", "hit": "hit", "ragdoll": "hit"}


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out, exist_ok=True)
    poses.ORDER.extend(["X_Tail_01", "X_Tail_02", "X_Tail_03"])
    gr.G_POSES.update({"x_arms_up": poses.arms((0.25, 0, 0.97), (0.2, 0, 0.98)),
                       "x_legs_split": poses.legs((0, -0.75, -0.66), (0, 0.2, -0.98), (0, 0.7, -0.71), (0, 0.9, -0.43))})
    arm = bpy.data.objects["SS_Ghost_Default_Rig"]
    body = bpy.data.objects["SS_Ghost_Default_Body"]
    gr.apply_pose(arm, "rest")
    edges = np.array([tuple(e.vertices) for e in body.data.edges])
    rest_co = dw.edges_world(body)
    world, lights = rv.RIGS["neutral"]
    for n, k, loc, e, c, s in lights:
        rv.light(n, k, loc, (0, 0, 3.4), e, c, s)
    rv.setup(520, 640, world)
    for name in [p for p in gr.G_POSES if p != "rest"]:
        gr.apply_pose(arm, name)
        bg.apply_face(arm, FACE.get(name, "sly"))
        p1, p99, lo, hi, mid = dw.stretch(body, rest_co, edges)
        print(f"DEFORM {name:20s} p1={p1:.2f} p99={p99:.2f} min={lo:.2f} max={hi:.2f} worst@({mid[0]:.2f},{mid[1]:.2f},{mid[2]:.2f})")
        if not os.environ.get("SS_NO_RENDER"):
            root = arm.pose.bones["HumanoidRootPart"].head
            rv.camera((root.x + 9, root.y - 11, 6.5), (root.x, root.y + 0.3, 3.0), lens=40)
            rv.render(os.path.join(out, f"gd_{name}.png"))
    print("DEFORM_DONE")


if __name__ == "__main__":
    main()
