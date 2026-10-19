"""Witch presentation clips: Select, Ready, TopKeepers, Mastery (+ the Hub emote Hat-Tip Flourish).

Background Blender only; the skin .blend is opened and NEVER saved (a NEW anim .blend is written):

  blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default.blend \
      --python tools/blender/witch/presentation_animations.py

Writes art/blender/monsters/witch/anim/SS_Witch_Presentation_Anim.blend, the sampled JSON under .../anim/export/
and review sheets under docs/art/witch/anim/. See tools/blender/presentation/anim_common.py.

Personality: 'the hat that walks'. A small creature in the shadow of an enormous crooked hat: the hat LEADS (the
base tilts first, the tip flicks a beat later, X_Hat_01..03), crescent eyes narrow to a grin, and the casting hand
(the character's right, -X) does a small confident flourish. Poses reuse the witch_animations key approach: a body
pose (world-direction DSL, rf.apply_pose, plus __hat__ = (forward, side) degrees per hat bone), a face expression
(bw.apply_face) and a hand shape (bw.apply_hand). Everything stays inside the R15 joint limits (shoulder cone 110,
elbow 120, hip 40, knee 120, waist 20, neck 45); the hand goes up through the elbow, not the shoulder.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
sys.path.insert(0, os.path.dirname(HERE))
import bpy  # noqa: E402

import anim_common as ac  # noqa: E402
import build_witch as bw  # noqa: E402
import poses  # noqa: E402
import spooky_rig  # noqa: E402
import witch_animations as wa  # noqa: E402  (registers idle_b etc.; its main() only runs as a script)
import witch_rigfit as rf  # noqa: E402

poses.ORDER.extend(n for n in ("X_Hat_01", "X_Hat_02", "X_Hat_03") if n not in poses.ORDER)
merge, legs = poses.merge, poses.legs
TUCK = rf.TUCK

# extra expressions / hand shapes (additive; the shipped ones are untouched)
bw.EXPR["wink"] = dict(lid=(-0.16, 0.05), tilt=(-10, 12), grin=0.12)
bw.EXPR["smirk"] = dict(lid=(-0.05, -0.05), tilt=(-6, -6), grin=0.05)
bw.EXPR["proud"] = dict(lid=(0.045, 0.045), tilt=(6, 6), grin=0.1)
bw.EXPR["glad"] = dict(lid=(-0.075, -0.075), tilt=(10, 10), grin=0.14)
bw.HANDS["pinch"] = dict(curl=(48, 50, 48, 22), spread=6)
bw.HANDS["cup"] = dict(curl=(25, 28, 25, 10), spread=10)

# Right (casting) arm shapes. R_IDLE is the shipped idle arm (rf.READY).
R_IDLE = rf.READY


def rarm(u, lo, hand):
    return {"RightUpperArm": u, "RightLowerArm": lo, "RightHand": hand}


def B(arm=None, torso=(0, 0, 1), twist=0, hat=None, root=0.0, lg=None, left=None):
    """A body pose: the tucked left arm, a casting arm, torso lean/twist, hat (3 x (forward, side)), root dz, legs."""
    d = merge(left or TUCK, arm or R_IDLE, {"UpperTorso": (tuple(torso), twist) if twist else tuple(torso)})
    if hat:
        d["__hat__"] = hat
    if root:
        d["__root__"] = ((0, 0, root), 0)
    if lg:
        d.update(lg)
    return d


def H(a, b, c, sa=0.0, sb=0.0, sc=0.0):
    """Hat chain: forward degrees per bone (+ tips forward / brim down), then side degrees (+ toward +X)."""
    return [(a, sa), (b, sb), (c, sc)]


KNEES_BENT = legs((0.0, -0.3, -0.95), (0.0, 0.3, -0.95), (0.0, -0.3, -0.95), (0.0, 0.3, -0.95))
KNEES_SOFT = legs((0.0, -0.15, -0.99), (0.0, 0.15, -0.99), (0.0, -0.15, -0.99), (0.0, 0.15, -0.99))

# ---- body poses ------------------------------------------------------------------------------------------------
BODY = {
    # ---- Select: hat leads -> tip flicks late -> eyes narrow -> hand flourish -> grin -> settle
    "sel_hatlead": B(rarm((-0.5, -0.32, -0.8), (-0.3, -0.78, -0.55), (-0.15, -0.85, -0.5)), (0.0, -0.04, 1), 10,
                     H(4, -2, -8, 6, 12, 20)),
    "sel_flick": B(rarm((-0.58, -0.4, -0.7), (-0.35, -0.9, 0.05), (-0.25, -0.9, 0.2)), (0.0, -0.1, 0.99), -12,
                   H(-2, -6, -16, -5, -13, -28)),
    "sel_flourish": B(rarm((-0.6, -0.62, -0.45), (-0.35, -0.95, 0.1), ((-0.3, -0.9, 0.3), -40)), (0.0, -0.16, 0.98), -14,
                      H(5, 0, -7, -2, -3, -8), root=0.04),
    "sel_flourish2": B(rarm((-0.62, -0.64, -0.42), (-0.35, -0.94, 0.15), ((-0.3, -0.88, 0.32), -60)), (0.0, -0.14, 0.99), -10,
                       H(4, -2, -9, -1, -2, -5), root=0.02),
    "sel_grin": B(rarm((-0.5, -0.42, -0.75), (-0.3, -0.82, -0.45), (-0.18, -0.85, -0.45)), (0.0, -0.08, 0.995), -4,
                  H(-2, -5, -9, 1, 3, 4)),
    "sel_settle": B(rarm((-0.46, -0.36, -0.81), (-0.3, -0.8, -0.5), (-0.15, -0.85, -0.5)), (0.0, -0.05, 1), 0,
                    H(0, -3, -5, 0, -1, -2)),
}

# casting hand takes the brim: elbow up, forearm up and in, hand at the brim edge
BRIM_UP = rarm((-0.88, -0.3, -0.12), (-0.45, -0.55, 0.5), ((-0.25, -0.6, 0.5), 0))
BRIM_LOW = rarm((-0.85, -0.3, -0.22), (-0.4, -0.55, 0.5), ((-0.2, -0.6, 0.5), 0))

BODY.update({
    # ---- Ready: brim lowers, the casting hand cocks back then sets forward and splayed, held, release
    "rd_cock": B(rarm((-0.62, 0.15, -0.77), (-0.3, -0.5, 0.82), (-0.2, -0.7, 0.68)), (0.0, 0.06, 1), 8,
                 H(8, 4, -2, 1, 2, 3), root=-0.1, lg=KNEES_SOFT),
    "rd_set": B(rarm((-0.6, -0.28, -0.75), (-0.38, -0.88, 0.28), ((-0.3, -0.92, 0.25), -30)), (0.0, -0.2, 0.98), -10,
                H(8, 6, 5, -2, -4, -6), root=-0.18, lg=KNEES_BENT),
    "rd_set2": B(rarm((-0.6, -0.3, -0.74), (-0.4, -0.88, 0.25), ((-0.32, -0.92, 0.22), -34)), (0.0, -0.22, 0.97), -11,
                 H(9, 7, 7, -2, -4, -7), root=-0.2, lg=KNEES_BENT),
    "rd_rise": B(rarm((-0.5, -0.38, -0.78), (-0.3, -0.8, -0.45), (-0.17, -0.85, -0.48)), (0.0, -0.1, 0.995), -4,
                 H(4, 2, -3, 0, -1, -2), root=-0.05, lg=KNEES_SOFT),

    # ---- TopKeepers: hand sweeps the brim, hat bobs with lag, little hop through the knees
    "top_brim_a": B(BRIM_UP, (0.0, -0.1, 0.99), -6, H(5, 1, -4, -5, -8, -12), lg=KNEES_SOFT),
    "top_dip_a": B(rarm((-0.8, -0.15, -0.5), (-0.55, -0.4, -0.35), (-0.3, -0.4, -0.5)), (0.0, -0.16, 0.98), 5,
                   H(-5, -9, -14, 3, 5, 8), root=-0.2, lg=KNEES_BENT),
    "top_hop": B(rarm((-0.86, -0.24, -0.05), (-0.45, -0.55, 0.52), (-0.25, -0.6, 0.5)), (0.0, -0.04, 1), 4,
                 H(-2, 3, 9, 4, 6, 8), root=0.22),
    "top_brim_b": B(BRIM_LOW, (0.0, -0.1, 0.99), 6, H(5, 1, -4, 5, 8, 12), lg=KNEES_SOFT),
    "top_dip_b": B(rarm((-0.8, -0.15, -0.5), (-0.55, -0.4, -0.35), (-0.3, -0.4, -0.5)), (0.0, -0.16, 0.98), -5,
                   H(-5, -9, -14, -3, -5, -8), root=-0.2, lg=KNEES_BENT),

    # ---- Mastery: slow, regal. chest out, hat tipped proudly back, the hand presents, a stately lower
    "mast_stand": B(rarm((-0.5, -0.3, -0.8), (-0.28, -0.75, -0.55), (-0.15, -0.8, -0.55)), (0.0, 0.08, 1), 0,
                    H(-4, -6, -9, 0, 0, 0)),
    "mast_present": B(rarm((-0.7, -0.45, -0.55), (-0.3, -0.95, 0.1), ((-0.2, -0.9, 0.35), 25)), (0.0, 0.1, 0.995), 8,
                      H(-6, -9, -13, 2, 3, 4)),
    "mast_present2": B(rarm((-0.72, -0.48, -0.48), (-0.3, -0.92, 0.22), ((-0.2, -0.85, 0.48), 30)), (0.0, 0.14, 0.99), 10,
                       H(-8, -11, -16, 3, 4, 5), root=0.04),
    "mast_lower": B(rarm((-0.55, -0.4, -0.74), (-0.25, -0.85, -0.42), (-0.15, -0.8, -0.58)), (0.0, -0.16, 0.985), -2,
                    H(6, 3, 0, 0, 0, 0), root=-0.08, lg=KNEES_SOFT),

    # ---- Emote: Hat-Tip Flourish. reach -> take the brim -> tip with a bow -> the tip flops -> wink -> flourish out
    "em_reach": B(rarm((-0.75, -0.22, -0.3), (-0.4, -0.5, 0.72), (-0.22, -0.62, 0.6)), (0.0, -0.04, 1), 6,
                  H(2, 0, -3, 0, 0, 0)),
    "em_grab": B(BRIM_UP, (0.0, -0.06, 1), 8, H(0, -2, -5, -3, -4, -6), lg=KNEES_SOFT),
    "em_bow": B(rarm((-0.86, -0.3, -0.08), (-0.45, -0.58, 0.5), (-0.25, -0.62, 0.5)), (0.0, -0.36, 0.93), 10,
                H(-14, -8, -2, -3, -4, -5), root=-0.1, lg=KNEES_BENT),
    "em_flop": B(rarm((-0.86, -0.3, -0.08), (-0.45, -0.58, 0.5), (-0.25, -0.62, 0.5)), (0.0, -0.34, 0.94), 8,
                 H(-6, 6, 22, -2, -3, -4), root=-0.1, lg=KNEES_BENT),
    "em_wink": B(rarm((-0.82, -0.26, -0.15), (-0.45, -0.58, 0.5), (-0.25, -0.62, 0.5)), (0.0, -0.18, 0.98), 4,
                 H(0, 4, 10, -1, -2, -2), root=-0.04, lg=KNEES_SOFT),
    "em_flourish": B(rarm((-0.94, -0.16, -0.22), (-0.8, -0.5, 0.3), ((-0.7, -0.62, 0.3), -50)), (0.0, 0.06, 1), -6,
                     H(-4, -6, -11, 2, 3, 5)),
    "em_settle": B(rarm((-0.5, -0.36, -0.79), (-0.3, -0.8, -0.5), (-0.15, -0.85, -0.5)), (0.0, -0.04, 1), 0,
                   H(2, -2, -6, 0, 0, 0)),
})
for _n, _d in BODY.items():
    rf.W_POSES["pz_" + _n] = _d

# composite keys: (body, face, hand)
K = dict(wa.K)
K.update({
    "sel_hatlead": ("sel_hatlead", "focus", "open"), "sel_flick": ("sel_flick", "menace", "claw"),
    "sel_flourish": ("sel_flourish", "casting", "splay"), "sel_flourish2": ("sel_flourish2", "glad", "splay"),
    "sel_grin": ("sel_grin", "victory", "open"), "sel_settle": ("sel_settle", "idle", "open"),
    "rd_cock": ("rd_cock", "focus", "claw"), "rd_set": ("rd_set", "menace", "splay"),
    "rd_set2": ("rd_set2", "casting", "splay"), "rd_rise": ("rd_rise", "smirk", "open"),
    "top_brim_a": ("top_brim_a", "glad", "pinch"), "top_dip_a": ("top_dip_a", "victory", "open"),
    "top_hop": ("top_hop", "glad", "open"), "top_brim_b": ("top_brim_b", "glad", "pinch"),
    "top_dip_b": ("top_dip_b", "victory", "open"),
    "mast_stand": ("mast_stand", "proud", "open"), "mast_present": ("mast_present", "proud", "cup"),
    "mast_present2": ("mast_present2", "proud", "cup"), "mast_lower": ("mast_lower", "smirk", "open"),
    "em_reach": ("em_reach", "smirk", "open"), "em_grab": ("em_grab", "smirk", "pinch"),
    "em_bow": ("em_bow", "smirk", "pinch"), "em_flop": ("em_flop", "glad", "pinch"),
    "em_wink": ("em_wink", "wink", "pinch"), "em_flourish": ("em_flourish", "glad", "splay"),
    "em_settle": ("em_settle", "idle", "open"),
})


def apply_key(arm, key):
    body, face, hand = K[key]
    name = "pz_" + body if "pz_" + body in rf.W_POSES else body
    rf.apply_pose(arm, name)
    bw.apply_face(arm, face)
    bw.apply_hand(arm, hand, wa.FINGERS)
    root = rf.W_POSES[name].get("__root__")
    return root[0][2] if root else 0.0


CLIPS = {
    "SS_Witch_Select": {
        "loop": True,
        "keys": [(0, "idle_a"), (9, "sel_hatlead"), (17, "sel_flick"), (27, "sel_flourish"), (36, "sel_flourish2"),
                 (46, "sel_grin"), (58, "sel_settle"), (66, "idle_a")],
        "markers": [(9, "HatLead"), (17, "TipFlick"), (27, "Flourish")],
        "interp": {17: "BACK"},
    },
    "SS_Witch_Ready": {
        "loop": False,
        "keys": [(0, "idle_a"), (5, "rd_cock"), (10, "rd_set"), (15, "rd_set2"), (22, "rd_set"), (31, "rd_rise"), (40, "idle_a")],
        "markers": [(5, "Cock"), (10, "Set"), (31, "Release")],
        "interp": {5: "BACK"},
    },
    "SS_Witch_TopKeepers": {
        "loop": True,
        "keys": [(0, "top_brim_a"), (10, "top_dip_a"), (20, "top_hop"), (30, "top_brim_b"), (38, "top_dip_b"), (44, "top_brim_a")],
        "markers": [(0, "HatTip"), (20, "Hop"), (30, "HatTip")],
    },
    "SS_Witch_Mastery": {
        "loop": True,
        "keys": [(0, "mast_stand"), (22, "mast_present"), (44, "mast_present2"), (58, "mast_present2"), (72, "mast_lower"),
                 (84, "mast_stand")],
        "markers": [(22, "Present"), (44, "Hold"), (72, "Lower")],
    },
}
EMOTES = {
    "SS_Witch_Emote_HatTipFlourish": {
        "loop": False,
        "keys": [(0, "idle_a"), (12, "em_reach"), (22, "em_grab"), (34, "em_bow"), (44, "em_flop"), (56, "em_wink"), (66, "em_wink"),
                 (78, "em_flourish"), (92, "em_settle"), (102, "idle_a")],
        "markers": [(22, "TakeBrim"), (34, "Tip"), (44, "TipFlop"), (56, "Wink"), (78, "Flourish")],
        "interp": {12: "BACK"},
    },
}

CFG = {
    "monster": "Witch",
    "lower": "witch",
    "arm": "SS_Witch_Default_Rig",
    "bodies": ["SS_Witch_Default_Body"],
    "apply_key": apply_key,
    "clips": CLIPS,
    "emotes": EMOTES,
    "cams": [((-4.4, -12.0, 5.6), (0, 0.4, 3.7), 50), ((-13.0, 0.0, 5.6), (0, 0.4, 3.7), 50)],
    "sheets": {
        "SS_Witch_Select": [0, 9, 17, 27, 36, 58],
        "SS_Witch_Ready": [0, 5, 10, 15, 31, 40],
        "SS_Witch_TopKeepers": [0, 10, 20, 30],
        "SS_Witch_Mastery": [0, 22, 44, 72, 84],
        "SS_Witch_Emote_HatTipFlourish": [0, 12, 22, 34, 44, 56, 78, 92],
    },
    "baseline_blend": os.path.join(spooky_rig.REPO, "art", "blender", "monsters", "witch", "default", "SS_Witch_Default_Anim.blend"),
    "baseline_clips": ["SS_Witch_Idle", "SS_Witch_Run", "SS_Witch_Carry", "SS_Witch_HexGust"],
}

CFG["tile"] = (240, 320)

if __name__ == "__main__":
    if os.environ.get("SS_DENSE"):
        CFG["sheets"] = {n: list(range(0, int(c["keys"][-1][0]) + 1, max(3, int(c["keys"][-1][0]) // 14)))
                         for g in (CLIPS, EMOTES) for n, c in g.items()}
    ac.run(CFG)
