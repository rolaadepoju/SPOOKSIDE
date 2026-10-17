"""Named stress poses for the Slime (run inside Blender, never saves).

Same idea as tools/blender/vampire/vampire_poses.py. Every bone rotates about its MESH joint (slime_rig_data.JOINT) because
the contract bone heads are frozen at the R15 positions; the pose carries the resulting translation (Roblox poses are
full CFrames). Spec per bone:
  (rx, ry, rz)                         delta rotation in degrees about the world axes, pivoting on the mesh joint
  {"r": (..), "t": (..), "aim": (x, y, z), "ext": studs}   optional rotation, world translation, absolute aim of the
                                       rest segment (arm bones) and extension along the (aimed) segment (the pulled goo)
  "__reach_Left" / "__reach_Right": {"T": hand centre target, "bow": Vector, "cup": direction of the hand}
                                       a tiny solver that aims and extends UpperArm / LowerArm / Hand so the hand centre
                                       lands on T (the arms are stretched nubs, not fixed-length limbs)
Conventions (Blender world): +X character left, -Y forward, Z up; +rx pitches DOWN/forward, +ry rolls the top toward +X,
+rz turns CCW seen from above.
"""

import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import slime_rig_data as D  # noqa: E402

V = Vector
ORDER = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "X_Curl", "X_Drip_Lip", "X_Drip_Hand", "X_Drip_Hip", "X_Goo_Belly", "X_Goo_Back",
]
CARRY = V((0, -1.5, 8.69))


def mir_rot(r):
    return (r[0], -r[1], -r[2])


def both(left, right=None):
    """Mirror a left-arm/leg spec onto the right bones (names handled by the caller)."""
    return left, right if right is not None else left


def sym(prefix_specs):
    """{'UpperLeg': (spec_left, spec_right_or_None)} -> bone dict."""
    out = {}
    for key, (l, r) in prefix_specs.items():
        out["Left" + key] = l
        out["Right" + key] = r if r is not None else _mirror(l)
    return out


def _mirror(spec):
    if isinstance(spec, tuple):
        return mir_rot(spec)
    out = dict(spec)
    if "r" in out:
        out["r"] = mir_rot(out["r"])
    if "t" in out:
        t = out["t"]
        out["t"] = (-t[0], t[1], t[2])
    if "aim" in out:
        a = out["aim"]
        out["aim"] = (-a[0], a[1], a[2])
    return out


def S(**kw):
    return kw


POSES = {
    "rest": {},
    # 1 neutral = rest. 2 arms wide: both nubs thrown out sideways and stretched a little
    "stress_arms_wide": {
        "LeftUpperArm": S(aim=(1.0, -0.15, 0.25), ext=0.6),
        "LeftLowerArm": S(aim=(1.0, -0.1, 0.35), ext=0.9),
        "LeftHand": S(aim=(1.0, -0.05, 0.4)),
        "__reach_Right": {"T": V((-4.7, -0.5, 4.3)), "elbow": V((-3.0, -0.3, 3.8)), "cup": V((-1.0, 0.0, 0.1))},
    },
    # 3 arms forward
    "stress_arms_forward": {
        "LeftUpperArm": S(aim=(0.3, -1.0, 0.25), ext=0.5),
        "LeftLowerArm": S(aim=(0.1, -1.0, 0.2), ext=1.0),
        "LeftHand": S(aim=(0.0, -1.0, 0.15)),
        "__reach_Right": {"T": V((-1.9, -3.4, 3.7)), "elbow": V((-2.9, -1.6, 3.5)), "cup": V((0.0, -1.0, 0.1))},
    },
    # 4 extreme elbow bend: the forearm folds back 110 degrees onto the upper arm
    "stress_elbow": {
        "LeftUpperArm": S(aim=(0.9, -0.45, 0.2), ext=0.5),
        "LeftLowerArm": S(aim=(-0.2, -0.55, 0.8), ext=0.4),
        "LeftHand": S(aim=(-0.4, -0.2, 0.9)),
        "__reach_Right": {"T": V((-2.4, -2.1, 5.0)), "elbow": V((-3.5, -1.3, 3.7)), "cup": V((0.4, -0.2, 0.9))},
    },
    # 5 extreme knee bend (the gameplay legs live in the lower mass): deep crouch, thighs forward, shins folded back
    "stress_knee": {
        "HumanoidRootPart": S(t=(0, 0, -0.5)),
        "UpperTorso": S(r=(14, 0, 0)),
        "Head": S(r=(-8, 0, 0)),
        **sym({
            "UpperLeg": ((42, 0, 0), None),
            "LowerLeg": ((-72, 0, 0), None),
            "Foot": ((30, 0, 0), None),
        }),
    },
    # 6 head turn
    "stress_headturn": {"UpperTorso": (0, 0, 12), "Head": (5, -6, 24), "X_Curl": (0, 12, 0)},
    # 7 body twist
    "stress_twist": {"LowerTorso": (0, 0, -14), "UpperTorso": (0, 0, 32), "Head": (0, 0, -14)},
    # 8 pumpkin carry: the mass stretches tall, both arms are pulled up out of the shoulders and cup the pumpkin
    "carry": {
        "UpperTorso": S(r=(-4, 0, 0), t=(0, -0.1, 0.5)),
        "Head": S(r=(-4, 0, 0), t=(0, -0.2, 0.2)),
        "X_Curl": (-12, 0, 0),
        "__reach_Left": {"T": V((1.55, -1.5, 7.45)), "bow": V((0.9, -0.2, 0.0)), "cup": V((-0.75, 0.0, 0.65))},
        "__reach_Right": {"T": V((-1.55, -1.5, 7.45)), "elbow": V((-3.1, -0.9, 5.5)), "cup": V((0.75, 0.0, 0.65))},
    },
    # 9 throw-prep: leans back, both arms stretched back over the head (pumpkin wound up behind)
    "throw_prep": {
        "UpperTorso": S(r=(-24, 0, 4), t=(0, 0.5, 0.2)),
        "Head": S(r=(-10, 0, 0)),
        "X_Curl": (-18, 0, 0),
        "__reach_Left": {"T": V((1.35, 0.9, 7.0)), "bow": V((0.8, 0.5, 0.0)), "cup": V((-0.5, 0.3, 0.8))},
        "__reach_Right": {"T": V((-1.0, 0.9, 7.0)), "elbow": V((-2.9, 0.3, 5.5)), "cup": V((0.5, 0.3, 0.8))},
    },
    # 10 Sludge Slide: flattened, stretched forward, the puddle leading, arms trailing, head low
    "sludge_slide": {
        "LowerTorso": S(t=(0, -0.5, -0.05)),
        "UpperTorso": S(r=(52, 0, 0), t=(0, -1.8, -1.6)),
        "Head": S(r=(-34, 0, 0), t=(0, -1.0, -0.6)),
        "X_Curl": (-30, 0, 0),
        "X_Goo_Back": S(t=(0, -0.2, -0.45)),
        "X_Goo_Belly": S(t=(0, -0.2, -0.3)),
        **sym({
            "UpperLeg": (S(r=(-35, 0, 0), t=(0.25, -1.0, 0.0)), None),
            "LowerLeg": (S(r=(-10, 0, 0), t=(0.15, -0.9, 0)), None),
            "Foot": (S(t=(0.3, -1.1, 0)), None),
        }),
        "LeftUpperArm": S(aim=(0.85, 0.35, 0.25), ext=0.5),
        "LeftLowerArm": S(aim=(0.55, 0.8, 0.1), ext=1.0),
        "LeftHand": S(aim=(0.3, 1.0, 0.0)),
        "__reach_Right": {"T": V((-3.3, 2.0, 1.1)), "elbow": V((-3.2, 0.5, 1.8)), "cup": V((-0.3, 1.0, 0.0))},
    },
    # squash: the mass sits down into the puddle and spreads (belly and back bulge, the skirt widens)
    "squash": {
        "UpperTorso": S(t=(0, 0, -1.0)),
        "Head": S(t=(0, 0, -0.55)),
        "X_Goo_Belly": S(t=(0, -0.55, -0.1)),
        "X_Goo_Back": S(t=(0, 0.5, -0.1)),
        "X_Curl": (14, 0, 0),
        **sym({
            "UpperLeg": (S(t=(0.55, 0, 0)), None),
            "LowerLeg": (S(t=(0.25, 0, 0)), None),
            "Foot": (S(t=(0.45, -0.1, 0)), None),
        }),
        "LeftUpperArm": S(aim=(1.0, -0.2, 0.5), ext=0.5),
        "LeftLowerArm": S(aim=(1.0, -0.2, 0.2), ext=0.5),
        "__reach_Right": {"T": V((-4.3, -0.4, 2.5)), "elbow": V((-3.0, -0.2, 2.9)), "cup": V((-1.0, 0.0, -0.2))},
    },
    # stretch: pulled tall and thin (belly and back pinch in), arms raised overhead, the skirt narrows
    "stretch": {
        "LowerTorso": S(t=(0, 0, 0.15)),
        "UpperTorso": S(t=(0, 0, 1.1)),
        "Head": S(t=(0, 0, 0.9), r=(-4, 0, 0)),
        "X_Goo_Belly": S(t=(0, 0.35, 0.1)),
        "X_Goo_Back": S(t=(0, -0.3, 0.1)),
        "X_Curl": (-8, 0, 0),
        **sym({
            "UpperLeg": (S(t=(-0.3, 0, 0)), None),
            "LowerLeg": (S(t=(-0.15, 0, 0)), None),
            "Foot": (S(t=(-0.3, 0, 0)), None),
        }),
        "__reach_Left": {"T": V((0.9, -0.3, 8.6)), "bow": V((0.5, -0.1, 0.0)), "cup": V((0.0, 0.0, 1.0))},
        "__reach_Right": {"T": V((-0.9, -0.3, 8.6)), "elbow": V((-2.9, -0.5, 6.0)), "cup": V((0.0, 0.0, 1.0))},
    },
}


# ---- engine -----------------------------------------------------------------------------------------------------


def _delta(pb):
    return pb.matrix @ pb.bone.matrix_local.inverted()


def _pivot(pb, bone):
    j = D.JOINT.get(bone)
    if j is None:  # X_ bones pivot on their own head
        return pb.head.copy()
    return _delta(pb) @ j


def _rotate_about(pb, q, pivot):
    m = Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot)
    pb.matrix = m @ pb.matrix


def _translate(pb, t):
    pb.matrix = Matrix.Translation(t) @ pb.matrix


def _update():
    bpy.context.view_layer.update()


def _aim(pb, bone, target_dir, ext=0.0):
    cur = (_delta(pb).to_3x3() @ D.SEG[bone]).normalized()
    q = cur.rotation_difference(Vector(target_dir).normalized())
    _rotate_about(pb, q, _pivot(pb, bone))
    _update()
    if ext:
        _translate(pb, Vector(target_dir).normalized() * ext)
        _update()


def _apply_spec(pb, bone, spec):
    if isinstance(spec, tuple):
        spec = {"r": spec}
    if "r" in spec:
        q = Euler([math.radians(a) for a in spec["r"]]).to_quaternion()
        _rotate_about(pb, q, _pivot(pb, bone))
        _update()
    if "aim" in spec:
        _aim(pb, bone, spec["aim"], spec.get("ext", 0.0))
    elif "ext" in spec:
        d = (_delta(pb).to_3x3() @ D.SEG[bone]).normalized()
        _translate(pb, d * spec["ext"])
        _update()
    if "t" in spec:
        _translate(pb, Vector(spec["t"]))
        _update()


def _reach(pose, side, spec):
    up, lo, hd = pose[side + "UpperArm"], pose[side + "LowerArm"], pose[side + "Hand"]
    T = Vector(spec["T"])
    cup = Vector(spec["cup"]).normalized()
    j1 = _pivot(up, side + "UpperArm")
    v = T - j1
    elbow = Vector(spec["elbow"]) if "elbow" in spec else j1 + v * 0.5 + Vector(spec.get("bow", (0, 0, 0)))
    l1 = D.SEG_LEN[side + "UpperArm"]
    a1 = (elbow - j1).normalized()
    _aim(up, side + "UpperArm", a1, max(0.0, (elbow - j1).length - l1))
    j2 = _pivot(lo, side + "LowerArm")
    lh = D.SEG_LEN[side + "Hand"]
    wrist = T - cup * lh
    a2 = (wrist - j2).normalized()
    _aim(lo, side + "LowerArm", a2, max(0.0, (wrist - j2).length - D.SEG_LEN[side + "LowerArm"]))
    _aim(hd, side + "Hand", cup)


def apply(name, armature=None):
    arm = armature or next(o for o in bpy.data.objects if o.type == "ARMATURE")
    spec = POSES[name]
    pose = arm.pose.bones
    for pb in pose:
        pb.matrix_basis = Matrix.Identity(4)
    _update()
    for bone in ORDER:
        if bone in pose and bone in spec:
            _apply_spec(pose[bone], bone, spec[bone])
        if bone == "RightHand":
            for side in ("Left", "Right"):
                if "__reach_" + side in spec:
                    _reach(pose, side, spec["__reach_" + side])
    # bones moved after the arm reach (X_ bones that ride the hand) need the final parent transform: spec'd above in ORDER
    _update()
