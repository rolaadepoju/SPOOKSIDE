"""The First Knock's hero props (docs/tutorial/THE_FIRST_KNOCK.md). Background Blender only:

  blender -b --factory-startup --python tools/blender/firstknock/build_firstknock_props.py

The tutorial world's TEMP pieces, re-authored as Crooked Suburb props. Each one keeps the part
names the server builder (src/server/Tutorial/FirstKnockWorld.luau) and the client presenter
(src/client/Presentation/Cinematic/FirstKnockPresentation.luau) already use:

  FK_KnockDoor   a plum plank door under a shingled pent hood between two leaning posts: Frame,
                 Leaf (hinge origin; iron straps, a knocker ring, a cream eye-slit housing) and
                 PeepSlit (the eye-slit glass, untextured in Roblox: the code lights it)
  FK_KnockSign   the crooked lane sign: Frame (post, arm, a little pumpkin cap), Board (hangs from
                 its hinge; teal, cream trim, a knocker emblem on the side the player sees first)
                 and Notice (the paper card the board turns to show; the code draws the words)
  FK_DashGate    the inner gate that shuts on a walk: two leaves of warped wooden pales with iron
                 teeth, a Z-brace and a latch (LeafL, LeafR, hinge origins)
  FK_HallGate    the ring gates (9 and 7 wide): iron leaves whose meeting edges carry half rings
  FK_ArenaGate   that close into one gold ring; their tops rise toward the middle
  FK_TownGate    the town gate: two plaster pillars with lantern windows and shingled caps, an iron
                 crown with a blank plaque, and tall iron leaves with spear tips (Frame, LeafL, LeafR)
  FK_NameBoard   the Monster Hall name boards: Frame (backing, crest, trim, hangers) and Face (the
                 dark inset panel the code writes the monster's name on)
  FK_Plinth      the display plinth: a two-tier stone drum, gold ring inlay, iron cleats, moss
  FK_HeroBell    a freestanding bell frame: Frame (A-legs, roof cap), Yoke and Bell (both origins
                 on the axle, so the bell and its headstock swing together)
  FK_GroundSkirt the far ground (replaces the flat TEMP_FarGround plane): Ground, one sheet of land
                 around the ground tiles, flat under the woods, then low ridges closing the horizon

Units: studs, Z up, front = -Y; Roblox axes after export are (-x, z, y) (front -Z). The Crooked
Suburb kit atlas (no new textures). Writes:
  art/blender/firstknock/FK_Props.blend                    (source, LFS)
  art/export/firstknock/FK_*.fbx                           (gitignored, regenerated)
  docs/art/reference/FirstKnockProps_DesignSheet.png       (silhouette lineup)
  docs/art/review/firstknock/FK_*.png                      (review renders)
  assets/firstknock/props.json                             (validation + import manifest)
"""

import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import props_common as C  # noqa: E402

K = C.K

BLEND = os.path.join(REPO, "art", "blender", "firstknock", "FK_Props.blend")
EXPORT_DIR = os.path.join(REPO, "art", "export", "firstknock")
REVIEW_DIR = os.path.join(REPO, "docs", "art", "review", "firstknock")
REFERENCE_DIR = os.path.join(REPO, "docs", "art", "reference")
MANIFEST = os.path.join(REPO, "assets", "firstknock", "props.json")

DOOR_W, DOOR_H = 7.0, 10.0  # FirstKnockLayout.DOOR
GATE_H = 9.4  # FirstKnockWorld's leaf height (gate height 10 - 0.6)

rnd = random.Random(1044)


def jitter(k):
    return rnd.uniform(-k, k)


# ------------------------------------------------------------------------------------------------
# The knock door
# ------------------------------------------------------------------------------------------------


def knock_door():
    m = C.Model("FK_KnockDoor", "Frame + Leaf + PeepSlit; Attachment Hinge on Leaf; pivot = doorway ground centre, front -Z")
    frame = K.Asset("FK_KnockDoor_Frame")
    w, h = DOOR_W, DOOR_H
    for side in (-1, 1):
        x = side * (w / 2 + 0.72)
        frame.add(C.wobble(K.box(1.95, 1.9, 0.75, bevel=0.14), 0.05, seed=side + 3), "moss_stone", (x, 0, 0.37), (0, 0, side * 4))
        post = K.deform(K.box(1.25, 1.35, h + 1.1, bevel=0.12, segments=2), taper=(0.86, 0.92), lean=(-0.22 * side, 0.05), twist=4 * side)
        frame.add(C.wobble(post, 0.03, seed=side), "dark_wood", (x, 0, 0.7 + (h + 1.1) / 2))
        # A knuckle of iron where each post meets the lintel.
        frame.add(K.box(1.45, 1.55, 0.28, bevel=0.05), "charcoal_iron", (x - 0.18 * side, 0, h + 0.15))
    lintel = K.deform(K.box(w + 3.4, 1.55, 1.25, bevel=0.16, segments=2), taper=(0.97, 1.0))
    frame.add(C.wobble(lintel, 0.05, seed=7), "dark_wood", (0.15, 0, h + 0.78), (0, -2.2, 0))
    # The pent hood: a shingled slab tipping toward the lane, a ragged row of shingle tabs.
    hood = K.deform(K.box(w + 4.8, 2.9, 0.42, bevel=0.08), taper=(0.96, 1.0), sag=0.12)
    frame.add(hood, "ink_shingle", (0.1, -0.55, h + 2.05), (-17, -2.5, 0))
    for i in range(8):
        x = -5.3 + i * 1.5 + jitter(0.12)
        frame.add(K.box(1.45, 0.75, 0.2, bevel=0.05), "ink_shingle", (x, -2.0 + jitter(0.05), h + 1.62 - 0.035 * x), (-17 + jitter(5), jitter(6), jitter(7)))
    frame.add(K.tube([Vector((-6.0, 0.75, h + 2.5)), Vector((0, 0.8, h + 2.62)), Vector((6.1, 0.75, h + 2.38))], 0.2, 6), "dark_wood")
    for side in (-1, 1):
        frame.add(C.curl(0.8, 0.45, 0.1, turns=1.1, sides=6), "charcoal_iron", (side * (w / 2 + 0.95), -0.85, h - 0.35), (0, 0, 180 if side > 0 else 0))
    # The crest over the lintel: a bone disc carrying the knocker-ring emblem.
    frame.add(K.cyl(0.95, 0.95, 0.42, 18, bevel=0.05), "bone_stone", (0.25, -0.62, h + 1.55), (90, 0, 0))
    frame.add(C.torus(0.5, 0.09, 14, 6), "old_gold", (0.25, -0.88, h + 1.48), (90, 0, 0))
    frame.add(K.sphere(0.12, 8, 5), "old_gold", (0.25, -0.9, h + 2.0))
    frame.add(K.box(w + 1.4, 1.7, 0.3, bevel=0.07), "bone_stone", (0, -0.25, 0.15), (0, 1.0, 0))
    m.part("Frame", frame)

    leaf = K.Asset("FK_KnockDoor_Leaf")
    leaf.pivot = "hinge"
    planks, gap = 5, 0.08
    pw = (w - gap * (planks - 1)) / planks
    for i in range(planks):
        cx = i * (pw + gap) + pw / 2
        # A crooked top: the planks step down toward the latch side, never evenly.
        ph = h - 0.1 - 0.42 * i / (planks - 1) - 0.18 * abs(math.sin(i * 1.9))
        plank = K.deform(K.box(pw, 0.38, ph, bevel=0.06), taper=(0.97, 1.0), lean=(jitter(0.05), 0))
        leaf.add(C.wobble(plank, 0.025, seed=i), "door_plum", (cx, 0, ph / 2), (0, jitter(0.6), 0))
        leaf.add(K.box(pw * 0.7, 0.1, 0.12), "dark_wood", (cx + jitter(0.15), -0.2, ph * rnd.uniform(0.25, 0.85)), (0, jitter(8), 0))
    for z in (1.4, 4.2, 9.1):
        leaf.add(K.box(w - 0.5, 0.16, 0.36, bevel=0.04), "charcoal_iron", (w / 2 - 0.1, -0.25, z), (0, jitter(0.8), 0))
        leaf.add(C.curl(0.35, 0.36, 0.09, turns=1.05, sides=5), "charcoal_iron", (0.15, -0.3, z), (0, 90, 0))
        for x in (1.4, 3.5, 5.6):
            leaf.add(K.cyl(0.1, 0.08, 0.1, 6), "old_gold", (x, -0.36, z), (90, 0, 0))
    # The knocker: a gold mount and a hanging ring.
    leaf.add(K.cyl(0.45, 0.4, 0.14, 12, bevel=0.03), "old_gold", (w / 2, -0.28, 5.75), (90, 0, 0))
    leaf.add(C.torus(0.58, 0.09, 14, 6), "old_gold", (w / 2, -0.42, 5.05), (90, 0, 0))
    leaf.add(K.box(0.18, 0.18, 0.5), "old_gold", (w / 2, -0.38, 5.55))
    # The eye-slit housing: a cream lid frame with an iron brow.
    leaf.add(K.deform(K.box(2.9, 0.32, 1.05, bevel=0.14, segments=2), taper=(0.92, 1.0)), "aged_cream", (w / 2, -0.26, 7.6))
    leaf.add(K.tube([Vector((w / 2 - 1.5, -0.45, 8.0)), Vector((w / 2, -0.47, 8.35)), Vector((w / 2 + 1.5, -0.45, 8.05))], 0.09, 5), "charcoal_iron")
    leaf.add(K.box(w - 0.3, 0.14, 0.45, bevel=0.04), "charcoal_iron", (w / 2, -0.25, 0.35))
    m.part("Leaf", leaf, (-w / 2, 0, 0))
    m.attach("Hinge", "Leaf", (-w / 2, 0, 0))

    slit = K.Asset("FK_KnockDoor_PeepSlit")
    slit.pivot = "hinge"
    slit.add(C.scaled(K.cyl(1.0, 1.0, 0.12, 18), 1.1, 0.24, 1.0), "candle_glow", (0, 0, 0), (90, 0, 0))
    m.part("PeepSlit", slit, (0, -0.47, 7.6), texture="none: the code colours it (dark, then candle Neon)")
    return m


# ------------------------------------------------------------------------------------------------
# The crooked sign
# ------------------------------------------------------------------------------------------------

SIGN_HINGE = Vector((1.75, 0, 4.85))


def knock_sign():
    m = C.Model("FK_KnockSign", "Frame + Board + Notice (Notice front = -Z, the words); pivot = post base, the arm reaches -X")
    frame = K.Asset("FK_KnockSign_Frame")
    frame.add(K.blob(0.75, 1, (1.25, 1.1, 0.5), 0.15, seed=12), "moss_stone", (0, 0, 0.18))
    post = [Vector((0, 0, 0.1)), Vector((0.06, 0, 1.6)), Vector((-0.08, 0, 3.2)), Vector((0.06, 0, 4.7)), Vector((0.02, 0, 5.55))]
    frame.add(K.tube(post, [0.27, 0.25, 0.23, 0.21, 0.2], 7), "dark_wood")
    frame.add(K.box(3.75, 0.3, 0.3, bevel=0.04), "dark_wood", (1.75, 0, 5.15), (0, -2.5, 0))
    frame.add(C.beam((0.12, 0, 3.85), (1.45, 0, 5.05), 0.2), "dark_wood")
    frame.add(C.curl(0.1, 0.34, 0.07, turns=1.1), "charcoal_iron", (3.55, 0, 5.22))
    for x in (1.0, 2.5):
        frame.add(C.torus(0.13, 0.035, 10, 4), "charcoal_iron", (x, 0, 4.9 + 0.035 * (x - 1.75)), (90, 0, 0))
    frame.add(K.pumpkin(0.38, 8, 2), "muted_pumpkin", (0.02, 0, 5.82))
    frame.add(C.curl(0.12, 0.14, 0.06, turns=0.8, sides=5), "plum_bark", (0.02, 0, 6.1))
    m.part("Frame", frame)

    board = K.Asset("FK_KnockSign_Board")
    board.pivot = "hinge"
    for x in (-0.75, 0.75):
        board.add(K.cyl(0.035, 0.035, 0.55, 5), "charcoal_iron", (x, 0, -0.25))
    plank = K.deform(K.box(3.2, 0.22, 1.5, bevel=0.1, segments=2), taper=(0.93, 1.0))
    board.add(C.wobble(plank, 0.03, seed=4), "sign_teal", (0, 0, -1.28), (0, 2.5, 0))
    board.add(K.box(3.35, 0.3, 0.16, bevel=0.04), "aged_cream", (0, 0, -0.52), (0, 2.5, 0))
    board.add(K.box(3.0, 0.3, 0.14, bevel=0.04), "aged_cream", (0.02, 0, -2.04), (0, 2.5, 0))
    # The side the lane sees first (+Y, toward the arriving player): the knocker emblem.
    board.add(C.torus(0.36, 0.07, 14, 5), "old_gold", (0.05, 0.16, -1.35), (90, 0, 0))
    board.add(K.cyl(0.16, 0.16, 0.08, 8), "old_gold", (0.05, 0.16, -0.9), (90, 0, 0))
    for x, z in ((-1.25, -0.82), (1.25, -0.82), (-1.2, -1.78), (1.2, -1.74)):
        board.add(K.cyl(0.06, 0.05, 0.06, 6), "old_gold", (x, -0.17, z), (90, 0, 0))
    m.part("Board", board, SIGN_HINGE)

    notice = K.Asset("FK_KnockSign_Notice")
    notice.pivot = "hinge"
    card = C.scaled(K.box(1.0, 1.0, 1.0), 2.7, 0.04, 1.08)
    for v in card.verts:
        v.co.y += 0.025 * math.sin(v.co.x * 1.9) + 0.03 * (v.co.z > 0 and v.co.x > 1.0)
    notice.add(card, "aged_cream", (0, 0, 0), (0, 2.5, 0))
    m.part("Notice", notice, SIGN_HINGE + Vector((0.0, -0.145, -1.28)), texture="atlas (aged cream card; the code draws the words on its front)")
    return m


# ------------------------------------------------------------------------------------------------
# Gates: leaves hinge on their own origins; LeafL hinges at -X in Blender (+X in Roblox)
# ------------------------------------------------------------------------------------------------


def dash_leaf(name, half, flip):
    a = K.Asset(name)
    a.pivot = "hinge"
    n, pw, gap = 5, 0.72, 0.12
    for i in range(n):
        x = 0.25 + pw / 2 + i * (pw + gap)
        ph = 7.6 + 1.0 * (i / (n - 1)) + 0.25 * math.sin(i * 2.3)
        pale = K.deform(K.box(pw, 0.3, ph, bevel=0.05), taper=(0.86, 1.0), lean=(jitter(0.06), 0))
        a.add(C.wobble(pale, 0.03, seed=i + (7 if flip < 0 else 0)), "dark_wood", (flip * x, 0, ph / 2), (0, jitter(1.5), 0))
        a.add(K.cyl(0.42, 0.02, 0.75, 4), "charcoal_iron", (flip * x, 0, ph + 0.33), (0, jitter(4), 45))
    for z in (1.6, 6.4):
        a.add(K.box(half - 0.35, 0.36, 0.4, bevel=0.05), "dark_wood", (flip * (half / 2 + 0.05), 0.32, z), (0, jitter(1.0), 0))
    a.add(C.beam((flip * 0.5, 0.34, 1.75), (flip * (half - 0.4), 0.34, 6.25), 0.32, 0.3), "dark_wood")
    for z in (1.6, 6.4):
        a.add(C.curl(0.3, 0.32, 0.08, turns=1.05, sides=5), "charcoal_iron", (flip * 0.1, -0.22, z), (0, 90 * flip, 0))
    if flip > 0:
        a.add(C.torus(0.22, 0.06, 10, 5, arc=0.6), "charcoal_iron", (half - 0.25, -0.25, 4.0), (90, 0, 90))
        a.add(K.box(0.9, 0.12, 0.2), "charcoal_iron", (half - 0.6, -0.22, 4.0))
    else:
        a.add(K.box(0.6, 0.18, 0.5, bevel=0.04), "charcoal_iron", (-(half - 0.4), -0.24, 4.0))
    return a


def ring_leaf(name, half, flip, height=GATE_H):
    a = K.Asset(name)
    a.pivot = "hinge"

    def top(x):
        return height - 1.9 + 1.55 * (x / half) ** 2

    a.add(K.cyl(0.13, 0.13, top(0.15), 6), "charcoal_iron", (flip * 0.15, 0, top(0.15) / 2))
    a.add(K.cyl(0.13, 0.13, top(half - 0.15), 6), "charcoal_iron", (flip * (half - 0.15), 0, top(half - 0.15) / 2))
    arc = [Vector((flip * (half * t), 0, top(half * t))) for t in [i / 8 for i in range(9)]]
    a.add(K.tube(arc, 0.13, 6), "charcoal_iron")
    for z in (0.55, 3.2):
        a.add(K.box(half, 0.2, 0.22), "charcoal_iron", (flip * half / 2, 0, z))
    bars = max(4, int(half / 0.62))
    for i in range(1, bars):
        x = half * i / bars
        hh = top(x)
        a.add(K.cyl(0.07, 0.07, hh - 0.55, 6), "charcoal_iron", (flip * x, 0, 0.55 + (hh - 0.55) / 2))
        if i % 2 == 1:
            a.add(C.curl(0.12, 0.2, 0.05, turns=1.0, sides=4, n=8), "charcoal_iron", (flip * x, 0, hh), (0, 0, 0 if flip > 0 else 180))
        else:
            a.add(K.cyl(0.11, 0.01, 0.38, 4), "charcoal_iron", (flip * x, 0, hh + 0.18))
    # Half of the ring: the two leaves shut into one gold ring.
    r = min(1.7, half * 0.42)
    half_ring = [Vector((flip * (half - r * math.sin(math.pi * t)), 0, 5.4 + r * math.cos(math.pi * t))) for t in [i / 12 for i in range(13)]]
    a.add(K.tube(half_ring, 0.12, 6), "old_gold")
    inner = [Vector((flip * (half - 0.6 * r * math.sin(math.pi * t)), 0, 5.4 + 0.6 * r * math.cos(math.pi * t))) for t in [i / 10 for i in range(11)]]
    a.add(K.tube(inner, 0.07, 5), "charcoal_iron")
    a.add(C.curl(0.3, 0.42, 0.07, turns=1.15, sides=4, n=10), "charcoal_iron", (flip * half * 0.32, 0, 1.0), (0, 0, 0 if flip > 0 else 180))
    a.add(C.curl(0.3, 0.42, 0.07, turns=1.15, sides=4, n=10), "charcoal_iron", (flip * half * 0.7, 0, 1.0), (0, 0, 180 if flip > 0 else 0))
    for z in (1.2, top(0.15) - 1.1):
        a.add(K.box(0.36, 0.3, 0.6, bevel=0.04), "charcoal_iron", (flip * 0.05, 0, z))
    return a


def town_leaf(name, half, flip, height=GATE_H):
    a = K.Asset(name)
    a.pivot = "hinge"

    def top(x):
        return height - 1.2 + 1.0 * math.sin(math.pi / 2 * x / half)

    arc = [Vector((flip * half * t, 0, top(half * t))) for t in [i / 10 for i in range(11)]]
    a.add(K.tube(arc, 0.14, 6), "charcoal_iron")
    for z in (0.6, 3.0, 3.75):
        a.add(K.box(half, 0.22, 0.2), "charcoal_iron", (flip * half / 2, 0, z))
    bars = int(half / 0.45)
    for i in range(bars + 1):
        x = 0.12 + (half - 0.24) * i / bars
        hh = top(x) + 0.55
        a.add(K.cyl(0.075, 0.075, hh - 0.6, 6), "charcoal_iron", (flip * x, 0, 0.6 + (hh - 0.6) / 2))
        a.add(K.cyl(0.13, 0.01, 0.42, 4), "charcoal_iron", (flip * x, 0, hh + 0.2), (0, 0, 45))
    # A row of little rings in the mid band, and a dark plank kick panel behind the lowest bars.
    for i in range(int(half / 0.9)):
        a.add(C.torus(0.25, 0.05, 10, 4), "old_gold", (flip * (0.6 + i * 0.9), 0, 3.38), (90, 0, 0))
    a.add(C.wobble(K.box(half - 0.2, 0.18, 1.9, bevel=0.04), 0.02, seed=2), "dark_wood", (flip * half / 2, 0.2, 1.65))
    a.add(C.curl(0.45, 0.55, 0.08, turns=1.2, sides=5), "charcoal_iron", (flip * (half - 0.4), 0, 4.2), (0, 0, 180 if flip > 0 else 0))
    a.add(C.curl(0.45, 0.55, 0.08, turns=1.2, sides=5), "charcoal_iron", (flip * 0.4, 0, 4.2), (0, 0, 0 if flip > 0 else 180))
    return a


def gate(name, half, leaf_fn, contract):
    m = C.Model(name, contract)
    m.part("LeafL", leaf_fn(name + "_LeafL", half, 1), (-half, -0.1, 0))
    m.part("LeafR", leaf_fn(name + "_LeafR", half, -1), (half, -0.1, 0))
    m.attach("HingeL", "LeafL", (-half, -0.1, 0))
    m.attach("HingeR", "LeafR", (half, -0.1, 0))
    return m


def town_gate():
    half = 4.5
    m = C.Model("FK_TownGate", "Frame + LeafL + LeafR; Attachments HingeL on LeafL, HingeR on LeafR; pivot = gateway ground centre, front -Z")
    frame = K.Asset("FK_TownGate_Frame")
    for side in (-1, 1):
        x = side * (half + 1.55)
        frame.add(K.box(3.0, 3.0, 1.2, bevel=0.15), "moss_stone", (x, 0, 0.6), (0, 0, side * 3))
        pillar = K.deform(K.box(2.4, 2.4, 10.4, bevel=0.16, segments=2), taper=(0.84, 0.86), lean=(0.28 * side, 0.08), twist=3 * side)
        frame.add(C.wobble(pillar, 0.04, seed=side + 5), "teal_plaster", (x, 0, 1.2 + 5.2))
        cap_x = x + 0.28 * side
        frame.add(K.box(2.6, 2.6, 0.45, bevel=0.08), "aged_cream", (cap_x, 0.08, 11.75))
        frame.add(K.deform(K.cyl(1.95, 0.12, 1.9, 4), lean=(-0.25 * side, 0)), "ink_shingle", (cap_x, 0.08, 12.9), (0, 0, 45))
        frame.add(C.curl(0.3, 0.3, 0.07, turns=1.1, sides=5), "charcoal_iron", (cap_x - 0.25 * side, 0.08, 13.75), (0, 0, 90 if side < 0 else -90))
        K.round_window(frame, x + 0.2 * side, 8.6, -1.05, r=0.42)
        frame.add(K.box(2.65, 2.65, 0.3, bevel=0.05), "aged_cream", (x + 0.05 * side, 0.02, 1.35))
    crown = [Vector((-half - 0.6 + (2 * half + 1.2) * t, 0, 10.6 + 2.4 * math.sin(math.pi * t) + 0.3 * math.sin(3 * math.pi * t))) for t in [i / 18 for i in range(19)]]
    frame.add(K.tube(crown, 0.19, 7), "charcoal_iron")
    frame.add(K.deform(K.box(3.9, 0.28, 1.05, bevel=0.09), taper=(0.94, 1.0)), "aged_cream", (0, -0.05, 12.0), (0, -1.8, 0))
    frame.add(K.box(4.2, 0.2, 0.14), "dark_wood", (0, -0.18, 12.55), (0, -1.8, 0))
    for x in (-1.2, 1.2):
        frame.add(K.cyl(0.03, 0.03, 0.6, 4), "charcoal_iron", (x, 0, 12.75))
    for side in (-1, 1):
        frame.add(C.curl(0.35, 0.6, 0.11, turns=1.2, sides=6), "charcoal_iron", (side * 2.6, 0, 11.6), (0, 0, 180 if side < 0 else 0))
    frame.add(K.box(2 * half + 3.2, 1.5, 0.3, bevel=0.06), "moss_stone", (0, 0, 0.15))
    m.part("Frame", frame)
    m.part("LeafL", town_leaf("FK_TownGate_LeafL", half, 1), (-half, -0.1, 0))
    m.part("LeafR", town_leaf("FK_TownGate_LeafR", half, -1), (half, -0.1, 0))
    m.attach("HingeL", "LeafL", (-half, -0.1, 0))
    m.attach("HingeR", "LeafR", (half, -0.1, 0))
    return m


# ------------------------------------------------------------------------------------------------
# Name board, plinth, hero bell
# ------------------------------------------------------------------------------------------------


def name_board():
    m = C.Model("FK_NameBoard", "Frame + Face (Face front = -Z, the words); pivot = the board's centre, front -Z")
    frame = K.Asset("FK_NameBoard_Frame")
    frame.pivot = "centre"
    back = K.deform(K.box(7.9, 0.34, 2.55, bevel=0.12, segments=2), taper=(0.97, 1.0))
    frame.add(C.wobble(back, 0.03, seed=9), "dark_wood", (0, 0.04, 0))
    for z, length in ((1.12, 7.6), (-1.12, 7.4)):
        frame.add(K.box(length, 0.22, 0.18, bevel=0.05), "aged_cream", (0, -0.16, z), (0, jitter(0.8), 0))
    for x in (-3.72, 3.72):
        frame.add(K.box(0.18, 0.22, 2.2, bevel=0.05), "aged_cream", (x, -0.16, 0))
    crest = [Vector((-2.4 + 4.8 * t, 0.02, 1.25 + 0.75 * math.sin(math.pi * t) ** 1.4)) for t in [i / 12 for i in range(13)]]
    frame.add(K.tube(crest, 0.2, 6), "dark_wood")
    frame.add(K.blob(0.38, 1, (1.0, 0.6, 0.9), 0.1, seed=31), "bone_stone", (0, -0.05, 2.0))
    frame.add(C.torus(0.18, 0.05, 10, 4), "old_gold", (0, -0.3, 2.0), (90, 0, 0))
    for side in (-1, 1):
        frame.add(C.curl(0.15, 0.32, 0.07, turns=1.1, sides=5), "old_gold", (side * 2.45, -0.05, 1.22), (0, 0, 0 if side < 0 else 180))
        frame.add(K.cyl(0.04, 0.04, 1.75, 5), "charcoal_iron", (side * 3.0, 0.05, 2.1))
    frame.add(K.box(7.3, 0.16, 0.16, bevel=0.03), "charcoal_iron", (0, 0.05, 2.98))
    for side in (-1, 1):
        frame.add(C.curl(0.05, 0.22, 0.06, turns=1.0, sides=5), "charcoal_iron", (side * 3.6, 0.05, 2.98), (0, 0, 0 if side > 0 else 180))
    m.part("Frame", frame)
    face = K.Asset("FK_NameBoard_Face")
    face.pivot = "centre"
    face.add(K.box(7.1, 0.08, 1.95, bevel=0.02), "ink_shingle")
    m.part("Face", face, (0, -0.19, 0))
    return m


def plinth():
    m = C.Model("FK_Plinth", "Plinth; pivot = ground centre (top at 1.2, the display monster stands on it)")
    a = K.Asset("FK_Plinth_Plinth")
    a.add(C.wobble(K.cyl(3.05, 2.95, 0.72, 26, bevel=0.07), 0.04, seed=3), "moss_stone", (0, 0, 0.36))
    a.add(K.cyl(2.8, 2.75, 0.48, 26, bevel=0.06), "bone_stone", (0, 0, 0.96), (0.8, -0.6, 0))
    a.add(C.torus(2.35, 0.05, 28, 4), "old_gold", (0, 0, 1.2))
    for i in range(4):
        ang = 45 + 90 * i
        x, y = math.cos(math.radians(ang)) * 3.0, math.sin(math.radians(ang)) * 3.0
        a.add(C.curl(0.35, 0.28, 0.07, turns=1.05, sides=5), "charcoal_iron", (x, y, 0.15), (0, 0, ang + 90))
    for i, ang in enumerate((20, 150, 250)):
        x, y = math.cos(math.radians(ang)) * 3.0, math.sin(math.radians(ang)) * 3.0
        a.add(K.blob(0.55, 1, (1.3, 0.9, 0.45), 0.15, seed=40 + i), "moss_foliage", (x, y, 0.12))
    m.part("Plinth", a)
    return m


BELL_AXLE = Vector((0, 0, 8.4))


def hero_bell(prefix="FK_HeroBell"):
    m = C.Model(prefix, "Frame + Yoke + Bell; Attachment Axle on Bell (the bell and yoke swing about local X); pivot = ground centre, front -Z")
    frame = K.Asset(prefix + "_Frame")
    for side in (-1, 1):
        frame.add(C.wobble(K.box(1.6, 3.0, 0.6, bevel=0.12), 0.04, seed=side + 20), "moss_stone", (side * 2.75, 0, 0.3), (0, 0, side * 3))
        for fy in (-1, 1):
            frame.add(C.beam((side * 2.95, fy * 1.1, 0.55), (side * 2.6, fy * 0.12, BELL_AXLE.z + 0.2), 0.4, 0.4, bevel=0.05), "dark_wood")
        frame.add(C.beam((side * 2.9, -0.85, 2.6), (side * 2.9, 0.85, 2.6), 0.3, 0.3), "dark_wood")
        frame.add(K.box(0.7, 0.7, 0.5, bevel=0.06), "charcoal_iron", (side * 2.62, 0, BELL_AXLE.z))
    frame.add(K.box(6.6, 0.42, 0.42, bevel=0.05), "dark_wood", (0, 0, BELL_AXLE.z + 0.85), (0, -1.5, 0))
    for sy in (-1, 1):
        slope = K.deform(K.box(7.4, 1.5, 0.22, bevel=0.05), taper=(0.97, 1.0))
        frame.add(slope, "ink_shingle", (0, sy * 0.62, BELL_AXLE.z + 1.48), (-sy * 30, -1.5, 0))
    frame.add(K.tube([Vector((-3.8, 0, BELL_AXLE.z + 1.95)), Vector((0, 0, BELL_AXLE.z + 2.02)), Vector((3.8, 0, BELL_AXLE.z + 1.9))], 0.13, 6), "dark_wood")
    for side in (-1, 1):
        frame.add(C.curl(0.2, 0.3, 0.08, turns=1.1, sides=5), "charcoal_iron", (side * 3.8, 0, BELL_AXLE.z + 1.95), (0, 0, 0 if side > 0 else 180))
    frame.add(K.box(6.4, 0.5, 0.25, bevel=0.05), "moss_stone", (0, 0, 0.12))
    m.part("Frame", frame)

    yoke = K.Asset(prefix + "_Yoke")
    yoke.pivot = "hinge"
    yoke.add(K.deform(K.box(3.9, 0.8, 0.75, bevel=0.1), taper=(0.9, 1.0)), "dark_wood", (0, 0, 0.1))
    yoke.add(K.cyl(0.14, 0.14, 5.0, 8), "charcoal_iron", (0, 0, 0), (0, 90, 0))
    for x in (-0.95, 0.95):
        yoke.add(K.box(0.18, 0.95, 0.95), "charcoal_iron", (x, 0, 0.1))
        yoke.add(C.beam((x, 0, -0.2), (x * 0.45, 0, -0.75), 0.14, 0.2), "charcoal_iron")
    m.part("Yoke", yoke, BELL_AXLE)

    bell = K.Asset(prefix + "_Bell")
    bell.pivot = "hinge"
    profile = [(0.0, -0.55), (0.55, -0.56), (0.92, -0.78), (1.02, -1.15), (1.05, -1.9), (1.2, -2.5), (1.55, -2.95),
               (1.78, -3.2), (1.74, -3.32), (1.5, -3.28), (1.3, -3.05), (0.95, -2.4), (0.82, -1.3), (0.0, -1.2)]
    bell.add(C.lathe(profile, 22), "bell_bronze")
    for z, r in ((-1.05, 1.03), (-2.75, 1.42)):
        bell.add(C.torus(r, 0.05, 22, 4), "bell_bronze", (0, 0, z))
    bell.add(C.torus(0.25, 0.07, 10, 5), "bell_bronze", (0, 0, -0.42), (90, 0, 0))
    bell.add(K.cyl(0.05, 0.05, 1.5, 5), "charcoal_iron", (0, 0, -2.0))
    bell.add(K.sphere(0.24, 8, 6), "charcoal_iron", (0, 0, -2.8))
    m.part("Bell", bell, BELL_AXLE)
    m.attach("Axle", "Bell", BELL_AXLE)
    return m


# The far ground: an authored skirt of land around the walkable ground tiles, replacing the flat
# TEMP_FarGround plane. FirstKnockWorld tiles CS_Ground_A/B (40 x 40) over x -80..80 and
# z -280..40 (Roblox); the skirt's pivot sits at the middle of that, Roblox (0, floorY, -120), and
# its inner edge tucks 4 studs under the tiles. Outward it stays flat past the woods backdrop, then
# rolls up into low wooded-looking ridges that close the horizon and falls away behind them (so its
# outer edge never shows). One mesh, moss foliage swatch, kept in the dark lower band of it.
SKIRT_HALF = (78.0, 158.0)  # the inner rounded rectangle (Blender x, y), just inside the tiles
SKIRT_CORNER = 24.0
SKIRT_RINGS = [-4, 2, 10, 22, 40, 65, 100, 135, 170, 205, 245, 290, 340, 390, 450, 540, 660]
SKIRT_FLAT_Z = -0.3  # just under the tiles' -0.12 borders


def _skirt_perimeter():
    """(point, outward normal) samples around the inner rounded rectangle, denser on the corners
    (they grow with distance while the straight runs keep their length)."""
    hx, hy, r = SKIRT_HALF[0] - SKIRT_CORNER, SKIRT_HALF[1] - SKIRT_CORNER, SKIRT_CORNER
    out = []
    corners = [((hx, hy), 0), ((-hx, hy), 90), ((-hx, -hy), 180), ((hx, -hy), 270)]
    sides = [5, 10, 5, 10]  # after each corner, the run to the next one (short top, long left, ...)
    for (c, start), side_n in zip(corners, sides):
        cx, cy = c
        for i in range(10):
            a = math.radians(start + 90 * i / 10)
            n = Vector((math.cos(a), math.sin(a), 0))
            out.append((Vector((cx, cy, 0)) + n * r, n))
        a = math.radians(start + 90)
        n = Vector((math.cos(a), math.sin(a), 0))
        p0 = Vector((cx, cy, 0)) + n * r
        nxt = corners[(corners.index((c, start)) + 1) % 4][0]
        p1 = Vector((nxt[0], nxt[1], 0)) + n * r
        for i in range(side_n):
            out.append((p0.lerp(p1, i / side_n), n))
    return out


def _smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def _skirt_height(d, theta, rng_off):
    """Height (studs) at distance d past the inner edge and angle theta around the centre: a flat
    ring under the woods, a low inner ridge, then a taller outer ridge with a lumpy, crowned crest
    (two overlapping silhouettes on the horizon), falling away behind it."""
    if d <= 10:
        return SKIRT_FLAT_Z
    near = SKIRT_FLAT_Z + 0.9 * (math.sin(theta * 11 + d * 0.13) + 1) * _smooth((d - 10) / 40)
    if d < 65:
        return near + rng_off * 0.2
    inner = (8 + 5 * math.sin(5 * theta + 0.3) + 3 * math.sin(11 * theta + 1.7)) * math.exp(-(((d - 170) / 60) ** 2))
    crest = 26 + 10 * math.sin(3 * theta + 1.1) + 6 * math.sin(7 * theta + 2.3) + 3.5 * abs(math.sin(17 * theta + 0.6)) ** 0.6
    outer = crest * _smooth((d - 210) / 150)
    fall = _smooth((d - 400) / 260)
    return (near + inner + outer + rng_off) * (1 - fall) - 26 * fall


def ground_skirt():
    m = C.Model(
        "FK_GroundSkirt",
        "Ground; pivot = the middle of the ground tiles at floor height (Roblox (0, floorY, -120)), front -Z; visual only",
    )
    a = K.Asset("FK_GroundSkirt_Ground")
    rng = random.Random(77)
    perim = _skirt_perimeter()
    n = len(perim)
    bm = bmesh.new()
    rows = []
    for d in SKIRT_RINGS:
        row = []
        for i, (p, nrm) in enumerate(perim):
            q = p + nrm * d
            if 10 < d < 600:  # break the grid up; the tucked-under rings stay exact
                tangent = Vector((-nrm.y, nrm.x, 0))
                q += tangent * rng.uniform(-0.25, 0.25) * min(40.0, 4 + d * 0.06) + nrm * rng.uniform(-0.2, 0.2) * d * 0.08
            theta = math.atan2(q.y, q.x)
            q.z = _skirt_height(d, theta, rng.uniform(-1.2, 1.2) if d > 40 else 0.0)
            row.append(bm.verts.new(q))
        rows.append(row)
    for a_row, b_row in zip(rows, rows[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a_row[i], a_row[j], b_row[j], b_row[i]))
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="ALTERNATE")
    a.add(bm, "moss_foliage")
    m.part("Ground", a, texture="atlas (moss foliage, lower band)")
    return m


def tile_stand_in():
    """Review only (never exported): the ground tiles' footprint, 160 x 320 at -0.12."""
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=1)
    bmesh.ops.scale(bm, vec=(80, 160, 1), verts=bm.verts)
    mesh = bpy.data.meshes.new("_review_tiles")
    bm.to_mesh(mesh)
    bm.free()
    mat = bpy.data.materials.new("M_ReviewTiles")
    mat.use_nodes = True
    next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.02, 0.035, 0.03, 1)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("_review_tiles", mesh)
    obj.location = (0, 0, -0.12)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def skirt_uvs(model):
    """Keep the skirt in the dark lower band of its swatch: the flat ring matches the tiles' dark
    grass, the ridge tops lift a little toward the swatch's middle."""
    obj = model.objects["Ground"]
    mesh = obj.data
    # An open sheet has no inside for recalc_face_normals to go by: make sure it faces up.
    if sum(p.normal.z * p.area for p in mesh.polygons) < 0:
        mesh.flip_normals()
    sw = K.S["moss_foliage"]
    col, row = sw % K.GRID, sw // K.GRID
    cell, margin = 1.0 / K.GRID, K.MARGIN
    uv = mesh.uv_layers[0].data
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            v = 0.08 + 0.45 * min(max((co.z - SKIRT_FLAT_Z) / 36.0, 0.0), 1.0)
            # finalize's u wobble is tuned for props; at landscape scale it would stripe the swatch.
            u = 0.5 + 0.3 * math.sin(co.x * 0.006 + co.y * 0.004)
            uv[li].uv = ((col + margin + u * (1 - 2 * margin)) * cell, (row + margin + v * (1 - 2 * margin)) * cell)


# ------------------------------------------------------------------------------------------------


def models():
    return [
        knock_door(),
        knock_sign(),
        gate("FK_DashGate", 4.5, dash_leaf, "LeafL + LeafR; Attachments HingeL, HingeR; pivot = gateway ground centre (in the kit iron arch)"),
        gate("FK_HallGate", 4.5, ring_leaf, "LeafL + LeafR; Attachments HingeL, HingeR; pivot = gateway ground centre (in the kit iron arch)"),
        gate("FK_ArenaGate", 3.5, ring_leaf, "LeafL + LeafR; Attachments HingeL, HingeR; pivot = gateway ground centre (in the kit iron arch)"),
        town_gate(),
        name_board(),
        plinth(),
        hero_bell(),
        ground_skirt(),
    ]


LAYOUT = {
    "FK_KnockDoor": (-36, 0, 0),
    "FK_DashGate": (-21, 0, 0),
    "FK_HallGate": (-8, 0, 0),
    "FK_ArenaGate": (3, 0, 0),
    "FK_TownGate": (18, 2, 0),
    "FK_HeroBell": (33, 0, 0),
    "FK_KnockSign": (-26, -13, 0),
    "FK_NameBoard": (-12, -13, 3.2),
    "FK_Plinth": (0, -13, 0),
    "FK_GroundSkirt": (0, 0, 0),  # the props stand in its hole
}


def main():
    C.require_background("build_firstknock_props.py")
    C.clear_scene()
    mat = C.kit_material()
    built = [m.build(mat, LAYOUT[m.name]) for m in models()]
    skirt = next(m for m in built if m.name == "FK_GroundSkirt")
    skirt_uvs(skirt)
    props = [m for m in built if m is not skirt]
    manifest = {
        "kit": "ServerStorage.FirstKnockKit",
        "builder": "tools/blender/firstknock/build_firstknock_props.py",
        "source": "art/blender/firstknock/FK_Props.blend",
        "creator": "RolaWorks (group); import with the 3D Importer, never uploaded by this script",
        "atlas": C.ATLAS,
        "axes": "Roblox model space: x = -blender x, y = blender z, z = blender y; front -Z",
        "importRename": "inside each model rename <Model>_<Part> meshes to <Part> (e.g. FK_KnockDoor_Leaf -> Leaf); add each Attachment on its part at the model pivot * fromPivot; set WorldPivot so the Frame's (or first part's) centre sits at boundsCentreFromPivot",
        "models": {},
    }
    failed = []
    for m in built:
        C.export(m, EXPORT_DIR)
        entry = m.manifest(f"art/export/firstknock/{m.name}.fbx")
        problems = m.check()
        entry["problems"] = problems
        entry["result"] = "PASS" if not problems else "FAIL"
        manifest["models"][m.name] = entry
        if problems:
            failed.append(m.name)
        print(f"PROP {entry['result']} {m.name}: {entry['triangles']} tris " + ", ".join(f"{k} {v['triangles']}" for k, v in entry["parts"].items()), problems)

    C.review_scene(REVIEW_DIR)
    C.set_hidden(skirt.all(), True)
    K.warm_light((-36, -7, 8), energy=1400, radius=1.5)
    K.warm_light((18, -6, 9), energy=1200, radius=1.5)
    K.warm_light((33, -5, 6), energy=900, radius=1.0)
    K.warm_light((-13, -19, 6), energy=900, radius=1.0)
    K.render("FK_Props_Front", (-1, -78, 12), (-1, -4, 5), lens=30)
    K.render("FK_Props_ThreeQuarter", (30, -62, 20), (-2, -4, 4), lens=30)
    K.render("FK_KnockDoor", (-30, -19, 7), (-36, 0, 6), lens=35, extra_lights=[((-33.5, -3, 8.1), 300)])
    K.render("FK_KnockSign_NameBoard_Plinth", (-13, -40, 7), (-13, -13, 3.0), lens=28)
    K.render("FK_Gates", (-9, -34, 7), (-9, 0, 4.5), lens=35)
    K.render("FK_TownGate_HeroBell", (26, -30, 9), (25, 0, 6), lens=35)
    C.silhouette_sheet(props, "FirstKnockProps_DesignSheet", REFERENCE_DIR, (-1, -78, 12), (-1, -4, 5), lens=30)
    # The skirt alone (no review ground: it would cover the skirt's flat ring), with a stand-in for
    # the ground tiles' footprint so the hole reads.
    C.set_hidden(skirt.all(), False)
    hidden = [o for m in props for o in m.all()] + [o for o in bpy.data.objects if o.name == "RenderGround"]
    C.set_hidden(hidden, True)
    tiles = tile_stand_in()
    K.RENDER_DIR = REVIEW_DIR  # silhouette_sheet pointed it at the reference folder
    C.render_far("FK_GroundSkirt_Overview", (900, -1300, 900), (0, -60, 0), lens=30)
    C.render_far("FK_GroundSkirt_EyeLevel", (0, -150, 6), (0, -600, 14), lens=24)
    C.render_far("FK_GroundSkirt_EyeLevelSide", (-70, 20, 6), (-600, 60, 12), lens=24)
    bpy.data.objects.remove(tiles)
    C.set_hidden(hidden, False)
    C.save_blend(BLEND)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(manifest, fh, indent=2)
        fh.write("\n")
    print(f"FIRSTKNOCK PROPS DONE {len(built)} models, {len(failed)} failed: {failed}")


if __name__ == "__main__":
    main()
