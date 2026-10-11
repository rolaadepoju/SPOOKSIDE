"""Witch custom clips: idle, run, carry (upper body) and Hex Gust, keyed on the gameplay rig.

Background Blender only:
  blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default.blend \
      --python tools/blender/witch/witch_animations.py -- <strip_dir>

Writes art/blender/monsters/witch/default/SS_Witch_Default_Anim.blend (the skin .blend is never
saved here, so the skin export stays animation-free) and frame strips to <strip_dir>.

Timing (30 fps) conforms to the server-authoritative greybox values (SimConfig.ABILITIES.witch on
greybox/monster-abilities): WINDUP 0.2 s = 6 frames; the gust is instantaneous at release. Animation
never drives gameplay; markers are presentation only (rig contract names).

Hex Gust: anticipation f0-5 (fist, wind, brim lowers, tip lags) -> AttackRelease f6 -> release
sweep f6-8 (BACK overshoot, the splayed hand leads) -> follow-through f8-14 (sleeve continues, tip
whips a beat later) -> Recovery f14-30 (body settles, hat catches up, hand returns).
Root never drifts horizontally (the server moves the HumanoidRootPart).
"""

import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_witch as bw  # noqa: E402
import poses  # noqa: E402
import review_witch as rv  # noqa: E402
import witch_rigfit as rf  # noqa: E402

FPS = 30
OUT = os.path.join(rf.REPO, "art", "blender", "monsters", "witch", "default", "SS_Witch_Default_Anim.blend")
FINGERS = rv.FINGERS
TUCK = rf.TUCK


def run_key(side, phase):
    """side +1: left leg forward (casting arm forward). phase: contact (low) or pass (high)."""
    s = side
    legs = poses.legs((0, -0.45 * s, -0.89), (0, 0.15, -0.99), (0, 0.42 * s, -0.91), (0, 0.6, -0.8)) if phase == "contact" else \
        poses.legs((0, 0.05 * s, -1), (0, 0.45, -0.89), (0, -0.05 * s, -1), (0, 0.45, -0.89))
    arm = {"RightUpperArm": (-0.42, -0.45 * s, -0.79), "RightLowerArm": (-0.25, -0.75 if s > 0 else -0.25, -0.6 if s > 0 else -0.93),
           "RightHand": (-0.15, -0.8 if s > 0 else -0.4, -0.55 if s > 0 else -0.9)}
    lift = -0.06 if phase == "contact" else 0.12
    return poses.merge(TUCK, legs, arm, {"__root__": ((0, 0, lift), 0), "UpperTorso": ((0, -0.26, 0.97), 8 * s),
                                         "__hat__": [(-4, 3 * s), (-9, 6 * s), (-13, 9 * s)]})


rf.W_POSES.update({
    "idle_b": poses.merge(TUCK, rf.READY, {"__root__": ((0, 0, 0.05), 0), "UpperTorso": (0, -0.05, 1),
                                           "__hat__": [(1, -2), (-4, -4), (-7, -7)]}),
    "run_contact_l": run_key(1, "contact"), "run_pass_l": run_key(1, "pass"),
    "run_contact_r": run_key(-1, "contact"), "run_pass_r": run_key(-1, "pass"),
    "carry_b": dict(rf.W_POSES["carry"], RightLowerArm=(-0.4, -0.88, 0.25), __hat__=[(0, 2), (-3, 4), (-6, 7)]),
    "hex_settle": poses.merge(TUCK, rf.READY, {"UpperTorso": ((0, -0.04, 1), 6), "__hat__": [(-2, 3), (2, 5), (5, 8)]}),
})

# composite key poses: (body, face, hand)
K = {
    "idle_a": ("idle", "idle", "open"), "idle_b": ("idle_b", "idle", "claw"), "idle_blink": ("idle_b", "blink", "claw"),
    "run_contact_l": ("run_contact_l", "focus", "open"), "run_pass_l": ("run_pass_l", "focus", "open"),
    "run_contact_r": ("run_contact_r", "focus", "open"), "run_pass_r": ("run_pass_r", "focus", "open"),
    "carry_a": ("carry", "victory", "open"), "carry_b": ("carry_b", "victory", "claw"),
    "hex_wind": ("hex_anticipation", "focus", "fist"), "hex_release": ("hex_release", "casting", "splay"),
    "hex_follow": ("hex_follow", "casting", "open"), "hex_settle": ("hex_settle", "menace", "claw"),
}
bw.EXPR["blink"] = dict(lid=(-0.11, -0.13))

UPPER = {"UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"}
CLIPS = {
    "SS_Witch_Idle": {"loop": True, "keys": [(0, "idle_a"), (36, "idle_b"), (49, "idle_b"), (51, "idle_blink"), (54, "idle_b"),
                                             (72, "idle_a")], "markers": []},
    "SS_Witch_Run": {"loop": True, "keys": [(0, "run_contact_l"), (4, "run_pass_l"), (8, "run_contact_r"), (12, "run_pass_r"),
                                            (16, "run_contact_l")], "markers": [(0, "Footstep"), (8, "Footstep")]},
    "SS_Witch_Carry": {"loop": True, "upper": True, "keys": [(0, "carry_a"), (36, "carry_b"), (72, "carry_a")], "markers": []},
    "SS_Witch_HexGust": {"loop": False, "keys": [(0, "idle_a"), (5, "hex_wind"), (8, "hex_release"), (13, "hex_follow"),
                                                 (19, "hex_settle"), (30, "idle_a")],
                         "markers": [(0, "WindupStart"), (6, "AttackRelease"), (6, "VFX"), (6, "SFX"), (7, "CameraImpulse"),
                                     (14, "Recovery")]},
}


def apply_key(arm, name):
    body, face, hand = K[name]
    rf.apply_pose(arm, body)
    bw.apply_face(arm, face)
    bw.apply_hand(arm, hand, FINGERS)


def build_clip(arm, clip, spec):
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    for frame, name in spec["keys"]:
        apply_key(arm, name)
        for pb in arm.pose.bones:
            if spec.get("upper") and not (pb.name in UPPER or pb.name.startswith("X_")):
                continue  # upper-body clip: hips, legs and root unkeyed so it layers over run
            pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("location", frame=frame)
            pb.keyframe_insert("rotation_quaternion", frame=frame)
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
            if clip == "SS_Witch_HexGust" and kp.co.x == 5:
                kp.interpolation = "BACK"  # the wound coil snaps into the release with overshoot
            if clip == "SS_Witch_Idle" and kp.co.x in (49, 51):
                kp.interpolation = "LINEAR"  # a quick blink
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def fcurves(action):
    """Blender 4.4+ layered actions keep curves in channelbags; older ones on action.fcurves."""
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out, exist_ok=True)
    poses.ORDER.extend(["X_Hat_01", "X_Hat_02", "X_Hat_03"])
    bpy.context.scene.render.fps = FPS
    arm = bpy.data.objects["SS_Witch_Default_Rig"]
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
    strips = {"SS_Witch_HexGust": [0, 3, 5, 6, 8, 10, 13, 19, 30], "SS_Witch_Run": [0, 2, 4, 6, 8, 10, 12, 14],
              "SS_Witch_Idle": [0, 36, 51, 60], "SS_Witch_Carry": [0, 36]}
    for clip, frames in strips.items():
        arm.animation_data.action = actions[clip]
        for f in frames:
            bpy.context.scene.frame_set(f)
            rv.camera((-8, -11, 6.7), (0, 0, 3.4), lens=40)
            rv.render(os.path.join(out, f"an_{clip}_f{f:02d}.png"))
    print("STRIPS", out)


if __name__ == "__main__":
    main()
