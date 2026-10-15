"""The postmatch Top 3 stage: a crooked little storybook theatre the three best monsters stand on.
Background Blender only:

  blender -b --factory-startup --python tools/blender/top3/build_top3_stage.py

Pieces (one mesh each, all sharing ONE pivot: the stage centre on the ground, so they import
already assembled):
  TOP3_Floor     the stage deck: warped boards over a bowed thrust front, an ink-dark apron and an
                 old-gold lip
  TOP3_Backdrop  a painted flat at the back: a swagged night curtain, a crooked skyline cut-out
                 (leaning houses, the bell tower), a crescent moon and candle-lit windows
  TOP3_Plinth1   the winner's plinth, centre and tallest: plum body, old-gold cap trim, a blank
                 medallion (the UI prints the shared rank there, so a tie never shows a wrong
                 number), Curl brackets and two drip candles
  TOP3_Plinth2   2nd, the viewer's left: bone-stone trim
  TOP3_Plinth3   3rd, the viewer's right, lowest: bronze trim
  TOP3_Arch      the warped proscenium: leaning posts, a sagging arched beam, a scalloped plum
                 valance, gathered side curtains, Curl finials and a crescent keystone
  TOP3_Lanterns  a sagging lantern string across the arch with six paper lanterns
  TOP3_Candles   the candle trim along the deck's front lip

The Crooked Suburb kit atlas (tools/blender/environment/crooked_suburb/build_kit.py swatches; the
uploaded colour 110862611782267 and roughness 103757705399792), so only the meshes are new and the
stage reads as part of the same town. No glowing pumpkin orange (reserved for the objective).
Units: studs, Z up, front = -Y (Roblox -Z after export), viewer's left = -X here (Roblox +X).

Writes:
  art/blender/top3/Top3Stage.blend                     (source, LFS)
  art/export/top3/TOP3_*.fbx                           (gitignored, regenerated; material-free)
  art/export/top3/TOP3_Stage.fbx                       (every piece in one file: the import file)
  docs/art/review/top3/Top3Stage_*.png                 (review renders, LFS)
  docs/art/reference/Top3Stage_DesignSheet.png         (silhouette sheet, LFS)
  assets/top3/stage.json                               (validation + import manifest)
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
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb"))
import build_kit as K  # noqa: E402

BLEND = os.path.join(REPO, "art", "blender", "top3", "Top3Stage.blend")
EXPORT_DIR = os.path.join(REPO, "art", "export", "top3")
REVIEW_DIR = os.path.join(REPO, "docs", "art", "review", "top3")
REFERENCE_DIR = os.path.join(REPO, "docs", "art", "reference")
MANIFEST = os.path.join(REPO, "assets", "top3", "stage.json")
KIT_TEX = os.path.join(REPO, "art", "textures", "environment", "crooked_suburb")

TRIANGLE_BUDGET = 8000  # the whole stage
DECK_TOP = 1.2  # the boards' top above the ground
HALF_W = 14.0  # the deck's half width
BACK_Y = 6.5
FRONT_Y = -6.0  # the deck front at the sides; the centre bows out further
BOW = 1.6
POST_X = 14.6
POST_Y = -5.2

# Plinths: key, x (viewer's left is -X), y, height above the deck, width, depth, yaw (deg, toward
# the centre), lean, body swatch, trim swatch.
PLINTHS = [
    ("TOP3_Plinth1", 1, 0.0, 0.0, 4.8, 4.8, 4.2, 0.0, 0.16, "door_plum", "old_gold"),
    ("TOP3_Plinth2", 2, -7.8, 0.8, 3.4, 4.3, 3.8, 7.0, -0.2, "plum_siding", "bone_stone"),
    ("TOP3_Plinth3", 3, 7.8, 0.8, 2.4, 4.3, 3.8, -8.0, 0.18, "teal_plaster", "bell_bronze"),
]

rnd = random.Random(1103)


def kit_material():
    imgs = []
    for name in ("CS_Kit_Color", "CS_Kit_Roughness", "CS_Kit_Emissive"):
        img = bpy.data.images.load(os.path.join(KIT_TEX, name + ".png"))
        if name == "CS_Kit_Roughness":
            img.colorspace_settings.name = "Non-Color"
        imgs.append(img)
    return K.kit_material(*imgs)


# ------------------------------------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------------------------------------


def front_y(x):
    """The deck's bowed front edge (a thrust stage): further out at the centre."""
    t = max(-1.0, min(1.0, x / HALF_W))
    return FRONT_Y - BOW * (1 - t * t)


def slab_xz(poly, y0, y1):
    """A flat cut-out: a polygon in (x, z) extruded from y0 to y1 (a painted flat)."""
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


def prism_xy(poly, z0, z1):
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, z0)) for x, y in poly]
    hi = [bm.verts.new((x, y, z1)) for x, y in poly]
    bm.faces.new(lo)
    bm.faces.new(list(reversed(hi)))
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def small_curl(stem, radius, thickness, turns=1.1, sides=5, n=12):
    """The SPOOKSIDE Curl on a tighter budget than build_kit.curl (fewer rings)."""
    pts = K.curl_points(stem, radius, turns, n)
    radii = [thickness * (1 - 0.55 * i / (len(pts) - 1)) for i in range(len(pts))]
    return K.tube(pts, radii, sides)


def candle(a, x, y, z, h, r=0.17, lean=0.0, flame=True):
    """A drip candle standing on z: a wax stick that leans a touch, a wax drip and a flame."""
    a.add(K.deform(K.cyl(r, r * 0.9, h, 7), lean=(lean, 0)), "bone_stone", (x, y, z + h / 2))
    a.add(K.blob(r * 0.55, 1, (1.0, 1.0, 1.6), 0.1, seed=int(x * 7 + y * 3)), "aged_cream",
          (x + r * 0.7 + lean * 0.5, y - r * 0.3, z + h * 0.72))
    if flame:
        a.add(K.cyl(0.1, 0.0, 0.34, 6), "candle_glow", (x + lean, y, z + h + 0.2))


def lantern(a, x, y, z, kind, tilt):
    """A paper lantern hanging from (x, y, z): a short cord, an iron cap, a glowing paper body."""
    a.add(K.cyl(0.03, 0.03, 0.5, 4), "charcoal_iron", (x, y, z - 0.25))
    a.add(K.cyl(0.26, 0.2, 0.18, 6), "charcoal_iron", (x, y, z - 0.55))
    if kind == "round":
        body = K.sphere(0.55, 8, 6)
        bmesh.ops.scale(body, vec=(1.0, 1.0, 0.82), verts=body.verts)
        a.add(body, "candle_glow", (x, y, z - 1.1), (tilt, 0, 0))
        bottom = z - 1.55
    else:
        body = K.deform(K.cyl(0.36, 0.46, 1.15, 8), taper=(0.78, 0.78))
        a.add(body, "candle_glow", (x, y, z - 1.2), (0, tilt, 0))
        bottom = z - 1.8
    a.add(K.cyl(0.2, 0.26, 0.14, 6), "charcoal_iron", (x, y, bottom))
    a.add(K.cyl(0.06, 0.0, 0.3, 4), "door_plum", (x, y, bottom - 0.2))  # tassel


def catenary(x0, x1, z0, z1, sag, y, n):
    pts = []
    for i in range(n + 1):
        t = i / n
        x = x0 + (x1 - x0) * t
        z = z0 + (z1 - z0) * t - sag * 4 * t * (1 - t)
        pts.append(Vector((x, y, z)))
    return pts


# ------------------------------------------------------------------------------------------------
# Pieces
# ------------------------------------------------------------------------------------------------


def floor():
    a = K.Asset("TOP3_Floor")
    # The deck body under the boards: the bowed outline, ink-dark (an apron in shadow).
    outline = [(-HALF_W + 2 * HALF_W * i / 16, 0) for i in range(17)]
    outline = [(x, front_y(x) + 0.2) for x, _ in outline] + [(HALF_W, BACK_Y), (-HALF_W, BACK_Y)]
    a.add(prism_xy(outline, 0.0, DECK_TOP - 0.28), "dark_wood")
    # Boards running front to back, each a little warped, raised, rolled and ragged at the front.
    planks = 14
    pw = 2 * HALF_W / planks
    for i in range(planks):
        cx = -HALF_W + pw * (i + 0.5)
        y0 = front_y(cx) - 0.12 + rnd.uniform(-0.12, 0.08)
        y1 = BACK_Y - 0.05
        length = y1 - y0
        board = K.box(pw - 0.1, length, 0.3, bevel=0.05)
        K.deform(board, sag=rnd.uniform(-0.03, 0.05))
        z = DECK_TOP - 0.15 + rnd.uniform(-0.035, 0.03)
        swatch = "dark_wood" if i % 3 else "plum_bark"
        a.add(board, swatch, (cx, (y0 + y1) / 2, z), (rnd.uniform(-0.5, 0.5), rnd.uniform(-1.1, 1.1), rnd.uniform(-0.4, 0.4)))
    # The old-gold lip that traces the bowed front.
    lip = [Vector((x, front_y(x) - 0.05, DECK_TOP - 0.42)) for x in [-HALF_W + 2 * HALF_W * i / 14 for i in range(15)]]
    a.add(K.tube(lip, 0.13, 5), "old_gold")
    return a


def backdrop():
    a = K.Asset("TOP3_Backdrop")
    y0, y1 = BACK_Y - 0.4, BACK_Y
    # The night curtain: a swagged top edge, a hem that sits on the deck.
    top = []
    for i in range(25):
        t = i / 24
        x = HALF_W - 2 * HALF_W * t
        z = 16.4 - 0.75 * abs(math.sin(math.pi * t * 4)) + 0.25 * math.sin(t * 9)
        top.append((x, z))
    wall = [(-HALF_W, DECK_TOP - 0.1), (HALF_W, DECK_TOP - 0.1)] + top
    a.add(slab_xz(wall, y0, y1), "ink_shingle")
    yc = y0 - 0.25  # cut-outs stand just in front of the curtain
    # A dark treeline, then the crooked skyline in front of it.
    trees = [(-HALF_W + 0.2, DECK_TOP)]
    for i in range(15):
        t = i / 14
        x = -HALF_W + 0.2 + (2 * HALF_W - 0.4) * t
        trees.append((x, 4.6 + 1.1 * math.sin(t * 17) + 0.6 * math.sin(t * 41)))
    trees.append((HALF_W - 0.2, DECK_TOP))
    a.add(slab_xz(trees, yc - 0.15, yc), "moss_foliage")
    houses = [
        # (polygon in x, z, swatch): leaning walls, a sagging gable, a chimney stub.
        ([(-12.6, DECK_TOP), (-8.4, DECK_TOP), (-8.1, 6.4), (-9.6, 8.9), (-10.0, 8.6), (-10.1, 9.5),
          (-10.6, 9.5), (-10.7, 8.2), (-12.9, 6.6)], "plum_siding"),
        ([(-7.4, DECK_TOP), (-4.0, DECK_TOP), (-4.3, 5.4), (-5.4, 7.6), (-7.9, 5.2)], "teal_plaster"),
        ([(4.6, DECK_TOP), (7.6, DECK_TOP), (7.9, 5.8), (6.4, 7.4), (4.3, 6.0)], "plum_siding"),
        # The bell tower: tall, a little twisted lean, a witch-hat spire.
        ([(9.0, DECK_TOP), (11.4, DECK_TOP), (11.6, 9.6), (12.2, 9.8), (10.9, 13.9), (10.2, 14.8),
          (9.9, 13.6), (8.5, 9.9), (9.1, 9.6)], "ink_shingle"),
    ]
    for i, (poly, swatch) in enumerate(houses):
        a.add(slab_xz(poly, yc - 0.45 - 0.05 * i, yc - 0.2), swatch)
    yw = yc - 0.55
    for x, z, w, h in ((-11.3, 4.4, 0.8, 1.1), (-9.4, 3.2, 0.7, 0.9), (-5.7, 3.6, 0.9, 0.8),
                       (6.1, 4.3, 0.7, 1.0), (10.2, 8.4, 0.6, 0.9), (10.3, 5.2, 0.5, 0.7)):
        a.add(K.box(w, 0.2, h, bevel=0.06), "candle_glow", (x, yw, z))
    # The crescent moon: a pale disc with a darker disc bitten out of it.
    a.add(K.cyl(2.1, 2.1, 0.2, 20), "aged_cream", (2.6, yc - 0.3, 12.2), (90, 0, 0))
    a.add(K.cyl(1.8, 1.8, 0.2, 18), "ink_shingle", (3.5, yc - 0.42, 12.6), (90, 0, 0))
    return a


def plinth(key, place, x, y, h, w, d, yaw, lean, body, trim):
    """A crooked two-tier pedestal: a stone foot, a wide lower drum with the medallion, an iron
    band, a narrower upper tier that leans further and twists a touch, and an overhanging cap in
    the place's trim colour with Curl brackets under it."""
    a = K.Asset(key)
    z0 = DECK_TOP
    # Built around its own centre on the deck top, then yawed and moved into place.
    a.add(K.deform(K.box(w + 0.9, d + 0.9, 0.42, bevel=0.15), taper=(0.96, 0.96)), "moss_stone", (0, 0, z0 + 0.21))
    cap_h = 0.45
    body_h = h - 0.42 - cap_h
    low_h = body_h * 0.56
    up_h = body_h - low_h
    low_lean, up_lean = lean * 0.45, lean
    lower = K.deform(K.box(w, d, low_h, bevel=0.16), taper=(0.93, 0.95), lean=(low_lean, 0))
    a.add(lower, body, (0, 0, z0 + 0.42 + low_h / 2))
    band_z = z0 + 0.42 + low_h
    a.add(K.box(w * 0.95, d * 0.97, 0.22, bevel=0.07), "charcoal_iron", (low_lean, 0, band_z))
    uw, ud = w * 0.8, d * 0.84
    upper = K.deform(K.box(uw, ud, up_h, bevel=0.14), taper=(0.92, 0.94), lean=(up_lean - low_lean, 0),
                     twist=3.0 * (1 if lean >= 0 else -1))
    a.add(upper, body, (low_lean, 0, band_z + up_h / 2))
    top = z0 + h
    top_x = up_lean
    cap = K.deform(K.box(uw + 1.0, ud + 0.9, cap_h, bevel=0.15), taper=(0.97, 0.97))
    a.add(cap, trim, (top_x, 0, top - cap_h / 2), (0, (1.0 if place != 3 else -1.2), 0))
    # The medallion on the lower drum: a blank face (the rank is printed over it at runtime, so a
    # tie never shows a wrong number).
    r = min(0.9, 0.42 * low_h + 0.2)
    mz = z0 + 0.42 + low_h * 0.5
    fy = -d / 2 * 0.97 - 0.06
    a.add(K.cyl(r + 0.16, r + 0.16, 0.14, 14), "charcoal_iron", (low_lean * 0.5, fy, mz), (90, 0, 0))
    a.add(K.cyl(r, r * 0.95, 0.18, 14), trim, (low_lean * 0.5, fy - 0.08, mz), (90, 0, 0))
    # Curl brackets under the cap, rolling outward.
    stem = min(0.55, up_h * 0.45)
    for side in (-1, 1):
        c = small_curl(stem, 0.3, 0.09, turns=1.05)
        bx = side * (uw / 2 - 0.15) + top_x * 0.85
        a.add(c, trim, (bx, -ud / 2 - 0.08, top - cap_h - stem - 0.5), (0, 0, 0 if side < 0 else 180))
    if place == 1:
        # Two drip candles on the winner's cap corners.
        for side, hh in ((-1, 1.05), (1, 0.8)):
            candle(a, side * ((uw + 1.0) / 2 - 0.3) + top_x, -(ud + 0.9) / 2 + 0.3, top, hh, 0.2, lean=0.04 * side)
    # Yaw it toward the centre and move it onto its spot.
    m = Matrix.Translation(Vector((x, y, 0))) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    bmesh.ops.transform(a.bm, matrix=m, verts=a.bm.verts)
    top_centre = m @ Vector((top_x, 0, top))
    medallion = m @ Vector((low_lean * 0.5, fy - 0.17, mz))
    return a, top_centre, medallion


def arch():
    a = K.Asset("TOP3_Arch")
    post_h = 13.8
    for side in (-1, 1):
        x = side * POST_X
        a.add(K.box(2.3, 2.3, 0.7, bevel=0.15), "moss_stone", (x, POST_Y, DECK_TOP + 0.35))
        post = K.deform(K.box(1.5, 1.5, post_h, bevel=0.14), taper=(0.82, 0.86), lean=(-0.55 * side, 0.12), twist=6 * side)
        a.add(post, "dark_wood", (x, POST_Y, DECK_TOP + 0.7 + post_h / 2))
        a.add(K.box(2.0, 2.0, 0.45, bevel=0.1), "old_gold", (x - 0.5 * side, POST_Y + 0.1, DECK_TOP + 0.7 + post_h - 0.1))
        fin = small_curl(1.0, 0.55, 0.15, turns=1.2, sides=5, n=13)
        a.add(fin, "charcoal_iron", (x - 0.5 * side, POST_Y + 0.1, DECK_TOP + 0.95 + post_h), (0, 0, 0 if side < 0 else 180))
        # The gathered side curtain: a fat plum drape pinched by an old-gold tie-back.
        drape = []
        for i in range(9):
            t = i / 8
            drape.append(Vector((x - side * (1.6 + 0.9 * math.sin(math.pi * t * 0.9)), POST_Y - 0.7,
                                 DECK_TOP + 15.0 - 13.6 * t)))
        radii = [0.55, 0.75, 0.7, 0.5, 0.3, 0.42, 0.75, 0.95, 0.85]
        a.add(K.tube(drape, radii, 7), "door_plum")
        a.add(K.cyl(0.42, 0.42, 0.22, 8), "old_gold", (drape[4].x, drape[4].y, drape[4].z), (0, 90, 0))
    # The sagging arched beam (a warped timber) and a thinner ink trim riding in front of it.
    beam = []
    for i in range(19):
        t = i / 18
        x = -POST_X + 1.0 + (2 * POST_X - 2.0) * t
        z = DECK_TOP + post_h - 0.3 + 1.9 * math.sin(math.pi * t) - 0.45 * math.sin(math.pi * t) ** 8 + 0.15 * math.sin(t * 13)
        beam.append(Vector((x, POST_Y, z)))
    a.add(K.tube(beam, 0.55, 8), "plum_bark")
    trim = [Vector((p.x * 0.97, POST_Y - 0.6, p.z - 0.55)) for p in beam[1:-1]]
    a.add(K.tube(trim, 0.16, 5), "old_gold")
    # The scalloped valance hanging under the beam: cloth half-moons, each its own droop.
    count = 9
    for i in range(count):
        t = (i + 0.5) / count
        cx = -POST_X + 2.4 + (2 * POST_X - 4.8) * t
        crown = DECK_TOP + post_h - 0.3 + 1.9 * math.sin(math.pi * (cx + POST_X - 1.0) / (2 * POST_X - 2.0)) - 0.55
        half = (2 * POST_X - 4.8) / count / 2 + 0.25
        drop = 1.15 + 0.2 * math.sin(i * 2.3)
        poly = [(cx - half, crown + 0.2), (cx + half, crown + 0.2)]
        for k in range(1, 8):
            u = k / 8
            poly.append((cx + half - 2 * half * u, crown - drop * math.sin(math.pi * u) ** 0.8))
        a.add(slab_xz(poly, POST_Y - 1.0, POST_Y - 0.7), "door_plum")
    # The crescent keystone at the crown: a fat bone-white moon, horns up and to the right.
    moon = []
    for k in range(11):
        t = -1 + 2 * k / 10
        moon.append((-1.0 * math.sqrt(1 - t * t), 1.0 * t))
    for k in range(9, 0, -1):
        t = -1 + 2 * k / 10
        moon.append((-0.38 * math.sqrt(1 - t * t) + 0.08, 0.86 * t))
    crown_z = DECK_TOP + post_h - 0.3 + 1.9 - 0.45 + 1.0
    tilt = math.radians(-24)
    moon = [(x * math.cos(tilt) - z * math.sin(tilt), x * math.sin(tilt) + z * math.cos(tilt) + crown_z) for x, z in moon]
    a.add(slab_xz(moon, POST_Y - 1.0, POST_Y - 0.55), "bone_stone")
    return a


def lanterns():
    a = K.Asset("TOP3_Lanterns")
    y = POST_Y - 1.35
    hook_z = DECK_TOP + 12.6
    left = catenary(-POST_X + 0.9, 0.0, hook_z - 0.4, hook_z + 0.4, 1.55, y, 12)
    right = catenary(0.0, POST_X - 0.9, hook_z + 0.4, hook_z - 0.4, 1.55, y, 12)
    a.add(K.tube(left, 0.06, 4), "charcoal_iron")
    a.add(K.tube(right, 0.06, 4), "charcoal_iron")
    hangs = []
    for i, x in enumerate((-11.0, -7.4, -3.7, 3.7, 7.4, 11.0)):
        pts = left if x < 0 else right
        z = min(pts, key=lambda p: abs(p.x - x)).z
        kind = "round" if i % 2 == 0 else "tall"
        lantern(a, x, y, z, kind, rnd.uniform(-4, 4))
        hangs.append((x, y, z - 1.15))
    return a, hangs


def candles():
    a = K.Asset("TOP3_Candles")
    for i, x in enumerate((-12.8, -9.6, -5.4, -2.6, 2.6, 5.4, 9.6, 12.8)):
        y = front_y(x) + 0.55
        z = DECK_TOP - 0.02
        a.add(K.cyl(0.55, 0.62, 0.12, 9), "old_gold", (x, y, z + 0.06))
        heights = (0.9, 0.55) if i % 2 == 0 else (0.7, 1.15, 0.45)
        for k, hh in enumerate(heights):
            ox = (k - (len(heights) - 1) / 2) * 0.34
            candle(a, x + ox, y + 0.06 * (k % 2), z + 0.1, hh, 0.14, lean=rnd.uniform(-0.05, 0.05))
    return a


# ------------------------------------------------------------------------------------------------
# Build, validate, export, render
# ------------------------------------------------------------------------------------------------


def roblox(v):
    """Blender (x, y, z) → Roblox (X, Y up, Z) as the FBX export maps it (front -Y → -Z)."""
    return [round(-v[0], 3), round(v[2], 3), round(v[1], 3)]


def export(objs, name, mat):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    for o in objs:
        o.data.materials.clear()  # material-free: Studio reuses the uploaded kit atlas
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(EXPORT_DIR, name + ".fbx"),
        use_selection=True,
        object_types={"MESH"},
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


def bounds(obj):
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    lo, hi = Vector((min(xs), min(ys), min(zs))), Vector((max(xs), max(ys), max(zs)))
    centre = (lo + hi) / 2
    size = hi - lo
    return {"centreFromPivot": roblox(centre), "sizeStuds": [round(size.x, 2), round(size.z, 2), round(size.y, 2)]}


def figure_material():
    """Render-only scale figures (a ~6-stud monster each): never exported, removed before save."""
    mat = bpy.data.materials.new("M_ScaleFigure")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.03, 0.025, 0.04, 1)
    bsdf.inputs["Roughness"].default_value = 0.9
    return mat


def main():
    if not bpy.app.background:
        raise SystemExit("build_top3_stage.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    mat = kit_material()
    K.EXPORT_DIR = EXPORT_DIR
    assets = [floor(), backdrop()]
    places = {}
    for key, place, x, y, h, w, d, yaw, lean, body, trim in PLINTHS:
        asset, top, medallion = plinth(key, place, x, y, h, w, d, yaw, lean, body, trim)
        assets.append(asset)
        places["Place%d" % place] = {"plinth": key, "topFromPivot": roblox(top), "medallionFromPivot": roblox(medallion), "yawDegrees": yaw,
                                     "heightAboveDeck": h, "capStuds": [round(w * 0.8 + 1.0, 2), round(d * 0.84 + 0.9, 2)]}
    assets.append(arch())
    lantern_asset, hangs = lanterns()
    assets.append(lantern_asset)
    assets.append(candles())
    objects, report, total = [], [], 0
    for asset in assets:
        asset.pivot = "stage"  # every piece shares the stage pivot: no ground snap, no base check
        # Triangulate here (beauty), so concave flats (moon, skyline, scallops) never depend on the
        # importer guessing an n-gon.
        bmesh.ops.triangulate(asset.bm, faces=asset.bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
        obj = K.finalize(asset, mat)
        entry = K.validate(obj, asset)
        entry.update(bounds(obj))
        entry["export"] = "art/export/top3/%s.fbx" % asset.name
        objects.append(obj)
        report.append(entry)
        total += entry["triangles"]
        print(f"TOP3 {entry['result']} {asset.name}: {entry['triangles']} tris {entry['problems']}")
    print(f"TOP3 TOTAL {total} tris (budget {TRIANGLE_BUDGET})")
    if total > TRIANGLE_BUDGET:
        raise SystemExit("over the stage triangle budget")
    for obj in objects:
        export([obj], obj.name, mat)
    export(objects, "TOP3_Stage", mat)
    # Review renders: the kit's night scene, warm lantern and candle light, a winner key light.
    K.RENDER_DIR = REVIEW_DIR
    K.setup_render_scene()
    ground = bpy.data.materials.get("M_RenderGround")
    if ground:
        next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = 1.0
    for x, y, z in hangs[::2]:
        K.warm_light((x, y, z), energy=260, radius=0.6)
    for x in (-8, 0, 8):
        K.warm_light((x, front_y(x) + 0.4, DECK_TOP + 1.4), energy=90, radius=0.4)
    key = bpy.data.lights.new("WinnerKey", "SPOT")
    key.energy = 2200
    key.spot_size = math.radians(34)
    key.color = (1.0, 0.86, 0.62)
    key_obj = bpy.data.objects.new("WinnerKey", key)
    key_obj.location = (0, -10, 16)
    key_obj.rotation_euler = (Vector((0, 0, DECK_TOP + 6.0)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(key_obj)
    # Scale figures on the plinths (render only).
    fig_mat = figure_material()
    figures = []
    for _key, place, *_rest in PLINTHS:
        top = places["Place%d" % place]["topFromPivot"]
        bx, by, bz = -top[0], top[2], top[1]
        fig = K.Asset("REVIEW_ScaleFigure%d" % place)
        fig.add(K.blob(1.3, 2, (1.0, 0.8, 1.55), 0.1, seed=place), "ink_shingle", (0, 0, 2.2))
        fig.add(K.blob(0.95, 1, (1.0, 0.95, 0.95), 0.08, seed=place + 5), "ink_shingle", (0, -0.1, 4.6))
        fig.pivot = "stage"
        obj = K.finalize(fig, fig_mat)
        obj.location = (bx, by, bz)
        figures.append(obj)
    # The runtime camera (Shared/UX/Top3StageView.camera at 16:9): 31 studs out, 8.8 up, looking
    # at 8.4 up over the pivot, about 34 studs of stage across.
    K.render("Top3Stage_Front", (0, -31, 8.8), (0, 0, 8.4), lens=33)
    K.render("Top3Stage_ThreeQuarter", (-22, -24, 11), (0, 0, 5.5), lens=30)
    K.render("Top3Stage_Winner", (3.5, -12, 8.5), (0, 0, 6.0), lens=35)
    # The design sheet: the stage and its scale figures as silhouettes against a moonlit sky.
    sil = bpy.data.materials.new("M_Silhouette")
    sil.use_nodes = True
    bsdf = next(n for n in sil.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.01, 0.008, 0.015, 1)
    bsdf.inputs["Roughness"].default_value = 1
    for o in objects + figures:
        o.data.materials.clear()
        o.data.materials.append(sil)
    bpy.context.scene.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (0.32, 0.27, 0.42, 1)
    K.RENDER_DIR = REFERENCE_DIR
    K.render("Top3Stage_DesignSheet", (0, -40, 8.8), (0, 0, 8.0), lens=30)
    for o in objects:
        o.data.materials.clear()
        o.data.materials.append(mat)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "RenderGround" or o.name.startswith("REVIEW_"):
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    manifest = {
        "asset": "Top3Stage",
        "role": "The postmatch Top 3 stage (Presentation/Cinematic/Top3StagePresenter); replaces the TEMP stand-in",
        "builder": "tools/blender/top3/build_top3_stage.py",
        "source": "art/blender/top3/Top3Stage.blend",
        "atlas": {"color": "rbxassetid://110862611782267", "roughness": "rbxassetid://103757705399792",
                  "note": "the Crooked Suburb kit atlas (pass 1), already uploaded; these meshes use its swatch UVs"},
        "imported": False,
        "axes": "Roblox model space from the stage pivot (deck centre on the ground): X, Y up, Z; front -Z",
        "triangles": total,
        "triangleBudget": TRIANGLE_BUDGET,
        "deckTop": DECK_TOP,
        "importFile": "art/export/top3/TOP3_Stage.fbx",
        "contract": {
            "container": "ReplicatedStorage.Top3Kit",
            "model": "Top3Stage",
            "primaryPart": "Floor",
            "rename": {e["name"]: e["name"].replace("TOP3_", "") for e in report},
            "attachmentsOnFloor": ["StageOrigin", "Place1", "Place2", "Place3"],
            "note": "Import with 'Set Pivot to Scene Origin'. StageOrigin sits at the pivot; PlaceN at "
                    "places.PlaceN.topFromPivot, rotated by yawDegrees about Y. Every MeshPart: Anchored, "
                    "CanCollide/CanTouch/CanQuery off, the kit SurfaceAppearance.",
        },
        "places": places,
        "pieces": report,
    }
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(manifest, fh, indent=2)
        fh.write("\n")
    print("TOP3 DONE")


if __name__ == "__main__":
    main()
