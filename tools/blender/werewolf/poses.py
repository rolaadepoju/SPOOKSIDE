"""Named test poses for the werewolf (rig-fit, deformation, expressions, key poses).

Poses are authored as WORLD target directions per bone (Blender space: X = character left,
-Y = forward, Z = up), applied parent-first, plus an optional twist (degrees about the new
direction) and a root offset/rotation. Contract-bone poses stay inside the R15 limits from
art/rig/rig_reference.json (shoulder cone 110, elbow 120, hip 40 cone / 80 twist, knee 120,
waist 20, neck 45); heavier ragdoll poses mimic what the physics ragdoll produces at its limits.

Used by render_review.py (pose argument) and the deformation pass. Never saves anything.
"""

import math

import bpy
from mathutils import Matrix, Quaternion, Vector

ORDER = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "X_Tail_01", "X_Tail_02", "X_Tail_03", "X_Ear_L", "X_Ear_R", "X_Jaw", "X_Brow_L", "X_Brow_R",
]


def mirror(d):
    return (-d[0], d[1], d[2])


def arms(upper_l, lower_l, upper_r=None, lower_r=None, hand_l=None, hand_r=None):
    out = {"LeftUpperArm": upper_l, "LeftLowerArm": lower_l,
           "RightUpperArm": upper_r or mirror(upper_l), "RightLowerArm": lower_r or mirror(lower_l)}
    if hand_l:
        out["LeftHand"] = hand_l
        out["RightHand"] = hand_r or mirror(hand_l)
    return out


def legs(upper_l, lower_l, upper_r=None, lower_r=None):
    return {"LeftUpperLeg": upper_l, "LeftLowerLeg": lower_l,
            "RightUpperLeg": upper_r or mirror(upper_l), "RightLowerLeg": lower_r or mirror(lower_l)}


def merge(*parts):
    out = {}
    for p in parts:
        out.update(p)
    return out


# Face acting helpers (X_ bones; directions relative to rest are easier as angles).
def face(jaw=0.0, brow=0.0, ears=0.0):
    """jaw: degrees open (down). brow: + raised/surprised, - lowered/angry. ears: + forward/up, - flat back."""
    return {"__face__": (jaw, brow, ears)}


POSES = {
    "rest": {},
    # --- rig-fit / deformation suite ---
    "arms_up": arms((0.94, 0, 0.34), (0.9, 0, 0.44)),
    "arms_forward": arms((0, -1, 0.05), (0, -1, 0.1)),
    "arms_back": arms((0.15, 0.85, -0.5), (0.15, 0.7, -0.7)),
    "shoulder_extreme": arms((0.25, -0.55, 0.8), (0.3, -0.85, 0.4), upper_r=(-0.7, 0.55, -0.45), lower_r=(-0.6, 0.3, -0.75)),
    "elbows_bent": arms((0.25, -0.1, -0.96), (0.3, -0.95, 0.05)),
    "crouch": merge({"__root__": ((0, 0, -0.7), 0), "UpperTorso": (0, -0.35, 0.94), "Head": (0, -0.25, 0.97)},
                    legs((0.05, -0.75, -0.66), (0.0, 0.62, -0.78)), arms((0.2, -0.45, -0.87), (0.2, -0.7, -0.7))),
    "twist_torso": {"UpperTorso": ((0, -0.1, 1.0), 35), "Head": ((0.15, -0.1, 1.0), -25)},
    # --- Pounce key poses (also the animation keys, Pass H) ---
    "pounce_anticipation": merge(
        {"__root__": ((0, 0.35, -0.85), 0), "UpperTorso": (0, -0.55, 0.84), "Head": (0, -0.2, 0.98), "X_Tail_01": (0, 0.9, 0.2)},
        legs((0.08, -0.78, -0.62), (0.0, 0.66, -0.75)),
        arms((0.3, 0.5, -0.81), (0.25, 0.25, -0.93)),
        face(jaw=12, brow=-1, ears=-0.6)),
    "pounce_launch": merge(
        {"__root__": ((0, -0.4, 0.2), -25), "UpperTorso": (0, -0.75, 0.66), "Head": (0, -0.55, 0.84), "X_Tail_01": (0, 0.85, -0.45)},
        legs((0.05, 0.55, -0.83), (0.0, 0.75, -0.66)),
        arms((0.25, -0.9, 0.36), (0.2, -0.95, 0.25)),
        face(jaw=28, brow=-1, ears=-1)),
    "pounce_flight": merge(
        {"__root__": ((0, -0.8, 0.9), -55), "UpperTorso": (0, -0.85, 0.5), "Head": (0, -0.7, 0.7), "X_Tail_01": (0, 0.95, -0.2)},
        legs((0.12, 0.7, -0.7), (0.05, 0.9, -0.43)),
        arms((0.35, -0.9, 0.25), (0.3, -0.92, -0.25), hand_l=(0.25, -0.75, -0.6)),
        face(jaw=34, brow=-1, ears=-1)),
    "pounce_impact": merge(
        {"__root__": ((0, -1.3, -0.25), -20), "UpperTorso": (0, -0.7, 0.71), "Head": (0, -0.5, 0.86), "X_Tail_01": (0, 0.7, 0.7)},
        legs((0.15, -0.45, -0.89), (0.05, 0.75, -0.66), upper_r=(-0.15, 0.55, -0.83), lower_r=(-0.05, 0.8, -0.6)),
        arms((0.45, -0.75, -0.48), (0.3, -0.55, -0.78)),
        face(jaw=30, brow=-1, ears=-1)),
    "pounce_recover": merge(
        {"__root__": ((0, -1.3, -0.4), 0), "UpperTorso": (0, -0.4, 0.92), "Head": (0, -0.15, 0.99), "X_Tail_01": (0, 0.8, 0.45)},
        legs((0.1, -0.55, -0.83), (0.0, 0.45, -0.89)),
        arms((0.35, -0.3, -0.89), (0.3, -0.45, -0.84)),
        face(jaw=8, brow=-0.5, ears=0.0)),
    # --- carrier (Pass J presentation: claim the pumpkin above, do not move the carry point) ---
    "carry": merge(
        {"UpperTorso": (0, 0.08, 1.0), "Head": (0, 0.3, 0.95), "X_Tail_01": (0, 0.8, 0.6)},
        arms((0.45, -0.84, 0.32), (0.15, -0.45, 0.88)),
        face(jaw=6, brow=0.3, ears=0.8)),
    "carry_b": merge(
        {"__root__": ((0, 0, 0.05), 0), "UpperTorso": (0, 0.12, 0.99), "Head": (0.05, 0.34, 0.94), "X_Tail_01": (0, 0.85, 0.5)},
        arms((0.5, -0.8, 0.3), (0.2, -0.4, 0.9)),
        face(jaw=10, brow=0.2, ears=1.0)),
    # --- hits and ragdoll ---
    "heavy_hit": merge(
        {"__root__": ((0, 0.45, 0.25), 22), "UpperTorso": (0, 0.45, 0.89), "Head": (0.1, 0.55, 0.83), "X_Tail_01": (0, 0.6, -0.8)},
        arms((0.85, -0.35, 0.4), (0.9, -0.2, 0.38)), legs((0.1, -0.4, -0.91), (0.0, 0.3, -0.95)),
        face(jaw=26, brow=1, ears=-1)),
    "ragdoll_twisted": merge(
        {"__root__": ((0.3, 0.2, -2.2), 0, (0, 75, 30)), "UpperTorso": ((0.3, -0.3, 0.9), 40), "Head": (0.6, -0.2, 0.77)},
        arms((0.95, 0.2, 0.2), (0.6, -0.2, 0.77), upper_r=(-0.3, 0.6, -0.74), lower_r=(-0.1, 0.9, -0.42)),
        legs((0.55, -0.3, -0.78), (0.4, 0.4, -0.82), upper_r=(-0.3, 0.6, -0.74), lower_r=(-0.2, 0.2, -0.96)),
        face(jaw=20, brow=1, ears=-1)),
    "ragdoll_fallen": merge(
        {"__root__": ((0, 1.6, -2.4), 0, (-85, 0, 0)), "UpperTorso": (0, 0.2, 0.98), "Head": (0.3, 0.35, 0.89)},
        arms((0.9, 0.0, 0.42), (0.7, -0.3, 0.65)), legs((0.4, 0.0, -0.92), (0.3, 0.3, -0.9)),
        face(jaw=18, brow=1, ears=-1)),
    # --- face expressions (Pass C) ---
    "face_idle": face(jaw=4, brow=0.0, ears=0.3),
    "face_hunting": merge({"Head": (0, -0.3, 0.95)}, face(jaw=0, brow=-1.0, ears=1.0)),
    "face_attack": merge({"Head": (0, 0.28, 0.96)}, face(jaw=38, brow=-1.2, ears=-1.0)),  # roar: head pitched up so the jaw clears the chest
    "face_hit": merge({"Head": ((0.4, 0.1, 0.91), 18)}, face(jaw=14, brow=1.4, ears=-1.0)),  # snapped sideways, startled brow
    "face_victory": merge({"Head": ((-0.15, 0.12, 0.98), -10)}, face(jaw=10, brow=-0.4, ears=1.0)),  # smug cocked head, sly brow, ears up
}


def rotate_about(pb, rotation, pivot):
    m = Matrix.Translation(pivot) @ rotation.to_matrix().to_4x4() @ Matrix.Translation(-pivot)
    pb.matrix = m @ pb.matrix


def apply_face(armature, jaw, brow, ears):
    pose = armature.pose.bones
    if jaw:
        jb = pose["X_Jaw"]
        rotate_about(jb, Quaternion(Vector((1, 0, 0)), math.radians(jaw)), jb.head.copy())  # +X rotation swings the forward-pointing jaw down
        bpy.context.view_layer.update()
    if brow:
        for name, s in (("X_Brow_L", 1), ("X_Brow_R", -1)):
            b = pose[name]
            # + raises the outer brow tuft, - drops the inner end toward the nose (angry V)
            rotate_about(b, Quaternion(Vector((0, 1, 0)), math.radians(14 * brow * s)), b.head.copy())
            bpy.context.view_layer.update()
            b.matrix = Matrix.Translation(Vector((0, 0, 0.05 * brow))) @ b.matrix
            bpy.context.view_layer.update()
    if ears:
        for name, s in (("X_Ear_L", 1), ("X_Ear_R", -1)):
            e = pose[name]
            # + pricks the ears forward/up, - pins them flat back
            rotate_about(e, Quaternion(Vector((1, 0, 0)), math.radians(-22 * ears)), e.head.copy())
            bpy.context.view_layer.update()
            rotate_about(e, Quaternion(Vector((0, 1, 0)), math.radians(-12 * ears * s)), e.head.copy())
            bpy.context.view_layer.update()


def apply(name, armature=None):
    armature = armature or next(o for o in bpy.data.objects if o.type == "ARMATURE")
    spec = POSES[name]
    for pb in armature.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    pose = armature.pose.bones
    root = spec.get("__root__")
    if root:
        offset = Vector(root[0])
        rot = root[2] if len(root) > 2 else (0, 0, 0)
        rb = pose["HumanoidRootPart"]
        pivot = rb.head.copy()
        q = Matrix.Identity(4)
        if any(rot):
            from mathutils import Euler
            q = Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        rb.matrix = Matrix.Translation(pivot + offset) @ q @ Matrix.Translation(-pivot) @ rb.matrix
        bpy.context.view_layer.update()
        pitch = root[1]
        if pitch:
            rotate_about(rb, Quaternion(Vector((1, 0, 0)), math.radians(pitch)), rb.head.copy())
            bpy.context.view_layer.update()
    for bone in ORDER:
        if bone not in spec or bone not in pose:
            continue
        target = spec[bone]
        twist = 0.0
        if isinstance(target, tuple) and len(target) == 2 and isinstance(target[0], tuple):
            target, twist = target
        pb = pose[bone]
        current = (pb.tail - pb.head).normalized()
        want = Vector(target).normalized()
        q = current.rotation_difference(want)
        if twist:
            q = Quaternion(want, math.radians(twist)) @ q
        rotate_about(pb, q, pb.head.copy())
        bpy.context.view_layer.update()
    if "__face__" in spec:
        apply_face(armature, *spec["__face__"])
    print("POSE", name)
