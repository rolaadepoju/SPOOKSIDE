"""THE YARD's small hero props (docs/architecture/THE_YARD.md), beside the doors and the graduation
gate of build_yard_doors.py. Background Blender only:

  blender -b --factory-startup --python tools/blender/yard/build_yard_props.py

  YARD_Plaque        the name plaque over each Monster Hall door: Frame (a capsule board with a
                     cream rim, an iron scroll and wall brackets) and Plaque (the dark inset face the
                     code writes the name and this player's line on)
  YARD_Candle        a graduation path candle: Wax (a three-curl iron stake, a drip cup and a
                     dripping wax pillar) and FlameCup (the flame in a little tulip of light,
                     untextured in Roblox: the code colours it dim or awake)
  YARD_KeepGate      the Keep Gate's leaves in the kit iron arch: heavy bars, spear tips and a ribbed
                     half-pumpkin at each meeting edge that shut into one pumpkin (LeafL, LeafR)
  YARD_LockBar       the LOCKED door state: a warped iron bar with end straps and a hanging padlock
  YARD_DisplayStep   the low two-tier stone step a display monster stands on
  YARD_DoorInterior  what an open Monster Hall door shows (replaces the TEMP Neon card): Vestibule
                     (plaster reveals, a boarded ceiling, an inner arched doorway, a hung lantern and
                     a coat stand with a pointed hat and cloak in silhouette) and Interior (the warm
                     light beyond, untextured in Roblox: the code makes it Neon while the door is open)

The bell is the First Knock hero bell (tools/blender/firstknock/build_firstknock_props.py,
FK_HeroBell): YardKit.YARD_HeroBell is a copy of that model, no new meshes.

Same conventions as build_yard_doors.py (tools/blender/props_common.py): the Crooked Suburb kit
atlas, studs, Z up, front = -Y, Roblox axes (-x, z, y). Writes:
  art/blender/yard/YARD_Props.blend                        (source, LFS)
  art/export/yard/YARD_*.fbx                               (gitignored, regenerated)
  docs/art/review/yard/YARD_Props_*.png                    (review renders)
  assets/yard/props.json                                   (validation + import manifest)
"""

import json
import math
import os
import random
import sys

from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import props_common as C  # noqa: E402

K = C.K

BLEND = os.path.join(REPO, "art", "blender", "yard", "YARD_Props.blend")
EXPORT_DIR = os.path.join(REPO, "art", "export", "yard")
REVIEW_DIR = os.path.join(REPO, "docs", "art", "review", "yard")
MANIFEST = os.path.join(REPO, "assets", "yard", "props.json")

rnd = random.Random(2046)


def jitter(k):
    return rnd.uniform(-k, k)


def plaque():
    m = C.Model("YARD_Plaque", "Frame + Plaque (Plaque front = -Z, the words); pivot = the plaque's centre, front -Z")
    frame = K.Asset("YARD_Plaque_Frame")
    frame.pivot = "centre"
    w, h = 6.4, 1.8
    board = K.box(w - h, 0.3, h + 0.2, bevel=0.06)
    frame.add(C.wobble(board, 0.02, seed=3), "door_plum", (0, 0.05, 0))
    for side in (-1, 1):
        frame.add(K.cyl((h + 0.2) / 2, (h + 0.2) / 2, 0.3, 14), "door_plum", (side * (w - h) / 2, 0.05, 0), (90, 0, 0))
        rim = [Vector((side * ((w - h) / 2 + 1.02 * math.sin(math.pi * t)), -0.14, 1.02 * math.cos(math.pi * t))) for t in [i / 8 for i in range(9)]]
        frame.add(K.tube(rim, 0.08, 5), "aged_cream")
    for z in (1.02, -1.02):
        frame.add(K.box(w - h, 0.16, 0.16), "aged_cream", (0, -0.14, z))
    # An iron scroll over the top and two wall brackets reaching back (+Y) into the doorway's hood.
    frame.add(C.curl(0.25, 0.45, 0.08, turns=1.15, sides=5), "charcoal_iron", (-0.1, 0.0, 1.05), (0, 0, 180))
    frame.add(C.curl(0.25, 0.45, 0.08, turns=1.15, sides=5), "charcoal_iron", (0.1, 0.0, 1.05))
    frame.add(K.sphere(0.13, 8, 5), "old_gold", (0, -0.12, 1.32))
    for side in (-1, 1):
        frame.add(C.beam((side * 2.0, 0.2, 0.55), (side * 2.1, 0.95, 0.75), 0.14), "charcoal_iron")
        frame.add(K.cyl(0.08, 0.07, 0.08, 6), "old_gold", (side * 3.02, -0.12, 0.0), (90, 0, 0))
    m.part("Frame", frame)
    face = K.Asset("YARD_Plaque_Plaque")
    face.pivot = "centre"
    face.add(K.box(w - 0.7, 0.08, h - 0.3, bevel=0.02), "ink_shingle")
    m.part("Plaque", face, (0, -0.15, 0))
    return m


FLAME_Z = 1.22


def candle():
    m = C.Model("YARD_Candle", "Wax + FlameCup; Attachment Flame (the light); pivot = ground centre")
    wax = K.Asset("YARD_Candle_Wax")
    for i in range(3):
        ang = 90 + i * 120
        foot = C.curl(0.12, 0.13, 0.04, turns=1.0, sides=4, n=8)
        wax.add(foot, "charcoal_iron", (0.05 * math.cos(math.radians(ang)), 0.05 * math.sin(math.radians(ang)), 0.0), (0, 0, ang))
    stem = [Vector((0, 0, 0.1)), Vector((0.02, 0, 0.3)), Vector((-0.015, 0, 0.5)), Vector((0, 0, 0.6))]
    wax.add(K.tube(stem, [0.05, 0.045, 0.04, 0.04], 5), "charcoal_iron")
    wax.add(K.cyl(0.28, 0.2, 0.1, 10), "charcoal_iron", (0, 0, 0.64))
    pillar = K.deform(K.cyl(0.16, 0.15, 0.52, 10), lean=(0.02, 0.01))
    wax.add(C.wobble(pillar, 0.008, seed=2), "aged_cream", (0, 0, 0.95))
    for i, (ang, length) in enumerate(((20, 0.28), (140, 0.18), (250, 0.34))):
        x, y = 0.16 * math.cos(math.radians(ang)), 0.16 * math.sin(math.radians(ang))
        drip = [Vector((x, y, 1.2)), Vector((x * 1.08, y * 1.08, 1.2 - length * 0.6)), Vector((x * 1.02, y * 1.02, 1.2 - length))]
        wax.add(K.tube(drip, [0.035, 0.03, 0.04], 4), "aged_cream")
    wax.add(K.cyl(0.01, 0.01, 0.1, 3), "charcoal_iron", (0, 0, FLAME_Z + 0.0))
    m.part("Wax", wax)
    flame = K.Asset("YARD_Candle_FlameCup")
    flame.pivot = "hinge"
    flame.add(C.lathe([(0.0, 0.0), (0.07, 0.04), (0.08, 0.1), (0.05, 0.2), (0.0, 0.3)], 8), "candle_glow")
    cup = C.lathe([(0.0, -0.02), (0.12, 0.0), (0.17, 0.12), (0.16, 0.16), (0.11, 0.04), (0.0, 0.03)], 10)
    flame.add(cup, "candle_glow", (0, 0, -0.03))
    m.part("FlameCup", flame, (0, 0, FLAME_Z), texture="none: the code colours it (dim or awake candle Neon)")
    m.attach("Flame", "FlameCup", (0, 0, FLAME_Z + 0.12))
    return m


def keep_leaf(name, half, flip, height=9.0):
    a = K.Asset(name)
    a.pivot = "hinge"

    def top(x):
        return height - 0.4 - 1.1 * (x / half) ** 1.5  # dips toward the middle, under the arch

    arc = [Vector((flip * half * t, 0, top(half * t))) for t in [i / 8 for i in range(9)]]
    a.add(K.tube(arc, 0.16, 6), "charcoal_iron")
    for z in (0.5, 2.6, 6.2):
        a.add(K.box(half, 0.26, 0.24, bevel=0.03), "charcoal_iron", (flip * half / 2, 0, z), (0, jitter(0.6), 0))
    bars = int(half / 0.62)
    for i in range(bars + 1):
        x = 0.15 + (half - 0.3) * i / bars
        hh = top(x)
        a.add(K.cyl(0.09, 0.09, hh - 0.5, 6), "charcoal_iron", (flip * x, 0, 0.5 + (hh - 0.5) / 2))
        a.add(K.cyl(0.16, 0.01, 0.5, 4), "charcoal_iron", (flip * x, 0, hh + 0.25), (0, 0, 45))
    # The ribbed half-pumpkin at the meeting edge (not lit: the objective owns the glowing orange).
    cz, r = 4.4, 1.6
    for k, scale in enumerate((1.0, 0.68, 0.36)):
        rib = [Vector((flip * (half - r * scale * math.sin(math.pi * t) * (1.18 if k == 0 else 1.0)), 0, cz + r * 0.86 * math.cos(math.pi * t))) for t in [i / 10 for i in range(11)]]
        a.add(K.tube(rib, 0.1 if k == 0 else 0.07, 5), "old_gold" if k == 0 else "muted_pumpkin")
    a.add(C.curl(0.15, 0.25, 0.07, turns=0.9, sides=4, n=8), "plum_bark", (flip * (half - 0.1), 0, cz + r * 0.86), (0, 0, 0 if flip > 0 else 180))
    a.add(C.curl(0.4, 0.5, 0.08, turns=1.2, sides=4, n=10), "charcoal_iron", (flip * half * 0.35, 0, 0.6), (0, 0, 0 if flip > 0 else 180))
    for z in (1.0, top(0.15) - 1.0):
        a.add(K.box(0.4, 0.34, 0.7, bevel=0.04), "charcoal_iron", (flip * 0.05, 0, z))
    return a


def keep_gate():
    half = 5.0  # KEEP_GATE.width - 2 = 10, its leaves 9 tall (height - 3), in the 1.3-scaled kit arch
    m = C.Model("YARD_KeepGate", "LeafL + LeafR; Attachments HingeL, HingeR; pivot = gateway ground centre, front -Z (the Yard side)")
    m.part("LeafL", keep_leaf("YARD_KeepGate_LeafL", half, 1), (-half, 0, 0))
    m.part("LeafR", keep_leaf("YARD_KeepGate_LeafR", half, -1), (half, 0, 0))
    m.attach("HingeL", "LeafL", (-half, 0, 0))
    m.attach("HingeR", "LeafR", (half, 0, 0))
    return m


def lock_bar():
    m = C.Model("YARD_LockBar", "LockBar; pivot = the bar's centre (the code places and tilts it)")
    a = K.Asset("YARD_LockBar_LockBar")
    a.pivot = "centre"
    bar = C.wobble(K.box(6.2, 0.42, 0.42, bevel=0.07, segments=2), 0.04, seed=5)
    a.add(bar, "charcoal_iron")
    for side in (-1, 1):
        a.add(K.box(0.3, 0.6, 0.75, bevel=0.05), "charcoal_iron", (side * 2.75, 0.05, 0))
        for z in (-0.22, 0.22):
            a.add(K.cyl(0.07, 0.06, 0.08, 6), "old_gold", (side * 2.75, -0.27, z), (90, 0, 0))
    # The padlock: its shackle hooked through the bar, the body hanging just under it.
    a.add(C.torus(0.2, 0.06, 10, 5, arc=0.55), "charcoal_iron", (0.15, -0.3, -0.3), (90, 0, -10))
    a.add(K.deform(K.box(0.7, 0.32, 0.62, bevel=0.1, segments=2), taper=(0.85, 1.0)), "old_gold", (0.17, -0.3, -0.6), (180, 0, 4))
    a.add(K.cyl(0.07, 0.07, 0.06, 6), "charcoal_iron", (0.17, -0.48, -0.62), (90, 0, 0))
    m.part("LockBar", a)
    return m


def display_step():
    m = C.Model("YARD_DisplayStep", "Step; pivot = ground centre (top at 1.0)")
    a = K.Asset("YARD_DisplayStep_Step")
    a.add(C.wobble(K.cyl(2.5, 2.42, 0.6, 22, bevel=0.06), 0.03, seed=8), "moss_stone", (0, 0, 0.3))
    a.add(K.cyl(2.12, 2.05, 0.42, 20, bevel=0.05), "bone_stone", (0.12, -0.05, 0.79), (0.6, 0.4, 0))
    for i, ang in enumerate((35, 160, 280)):
        x, y = math.cos(math.radians(ang)) * 2.45, math.sin(math.radians(ang)) * 2.45
        a.add(K.blob(0.45, 1, (1.3, 0.9, 0.45), 0.15, seed=60 + i), "moss_foliage", (x, y, 0.1))
    for i in range(2):
        ang = 100 + 140 * i
        a.add(K.blob(0.32, 1, (1.2, 1.0, 0.6), 0.2, seed=70 + i), "moss_stone", (math.cos(math.radians(ang)) * 3.0, math.sin(math.radians(ang)) * 3.0, 0.12))
    m.part("Step", a)
    return m


# The doorway's inside, seen through a Monster Hall door when it stands ajar (available) or open
# (selected). Every door's opening is 4.6 x 7 (build_yard_doors.py LEAF_W, LEAF_H); its leaf hinges
# at Blender x -2.3, y -0.15 and swings in (+Y) up to 96 degrees, so nothing here sits where the
# leaf sweeps: the hinge side keeps clear of x < -2.2 inside the doorway, and the dressing stays
# behind the 22-degree ajar leaf. The house behind each door (CS_House_I/J, 8 studs back) has its
# front wall 2.5 to 3 studs in and a 0.6 stoop under the doorway, so the glow stands on the stoop
# at y 2.35, in front of that wall.
INTERIOR_Y = 2.35
INTERIOR_HALF = 1.95
INTERIOR_SILL = 0.6
INTERIOR_SPRING = 7.3  # where the inner arch springs
INTERIOR_RISE = 0.8


def door_interior():
    m = C.Model(
        "YARD_DoorInterior",
        "Vestibule + Interior (the warm light beyond; untextured, the code makes it Neon and shows it while the door is open); pivot = the doorway's ground centre, front -Z (the Yard); visual only",
    )
    v = K.Asset("YARD_DoorInterior_Vestibule")
    # Side reveals tucked behind the door frame's posts, and the plaster return on the latch side
    # (the hinge side stays open: the opened leaf rests there).
    for side in (-1, 1):
        v.add(K.box(0.25, 2.1, 8.6, bevel=0.03), "teal_plaster", (side * 3.1, 1.4, 4.3))
    v.add(K.box(0.85, 0.12, 8.6), "teal_plaster", (2.6, INTERIOR_Y + 0.08, 4.3))
    # Ceiling boards and two joists.
    v.add(K.box(6.5, 2.2, 0.22, bevel=0.03), "dark_wood", (0, 1.4, 8.75))
    for y in (0.8, 2.0):
        v.add(K.box(6.4, 0.28, 0.3, bevel=0.04), "dark_wood", (0, y, 8.5))
    # The inner doorway around the light: posts, a sill on the stoop and an elliptical arch.
    for side in (-1, 1):
        v.add(C.wobble(K.box(0.3, 0.26, INTERIOR_SPRING - INTERIOR_SILL, bevel=0.04), 0.02, seed=side + 4), "dark_wood", (side * (INTERIOR_HALF + 0.08), INTERIOR_Y - 0.06, (INTERIOR_SILL + INTERIOR_SPRING) / 2))
    v.add(K.box(2 * INTERIOR_HALF + 0.6, 0.5, 0.14, bevel=0.03), "dark_wood", (0, INTERIOR_Y - 0.2, INTERIOR_SILL + 0.07))
    arch = [Vector(((INTERIOR_HALF + 0.08) * math.cos(math.pi * t), INTERIOR_Y - 0.06, INTERIOR_SPRING + (INTERIOR_RISE + 0.08) * math.sin(math.pi * t))) for t in [i / 12 for i in range(13)]]
    v.add(K.tube(arch, 0.15, 6), "dark_wood")
    v.add(K.box(0.4, 0.2, 0.5, bevel=0.04), "old_gold", (0, INTERIOR_Y - 0.12, INTERIOR_SPRING + INTERIOR_RISE + 0.12))
    # A lantern hung from the front joist, off centre toward the hinge side.
    lx, ly = -0.6, 1.5
    v.add(K.cyl(0.03, 0.03, 1.75, 4), "charcoal_iron", (lx, ly, 8.35 - 0.875))
    v.add(C.torus(0.08, 0.025, 8, 4), "charcoal_iron", (lx, ly, 6.92), (90, 0, 0))
    v.add(K.cyl(0.3, 0.1, 0.2, 8), "charcoal_iron", (lx, ly, 6.75))
    v.add(K.box(0.4, 0.4, 0.5), "candle_glow", (lx, ly, 6.38))
    for cx in (-0.2, 0.2):
        for cy in (-0.2, 0.2):
            v.add(K.box(0.07, 0.07, 0.56), "charcoal_iron", (lx + cx, ly + cy, 6.38))
    v.add(K.cyl(0.26, 0.3, 0.1, 8), "charcoal_iron", (lx, ly, 6.08))
    # A coat stand on the latch side: curled feet, a crooked pole, a pointed hat and a hanging cloak,
    # all silhouettes against the light.
    sx, sy = 1.2, 1.95
    for i in range(3):
        ang = 30 + i * 120
        v.add(C.curl(0.12, 0.14, 0.05, turns=1.0, sides=4, n=8), "charcoal_iron", (sx + 0.06 * math.cos(math.radians(ang)), sy + 0.06 * math.sin(math.radians(ang)), INTERIOR_SILL), (0, 0, ang))
    pole = [Vector((sx, sy, INTERIOR_SILL)), Vector((sx + 0.04, sy, 3.2)), Vector((sx - 0.05, sy, 5.4)), Vector((sx, sy, 5.75))]
    v.add(K.tube(pole, [0.07, 0.06, 0.055, 0.05], 6), "dark_wood")
    for side in (-1, 1):
        v.add(C.curl(0.1, 0.13, 0.035, turns=1.1, sides=4, n=8), "charcoal_iron", (sx + side * 0.05, sy, 5.35), (0, 0, 0 if side > 0 else 180))
    v.add(K.cyl(0.38, 0.38, 0.05, 14), "ink_shingle", (sx, sy, 5.78), (4, -6, 0))
    hat = K.deform(K.cyl(0.2, 0.02, 0.75, 10), lean=(-0.2, 0.05), twist=20)
    v.add(hat, "ink_shingle", (sx + 0.02, sy, 6.17), (4, -6, 0))
    v.add(K.cyl(0.21, 0.2, 0.08, 10), "door_plum", (sx, sy, 5.85), (4, -6, 0))
    # The cloak: a narrow-shouldered drape hung from the hook, flaring and folding toward its hem,
    # with a hood bunched at the top.
    drape = C.lathe([(0.0, -1.1), (0.4, -1.1), (0.36, -0.6), (0.27, 0.0), (0.18, 0.55), (0.1, 0.85), (0.0, 0.9)], 10)
    for vert in drape.verts:
        a = math.atan2(vert.co.y, vert.co.x)
        fold = 1 + 0.12 * math.sin(5 * a) * (0.5 - vert.co.z / 2.2)
        vert.co.x *= fold
        vert.co.y *= 0.5 * fold
    v.add(C.wobble(drape, 0.03, seed=11), "plum_siding", (sx + 0.24, sy + 0.04, 4.15), (0, -6, 0))
    v.add(K.blob(0.2, 1, (1.1, 0.8, 1.0), 0.12, seed=12), "plum_siding", (sx + 0.17, sy + 0.04, 5.12))
    m.part("Vestibule", v)

    glow = K.Asset("YARD_DoorInterior_Interior")
    w, h = 2 * INTERIOR_HALF, INTERIOR_SPRING - INTERIOR_SILL
    glow.add(K.box(w, 0.06, h), "candle_glow", (0, INTERIOR_Y, INTERIOR_SILL + h / 2))
    cap = C.scaled(K.cyl(INTERIOR_HALF, INTERIOR_HALF, 0.06, 18), 1, INTERIOR_RISE / INTERIOR_HALF, 1)
    glow.add(cap, "candle_glow", (0, INTERIOR_Y + 0.02, INTERIOR_SPRING), (90, 0, 0))
    m.part("Interior", glow, texture="none: the code colours it (warm Neon while the door is open)")
    return m


LAYOUT = {
    "YARD_KeepGate": (-8, 0, 0),
    "YARD_Plaque": (8, 0, 4.0),
    "YARD_LockBar": (8, 0, 1.6),
    "YARD_DisplayStep": (6, -9, 0),
    "YARD_Candle": (-1.5, -9, 0),
    "YARD_DoorInterior": (34, 0, 0),
}


def doorway_review(mat, at, leaf_angle, door_name):
    """Review only (never exported): a Monster Hall door from build_yard_doors.py around the
    interior at `at`, its leaf swung in by `leaf_angle`, and a stand-in for the house behind
    (CS_House_J's front wall 2.5 in, its 0.6 stoop). Returns the objects to remove."""
    sys.path.insert(0, HERE)
    import build_yard_doors as D

    frame_a, leaf_a = D.DOORS[door_name]()
    leaf_a.pivot = "hinge"
    at = Vector(at)
    frame = K.finalize(frame_a, mat)
    frame.location = at
    leaf = K.finalize(leaf_a, mat)
    leaf.location = at + Vector((-D.LEAF_W / 2, -0.15, 0))
    leaf.rotation_euler = (0, 0, math.radians(leaf_angle))
    house = K.Asset("_review_house")
    house.add(K.box(12, 0.5, 12), "plum_siding", (0, 2.75, 6))
    house.add(K.box(3.4, 1.6, 0.6, bevel=0.05), "moss_stone", (0, 1.7, 0.3))
    house.add(K.box(2.6, 0.9, 0.3, bevel=0.04), "moss_stone", (0, 0.6, 0.15))
    wall = K.finalize(house, mat)
    wall.location = at
    made = [frame, leaf, wall]
    for o in made:
        o.name = "_review_" + o.name
    return made


def main():
    C.require_background("build_yard_props.py")
    C.clear_scene()
    mat = C.kit_material()
    built = [plaque(), candle(), keep_gate(), lock_bar(), display_step(), door_interior()]
    built = [m.build(mat, LAYOUT[m.name]) for m in built]
    extra = []
    for i in range(1, 4):  # a short candle row for the review render only (not exported)
        twin = candle()
        twin.name = "_review_candle"
        extra.append(twin.build(mat, (-1.5 + 1.6 * i * (1 if i % 2 else -1), -9 - 2.2 * i, 0)))
    twin = door_interior()  # a second doorway for the review render only (not exported)
    twin.name = "_review_interior"
    extra.append(twin.build(mat, (44, 0, 0)))
    manifest = {
        "kit": "ServerStorage.YardKit",
        "builder": "tools/blender/yard/build_yard_props.py",
        "source": "art/blender/yard/YARD_Props.blend",
        "creator": "RolaWorks (group); import with the 3D Importer, never uploaded by this script",
        "atlas": C.ATLAS,
        "axes": "Roblox model space: x = -blender x, y = blender z, z = blender y; front -Z",
        "importRename": "inside each model rename <Model>_<Part> meshes to <Part> (e.g. YARD_Candle_Wax -> Wax); add each Attachment on its part at the model pivot * fromPivot; set WorldPivot so each part's centre sits at boundsCentreFromPivot",
        "models": {
            "YARD_HeroBell": {
                "contract": "a copy of FirstKnockKit.FK_HeroBell renamed YARD_HeroBell (Frame + Yoke + Bell; Attachment Axle on Bell); no new meshes",
                "reuses": "assets/firstknock/props.json#FK_HeroBell",
            },
        },
    }
    failed = []
    for m in built:
        C.export(m, EXPORT_DIR)
        entry = m.manifest(f"art/export/yard/{m.name}.fbx")
        problems = m.check()
        entry["problems"] = problems
        entry["result"] = "PASS" if not problems else "FAIL"
        manifest["models"][m.name] = entry
        if problems:
            failed.append(m.name)
        print(f"PROP {entry['result']} {m.name}: {entry['triangles']} tris " + ", ".join(f"{k} {v['triangles']}" for k, v in entry["parts"].items()), problems)

    C.review_scene(REVIEW_DIR)
    K.warm_light((0, -12, 5), energy=700, radius=1.0)
    K.warm_light((8, -5, 6), energy=600, radius=1.0)
    K.render("YARD_Props_Front", (0, -38, 7), (0, -4, 3.5), lens=32)
    K.render("YARD_Props_Candles", (2, -20, 2.4), (-1, -11, 0.9), lens=50)
    K.render("YARD_Props_PlaqueLock", (11, -10, 4), (8, 0, 3), lens=45)
    # The doorway interiors in their doors: ajar (available, 22 degrees) and open (selected, 96).
    review = doorway_review(mat, (34, 0, 0), 22, "YARD_Door_Werewolf")
    review += doorway_review(mat, (44, 0, 0), 96, "YARD_Door_Skeleton")
    for x in (34, 44):
        review.append(K.warm_light((x, 0.6, 4.2), energy=120, radius=0.5))  # the InteriorLamp
    K.render("YARD_DoorInterior_Front", (39, -19, 4.5), (39, 1.5, 4.2), lens=32)
    K.render("YARD_DoorInterior_Ajar", (34.5, -5.5, 11.5), (34.8, 1.4, 3.0), lens=30)
    K.render("YARD_DoorInterior_Open", (46.5, -7, 3.4), (43.8, 1.8, 3.8), lens=35)
    for o in review:
        bpy_remove(o)
    for m in extra:
        for o in m.all():
            bpy_remove(o)
    C.save_blend(BLEND)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(manifest, fh, indent=2)
        fh.write("\n")
    print(f"YARD PROPS DONE {len(built)} models, {len(failed)} failed: {failed}")


def bpy_remove(obj):
    import bpy

    bpy.data.objects.remove(obj)


if __name__ == "__main__":
    main()
