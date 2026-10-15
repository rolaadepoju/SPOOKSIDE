"""The Hub's Gate (v2): the Current Game entrance at the centre of the Hub. Background Blender only:

  blender -b --factory-startup --python tools/blender/hub/build_hub_gate.py

v1 (2026-10-14) was two stone pillars and a voussoir arch around a glowing spiral veil: a generic
monument gate with a portal effect, which the brief (docs/art/hub/hub-gate.md) rejects. v2 is a
crooked, asymmetric storybook TOWN ENTRANCE built as a working mechanism:

- LEFT, a leaning half-timbered gatehouse tower (cool slate and teal, the tallest silhouette) with
  an open belfry and a hanging BELL, a lit arched window, and a big wooden COG on its face that
  turns as the gate opens (its chain runs to the jamb; a stone counterweight hangs under it).
- RIGHT, a stubby crooked stone post with a candle LANTERN on top and a bracket arm from which the
  live Current Game BOARD hangs on two chains (it sways when the gate wakes).
- BETWEEN them, a sagging timber lintel and truss carrying the town CREST: a carved wooden
  medallion with the Curl in gold under its own little shingled hood; a lantern hangs under the
  lintel over the threshold.
- TWO HINGED PLANK LEAVES of unequal height and width, iron strap hinges ending in Curls and a
  carved crescent window in each (lit from behind), on real pivots at the jambs; they open
  AWAY from the plaza.
- A worn flagstone threshold and two candle stands at its corners.

Warm, active centre (leaves, crescents, lanterns, candles, inner light); cool, moonlit outer
silhouette (tower, spire, stone). No portal veil, no swirl, no neon: walking through it is PLAY on
this server, never a teleport effect. No pumpkin orange.

Parts (each its own mesh and origin, so the code can move it):
  Frame    static: tower, post, lintel, crest, threshold, candle stands, chain   origin: base centre
  LeafL    the left leaf                                                         origin: its hinge
  LeafR    the right leaf                                                        origin: its hinge
  Bell     the belfry bell and headstock                                         origin: its axle
  Cog      the mechanism wheel on the tower                                      origin: its axle
  Board    the live board on its chains                                          origin: its hook
  Candles  every candle and lantern flame (the code tints it and turns it Neon)  origin: base centre

Built on the Crooked Suburb pass-2 atlas (CS_Kit2), already imported as CS_KitAtlas2: the import
uploads material-free meshes only. Units and axes as the kit: 1 BU = 1 stud, Z up, ground Z = 0,
origin at the base centre, front = -Y (the plaza side). Roblox model space = (-x, z, y).

Writes:
  art/blender/hub/HUB_Gate.blend                    (source, LFS)
  art/export/hub/HUB_Gate.fbx                       (with material; gitignored)
  art/export/hub/HUB_Gate_NoMat.fbx                 (THE IMPORT FILE: all seven parts, no material)
  art/renders/hub/hub_gate_*.png                    (review renders, LFS)
  docs/art/reference/hub/HubGate_DesignSheet.png    (design sheet, LFS)
  assets/hub/hub_gate.json                          (validation, parts, pivots, sockets, colliders)
  src/shared/Maps/Hub/HubGateRig.luau               (the same pivots and sockets for the code)
"""

import json
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
KIT = os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, KIT)
import validate_skin  # noqa: E402
import kit2_common as C  # noqa: E402
from build_kit import box, curl_points, cyl, deform, sphere, tube  # noqa: E402
from kit2_houses import half_disc, loft_spire, window  # noqa: E402
from kit2_world import lantern_cage, prism  # noqa: E402
from props_common import beam, curl, torus  # noqa: E402

NAME = "HUB_Gate"
BLEND = os.path.join(REPO, "art", "blender", "hub", NAME + ".blend")
EXPORT_DIR = os.path.join(REPO, "art", "export", "hub")
RENDER_DIR = os.path.join(REPO, "art", "renders", "hub")
SHEET_DIR = os.path.join(REPO, "docs", "art", "reference", "hub")
MANIFEST = os.path.join(REPO, "assets", "hub", "hub_gate.json")
RIG_LUAU = os.path.join(REPO, "src", "shared", "Maps", "Hub", "HubGateRig.luau")

BUDGET = 9000  # every part together (one hero asset; mobile-aware: well under the 20k mesh limit)

# The opening and its leaves (Blender space).
SILL = 0.4  # the threshold's top: the leaves stand on it
HINGE_L = -4.7  # the left leaf's hinge x
HINGE_R = 4.45  # the right leaf's hinge x
LEAF_L = {"width": 4.72, "hinge": 6.5, "meet": 8.35}  # heights above the sill
LEAF_R = {"width": 4.38, "hinge": 6.1, "meet": 7.85}
LEAF_T = 0.36

# The tower (left).
TOWER_X, TOWER_Y = -8.25, 0.6
TOWER_BASE = 3.0
TOWER_H = 12.0  # the plaster shaft
TOWER_LEAN = (-0.85, 0.3)
TOWER_HALF = 2.4
TOWER_TAPER = 0.86
BELFRY_Z = TOWER_BASE + TOWER_H + 0.2

# The post (right).
POST_X, POST_Y = 7.05, 0.4
POST_H = 9.0
POST_LEAN = 0.45

# The lintel.
LINTEL_X0, LINTEL_X1 = -6.0, 7.5
LINTEL_Z0, LINTEL_Z1 = 11.55, 11.05  # centre line at each end (it falls to the right)
LINTEL_SAG = 0.32
CREST_Z = 15.75
CREST_R = 2.0

BOARD_HOOK = (10.75, -0.25, 9.5)  # where the board's chains hang from the bracket arm
BOARD_SIZE = (3.6, 2.2)  # the live face (studs)

FLAMES = []  # (x, y, z, scale) of every flame, filled while building the frame


def kit_material():
    """M_CS_Kit2 from the existing atlas PNGs (loaded, never rewritten)."""
    images = []
    for name, srgb in (("CS_Kit2_Color", True), ("CS_Kit2_Roughness", False), ("CS_Kit2_Emissive", True)):
        img = bpy.data.images.load(os.path.join(C.TEX_DIR, name + ".png"))
        if not srgb:
            img.colorspace_settings.name = "Non-Color"
        images.append(img)
    return C.kit_material(*images)


def tower_at(z, x=0.0, y=0.0):
    """A point on the leaning, tapering tower at height z (x, y from its axis)."""
    t = min(max((z - TOWER_BASE) / TOWER_H, 0.0), 1.0)
    k = 1 - (1 - TOWER_TAPER) * t
    return (TOWER_X + x * k + TOWER_LEAN[0] * t, TOWER_Y + y * k + TOWER_LEAN[1] * t, z)


def tower_front(z):
    return tower_at(z, 0.0, -TOWER_HALF)[1]


def lintel_z(x):
    t = (x - LINTEL_X0) / (LINTEL_X1 - LINTEL_X0)
    return LINTEL_Z0 + (LINTEL_Z1 - LINTEL_Z0) * t - LINTEL_SAG * math.sin(math.pi * t)


def flame_at(x, y, z, s=1.0):
    FLAMES.append((x, y, z, s))


# ------------------------------------------------------------------------------------------------
# Frame
# ------------------------------------------------------------------------------------------------


def tower(a, rnd):
    # Stone foot with corner quoins.
    a.add(deform(box(5.7, 5.7, TOWER_BASE, bevel=0.12), taper=(0.95, 0.95)), "moss_stone", (TOWER_X, TOWER_Y, TOWER_BASE / 2), uv="face")
    for sx in (-1, 1):
        z = 0.3
        i = 0
        while z < TOWER_BASE - 0.2:
            w = 0.95 if i % 2 else 0.7
            a.add(box(w, w, 0.5, bevel=0.06), "bone_stone", (TOWER_X + sx * 2.65, TOWER_Y - 2.65, z), uv="face")
            z += 0.58
            i += 1
    # The plaster shaft: leans out to the left, twists a little, tapers.
    shaft = deform(box(TOWER_HALF * 2, TOWER_HALF * 2, TOWER_H, bevel=0.14), taper=(TOWER_TAPER, TOWER_TAPER), lean=TOWER_LEAN, twist=-4)
    a.add(shaft, "slate_siding", (TOWER_X, TOWER_Y, TOWER_BASE + TOWER_H / 2))
    # Timber bands and corner posts (half-timbered).
    for z in (TOWER_BASE + 0.2, TOWER_BASE + 5.2, TOWER_BASE + TOWER_H - 0.15):
        cx, cy, _ = tower_at(z)
        t = (z - TOWER_BASE) / TOWER_H
        w = TOWER_HALF * 2 * (1 - (1 - TOWER_TAPER) * t) + 0.3
        a.add(box(w, w, 0.42, bevel=0.05), "dark_wood", (cx, cy, z))
    for sx in (-1, 1):
        p0 = Vector(tower_at(TOWER_BASE, sx * (TOWER_HALF + 0.05), -(TOWER_HALF + 0.05)))
        p1 = Vector(tower_at(TOWER_BASE + TOWER_H, sx * (TOWER_HALF + 0.05), -(TOWER_HALF + 0.05)))
        a.add(beam(p0, p1, 0.36, 0.3), "dark_wood")
    # A shingled pent skirt halfway up (breaks the shaft like a storybook house storey).
    zs = TOWER_BASE + 5.55
    sx_, sy_, _ = tower_at(zs)
    w = TOWER_HALF * 2 * (1 - (1 - TOWER_TAPER) * 5.55 / TOWER_H)
    a.add(deform(box(w + 1.7, w + 1.7, 1.0), taper=(0.62, 0.62)), "teal_shingle", (sx_, sy_, zs + 0.35), (0, 0, -2))
    # Vertical studs on the upper front panel either side of the window.
    for x in (-1.25, 1.25):
        p0 = Vector(tower_at(TOWER_BASE + 6.3, x, -TOWER_HALF - 0.08))
        p1 = Vector(tower_at(TOWER_BASE + TOWER_H - 0.3, x, -TOWER_HALF - 0.08))
        a.add(beam(p0, p1, 0.24, 0.18), "dark_wood")
    # A crooked brace across the lower front panel.
    z0, z1 = TOWER_BASE + 0.4, TOWER_BASE + 5.0
    p0 = Vector(tower_at(z0, -TOWER_HALF + 0.3, -TOWER_HALF - 0.1))
    p1 = Vector(tower_at(z1, TOWER_HALF - 0.3, -TOWER_HALF - 0.1))
    a.add(beam(p0, p1, 0.3, 0.22), "dark_wood")
    # A lit arched window high on the front (the tower keeper is in).
    zw = TOWER_BASE + 8.6
    wx, wy, _ = tower_at(zw, 0.0, -TOWER_HALF)
    window(a, "arch", (wx, wy, 0), 0, zw, True, "aged_cream", None, 1.0)
    # The belfry: a floor, four leaning posts, arched heads, the bell's axle beam.
    bx, by, _ = tower_at(BELFRY_Z)
    half = TOWER_HALF * TOWER_TAPER
    a.add(box(half * 2 + 1.3, half * 2 + 1.3, 0.45, bevel=0.06), "dark_wood", (bx, by, BELFRY_Z))
    for sx in (-1, 1):  # the jetty's brackets
        a.add(beam(Vector((bx + sx * (half - 0.2), by - half - 0.1, BELFRY_Z - 1.3)), Vector((bx + sx * (half + 0.4), by - half - 0.45, BELFRY_Z - 0.15)), 0.24, 0.24), "dark_wood")
    for sx in (-1, 1):
        for sy in (-1, 1):
            post = deform(box(0.5, 0.5, 4.0, bevel=0.05), lean=(-0.2 * sx + TOWER_LEAN[0] * 0.15, -0.15 * sy))
            a.add(post, "dark_wood", (bx + sx * half, by + sy * half, BELFRY_Z + 2.2))
    for k in range(4):
        arch = [Vector((-half + 2 * half * t, 0, BELFRY_Z + 3.6 + 0.7 * math.sin(math.pi * t))) for t in [i / 8 for i in range(9)]]
        rot = k * 90
        off = Vector((0, -half, 0))
        o = Vector((off.x * math.cos(math.radians(rot)) - off.y * math.sin(math.radians(rot)), off.x * math.sin(math.radians(rot)) + off.y * math.cos(math.radians(rot)), 0))
        a.add(tube(arch, 0.24, 5), "dark_wood", (bx + o.x, by + o.y, 0), (0, 0, rot))
    a.add(box(half * 2 + 0.4, 0.34, 0.34), "dark_wood", (bx, by, BELFRY_Z + 3.7))
    # The crooked spire: lofted, twisting, leaning out over the street; a Curl and crescent vane.
    roof_z = BELFRY_Z + 4.15
    a.add(box(half * 2 + 1.3, half * 2 + 1.3, 0.35, bevel=0.05), "aged_cream", (bx, by, roof_z - 0.1))
    spire = loft_spire(3.7, 7.2, 6, 32, (-1.5, 0.5), tip=0.05, tiers=True)
    a.add(spire, "teal_shingle", (bx, by, roof_z), (0, 0, 45))
    tip = Vector((bx - 1.5, by + 0.5, roof_z + 7.8))
    a.add(cyl(0.07, 0.07, 2.0, 5), "charcoal_iron", (tip.x, tip.y, tip.z + 0.8))
    a.add(curl(0.7, 0.6, 0.12), "charcoal_iron", (tip.x, tip.y, tip.z + 0.2))
    a.add(half_disc(0.7, 0.12, 10), "old_gold", (tip.x, tip.y, tip.z + 2.5), (0, 205, 0))
    return (bx, by, BELFRY_Z + 3.7)


def mechanism(a):
    """The cog's chain to the left jamb and the counterweight under it (the cog itself turns)."""
    z = TOWER_BASE + 4.0
    cx, _cy, _ = tower_at(z, 0.55, 0.0)
    cy = tower_front(z) - 0.42
    cog = (cx, cy, z)
    # The chain over the cog's top to the jamb (it pulls the leaves), and down to the weight.
    links = []
    start = Vector((cx + 1.45, cy - 0.05, z + 0.55))
    end = Vector((HINGE_L - 0.55, -0.85, lintel_z(HINGE_L) - 0.9))
    for i in range(9):
        t = i / 8
        p = start.lerp(end, t)
        p.z -= 0.35 * math.sin(math.pi * t)  # it hangs a little
        links.append(p)
    a.add(tube(links, 0.07, 4), "charcoal_iron")
    drop = [Vector((cx - 1.5, cy - 0.05, z - 0.1 - 1.9 * i / 4)) for i in range(5)]
    a.add(tube(drop, 0.07, 4), "charcoal_iron")
    a.add(deform(box(0.9, 0.7, 0.85, bevel=0.1), taper=(0.8, 0.8)), "bone_stone", (cx - 1.5, cy - 0.05, z - 2.45), uv="face")
    a.add(torus(0.16, 0.04, 8, 4), "charcoal_iron", (cx - 1.5, cy - 0.05, z - 1.95), (90, 0, 0))
    return cog


def post(a):
    a.add(box(3.3, 3.3, 1.0, bevel=0.1), "bone_stone", (POST_X, POST_Y, 0.5), uv="face")
    shaft = deform(box(2.5, 2.5, POST_H, bevel=0.12), taper=(0.82, 0.82), lean=(POST_LEAN, 0.0), twist=5)
    a.add(shaft, "moss_stone", (POST_X, POST_Y, 1.0 + POST_H / 2), uv="face")
    top = 1.0 + POST_H
    tx = POST_X + POST_LEAN
    a.add(box(2.75, 2.75, 0.4, bevel=0.05), "bone_stone", (POST_X + POST_LEAN * 0.45, POST_Y, 5.0), (0, 0, 2.5), uv="face")
    a.add(curl(0.5, 0.42, 0.1), "old_gold", (POST_X + POST_LEAN * 0.6 - 0.3, POST_Y - 1.2, 6.4))
    a.add(box(3.0, 3.0, 0.5, bevel=0.08), "bone_stone", (tx, POST_Y, top + 0.25), uv="face")
    a.add(box(1.4, 1.4, 0.4, bevel=0.06), "dark_wood", (tx, POST_Y, top + 0.7))
    lantern_cage(a, tx, POST_Y, top + 1.45, "candle_glow", 1.25)
    flame_at(tx, POST_Y, top + 1.45, 1.1)
    # The bracket arm out to the right, braced by an iron Curl; the board hangs from its end.
    hx, hy, hz = BOARD_HOOK
    a.add(beam(Vector((tx + 0.9, hy, hz - 0.15)), Vector((hx + 0.55, hy, hz + 0.25)), 0.38, 0.34), "dark_wood")
    a.add(curl(0.9, 0.55, 0.09), "charcoal_iron", (tx + 1.05, hy, hz - 1.45), (0, 90, 0))
    a.add(curl(0.18, 0.2, 0.06), "charcoal_iron", (hx + 0.7, hy, hz + 0.3))


def lintel(a):
    # The main beam: a sagging, falling timber (a polygon in XZ, extruded through Y).
    n = 10
    top, bottom = [], []
    for i in range(n + 1):
        x = LINTEL_X0 + (LINTEL_X1 - LINTEL_X0) * i / n
        z = lintel_z(x)
        top.append((x, z + 0.68))
        bottom.append((x, z - 0.62))
    poly = bottom + list(reversed(top))
    a.add(prism(poly, -0.72, 0.72), "dark_wood", (0, 0, 0), (90, 0, 0), uv="face")
    # A bowed "eyebrow" timber rising from the jambs to the crest (a storybook arch, not a second
    # straight beam), with two short braces down to the lintel.
    uz = CREST_Z - CREST_R + 0.2
    inner, outer = [], []
    x0, x1 = LINTEL_X0 + 0.9, LINTEL_X1 - 1.9
    for i in range(13):
        t = i / 12
        x = x0 + (x1 - x0) * t
        base = lintel_z(x) + 0.55
        rise = (uz - base) * math.sin(math.pi * t) ** 0.8
        z = base + rise + 0.25 * math.sin(2 * math.pi * t)  # crooked: one shoulder higher
        inner.append((x, z))
        outer.append((x, z + 0.75 + 0.15 * math.sin(math.pi * t)))
    a.add(prism(inner + list(reversed(outer)), -0.5, 0.5), "dark_wood", (0, 0, 0), (90, 0, 0), uv="face")
    for x in (-3.4, 3.2):
        z0 = lintel_z(x) + 0.6
        a.add(beam(Vector((x, -0.05, z0)), Vector((x * 0.82, -0.05, z0 + 1.5)), 0.36, 0.5), "dark_wood")
    # Iron straps where the beams meet the jambs.
    for x in (LINTEL_X0 + 1.0, LINTEL_X1 - 1.6):
        a.add(box(0.9, 1.55, 0.18), "charcoal_iron", (x, 0.0, lintel_z(x) + 0.7))
    # Jamb posts on which the leaves hang, with hinge pintles.
    for x, w in ((HINGE_L - 0.48, 0.85), (HINGE_R + 0.5, 0.9)):
        z1 = lintel_z(x) - 0.4
        a.add(deform(box(w, 0.95, z1 - SILL, bevel=0.06), lean=(0.08 if x < 0 else -0.06, 0)), "dark_wood", (x, 0.0, SILL + (z1 - SILL) / 2))
    for hx, leaf in ((HINGE_L, LEAF_L), (HINGE_R, LEAF_R)):
        for zz in (SILL + 1.1, SILL + leaf["hinge"] - 1.0):
            a.add(cyl(0.11, 0.11, 0.6, 6), "charcoal_iron", (hx, 0.0, zz))
    # The town crest: a carved medallion with the Curl in gold, under its own crooked hood.
    a.add(cyl(CREST_R, CREST_R, 0.7, 20), "dark_wood", (0.0, 0.05, CREST_Z), (90, 0, 0))
    a.add(torus(CREST_R - 0.05, 0.16, 20, 5), "old_gold", (0.0, -0.32, CREST_Z), (90, 0, 0))
    # The hero Curl at full density (the prop-density helper reads angular this big).
    pts = curl_points(0.001, 1.15, 1.35, 20)
    a.add(tube(pts, [0.22 * (1 - 0.5 * i / (len(pts) - 1)) for i in range(len(pts))], 5), "old_gold", (-0.45, -0.42, CREST_Z - 0.25))
    a.add(sphere(0.2, 8, 6), "old_gold", (0.38, -0.45, CREST_Z - 0.15))
    hood_z = CREST_Z + CREST_R + 0.3
    for x in (-2.2, 2.2):
        a.add(box(0.28, 0.28, hood_z - CREST_Z + 0.2), "dark_wood", (x, 0.15, (hood_z + CREST_Z) / 2 - 0.1))
    # The hood: a steep, crooked little shingled gable whose pointed end faces the plaza (a
    # birdhouse roof over the crest: a triangle from the front, never a flat lid).
    hd, rise, th = 3.1, 2.5, 0.45
    profile = [(-hd, -0.3), (0.0, rise), (hd, -0.3), (hd - th, -0.45), (0.0, rise - th * 1.3), (-hd + th, -0.45)]
    roof = prism(profile, -1.45, 1.45)
    bmesh.ops.rotate(roof, verts=roof.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-6), 3, "Z"))
    a.add(roof, "ink_shingle", (0.15, 0.15, hood_z + 0.1), (90, 0, 0))
    gable = prism([(-hd + 0.55, -0.3), (0.0, rise - 0.75), (hd - 0.55, -0.3)], -1.0, 1.0)
    bmesh.ops.rotate(gable, verts=gable.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-6), 3, "Z"))
    a.add(gable, "plum_trim", (0.15, 0.15, hood_z + 0.1), (90, 0, 0))
    for sx in (-1, 1):
        a.add(curl(0.3, 0.3, 0.08), "charcoal_iron", (0.15 + sx * 2.95, -1.35, hood_z - 0.35 - sx * 0.3), (180, 0, 0) if sx > 0 else (0, 180, 0))
    # The lantern hanging under the lintel over the threshold.
    lx = -0.35
    lz = lintel_z(lx) - 0.62
    a.add(cyl(0.04, 0.04, 0.8, 4), "charcoal_iron", (lx, -0.55, lz - 0.4))
    lantern_cage(a, lx, -0.55, lz - 1.25, "candle_glow", 0.9)
    flame_at(lx, -0.55, lz - 1.25, 0.85)


def threshold(a, rnd):
    a.add(box(10.4, 3.4, SILL, bevel=0.06), "cobble_warm", (0.0, -0.35, SILL / 2), uv="face")
    for i in range(5):  # worn flagstones set into the sill, never in a straight row
        x = -4.0 + i * 2.0 + rnd.uniform(-0.2, 0.2)
        a.add(box(1.8, 1.4, 0.08, bevel=0.03), "bone_stone", (x, -1.2 + rnd.uniform(-0.15, 0.15), SILL + 0.02), (0, 0, rnd.uniform(-6, 6)), uv="face")
    a.add(box(8.8, 1.3, 0.22, bevel=0.05), "bone_stone", (0.25, -2.55, 0.11), (0, 0, 1.8), uv="face")
    a.add(box(9.6, 1.4, 0.3, bevel=0.05), "curb_stone", (0.0, 1.95, 0.15), uv="face")
    # Candle stands at the threshold's front corners: iron stems, a dish, a fat candle.
    for x, h in ((-5.35, 2.0), (5.15, 1.7)):
        y = -2.55
        a.add(cyl(0.32, 0.4, 0.2, 6), "charcoal_iron", (x, y, 0.1))
        a.add(cyl(0.06, 0.06, h, 5), "charcoal_iron", (x, y, 0.2 + h / 2))
        a.add(cyl(0.38, 0.22, 0.14, 8), "charcoal_iron", (x, y, 0.27 + h))
        a.add(cyl(0.2, 0.18, 0.62, 8), "aged_cream", (x, y, 0.6 + h))
        flame_at(x, y, 1.08 + h, 0.75)


def frame_asset():
    rnd = random.Random(2610)
    a = C.Asset("Frame", budget=BUDGET)
    bell = tower(a, rnd)
    cog = mechanism(a)
    post(a)
    lintel(a)
    threshold(a, rnd)
    return a, bell, cog


# ------------------------------------------------------------------------------------------------
# Moving parts (each built around its own origin)
# ------------------------------------------------------------------------------------------------


def leaf_asset(name, side, spec, rnd):
    """A plank leaf hinged at x = 0 that spans side * x. Its crooked top rises toward the middle."""
    a = C.Asset(name, budget=BUDGET)
    a.pivot = "hinge"
    width, h0, h1 = spec["width"], spec["hinge"], spec["meet"]
    n, gap = 4, 0.05
    pw = (width - gap * (n - 1)) / n
    for i in range(n):
        x0 = i * (pw + gap)
        x1 = x0 + pw
        z0 = h0 + (h1 - h0) * (x0 / width) + rnd.uniform(-0.14, 0.1)
        z1 = h0 + (h1 - h0) * (x1 / width) + rnd.uniform(-0.1, 0.14)
        poly = [(side * x0, 0.0), (side * x1, 0.0), (side * x1, z1), (side * x0, z0)]
        if side < 0:
            poly = list(reversed(poly))
        swatch = "crate_wood" if i % 2 == 0 else "barrel_wood"
        a.add(prism(poly, -LEAF_T / 2, LEAF_T / 2), swatch, (0, 0, SILL + 0.06), (90, 0, 0), uv="face")
    # Battens and a brace on the back (the side that faces into the town).
    for z in (1.2, h0 - 1.2):
        a.add(box(width - 0.3, 0.16, 0.42, bevel=0.03), "dark_wood", (side * width / 2, LEAF_T / 2 + 0.08, SILL + z))
    p0 = Vector((side * 0.35, LEAF_T / 2 + 0.08, SILL + 1.4))
    p1 = Vector((side * (width - 0.4), LEAF_T / 2 + 0.08, SILL + h0 - 1.4))
    a.add(beam(p0, p1, 0.36, 0.14), "dark_wood")
    # Iron strap hinges on the front, each ending in a Curl.
    for z in (1.1, h0 - 1.0):
        length = width * 0.72
        a.add(box(length, 0.1, 0.26), "charcoal_iron", (side * length / 2, -LEAF_T / 2 - 0.05, SILL + z))
        a.add(curl(0.001, 0.3, 0.08, turns=1.1, sides=4), "charcoal_iron", (side * (length - 0.05), -LEAF_T / 2 - 0.1, SILL + z + 0.05), (0, 0, 0 if side > 0 else 180))
        a.add(cyl(0.16, 0.16, 0.5, 6), "charcoal_iron", (0.0, 0.0, SILL + z))
    # The carved crescent window, lit from behind (it shows on both faces).
    cx = side * width * 0.6
    cz = SILL + h0 + (h1 - h0) * 0.6 - 1.55
    a.add(half_disc(0.62, LEAF_T + 0.08, 10), "candle_glow", (cx, 0.0, cz), (0, -24 * side, 0))
    a.add(half_disc(0.46, LEAF_T + 0.12, 10), "crate_wood", (cx - side * 0.18, 0.0, cz + 0.16), (0, -24 * side, 0))
    # The left leaf carries the knocker ring; the right one a crooked iron handle.
    if side > 0:
        a.add(torus(0.34, 0.06, 12, 4), "old_gold", (side * (width - 0.75), -LEAF_T / 2 - 0.14, SILL + 3.6), (90, 0, 0))
        a.add(sphere(0.14, 6, 4), "old_gold", (side * (width - 0.75), -LEAF_T / 2 - 0.12, SILL + 3.95))
    else:
        a.add(box(0.12, 0.14, 1.3), "charcoal_iron", (side * (width - 0.65), -LEAF_T / 2 - 0.2, SILL + 3.7), (0, 8, 0))
    return a


def bell_asset():
    a = C.Asset("Bell", budget=BUDGET)
    a.pivot = "axle"
    a.add(box(1.7, 0.42, 0.42, bevel=0.04), "dark_wood", (0, 0, -0.05))
    a.add(cyl(0.06, 0.06, 0.4, 4), "charcoal_iron", (0, 0, -0.35))
    a.add(sphere(0.55, 12, 6), "bell_bronze", (0, 0, -0.62))
    a.add(cyl(1.08, 0.56, 1.35, 14), "bell_bronze", (0, 0, -1.3))
    a.add(cyl(1.16, 1.16, 0.16, 14), "bell_bronze", (0, 0, -1.98))
    a.add(cyl(0.05, 0.05, 1.2, 4), "charcoal_iron", (0, 0, -1.6))
    a.add(sphere(0.2, 8, 5), "charcoal_iron", (0, 0, -2.15))
    return a


def cog_asset():
    """A chunky wooden cog facing the plaza (it turns about the front-back axis)."""
    a = C.Asset("Cog", budget=BUDGET)
    a.pivot = "axle"
    r = 1.45
    a.add(cyl(r, r, 0.34, 14), "barrel_wood", (0, 0, 0), (90, 0, 0), uv="face")
    for i in range(10):
        ang = math.tau * i / 10
        a.add(box(0.44, 0.36, 0.42), "dark_wood", (math.cos(ang) * (r + 0.16), 0.0, math.sin(ang) * (r + 0.16)), (0, -math.degrees(ang), 0))
    for k in range(3):
        a.add(box(r * 1.7, 0.12, 0.2), "dark_wood", (0, -0.2, 0), (0, k * 60 + 10, 0))
    a.add(cyl(0.38, 0.38, 0.6, 10), "old_gold", (0, -0.05, 0), (90, 0, 0))
    a.add(curl(0.001, 0.26, 0.06, turns=1.2, sides=4), "charcoal_iron", (-0.12, -0.38, -0.05))
    return a


def board_asset():
    """The live Current Game board on two chains from its hook (the code adds the SurfaceGui)."""
    a = C.Asset("Board", budget=BUDGET)
    a.pivot = "hook"
    w, h = BOARD_SIZE
    cz = -1.0 - h / 2 - 0.25
    for sx in (-1, 1):
        a.add(cyl(0.05, 0.05, 1.05, 4), "charcoal_iron", (sx * (w / 2 - 0.2), 0, -0.52), (0, sx * -9, 0))
    a.add(cyl(0.1, 0.1, w + 0.9, 6), "charcoal_iron", (0, 0, 0.0), (0, 90, 0))
    a.add(deform(box(w + 0.55, 0.3, h + 0.5, bevel=0.07), taper=(0.96, 1.0)), "dark_wood", (0, 0.04, cz))
    a.add(box(w, 0.1, h), "sign_teal", (0, -0.13, cz))
    a.add(box(w + 0.75, 0.34, 0.2, bevel=0.03), "dark_wood", (0, 0.0, cz + h / 2 + 0.3), (0, 2.0, 0))
    for sx in (-1, 1):
        a.add(curl(0.001, 0.22, 0.05, turns=1.1, sides=4), "old_gold", (sx * (w / 2 + 0.05), -0.2, cz - h / 2 - 0.05), (0, 0, 0 if sx > 0 else 180))
    a.board_face = (0.0, -0.19, cz)
    return a


def candles_asset():
    a = C.Asset("Candles", budget=BUDGET)
    a.pivot = "flames"
    for x, y, z, s in FLAMES:
        a.add(cyl(0.13 * s, 0.015, 0.42 * s, 6), "candle_glow", (x, y, z + 0.12 * s))
        a.add(sphere(0.13 * s, 6, 4), "candle_glow", (x, y, z - 0.02))
    return a


# ------------------------------------------------------------------------------------------------
# Build, validate, export
# ------------------------------------------------------------------------------------------------


def rl(v):
    return list(C.roblox_local(*v))


def build_all(mat):
    rnd = random.Random(1014)
    frame, bell_at, cog_at = frame_asset()
    parts = [
        (frame, (0.0, 0.0, 0.0), "static"),
        (leaf_asset("LeafL", 1, LEAF_L, rnd), (HINGE_L, 0.0, 0.0), "hinge"),
        (leaf_asset("LeafR", -1, LEAF_R, rnd), (HINGE_R, 0.0, 0.0), "hinge"),
        (bell_asset(), bell_at, "bell"),
        (cog_asset(), cog_at, "cog"),
        (board_asset(), BOARD_HOOK, "board"),
        (candles_asset(), (0.0, 0.0, 0.0), "flames"),
    ]
    objects, report, total = {}, {}, 0
    for asset, offset, kind in parts:
        bmesh.ops.triangulate(asset.bm, faces=asset.bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
        obj = C.finalize(asset, mat)
        obj.location = offset
        entry = C.validate(obj, asset, validate_skin.inward_islands)
        objects[asset.name] = obj
        report[asset.name] = {
            "kind": kind,
            "triangles": entry["triangles"],
            "originFromPivot": rl(offset),
            "sizeStuds": entry["sizeStuds"],
            "nonManifoldEdges": entry["nonManifoldEdges"],
            "exposedInwardIslands": entry["exposedInwardIslands"],
            "problems": [p for p in entry["problems"] if not p.startswith("base at z")],
        }
        total += entry["triangles"]
        print(f"GATE PART {asset.name}: {entry['triangles']} tris {report[asset.name]['problems']}")
    board_face = Vector(BOARD_HOOK) + Vector(parts[5][0].board_face)
    return objects, report, total, bell_at, cog_at, board_face


def export(objects, filename, with_material, mat):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    objs = list(objects.values())
    if not with_material:
        for o in objs:
            o.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(EXPORT_DIR, filename), use_selection=True, object_types={"MESH"}, **C.FBX_SETTINGS)
    if not with_material:
        for o in objs:
            o.data.materials.append(mat)


# ------------------------------------------------------------------------------------------------
# Poses, renders and the design sheet
# ------------------------------------------------------------------------------------------------


def pose(objects, leaf_deg=0.0, bell_deg=0.0, board_deg=0.0):
    objects["LeafL"].rotation_euler = (0, 0, math.radians(leaf_deg))
    objects["LeafR"].rotation_euler = (0, 0, math.radians(-leaf_deg * 0.96))
    objects["Bell"].rotation_euler = (math.radians(bell_deg), 0, 0)
    objects["Cog"].rotation_euler = (0, math.radians(leaf_deg * 2.4), 0)
    objects["Board"].rotation_euler = (math.radians(board_deg), 0, 0)


def flame_material(name, strength):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (1.0, 0.62, 0.25, 1)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.66, 0.3, 1)
    bsdf.inputs["Emission Strength"].default_value = strength
    return m


def gate_lights(offset, level):
    """The runtime lights, roughly: the inner light behind the leaves, lantern and candle glows."""
    made = []
    ox, oy, oz = offset
    for at, energy in (((0.0, 2.2, 5.5), 1500), ((-0.35, -0.9, 9.4), 260), ((7.5, -0.6, 11.4), 220), ((-5.35, -2.9, 3.2), 70), ((5.15, -2.9, 2.9), 70)):
        if energy * level > 1:
            made.append(C.warm_light((at[0] + ox, at[1] + oy, at[2] + oz), energy * level))
    return made


def render_reviews(objects):
    C.RENDER_DIR = RENDER_DIR
    C.setup_render_scene()
    lights = gate_lights((0, 0, 0), 1.0)
    pose(objects, 26.0)
    C.render("hub_gate_front", (0.0, -56.0, 9.0), (0.0, 0.0, 13.5), lens=32)
    C.render("hub_gate_three_quarter", (26.0, -34.0, 11.0), (0.0, 0.0, 12.5), lens=33)
    C.render("hub_gate_player_eye", (3.5, -15.0, 4.6), (0.0, 0.0, 7.5), lens=24)
    pose(objects, 100.0, 9.0, 4.0)
    C.render("hub_gate_open", (-6.0, -30.0, 8.0), (0.5, 0.0, 9.0), lens=35)
    pose(objects, 0.0)
    C.render("hub_gate_back", (-10.0, 30.0, 9.0), (0.0, 0.0, 9.0), lens=35)
    for light in lights:
        bpy.data.objects.remove(light)


def label(text, at, size, color):
    curve = bpy.data.curves.new("Label_" + text, "FONT")
    curve.body = text
    curve.size = size
    curve.align_x = "CENTER"
    obj = bpy.data.objects.new("Label_" + text, curve)
    obj.location = at
    obj.rotation_euler = (math.radians(90), 0, 0)
    m = bpy.data.materials.new("M_Label")
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.0
    curve.materials.append(m)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def copy_gate(objects, offset, rot_z=0.0):
    """A posed copy of every part at `offset` (the copies share the mesh data)."""
    made = {}
    for name, obj in objects.items():
        dup = obj.copy()
        dup.data = obj.data
        bpy.context.scene.collection.objects.link(dup)
        made[name] = dup
    for name, dup in made.items():
        local = Vector(objects[name].location)
        if rot_z:
            c, s = math.cos(math.radians(rot_z)), math.sin(math.radians(rot_z))
            local = Vector((local.x * c - local.y * s, local.x * s + local.y * c, local.z))
        dup.location = Vector(offset) + local
    return made


def ortho_render(name, centre, scale, size, out_dir):
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("Cam_" + name)
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = scale
    cam_data.clip_end = 500
    cam = bpy.data.objects.new("Cam_" + name, cam_data)
    cam.location = (centre[0], -120.0, centre[1])
    cam.rotation_euler = (math.radians(90), 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = size
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, name + ".png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
    return path


def design_sheet(objects, mat):
    """Top row: silhouettes (closed, open, side depth). Bottom row: the lit states."""
    tmp = os.path.join(EXPORT_DIR, "sheet_tmp")
    world = bpy.context.scene.world
    bg = world.node_tree.nodes.get("Background")
    for o in objects.values():
        o.hide_render = True
    # Row 1: silhouettes against a moonlit sky.
    sil = bpy.data.materials.new("M_Silhouette")
    sil.use_nodes = True
    bsdf = next(n for n in sil.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.01, 0.008, 0.015, 1)
    bsdf.inputs["Roughness"].default_value = 1
    row1 = []
    for i, (title, leaf, rot) in enumerate((("CLOSED", 0.0, 0.0), ("OPEN", 100.0, 0.0), ("SIDE / DEPTH", 0.0, -90.0))):
        offset = (-34.0 + i * 34.0, 0.0, 0.0)
        pose(objects, leaf)
        copies = copy_gate(objects, offset, rot)
        for name, dup in copies.items():
            dup.rotation_euler = objects[name].rotation_euler.copy()
            if rot:
                dup.rotation_euler.z += math.radians(rot)
            dup.hide_render = False
            dup.data = dup.data.copy()
            dup.data.materials.clear()
            dup.data.materials.append(sil)
        row1.extend(copies.values())
        row1.append(label(title, (offset[0], -6.0, -3.2), 1.6, (0.06, 0.05, 0.09)))
    row1.append(label("HUB GATE v2  -  silhouette", (0.0, -6.0, 31.6), 2.0, (0.06, 0.05, 0.09)))
    bg.inputs["Color"].default_value = (0.36, 0.31, 0.47, 1)
    top = ortho_render("sheet_row1", (0.0, 14.5), 104.0, (1600, 600), tmp)
    for o in row1:
        bpy.data.objects.remove(o)
    # Row 2: the lit states (candles and inner light wake as the round comes for you).
    bg.inputs["Color"].default_value = (0.03, 0.028, 0.06, 1)
    row2 = []
    states = (
        ("IDLE / RESTING", 0.0, 0.0, 0.3, 0.25),
        ("GAME AVAILABLE", 26.0, 0.0, 6.0, 0.7),
        ("QUEUED / READY", 100.0, 10.0, 14.0, 1.25),
    )
    for i, (title, leaf, bell, flame, level) in enumerate(states):
        offset = (-34.0 + i * 34.0, 0.0, 0.0)
        pose(objects, leaf, bell, bell * 0.4)
        copies = copy_gate(objects, offset)
        fm = flame_material("M_Flame_%d" % i, flame)
        for name, dup in copies.items():
            dup.rotation_euler = objects[name].rotation_euler.copy()
            dup.hide_render = False
            if name == "Candles":
                dup.data = dup.data.copy()
                dup.data.materials.clear()
                dup.data.materials.append(fm)
        row2.extend(copies.values())
        row2.extend(gate_lights(offset, level))
        row2.append(label(title, (offset[0], -6.0, -3.2), 1.6, (0.95, 0.86, 0.7)))
    bottom = ortho_render("sheet_row2", (0.0, 14.5), 104.0, (1600, 600), tmp)
    for o in row2:
        bpy.data.objects.remove(o)
    for o in objects.values():
        o.hide_render = False
    pose(objects, 0.0)
    # Stitch the rows (Blender loads the PNGs; numpy stacks them; Blender saves the sheet).
    imgs = [bpy.data.images.load(p) for p in (top, bottom)]
    arrays = [np.array(img.pixels[:], dtype=np.float32).reshape(600, 1600, 4) for img in imgs]
    sheet = np.concatenate([arrays[1], arrays[0]], axis=0)  # Blender rows run bottom-up
    out = bpy.data.images.new("HubGate_DesignSheet", 1600, 1200, alpha=False)
    out.pixels = sheet.ravel()
    os.makedirs(SHEET_DIR, exist_ok=True)
    out.filepath_raw = os.path.join(SHEET_DIR, "HubGate_DesignSheet.png")
    out.file_format = "PNG"
    out.save()


# ------------------------------------------------------------------------------------------------
# Manifest and the code's rig module
# ------------------------------------------------------------------------------------------------


def num(v):
    v = round(float(v), 3)
    if v == 0:
        v = 0.0
    text = f"{v:.3f}".rstrip("0").rstrip(".")
    return "0" if text in ("-0", "") else text


def vec(v):
    return "{ " + ", ".join(num(c) for c in v) + " }"


def write_rig(rig):
    lines = [
        "--!strict",
        "-- GENERATED by tools/blender/hub/build_hub_gate.py from the Blender model; do not edit by hand.",
        "-- The Hub Gate's moving parts, pivots and sockets in Roblox model space (studs, from the",
        "-- model's pivot at the base centre of the threshold; the model's front, the plaza side, is",
        "-- local -Z). Maps/HubPlaza adds the attachments from it when it places ServerStorage.HubKit's",
        "-- HUB_Gate; Presentation/Cinematic/HubGatePresentation turns the parts about them. Pure data.",
        "",
        "local HubGateRig = {}",
        "",
        'HubGateRig.MODEL = "HUB_Gate"',
        "",
        "-- Every MeshPart the import must carry (by these names).",
        "HubGateRig.PARTS = table.freeze({ " + ", ".join('"%s"' % p for p in rig["parts"]) + " })",
        "",
        "-- Attachment name -> the part that carries it and its position from the model pivot.",
        "HubGateRig.PIVOTS = table.freeze({",
    ]
    for name, entry in rig["pivots"].items():
        lines.append('\t%s = table.freeze({ part = "%s", at = %s }),' % (name, entry["part"], vec(entry["at"])))
    lines += [
        "})",
        "",
        "-- Socket name -> position from the model pivot (lights and the live board's face).",
        "HubGateRig.SOCKETS = table.freeze({",
    ]
    for name, at in rig["sockets"].items():
        lines.append("\t%s = %s," % (name, vec(at)))
    lines += [
        "})",
        "",
        "-- The live board's face (studs) and the leaves' opening angles' natural limit (degrees).",
        "HubGateRig.BOARD_FACE = %s" % vec(rig["boardFace"]),
        "HubGateRig.LEAF_LIMIT = %s" % num(rig["leafLimit"]),
        "",
        "-- Invisible colliders (Roblox model space centre and size); the meshes never collide.",
        "HubGateRig.COLLIDERS = table.freeze({",
    ]
    for c in rig["colliders"]:
        lines.append('\ttable.freeze({ name = "%s", centre = %s, size = %s }),' % (c["name"], vec(c["centre"]), vec(c["size"])))
    lines += ["})", "", "return table.freeze(HubGateRig)", ""]
    os.makedirs(os.path.dirname(RIG_LUAU), exist_ok=True)
    with open(RIG_LUAU, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))


def main():
    if not bpy.app.background:
        raise SystemExit("build_hub_gate.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    mat = kit_material()
    objects, report, total, bell_at, cog_at, board_face = build_all(mat)
    problems = []
    if total > BUDGET:
        problems.append(f"{total} tris over the {BUDGET} budget")
    for name, entry in report.items():
        problems += [f"{name}: {p}" for p in entry["problems"]]
    result = "PASS" if not problems else "FAIL"
    print(f"GATE TOTAL {total} tris (budget {BUDGET}) {result} {problems}")
    export(objects, NAME + ".fbx", True, mat)
    export(objects, NAME + "_NoMat.fbx", False, mat)

    sockets = {
        "PortalCentre": rl((0.0, -0.6, 4.5)),  # the PLAY prompt, in front of the leaves
        "GateLight": rl((0.0, 2.2, 5.5)),  # the inner light, behind the leaves (into the town)
        "LanternLight": rl((-0.35, -0.55, lintel_z(-0.35) - 1.87)),
        "PostLight": rl((POST_X + POST_LEAN, POST_Y, 1.0 + POST_H + 1.45)),
        "BoardFace": rl(tuple(board_face)),
    }
    rig = {
        "parts": list(objects.keys()),
        "pivots": {
            "HingeL": {"part": "LeafL", "at": rl((HINGE_L, 0.0, 0.0))},
            "HingeR": {"part": "LeafR", "at": rl((HINGE_R, 0.0, 0.0))},
            "BellAxle": {"part": "Bell", "at": rl(bell_at)},
            "CogAxle": {"part": "Cog", "at": rl(cog_at)},
            "BoardHook": {"part": "Board", "at": rl(BOARD_HOOK)},
        },
        "sockets": sockets,
        "boardFace": list(BOARD_SIZE),
        "leafLimit": 105,
        "colliders": [
            {"name": "Tower", "centre": rl((TOWER_X - 0.3, TOWER_Y, 7.5)), "size": [5.8, 15.0, 5.8]},
            {"name": "Post", "centre": rl((POST_X + 0.2, POST_Y, 5.3)), "size": [3.3, 10.6, 3.3]},
            {"name": "JambL", "centre": rl((HINGE_L - 0.48, 0.0, 6.0)), "size": [0.9, 11.2, 1.0]},
            {"name": "JambR", "centre": rl((HINGE_R + 0.5, 0.0, 5.8)), "size": [0.9, 10.8, 1.0]},
            {"name": "Sill", "centre": rl((0.0, -0.35, SILL / 2)), "size": [10.4, SILL, 3.4]},
        ],
    }
    write_rig(rig)

    render_reviews(objects)
    design_sheet(objects, mat)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "RenderGround":
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(
            {
                "asset": NAME,
                "version": 2,
                "role": "The Hub's Gate (Current Game entrance); replaces TEMP_GateStandIn in Maps/HubPlaza",
                "source": os.path.relpath(BLEND, REPO).replace("\\", "/"),
                "builder": "tools/blender/hub/build_hub_gate.py",
                "importFile": "art/export/hub/" + NAME + "_NoMat.fbx",
                "material": "M_CS_Kit2: the imported CS_KitAtlas2 SurfaceAppearance on every part except Candles (nothing new to upload)",
                "imported": False,
                "contract": {
                    "container": "ServerStorage.HubKit (assets/hub/kit/, default.project.json)",
                    "model": NAME,
                    "parts": list(objects.keys()),
                    "note": "Import the FBX with 'Set Pivot to Scene Origin'; name the Model HUB_Gate and keep the "
                    "seven MeshPart names. Every part except Candles gets a copy of the kit's CS_KitAtlas2 "
                    "SurfaceAppearance; Candles stays plain (the code tints it). No attachments are needed: "
                    "Maps/HubPlaza adds them from Shared/Maps/Hub/HubGateRig (generated with this file).",
                },
                "axes": "Roblox model space from the pivot (threshold base centre): X, Y up, Z; the front (plaza side) is -Z",
                "triangles": total,
                "budget": BUDGET,
                "result": result,
                "problems": problems,
                "parts": report,
                "rig": rig,
            },
            fh,
            indent=2,
        )
        fh.write("\n")
    print(f"GATE DONE {result}")


if __name__ == "__main__":
    main()
