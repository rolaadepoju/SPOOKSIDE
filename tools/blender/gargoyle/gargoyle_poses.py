"""Named stress poses for the rigged Gargoyle (run inside Blender, never saves).

Same method as tools/blender/vampire/vampire_poses.py: the Gargoyle is a squat 6.4-stud stone body on the 5.5-stud R15
skeleton, so arm/leg bones rotate about the MESH joints (MESH_SEG, shared with rig_gargoyle.py).
Spec per bone: (x, y, z) = absolute WORLD direction of the mesh segment (+X character left, -Y forward, Z up);
("d", (rx, ry, rz)) = delta rotation in degrees about the world axes at the joint; "__root__": ((dx, dy, dz), (rx, ry, rz)).
"__wing_L__" / "__wing_R__": (open, fold_extra, lean): the wing bone rolls `open` degrees about its root (+ opens, - closes
tighter; mirrored for the right wing) and leans `lean` degrees forward; the fold helper follows the wing and bends
`fold_extra` degrees more about the elbow (+ opens the peak outward, - folds it in). X_WingFold_* is a depth 1 sibling of
X_Wing_*, so a pose carries both (the helper rotates with the wing).
"""

import math

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

V = Vector
MESH_SEG = {
    "LeftUpperArm": (V((1.6, 0.1, 3.35)), V((2.3, -0.5, 2.2))),
    "LeftLowerArm": (V((2.3, -0.5, 2.2)), V((2.4, -0.75, 1.2))),
    "LeftHand": (V((2.4, -0.75, 1.2)), V((2.4, -0.9, 0.4))),
    "LeftUpperLeg": (V((0.85, 0.4, 1.5)), V((0.9, 0.12, 0.85))),
    "LeftLowerLeg": (V((0.9, 0.12, 0.85)), V((0.9, -0.05, 0.5))),
    "LeftFoot": (V((0.9, -0.05, 0.5)), V((0.9, -0.9, 0.35))),
}
for k in list(MESH_SEG):
    a, b = MESH_SEG[k]
    MESH_SEG[k.replace("Left", "Right")] = (V((-a.x, a.y, a.z)), V((-b.x, b.y, b.z)))
WING_ROOT = {"L": V((1.2, 0.95, 3.85)), "R": V((-1.2, 0.95, 3.85))}
WING_ELBOW = {"L": V((1.8, 0.9, 5.1)), "R": V((-1.7, 0.9, 4.9))}
WING_TIP = {"L": V((2.55, 0.8, 6.15)), "R": V((-2.3, 0.85, 5.8))}
# the wings hinge low on the back (a cloak opening from its lower edge), not at the high root: a pendulum about the root
# would swing the finger folds across the spine
WING_HINGE = {"L": V((1.3, 1.0, 1.7)), "R": V((-1.3, 1.0, 1.7))}
PIVOT = {"Head": V((0.0, -0.2, 3.7)), "UpperTorso": V((0.0, 0.1, 2.3)), "LowerTorso": V((0.0, 0.2, 1.6))}
ORDER = [
    "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]


def D(rx=0.0, ry=0.0, rz=0.0):
    return ("d", (rx, ry, rz))


def mirv(v):
    return (-v[0], v[1], v[2])


def arms(u, l, h, ru=None, rl=None, rh=None):
    return {
        "LeftUpperArm": u, "LeftLowerArm": l, "LeftHand": h,
        "RightUpperArm": ru or mirv(u), "RightLowerArm": rl or mirv(l), "RightHand": rh or mirv(h),
    }


def legs(u, l, f):
    return {
        "LeftUpperLeg": u, "LeftLowerLeg": l, "LeftFoot": f,
        "RightUpperLeg": mirv(u), "RightLowerLeg": mirv(l), "RightFoot": mirv(f),
    }


def wings(o, fold=0.0, lean=0.0, o_r=None, fold_r=None):
    return {"__wing_L__": (o, fold, lean), "__wing_R__": (o if o_r is None else o_r, fold if fold_r is None else fold_r, lean)}


def merge(*ds):
    out = {}
    for d in ds:
        out.update(d)
    return out


REST_ARMS = arms((0.7, -0.6, -1.15), (0.1, -0.25, -1.0), (0.0, -0.15, -0.8))
POSES = {
    "rest": {},
    "stress_arms_wide": merge(arms((0.95, -0.05, -0.3), (0.95, -0.05, -0.2), (0.9, -0.1, -0.35)), wings(25, 8)),
    "stress_arms_forward": merge(arms((0.3, -0.95, -0.15), (0.2, -1.0, -0.1), (0.15, -1.0, -0.2)), {"UpperTorso": D(6)}),
    "stress_elbow_bend": merge(arms((0.75, -0.55, -0.45), (0.05, -0.55, 0.85), (0.0, -0.6, 0.8))),
    "stress_knee_bend": merge(
        {"__root__": ((0, -0.15, -0.35), (0, 0, 0)), "UpperTorso": D(8)},
        legs((0.08, -0.9, -0.35), (0.0, 0.7, -0.7), (0.0, -0.95, -0.2)),
        arms((0.55, -0.7, -0.7), (0.1, -0.45, -0.9), (0.0, -0.3, -0.9)),
    ),
    "stress_headturn": {"UpperTorso": D(0, 0, 14), "Head": D(6, -8, 46)},
    "stress_twist": merge({"UpperTorso": D(0, 0, 30), "Head": D(0, 0, -22)}, wings(6, 0)),
    "carry": merge(  # fit_carry.py: fists touch the Hero Pumpkin, shoulders lifted, arm chain telescoped
        {"UpperTorso": ("d", (-3, 0.0, 0.0)), "Head": ("d", (-8, 0.0, 0.0)), "__shift__": {"LeftUpperArm": (0, 0, 1.1), "LeftLowerArm": (-0.215, -0.141, 0.261), "LeftHand": (-0.151, 0.015, 0.286), "RightUpperArm": (0, 0, 1.099), "RightLowerArm": (0.184, -0.084, 0.237), "RightHand": (0.013, -0.002, 0.058)}, "LeftUpperArm": (0.668, 0.032, 0.744), "LeftLowerArm": (-0.587, -0.385, 0.712), "LeftHand": (-0.467, 0.047, 0.883), "RightUpperArm": (-0.547, -0.344, 0.764), "RightLowerArm": (0.591, -0.269, 0.761), "RightHand": (0.214, -0.038, 0.976)},
        wings(-10, -12),
    ),
    "throw_prep": merge(  # fit_carry.py: fists touch the Hero Pumpkin, shoulders lifted, arm chain telescoped
        {"UpperTorso": ("d", (-8, 0, 16)), "Head": ("d", (-6, 0, -12)), "__shift__": {"LeftUpperArm": (0, 0, 1.1), "LeftLowerArm": (-0.368, -0.348, 0.467), "LeftHand": (-0.106, -0.359, 0.331), "RightUpperArm": (0, 0, 1.085), "RightLowerArm": (0.190, -0.086, 0.251), "RightHand": (0.0, 0.0, 0.0)}, "LeftUpperArm": (0.724, 0.232, 0.650), "LeftLowerArm": (-0.534, -0.505, 0.678), "LeftHand": (-0.212, -0.719, 0.662), "RightUpperArm": (-0.570, -0.143, 0.809), "RightLowerArm": (0.584, -0.262, 0.769), "RightHand": (0.267, 0.066, 0.961)},
        wings(12, 6, lean=-4),
    ),
    "stone_drop": merge(
        {"__root__": ((0, -0.35, -0.55), (0, 0, 0)), "UpperTorso": D(16), "Head": D(-14)},
        legs((0.1, -0.95, -0.15), (0.0, 0.75, -0.65), (0.0, -0.97, -0.12)),
        arms((0.4, -0.7, -0.6), (0.1, -0.6, -0.8), (0.0, -0.6, -0.8)),
        wings(26, 14),
    ),
    "wings_tight": wings(-14, -22),
    "wings_half": wings(26, 14),
}


def rotate_about(pb, q, pivot):
    m = Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot)
    pb.matrix = m @ pb.matrix


def _wing(arm, side, spec):
    pose = arm.pose.bones
    o, fold, lean = spec
    sg = 1 if side == "L" else -1
    wb, fb = pose["X_Wing_" + side], pose["X_WingFold_" + side]
    cur = wb.matrix @ wb.bone.matrix_local.inverted()  # the parent pose motion is already applied
    root, elbow = cur @ WING_HINGE[side], cur @ WING_ELBOW[side]
    qw = Euler((math.radians(lean), math.radians(sg * o), 0)).to_quaternion()
    mw = Matrix.Translation(root) @ qw.to_matrix().to_4x4() @ Matrix.Translation(-root)
    wb.matrix = mw @ wb.matrix
    fb.matrix = mw @ fb.matrix
    bpy.context.view_layer.update()
    if fold:
        qf = Euler((0, math.radians(sg * fold), 0)).to_quaternion()
        rotate_about(fb, qf, mw @ elbow)
    bpy.context.view_layer.update()


def apply(name, armature=None):
    arm = armature or next(o for o in bpy.data.objects if o.type == "ARMATURE")
    spec = POSES[name]
    pose = arm.pose.bones
    for pb in pose:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    root = spec.get("__root__")
    if root:
        off, rot = Vector(root[0]), root[1]
        rb = pose["HumanoidRootPart"]
        pivot = rb.head.copy()
        q = Euler([math.radians(a) for a in rot]).to_quaternion()
        rb.matrix = Matrix.Translation(off) @ Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot) @ rb.matrix
        bpy.context.view_layer.update()
    for bone in ORDER:
        if bone not in spec or bone not in pose:
            continue
        target = spec[bone]
        pb = pose[bone]
        if isinstance(target, tuple) and target and target[0] == "d":
            q = Euler([math.radians(a) for a in target[1]]).to_quaternion()
            m = pb.matrix @ pb.bone.matrix_local.inverted()
            if bone in MESH_SEG:
                pivot = m @ MESH_SEG[bone][0]
            else:
                pivot = m @ PIVOT.get(bone, pb.bone.head_local)
            rotate_about(pb, q, pivot)
        else:
            a, b = MESH_SEG[bone]
            m = pb.matrix @ pb.bone.matrix_local.inverted()
            cur = (m.to_3x3() @ (b - a)).normalized()
            q = cur.rotation_difference(Vector(target).normalized())
            rotate_about(pb, q, m @ a)
        sh = spec.get("__shift__", {}).get(bone)
        if sh:
            bpy.context.view_layer.update()  # a pose translation (Roblox poses are full CFrames): the carry reach telescopes the arm chain
            pb.matrix = Matrix.Translation(Vector(sh)) @ pb.matrix
        bpy.context.view_layer.update()
    for side in ("L", "R"):
        key = "__wing_%s__" % side
        if key in spec and "X_Wing_" + side in pose:
            _wing(arm, side, spec[key])

POSES["carry_fit1"] = merge({'UpperTorso': ('d', (28.0, 0.0, 0.0)), 'Head': ('d', (4.0, 0.0, 0.0)), '__shift__': {'LeftUpperArm': (0, 0.5436586087068468, 1.2260990411862855), 'LeftLowerArm': (-0.0, -0.0, 0.0), 'LeftHand': (-0.0, -0.0, 0.0), 'RightUpperArm': (0, 0.2665492437528406, 1.3183540335324602), 'RightLowerArm': (0.0, -0.0, 0.0), 'RightHand': (0.0, -0.0, 0.0)}, 'LeftUpperArm': (-0.06794385612010956, 0.18392102420330048, 0.9805899858474731), 'LeftLowerArm': (-0.4180604815483093, -0.5152291059494019, 0.7481740117073059), 'LeftHand': (-0.38416874408721924, -0.08487451821565628, 0.9193534255027771), 'RightUpperArm': (-0.01573321409523487, 0.3656313717365265, 0.9306267499923706), 'RightLowerArm': (0.46550339460372925, -0.4848021864891052, 0.7404548525810242), 'RightHand': (0.7724429965019226, -0.07127497345209122, 0.6310718655586243)}, wings(-10, -12))

POSES["carry_fit2"] = merge({'UpperTorso': ('d', (28.0, 0.0, 0.0)), 'Head': ('d', (4.0, 0.0, 0.0)), '__shift__': {'LeftUpperArm': (0, 0.07551442459829341, 1.3859475426757835), 'LeftLowerArm': (-0.0, -0.0, 0.0), 'LeftHand': (-0.0, -0.0, 0.0), 'RightUpperArm': (0, 0.6298825803842731, 0.9986202242409223), 'RightLowerArm': (0.0, -0.0, 0.0), 'RightHand': (-0.0, -0.0, 0.0)}, 'LeftUpperArm': (0.03263150900602341, 0.4819369316101074, 0.8755980730056763), 'LeftLowerArm': (-0.43551141023635864, -0.504997968673706, 0.7451891303062439), 'LeftHand': (-0.37784630060195923, -0.8787602186203003, 0.2915692627429962), 'RightUpperArm': (0.011419310234487057, -0.16035087406635284, 0.9869940280914307), 'RightLowerArm': (0.42608538269996643, -0.4329431354999542, 0.7943623065948486), 'RightHand': (-0.15508098900318146, -0.3394089937210083, 0.9277669191360474)}, wings(-10, -12))
