"""Animation key poses for the Scarecrow clips (run inside Blender, never saves).

Builds on scarecrow_poses.py (mesh-joint pivots, absolute segment directions, "d" deltas, 2-bone IK). Extra spec keys:
  "__ground__": lift   after posing, the root is dropped/raised so the lowest leg vertex sits `lift` studs above the floor
                        (clamped to GROUND_CLAMP); the clips are in place, the server moves the root
  "__crow__": ((dx, dy, dz), (rx, ry, rz))   world offset (studs) and rotation (deg) of the X_Crow bone about its perch
Conventions as in scarecrow_poses.py (Blender: +X character left, -Y forward, Z up).
"""

import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import scarecrow_poses as sp  # noqa: E402

D, mir, merge, arms, legs, V = sp.D, sp.mir, sp.merge, sp.arms, sp.legs, sp.V
POSES = sp.POSES
UPPER = {"UpperTorso", "Head", "X_Crow", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"}
GROUND_CLAMP = (-0.55, 0.12)
NOGROUND = None


def mirror_pose(spec):
    swap = lambda n: n.replace("Left", "@").replace("Right", "Left").replace("@", "Right")
    out = {}
    for bone, value in spec.items():
        if bone == "__root__":
            out[bone] = ((-value[0][0], value[0][1], value[0][2]), (value[1][0], -value[1][1], -value[1][2]))
        elif bone in ("__ik_L__", "__ik_R__"):
            t, p, s = value
            out["__ik_R__" if bone.endswith("L__") else "__ik_L__"] = (V((-t.x, t.y, t.z)), V((-p.x, p.y, p.z)), s)
        elif bone.startswith("__"):
            out[bone] = value
        else:
            out[swap(bone)] = mir(value)
    return out


# ---------------------------------------------------------------- idle: lanky sway, crooked head, loose limbs
def idle(ut, head, la, lla, ra, rla, crow, root=(0, 0, 0), lleg=0.0, hip=0.0):
    return {
        "__root__": (root, (0, 0, 0)),
        "LowerTorso": D(0, 0, hip),
        "UpperTorso": D(*ut),
        "Head": D(*head),
        "LeftUpperArm": D(*la),
        "LeftLowerArm": D(*lla),
        "RightUpperArm": D(*ra),
        "RightLowerArm": D(*rla),
        "LeftUpperLeg": D(lleg, 0, 0),
        "LeftLowerLeg": D(-lleg * 1.6, 0, 0),
        "__crow__": crow,
        "__ground__": 0.0,
    }


POSES.update({
    # weight on the right leg, the whole pole leaning to character right, head cocked hard the other way
    "idle_a": idle((4, 3, 2), (6, -13, 8), (-4, 0, 0), (-8, 0, 0), (3, 0, 0), (6, 0, 0), ((0, 0, 0), (0, 0, 0)), hip=1, lleg=3),
    # sways left: shoulders rise on the other side, head droops forward, the crow shuffles toward the neck
    "idle_b": idle((2, -4, -3), (12, 9, -10), (6, 0, 0), (12, 0, 0), (-5, 0, 0), (-4, 0, 0), ((-0.12, 0, 0.04), (0, -8, 10)), hip=-1, lleg=1, root=(0.05, 0, 0)),
    # the crow pecks at the crossbar
    "idle_peck": idle((3, -2, -2), (12, 7, -9), (4, 0, 0), (10, 0, 0), (-3, 0, 0), (0, 0, 0), ((-0.05, -0.1, -0.12), (38, 0, 8)), hip=-1, lleg=1, root=(0.05, 0, 0)),
    "idle_peck_up": idle((3, -2, -2), (12, 7, -9), (4, 0, 0), (10, 0, 0), (-3, 0, 0), (0, 0, 0), ((-0.05, 0.05, 0.1), (-12, 0, 6)), hip=-1, lleg=1, root=(0.05, 0, 0)),
    # settles back right with a long lazy head roll through the middle
    "idle_c": idle((5, 0, 3), (4, -4, 14), (-2, 0, 0), (-4, 0, 0), (5, 0, 0), (10, 0, 0), ((0.04, 0, 0.0), (0, 6, -8)), hip=2, lleg=2, root=(-0.04, 0, 0)),
})


# ---------------------------------------------------------------- run: long awkward strides, loose flailing arms
def run_pose(torso_lean, legs_spec, arm_spec, twist, head, crow, root_dx=0.0, lift=0.0):
    out = {
        "__root__": ((root_dx, 0, 0), (0, 0, 0)),
        "LowerTorso": D(0, 0, twist),
        "UpperTorso": D(torso_lean, 0, -twist * 1.5),
        "Head": D(*head),
        "__crow__": crow,
        "__ground__": lift,
    }
    out.update(legs_spec)
    out.update(arm_spec)
    return out


POSES["run_contact_l"] = run_pose(
    11,
    legs((0.05, -0.74, -0.67), (0.03, -0.66, -0.75), ur=(-0.05, 0.56, -0.83), lr=(-0.04, 0.82, -0.57), fl=(0.0, -0.95, 0.3), fr=(0.0, -0.45, -0.89)),
    merge(
        {"LeftUpperArm": (0.34, 0.36, -0.59), "LeftLowerArm": (0.39, 0.43, -0.36), "LeftHand": (0.28, 0.32, -0.74)},
        {"RightUpperArm": (-0.39, -0.32, -0.55), "RightLowerArm": (-0.33, -0.55, -0.2), "RightHand": (-0.25, -0.49, -0.55)},
    ),
    5, (-9, -7, -4), ((0.0, 0.0, 0.08), (-12, 0, 6)),
)
POSES["run_down_l"] = run_pose(
    13,
    legs((0.04, -0.4, -0.92), (0.02, 0.3, -0.95), ur=(-0.04, 0.05, -0.99), lr=(-0.02, 0.92, -0.4), fl=(0.0, -0.97, -0.2), fr=(0.0, 0.3, -0.95)),
    merge(
        {"LeftUpperArm": (0.33, 0.24, -0.72), "LeftLowerArm": (0.34, 0.32, -0.64), "LeftHand": (0.22, 0.21, -0.86)},
        {"RightUpperArm": (-0.34, -0.21, -0.72), "RightLowerArm": (-0.30, -0.43, -0.55), "RightHand": (-0.22, -0.39, -0.73)},
    ),
    1, (-11, -9, -1), ((0.0, 0.0, -0.06), (14, 0, -4)),
)
POSES["run_push_l"] = run_pose(
    12,
    legs((0.05, 0.62, -0.78), (0.0, 0.92, -0.4), ur=(-0.05, -0.82, -0.57), lr=(0.0, -0.18, -0.98), fl=(0.0, -0.55, -0.83), fr=(0.0, -0.95, -0.28)),
    merge(
        {"LeftUpperArm": (0.34, -0.34, -0.62), "LeftLowerArm": (0.30, -0.57, -0.18), "LeftHand": (0.22, -0.50, -0.56)},
        {"RightUpperArm": (-0.37, 0.35, -0.54), "RightLowerArm": (-0.36, 0.46, -0.36), "RightHand": (-0.28, 0.35, -0.7)},
    ),
    -5, (-8, 7, 4), ((0.0, 0.0, 0.2), (-4, 0, -6)), lift=0.1,
)
for _k in ("contact", "down", "push"):
    POSES[f"run_{_k}_r"] = mirror_pose(POSES[f"run_{_k}_l"])


# ---------------------------------------------------------------- carry: both hands under the pumpkin, brim and crow clear of it
def carry_variant(lean, margin, nz, head, crow, ut_extra=(0, 0, 0)):
    base = sp.carry_pose(lean, margin, nz)
    base["UpperTorso"] = D(lean + ut_extra[0], ut_extra[1], ut_extra[2])
    base["Head"] = D(-lean * 0.5 + head[0], head[1], head[2])
    base["__crow__"] = crow
    return base


POSES["carry_a"] = carry_variant(12.0, -0.06, -0.5, (0, 3, 6), ((0.12, 0.0, -0.05), (0, 0, -10)))
POSES["carry_b"] = carry_variant(11.0, -0.05, -0.47, (1, -2, 10), ((0.2, 0.0, -0.08), (0, -4, -14)), ut_extra=(0, -2, 2))


def carryrun_from(run_name, lean, crow, head_extra=(0, 0, 0)):
    run = POSES[run_name]
    cp = sp.carry_pose(lean, -0.06, -0.5)
    spec = dict(run)
    for k in ("LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"):
        spec.pop(k, None)
    spec.update(cp)
    spec["UpperTorso"] = D(lean, 0, 0)
    spec["Head"] = D(-lean * 0.5 + head_extra[0], head_extra[1], head_extra[2])
    spec["__crow__"] = crow
    return spec


# ---------------------------------------------------------------- finding the floor
_LEG_IDS = {}


def lowest_leg_z(body):
    if body.name not in _LEG_IDS:
        _LEG_IDS[body.name] = [v.index for v in body.data.vertices if v.co.z < 0.95 and abs(v.co.x) < 1.0]
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = ev.to_mesh()
    z = min((ev.matrix_world @ me.vertices[i].co).z for i in _LEG_IDS[body.name])
    ev.to_mesh_clear()
    return z


def _body(arm):
    return next(o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm and o.name.endswith("_Body"))


ELBOW_FOLLOW = float(os.environ.get("SC_ELBOW_F", "0.3"))  # 0 = forearm keeps the rest elbow, 1 = the pose as authored


def _is_dir(v):
    return isinstance(v, tuple) and len(v) == 3 and not isinstance(v[0], str)


def relax_elbows(spec, follow=None):
    """Pulls the authored forearm direction toward the REST elbow relation (forearm = rest forearm carried by the same
    rotation as the upper arm). The elbow ring edges stretch with the relative rotation between the two bones (ratio
    up to 1.97 at the 0.21-stud edges), so the pose keeps only a fraction of the authored bend: no weight edits."""
    f = ELBOW_FOLLOW if follow is None else follow
    out = dict(spec)
    for side in ("Left", "Right"):
        ua, la = spec.get(side + "UpperArm"), spec.get(side + "LowerArm")
        if not (_is_dir(ua) and _is_dir(la)):
            continue
        u, l = Vector(ua).normalized(), Vector(la).normalized()
        q = sp.REST[side + "UpperArm"].rotation_difference(u)
        base = (q @ sp.REST[side + "LowerArm"]).normalized()
        nl = base.lerp(l, f).normalized()
        out[side + "LowerArm"] = (nl.x, nl.y, nl.z)
        ha = spec.get(side + "Hand")
        if _is_dir(ha):
            h = Vector(ha).normalized()
            q2 = sp.REST[side + "LowerArm"].rotation_difference(nl)
            hb = (q2 @ sp.REST[side + "Hand"]).normalized()
            nh = hb.lerp(h, f).normalized()
            out[side + "Hand"] = (nh.x, nh.y, nh.z)
    return out


def apply_clip_pose(name, arm=None, clamp=GROUND_CLAMP):
    clamp = POSES[name].get("__clamp__", clamp)
    arm = arm or next(o for o in bpy.data.objects if o.type == "ARMATURE")
    spec = relax_elbows(POSES[name])
    POSES["__tmp__"] = spec
    sp.apply("__tmp__", arm)
    ground = spec.get("__ground__")
    if ground is not None:
        z = lowest_leg_z(_body(arm))
        root = spec.get("__root__", ((0, 0, 0), (0, 0, 0)))
        dz = root[0][2] + max(clamp[0], min(clamp[1], ground - z))
        sp.apply("__tmp__", arm, overrides={"__root__": ((root[0][0], root[0][1], dz), root[1])})
    crow = spec.get("__crow__")
    if crow and "X_Crow" in arm.pose.bones:
        off, rot = Vector(crow[0]), crow[1]
        pb = arm.pose.bones["X_Crow"]
        m = pb.matrix @ pb.bone.matrix_local.inverted()
        pivot = m @ sp.PIVOT["X_Crow"]
        q = Euler([math.radians(a) for a in rot]).to_quaternion()
        pb.matrix = Matrix.Translation(off) @ (Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot)) @ pb.matrix
        bpy.context.view_layer.update()
