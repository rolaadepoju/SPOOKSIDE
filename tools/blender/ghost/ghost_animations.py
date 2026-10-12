"""Ghost custom clips: idle hover, locomotion, upper-body carry and Phase glide (background only).

  blender -b --factory-startup art/blender/monsters/ghost/default/SS_Ghost_Default.blend \
      --python tools/blender/ghost/ghost_animations.py -- <strip_dir>

Writes art/blender/monsters/ghost/default/SS_Ghost_Default_Anim.blend (the skin .blend is never saved)
and frame strips. 30 fps; the root never drifts horizontally (the server moves the HumanoidRootPart).

Motion language (art bible: less physical, stretches, smooth acceleration, spectral snaps):
- Idle: a slow hover bob; the tail sways a beat AFTER the body (its peaks sit 12 frames later); the sly
  eyes glance from side to side (thief, scanning for the objective).
- Locomotion: the upper body stretches forward first, the tail lags far back, then the body snaps back
  and the tail whips through. No walking-foot feel (the hidden legs stay tucked).
- Carry (upper body and face only, so it layers over locomotion; the tail keeps locomotion's lag): the
  thief hand holds the pumpkin up beside the head, a smug face.
- Phase (SimConfig.ABILITIES.ghost: DURATION 0.6 s, no server windup): a 2-frame squash, the glide
  stretch held f3-f20 (0.57 s) with a tail ripple, a squash on exit and a snap-back settle.
"""

import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import build_ghost as bg  # noqa: E402
import ghost_rigfit as gr  # noqa: E402
import poses  # noqa: E402
import review_witch as rv  # noqa: E402
import witch_animations as wa  # noqa: E402

OUT = os.path.join(gr.rf.REPO, "art", "blender", "monsters", "ghost", "default", "SS_Ghost_Default_Anim.blend")
TUCK_LEGS = poses.legs((0.1, 0.25, -0.96), (0.05, 0.55, -0.83))
IDLE = gr.G_POSES["idle"]


def hover(dz, tail, lean=0.0):
    return poses.merge(IDLE, TUCK_LEGS, {"__root__": ((0, 0, dz), 0), "UpperTorso": (0, -lean, 1), "__tail__": tail})


def stride(lean, tail, dz):
    p = dict(gr.G_POSES["locomotion"])
    p.update(TUCK_LEGS)
    p.update({"__root__": ((0, 0, dz), 0), "UpperTorso": ((0, -lean, 1), 0), "__tail__": tail})
    return p


gr.G_POSES.update({
    "idle_up": hover(0.12, [(0, 0), (-3, 0), (-4, 0)]),
    "idle_sway_a": hover(0.04, [(0, 4), (-4, 8), (-6, 12)], lean=0.03),
    "idle_down": hover(-0.05, [(0, 0), (-5, 0), (-7, 0)]),
    "idle_sway_b": hover(0.04, [(0, -4), (-4, -8), (-6, -12)], lean=-0.03),
    "loco_stretch": stride(0.32, [(-12, 0), (-14, -3), (-16, -6)], 0.05),
    "loco_reach": stride(0.45, [(-20, 4), (-24, 6), (-28, 8)], 0.0),
    "loco_snap": stride(0.22, [(-6, -4), (-4, -8), (-2, -10)], 0.15),
    "loco_settle": stride(0.3, [(-14, 0), (-16, 2), (-18, 4)], 0.08),
    "phase_ripple": dict(gr.G_POSES["phase_glide"], __tail__=[(-22, 6), (-30, -6), (-26, 8)]),
    "phase_exit": dict(gr.G_POSES["phase_anticipation"], __tail__=[(10, 0), (14, 4), (18, 8)]),
    "phase_overshoot": hover(0.08, [(6, -4), (2, -6), (-2, -8)], lean=-0.1),
})
bg.EXPR.update({"sly_l": dict(glance=-0.07), "sly_r": dict(glance=0.07), "smug": dict(lid=(-0.05, -0.06), glance=0.04, mouth=0.05)})

K = {
    "idle_up": ("idle_up", "sly_r"), "idle_sway_a": ("idle_sway_a", "sly"), "idle_down": ("idle_down", "sly_l"),
    "idle_sway_b": ("idle_sway_b", "sly"),
    "loco_stretch": ("loco_stretch", "thief"), "loco_reach": ("loco_reach", "thief"), "loco_snap": ("loco_snap", "grab"),
    "loco_settle": ("loco_settle", "thief"),
    "carry_a": ("carry", "smug"), "carry_b": ("carry", "victory"),
    "phase_idle": ("idle", "sly"), "phase_squash": ("phase_anticipation", "grab"), "phase_glide": ("phase_glide", "phase"),
    "phase_ripple": ("phase_ripple", "phase"), "phase_exit": ("phase_exit", "hit"), "phase_overshoot": ("phase_overshoot", "victory"),
}
FACE_BONES = {"X_Eye_L", "X_Eye_R", "X_Lid_L", "X_Lid_R", "X_Iris_L", "X_Iris_R", "X_Mouth"}
UPPER = {"UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"} | FACE_BONES
CLIPS = {
    "SS_Ghost_Idle": {"loop": True, "keys": [(0, "idle_up"), (12, "idle_sway_a"), (36, "idle_down"), (48, "idle_sway_b"), (72, "idle_up")],
                      "markers": []},
    "SS_Ghost_Run": {"loop": True, "keys": [(0, "loco_stretch"), (5, "loco_reach"), (10, "loco_snap"), (15, "loco_settle"), (20, "loco_stretch")],
                     "markers": []},
    "SS_Ghost_Carry": {"loop": True, "upper": True, "keys": [(0, "carry_a"), (36, "carry_b"), (72, "carry_a")], "markers": []},
    "SS_Ghost_Phase": {"loop": False, "keys": [(0, "phase_idle"), (2, "phase_squash"), (4, "phase_glide"), (12, "phase_ripple"),
                                               (20, "phase_glide"), (22, "phase_exit"), (26, "phase_overshoot"), (30, "phase_idle")],
                       "markers": [(0, "WindupStart"), (3, "AttackRelease"), (3, "TrailOn"), (3, "VFX"), (3, "SFX"), (20, "TrailOff"),
                                   (22, "Recovery")]},
}


def apply_key(arm, name):
    body, face = K[name]
    gr.apply_pose(arm, body)
    bg.apply_face(arm, face)


def build_clip(arm, clip, spec):
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    for frame, name in spec["keys"]:
        apply_key(arm, name)
        for pb in arm.pose.bones:
            if spec.get("upper") and pb.name not in UPPER:
                continue  # upper-body clip: root, hips, legs and tail stay with locomotion
            pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("location", frame=frame)
            pb.keyframe_insert("rotation_quaternion", frame=frame)
    for fc in wa.fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
            if clip == "SS_Ghost_Phase" and kp.co.x in (2, 22):
                kp.interpolation = "BACK"  # spectral snaps out of the squash
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out, exist_ok=True)
    poses.ORDER.extend(["X_Tail_01", "X_Tail_02", "X_Tail_03"])
    bpy.context.scene.render.fps = 30
    arm = bpy.data.objects["SS_Ghost_Default_Rig"]
    actions = {clip: build_clip(arm, clip, spec) for clip, spec in CLIPS.items()}
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
    world, lights = rv.RIGS["neutral"]
    for n, k, loc, e, c, s in lights:
        rv.light(n, k, loc, (0, 0, 3.4), e, c, s)
    rv.setup(420, 560, world)
    strips = {"SS_Ghost_Phase": [0, 2, 4, 8, 12, 20, 22, 26, 30], "SS_Ghost_Run": [0, 3, 5, 8, 10, 13, 15, 18],
              "SS_Ghost_Idle": [0, 12, 36, 48], "SS_Ghost_Carry": [0, 36]}
    for clip, frames in strips.items():
        arm.animation_data.action = actions[clip]
        for f in frames:
            bpy.context.scene.frame_set(f)
            rv.camera((10, -11, 6.7), (0, 0.4, 3.2), lens=40)
            rv.render(os.path.join(out, f"an_{clip}_f{f:02d}.png"))
    print("STRIPS", out)


if __name__ == "__main__":
    main()
