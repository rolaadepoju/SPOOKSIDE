"""Animation key poses for the Gargoyle (THE ROOFTOP GRUMP), added to gargoyle_poses.POSES. Run inside Blender.

Same conventions as gargoyle_poses.py (segment directions in world axes, delta rotations in degrees about the mesh joints,
__root__ offsets, wings(open, fold, lean)). D(rx): positive = pitch forward (hunch). D(.., .., rz): yaw, + turns to the left.
Importing this module registers the poses; mirrored (_r) run poses are added by build_animations.py.
"""
import gargoyle_poses as gp
from gargoyle_poses import D, arms, merge, mirv, wings

UPPER = {"UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
         "X_Wing_L", "X_WingFold_L", "X_Wing_R", "X_WingFold_R"}
P = gp.POSES


def LL(u, l, f):
    return {"LeftUpperLeg": u, "LeftLowerLeg": l, "LeftFoot": f}


def RL(u, l, f):
    return {"RightUpperLeg": mirv(u), "RightLowerLeg": mirv(l), "RightFoot": mirv(f)}


def root(dx=0.0, dy=0.0, dz=0.0, rx=0.0, ry=0.0, rz=0.0):
    return {"__root__": ((dx, dy, dz), (rx, ry, rz))}


def rarms(lu, ll, lh, ru, rl, rh):
    """Left arm as given, right arm given as a LEFT-handed direction (x mirrored here)."""
    return arms(lu, ll, lh, mirv(ru), mirv(rl), mirv(rh))


GRUMP_ARMS = rarms((0.75, -0.5, -1.1), (0.15, -0.4, -0.95), (0.05, -0.35, -0.8), (0.75, -0.5, -1.1), (0.15, -0.4, -0.95), (0.05, -0.35, -0.8))

# ---- idle: compact heavy breathing, brow-heavy head turn, a tiny fold shift ------------------------------------------
P["idle_a"] = merge(root(dz=-0.05), {"UpperTorso": D(5), "Head": D(10, 0, 8)}, GRUMP_ARMS, wings(-6, -8),
                    LL((0.1, -0.55, -0.85), (0, 0.35, -0.95), (0, -0.97, -0.15)), RL((0.1, -0.55, -0.85), (0, 0.35, -0.95), (0, -0.97, -0.15)))
P["idle_b"] = merge(root(dz=0.0), {"UpperTorso": D(1, 0, -2), "Head": D(7, 0, 4)}, GRUMP_ARMS, wings(-3, -3))
P["idle_c"] = merge(root(dz=-0.03), {"UpperTorso": D(5, 0, 5), "Head": D(14, 0, -30)}, GRUMP_ARMS, wings(-9, -15, lean=2),
                    LL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)), RL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)))
P["idle_d"] = merge(root(dz=-0.01), {"UpperTorso": D(2, 0, 4), "Head": D(12, 0, -27)}, GRUMP_ARMS, wings(-7, -11),
                    LL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)), RL((0.1, -0.5, -0.87), (0, 0.3, -0.95), (0, -0.97, -0.15)))

# ---- run: short heavy steps, knuckle-assisted swing, wings controlled -------------------------------------------------
P["run_contact_l"] = merge(
    root(dz=-0.12, rz=-3, ry=3), {"UpperTorso": D(12, 0, -8), "Head": D(-2, 0, 8)},
    LL((0.12, -0.72, -0.68), (0, -0.25, -0.97), (0, -0.97, -0.15)), RL((0.1, 0.5, -0.86), (0, 0.7, -0.7), (0, -0.7, -0.55)),
    rarms((0.55, 0.3, -0.95), (0.1, 0.1, -1.0), (0.0, 0.0, -1.0), (0.45, -0.8, -0.45), (0.05, -0.85, -0.5), (0.0, -0.7, -0.7)),
    wings(-15, -22, lean=2))
P["run_down_l"] = merge(
    root(dz=-0.5, rz=-1, ry=2), {"UpperTorso": D(15, 0, -3), "Head": D(-4, 0, 3)},
    LL((0.15, -0.85, -0.45), (0, 0.5, -0.85), (0, -0.95, -0.25)), RL((0.1, -0.45, -0.88), (0, 0.9, -0.4), (0, -0.8, -0.55)),
    rarms((0.6, 0.0, -0.95), (0.1, -0.2, -1.0), (0.0, -0.1, -1.0), (0.5, -0.9, -0.3), (0.05, -0.95, -0.35), (0.0, -0.8, -0.6)),
    wings(-14, -21, lean=-1))
P["run_push_l"] = merge(
    root(dz=0.15, rz=3, ry=-2), {"UpperTorso": D(10, 0, 8), "Head": D(0, 0, -6)},
    LL((0.1, 0.55, -0.82), (0, 0.45, -0.9), (0, -0.55, -0.82)), RL((0.12, -0.8, -0.6), (0, -0.3, -0.95), (0, -0.97, -0.1)),
    rarms((0.5, -0.7, -0.5), (0.1, -0.8, -0.55), (0.0, -0.7, -0.7), (0.6, 0.35, -0.9), (0.1, 0.2, -1.0), (0.0, 0.0, -1.0)),
    wings(-16, -23, lean=3))

# ---- carry: fit_carry_anim.py (carry_fit1) = shoulder lift + forward reach, no elbow/wrist telescoping ---------------
CARRY_BASE = P["carry_fit1"]
P["carry_a"] = dict(CARRY_BASE)
P["carry_b"] = merge(CARRY_BASE, {"Head": D(2, 0, 3)}, wings(-12, -15))  # the wings shift, the arms stay on the pumpkin

# ---- STONE DROP PREVIEW (DEV / ANIMATION PREVIEW - gameplay PROPOSED, not implemented): in place, presentation only ----
FISTS_FWD = rarms((0.45, -0.7, -0.6), (0.1, -0.6, -0.8), (0.0, -0.6, -0.8), (0.45, -0.7, -0.6), (0.1, -0.6, -0.8), (0.0, -0.6, -0.8))
P["sd_crouch"] = merge(  # the 0.25 s wing-flare crouch: coiled low, fists planted, wings kicking half open
    root(dy=-0.1, dz=-0.6), {"UpperTorso": D(18), "Head": D(-10)},
    LL((0.12, -0.95, -0.15), (0, 0.75, -0.65), (0, -0.97, -0.12)), RL((0.12, -0.95, -0.15), (0, 0.75, -0.65), (0, -0.97, -0.12)),
    rarms((0.5, -0.65, -0.55), (0.1, -0.6, -0.8), (0.0, -0.5, -0.85), (0.5, -0.65, -0.55), (0.1, -0.6, -0.8), (0.0, -0.5, -0.85)),
    wings(26, 14, lean=-4))
P["sd_rise"] = merge(  # the lift: legs stretched, fists drawn to the chest, wings half open and lifting (never full flight wings)
    root(dz=0.3), {"UpperTorso": D(-4), "Head": D(-8)},
    LL((0.05, -0.2, -1.0), (0, 0.1, -1.0), (0, -0.5, -0.85)), RL((0.05, -0.2, -1.0), (0, 0.1, -1.0), (0, -0.5, -0.85)),
    rarms((0.6, -0.6, -0.5), (0.1, -0.9, 0.3), (0.0, -0.8, 0.1), (0.6, -0.6, -0.5), (0.1, -0.9, 0.3), (0.0, -0.8, 0.1)),
    wings(34, 18, lean=6))
P["sd_apex"] = merge(  # held at the top: knees tucked, hunched, wings at their widest half-open, head up to find the mark
    root(dz=0.35), {"UpperTorso": D(8), "Head": D(-16)},
    LL((0.1, -0.85, -0.5), (0, 0.8, -0.6), (0, -0.9, -0.4)), RL((0.1, -0.85, -0.5), (0, 0.8, -0.6), (0, -0.9, -0.4)),
    rarms((0.6, -0.5, -0.6), (0.1, -0.95, 0.15), (0.0, -0.9, 0.0), (0.6, -0.5, -0.6), (0.1, -0.95, 0.15), (0.0, -0.9, 0.0)),
    wings(38, 20, lean=2))
P["sd_dive"] = merge(  # the drop: stone-heavy, legs stacked down, fists leading, wings swept back and tight
    root(dz=0.2), {"UpperTorso": D(22), "Head": D(-18)},
    LL((0.05, -0.3, -1.0), (0, 0.0, -1.0), (0, -0.7, -0.7)), RL((0.05, -0.3, -1.0), (0, 0.0, -1.0), (0, -0.7, -0.7)),
    rarms((0.35, -0.55, -0.8), (0.05, -0.5, -0.95), (0.0, -0.45, -0.9), (0.35, -0.55, -0.8), (0.05, -0.5, -0.95), (0.0, -0.45, -0.9)),
    wings(10, 4, lean=14))
P["sd_impact"] = merge(  # the landing: deepest crouch, fists planted wide, shock in the shoulders, wings flared half open to brace
    root(dy=-0.1, dz=-0.75), {"UpperTorso": D(24), "Head": D(-12)},
    LL((0.45, -0.85, -0.1), (0.1, 0.8, -0.6), (0.05, -0.95, -0.15)), RL((0.45, -0.85, -0.1), (0.1, 0.8, -0.6), (0.05, -0.95, -0.15)),
    rarms((0.85, -0.4, -0.45), (0.5, -0.6, -0.65), (0.3, -0.5, -0.8), (0.85, -0.4, -0.45), (0.5, -0.6, -0.65), (0.3, -0.5, -0.8)),
    wings(30, 16, lean=-6))
P["sd_settle"] = merge(  # recovery: straightening, the wings folding back in
    root(dz=-0.25), {"UpperTorso": D(10), "Head": D(4, 0, 6)}, GRUMP_ARMS, wings(10, 4, lean=0),
    LL((0.1, -0.7, -0.7), (0, 0.5, -0.9), (0, -0.97, -0.15)), RL((0.1, -0.7, -0.7), (0, 0.5, -0.9), (0, -0.97, -0.15)))

# ---- Select (loop): a perched statue that comes alive, scowls, goes still ---------------------------------------------
P["select_a"] = merge(root(dz=-0.1), {"UpperTorso": D(-2), "Head": D(6, 0, 22)}, GRUMP_ARMS, wings(14, 6, lean=-2),
                      LL((0.1, -0.7, -0.7), (0, 0.45, -0.9), (0, -0.97, -0.15)), RL((0.1, -0.7, -0.7), (0, 0.45, -0.9), (0, -0.97, -0.15)))
P["select_b"] = merge(root(dz=-0.05), {"UpperTorso": D(6, 0, -6), "Head": D(14, 0, -24)}, GRUMP_ARMS, wings(-2, -4),
                      LL((0.1, -0.6, -0.8), (0, 0.4, -0.93), (0, -0.97, -0.15)), RL((0.1, -0.6, -0.8), (0, 0.4, -0.93), (0, -0.97, -0.15)))

# ---- Ready (once): a stone-stiff flex, the wings snap half open, a glare ---------------------------------------------
P["ready_a"] = merge(P["sd_crouch"], {"__root__": ((0, 0, -0.45), (0, 0, 0)), "Head": D(8)}, wings(8, 0))
P["ready_b"] = merge(root(dz=0.1), {"UpperTorso": D(-8), "Head": D(-10, 0, 8)},
                     rarms((0.85, -0.35, -0.5), (0.5, -0.4, -0.75), (0.3, -0.3, -0.9), (0.85, -0.35, -0.5), (0.5, -0.4, -0.75), (0.3, -0.3, -0.9)),
                     wings(30, 16, lean=-4))

# ---- TopKeepers (loop): smug, perched, slow nod --------------------------------------------------------------------
P["top_a"] = merge(root(dz=-0.08), {"UpperTorso": D(-4), "Head": D(-4, 0, 10)}, GRUMP_ARMS, wings(-4, -4),
                   LL((0.1, -0.6, -0.8), (0, 0.4, -0.93), (0, -0.97, -0.15)), RL((0.1, -0.6, -0.8), (0, 0.4, -0.93), (0, -0.97, -0.15)))
P["top_b"] = merge(root(dz=-0.12), {"UpperTorso": D(2), "Head": D(8, 0, 6)}, GRUMP_ARMS, wings(2, 0),
                   LL((0.1, -0.65, -0.75), (0, 0.45, -0.9), (0, -0.97, -0.15)), RL((0.1, -0.65, -0.75), (0, 0.45, -0.9), (0, -0.97, -0.15)))

# ---- Mastery (once): rise, chest out, fists wide and a heavy double-fist slam ---------------------------------------
P["mastery_a"] = merge(root(dz=0.15), {"UpperTorso": D(-10), "Head": D(-14)},
                       rarms((0.95, -0.15, -0.3), (0.95, -0.1, 0.2), (0.9, -0.1, 0.3), (0.95, -0.15, -0.3), (0.95, -0.1, 0.2), (0.9, -0.1, 0.3)),
                       wings(32, 16, lean=-4),
                       LL((0.2, -0.3, -0.95), (0.05, 0.1, -1.0), (0, -0.9, -0.3)), RL((0.2, -0.3, -0.95), (0.05, 0.1, -1.0), (0, -0.9, -0.3)))
P["mastery_b"] = merge(P["sd_impact"], wings(28, 14, lean=-4))
