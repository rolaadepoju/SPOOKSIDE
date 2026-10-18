"""Slime launch animation clips (background Blender only), phase A of docs/art/launch-monsters/ANIM_BRIEF.md.

  blender -b --factory-startup art/blender/monsters/slime/default/SS_Slime_Default.blend \
      --python tools/blender/slime/build_animations.py

Writes art/blender/monsters/slime/default/SS_Slime_Default_Anim.blend (a COPY; the rig .blend is never re-saved). 30 fps,
SS_Slime_<Clip> actions, loops wrapped with CYCLES, in place (the root is server-driven). Poses: slime_anim_poses.py.

Clips are built from TRACKS (a bone set + keys) so the curl, head and drips can lag the body: follow-through, not constant
jiggle. SS_Slime_SludgeSlide_Preview is a DEV / ANIMATION PREVIEW (gameplay PROPOSED in the kit matrix, not implemented;
the numbers are never written into src/). Its timing follows the proposed numbers: 0 s windup (the squash IS the start),
0.5 s slide (15 frames), 0.3 s recovery wobble (9 frames).
"""

import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import slime_anim_poses as ap  # noqa: E402

FPS = 30
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "art", "blender", "monsters", "slime", "default", "SS_Slime_Default_Anim.blend")
UPPER = ap.UPPER
ALL = None


def lag(keys, n):
    """Delay the interior keys by n frames (first and last stay, so loops still close)."""
    return [(f + (n if 0 < i < len(keys) - 1 else 0), p) for i, (f, p) in enumerate(keys)]


def body_tracks(keys, curl_lag=6, drip_lag=10, head_lag=3):
    follow = CURL_DRIP = ap.CURL | ap.DRIPS
    main = set(ap.sp.ORDER) - follow - ap.HEADB
    return [
        (main, keys),
        (ap.HEADB, lag(keys, head_lag)),
        (ap.CURL, lag(keys, curl_lag)),
        (ap.DRIPS, lag(keys, drip_lag)),
    ]


def run_keys(prefix):
    return [(0, f"{prefix}_gather_l"), (4, f"{prefix}_reach_l"), (8, f"{prefix}_gather_r"), (12, f"{prefix}_reach_r"),
            (16, f"{prefix}_gather_l")]


CLIPS = {
    "SS_Slime_Idle": {"loop": True, "tracks": body_tracks([(0, "idle_a"), (26, "idle_b"), (50, "idle_c"), (72, "idle_a")], 7, 12), "markers": []},
    "SS_Slime_Run": {"loop": True, "tracks": body_tracks(run_keys("run"), 3, 3, 1), "markers": [(0, "Footstep"), (8, "Footstep")]},
    "SS_Slime_Carry": {"loop": True, "upper": True,
                       "tracks": body_tracks([(0, "carry_a"), (24, "carry_b"), (48, "carry_c"), (72, "carry_a")], 6, 10, 3),
                       "markers": []},
    "SS_Slime_CarryRun": {"loop": True, "tracks": body_tracks(run_keys("carryrun"), 3, 3, 1),
                          "markers": [(0, "Footstep"), (8, "Footstep")]},
    # DEV / ANIMATION PREVIEW: in place; markers SlideStart (f0) / Slide (f3) / Recovery (f18); 15 frames of slide, 9 of recovery
    "SS_Slime_SludgeSlide_Preview": {"loop": False, "tracks": body_tracks([
        (0, "idle_a"), (3, "slide_squash"), (6, "slide_a"), (10, "slide_b"), (14, "slide_c"), (18, "slide_a"),
        (21, "slide_rise"), (25, "slide_sag"), (29, "slide_wobble"), (33, "slide_sag"), (38, "idle_a")], 3, 4, 1),
        "markers": [(0, "SlideStart"), (3, "Slide"), (18, "Recovery")]},
    "SS_Slime_Select": {"loop": True, "tracks": body_tracks([(0, "idle_a"), (30, "select_a"), (48, "select_a"), (72, "select_b"),
                                                            (96, "select_b"), (120, "idle_a")], 8, 14, 4), "markers": []},
    "SS_Slime_Ready": {"loop": False, "tracks": body_tracks([(0, "idle_a"), (6, "ready_squash"), (12, "ready_up"), (18, "ready_a"),
                                                            (28, "ready_a"), (40, "idle_a")], 3, 5, 1),
                       "markers": [(12, "Gloop")]},
    "SS_Slime_TopKeepers": {"loop": True, "tracks": body_tracks([(0, "top_a"), (30, "top_b"), (60, "top_a")], 5, 8, 2),
                            "markers": [(30, "DripSplat")]},
    "SS_Slime_Mastery": {"loop": False, "tracks": body_tracks([(0, "idle_a"), (12, "mastery_b"), (22, "mastery_a"), (34, "mastery_c"),
                                                              (46, "mastery_b"), (58, "mastery_a"), (78, "idle_a")], 4, 7, 2),
                         "markers": [(22, "Gloop"), (46, "DripSplat")]},
}


def fcurves(action):
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out


def key_pose(arm, name, frame, bones):
    ap.sp.apply(name, arm)
    for pb in arm.pose.bones:
        if bones is not None and pb.name not in bones:
            continue
        pb.rotation_mode = "QUATERNION"
        pb.keyframe_insert("location", frame=frame)
        pb.keyframe_insert("rotation_quaternion", frame=frame)


def build_clip(arm, clip, spec):
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    last = 0
    for bones, keys in spec["tracks"]:
        use = set(bones)
        if spec.get("upper"):
            use &= UPPER
        for frame, pose in keys:
            key_pose(arm, pose, frame, use)
            last = max(last, frame)
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
    for frame, label in spec["markers"]:
        m = action.pose_markers.new(label)
        m.frame = frame
    action.frame_range = (0, last)
    return action


def main():
    if not bpy.app.background:
        raise SystemExit("build_animations.py: run in background Blender only")
    bpy.context.scene.render.fps = FPS
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for clip, spec in CLIPS.items():
        a = build_clip(arm, clip, spec)
        print("CLIP", clip, int(a.frame_range[0]), int(a.frame_range[1]), "loop" if spec["loop"] else "once", len(spec["markers"]), "markers")
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)


main()
