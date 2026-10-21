"""Patchwork Monster Collection clips (Coin cosmetics): SocialIdle "Seam Check", Ready "Wind-Up", Pose "Mended & Mighty".

Background Blender only; the skin .blend is opened and NEVER saved:
  bash tools/blender/run_collection_clips.sh patchwork

Same engine as mastery_animations.py (patchwork_clips): the stiff wooden RIGHT arm, the floppy stuffed LEFT arm. Everyday moments, no fist-flame.
  SS_Patchwork_Collection_SocialIdle (loop): inspects a seam on the stuffed arm, pokes the stuffing back with the wooden finger, pats it flat, sighs.
  SS_Patchwork_Collection_Ready (loop): the wooden arm swings round in a big windmill wind-up, then plants its feet ready.
  SS_Patchwork_Collection_Pose (loop hold): wide lopsided stance, both arms out showing the patches, chest out, head cocked.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "collection"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mastery"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "presentation"))
sys.path.insert(0, os.path.dirname(HERE))
import collection_common as cc  # noqa: E402
import patchwork_clips as pc  # noqa: E402
from patchwork_poses import FLAT, legs  # noqa: E402

pose, R, T, wood, soft, P = pc.pose, pc.R, pc.T, pc.wood, pc.soft, pc.POSES

STAND = legs((0.08, -0.15, -0.98), (0.0, 0.1, -0.99), FLAT, ur=(-0.08, 0.15, -0.98), lr=(0.0, 0.2, -0.97), fr=FLAT)
PLANT = legs((0.14, -0.55, -0.82), (0.0, 0.34, -0.94), FLAT, ur=(-0.16, -0.45, -0.88), lr=(0.0, 0.34, -0.94), fr=FLAT)
PLANT_DEEP = legs((0.2, -0.65, -0.74), (0.0, 0.4, -0.92), FLAT, ur=(-0.24, -0.55, -0.8), lr=(0.0, 0.4, -0.92), fr=FLAT)

# ---- SocialIdle "Seam Check" ---------------------------------------------------------------------------------------
# the stuffed forearm is held up across the chest so the seam faces the head; the wooden finger works on it
SF = soft((-0.1, -0.65, -0.75), (-0.7, -0.6, 0.3), (-0.45, -0.35, 0.82))
SF_PAT = soft((-0.1, -0.65, -0.72), (-0.7, -0.62, 0.32), (-0.42, -0.35, 0.84))
W_AWAY = wood((-0.3, -0.2, -0.93), (-0.1, -0.5, -0.85), (0.0, -0.45, -0.88))
W_NEAR = wood((0.1, -0.6, -0.78), (0.85, -0.5, -0.1), (0.8, -0.3, 0.5))
W_POKE = wood((0.15, -0.6, -0.78), (0.88, -0.45, -0.05), (0.7, -0.3, 0.65))
W_POKE2 = wood((0.18, -0.6, -0.77), (0.9, -0.42, 0.0), (0.66, -0.3, 0.7))
W_PAT_UP = wood((0.1, -0.6, -0.78), (0.85, -0.45, 0.25), (0.8, -0.35, 0.45))
W_PAT_DN = wood((0.1, -0.6, -0.78), (0.85, -0.5, -0.2), (0.85, -0.4, 0.0))
HEAD_SEAM = (14, 0, -10)

pose("cs_a", pc.POSES["idle_a"])
pose("cs_look", R(0.06), T(lo=(0, 0, 2), up=(7, 0, 8), head=HEAD_SEAM, curl=8), STAND, W_AWAY, SF)
pose("cs_near", R(0.06), T(lo=(0, 0, 2), up=(8, 0, 9), head=(16, 0, -12), curl=10), STAND, W_NEAR, SF)
pose("cs_poke", R(0.06), T(lo=(0, 0, 3), up=(9, 0, 10), head=(18, 0, -12), curl=12), STAND, W_POKE, SF)
pose("cs_poke2", R(0.06), T(lo=(0, 0, 3), up=(9, 0, 10), head=(18, 0, -12), curl=12), STAND, W_POKE2, SF)
pose("cs_poke_out", R(0.06), T(lo=(0, 0, 2), up=(7, 0, 8), head=(14, 0, -10), curl=8), STAND, W_NEAR, SF)
pose("cs_pat_up", R(0.06), T(lo=(0, 0, 2), up=(6, 0, 8), head=(10, 0, -8), curl=6), STAND, W_PAT_UP, SF_PAT)
pose("cs_pat_dn", R(0.06), T(lo=(0, 0, 3), up=(8, 0, 9), head=(14, 0, -10), curl=10), STAND, W_PAT_DN, SF_PAT)
pose("cs_sigh_in", R(0.06), T(lo=(0, 0, -2), up=(-8, 0, -4), head=(-8, 0, 6), curl=-8), STAND, wood((-0.3, 0.0, -0.95), (-0.25, -0.05, -0.97), (-0.2, -0.05, -0.97)),
     soft((0.5, 0.0, -0.85), (0.45, -0.05, -0.88), (0.4, -0.05, -0.9)))
pose("cs_sigh_out", R(0.06), T(lo=(0, 0, 2), up=(10, 0, 3), head=(12, 0, 4), curl=12), STAND, wood((-0.3, 0.05, -0.95), (-0.25, 0.0, -0.97), (-0.2, 0.0, -0.97)),
     soft((0.45, 0.1, -0.88), (0.4, 0.1, -0.9), (0.35, 0.1, -0.92)))

# ---- Ready "Wind-Up" -----------------------------------------------------------------------------------------------
SOFT_GUARD = soft((0.75, -0.3, -0.55), (0.7, -0.45, -0.5), (0.6, -0.5, -0.4))


def swing(ux, uy, uz):
    """The wooden arm is one stiff block: all three segments point the same way."""
    return wood((ux, uy, uz), (ux, uy, uz), (ux, uy, uz))


pose("cr_set", R(-0.3, 5), T(lo=(0, 0, 4), up=(8, 0, -6), head=(-4, 0, 8)), PLANT, wood((-0.3, 0.1, -0.95), (-0.3, -0.8, -0.2), (-0.3, -0.9, 0.0)), SOFT_GUARD)
pose("cr_down", R(-0.45, 8), T(lo=(0, 0, 6), up=(16, 0, -14), head=(0, 0, 14)), PLANT_DEEP, swing(-0.3, -0.1, -0.95), soft((0.55, 0.3, -0.75), (0.5, 0.35, -0.8), (0.45, 0.35, -0.82)))
pose("cr_back", R(-0.3, 4), T(lo=(0, 0, 8), up=(2, 0, -26), head=(-4, 0, 22)), PLANT, swing(-0.35, 0.95, -0.2), soft((0.7, -0.5, -0.3), (0.65, -0.55, -0.3), (0.6, -0.55, -0.3)))
pose("cr_up", R(-0.1, 0), T(lo=(0, 0, 4), up=(-12, 0, -8), head=(-12, 0, 8), curl=12), STAND, swing(-0.3, 0.1, 0.95), soft((0.8, -0.4, 0.1), (0.75, -0.45, 0.0), (0.7, -0.45, 0.0)))
pose("cr_front", R(-0.2, 4), T(lo=(0, 0, -6), up=(14, 0, 16), head=(-2, 0, -10), curl=-6), PLANT, swing(-0.35, -0.95, 0.2), soft((0.6, 0.2, -0.75), (0.55, 0.25, -0.8), (0.5, 0.25, -0.82)))
pose("cr_plant", R(-0.55, 9), T(lo=(0, 0, -5), up=(18, 0, 8), head=(-6, 0, 0), curl=-8), PLANT_DEEP, wood((-0.3, -0.7, -0.6), (-0.3, -0.9, -0.2), (-0.3, -0.9, -0.1)), soft((0.8, -0.2, -0.5), (0.75, -0.3, -0.5), (0.7, -0.35, -0.45)))
pose("cr_plant2", R(-0.4, 7), T(lo=(0, 0, -3), up=(12, 0, 4), head=(-6, 0, 2), curl=-4), PLANT, wood((-0.3, -0.5, -0.8), (-0.3, -0.9, -0.1), (-0.3, -0.9, 0.0)), SOFT_GUARD)

# ---- Pose "Mended & Mighty" ----------------------------------------------------------------------------------------
WIDE = legs((0.7, -0.1, -0.7), (0.1, 0.05, -0.99), FLAT, ur=(-0.62, -0.08, -0.78), lr=(-0.05, 0.05, -0.99), fr=FLAT)
WIDE_B = legs((0.72, -0.08, -0.69), (0.1, 0.05, -0.99), FLAT, ur=(-0.64, -0.06, -0.77), lr=(-0.05, 0.05, -0.99), fr=FLAT)
SHOW_W = wood((-0.95, -0.05, 0.28), (-0.95, -0.1, 0.25), (-0.92, -0.1, 0.3))
SHOW_W2 = wood((-0.95, -0.05, 0.34), (-0.95, -0.1, 0.3), (-0.92, -0.1, 0.35))
SHOW_S = soft((0.92, -0.05, -0.1), (0.85, -0.12, -0.45), (0.75, -0.15, -0.62))
SHOW_S2 = soft((0.92, -0.05, -0.04), (0.85, -0.12, -0.4), (0.75, -0.15, -0.58))
pose("cp_a", R(-0.12), T(lo=(0, 0, 3), up=(-10, 0, -4), head=(-4, 0, 16), curl=10), WIDE, SHOW_W, SHOW_S)
pose("cp_b", R(-0.1), T(lo=(0, 0, 2), up=(-12, 0, -3), head=(-5, 0, 14), curl=14), WIDE_B, SHOW_W2, SHOW_S2)
pose("cp_c", R(-0.13), T(lo=(0, 0, 4), up=(-10, 0, -5), head=(-4, 0, 18), curl=6), WIDE, SHOW_W, SHOW_S)


def apply_key(arm, key):
    pc.apply(key, arm)
    root = P[key].get("__root__")
    return root[0][2] if root else 0.0


S = "Patchwork"
CLIPS = dict([
    cc.clip(S, "SocialIdle",
            [(0, "cs_a"), (16, "cs_look"), (28, "cs_near"), (34, "cs_poke"), (38, "cs_poke_out"), (42, "cs_poke2"), (46, "cs_poke_out"),
             (58, "cs_pat_up"), (63, "cs_pat_dn"), (68, "cs_pat_up"), (73, "cs_pat_dn"), (86, "cs_sigh_in"), (96, "cs_sigh_out"), (106, "cs_a")],
            [(16, "Inspect"), (34, "Poke"), (42, "Poke"), (63, "Pat"), (73, "Pat"), (86, "Sigh")], interp={34: "BACK", 42: "BACK"}),
    cc.clip(S, "Ready",
            [(0, "cr_set"), (7, "cr_down"), (13, "cr_back"), (20, "cr_up"), (26, "cr_front"), (31, "cr_plant"), (36, "cr_plant2"), (46, "cr_set"), (54, "cr_set")],
            [(7, "WindUp"), (20, "Overhead"), (31, "Plant")], interp={31: "BACK"}),
    cc.clip(S, "Pose", [(0, "cp_a"), (20, "cp_b"), (40, "cp_c"), (60, "cp_a")], [(0, "Hold"), (20, "Breathe")]),
])

cc.run(S, apply_key, CLIPS, arm=None, cams=[((-4.5, -14.0, 6.0), (0, 0.2, 3.4), 50), ((-15.0, 0.0, 5.4), (0, 0.2, 3.4), 50)],
       baseline=["SS_Patchwork_Idle", "SS_Patchwork_Select", "SS_Patchwork_Ready", "SS_Patchwork_Mastery"])
