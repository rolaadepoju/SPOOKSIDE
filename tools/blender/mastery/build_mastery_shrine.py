"""The Mastery shrine: the Candle Moon. A crooked carved-wood crescent, horns up, cradles the
monster; its ten candles climb the crescent from the left horn (candle I) through the low middle
to the tall right horn (candle X, the capstone). Behind the monster a leaning arched window frames
a big moon. Background Blender only:

  blender -b --factory-startup --python tools/blender/mastery/build_mastery_shrine.py

Pieces. Every shrine piece and every candle shares ONE pivot, the monster's stand point on the
ground, so they import already assembled:
  MASTERY_Mantle     the crescent: a carved dark-wood body with a plum-bark shelf board, ten
                     carved candle pads stepping up the horns with their bases (iron cups, gold
                     saucers, wax puddles), wax build-up and drips, Curl carvings, an old-gold bead,
                     bracket legs with Curl feet, the low dais the monster stands on and the blank
                     paper ownership plaque pinned to the front (the UI prints the name over it)
  MASTERY_Rear       the moonlit rear: a plum wall with a teal inner arch, leaning posts, a pointed
                     arch beam, a crooked pediment with a Curl finial, the moon window's ring and
                     crooked mullions, two paper tags on strings
  MASTERY_MoonGlass  the moon disc (separate so runtime can tint it; no SurfaceAppearance)
  MASTERY_Seal       a plum wax seal with a Curl, on the plaque (hidden until all ten are lit)
  MASTERY_Candle01..10  the candle family: ten wax bodies (height, radius, lean, melted rim,
                     drips; V and X wear an old-gold collar with the numeral)
Templates, each at its OWN pivot (exported alone, never in the assembled file):
  MASTERY_Wick       a bent charred wick, pivot at its base, pointing up
  MASTERY_Flame      a teardrop flame whose tip flicks into a little Curl, pivot at its base

The Crooked Suburb kit atlas (build_kit.py swatches; the uploaded colour 110862611782267 and
roughness 103757705399792), so only meshes are new. Units: studs, Z up, front = -Y (Roblox -Z
after export); the viewer's right is +X here (Roblox -X). No glowing pumpkin orange.

Writes:
  art/blender/mastery/MasteryShrine.blend          (source, LFS)
  art/export/mastery/MASTERY_*.fbx                 (gitignored, regenerated; material-free)
  art/export/mastery/MASTERY_Shrine.fbx            (shrine + candles in one file: the import file)
  art/renders/mastery/*.png                        (review renders, LFS)
  docs/art/reference/mastery/MasteryShrine_DesignSheet.png   (design sheet, LFS)
  assets/mastery/shrine.json                       (validation + import manifest)
"""

import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb"))
import build_kit as K  # noqa: E402

BLEND = os.path.join(REPO, "art", "blender", "mastery", "MasteryShrine.blend")
EXPORT_DIR = os.path.join(REPO, "art", "export", "mastery")
RENDER_DIR = os.path.join(REPO, "art", "renders", "mastery")
SHEET_DIR = os.path.join(REPO, "docs", "art", "reference", "mastery")
MANIFEST = os.path.join(REPO, "assets", "mastery", "shrine.json")
KIT_TEX = os.path.join(REPO, "art", "textures", "environment", "crooked_suburb")
MONSTER_BLEND = os.path.join(REPO, "art", "blender", "monsters", "%s", "default", "SS_%s_Default.blend")

TRIANGLE_BUDGET = 11000  # the whole scene: shrine, rear, ten candles (a phone renders it in a viewport)
BUDGETS = {"MASTERY_Mantle": 5200, "MASTERY_Rear": 3200, "MASTERY_MoonGlass": 200, "MASTERY_Seal": 400,
           "MASTERY_Wick": 80, "MASTERY_Flame": 200, "MASTERY_Candle10": 520}
CANDLE_BUDGET = 420

# ------------------------------------------------------------------------------------------------
# The crescent (Blender space): plan curve, top edge, thickness
# ------------------------------------------------------------------------------------------------

X_LEFT, X_RIGHT = -7.05, 7.2  # the horn tips (the right horn reaches further and higher)
STAND_Z = 0.36  # the dais top the monster stands on
DAIS_Y = 0.35


def y_front(x):
    """The crescent's front face in plan: bowed toward the viewer, the horns wrap back."""
    return -3.45 + 0.046 * x * x


def depth(x):
    return max(0.72, 1.12 - 0.045 * abs(x))


def z_top(x):
    """The body's top edge in elevation: a smile, the right horn higher, a hand-cut wobble."""
    return 1.5 + 0.05 * x * x + 0.036 * x + 0.05 * math.sin(x * 1.9 + 0.4)


def thickness(x):
    span = X_RIGHT if x > 0 else -X_LEFT
    t = min(1.0, abs(x) / span)
    return 1.22 * max(0.0, 1 - t ** 2.2) ** 0.6 + 0.14


def plan_normal(x):
    """Unit vector pointing back (+Y side) perpendicular to the plan curve."""
    slope = 0.092 * x
    n = Vector((-slope, 1.0, 0.0))
    return n.normalized()


def plan_yaw(x):
    """Degrees about Z that turn a front-facing (-Y) detail to face along the curve's front."""
    return math.degrees(math.atan(0.092 * x))


BOARD_T = 0.2  # the plum-bark shelf board on top of the body


def shelf(x):
    return z_top(x) + BOARD_T


# The candle family. x along the crescent; h wax height; r radius; lean (deg, sideways: + leans
# toward the viewer's right); wick (deg, extra bend of the wick); melt (deg: where the rim sank);
# drips; base ("cup" iron-gold cup, "saucer" gold dish, "puddle" a wax puddle on the pad).
CANDLES = [
    dict(x=-6.25, h=1.2, r=0.22, lean=-5.0, wick=9, melt=200, drips=2, base="cup"),
    dict(x=-5.05, h=1.5, r=0.23, lean=3.0, wick=-11, melt=320, drips=3, base="puddle"),
    dict(x=-3.75, h=0.95, r=0.25, lean=-2.0, wick=6, melt=250, drips=1, base="saucer"),
    dict(x=-2.4, h=1.38, r=0.21, lean=5.5, wick=-7, melt=290, drips=2, base="cup"),
    dict(x=-0.95, h=1.8, r=0.28, lean=0.0, wick=2, melt=235, drips=3, base="saucer"),
    dict(x=0.8, h=1.1, r=0.22, lean=-4.0, wick=12, melt=300, drips=2, base="puddle"),
    dict(x=2.2, h=1.02, r=0.25, lean=2.0, wick=-8, melt=215, drips=2, base="cup"),
    dict(x=3.6, h=1.55, r=0.21, lean=-6.0, wick=7, melt=275, drips=1, base="saucer"),
    dict(x=4.9, h=1.3, r=0.23, lean=4.0, wick=-12, melt=330, drips=3, base="puddle"),
    dict(x=6.2, h=2.2, r=0.31, lean=1.5, wick=-4, melt=255, drips=4, base="saucer"),
]
MILESTONE = {5: "V", 10: "X"}

rnd = random.Random(1110)


def kit_material():
    imgs = []
    for name in ("CS_Kit_Color", "CS_Kit_Roughness", "CS_Kit_Emissive"):
        img = bpy.data.images.load(os.path.join(KIT_TEX, name + ".png"))
        if name == "CS_Kit_Roughness":
            img.colorspace_settings.name = "Non-Color"
        imgs.append(img)
    return K.kit_material(*imgs)


# ------------------------------------------------------------------------------------------------
# Shape helpers (temporary bmeshes for Asset.add)
# ------------------------------------------------------------------------------------------------


def loft(rings, cap=True):
    """Skins equal-length rings of points into a closed tube (ngon caps)."""
    bm = bmesh.new()
    vrings = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    for a, b in zip(vrings, vrings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(list(reversed(vrings[0])))
        bm.faces.new(vrings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def slab_xz(poly, y0, y1):
    """A flat cut-out: a polygon in (x, z) extruded from y0 to y1."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in poly]
    b = [bm.verts.new((x, y1, z)) for x, z in poly]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], b[i], b[j], a[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def lathe(profile, segments, wobble=None):
    """A closed solid of revolution about Z from (radius, z) pairs; `wobble(r, z, theta)` may
    return a new (r, z) for hand-made unevenness."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-4:
            rings.append([bm.verts.new((0, 0, z))])
            continue
        ring = []
        for s in range(segments):
            th = 2 * math.pi * s / segments
            rr, zz = (r, z) if wobble is None else wobble(r, z, th)
            ring.append(bm.verts.new((rr * math.cos(th), rr * math.sin(th), zz)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for s in range(segments):
            t = (s + 1) % segments
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                bm.faces.new((a[0], b[t], b[s]))
            elif len(b) == 1:
                bm.faces.new((a[s], a[t], b[0]))
            else:
                bm.faces.new((a[s], a[t], b[t], b[s]))
    if len(rings[0]) > 1:
        bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def small_curl(stem, radius, thick, turns=1.15, sides=5, n=12):
    pts = K.curl_points(stem, radius, turns, n)
    radii = [thick * (1 - 0.55 * i / (len(pts) - 1)) for i in range(len(pts))]
    return K.tube(pts, radii, sides)


def sheet(w, h, t, nx, nz, warp):
    """A thin paper slab (w across X, h up Z, t thick) on a grid, each vertex moved by
    warp(u, v) -> (dx, dy, dz) with u, v in 0..1: a curled, pinned paper sheet."""
    rings = []
    # Build as a loft of vertical columns: each ring is a closed outline (front up, back down).
    for i in range(nx + 1):
        u = i / nx
        front, back = [], []
        for k in range(nz + 1):
            v = k / nz
            dx, dy, dz = warp(u, v)
            base = Vector((-w / 2 + w * u + dx, dy, -h / 2 + h * v + dz))
            front.append(base + Vector((0, -t / 2, 0)))
            back.append(base + Vector((0, t / 2, 0)))
        rings.append(front + list(reversed(back)))
    return loft(rings)


def transform(bm, m):
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def at_rot(loc, rz=0.0, ry=0.0, rx=0.0):
    return (Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
            @ Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Rotation(math.radians(rx), 4, "X"))


# ------------------------------------------------------------------------------------------------
# Candles
# ------------------------------------------------------------------------------------------------


def pad_top(c):
    return shelf(c["x"]) + 0.16


def candle_bottom(c):
    base = c["base"]
    return pad_top(c) + (0.1 if base == "cup" else 0.07 if base == "saucer" else 0.04)


def candle_mid_y(x):
    return y_front(x) + plan_normal(x).y * depth(x) * 0.5 - 0.02


def candle_frame(c):
    """World matrix of the candle's foot: on its pad, leaning sideways by `lean`."""
    x = c["x"]
    return at_rot((x, candle_mid_y(x), candle_bottom(c)), ry=c["lean"])


def wick_base_local(c):
    """The wick's base in the candle frame: the crater's centre, a touch below the rim."""
    return Vector((0, 0, c["h"] - 0.06))


def candle_mesh(c, index):
    h, r = c["h"], c["r"]
    melt = math.radians(c["melt"])
    seed = index * 1.37

    def wob(rr, zz, th):
        k = 1 + 0.045 * math.sin(3 * th + seed) + 0.025 * math.sin(5 * th + seed * 2)
        if zz >= h - 0.13:  # the rim sinks where it melted, the far side stands proud
            zz += 0.075 * math.cos(th - melt) - 0.02
        return rr * k, zz

    profile = [(r * 1.12, 0.0), (r * 1.06, 0.06), (r, 0.28 * h), (r * 0.985, 0.64 * h), (r * 0.965, h - 0.13),
               (r * 0.92, h), (r * 0.6, h - 0.035), (0.0, h - 0.09)]
    a = K.Asset("MASTERY_Candle%02d" % index)
    a.add(lathe(profile, 10, wob), "bone_stone")
    # Drips: wax rolls over the low side of the rim and runs a short way down, hugging the candle,
    # thick where it left the rim and gathering into a drop. Never evenly spaced, never parallel.
    for k in range(c["drips"]):
        spread = (k - (c["drips"] - 1) / 2) * 47 + 17 * math.sin(seed * 3 + k * 2.1)
        th = melt + math.radians(spread)
        length = h * (0.14 + 0.3 * ((k * 0.618 + seed * 0.37) % 1.0))
        top = h + 0.035 * math.cos(th - melt) - 0.01
        pts, radii = [], []
        for s in range(5):
            t = s / 4
            rr = r * (0.97 + 0.03 * t) + 0.012 + 0.012 * math.sin(t * 4 + k)
            z = top - length * t
            sway = 0.06 * math.sin(t * 2.2 + k) * t
            pts.append(Vector((rr * math.cos(th + sway), rr * math.sin(th + sway), z)))
            radii.append(0.062 - 0.022 * t + 0.01 * math.sin(t * 6 + k))
        a.add(K.tube(pts, radii, 5), "aged_cream")
        drop = K.sphere(0.058, 6, 4)
        bmesh.ops.scale(drop, vec=(1.0, 0.9, 1.3), verts=drop.verts)
        end = pts[-1]
        a.add(drop, "aged_cream", (end.x, end.y, end.z - 0.035))
    m = candle_frame(c)
    bmesh.ops.transform(a.bm, matrix=m, verts=a.bm.verts)
    return a


def collar(a, c, index):
    """A milestone's old-gold collar with its numeral in iron, part of the mantle (the candle
    itself stays plain wax that runtime colours)."""
    numeral = MILESTONE.get(index)
    if not numeral:
        return
    h, r = c["h"], c["r"]
    zc = 0.34 * h
    part = K.cyl(r * 1.16, r * 1.13, 0.26, 10)
    transform(part, candle_frame(c) @ Matrix.Translation((0, 0, zc)))
    a.add(part, "old_gold")
    fy = -r * 1.16 - 0.025
    angles = (-17, 17) if numeral == "V" else (-33, 33)
    for ang in angles:
        bar = K.box(0.05, 0.045, 0.21)
        ox = math.sin(math.radians(ang)) * 0.055 if numeral == "V" else 0.0
        local = Matrix.Translation((ox, fy, zc)) @ Matrix.Rotation(math.radians(ang), 4, "Y")
        transform(bar, candle_frame(c) @ local)
        a.add(bar, "charcoal_iron")


def wick_template():
    """The wick at its own pivot (its base): a short charred cord bending to one side."""
    a = K.Asset("MASTERY_Wick")
    pts = [Vector((0, 0, -0.04)), Vector((0, 0, 0.08)), Vector((0.02, 0, 0.17)), Vector((0.045, 0, 0.23))]
    a.add(K.tube(pts, [0.028, 0.027, 0.026, 0.03], 5), "charcoal_iron")
    tip = Vector((0.05, 0, 0.245))
    return a, tip


def flame_template():
    """The flame at its own pivot (its base): a teardrop whose tip flicks into a small Curl."""
    a = K.Asset("MASTERY_Flame")
    profile = [(0.0, 0.0), (0.05, 0.01), (0.09, 0.04), (0.118, 0.09), (0.128, 0.15), (0.122, 0.21),
               (0.106, 0.27), (0.085, 0.33), (0.062, 0.39), (0.04, 0.45), (0.02, 0.5), (0.0, 0.55)]
    bm = lathe(profile, 8)
    for v in bm.verts:
        t = max(0.0, v.co.z / 0.55)
        v.co.x += 0.11 * t ** 3 - 0.02 * t
        v.co.y *= 0.92
    a.add(bm, "candle_glow")
    return a


# ------------------------------------------------------------------------------------------------
# The mantle: crescent body, shelf board, pads and bases, wax, carvings, legs, dais, plaque
# ------------------------------------------------------------------------------------------------


def crescent_rings(profile_fn, stations=34):
    rings = []
    for i in range(stations + 1):
        t = i / stations
        # Denser near the horns, where the curve turns fastest.
        s = 0.5 - 0.5 * math.cos(math.pi * t)
        x = X_LEFT + (X_RIGHT - X_LEFT) * s
        n = plan_normal(x)
        front = Vector((x, y_front(x), 0))
        ring = []
        for u, z in profile_fn(x):
            p = front + n * u
            ring.append(Vector((p.x, p.y, z)))
        rings.append(ring)
    return rings


def body_profile(x):
    zt = z_top(x)
    zb = zt - thickness(x)
    d = depth(x)
    c = min(0.07, (zt - zb) * 0.25)
    return [(c, zb), (0.0, zb + c), (0.0, zt - c), (c, zt), (d - c, zt), (d, zt - c), (d, zb + c), (d - c, zb)]


def board_profile(x):
    zt = z_top(x)
    d = depth(x)
    taper = min(1.0, thickness(x) / 0.45)
    over = 0.2 * taper
    bt = BOARD_T * (0.5 + 0.5 * taper)
    return [(-over + 0.04, zt - 0.005), (-over, zt + bt * 0.45), (-over + 0.05, zt + bt), (d + 0.04, zt + bt),
            (d + 0.08, zt + bt * 0.5), (d + 0.04, zt - 0.005)]


def mantle():
    a = K.Asset("MASTERY_Mantle")
    a.add(loft(crescent_rings(body_profile)), "dark_wood")
    a.add(loft(crescent_rings(board_profile)), "plum_bark")
    sockets = []
    for i, c in enumerate(CANDLES, start=1):
        x = c["x"]
        yaw = plan_yaw(x)
        my = candle_mid_y(x)
        top = pad_top(c)
        # A carved pad set into the slope: a level landing for each candle.
        pad = K.deform(K.box(0.82, 0.78, 0.62, bevel=0.07), taper=(0.9, 0.92))
        a.add(pad, "dark_wood", (x, my, top - 0.31), (0, 0, yaw + rnd.uniform(-4, 4)))
        r = c["r"]
        base = c["base"]
        if base == "cup":
            a.add(K.cyl(r + 0.1, r + 0.15, 0.26, 10), "old_gold", (x, my, top + 0.11))
            a.add(K.cyl(r + 0.2, r + 0.22, 0.06, 10), "old_gold", (x, my, top + 0.03))
        elif base == "saucer":
            a.add(K.cyl(r * 1.9 + 0.08, r * 1.6, 0.08, 12), "old_gold", (x, my, top + 0.035))
            # The saucer's little finger loop, to the side away from the monster.
            side = -1 if x < 0 else 1
            loop = K.tube([Vector((0, 0, 0)), Vector((0.1 * side, 0, 0.06)), Vector((0.2 * side, 0, 0.02)),
                           Vector((0.22 * side, 0, -0.04))], 0.035, 4)
            a.add(loop, "old_gold", (x + side * (r * 1.9 + 0.02), my, top + 0.06))
        else:
            puddle = K.blob(r * 1.75, 1, (1.0, 0.95, 0.2), 0.12, seed=i)
            a.add(puddle, "aged_cream", (x, my, top + 0.02))
        # Wax build-up: the candles have burned here for years.
        if base != "puddle":
            ring = K.blob(r * 1.35, 1, (1.0, 1.0, 0.26), 0.15, seed=i + 20)
            a.add(ring, "aged_cream", (x + 0.03, my - 0.04, candle_bottom(c) + 0.02))
        if i in (2, 5, 9):
            # Years of wax spilled over the board's lip: a fat run hugging the front, short.
            fx = x + (0.16 if i % 2 else -0.14)
            fy = y_front(fx)
            zt = shelf(fx)
            over = 0.2
            length = 0.18 if i != 5 else 0.34
            pts = [Vector((fx, fy + 0.05, zt + 0.01)), Vector((fx, fy - over - 0.02, zt - 0.02)),
                   Vector((fx + 0.01, fy - over - 0.04, zt - 0.14)), Vector((fx + 0.02, fy - 0.03, zt - 0.3)),
                   Vector((fx + 0.03, fy - 0.05, zt - 0.3 - length))]
            run = K.tube(pts, [0.1, 0.11, 0.09, 0.075, 0.06], 6)
            # Flattened against the wood: a run of wax, not a hanging rope.
            bmesh.ops.scale(run, vec=(1.0, 0.55, 1.0), verts=run.verts, space=Matrix.Translation((0, -(fy - over), 0)))
            a.add(run, "aged_cream")
            drop = K.sphere(0.085, 6, 4)
            bmesh.ops.scale(drop, vec=(1.0, 0.85, 1.25), verts=drop.verts)
            a.add(drop, "aged_cream", (pts[-1].x, pts[-1].y, pts[-1].z - 0.05))
        collar(a, c, i)
        sockets.append((x, my, candle_bottom(c)))
    # The old-gold bead carved along the front, mid-height, broken by the plaque.
    for x0, x1 in ((-5.6, -1.3), (1.3, 5.7)):
        pts = []
        for k in range(10):
            x = x0 + (x1 - x0) * k / 9
            zt = z_top(x)
            zm = zt - thickness(x) * 0.48
            pts.append(Vector((x, y_front(x) - 0.04, zm)))
        a.add(K.tube(pts, 0.065, 5), "old_gold")
    # Curl carvings: a scroll hangs under each horn (rolling outward, the right one bigger), and two
    # small relief brackets sit beside the plaque.
    for x, size, outward in ((-5.35, 1.0, -1), (5.25, 1.25, 1)):
        zb = z_top(x) - thickness(x)
        curl = small_curl(0.34 * size, 0.3 * size, 0.1 * size, turns=1.25, sides=6, n=14)
        # Hang it: the stem drops from the horn's underside and rolls toward the horn tip.
        transform(curl, Matrix.Scale(-1, 4, Vector((0, 0, 1))))
        if outward < 0:
            transform(curl, Matrix.Scale(-1, 4, Vector((1, 0, 0))))
        my = y_front(x) + plan_normal(x).y * depth(x) * 0.45
        a.add(curl, "plum_bark", (x, my, zb + 0.06), (0, 0, plan_yaw(x)))
    for x, flip in ((-1.72, False), (1.72, True)):
        zt = z_top(x)
        zm = zt - thickness(x) * 0.5
        curl = small_curl(0.16, 0.17, 0.05, turns=1.2)
        if flip:
            transform(curl, Matrix.Scale(-1, 4, Vector((1, 0, 0))))
        a.add(curl, "plum_bark", (x, y_front(x) - 0.05, zm - 0.18), (0, 0, plan_yaw(x)))
    # Bracket legs under the horns, each rolling into a Curl foot that turns outward.
    for x in (-4.55, 4.7):
        zt = z_top(x)
        zb = zt - thickness(x)
        my = candle_mid_y(x)
        leg = K.deform(K.box(0.5, 0.58, zb + 0.1, bevel=0.06), taper=(1.25, 1.1), lean=(-0.12 * (1 if x > 0 else -1), 0))
        a.add(leg, "dark_wood", (x, my, (zb + 0.1) / 2), (0, 0, plan_yaw(x)))
        foot = small_curl(0.12, 0.26, 0.11, turns=1.1)
        if x > 0:
            transform(foot, Matrix.Scale(-1, 4, Vector((1, 0, 0))))
        a.add(foot, "plum_bark", (x + (0.12 if x > 0 else -0.12), my - 0.05, 0.08), (0, 0, plan_yaw(x)))
    # The low stone footing under the crescent's middle (it touches the ground there).
    a.add(K.deform(K.box(3.4, 1.25, 0.22, bevel=0.06), taper=(0.94, 0.9)), "moss_stone", (0.1, y_front(0) + 0.55, 0.11), (0, 0, -1.5))
    # The dais the monster stands on: warped round boards with an old-gold rim.
    dais = K.deform(K.cyl(3.15, 3.0, STAND_Z, 16, bevel=0.05), sag=0.0)
    a.add(dais, "dark_wood", (0.05, DAIS_Y, STAND_Z / 2), (0, 0, 7))
    rim = [Vector((3.1 * math.cos(2 * math.pi * k / 18) + 0.05, 3.1 * math.sin(2 * math.pi * k / 18) + DAIS_Y,
                   STAND_Z - 0.05 + 0.02 * math.sin(k * 1.7))) for k in range(19)]
    a.add(K.tube(rim, 0.06, 4), "old_gold")
    # The paper ownership plaque, pinned crooked to the front with two iron nails, one corner curled.
    py = y_front(0.0) - 0.06
    pz = 0.74
    tilt = -3.5

    def warp(u, v):
        curl_amt = max(0.0, (u - 0.72) / 0.28) * max(0.0, (0.4 - v) / 0.4)
        return (0.0, -0.22 * curl_amt ** 2, 0.04 * math.sin(u * 3.1))

    plaque = sheet(2.15, 0.72, 0.035, 8, 3, warp)
    a.add(plaque, "aged_cream", (0.0, py, pz), (0, tilt, 0))
    for nx_ in (-0.88, 0.86):
        nail = K.cyl(0.055, 0.05, 0.06, 6)
        a.add(nail, "charcoal_iron", (nx_, py - 0.04, pz + 0.24 + 0.02 * nx_), (90, 0, 0))
    plaque_centre = (0.0, py - 0.03, pz)
    return a, sockets, plaque_centre, tilt


def seal():
    a = K.Asset("MASTERY_Seal")
    blobby = K.blob(0.3, 1, (1.0, 0.32, 1.0), 0.16, seed=31)
    a.add(blobby, "door_plum", (0, 0, 0))
    disc = K.cyl(0.22, 0.2, 0.07, 12)
    a.add(disc, "door_plum", (0, -0.08, 0.0), (90, 0, 0))
    c = small_curl(0.06, 0.09, 0.03, turns=1.2, sides=4, n=9)
    a.add(c, "plum_bark", (-0.05, -0.13, -0.1))
    m = at_rot((0.86, y_front(0.86) - 0.13, 0.6), ry=12)
    bmesh.ops.transform(a.bm, matrix=m, verts=a.bm.verts)
    return a


# ------------------------------------------------------------------------------------------------
# The moonlit rear
# ------------------------------------------------------------------------------------------------

MOON = Vector((0.25, 3.02, 7.35))
MOON_R = 2.45


def arch_poly(half, side_top, apex, lean=0.35, n=7):
    pts = [(-half, 0.0), (half, 0.0), (half + 0.05, side_top + 0.25)]
    # Right side curving up to the apex, then down the left side (a pointed, slightly lopsided arch).
    for k in range(1, n):
        t = k / n
        x = half + (lean - half) * t
        z = side_top + 0.25 + (apex - side_top - 0.25) * math.sin(t * math.pi / 2) ** 0.9
        pts.append((x - 0.25 * math.sin(math.pi * t), z))
    pts.append((lean, apex))
    for k in range(n - 1, 0, -1):
        t = k / n
        x = -half + (lean + half) * t
        z = side_top + (apex - side_top) * math.sin(t * math.pi / 2) ** 0.9
        pts.append((x + 0.22 * math.sin(math.pi * t), z))
    pts.append((-half - 0.05, side_top))
    return pts


def rear():
    a = K.Asset("MASTERY_Rear")
    # The plum wall and its teal inner arch.
    a.add(slab_xz(arch_poly(5.0, 8.5, 11.3), 3.2, 3.55), "plum_siding")
    a.add(slab_xz(arch_poly(3.95, 8.0, 10.25, lean=0.3), 3.1, 3.22), "teal_plaster")
    # The moon window's ring: hand-cut, a touch out of round, its thickness swelling and thinning.
    ring_pts, ring_r = [], []
    for k in range(23):
        ang = 2 * math.pi * k / 22
        rr = MOON_R * (1.045 + 0.025 * math.sin(3 * ang + 0.7))
        ring_pts.append(MOON + Vector((rr * math.cos(ang) * 1.02, -0.05, rr * math.sin(ang))))
        ring_r.append(0.17 + 0.05 * math.sin(2 * ang + 1.1))
    ring_pts[-1] = ring_pts[0].copy()
    a.add(K.tube(ring_pts, ring_r, 5), "dark_wood")
    # A gnarled branch reaches in from the left post across the moon's lower half and ends in a
    # Curl: the storybook silhouette against the moon (never a crosshair).
    branch = [Vector((-4.3, 2.75, 5.6)), Vector((-3.0, 2.72, 5.95)), Vector((-1.9, 2.7, 5.75)), Vector((-0.9, 2.68, 6.25)),
              Vector((0.1, 2.66, 6.05)), Vector((0.9, 2.65, 6.5))]
    a.add(K.tube(branch, [0.2, 0.17, 0.15, 0.12, 0.1, 0.085], 6), "plum_bark")
    tip = small_curl(0.18, 0.28, 0.08, turns=1.3, sides=5, n=12)
    a.add(tip, "plum_bark", (0.92, 2.65, 6.42), (0, -24, 0))
    twig = [Vector((-1.9, 2.7, 5.75)), Vector((-1.6, 2.69, 6.45)), Vector((-1.25, 2.68, 6.85))]
    a.add(K.tube(twig, [0.09, 0.07, 0.045], 5), "plum_bark")
    leaf_twig = [Vector((-0.9, 2.68, 6.25)), Vector((-0.75, 2.67, 5.75)), Vector((-0.5, 2.67, 5.5))]
    a.add(K.tube(leaf_twig, [0.07, 0.055, 0.04], 5), "plum_bark")
    # Leaning posts, an old-gold cap on each, and the pointed arch beam between them.
    tops = []
    for x, hgt, lean in ((-4.55, 8.7, 0.38), (4.6, 9.9, -0.45)):
        a.add(K.box(1.2, 1.2, 0.4, bevel=0.1), "moss_stone", (x, 2.95, 0.2))
        post = K.deform(K.box(0.85, 0.85, hgt, bevel=0.09), taper=(0.84, 0.88), lean=(lean, 0.05), twist=4 if x > 0 else -4)
        a.add(post, "dark_wood", (x, 2.95, 0.4 + hgt / 2))
        a.add(K.box(1.15, 1.1, 0.3, bevel=0.07), "old_gold", (x + lean, 2.95, 0.4 + hgt))
        tops.append(Vector((x + lean, 2.85, 0.4 + hgt + 0.1)))
    apex = Vector((0.35, 2.82, 11.75))
    beam = []
    for k in range(9):
        t = k / 8
        p = tops[0].lerp(apex, t)
        p.z += 0.9 * math.sin(math.pi * t) * (1 - t * 0.4)
        beam.append(p)
    for k in range(1, 9):
        t = k / 8
        p = apex.lerp(tops[1], t)
        p.z += 0.75 * math.sin(math.pi * t) * (0.6 + t * 0.4)
        beam.append(p)
    a.add(K.tube(beam, [0.32] * len(beam), 6), "plum_bark")
    # The crooked hood over the arch, shaped like a witch's hat: the slopes BULGE outward (never the
    # sagging, upturned eaves of a temple roof), the crown is pushed right and its tip flops over
    # and down, gold-trimmed along the brim, a Curl finial hanging from the flopped tip.
    left_eave, right_eave = (-5.75, 9.45), (6.0, 10.3)
    crown = (0.9, 14.2)
    tip = (3.55, 13.0)

    def slope(p0, p1, bulge, n=7):
        pts = []
        for k in range(n + 1):
            t = k / n
            x = p0[0] + (p1[0] - p0[0]) * t
            z = p0[1] + (p1[1] - p0[1]) * t + bulge * math.sin(math.pi * t)
            pts.append((x, z))
        return pts

    left = slope(left_eave, crown, 0.55)
    flop = [(crown[0] + 0.8, crown[1] + 0.22), (crown[0] + 1.7, crown[1] + 0.02), (crown[0] + 2.35, crown[1] - 0.45),
            (tip[0], tip[1])]
    under_tip = [(tip[0] - 0.3, tip[1] - 0.12), (crown[0] + 1.85, crown[1] - 0.72), (crown[0] + 1.3, crown[1] - 0.95)]
    right = slope((crown[0] + 1.25, crown[1] - 1.3), right_eave, 0.35)
    brim = [(right_eave[0] + 0.15, right_eave[1] - 0.32), (left_eave[0] - 0.1, left_eave[1] - 0.3)]
    hood = left + flop + under_tip + right + brim
    a.add(slab_xz(hood, 2.25, 3.75), "ink_shingle")
    brim_line = [Vector((left_eave[0] - 0.15 + (right_eave[0] - left_eave[0] + 0.3) * k / 10, 2.18,
                         left_eave[1] - 0.18 + (right_eave[1] - left_eave[1]) * k / 10 + 0.08 * math.sin(k * 1.3)))
                 for k in range(11)]
    a.add(K.tube(brim_line, 0.14, 5), "old_gold")
    a.add(K.tube([Vector((x, 2.18, z + 0.08)) for x, z in left], 0.1, 5), "old_gold")
    hang = small_curl(0.42, 0.3, 0.11, turns=1.3, sides=5, n=12)
    transform(hang, Matrix.Scale(-1, 4, Vector((0, 0, 1))))
    a.add(hang, "charcoal_iron", (tip[0] - 0.05, 2.95, tip[1] + 0.05))
    # The moon's painted face: three pale, off-round craters set just in front of the glass, kept
    # small and scattered so they never read as a face (first pass did: two dark eyes).
    for cx, cz, cr in ((-1.05, 1.15, 0.3), (1.2, -0.2, 0.2), (-0.15, -1.45, 0.24)):
        crater = K.cyl(cr, cr * 0.85, 0.05, 10)
        bmesh.ops.scale(crater, vec=(1.0, 1.0, 0.8), verts=crater.verts)
        a.add(crater, "aged_cream", (MOON.x + cx, MOON.y - 0.02, MOON.z + cz), (90, 0, 0))
    # Two paper tags hanging on strings from the arch beam.
    tags = []
    for x, drop, tilt in ((-3.3, 1.25, 6), (3.45, 1.0, -8)):
        bz = min(beam, key=lambda p: abs(p.x - x)).z - 0.3
        string = K.tube([Vector((x, 2.5, bz)), Vector((x + 0.03, 2.5, bz - drop * 0.6)), Vector((x + 0.05, 2.5, bz - drop))], 0.025, 4)
        a.add(string, "charcoal_iron")

        def warp(u, v, s=tilt):
            return (0.0, 0.05 * math.sin(u * 3.0 + v * 2.0), 0.0)

        tag = sheet(0.5, 0.95, 0.03, 3, 3, warp)
        a.add(tag, "aged_cream", (x + 0.05, 2.5, bz - drop - 0.45), (0, tilt, 0))
        tags.append((x, bz - drop - 0.45))
    return a


def moon_glass():
    a = K.Asset("MASTERY_MoonGlass")
    a.add(K.cyl(MOON_R, MOON_R, 0.08, 24), "aged_cream", (MOON.x, MOON.y + 0.04, MOON.z), (90, 0, 0))
    return a


# ------------------------------------------------------------------------------------------------
# Build, validate, export
# ------------------------------------------------------------------------------------------------


def roblox(v):
    """Blender (x, y, z) -> Roblox (X, Y up, Z) as the FBX export maps it (front -Y -> -Z)."""
    return [round(-v[0], 3), round(v[2], 3), round(v[1], 3)]


def bounds(obj):
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    lo, hi = Vector((min(xs), min(ys), min(zs))), Vector((max(xs), max(ys), max(zs)))
    centre = (lo + hi) / 2
    size = hi - lo
    return {"centreFromPivot": roblox(centre), "sizeStuds": [round(size.x, 3), round(size.z, 3), round(size.y, 3)]}


def export(objs, name, mat, empties=()):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    for o in objs:
        o.data.materials.clear()  # material-free: Studio reuses the uploaded kit atlas
    bpy.ops.object.select_all(action="DESELECT")
    for o in list(objs) + list(empties):
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(EXPORT_DIR, name + ".fbx"),
        use_selection=True,
        object_types={"MESH", "EMPTY"},
        global_scale=0.01,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        axis_forward="-Z",
        axis_up="Y",
        use_mesh_modifiers=False,
        mesh_smooth_type="FACE",
        bake_anim=False,
        path_mode="COPY",
        embed_textures=False,
    )
    for o in objs:
        o.data.materials.append(mat)


def build_assets(mat):
    objs = {}
    report = []
    total = 0
    mantle_asset, sockets, plaque_centre, plaque_tilt = mantle()
    assets = [mantle_asset, rear(), moon_glass(), seal()]
    for i, c in enumerate(CANDLES, start=1):
        assets.append(candle_mesh(c, i))
    wick_asset, wick_tip = wick_template()
    flame_asset = flame_template()
    assets += [wick_asset, flame_asset]
    for asset in assets:
        asset.pivot = "stage"  # every piece shares the stand pivot (the templates their own base)
        bmesh.ops.triangulate(asset.bm, faces=asset.bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
        obj = K.finalize(asset, mat)
        if asset.name.startswith(("MASTERY_Candle", "MASTERY_Flame", "MASTERY_Seal")):
            for poly in obj.data.polygons:  # wax and flame read soft, never faceted
                poly.use_smooth = True
        entry = K.validate(obj, asset)
        budget = BUDGETS.get(asset.name, CANDLE_BUDGET)
        entry["budget"] = budget
        entry["problems"] = [p for p in entry["problems"] if "budget" not in p]
        if entry["triangles"] > budget:
            entry["problems"].append(f"{entry['triangles']} tris over the {budget} budget")
        entry["result"] = "PASS" if not entry["problems"] else "FAIL"
        entry.update(bounds(obj))
        entry["export"] = "art/export/mastery/%s.fbx" % asset.name
        objs[asset.name] = obj
        report.append(entry)
        if asset.name not in ("MASTERY_Wick", "MASTERY_Flame"):
            total += entry["triangles"]
        print(f"MASTERY {entry['result']} {asset.name}: {entry['triangles']} tris {entry['problems']}")
    return objs, report, total, sockets, plaque_centre, plaque_tilt, wick_tip


def candle_data(wick_tip):
    """Per candle, in Roblox model space from the shared pivot: the wick's base, its tip (the
    flame's base), the wick's up direction and the candle's lean."""
    out = []
    for i, c in enumerate(CANDLES, start=1):
        frame = candle_frame(c)
        base_local = wick_base_local(c)
        bend = Matrix.Rotation(math.radians(c["wick"]), 4, "Y")
        wick_m = frame @ Matrix.Translation(base_local) @ bend
        base = wick_m @ Vector((0, 0, 0))
        tip = wick_m @ wick_tip
        up = (wick_m.to_3x3() @ Vector((0, 0, 1))).normalized()
        right = (wick_m.to_3x3() @ Vector((1, 0, 0))).normalized()
        foot = frame @ Vector((0, 0, 0))
        out.append({
            "index": i,
            "numeral": ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][i - 1],
            "part": "Candle%02d" % i,
            "milestone": i in MILESTONE,
            "heightStuds": c["h"],
            "radiusStuds": c["r"],
            "leanDegrees": c["lean"],
            "wickDegrees": c["wick"],
            "base": c["base"],
            "drips": c["drips"],
            "footFromPivot": roblox(foot),
            "wickBaseFromPivot": roblox(base),
            "wickTipFromPivot": roblox(tip),
            "wickUp": [round(-up.x, 4), round(up.z, 4), round(up.y, 4)],
            "wickRight": [round(-right.x, 4), round(right.z, 4), round(right.y, 4)],
        })
    return out


# ------------------------------------------------------------------------------------------------
# Review scene: lights, flames, the monster proxy
# ------------------------------------------------------------------------------------------------


def emission_material(name, rgb, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*rgb, 1)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def srgb(r, g, b):
    return tuple((c / 255.0) ** 2.2 for c in (r, g, b))


def wax_material(name, rgb, glow):
    """Render stand-ins for the runtime wax colours (UX/MasteryShrineView.WAX)."""
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*srgb(*rgb), 1)
    bsdf.inputs["Roughness"].default_value = 0.42
    bsdf.inputs["Emission Color"].default_value = (*srgb(*rgb), 1)
    bsdf.inputs["Emission Strength"].default_value = glow
    return mat


WAX = {"unlit": (172, 174, 196), "current": (214, 196, 176), "lit": (246, 226, 188)}


def place_review_flames(objs, candles, lit, current):
    """Flame and wick copies on the candles for the renders (lit ones burn, the current one has an
    ember on its wick), and the wax coloured by state the way runtime colours it. Returns the
    objects to remove afterwards."""
    made = []
    flame_mat = emission_material("M_ReviewFlame", (1.0, 0.6, 0.2), 3.2)
    core_mat = emission_material("M_ReviewCore", (1.0, 0.88, 0.6), 6.0)
    ember_mat = emission_material("M_ReviewEmber", (1.0, 0.45, 0.12), 18.0)
    wax = {k: wax_material("M_Wax_" + k, v, 0.12 if k == "lit" else 0.0) for k, v in WAX.items()}
    wick = objs["MASTERY_Wick"]
    flame = objs["MASTERY_Flame"]
    for c in candles:
        state = "lit" if c["index"] <= lit else "current" if c["index"] == current else "unlit"
        body = objs["MASTERY_Candle%02d" % c["index"]]
        body.data.materials.clear()
        body.data.materials.append(wax[state])
        base = Vector((-c["wickBaseFromPivot"][0], c["wickBaseFromPivot"][2], c["wickBaseFromPivot"][1]))
        tip = Vector((-c["wickTipFromPivot"][0], c["wickTipFromPivot"][2], c["wickTipFromPivot"][1]))
        up = Vector((-c["wickUp"][0], c["wickUp"][2], c["wickUp"][1]))
        w = wick.copy()
        w.name = "REVIEW_Wick%02d" % c["index"]
        w.matrix_world = Matrix.Translation(base) @ up.to_track_quat("Z", "Y").to_matrix().to_4x4()
        w.hide_render = False
        bpy.context.scene.collection.objects.link(w)
        made.append(w)
        if c["index"] <= lit:
            big = 1.25 if c["milestone"] else 1.0
            f = flame.copy()
            f.data = flame.data.copy()
            f.data.materials.clear()
            f.data.materials.append(flame_mat)
            f.name = "REVIEW_Flame%02d" % c["index"]
            f.location = tip
            f.scale = (big, big, big)
            f.hide_render = False
            bpy.context.scene.collection.objects.link(f)
            core = flame.copy()
            core.data = flame.data.copy()
            core.data.materials.clear()
            core.data.materials.append(core_mat)
            core.name = "REVIEW_Core%02d" % c["index"]
            core.location = tip + Vector((0, -0.02, 0.01))
            core.scale = (big * 0.55, big * 0.55, big * 0.6)
            core.hide_render = False
            bpy.context.scene.collection.objects.link(core)
            light = K.warm_light(tip + Vector((0, -0.25, 0.3)), energy=110 if c["milestone"] else 70, radius=0.15)
            made += [f, core, light]
        elif c["index"] == current:
            mesh = bpy.data.meshes.new("REVIEW_Ember")
            bm = K.sphere(0.05, 6, 4)
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(ember_mat)
            e = bpy.data.objects.new("REVIEW_Ember%02d" % c["index"], mesh)
            e.location = tip
            bpy.context.scene.collection.objects.link(e)
            light = K.warm_light(tip + Vector((0, -0.1, 0.05)), energy=3, radius=0.05)
            light.data.color = (1.0, 0.55, 0.25)
            made += [e, light]
    return made


def load_monster(kind, at):
    """The real default skin as the render-only scale figure (appended, never saved). Its texture
    paths are re-pointed into this checkout. Returns the objects to remove."""
    path = MONSTER_BLEND % (kind, kind.capitalize())
    if not os.path.exists(path):
        return []
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects]
    out = []
    rig = None
    for o in dst.objects:
        if o is None:
            continue
        if o.type not in ("MESH", "ARMATURE"):
            bpy.data.objects.remove(o)
            continue
        bpy.context.scene.collection.objects.link(o)
        o.name = "REVIEW_" + o.name
        out.append(o)
        if o.type == "ARMATURE":
            rig = o
    for img in bpy.data.images:
        fp = img.filepath.replace("\\", "/")
        key = "/art/textures/"
        if key in fp:
            img.filepath = os.path.join(REPO, "art", "textures", fp.split(key, 1)[1])
            try:
                img.reload()
            except RuntimeError:
                pass
    if rig:
        rig.location = at
    return out


def setup_scene():
    scene = K.setup_render_scene()
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    ground = bpy.data.materials.get("M_RenderGround")
    if ground:
        bsdf = next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Roughness"].default_value = 1.0
        bsdf.inputs["Base Color"].default_value = (0.03, 0.026, 0.045, 1)
    return scene


def moon_light():
    """The moon behind the window: an area light washing the rear wall and rimming the monster."""
    light = bpy.data.lights.new("MoonBack", "AREA")
    light.energy = 260
    light.size = 5.0
    light.color = (0.66, 0.74, 1.0)
    obj = bpy.data.objects.new("MoonBack", light)
    obj.location = (MOON.x, MOON.y - 1.2, MOON.z + 0.3)
    obj.rotation_euler = (Vector((0, -1.5, 3.4)) - obj.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(obj)
    return obj


# The runtime framings (src/shared/UX/MasteryShrineView.luau FRAMINGS, Roblox space there): a box
# (centre, width, height) the camera keeps in view at any aspect, a vertical FOV, a pitch (degrees
# the eye sits above the box centre) and a yaw (degrees the eye swings to the viewer's right).
FRAMINGS = {
    "portrait": dict(centre=(0.0, -0.8, 4.55), width=16.4, height=10.9, fov=30, pitch=6, yaw=4),
    "row": dict(centre=(0.0, -1.6, 4.2), width=16.8, height=5.4, fov=22, pitch=7, yaw=0),
    "mastered": dict(centre=(0.15, -0.6, 5.6), width=17.4, height=13.0, fov=30, pitch=5, yaw=0),
    "focus": dict(width=5.8, height=3.9, fov=26, pitch=7, yaw=9, lift=-0.35, inward=0.9),
}


def frame(kind, aspect, flame=None):
    spec = dict(FRAMINGS[kind])
    if kind == "focus":
        # Centred a little inside the candle (toward the monster) and a little below the flame
        # (the whole candle in view); the eye swings out to the candle's side so the monster and
        # the moon stand behind it.
        side = 1 if flame.x > 0 else -1
        spec["centre"] = (flame.x - spec["inward"] * side, flame.y, flame.z + spec["lift"])
        spec["yaw"] = spec["yaw"] * side
    half = math.tan(math.radians(spec["fov"]) / 2)
    dist = max(spec["height"] / 2 / half, spec["width"] / 2 / (half * aspect))
    p, y = math.radians(spec["pitch"]), math.radians(spec["yaw"])
    direction = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
    centre = Vector(spec["centre"])
    return centre + direction * dist, centre, spec["fov"]


def render(name, eye, target, fov, aspect=16 / 9):
    scene = bpy.context.scene
    scene.render.resolution_x = 1600
    scene.render.resolution_y = int(round(1600 / aspect))
    sensor_h = 36.0 / aspect
    lens = (sensor_h / 2) / math.tan(math.radians(fov) / 2)
    K.render(name, tuple(eye), tuple(target), lens=lens)


def render_framing(name, kind, aspect=16 / 9, flame=None):
    eye, target, fov = frame(kind, aspect, flame)
    render(name, eye, target, fov, aspect)


def add_sockets(objs, candles, plaque_centre):
    """Named empties for the FBX (Wax foot, wick base, flame socket per candle; the monster's
    stand and the plaque on the mantle). The runtime does not depend on them (it reads the same
    points from MasteryShrineView), they make the import self-describing."""
    made = []

    def empty(name, parent, at):
        e = bpy.data.objects.new(name, None)
        e.empty_display_size = 0.15
        e.location = at
        bpy.context.scene.collection.objects.link(e)
        e.parent = parent
        made.append(e)

    def blender(v):
        return Vector((-v[0], v[2], v[1]))

    for c in candles:
        body = objs["MASTERY_Candle%02d" % c["index"]]
        empty("Candle%02d_Wax" % c["index"], body, blender(c["footFromPivot"]))
        empty("Candle%02d_Wick" % c["index"], body, blender(c["wickBaseFromPivot"]))
        empty("Candle%02d_FlameSocket" % c["index"], body, blender(c["wickTipFromPivot"]))
    empty("MonsterStand", objs["MASTERY_Mantle"], Vector((0, 0, STAND_Z)))
    empty("PlaqueSocket", objs["MASTERY_Mantle"], Vector(plaque_centre))
    return made


def flame_point(candles, index):
    c = candles[index - 1]
    tip = c["wickTipFromPivot"]
    return Vector((-tip[0], tip[2], tip[1]))


def review(objs, candles):
    seal_obj = objs["MASTERY_Seal"]

    def state(lit, current, seal=False):
        seal_obj.hide_render = not seal
        return place_review_flames(objs, candles, lit, current)

    def clear(made):
        for o in made:
            bpy.data.objects.remove(o)

    figure = load_monster("werewolf", (0.0, 0.0, STAND_Z))
    made = state(0, 1)
    render_framing("MasteryShrine_Portrait_Unlit", "portrait")
    clear(made)
    made = state(2, 3)
    render_framing("MasteryShrine_Portrait_Lit", "portrait")
    render_framing("MasteryShrine_Row", "row", aspect=4.5)
    clear(made)
    made = state(3, 4)
    render_framing("MasteryShrine_Focus_III", "focus", flame=flame_point(candles, 3))
    render("MasteryShrine_ThreeQuarter", (-13.5, -15.5, 8.8), (0.0, 0.0, 4.6), 32)
    clear(made)
    made = state(10, 0, seal=True)
    render_framing("MasteryShrine_Mastered", "mastered")
    render_framing("MasteryShrine_Focus_X", "focus", flame=flame_point(candles, 10))
    clear(made)
    clear(figure)
    figure = load_monster("witch", (0.0, 0.0, STAND_Z))
    made = state(5, 6)
    render_framing("MasteryShrine_Portrait_Witch", "portrait")
    clear(made)
    clear(figure)
    made = state(4, 5)
    render("MasteryShrine_Front", (0.0, -31.0, 7.4), (0.0, 0.0, 7.1), 30)
    clear(made)


# ------------------------------------------------------------------------------------------------
# Design sheet (docs/art/reference/mastery/MasteryShrine_DesignSheet.png)
# ------------------------------------------------------------------------------------------------

# UI safe areas in the Locker framing, as fractions of the view (u right, v DOWN from the top):
# mirrored by UX/MasteryShrineView.SAFE.
SAFE = {
    "NAME": (0.03, 0.04, 0.36, 0.2),
    "CANDLES": (0.66, 0.04, 0.97, 0.2),
    "MASTERED / PLAQUE": (0.36, 0.84, 0.64, 0.98),
}
HIT_MIN = 0.0275  # half-width floor as a share of the view width (44 px of 1600)


def hit_boxes(candles, aspect=16 / 9):
    """The candle hit targets in the portrait framing (u right, v UP, 0..1): each spans its
    candle from the foot to above the flame, as wide as half the gap to its neighbours allows,
    never narrower than HIT_MIN. Mirrors UX/MasteryShrineView.hitBoxes."""
    scene = bpy.context.scene
    eye, target, fov = frame("portrait", aspect)
    cam_data = bpy.data.cameras.new("HitCam")
    cam_data.sensor_fit = "VERTICAL"
    cam_data.sensor_height = 24
    cam_data.lens = 12 / math.tan(math.radians(fov) / 2)
    cam = bpy.data.objects.new("HitCam", cam_data)
    cam.location = eye
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    old = (scene.render.resolution_x, scene.render.resolution_y)
    scene.render.resolution_x, scene.render.resolution_y = 1600, int(1600 / aspect)
    bpy.context.view_layer.update()
    from bpy_extras.object_utils import world_to_camera_view
    feet, tops = [], []
    for c in candles:
        foot = c["footFromPivot"]
        tip = c["wickTipFromPivot"]
        feet.append(world_to_camera_view(scene, cam, Vector((-foot[0], foot[2], foot[1]))))
        tops.append(world_to_camera_view(scene, cam, Vector((-tip[0], tip[2], tip[1] + 0.62))))
    boxes = []
    for i in range(len(candles)):
        u = (feet[i].x + tops[i].x) / 2
        gaps = []
        if i > 0:
            gaps.append(abs(u - (feet[i - 1].x + tops[i - 1].x) / 2))
        if i < len(candles) - 1:
            gaps.append(abs((feet[i + 1].x + tops[i + 1].x) / 2 - u))
        half = max(HIT_MIN, min(gaps) / 2 * 0.96)
        boxes.append((u - half, feet[i].y - 0.02, u + half, tops[i].y + 0.02))
    bpy.data.objects.remove(cam)
    scene.render.resolution_x, scene.render.resolution_y = old
    return boxes


def lineup(objs, candles, picks, spacing):
    """Copies of candles standing in a row on the ground (render only): picks = [(index, state)]."""
    made = []
    flame_mat = emission_material("M_ReviewFlame", (1.0, 0.6, 0.2), 3.2)
    core_mat = emission_material("M_ReviewCore", (1.0, 0.88, 0.6), 6.0)
    ember_mat = emission_material("M_ReviewEmber", (1.0, 0.45, 0.12), 18.0)
    wax = {k: wax_material("M_Wax_" + k, v, 0.12 if k == "lit" else 0.0) for k, v in WAX.items()}
    for slot, (index, state) in enumerate(picks):
        c = candles[index - 1]

        def b(v):
            return Vector((-v[0], v[2], v[1]))

        foot = b(c["footFromPivot"])
        offset = Vector(((slot - (len(picks) - 1) / 2) * spacing, 0, 0)) - foot
        body = objs["MASTERY_Candle%02d" % index].copy()
        body.data = body.data.copy()
        body.data.materials.clear()
        body.data.materials.append(wax["lit" if state in ("lit", "milestone") else state])
        body.location = offset
        body.hide_render = False
        body.name = "REVIEW_Line%02d" % slot
        bpy.context.scene.collection.objects.link(body)
        made.append(body)
        if c["milestone"]:
            # The collar and numeral live on the mantle; a stand-in ring for the lineup.
            ringmesh = bpy.data.meshes.new("REVIEW_Collar")
            bm = K.cyl(c["radiusStuds"] * 1.16, c["radiusStuds"] * 1.13, 0.26, 10)
            bm.to_mesh(ringmesh)
            bm.free()
            ringmesh.materials.append(emission_material("M_ReviewGold", (0.55, 0.42, 0.2), 0.6))
            ring = bpy.data.objects.new("REVIEW_Collar%02d" % slot, ringmesh)
            ring.location = foot + offset + Vector((0, 0, 0.34 * c["heightStuds"]))
            bpy.context.scene.collection.objects.link(ring)
            made.append(ring)
        base = b(c["wickBaseFromPivot"]) + offset
        tip = b(c["wickTipFromPivot"]) + offset
        up = Vector((-c["wickUp"][0], c["wickUp"][2], c["wickUp"][1]))
        w = objs["MASTERY_Wick"].copy()
        w.matrix_world = Matrix.Translation(base) @ up.to_track_quat("Z", "Y").to_matrix().to_4x4()
        w.hide_render = False
        w.name = "REVIEW_LineWick%02d" % slot
        bpy.context.scene.collection.objects.link(w)
        made.append(w)
        if state in ("lit", "milestone"):
            big = 1.3 if state == "milestone" else 1.0
            for name, m, s, lift in (("Flame", flame_mat, big, 0.0), ("Core", core_mat, big * 0.55, 0.01)):
                f = objs["MASTERY_Flame"].copy()
                f.data = f.data.copy()
                f.data.materials.clear()
                f.data.materials.append(m)
                f.location = tip + Vector((0, -0.02 if name == "Core" else 0, lift))
                f.scale = (s, s, s * (1.1 if name == "Core" else 1))
                f.hide_render = False
                f.name = "REVIEW_Line%s%02d" % (name, slot)
                bpy.context.scene.collection.objects.link(f)
                made.append(f)
            made.append(K.warm_light(tip + Vector((0, -0.6, 0.2)), energy=40, radius=0.1))
        elif state == "current":
            mesh = bpy.data.meshes.new("REVIEW_LineEmber")
            bm = K.sphere(0.05, 6, 4)
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(ember_mat)
            e = bpy.data.objects.new("REVIEW_LineEmber%02d" % slot, mesh)
            e.location = tip
            bpy.context.scene.collection.objects.link(e)
            made.append(e)
    return made


def ortho_render(name, centre, width, aspect):
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("Cam_" + name)
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = width
    cam = bpy.data.objects.new("Cam_" + name, cam_data)
    cam.location = (centre[0], -20, centre[1])
    cam.rotation_euler = (math.radians(90), 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x = 1600
    scene.render.resolution_y = int(1600 / aspect)
    scene.render.filepath = os.path.join(RENDER_DIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)


def design_sheet(objs, candles):
    scene = bpy.context.scene
    shrine = [o for n, o in objs.items()]
    seal_obj = objs["MASTERY_Seal"]
    # A: the front silhouette (the shrine and the Werewolf as flat ink against a moonlit sky).
    figure = load_monster("werewolf", (0.0, 0.0, STAND_Z))
    seal_obj.hide_render = True
    sil = bpy.data.materials.new("M_Silhouette")
    sil.use_nodes = True
    bsdf = next(n for n in sil.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.012, 0.01, 0.018, 1)
    bsdf.inputs["Roughness"].default_value = 1
    layer = bpy.context.view_layer
    layer.material_override = sil
    bg = scene.world.node_tree.nodes.get("Background")
    old_bg = tuple(bg.inputs["Color"].default_value)
    bg.inputs["Color"].default_value = (0.3, 0.27, 0.42, 1)
    ground = bpy.data.objects.get("RenderGround")
    if ground:
        ground.hide_render = True
    render("Sheet_Silhouette", (0.0, -31.0, 7.4), (0.0, 0.0, 7.1), 30)
    layer.material_override = None
    bg.inputs["Color"].default_value = old_bg
    for o in figure:
        bpy.data.objects.remove(o)
    # E and F: the candle family and the states, alone on a plain night.
    for o in shrine:
        o.hide_render = True
    bg.inputs["Color"].default_value = (0.05, 0.042, 0.075, 1)
    made = lineup(objs, candles, [(i, "unlit") for i in range(1, 11)], 1.25)
    ortho_render("Sheet_Family", (0.0, 1.45), 13.6, 3.2)
    for o in made:
        bpy.data.objects.remove(o)
    made = lineup(objs, candles, [(4, "unlit"), (4, "current"), (4, "lit"), (5, "milestone")], 1.6)
    ortho_render("Sheet_States", (0.0, 1.4), 8.6, 3.2)
    for o in made:
        bpy.data.objects.remove(o)
    bg.inputs["Color"].default_value = old_bg
    for o in shrine:
        o.hide_render = False
    objs["MASTERY_Wick"].hide_render = True
    objs["MASTERY_Flame"].hide_render = True
    if ground:
        ground.hide_render = False
    boxes = hit_boxes(candles)
    import mastery_sheet as SHEET
    swatches = [(name, tuple(c / 255 for c in top)) for name, _low, top, _r, _e in K.SWATCHES
                if name in ("dark_wood", "plum_bark", "old_gold", "aged_cream", "charcoal_iron", "plum_siding",
                            "teal_plaster", "ink_shingle", "moss_stone", "door_plum", "bone_stone")]
    swatches.append(("wax (runtime)", tuple(c / 255 for c in WAX["unlit"])))
    SHEET.compose(
        os.path.join(SHEET_DIR, "MasteryShrine_DesignSheet.png"),
        {
            "silhouette": os.path.join(RENDER_DIR, "Sheet_Silhouette.png"),
            "three_quarter": os.path.join(RENDER_DIR, "MasteryShrine_ThreeQuarter.png"),
            "witch": os.path.join(RENDER_DIR, "MasteryShrine_Portrait_Witch.png"),
            "portrait": os.path.join(RENDER_DIR, "MasteryShrine_Portrait_Lit.png"),
            "family": os.path.join(RENDER_DIR, "Sheet_Family.png"),
            "states": os.path.join(RENDER_DIR, "Sheet_States.png"),
            "mastered": os.path.join(RENDER_DIR, "MasteryShrine_Mastered.png"),
        },
        {"safe": SAFE, "swatches": swatches},
        boxes,
    )
    return boxes


def main():
    if not bpy.app.background:
        raise SystemExit("build_mastery_shrine.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    mat = kit_material()
    K.EXPORT_DIR = EXPORT_DIR
    objs, report, total, sockets, plaque_centre, plaque_tilt, wick_tip = build_assets(mat)
    print(f"MASTERY TOTAL {total} tris (budget {TRIANGLE_BUDGET})")
    if total > TRIANGLE_BUDGET:
        raise SystemExit("over the shrine triangle budget")
    candles = candle_data(wick_tip)
    sockets_made = add_sockets(objs, candles, plaque_centre)
    shrine_objs = [o for n, o in objs.items() if n not in ("MASTERY_Wick", "MASTERY_Flame")]
    for name, obj in objs.items():
        export([obj], name, mat)
    export(shrine_objs, "MASTERY_Shrine", mat, empties=sockets_made)

    # Review renders --------------------------------------------------------------------------
    K.RENDER_DIR = RENDER_DIR
    setup_scene()
    moon_mat = emission_material("M_ReviewMoon", (0.8, 0.8, 0.93), 1.15)
    moon = objs["MASTERY_MoonGlass"]
    moon.data.materials.clear()
    moon.data.materials.append(moon_mat)
    for key in ("MASTERY_Wick", "MASTERY_Flame"):
        objs[key].hide_render = True
        objs[key].location = (0, 0, -50)
    seal_obj = objs["MASTERY_Seal"]
    moon_light()
    review(objs, candles)
    boxes = design_sheet(objs, candles)

    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "RenderGround" or o.name.startswith("REVIEW_"):
            bpy.data.objects.remove(o)
    seal_obj.hide_render = False
    for i in range(1, 11):
        body = objs["MASTERY_Candle%02d" % i]
        body.data.materials.clear()
        body.data.materials.append(mat)
    moon.data.materials.clear()
    moon.data.materials.append(mat)
    objs["MASTERY_Wick"].location = (0, 0, 0)
    objs["MASTERY_Flame"].location = (0, 0, 0)
    objs["MASTERY_Wick"].hide_render = False
    objs["MASTERY_Flame"].hide_render = False
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    write_manifest(report, total, candles, plaque_centre, plaque_tilt, wick_tip, boxes)
    print("MASTERY DONE")


def write_manifest(report, total, candles, plaque_centre, plaque_tilt, wick_tip, boxes):
    by_name = {e["name"]: e for e in report}

    def cam(kind):
        spec = dict(FRAMINGS[kind])
        if "centre" in spec:
            spec["centre"] = roblox(spec["centre"])
        eye, target, fov = frame(kind, 16 / 9, flame_point(candles, 3) if kind == "focus" else None)
        spec["at16x9"] = {"eye": roblox(eye), "target": roblox(target), "fovDegrees": fov}
        return spec

    manifest = {
        "asset": "MasteryShrine",
        "role": "The Mastery shrine, the Candle Moon (Presentation/Mastery/MasteryShrinePresenter); replaces the 2D TEMP candle shelf",
        "builder": "tools/blender/mastery/build_mastery_shrine.py",
        "source": "art/blender/mastery/MasteryShrine.blend",
        "atlas": {"color": "rbxassetid://110862611782267", "roughness": "rbxassetid://103757705399792",
                  "note": "the Crooked Suburb kit atlas (pass 1), already uploaded; these meshes use its swatch UVs. No new texture."},
        "imported": False,
        "axes": "Roblox model space from the shared pivot (the monster's stand point on the ground): X, Y up, Z; front -Z; the viewer's right is -X",
        "triangles": total,
        "triangleBudget": TRIANGLE_BUDGET,
        "standFromPivot": roblox((0.0, 0.0, STAND_Z)),
        "importFile": "art/export/mastery/MASTERY_Shrine.fbx",
        "templateFiles": {"CandleWick": "art/export/mastery/MASTERY_Wick.fbx", "CandleFlame": "art/export/mastery/MASTERY_Flame.fbx"},
        "contract": {
            "container": "ReplicatedStorage.MasteryKit (assets/mastery/MasteryKit.rbxmx)",
            "model": "MasteryShrine",
            "primaryPart": "Mantle",
            "parts": ["Mantle", "Rear", "MoonGlass", "Seal"] + ["Candle%02d" % i for i in range(1, 11)],
            "templates": ["CandleWick", "CandleFlame"],
            "rename": {**{e["name"]: e["name"].replace("MASTERY_", "") for e in report},
                       "MASTERY_Wick": "CandleWick", "MASTERY_Flame": "CandleFlame"},
            "surfaceAppearance": "the kit SurfaceAppearance on Mantle, Rear, Seal and CandleWick. NOT on MoonGlass, "
                                 "CandleFlame or Candle01-10: runtime colours those (wax by state, Neon flame and moon)",
            "note": "Import MASTERY_Shrine.fbx with 'Set Pivot to Scene Origin' and keep the parts where they land "
                    "(the code finds the pivot from Mantle's centre, centreFromPivot below). Import MASTERY_Wick.fbx and "
                    "MASTERY_Flame.fbx alone and put them in the kit as CandleWick and CandleFlame (anywhere: the code "
                    "places clones). Every MeshPart: Anchored, CanCollide/CanTouch/CanQuery off, CastShadow off. No "
                    "attachments are required: wick, flame and plaque points are in this manifest and in "
                    "src/shared/UX/MasteryShrineView.luau.",
        },
        "plaque": {"centreFromPivot": roblox(plaque_centre), "tiltDegrees": plaque_tilt, "sizeStuds": [2.15, 0.72]},
        "moon": {"centreFromPivot": roblox(MOON), "radiusStuds": MOON_R},
        "wickTemplate": {"tipFromBase": roblox(wick_tip), "centreFromPivot": by_name["MASTERY_Wick"]["centreFromPivot"]},
        "flameTemplate": {"centreFromPivot": by_name["MASTERY_Flame"]["centreFromPivot"], "sizeStuds": by_name["MASTERY_Flame"]["sizeStuds"]},
        "framings": {
            "note": "centre is Roblox model space; width/height in studs kept in view at any aspect; fov vertical; "
                    "pitch = degrees the eye sits above the centre; yaw = degrees the eye swings to the viewer's right "
                    "(focus: toward the middle, centred on the candle's flame + lift)",
            **{k: cam(k) for k in FRAMINGS},
        },
        "lights": {
            "note": "ViewportFrames render one directional light and ambient only: these are the review lights; runtime "
                    "maps them to LightDirection/LightColor/Ambient (UX/MasteryShrineView.lighting) and flame halos",
            "moonBack": {"at": roblox((MOON.x, MOON.y - 1.2, MOON.z + 0.3)), "color": [168, 189, 255]},
            "candleWarm": [255, 199, 122],
        },
        "ui": {
            "note": "Locker (portrait) framing at 16:9. safe: (u0, v0, u1, v1) with v DOWN from the top; hitBoxes: "
                    "(u0, v0, u1, v1) with v UP from the bottom, one per candle I..X (UX/MasteryShrineView mirrors both)",
            "safe": {k: list(v) for k, v in SAFE.items()},
            "hitMinHalfWidth": HIT_MIN,
            "hitBoxesPortrait16x9": [[round(x, 4) for x in b] for b in boxes],
        },
        "wax": {k: list(v) for k, v in WAX.items()},
        "candles": candles,
        "pieces": report,
    }
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(manifest, fh, indent=2)
        fh.write("\n")


if __name__ == "__main__":
    main()
