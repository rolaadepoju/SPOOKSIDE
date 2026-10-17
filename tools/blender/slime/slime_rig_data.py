"""Slime rig data shared by rig_slime.py (weights), slime_poses.py (poses) and the review scripts (pure data).

Mesh coordinates: 1 BU = 1 stud, Z up, the Slime faces -Y, character LEFT is +X (so the raised nub arm is the LEFT arm).

The Slime is one continuous leaning teardrop on the 5.5-stud R15 contract skeleton (bone heads are frozen), so, like the
Vampire, the weights follow the MESH joints below and slime_poses.py rotates every bone about its mesh joint.
"""

from mathutils import Vector

V = Vector

# ---- mesh joints (rest pose) and the rest segment direction of each bone -----------------------------------------
# Arm chains run through the nub (shoulder inside the mass, elbow mid-nub, wrist at the mitt, tip = mitt end).
_LEFT = [V((1.5, -0.7, 3.0)), V((1.95, -0.85, 3.55)), V((2.2, -0.95, 3.9)), V((2.4, -1.0, 4.15))]

# The RIGHT arm. The hanging right nub is fused to the flank and rests on the puddle, so it cannot be raised without
# tearing fins out of the wall. It stays as a goo lump; the real right arm is a RESERVE ARM: a mirrored copy of the left
# nub (rigready_slime.py duplicates it) tucked inside the torso, hidden at rest. Posing pulls it out through the flank
# (a pulled-goo extension that is compressed inside the body at rest, so the rest silhouette does not change).
RESERVE_ROOT = V((0.55, 0.35, 3.3))
RESERVE_AXIS = V((-0.95, -0.12, 0.22)).normalized()


def _mirror(p):
    return V((-p.x, p.y, p.z))


def reserve_place(p):
    """Map a point of the LEFT nub to its place in the hidden right reserve arm (mirror, then aim along RESERVE_AXIS)."""
    j1 = _mirror(_LEFT[0])
    ax = (_mirror(_LEFT[3]) - j1).normalized()
    q = ax.rotation_difference(RESERVE_AXIS)
    return RESERVE_ROOT + q @ (_mirror(p) - j1)


ARM_PTS = {"Left": _LEFT, "Right": [reserve_place(p) for p in _LEFT]}
# nub radius along the chain (shoulder, elbow, wrist, tip) plus the mitt (the Hand bone owns the mitt ball)
ARM_R = {"Left": [0.85, 0.65, 0.7, 0.8], "Right": [0.85, 0.65, 0.7, 0.8]}
HAND_CENTRE = {"Left": V((2.4, -1.0, 4.15)), "Right": reserve_place(V((2.4, -1.0, 4.15)))}
# soft "goo shoulder": how far outside the nub surface the arm influence fades out over the body
SHOULDER_FALL = {"Left": 1.0, "Right": 0.28}

JOINT = {
    "HumanoidRootPart": V((0.1, 0.1, 0.45)),
    "LowerTorso": V((0.2, 0.1, 0.9)),
    "UpperTorso": V((0.0, 0.0, 2.3)),
    "Head": V((-0.75, 0.0, 3.6)),
    "LeftUpperLeg": V((0.95, 0.3, 1.0)),
    "LeftLowerLeg": V((1.05, 0.3, 0.6)),
    "LeftFoot": V((1.1, 0.0, 0.3)),
    "RightUpperLeg": V((-0.95, 0.3, 1.0)),
    "RightLowerLeg": V((-1.05, 0.3, 0.6)),
    "RightFoot": V((-1.1, 0.0, 0.3)),
}
for _s in ("Left", "Right"):
    p = ARM_PTS[_s]
    JOINT[_s + "UpperArm"], JOINT[_s + "LowerArm"], JOINT[_s + "Hand"] = p[0], p[1], p[2]

# rest segment direction per arm bone (used by aim / extension in the poses)
SEG = {}
for _s in ("Left", "Right"):
    p = ARM_PTS[_s]
    SEG[_s + "UpperArm"] = (p[1] - p[0]).normalized()
    SEG[_s + "LowerArm"] = (p[2] - p[1]).normalized()
    SEG[_s + "Hand"] = (p[3] - p[2]).normalized()
# segment lengths (studs): upper, lower, hand(to the mitt centre)
SEG_LEN = {}
for _s in ("Left", "Right"):
    p = ARM_PTS[_s]
    SEG_LEN[_s + "UpperArm"] = (p[1] - p[0]).length
    SEG_LEN[_s + "LowerArm"] = (p[2] - p[1]).length
    SEG_LEN[_s + "Hand"] = (HAND_CENTRE[_s] - p[2]).length

# ---- cosmetic X_ bones: (name, parent, head, tail) ---------------------------------------------------------------
CURL_PTS = [V((-1.4, 0.15, 5.1)), V((-1.45, 0.35, 5.6)), V((-1.7, 0.55, 6.1)), V((-2.2, 0.7, 6.4)), V((-2.75, 0.7, 6.2)), V((-2.95, 0.65, 5.75)), V((-2.85, 0.6, 5.4))]
# the four teardrop drips: (top, bottom, r_top, r_bulb)
DRIPS = {
    "X_Drip_Lip": ((V((-2.2, -0.1, 3.6)), V((-2.6, -0.1, 1.9)), 0.85, 0.5), "UpperTorso"),
    "X_Drip_Hand": ((V((2.4, -1.0, 3.9)), V((2.55, -1.0, 2.8)), 0.6, 0.4), "UpperTorso"),
    "X_Drip_Hip": ((V((2.5, 0.3, 2.7)), V((2.9, 0.3, 1.2)), 0.9, 0.5), "LowerTorso"),
}


def x_bone_specs():
    out = [("X_Curl", "Head", CURL_PTS[1], CURL_PTS[-1])]
    for name, ((top, bot, _rt, _rb), parent) in DRIPS.items():
        out.append((name, parent, top, bot))
    # squash/stretch helpers: the belly and the back bulge when the mass is squashed (translation only, no bone scale)
    out.append(("X_Goo_Belly", "UpperTorso", V((0.1, -0.6, 1.9)), V((0.1, -1.7, 1.9))))
    out.append(("X_Goo_Back", "UpperTorso", V((0.1, 0.6, 1.9)), V((0.15, 1.7, 1.9))))
    return out
