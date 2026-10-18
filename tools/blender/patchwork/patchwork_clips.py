"""Patchwork animation poses and clip table (run inside Blender, never saves).

Extends tools/blender/patchwork/patchwork_poses.py (same engine, same conventions: Blender +X is the character's left,
-Y forward, Z up; the LEFT arm (+X) is the soft stuffed one, the RIGHT arm (-X) the heavy wooden one; "d" deltas rotate
about the world axes at the mesh joint, +rx on a hanging limb swings it BACK, -rx forward).

Personality ("the stitched heavy", mismatched parts): the wooden arm moves as one stiff block, LATE (its keys are shifted
by the clip's lag) and with more weight; the stuffed arm is floppy (its forearm and hand trail the shoulder by one and two
frames, overlapping action). Nothing is mirrored: the left and right steps differ in length, dip and timing (a lopsided,
heavy but quick gait). The crooked seam waist (LowerTorso / UpperTorso counter-twist) breathes unevenly at rest.

SS_Patchwork_StaticSlam_Preview is a DEV / ANIMATION PREVIEW clip: the Static Slam gameplay is PROPOSED (kit matrix 3.3),
NOT implemented. The kit matrix timing is an animation reference only; markers are presentation cues only.
"""

import patchwork_poses as pp
from patchwork_poses import D, FLAT, arms, legs, merge

POSES = pp.POSES
apply = pp.apply
UPPER = {"UpperTorso", "Head", "X_Curl", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"}
WOOD = ("RightUpperArm", "RightLowerArm", "RightHand")
SOFT = ("LeftUpperArm", "LeftLowerArm", "LeftHand")


def pose(name, *parts):
    POSES[name] = merge(*parts)


def R(dz=0.0, rx=0.0, ry=0.0, rz=0.0, dx=0.0, dy=0.0):
    return {"__root__": ((dx, dy, dz), (rx, ry, rz))}


def T(lo=(0, 0, 0), up=(0, 0, 0), head=(0, 0, 0), curl=0.0):
    return {"LowerTorso": D(*lo), "UpperTorso": D(*up), "Head": D(*head), "X_Curl": D(0, curl, 0)}


def soft(ua, la, ha):
    return {"LeftUpperArm": ua, "LeftLowerArm": la, "LeftHand": ha}


def wood(ua, la, ha):
    return {"RightUpperArm": ua, "RightLowerArm": la, "RightHand": ha}


# ---------------------------------------------------------------------------------------------------------------- idle
pose("idle_a",
     R(0.0), T(lo=(0, 0, -2), up=(2, -2, 3), head=(4, -4, 5), curl=5),
     {"RightUpperArm": D(2, 0, 3), "LeftUpperArm": D(-2, 0, -2), "LeftLowerArm": D(-4), "LeftHand": D(-4)})
pose("idle_b",
     R(0.07, 0, 0, -1), T(lo=(0, 0, 2), up=(-2, 2, -3), head=(-1, 5, -9), curl=-9),
     {"RightUpperArm": D(-1, 0, 1), "RightLowerArm": D(-2), "LeftUpperArm": D(3, 0, 3), "LeftLowerArm": D(6), "LeftHand": D(8)})
pose("idle_c",
     R(-0.05, 0, 0, 1), T(lo=(0, 0, -1), up=(4, -1, 1), head=(7, 3, -2), curl=3),
     {"RightUpperArm": D(5, 0, 4), "RightLowerArm": D(3), "LeftUpperArm": D(-4, 0, -3), "LeftLowerArm": D(-7), "LeftHand": D(-10)})

# ------------------------------------------------------------------------------------------------------------------ run
# 16 frames: left step 9 frames, right step 7 (limp-like lopsidedness). The wood side lands hard (deeper dip).
pose("run_contact_l",
     R(-0.18, 6), T(lo=(0, 0, 5), up=(15, 0, -9), head=(-11, 0, 6), curl=8),
     legs((0.06, -0.48, -0.87), (0.0, -0.23, -0.97), FLAT, ur=(-0.05, 0.41, -0.91), lr=(0, 0.66, -0.75), fr=(0, -0.55, -0.83)),
     wood((-0.3, -0.62, -0.72), (-0.3, -0.62, -0.72), (-0.3, -0.6, -0.74)),
     soft((0.4, 0.45, -0.8), (0.34, 0.3, -0.9), (0.3, 0.3, -0.9)))
pose("run_down_l",
     R(-0.42, 9), T(lo=(0, 0, 2), up=(18, 0, -4), head=(-14, 0, 3), curl=2),
     legs((0.05, -0.2, -0.98), (0.0, 0.1, -0.99), FLAT, ur=(-0.05, 0.2, -0.97), lr=(0, 0.5, -0.86), fr=(0, -0.7, -0.7)),
     wood((-0.3, -0.35, -0.88), (-0.3, -0.4, -0.86), (-0.3, -0.4, -0.86)),
     soft((0.42, 0.1, -0.9), (0.4, -0.1, -0.92), (0.4, -0.15, -0.9)))
pose("run_push_l",
     R(0.05, 5), T(lo=(0, 0, -5), up=(14, 0, 8), head=(-9, 0, -6), curl=-6),
     legs((0.05, 0.43, -0.90), (0.0, 0.53, -0.85), (0, -0.5, -0.86), ur=(-0.06, -0.45, -0.89), lr=(0, 0.25, -0.97), fr=FLAT),
     wood((-0.3, -0.62, -0.72), (-0.3, -0.66, -0.66), (-0.3, -0.62, -0.7)),
     soft((0.42, -0.3, -0.85), (0.38, -0.7, -0.6), (0.34, -0.75, -0.55)))
pose("run_contact_r",
     R(-0.27, 8), T(lo=(0, 0, -6), up=(17, 0, 10), head=(-12, 0, -6), curl=-8),
     legs((0.05, 0.39, -0.92), (0.0, 0.48, -0.88), (0, -0.55, -0.83), ur=(-0.06, -0.47, -0.88), lr=(0, -0.3, -0.95), fr=FLAT),
     wood((-0.28, -0.7, -0.62), (-0.3, -0.72, -0.6), (-0.3, -0.7, -0.62)),
     soft((0.4, 0.5, -0.78), (0.36, 0.55, -0.74), (0.3, 0.5, -0.78)))
pose("run_down_r",
     R(-0.58, 10), T(lo=(0, 0, -2), up=(20, 0, 5), head=(-15, 0, -3), curl=-3),
     legs((0.05, 0.25, -0.96), (0.0, 0.43, -0.90), (0, -0.7, -0.7), ur=(-0.05, -0.2, -0.98), lr=(0, 0.1, -0.99), fr=FLAT),
     wood((-0.3, -0.5, -0.82), (-0.3, -0.5, -0.82), (-0.3, -0.48, -0.84)),
     soft((0.42, 0.55, -0.7), (0.4, 0.6, -0.68), (0.36, 0.6, -0.7)))
pose("run_push_r",
     R(-0.02, 5), T(lo=(0, 0, 5), up=(14, 0, -8), head=(-9, 0, 6), curl=6),
     legs((0.05, -0.43, -0.90), (0.0, -0.1, -0.99), FLAT, ur=(-0.06, 0.43, -0.90), lr=(0, 0.68, -0.73), fr=(0, -0.5, -0.86)),
     wood((-0.3, -0.12, -0.95), (-0.3, -0.05, -0.95), (-0.3, -0.05, -0.95)),
     soft((0.4, -0.5, -0.76), (0.34, -0.8, -0.5), (0.3, -0.85, -0.45)))

# ----------------------------------------------------------------------------------------------------------------- carry
# The mismatch is the point: the wooden fist is UNDER the pumpkin bearing the weight (shoulder hiked, elbow low and
# out), the stuffed mitten steadies it up the left flank, and the torso leans toward the wood side under the load.
CARRY_SHIFT = {"LeftUpperArm": (0.0, -0.4, 2.0), "RightUpperArm": (0.0, -0.5, 2.55)}
pose("carry_a",
     {"UpperTorso": D(-4, -8, 2), "Head": D(-6, 5, 4), "X_Curl": D(0, 5, 0), "__shift__": CARRY_SHIFT},
     wood((-0.5, -0.3, 0.82), (0.82, -0.4, 0.4), (0.95, -0.25, 0.2)),
     soft((0.4, -0.45, 0.8), (-0.6, -0.2, 0.78), (-0.5, -0.3, 0.8)))
pose("carry_b",  # the load shifts: the wooden shoulder sags a hair, the mitten pats and re-settles
     {"UpperTorso": D(-3, -9, -2), "Head": D(-5, 3, 2), "X_Curl": D(0, -6, 0),
      "__shift__": {"LeftUpperArm": (0.0, -0.4, 2.05), "RightUpperArm": (0.0, -0.5, 2.45)}},
     wood((-0.52, -0.3, 0.8), (0.8, -0.42, 0.42), (0.94, -0.25, 0.24)),
     soft((0.42, -0.42, 0.8), (-0.55, -0.25, 0.8), (-0.45, -0.35, 0.82)))

# ---------------------------------------------------------------------------------- Static Slam (DEV / ANIMATION PREVIEW)
# Arc: crouch (compress) -> heavy arm hauled UP and BEHIND, torso wound back and up onto the toes, stuffed arm forward as
# counterweight -> top hold -> the drop -> fist driven DOWN into the ground in front, knees deep, torso folded over it,
# head ducked (held 3 frames) -> rebound -> fist drags up, body settles with overshoot.
TOES = (0, -0.62, -0.78)
pose("slam_crouch",
     R(-0.5, 5), T(lo=(0, 0, 4), up=(14, 0, -12), head=(8, 0, 8)),
     legs((0.12, -0.55, -0.82), (0.0, 0.32, -0.95), FLAT, ur=(-0.15, -0.5, -0.85), lr=(0.0, 0.32, -0.95), fr=FLAT),
     wood((-0.3, 0.1, -0.95), (-0.28, 0.2, -0.93), (-0.25, 0.2, -0.93)),
     soft((0.5, -0.4, -0.75), (0.45, -0.55, -0.7), (0.4, -0.55, -0.7)))
pose("slam_rise",
     R(-0.05, 3), T(lo=(0, 0, 6), up=(-8, 0, -30), head=(2, 0, 24)),
     legs((0.1, -0.4, -0.9), (0.0, 0.2, -0.98), TOES, ur=(-0.12, -0.35, -0.92), lr=(0.0, 0.2, -0.98), fr=TOES),
     wood((-0.22, 0.45, 0.85), (-0.18, 0.5, 0.84), (-0.15, 0.5, 0.85)),
     soft((0.35, -0.8, 0.2), (0.25, -0.9, 0.2), (0.2, -0.9, 0.25)))
pose("slam_apex",  # peak, on the toes: wooden arm straight up behind the head, back arched, chest out, soft arm reaching forward
     R(0.22, 8), T(lo=(0, 0, 10), up=(-22, 0, -42), head=(-4, 0, 38), curl=14),
     legs((0.06, -0.12, -0.99), (0.0, 0.08, -0.99), TOES, ur=(-0.08, -0.1, -0.99), lr=(0.0, 0.08, -0.99), fr=TOES),
     wood((-0.12, 0.3, 0.95), (-0.08, 0.34, 0.94), (-0.06, 0.34, 0.94)),
     soft((0.3, -0.85, 0.25), (0.2, -0.95, 0.15), (0.15, -0.95, 0.2)))
pose("slam_pull",  # the anticipation hold: one more notch back and up
     R(0.3, 10), T(lo=(0, 0, 12), up=(-26, 0, -46), head=(-6, 0, 42), curl=18),
     legs((0.06, -0.1, -0.99), (0.0, 0.06, -0.99), TOES, ur=(-0.08, -0.08, -0.99), lr=(0.0, 0.06, -0.99), fr=TOES),
     wood((-0.1, 0.42, 0.9), (-0.06, 0.46, 0.89), (-0.05, 0.46, 0.89)),
     soft((0.3, -0.85, 0.3), (0.2, -0.95, 0.2), (0.15, -0.95, 0.25)))
pose("slam_fall",  # the arm whips through overhead, body dropping
     R(-0.3, 4), T(lo=(0, 0, 2), up=(10, 0, -6), head=(0, 0, 10)),
     legs((0.1, -0.5, -0.85), (0.0, 0.3, -0.95), FLAT, ur=(-0.12, -0.45, -0.88), lr=(0.0, 0.3, -0.95), fr=FLAT),
     wood((-0.2, -0.3, 0.93), (-0.18, -0.4, 0.9), (-0.15, -0.4, 0.9)),
     soft((0.45, -0.1, -0.85), (0.4, -0.2, -0.85), (0.35, -0.2, -0.88)))
pose("slam_impact",  # fist driven into the ground ahead, knees deep, torso folded over it, head ducked, soft arm flung back
     R(-1.0, 14), T(lo=(0, 0, -5), up=(36, 0, 14), head=(20, 0, -8), curl=-10),
     legs((0.22, -0.65, -0.72), (0.0, 0.4, -0.92), FLAT, ur=(-0.26, -0.62, -0.74), lr=(0.0, 0.4, -0.92), fr=FLAT),
     wood((-0.2, -0.5, -0.84), (-0.14, -0.45, -0.88), (-0.1, -0.35, -0.93)),
     soft((0.38, 0.55, -0.74), (0.3, 0.62, -0.72), (0.25, 0.6, -0.76)))
pose("slam_rebound",  # recoil: body pops up a hair, the stuffed arm swings on, the fist stays planted
     R(-0.85, 11), T(lo=(0, 0, -4), up=(30, 0, 10), head=(14, 0, -6), curl=-6),
     legs((0.2, -0.6, -0.78), (0.0, 0.38, -0.93), FLAT, ur=(-0.24, -0.58, -0.78), lr=(0.0, 0.38, -0.93), fr=FLAT),
     wood((-0.2, -0.5, -0.84), (-0.14, -0.45, -0.88), (-0.1, -0.35, -0.93)),
     soft((0.45, 0.2, -0.86), (0.4, 0.05, -0.9), (0.35, -0.1, -0.92)))
pose("slam_recover1",  # heavy, bent over the fist, breathing hard
     R(-0.75, 12), T(lo=(0, 0, -3), up=(30, 0, 8), head=(10, 0, -5), curl=-4),
     legs((0.18, -0.55, -0.82), (0.0, 0.36, -0.93), FLAT, ur=(-0.22, -0.52, -0.82), lr=(0.0, 0.36, -0.93), fr=FLAT),
     wood((-0.24, -0.45, -0.86), (-0.18, -0.4, -0.9), (-0.14, -0.3, -0.94)),
     soft((0.5, -0.05, -0.86), (0.45, -0.1, -0.88), (0.4, -0.15, -0.9)))
pose("slam_recover2",  # the fist DRAGS up out of the ground, shoulder first, body rising in two lumps
     R(-0.4, 8), T(lo=(0, 0, 3), up=(16, 0, 4), head=(4, 0, -2), curl=2),
     legs((0.1, -0.4, -0.9), (0.0, 0.25, -0.97), FLAT, ur=(-0.12, -0.35, -0.93), lr=(0.0, 0.25, -0.97), fr=FLAT),
     wood((-0.3, -0.45, -0.8), (-0.26, -0.55, -0.8), (-0.2, -0.45, -0.88)),
     soft((0.5, -0.1, -0.85), (0.42, -0.15, -0.9), (0.4, -0.15, -0.9)))
pose("slam_overshoot",  # standing too far up: the heavy arm swings through and the chest heaves before it settles
     R(0.08, 2), T(lo=(0, 0, -2), up=(-6, 0, 3), head=(-4, 0, -3), curl=3),
     wood((-0.28, -0.1, -0.95), (-0.24, -0.05, -0.97), (-0.2, -0.05, -0.97)),
     soft((0.55, 0.15, -0.8), (0.5, 0.2, -0.85), (0.45, 0.2, -0.87)))

# ----------------------------------------------------------------------------------------------------------- menu poses
# Seen from a 3/4-front, slightly low Monster Select camera: the face (one big sleepy eye, one small, the lopsided grin)
# has to read in every key pose, so the head never ducks below the chest line and turns toward the lens.
pose("select_a",  # SHY beat: shoulders hunched, head ducked and turned away, stuffed mitten up at the cheek, wood arm tucked behind
     R(-0.1), T(lo=(0, 0, -5), up=(8, 0, 12), head=(10, 0, -26), curl=12),
     wood((-0.2, 0.25, -0.9), (-0.2, 0.3, -0.92), (-0.18, 0.3, -0.92)),
     soft((0.35, -0.5, 0.2), (-0.2, -0.75, 0.7), (-0.5, -0.45, 0.78)))
pose("select_b",  # PROUD beat: chest out, chin up, the wooden fist planted on the hip, the stuffed arm hooked on the other
     R(0.08), T(lo=(0, 0, 4), up=(-7, 3, -8), head=(-8, 4, 14), curl=-10),
     wood((-0.9, 0.0, -0.45), (0.2, 0.3, -0.9), (0.4, -0.1, -0.9)),
     soft((0.8, 0.0, -0.55), (0.1, -0.35, -0.9), (-0.3, -0.5, -0.8)))
pose("select_c",  # BUTTON SHOW: the stuffed hand pulls the lapel open to show the freshly sewn-on button, head tilted down at it
     R(0.0), T(lo=(0, 0, 3), up=(-3, 0, 14), head=(4, 0, -6), curl=8),
     wood((-0.4, -0.2, -0.88), (-0.3, -0.1, -0.95), (-0.25, -0.1, -0.95)),
     soft((0.5, -0.6, 0.0), (-0.3, -0.85, 0.35), (-0.55, -0.7, 0.4)))
pose("ready_a",  # squares up toward the lens: fist cocked low, soft arm out, knees bent, grin on the camera
     R(-0.3, 5), T(lo=(0, 0, 4), up=(8, 0, -6), head=(-4, 0, 8)),
     legs((0.14, -0.55, -0.82), (0.0, 0.34, -0.94), FLAT, ur=(-0.16, -0.45, -0.88), lr=(0.0, 0.34, -0.94), fr=FLAT),
     wood((-0.3, 0.1, -0.95), (-0.3, -0.8, -0.2), (-0.3, -0.9, 0.0)),
     soft((0.75, -0.3, -0.55), (0.7, -0.4, -0.5), (0.6, -0.5, -0.4)))
pose("ready_b",  # the stamp: wooden fist into the soft palm, body rocks forward, chin lifts
     R(-0.5, 7), T(lo=(0, 0, -4), up=(12, 0, 6), head=(-8, 0, 0), curl=-6),
     legs((0.16, -0.6, -0.78), (0.0, 0.36, -0.93), FLAT, ur=(-0.18, -0.5, -0.85), lr=(0.0, 0.36, -0.93), fr=FLAT),
     wood((-0.2, -0.86, -0.25), (0.35, -0.9, 0.1), (0.5, -0.8, 0.2)),
     soft((0.55, -0.7, -0.4), (0.0, -0.95, -0.2), (-0.3, -0.9, 0.0)))
pose("top_a",  # proud: chest out, chin up, wooden arm flexed (fist up), stuffed arm on the hip
     R(0.05), T(lo=(0, 0, 3), up=(-6, 0, -6), head=(-8, 0, 10), curl=10),
     wood((-0.75, -0.2, 0.2), (-0.35, -0.3, 0.85), (-0.2, -0.3, 0.92)),
     soft((0.9, 0.05, -0.35), (0.3, -0.5, -0.85), (-0.1, -0.7, -0.7)))
pose("top_b",
     R(0.1), T(lo=(0, 0, -2), up=(-7, 0, 2), head=(-10, 0, -8), curl=-10),
     wood((-0.75, -0.25, 0.1), (-0.4, -0.3, 0.8), (-0.25, -0.3, 0.9)),
     soft((0.92, 0.0, -0.3), (0.35, -0.5, -0.82), (-0.05, -0.7, -0.72)))
pose("mastery_a",  # disbelief: the wooden arm lifts in a slow stiff shrug, head tilts at the lens
     R(0.0), T(lo=(0, 0, 3), up=(-2, 0, 4), head=(0, -4, -8)),
     wood((-0.8, -0.1, 0.25), (-0.7, -0.5, 0.3), (-0.6, -0.5, 0.4)),
     soft((0.5, -0.2, -0.88), (0.4, -0.3, -0.86), (0.35, -0.3, -0.88)))
pose("mastery_b",  # triumph: a stitched hop, wooden fist overhead, stuffed arm waving
     R(0.3, -4), T(lo=(0, 0, -4), up=(-8, 0, -10), head=(-10, 0, 12), curl=16),
     legs((0.03, -0.3, -0.95), (0.0, 0.2, -0.98), FLAT, ur=(-0.03, 0.3, -0.95), lr=(0.0, 0.5, -0.86), fr=FLAT),
     wood((-0.45, -0.1, 0.9), (-0.3, -0.1, 0.95), (-0.2, -0.1, 0.98)),
     soft((0.95, -0.1, 0.25), (0.8, -0.15, 0.55), (0.6, -0.1, 0.78)))


def run_keys():
    return [(0, "run_contact_l"), (3, "run_down_l"), (6, "run_push_l"), (9, "run_contact_r"), (11, "run_down_r"), (13, "run_push_r"), (16, "run_contact_l")]


def carryrun_poses():
    upper = {k: v for k, v in POSES["carry_a"].items() if k in UPPER or k == "__shift__"}
    for k in ("contact_l", "down_l", "push_l", "contact_r", "down_r", "push_r"):
        base = dict(POSES["run_" + k])
        spec = dict(base)
        spec.update(upper)
        (dx, dy, dz), rot = base["__root__"]
        spec["__root__"] = ((dx, dy, dz * 0.55), (rot[0] * 0.6, rot[1], rot[2]))
        up = POSES["carry_a"]["UpperTorso"][1]
        spec["UpperTorso"] = D(up[0] + 1, up[1], up[2] + (3 if "_l" in k else -3))
        POSES["carryrun_" + k] = spec


carryrun_poses()


def carryrun_keys():
    return [(f, n.replace("run_", "carryrun_")) for f, n in run_keys()]


CLIPS = {
    "SS_Patchwork_Idle": {"loop": True, "keys": [(0, "idle_a"), (28, "idle_b"), (56, "idle_c"), (80, "idle_a")], "markers": [], "lag": 4},
    "SS_Patchwork_Run": {"loop": True, "keys": run_keys(), "markers": [(0, "Footstep"), (9, "Footstep")], "lag": 2},
    "SS_Patchwork_Carry": {"loop": True, "upper": True, "keys": [(0, "carry_a"), (36, "carry_b"), (72, "carry_a")], "markers": [], "lag": 0},
    "SS_Patchwork_CarryRun": {"loop": True, "keys": carryrun_keys(), "markers": [(0, "Footstep"), (9, "Footstep")], "lag": 0},
    "SS_Patchwork_StaticSlam_Preview": {"loop": False, "lag": 0, "trail": True, "keys": [
        (0, "idle_a"), (3, "slam_crouch"), (7, "slam_rise"), (10, "slam_apex"), (12, "slam_pull"), (13, "slam_fall"),
        (14, "slam_impact"), (16, "slam_impact"), (18, "slam_rebound"), (24, "slam_recover1"), (30, "slam_recover1"),
        (36, "slam_recover2"), (42, "slam_overshoot"), (48, "idle_c"), (54, "idle_a")],
        "markers": [(0, "SlamStart"), (14, "Impact"), (17, "Recovery")]},
    "SS_Patchwork_Select": {"loop": True, "lag": 4, "keys": [(0, "idle_a"), (20, "select_a"), (50, "select_a"), (70, "select_b"), (100, "select_b"), (120, "select_c"), (150, "select_c"), (170, "idle_a")], "markers": [(20, "ShyBeat"), (70, "ProudBeat"), (120, "ButtonShow")]},
    "SS_Patchwork_Ready": {"loop": False, "lag": 2, "keys": [(0, "idle_a"), (7, "ready_a"), (16, "ready_a"), (19, "ready_b"), (28, "ready_b"), (38, "idle_a")], "markers": [(19, "FistStamp")]},
    "SS_Patchwork_TopKeepers": {"loop": True, "lag": 3, "keys": [(0, "top_a"), (30, "top_b"), (60, "top_a")], "markers": []},
    "SS_Patchwork_Mastery": {"loop": False, "lag": 3, "keys": [(0, "idle_a"), (14, "mastery_a"), (34, "mastery_a"), (42, "mastery_b"), (60, "mastery_b"), (78, "idle_a")], "markers": [(14, "Shrug"), (42, "Triumph")]},
}
