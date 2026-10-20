"""Last Train kit: shared atlas, paths and geometry helpers.

Reuses the Crooked Suburb pass-2 machinery (tools/blender/environment/crooked_suburb/kit2_common.py:
the swatch atlas, the Asset container with its painted-gradient UV modes, finalize, validate, FBX
export and the night review render) and points it at the Last Train palette, folders and manifest,
so both maps share one pipeline and one visual language (Crooked & Candlelit: painted wood, old
iron, plum and teal moonlight, warm lamps). Background Blender only.

Units and axes as the Crooked kit: 1 BU = 1 stud, Z up, ground at Z = 0, origin at the base centre,
front = -Y. The Roblox importer maps Blender (x, y, z) to Roblox (-x, z, y); the same mapping places
a whole map: Blender world (bx, by, bz) = (-X, Z, Y) of Roblox, and a Roblox yaw of t degrees is a
Blender rotation of t degrees about Z.
"""

import math
import os
import random
import sys

import bmesh
import bpy  # noqa: F401
from mathutils import Vector  # noqa: F401

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
CS_DIR = os.path.join(HERE, "..", "crooked_suburb")
for p in (CS_DIR, os.path.join(REPO, "tools", "blender")):
    if p not in sys.path:
        sys.path.insert(0, p)

import kit2_common as C  # noqa: E402
from build_kit import blob, box, curl, cyl, deform, sphere, tube  # noqa: E402,F401
from kit2_common import Asset as _Asset  # noqa: E402
from kit2_houses import join  # noqa: E402,F401
from kit2_world import prism  # noqa: E402,F401

KIT = "last_train"
BLEND = os.path.join(REPO, "art", "blender", "environment", KIT, "LT_Kit.blend")
TEX_DIR = os.path.join(REPO, "art", "textures", "environment", KIT)
EXPORT_DIR = os.path.join(REPO, "art", "export", "environment", KIT)
RENDER_DIR = os.path.join(REPO, "art", "renders", "environment", KIT)
REVIEW_DIR = os.path.join(REPO, "docs", "art", "last_train", "review")
MANIFEST = os.path.join(REPO, "assets", "environment", KIT, "manifest.json")

# (name, bottom RGB, top RGB, roughness, emissive mask (low, high) or None).
# Plum / teal moonlight, painted wood, old iron, warm lamps. Orange is reserved for the objective:
# lamps are candle-yellow, team marks are moon silver and bone cream (never saturated colours).
SWATCHES = [
    # painted wood
    ("wood_plum", (50, 34, 62), (108, 80, 124), 0.62, None),
    ("wood_teal", (30, 56, 62), (78, 114, 114), 0.62, None),
    ("wood_cream", (122, 106, 86), (184, 166, 136), 0.66, None),  # 2026-10-20: was (140,124,104)-(222,206,176) r0.55, which clipped to white under the lantern pools
    ("wood_dark", (38, 28, 30), (90, 68, 60), 0.68, None),
    ("wood_ochre", (88, 66, 36), (166, 130, 74), 0.66, None),
    ("wood_moss", (40, 56, 48), (98, 124, 100), 0.66, None),
    ("wood_slate", (36, 44, 60), (88, 104, 128), 0.62, None),
    ("plank_worn", (64, 52, 46), (128, 108, 92), 0.78, None),
    # old iron and metal
    ("iron_black", (24, 22, 32), (70, 64, 84), 0.42, None),
    ("iron_rust", (62, 36, 30), (120, 72, 52), 0.7, None),
    ("iron_blue", (34, 42, 62), (86, 100, 130), 0.4, None),
    ("steel_pale", (84, 88, 100), (170, 176, 188), 0.38, None),
    ("brass_old", (92, 72, 42), (176, 144, 86), 0.42, None),
    ("copper_green", (40, 74, 70), (92, 140, 126), 0.5, None),
    # masonry and roofs
    ("brick_plum", (70, 40, 44), (132, 82, 80), 0.8, None),
    ("brick_dark", (44, 30, 36), (92, 66, 68), 0.82, None),
    ("stone_grey", (62, 64, 68), (128, 130, 132), 0.76, None),
    ("stone_pale", (124, 120, 112), (204, 198, 182), 0.68, None),
    ("slate_roof", (40, 40, 54), (92, 92, 112), 0.6, None),
    ("tar_roof", (22, 20, 28), (56, 52, 66), 0.7, None),
    ("teal_shingle", (24, 40, 48), (56, 92, 96), 0.55, None),
    ("plum_shingle", (36, 26, 46), (78, 58, 96), 0.55, None),
    # ground
    ("ballast", (60, 58, 62), (122, 118, 120), 0.9, None),
    ("ballast_dark", (30, 28, 34), (66, 62, 72), 0.9, None),
    ("cinder", (36, 32, 36), (84, 76, 78), 0.9, None),
    ("dirt_path", (48, 36, 32), (104, 82, 64), 0.9, None),
    ("grass_dark", (22, 34, 30), (52, 74, 58), 0.85, None),
    ("grass_moss", (34, 52, 40), (78, 108, 78), 0.82, None),
    ("cobble_violet", (52, 48, 62), (104, 98, 116), 0.8, None),
    ("coal_black", (14, 14, 20), (44, 42, 54), 0.55, None),
    ("coal_sheen", (30, 32, 44), (96, 100, 124), 0.3, None),
    ("far_hills", (12, 12, 22), (34, 32, 52), 0.9, None),
    ("moss_foliage", (24, 44, 40), (70, 104, 82), 0.7, None),
    ("dead_foliage", (46, 44, 34), (98, 96, 70), 0.8, None),
    # engine and carriages
    ("engine_teal", (26, 58, 64), (70, 124, 122), 0.5, None),
    ("engine_plum", (60, 30, 56), (122, 70, 108), 0.5, None),
    ("boiler_green", (32, 52, 46), (80, 118, 98), 0.45, None),
    ("canvas", (130, 114, 96), (214, 198, 170), 0.7, None),
    ("burlap", (96, 76, 52), (170, 144, 104), 0.85, None),
    # light and glass
    ("lamp_glow", (214, 128, 52), (255, 196, 112), 0.3, (0.55, 0.8)),
    ("window_glow", (170, 92, 40), (226, 150, 80), 0.35, (0.22, 0.34)),
    ("paper_glow", (200, 110, 60), (255, 180, 110), 0.4, (0.45, 0.65)),
    ("dark_glass", (18, 16, 30), (48, 44, 70), 0.2, None),
    ("signal_glow", (150, 190, 170), (214, 240, 214), 0.3, (0.4, 0.6)),
    # team marks: Moon (team 1) and Bone (team 2). Never orange, red, magenta, yellow or cyan.
    ("moon_silver", (96, 110, 150), (182, 196, 226), 0.5, None),
    ("moon_deep", (40, 50, 96), (88, 104, 162), 0.55, None),
    ("bone_cream", (150, 140, 118), (230, 222, 196), 0.55, None),
    ("bone_dark", (80, 68, 56), (150, 134, 112), 0.6, None),
    ("fabric_plum", (54, 30, 48), (112, 66, 92), 0.8, None),
    ("paper_cream", (170, 156, 128), (230, 220, 190), 0.7, None),
    ("water_dark", (14, 18, 30), (40, 52, 72), 0.08, None),
    ("sign_teal", (34, 82, 88), (86, 146, 140), 0.55, None),
]
assert len(SWATCHES) <= C.GRID * C.GRID, len(SWATCHES)

# Re-point the shared kit machinery at this palette and these folders (module state is read at call
# time, so mutating in place is enough).
C.SWATCHES[:] = SWATCHES
C.S.clear()
C.S.update({name: i for i, (name, *_r) in enumerate(SWATCHES)})
C.ORGANIC.clear()
C.ORGANIC.update(
    C.S[n]
    for n in (
        "moss_foliage",
        "dead_foliage",
        "grass_dark",
        "grass_moss",
        "coal_black",
        "coal_sheen",
        "burlap",
        "canvas",
        "fabric_plum",
        "far_hills",
    )
)
C.BLEND, C.TEX_DIR, C.EXPORT_DIR, C.RENDER_DIR, C.MANIFEST = BLEND, TEX_DIR, EXPORT_DIR, RENDER_DIR, MANIFEST

TAU = math.pi * 2


class Asset(_Asset):
    """A kit asset with its role and tier (the LOW treatment reads these from the manifest).

    role: "core" (collision, objective, team and route readability: never dropped) or "dressing".
    tier: dressing only. "LOW" survives the LOW quality tier, "MEDIUM" the MEDIUM and HIGH tiers,
    "HIGH" only HIGH.
    """

    def __init__(self, name, budget=2500, role="core", tier=None, note=""):
        super().__init__(name, budget)
        self.role = role
        self.tier = tier
        self.note = note


def wedge(width, length, height):
    """A ramp prism: width along X, length along Y, rising from z = 0 at -Y/2 to `height` at +Y/2."""
    bm = bmesh.new()
    hw, hl = width / 2, length / 2
    a = [bm.verts.new((-hw, -hl, 0)), bm.verts.new((-hw, hl, 0)), bm.verts.new((-hw, hl, height))]
    b = [bm.verts.new((hw, -hl, 0)), bm.verts.new((hw, hl, 0)), bm.verts.new((hw, hl, height))]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    bm.faces.new((a[0], b[0], b[1], a[1]))
    bm.faces.new((a[1], b[1], b[2], a[2]))
    bm.faces.new((a[2], b[2], b[0], a[0]))
    return bm


def ring(r_in, r_out, height, segments=24):
    """A flat annulus prism (z 0..height)."""
    bm = bmesh.new()
    top_o, top_i, bot_o, bot_i = [], [], [], []
    for i in range(segments):
        t = TAU * i / segments
        c, s = math.cos(t), math.sin(t)
        top_o.append(bm.verts.new((r_out * c, r_out * s, height)))
        top_i.append(bm.verts.new((r_in * c, r_in * s, height)))
        bot_o.append(bm.verts.new((r_out * c, r_out * s, 0)))
        bot_i.append(bm.verts.new((r_in * c, r_in * s, 0)))
    for i in range(segments):
        j = (i + 1) % segments
        bm.faces.new((top_o[i], top_o[j], top_i[j], top_i[i]))
        bm.faces.new((bot_i[i], bot_i[j], bot_o[j], bot_o[i]))
        bm.faces.new((bot_o[i], bot_o[j], top_o[j], top_o[i]))
        bm.faces.new((top_i[i], top_i[j], bot_i[j], bot_i[i]))
    return bm


def roof_gable(length, depth, rise, thick=0.5, overhang=0.8):
    """A closed gable roof shell, ridge along X, eaves at z = 0 (add it at the wall top)."""
    bm = bmesh.new()
    hl = length / 2 + overhang * 0.5
    hd = depth / 2 + overhang
    outer = [(-hd, 0), (0, rise), (hd, 0)]
    inner = [(-hd + thick * 1.6, -thick), (0, rise - thick * 1.4), (hd - thick * 1.6, -thick)]
    verts = {}
    for x, tag in ((-hl, "l"), (hl, "r")):
        for k, (y, z) in enumerate(outer):
            verts[(tag, "o", k)] = bm.verts.new((x, y, z))
        for k, (y, z) in enumerate(inner):
            verts[(tag, "i", k)] = bm.verts.new((x, y, z))

    def V(t, s, k):
        return verts[(t, s, k)]

    bm.faces.new((V("l", "o", 0), V("l", "o", 1), V("r", "o", 1), V("r", "o", 0)))
    bm.faces.new((V("l", "o", 1), V("l", "o", 2), V("r", "o", 2), V("r", "o", 1)))
    bm.faces.new((V("r", "i", 0), V("r", "i", 1), V("l", "i", 1), V("l", "i", 0)))
    bm.faces.new((V("r", "i", 1), V("r", "i", 2), V("l", "i", 2), V("l", "i", 1)))
    bm.faces.new((V("l", "o", 0), V("r", "o", 0), V("r", "i", 0), V("l", "i", 0)))
    bm.faces.new((V("l", "i", 2), V("r", "i", 2), V("r", "o", 2), V("l", "o", 2)))
    for tag, flip in (("l", False), ("r", True)):
        quad1 = (V(tag, "o", 0), V(tag, "o", 1), V(tag, "i", 1), V(tag, "i", 0))
        quad2 = (V(tag, "o", 1), V(tag, "o", 2), V(tag, "i", 2), V(tag, "i", 1))
        bm.faces.new(tuple(reversed(quad1)) if flip else quad1)
        bm.faces.new(tuple(reversed(quad2)) if flip else quad2)
    return bm


def roof_crooked(length, depth, rise, thick=0.5, overhang=0.8, sag=0.6, skew=0.4, cols=8):
    """A closed gable shell like roof_gable, but crooked: the ridge sags in the middle and one end
    sits higher (the Crooked & Candlelit roofline). Ridge along X, eaves at z = 0."""
    bm = bmesh.new()
    hl = length / 2 + overhang * 0.5
    hd = depth / 2 + overhang
    outer = [(-hd, 0.0), (0.0, rise), (hd, 0.0)]
    inner = [(-hd + thick * 1.6, -thick), (0.0, rise - thick * 1.4), (hd - thick * 1.6, -thick)]
    grid = {}
    for c in range(cols + 1):
        t = c / cols
        x = -hl + 2 * hl * t
        bend = -sag * math.sin(math.pi * t) + skew * (t - 0.5) * 2
        for side, prof in (("o", outer), ("i", inner)):
            for k, (y, z) in enumerate(prof):
                # the ridge moves with the bend, the eaves only a third as much (they droop)
                w = 1.0 if k == 1 else 0.33
                grid[(c, side, k)] = bm.verts.new((x, y, z + bend * w))
    for c in range(cols):
        for k in range(2):
            o0, o1 = grid[(c, "o", k)], grid[(c, "o", k + 1)]
            p0, p1 = grid[(c + 1, "o", k)], grid[(c + 1, "o", k + 1)]
            bm.faces.new((o0, o1, p1, p0))
            i0, i1 = grid[(c, "i", k)], grid[(c, "i", k + 1)]
            q0, q1 = grid[(c + 1, "i", k)], grid[(c + 1, "i", k + 1)]
            bm.faces.new((q0, q1, i1, i0))
        # eave edges
        bm.faces.new((grid[(c, "o", 0)], grid[(c + 1, "o", 0)], grid[(c + 1, "i", 0)], grid[(c, "i", 0)]))
        bm.faces.new((grid[(c, "i", 2)], grid[(c + 1, "i", 2)], grid[(c + 1, "o", 2)], grid[(c, "o", 2)]))
    for c, flip in ((0, False), (cols, True)):
        for k in range(2):
            quad = (grid[(c, "o", k)], grid[(c, "o", k + 1)], grid[(c, "i", k + 1)], grid[(c, "i", k)])
            bm.faces.new(tuple(reversed(quad)) if flip else quad)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def _rot_z(x, y, deg):
    r = math.radians(deg)
    return x * math.cos(r) - y * math.sin(r), x * math.sin(r) + y * math.cos(r)


def shingle_courses(a, length, depth, rise, base, overhang=0.8, rows=5, swatch="plum_shingle", yaw=0.0, sag=0.6, skew=0.4, seed=0):
    """Overlapping shingle courses laid along both slopes of a roof_crooked (same length, depth,
    rise, overhang, sag, skew) whose eaves sit at `base` (x, y, z); `yaw` rotates it like the roof."""
    rnd = random.Random(seed)
    hl = length / 2 + overhang * 0.5
    hd = depth / 2 + overhang
    slope = math.degrees(math.atan2(rise, hd))
    for sy in (-1, 1):
        for r in range(rows):
            u = (r + 0.5) / rows  # 0 at the eave, 1 at the ridge
            yy = sy * hd * (1 - u)
            zz = rise * u + 0.32
            pieces = 3
            for p in range(pieces):
                t0, t1 = p / pieces, (p + 1) / pieces
                tm = (t0 + t1) / 2
                xx = -hl + 2 * hl * tm
                bend = (-sag * math.sin(math.pi * tm) + skew * (tm - 0.5) * 2) * (0.33 + 0.67 * u)
                wx, wy = _rot_z(xx, yy, yaw)
                tilt = rnd.uniform(-1.2, 1.2)
                a.add(
                    box(2 * hl / pieces - 0.15, hd / rows * 1.15, 0.16),
                    swatch,
                    (base[0] + wx, base[1] + wy, base[2] + zz + bend),
                    (-sy * slope + tilt * 0.4, tilt, yaw),
                )


def battens(a, x0, x1, y_face, z0, z1, spacing=2.6, swatch="wood_dark", seed=0, out=-1.0):
    """Board-and-batten strips proud of a wall face at y = y_face (out = -1 for a -Y face), each a
    little crooked: varied lean and height, so a long wall never reads as one flat plane."""
    rnd = random.Random(seed)
    n = max(2, int((x1 - x0) / spacing))
    step = (x1 - x0) / n
    for i in range(n + 1):
        x = x0 + i * step + rnd.uniform(-0.15, 0.15)
        h = (z1 - z0) - rnd.uniform(0.0, 0.6)
        a.add(deform(box(0.42, 0.3, h), lean=(rnd.uniform(-0.25, 0.25), 0.0)), swatch, (x, y_face + out * 0.2, z0 + h / 2))


def battens_x(a, y0, y1, x_face, z0, z1, spacing=2.6, swatch="wood_dark", seed=0, out=1.0):
    """battens() for a wall face at x = x_face (out = +1 for a +X face)."""
    rnd = random.Random(seed)
    n = max(2, int((y1 - y0) / spacing))
    step = (y1 - y0) / n
    for i in range(n + 1):
        y = y0 + i * step + rnd.uniform(-0.15, 0.15)
        h = (z1 - z0) - rnd.uniform(0.0, 0.6)
        a.add(deform(box(0.3, 0.42, h), lean=(0.0, rnd.uniform(-0.25, 0.25))), swatch, (x_face + out * 0.2, y, z0 + h / 2))


def shutters(a, x, y_face, z, w, h, swatch="wood_teal", seed=0):
    """A pair of crooked plank shutters either side of a window on a -Y face (one hangs askew)."""
    rnd = random.Random(seed)
    for sx in (-1, 1):
        tilt = rnd.uniform(-7, 7) if sx > 0 else rnd.uniform(-3, 3)
        cx = x + sx * (w / 2 + 0.75)
        a.add(box(1.25, 0.25, h + 0.3, bevel=0.03), swatch, (cx, y_face - 0.35, z), (0, tilt, 0))
        a.add(box(1.25, 0.3, 0.22), "wood_cream", (cx, y_face - 0.45, z + h * 0.28), (0, tilt, 0))
        a.add(box(1.25, 0.3, 0.22), "wood_cream", (cx, y_face - 0.45, z - h * 0.28), (0, tilt, 0))


def planks(a, x0, x1, y0, y1, z, swatch="plank_worn", n=None, gap=0.08, thick=0.18):
    """A deck of planks running along X between y0 and y1 at height z (top face)."""
    n = n or max(2, int(abs(y1 - y0) / 1.1))
    w = (y1 - y0) / n
    for i in range(n):
        yc = y0 + w * (i + 0.5)
        a.add(box(abs(x1 - x0), w - gap, thick), swatch, ((x0 + x1) / 2, yc, z - thick / 2))


def lantern_box(a, at, hood="iron_black", glass="lamp_glow", s=1.0):
    """A railway lantern: hooded iron cage with a glowing core (the lights are placed by the map)."""
    x, y, z = at
    a.add(box(0.9 * s, 0.9 * s, 1.2 * s, bevel=0.05), hood, (x, y, z))
    a.add(box(0.7 * s, 0.98 * s, 0.9 * s), glass, (x, y, z))
    a.add(box(0.98 * s, 0.7 * s, 0.9 * s), glass, (x, y, z))
    a.add(cyl(0.75 * s, 0.1 * s, 0.5 * s, 4), hood, (x, y, z + 0.85 * s), (0, 0, 45))
