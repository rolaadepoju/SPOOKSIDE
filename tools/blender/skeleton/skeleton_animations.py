"""Skeleton custom clips: idle, knuckle run, upper-body carry and Rattle Apart (background only).

  blender -b --factory-startup art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend \
      --python tools/blender/skeleton/skeleton_animations.py

Writes art/blender/monsters/skeleton/default/SS_Skeleton_Default_Anim.blend (the skin .blend is never
saved) and strips art/renders/skeleton/anim_rattle.png and anim_run_idle_carry.png. 30 fps; the root
never drifts horizontally (the server moves the HumanoidRootPart).

Motion language (art bible: chunky, stubborn brawler; collapse and reassembly comedy):
- Idle: the knuckle stance breathes; the barrel heaves, the fists shift weight, the jaw chews.
- Run: a knuckle-bruiser lope. The fists pump wide of the shins and below the jaw, the torso pitched.
- Carry (upper body and face only, layered over locomotion): the right fist holds the pumpkin up beside
  the skull, the left fist guards low; victory grin.
- Rattle (SimConfig.ABILITIES.skel: DURATION 0.5 s, no windup; the server ragdolls the gameplay body
  for the whole collapse). Presentation only, layered over the ragdoll: the chunks burst apart at f0,
  rattle loose f2-f13, re-snap at f15 (0.5 s, the reassembly shove), a whole-body drop (squash), overshoot, settle by f24.
  It keys ONLY scatter translations on rest rotations plus the face, so it never fights the ragdoll.
  f0 is a one-frame brace (gritted face, a small whole-body dip; the server has no windup).
  Markers: WindupStart, Collapse, VFX, SFX 0 (bone burst); Reassemble, AttackRelease, Impact, VFX, SFX,
  CameraImpulse 15
  (reassembly shove); Recovery 18.

Every key is checked for NEW chunk overlaps against rest (deform_skeleton.py) and must be clean; carry
keys also report the carry gap.
"""

import math
import os
import shutil
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import deform_skeleton as ds  # noqa: E402
import review_witch as rv  # noqa: E402
import skeleton_face as sf  # noqa: E402
import skeleton_rigfit as fit  # noqa: E402
import witch_animations as wa  # noqa: E402
import witch_rigfit as rf  # noqa: E402

poses = fit.poses
OUT = os.path.join(fit.REPO, "art", "blender", "monsters", "skeleton", "default", "SS_Skeleton_Default_Anim.blend")
KNUCKLE_LEGS = poses.legs((0.06, -0.35, -0.94), (0.0, 0.3, -0.95))
WIDE_FISTS = poses.arms((0.42, -0.36, -0.83), (0.12, -0.45, -0.88), hand_l=(0.05, -0.6, -0.8))


def idle(dz, torso, head, arms=WIDE_FISTS):
    return poses.merge(arms, KNUCKLE_LEGS, {"__root__": ((0, 0, dz), 0), "UpperTorso": torso, "Head": head})


def run(dz, lead_left, legs):
    fwd_u, fwd_l = (0.45, -0.55, -0.7), (0.3, -0.62, -0.72)
    back_u, back_l = (0.48, 0.42, -0.77), (0.42, 0.48, -0.77)
    lu, ll = (fwd_u, fwd_l) if lead_left else (back_u, back_l)
    ru, rl = (back_u, back_l) if lead_left else (fwd_u, fwd_l)
    return poses.merge({"__root__": ((0, 0, dz), 0), "UpperTorso": ((0, -0.5, 0.87), -6 if lead_left else 6),
                        "Head": (0, -0.12, 0.99), "LeftUpperArm": lu, "LeftLowerArm": ll,
                        "RightUpperArm": poses.mirror(ru), "RightLowerArm": poses.mirror(rl)}, legs)


CARRY_ARM = {"RightUpperArm": (-0.78, -0.3, 0.55), "RightLowerArm": (-0.32, -0.38, 0.87), "RightHand": (-0.15, -0.35, 0.92)}
GUARD = {"LeftUpperArm": (0.55, -0.32, -0.77), "LeftLowerArm": (0.3, -0.5, -0.81)}
fit.S_POSES.update({
    "an_idle_a": idle(-0.1, (0, -0.34, 0.94), (0, -0.05, 1)),
    "an_idle_b": idle(-0.04, (0.03, -0.3, 0.95), (0.06, -0.02, 1)),
    "an_idle_c": idle(-0.12, (-0.02, -0.36, 0.93), (-0.04, -0.08, 1)),
    "an_run_a": run(-0.12, True, poses.legs((0, -0.6, -0.8), (0, 0.15, -0.99), (0, 0.4, -0.92), (0, 0.75, -0.66))),
    "an_run_b": run(0.02, True, poses.legs((0, -0.15, -0.99), (0, 0.4, -0.92), (0, 0.1, -0.99), (0, 0.25, -0.97))),
    "an_run_c": run(-0.12, False, poses.legs((0, 0.4, -0.92), (0, 0.75, -0.66), (0, -0.6, -0.8), (0, 0.15, -0.99))),
    "an_run_d": run(0.02, False, poses.legs((0, 0.1, -0.99), (0, 0.25, -0.97), (0, -0.15, -0.99), (0, 0.4, -0.92))),
    "an_carry_a": poses.merge(WIDE_FISTS, KNUCKLE_LEGS, {"UpperTorso": (0, -0.12, 0.99), "Head": (0, 0.0, 1)}, GUARD, CARRY_ARM),
    "an_carry_b": poses.merge(WIDE_FISTS, KNUCKLE_LEGS, {"UpperTorso": (0.04, -0.1, 0.99), "Head": (0.05, 0.03, 1)}, GUARD,
                              CARRY_ARM, {"RightUpperArm": (-0.8, -0.26, 0.54)}),
    "an_rest": {},
})
sf.EXPR.update({"chew": dict(sf.EXPR["stubborn"], jaw=3), "scowl_r": dict(sf.EXPR["stubborn"], skew=-4, eyes=(-0.03, -0.02))})

# Scatter offsets for Rattle (world studs, applied parent-first so children inherit their parent's).
SCATTER = {
    "UpperTorso": (0, 0.05, 0.3), "Head": (0.05, -0.15, 0.55), "X_Jaw": (0.18, -0.3, -0.35),
    "LeftUpperArm": (0.4, 0, 0.1), "RightUpperArm": (-0.4, 0, 0.1), "LeftLowerArm": (0.2, -0.1, -0.1),
    "RightLowerArm": (-0.2, -0.1, -0.1), "LeftHand": (0.25, -0.25, -0.15), "RightHand": (-0.25, -0.25, -0.15),
    "LeftUpperLeg": (0.15, 0, -0.05), "RightUpperLeg": (-0.15, 0, -0.05), "LeftFoot": (0.1, -0.1, 0), "RightFoot": (-0.1, -0.1, 0),
}
RATTLE = {"brace": 0.0, "burst": 1.0, "loose_a": 1.15, "loose_b": 0.9, "snap": 0.0, "squash": 0.0, "over": 0.05, "settle": 0.0}
JITTER = {"loose_a": 6, "loose_b": -6}  # degrees of skull wobble while loose
DROP = {"brace": -0.08, "squash": -0.18}  # brace dip and re-snap drop: whole body (chunks touch at rest, so no inward squeeze)

K = {
    "idle_a": ("an_idle_a", "stubborn"), "idle_b": ("an_idle_b", "chew"), "idle_c": ("an_idle_c", "scowl_r"),
    "run_a": ("an_run_a", "grit"), "run_b": ("an_run_b", "grit"), "run_c": ("an_run_c", "grit"), "run_d": ("an_run_d", "grit"),
    "carry_a": ("an_carry_a", "victory"), "carry_b": ("an_carry_b", "stubborn"),
    **{f"rattle_{k}": ("an_rest", "collapse" if v > 0.5 else ("grit" if k in ("squash", "brace") else "stubborn")) for k, v in RATTLE.items()},
    "rattle_idle": ("an_rest", "stubborn"),
}
FACE_BONES = {"X_Jaw", "X_Brow", "X_Eye_L", "X_Eye_R"}
UPPER = {"UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"} | FACE_BONES
CLIPS = {
    "SS_Skeleton_Idle": {"loop": True, "keys": [(0, "idle_a"), (24, "idle_b"), (48, "idle_c"), (72, "idle_a")], "markers": []},
    "SS_Skeleton_Run": {"loop": True, "keys": [(0, "run_a"), (5, "run_b"), (10, "run_c"), (15, "run_d"), (20, "run_a")],
                        "markers": [(0, "Footstep"), (10, "Footstep")]},
    "SS_Skeleton_Carry": {"loop": True, "upper": True, "keys": [(0, "carry_a"), (36, "carry_b"), (72, "carry_a")], "markers": []},
    "SS_Skeleton_Rattle": {"loop": False, "keys": [(0, "rattle_brace"), (2, "rattle_burst"), (6, "rattle_loose_a"), (10, "rattle_loose_b"),
                                                   (13, "rattle_burst"), (15, "rattle_snap"), (17, "rattle_squash"), (20, "rattle_over"),
                                                   (24, "rattle_settle")],
                           "markers": [(0, "WindupStart"), (0, "Collapse"), (0, "VFX"), (0, "SFX"), (15, "Reassemble"), (15, "AttackRelease"), (15, "Impact"), (15, "VFX"),
                                       (15, "SFX"), (15, "CameraImpulse"), (18, "Recovery")]},
}


def scatter(arm, amount, wobble=0.0):
    pb = arm.pose.bones
    for bone in poses.ORDER:
        if bone in SCATTER and bone in pb and amount:
            pb[bone].matrix = Matrix.Translation(Vector(SCATTER[bone]) * amount) @ pb[bone].matrix
            bpy.context.view_layer.update()
    if wobble:
        head = pb["Head"]
        poses.rotate_about(head, Matrix.Rotation(math.radians(wobble), 4, "Y").to_quaternion(), head.head.copy())
        bpy.context.view_layer.update()


def apply_key(arm, name):
    body, face = K[name]
    sf.apply_expr(arm, face, body=body)
    if name.startswith("rattle_") and name != "rattle_idle":
        k = name[len("rattle_"):]
        scatter(arm, RATTLE[k], JITTER.get(k, 0.0))
        if k in DROP:
            root = arm.pose.bones["HumanoidRootPart"]
            root.matrix = Matrix.Translation((0, 0, DROP[k])) @ root.matrix
            bpy.context.view_layer.update()


def check_keys(arm, body, groups, rest_hits):
    bad = []
    for name in K:
        apply_key(arm, name)
        new = {k: n for k, n in ds.overlaps(ds.bone_trees(body, groups)).items() if k not in rest_hits}
        extra = ""
        if name.startswith("carry"):
            g, who, _ = rf.carry_gap([body, bpy.data.objects["SS_Skeleton_Default_Face"]], arm)
            extra = f" carry_gap={g:.2f}"
            if g < 0:
                bad.append(name)
        print(f"KEY {name:16s} new_overlaps={len(new)}{extra} " + " ".join(f"{a}/{b}={n}" for (a, b), n in sorted(new.items())))
        if new:
            bad.append(name)
    return bad


def build_clip(arm, clip, spec):
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    for frame, name in spec["keys"]:
        apply_key(arm, name)
        for pb in arm.pose.bones:
            if spec.get("upper") and pb.name not in UPPER:
                continue  # upper-body clip: root, hips and legs stay with locomotion
            pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("location", frame=frame)
            pb.keyframe_insert("rotation_quaternion", frame=frame)
    for fc in wa.fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.easing = "AUTO"
            if clip == "SS_Skeleton_Rattle" and kp.co.x in (0, 13):
                kp.interpolation = "EXPO"  # the burst and the re-snap are snaps, not drifts
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def main():
    if not bpy.app.background:
        raise SystemExit("skeleton_animations.py: run in background Blender only")
    for b in ("X_Jaw", "X_Brow", "X_Eye_L", "X_Eye_R"):
        if b not in poses.ORDER:
            poses.ORDER.append(b)
    bpy.context.scene.render.fps = 30
    arm = bpy.data.objects["SS_Skeleton_Default_Rig"]
    body = bpy.data.objects["SS_Skeleton_Default_Body"]
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    groups = ds.bone_groups(body)
    rest_hits = ds.overlaps(ds.bone_trees(body, groups))
    bad = check_keys(arm, body, groups, rest_hits)
    print("KEYS_CLEAN" if not bad else "KEYS_CHECK " + ",".join(bad))
    if bad and not os.environ.get("SS_FORCE"):
        raise SystemExit(1)
    actions = {clip: build_clip(arm, clip, spec) for clip, spec in CLIPS.items()}
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for o in ref.objects:
            o.hide_render = True
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
    if os.environ.get("SS_NO_RENDER"):
        return
    world, lights = rv.RIGS["neutral"]
    for n, k, loc, e, c, s in lights:
        rv.light(n, k, loc, (0, 0, 3.4), e, c, s)
    rv.setup(420, 560, world)
    os.makedirs(fit.TILES, exist_ok=True)
    strips = {"anim_rattle.png": ("SS_Skeleton_Rattle", [0, 2, 6, 10, 13, 15, 17, 20, 24]),
              "anim_run_idle_carry.png": [("SS_Skeleton_Run", [0, 5, 10, 15]), ("SS_Skeleton_Idle", [0, 24, 48]),
                                          ("SS_Skeleton_Carry", [0, 36])]}
    for sheet, spec in strips.items():
        tiles = []
        for clip, frames in ([spec] if isinstance(spec, tuple) else spec):
            arm.animation_data.action = actions[clip]
            for f in frames:
                bpy.context.scene.frame_set(f)
                rv.camera((-9, -11, 6.7), (0, 0.2, 3.2), lens=40)
                tiles.append(os.path.join(fit.TILES, f"an_{clip}_f{f:02d}.png"))
                rv.render(tiles[-1])
        fit.contact_sheet(tiles, len(tiles), os.path.join(fit.RENDERS, sheet))
    if not os.environ.get("SS_TILES"):
        shutil.rmtree(fit.TILES, ignore_errors=True)
    print("STRIPS", fit.RENDERS)


if __name__ == "__main__":
    main()
