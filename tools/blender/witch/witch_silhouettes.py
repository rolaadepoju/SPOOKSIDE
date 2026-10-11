"""Witch Pass A: rough silhouette blockout variations + review renders ("The Hat That Walks").

Background Blender only:
  blender -b --factory-startup --python tools/blender/witch/witch_silhouettes.py

Five deliberately different blockouts of a creature living in the shadow of an enormous crooked
hat (never a person in a costume): bell robe, one oversized casting hand (RightHand side, -X),
crescent eyes and a grin glowing out of the shadow under the brim. Every hat follows the LOCKED
direction: crooked, bent backward, curl-tipped (docs/art/witch/witch-carry-clearance.md).
Blockout only: no rig changes, no production geometry, and the carry margins are re-measured on
the production mesh later.

Renders art/renders/witch/passA_{silhouette_front,silhouette_34,silhouette_side,shaded_front,
shaded_34,gameplay,thumb}.png and saves art/blender/monsters/witch/explore/SS_Witch_PassA_Silhouettes.blend.
Contract limits (rig contract section 10 / validator): front y >= -1.76, width <= 6.31,
height <= 8.19, nothing within 1.75 of the carry point (0, -1.5, 8.69).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
import blockout_variants as bv  # noqa: E402  (shared blockout primitives and render setup)

REPO = bv.REPO
RENDERS = os.path.join(REPO, "art", "renders", "witch")
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "witch", "explore", "SS_Witch_PassA_Silhouettes.blend")
ellipsoid, cone = bv.ellipsoid, bv.cone


def crooked_hat(bm, brim_z, brim_r, length, bend=1.0, side=0.15, curl=1.0, crown_r=0.62, brim_t=0.12):
    """Brim plus a crown that leans back (+Y), bends over and hooks into a curl at the tip."""
    cone(bm, (0, 0.05, brim_z - brim_t / 2), (0, 0.05, brim_z + brim_t / 2), brim_r, brim_r * 0.96, segs=28)
    dirs = [(side * 0.2, 0.42 * bend, 0.9), (side, 0.9 * bend, 0.45), (side * 1.8, 0.85 * bend, -0.4 * curl)]
    step = length / 3
    p = Vector((0, 0.05, brim_z))
    radii = [crown_r, crown_r * 0.62, crown_r * 0.32, crown_r * 0.12]
    for k, d in enumerate(dirs):
        q = p + Vector(d).normalized() * step
        cone(bm, p, q, radii[k], radii[k + 1], segs=16)
        ellipsoid(bm, q, (radii[k + 1],) * 3, segs=10, rings=6)
        p = q
    tip = p + Vector((0.04, -0.14, -0.16)) * curl  # the curl hooks under
    cone(bm, p, tip, radii[-1], 0.03, segs=8)


def shadow_face(bm, z, width=0.55, forward=-0.35):
    """The dark head volume under the brim, with crescent eye and grin slivers (shaded pass)."""
    ellipsoid(bm, (0, forward + 0.25, z), (width, 0.5, 0.42))
    for s in (1, -1):
        ellipsoid(bm, (0.2 * s, forward - 0.2, z + 0.08), (0.13, 0.04, 0.05), rot=(0, 0, 18 * s), segs=10, rings=6)
    ellipsoid(bm, (0, forward - 0.2, z - 0.16), (0.24, 0.04, 0.05), segs=12, rings=6)


def casting_hand(bm, shoulder, wrist, palm_r, fingers=3, finger_len=0.75):
    """One oversized expressive hand on a sleeve (character's right = -X)."""
    bv.chain(bm, [shoulder, wrist], 0.3, 0.42)
    palm = Vector(wrist) + Vector((-0.1, -0.1, -0.25))
    ellipsoid(bm, palm, (palm_r, palm_r * 0.75, palm_r * 0.9))
    for k in range(fingers):
        a = math.radians(-35 + k * 35)
        base = palm + Vector((math.sin(a) * palm_r * 0.6, -palm_r * 0.5, -palm_r * 0.4))
        tip = base + Vector((math.sin(a) * 0.25, -finger_len * 0.6, -finger_len * 0.7))
        cone(bm, base, tip, palm_r * 0.28, 0.05, segs=8)


def small_hand(bm, shoulder, wrist):
    bv.chain(bm, [shoulder, wrist], 0.24, 0.3)
    ellipsoid(bm, Vector(wrist) + Vector((0, -0.05, -0.18)), (0.2, 0.18, 0.22))


# ---- variants ----------------------------------------------------------------------------------

def w1_lantern_bell(bm):
    """Wide flared bell, huge brim; the body vanishes into the hat's shadow."""
    cone(bm, (0, 0.05, 0.05), (0, 0.05, 3.3), 1.55, 0.55, segs=24)
    ellipsoid(bm, (0, 0.05, 3.55), (0.8, 0.62, 0.6))
    shadow_face(bm, 4.45)
    crooked_hat(bm, 5.05, 1.75, 2.4)
    casting_hand(bm, (-0.75, 0.0, 3.7), (-1.55, -0.55, 2.9), 0.55)
    small_hand(bm, (0.75, 0.05, 3.6), (1.15, -0.1, 2.6))


def w2_hunched_crone(bm):
    """A forward-hunched creature: the robe leans into the hat, the hand reaches ahead."""
    cone(bm, (0, 0.2, 0.05), (0, -0.15, 3.0), 1.3, 0.62, segs=24)
    ellipsoid(bm, (0, -0.25, 3.35), (0.82, 0.7, 0.62), rot=(-18, 0, 0))
    shadow_face(bm, 4.1, forward=-0.5)
    crooked_hat(bm, 4.75, 1.45, 2.6, bend=1.15, side=0.25)
    casting_hand(bm, (-0.7, -0.3, 3.5), (-1.3, -0.7, 3.1), 0.6, finger_len=0.75)
    small_hand(bm, (0.7, -0.2, 3.4), (0.9, -0.5, 2.5))


def w3_tall_taper(bm):
    """Slim tall bell and a towering zig-zag hat; the oversized hand drags low."""
    cone(bm, (0, 0.05, 0.05), (0, 0.05, 3.7), 1.15, 0.42, segs=24)
    ellipsoid(bm, (0, 0.05, 3.85), (0.6, 0.5, 0.5))
    shadow_face(bm, 4.6, width=0.45)
    crooked_hat(bm, 5.15, 1.3, 2.6, bend=0.9, side=-0.3, curl=1.3, crown_r=0.5)
    casting_hand(bm, (-0.55, 0.05, 3.9), (-1.35, -0.3, 2.2), 0.62, finger_len=0.9)
    small_hand(bm, (0.55, 0.05, 3.8), (0.85, 0.0, 2.9))


def w4_squat_mushroom(bm):
    """Squat body under a mushroom-cap brim; a short crooked crown with a fat curl."""
    cone(bm, (0, 0.05, 0.05), (0, 0.05, 2.4), 1.6, 0.9, segs=24)
    ellipsoid(bm, (0, 0.05, 2.75), (1.0, 0.85, 0.75))
    shadow_face(bm, 3.65, width=0.7)
    crooked_hat(bm, 4.3, 1.75, 2.0, bend=1.1, side=0.2, curl=1.4, crown_r=0.75)
    casting_hand(bm, (-0.95, 0.0, 3.0), (-1.75, -0.35, 2.35), 0.62)
    small_hand(bm, (0.95, 0.05, 2.9), (1.3, -0.1, 2.0))
    for s in (1, -1):  # nub feet peeking under the hem
        ellipsoid(bm, (0.5 * s, -0.75, 0.12), (0.28, 0.4, 0.14))


def w5_ragged_hem(bm):
    """Bell robe with a tattered hem of points; a double-bent hat; a floating oversized hand."""
    cone(bm, (0, 0.05, 0.35), (0, 0.05, 3.3), 1.35, 0.55, segs=24)
    for k in range(9):  # hem points
        a = k / 9 * math.tau
        base = Vector((math.cos(a) * 1.3, 0.05 + math.sin(a) * 1.3, 0.55))
        cone(bm, base, base + Vector((math.cos(a) * 0.25, math.sin(a) * 0.25, -0.55)), 0.32, 0.02, segs=6)
    ellipsoid(bm, (0, 0.05, 3.55), (0.75, 0.6, 0.58))
    shadow_face(bm, 4.45)
    crooked_hat(bm, 5.05, 1.55, 2.3, bend=1.0, side=0.35, curl=1.0)
    ellipsoid(bm, (-1.6, -0.6, 3.0), (0.62, 0.48, 0.55))  # floating casting hand (no arm)
    for k in range(3):
        a = math.radians(-35 + k * 35)
        base = Vector((-1.6 + math.sin(a) * 0.35, -0.95, 2.8))
        cone(bm, base, base + Vector((math.sin(a) * 0.3, -0.55, -0.55)), 0.17, 0.04, segs=8)
    small_hand(bm, (0.72, 0.05, 3.6), (1.05, -0.1, 2.7))


# ---- round 2: the hat dominates (Pass A round 1 read as a person in a dress) ------------------
# The brim sits directly on a short bell body; no head or neck shows: the face is a recess in
# the hat's shadow with carved crescent eyes and a grin. The casting hand leaves a wide sleeve.

def hat_eyes(bm, z, depth=-1.05, spread=0.32, grin=True):
    """Carved crescent eyes (and a grin) in the shadow just under the brim."""
    for s in (1, -1):
        ellipsoid(bm, (spread * s, depth, z), (0.17, 0.05, 0.06), rot=(0, 0, 20 * s), segs=10, rings=6)
    if grin:
        ellipsoid(bm, (0, depth + 0.03, z - 0.28), (0.34, 0.05, 0.07), segs=12, rings=6)


def sleeve_hand(bm, sleeve_from, sleeve_to, palm_r, finger_len=0.8):
    """A wide bell sleeve out of the robe ending in the oversized casting hand."""
    cone(bm, sleeve_from, sleeve_to, 0.28, 0.5, segs=14)
    palm = Vector(sleeve_to) + Vector((-0.05, -0.15, -0.3))
    ellipsoid(bm, palm, (palm_r, palm_r * 0.75, palm_r * 0.9))
    for k in range(3):
        a = math.radians(-35 + k * 35)
        base = palm + Vector((math.sin(a) * palm_r * 0.6, -palm_r * 0.5, -palm_r * 0.4))
        cone(bm, base, base + Vector((math.sin(a) * 0.25, -finger_len * 0.6, -finger_len * 0.7)), palm_r * 0.28, 0.05, segs=8)


def r1_cap_over_bell(bm):
    """A big bell under a bigger hat: half the silhouette is hat."""
    cone(bm, (0, 0.05, 0.05), (0, 0.05, 3.55), 1.45, 0.95, segs=24)
    ellipsoid(bm, (0, 0.05, 3.55), (1.0, 0.85, 0.35))
    hat_eyes(bm, 3.35, depth=-0.98)
    crooked_hat(bm, 3.75, 1.75, 3.0, crown_r=1.05, brim_t=0.2)
    sleeve_hand(bm, (-0.75, -0.2, 2.9), (-1.35, -0.55, 2.2), 0.6)


def r2_squat_tower(bm):
    """Squat body, towering crooked crown: the hat walks, the body follows."""
    cone(bm, (0, 0.05, 0.05), (0, 0.05, 2.75), 1.4, 1.0, segs=24)
    ellipsoid(bm, (0, 0.05, 2.75), (1.05, 0.9, 0.35))
    hat_eyes(bm, 2.55, depth=-1.0, spread=0.36)
    crooked_hat(bm, 2.95, 1.7, 3.4, bend=1.1, side=0.25, curl=1.2, crown_r=1.15, brim_t=0.22)
    sleeve_hand(bm, (-0.8, -0.2, 2.2), (-1.4, -0.6, 1.6), 0.62)


def r3_cloche(bm):
    """The brim droops low like a bell over the bell: eyes peek from the brim's edge."""
    cone(bm, (0, 0.05, 0.05), (0, 0.05, 3.0), 1.3, 0.8, segs=24)
    cone(bm, (0, 0.05, 2.75), (0, 0.05, 3.45), 1.72, 0.95, segs=28)  # drooping brim skirt
    hat_eyes(bm, 2.95, depth=-1.18, spread=0.38, grin=False)
    crooked_hat(bm, 3.45, 1.05, 3.2, bend=1.0, side=-0.2, curl=1.3, crown_r=0.95, brim_t=0.14)
    sleeve_hand(bm, (-0.7, -0.25, 2.5), (-1.3, -0.65, 1.9), 0.58)


VARIANTS_B = [
    ("W1_LanternBell", w1_lantern_bell),
    ("R1_CapOverBell", r1_cap_over_bell),
    ("R2_SquatTower", r2_squat_tower),
    ("R3_Cloche", r3_cloche),
]


VARIANTS = [
    ("W1_LanternBell", w1_lantern_bell),
    ("W2_HunchedCrone", w2_hunched_crone),
    ("W3_TallTaper", w3_tall_taper),
    ("W4_SquatMushroom", w4_squat_mushroom),
    ("W5_RaggedHem", w5_ragged_hem),
]


def build(variants):
    objs = []
    for name, fn in variants:
        bm = bmesh.new()
        fn(bm)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new("SS_Witch_" + name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        objs.append(obj)
    return objs


def main():
    bv.require_background()
    os.makedirs(RENDERS, exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bv.reset_scene()
    round_b = "--round2" in sys.argv
    prefix = "passB" if round_b else "passA"
    objs = build(VARIANTS_B if round_b else VARIANTS)
    bv.contract_report(objs)
    row_width = bv.SPACING * len(objs)
    front = bv.camera("Cam_Front", (0, -60, 3.9), (90, 0, 0), ortho_scale=row_width)
    views = [("front", 0), ("34", -40), ("side", -90)]
    bv.setup_render(2400, 660, "silhouette")
    for tag, yaw in views:
        bv.place(objs, yaw)
        bpy.context.scene.camera = front
        bv.render(os.path.join(RENDERS, f"{prefix}_silhouette_{tag}.png"))
    bv.setup_render(2400, 660, "shaded")
    for tag, yaw in views[:2]:
        bv.place(objs, yaw)
        bv.render(os.path.join(RENDERS, f"{prefix}_shaded_{tag}.png"))
    bv.place(objs, -25)
    g = bv.ground()
    bv.camera("Cam_Gameplay", (0, -34, 11), (74, 0, 0), lens=18)
    bv.setup_render(1280, 720, "night")
    bv.render(os.path.join(RENDERS, f"{prefix}_gameplay.png"))
    bpy.data.objects.remove(g, do_unlink=True)
    bv.place(objs, -40)
    bpy.context.scene.camera = front
    bv.setup_render(360, 84, "silhouette")
    bv.render(os.path.join(RENDERS, f"{prefix}_thumb.png"))
    bv.place(objs, 0)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT.replace("PassA", "PassB") if round_b else BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
