"""The Keep the Pumpkin objective, v2: the hero pumpkin. Background Blender only:

  blender -b --factory-startup --python tools/blender/objective/build_hero_pumpkin_v2.py

Supersedes v1 (build_hero_pumpkin.py, kept for history). The v1 review found shallow, even ribs,
a glossy vinyl read, a painted sticker face with a stretched eye, a visible UV seam line at the
back, a thin faceted stem and a tiny leaf. v2 answers each:

  - eight DEEP, IRREGULAR lobes: every lobe has its own width, bulge, shoulder height and an
    off-centre crown; the grooves twist and wander a little. Every groove is a vertex column, so
    the creases stay crisp at 4k triangles.
  - a squat storybook silhouette (about 3.1 x 2.2 studs) that reads at gameplay distance.
  - a CHUNKY crooked stem with five twisting ridges and a flared foot, rising, leaning and rolling
    into a short hook (the Curl, at stem scale). It is its own mesh, so the presenter can flick it.
  - NO FACE (the objective is a pumpkin, not a jack-o'-lantern, by default).
  - painted, not vinyl: warm orange with burnt grooves, a green-brown stem ring and restrained
    crown highlights; satin-matte roughness. The UV seam sits inside a groove, where both sides
    paint the same colour.
  - an EMISSIVE MASK of the grooves and the stem well: the Lit Fuse heats the SAME model along its
    seams (Roblox SurfaceAppearance EmissiveMaskContent; the runtime drives EmissiveStrength and
    EmissiveTint). Nothing glows in the NORMAL state.

It is the VISUAL only. The gameplay body stays the invisible 2.5-stud physics ball made by
src/server/Objective/PumpkinSpawner.luau; the client presenter (src/client/Presentation/Objective)
follows it with no collision, no mass and no queries.

Units: 1 Blender unit = 1 stud, Z up, front = -Y, origin at the BODY centre (the ball centre).
Roblox puts a MeshPart at its bounding-box centre, so the manifest records each part's
bounding-box centre and the stem's base relative to the ball centre, in Roblox axes.

Writes:
  art/blender/objective/SPK_HeroPumpkin_v2.blend           (source, LFS)
  art/textures/objective/SPK_HeroPumpkin_v2_*.png          (colour, roughness, emissive mask; LFS)
  art/export/objective/SPK_HeroPumpkin_v2.fbx              (gitignored, regenerated)
  docs/art/review/hero-pumpkin/HeroPumpkin_*.png           (model and Lit Fuse review renders)
  assets/objective/hero_pumpkin.json                       (validation + import manifest)
The carried and gameplay-scale renders come from render_hero_pumpkin_review.py (it opens the
monster animation files read-only).
"""

import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb"))
import validate_skin  # noqa: E402  (inward_islands)
import build_kit as K  # noqa: E402  (render scene; nothing is built on import)

NAME = "SPK_HeroPumpkin_v2"
BODY = NAME + "_Body"
STEM = NAME + "_Stem"
BLEND = os.path.join(REPO, "art", "blender", "objective", NAME + ".blend")
TEX_DIR = os.path.join(REPO, "art", "textures", "objective")
EXPORT_DIR = os.path.join(REPO, "art", "export", "objective")
REVIEW_DIR = os.path.join(REPO, "docs", "art", "review", "hero-pumpkin")
MANIFEST = os.path.join(REPO, "assets", "objective", "hero_pumpkin.json")

TEX = 1024
BUDGET = 5000  # one hero object, always on screen; a default monster skin is 8,000

# ------------------------------------------------------------------------------------------------
# Body shape (studs). Per-lobe tables make every lobe its own (crooked, never machine-made).
# ------------------------------------------------------------------------------------------------
LOBES = 8
LOBE_WIDTHS = [1.16, 0.88, 1.05, 0.82, 1.12, 0.94, 1.08, 0.95]  # relative angular widths
LOBE_BULGE = [1.05, 0.94, 1.01, 0.92, 1.06, 0.96, 1.03, 0.95]  # radius factor at the crown
LOBE_LIFT = [0.065, -0.035, 0.02, -0.055, 0.075, -0.01, 0.035, -0.03]  # shoulder height factor
LOBE_SKEW = [0.90, 1.12, 1.00, 0.86, 1.08, 0.95, 1.15, 0.92]  # moves the crown off-centre
GROOVE_WOBBLE = [0.05, -0.04, 0.03, -0.06, 0.04, -0.02, 0.05, -0.03]  # radians at mid height
SEGS = 8  # columns per lobe (cosine-spaced: dense at the grooves)
RINGS = 30  # latitude bands, poles excluded
R = 1.52  # horizontal radius at a crown
H_TOP = 0.94
H_BOT = 1.14
GROOVE = 0.18  # groove depth as a fraction of the radius, at the equator
TWIST = math.radians(18)  # grooves twist over the height
LEAN = 0.09  # the top leans towards +X
WELL = 0.36  # the stem well
REST_Z = -1.22  # the ball's bottom is -1.25: the pumpkin rests on the ground with the ball
MAX_RADIUS = 1.65  # horizontal clearance (art bible: carry clearance 1.75)

# UV layout: the body owns u in [0, BODY_U]; the stem and the leaf have their own swatch strip.
BODY_U = 0.8
STEM_BOX = (0.83, 0.03, 0.98, 0.60)  # u0, v0, u1, v1
LEAF_BOX = (0.83, 0.64, 0.98, 0.97)

_total = sum(LOBE_WIDTHS)
# Groove 0 (the UV seam) sits at the back; the offset puts a lobe's crown, not a groove, in front.
GROOVES = [math.pi + 0.42 + 2 * math.pi * sum(LOBE_WIDTHS[:k]) / _total for k in range(LOBES)]


def srgb_to_linear(c):
    c = np.asarray(c, float) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def groove_angle(k, t):
    """The k-th groove's angle at height t (0 bottom, 1 top); k may run past LOBES (wraps)."""
    turns, km = divmod(k, LOBES)
    return GROOVES[km] + 2 * math.pi * turns + TWIST * (t - 0.5) + GROOVE_WOBBLE[km] * math.sin(math.pi * t)


def lobe_profile(k, s):
    """1 at the lobe's crown, 0 in its grooves (s = 0 and s = 1). Works on numpy arrays."""
    skew = np.asarray(LOBE_SKEW)[k] if isinstance(k, np.ndarray) else LOBE_SKEW[k]
    return np.sin(np.pi * np.clip(s, 0, 1) ** skew) ** 0.8


def blended(table, k, s, p):
    """A per-lobe value, continuous across the grooves: the grooves take the neighbours' mean."""
    left = (table[(k - 1) % LOBES] + table[k]) / 2
    right = (table[k] + table[(k + 1) % LOBES]) / 2
    ss = s * s * (3 - 2 * s)
    edge = left + (right - left) * ss
    return edge + (table[k] - edge) * p


def body_point(k, s, phi):
    t = (phi + math.pi / 2) / math.pi
    theta0, theta1 = groove_angle(k, t), groove_angle(k + 1, t)
    theta = theta0 + s * (theta1 - theta0)
    p = float(lobe_profile(k, s))
    c, sn = math.cos(phi), math.sin(phi)
    env = abs(c) ** 0.8
    fade = min(1.0, c * 1.6) ** 0.6 if c > 0 else 0.0  # grooves soften toward the poles
    radius = R * blended(LOBE_BULGE, k, s, p) * env * (1 - GROOVE * fade * (1 - p))
    radius *= 1 + 0.035 * math.cos(theta - 2.0) * c  # one side fuller
    # Small imperfections: a soft, low-frequency lumpiness so no lobe is a perfect surface
    # (about ±1.2% of the radius, smooth across the grooves, never noise).
    t_ = (phi + math.pi / 2) / math.pi
    lump = (
        math.sin(theta * 3 + t_ * 5.3 + 0.7) * math.sin(t_ * math.pi * 2.0 + theta * 1.3)
        + 0.6 * math.sin(theta * 5 - t_ * 7.1 + 2.1) * math.cos(t_ * math.pi * 3.0)
    )
    radius *= 1 + 0.008 * lump * c
    if sn >= 0:
        z = H_TOP * sn ** 0.85 * (1 + blended(LOBE_LIFT, k, s, p) * sn)
    else:
        z = -H_BOT * (-sn) ** 0.9
    z -= WELL * math.exp(-(((math.pi / 2) - phi) / 0.34) ** 2)
    z += 0.14 * math.exp(-(((math.pi / 2) + phi) / 0.26) ** 2)
    x = math.sin(theta) * radius + LEAN * t * t
    y = -math.cos(theta) * radius
    return Vector((x, y, z))


def column_s(j):
    return (1 - math.cos(math.pi * j / SEGS)) / 2


def build_body(bm, uv):
    rows = []
    for r in range(1, RINGS):
        phi = -math.pi / 2 + math.pi * r / RINGS
        ring = []
        for k in range(LOBES):
            for j in range(SEGS):
                ring.append(bm.verts.new(body_point(k, column_s(j), phi)))
        rows.append(ring)
    south = bm.verts.new(body_point(0, 0.5, -math.pi / 2 + 1e-6))
    south.co.x, south.co.y = 0.0, 0.0
    north = bm.verts.new(body_point(0, 0.5, math.pi / 2 - 1e-6))
    north.co.x, north.co.y = LEAN, 0.0
    columns = LOBES * SEGS

    def u_at(column, wrap):
        k, j = divmod(column, SEGS)
        if wrap and column == 0:
            return BODY_U  # the last lobe's far groove
        return (k + column_s(j)) / LOBES * BODY_U

    def v_at(r):
        return r / RINGS

    faces = []
    for r, (a, b) in enumerate(zip(rows, rows[1:]), start=1):
        for c in range(columns):
            n = (c + 1) % columns
            f = bm.faces.new((a[c], a[n], b[n], b[c]))
            wrap = n == 0
            for loop, (cc, rr) in zip(f.loops, ((c, r), (n, r), (n, r + 1), (c, r + 1))):
                loop[uv].uv = (u_at(cc, wrap and cc == 0), v_at(rr))
            faces.append(f)
    for c in range(columns):
        n = (c + 1) % columns
        wrap = n == 0
        u0, u1 = u_at(c, False), u_at(n, wrap)
        f = bm.faces.new((south, rows[0][n], rows[0][c]))
        for loop, value in zip(f.loops, (((u0 + u1) / 2, 0.0), (u1, v_at(1)), (u0, v_at(1)))):
            loop[uv].uv = value
        faces.append(f)
        f = bm.faces.new((north, rows[-1][c], rows[-1][n]))
        for loop, value in zip(f.loops, (((u0 + u1) / 2, 1.0), (u0, v_at(RINGS - 1)), (u1, v_at(RINGS - 1)))):
            loop[uv].uv = value
        faces.append(f)
    for f in faces:
        f.smooth = True
    return faces, north


# ------------------------------------------------------------------------------------------------
# Stem: a chunky, ridged, crooked sweep with a flared foot, rolling into a short hook.
# ------------------------------------------------------------------------------------------------
STEM_PATH = [
    (0.00, 0.00, -0.12),
    (0.00, 0.00, 0.06),
    (0.04, 0.02, 0.36),
    (0.15, 0.07, 0.60),
    (0.34, 0.12, 0.75),
    (0.53, 0.15, 0.72),
    (0.61, 0.16, 0.56),
    (0.52, 0.15, 0.45),
]
STEM_RADII = [0.46, 0.33, 0.28, 0.25, 0.22, 0.185, 0.145, 0.085]
STEM_SIDES = 15
STEM_RIDGES = 5
STEM_SAMPLES = 20


def catmull(points, n):
    pts = [Vector(p) for p in points]
    pts = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out = []
    segs = len(points) - 1
    for i in range(n):
        u = i / (n - 1) * segs
        seg = min(int(u), segs - 1)
        t = u - seg
        p0, p1, p2, p3 = pts[seg], pts[seg + 1], pts[seg + 2], pts[seg + 3]
        t2, t3 = t * t, t * t * t
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    return out


def lerp_table(table, x):
    x = min(max(x, 0.0), 1.0) * (len(table) - 1)
    i = min(int(x), len(table) - 2)
    f = x - i
    return table[i] * (1 - f) + table[i + 1] * f


def build_stem(bm, uv, base):
    pts = [base + p for p in catmull(STEM_PATH, STEM_SAMPLES)]
    rings = []
    prev = None
    u0, v0, u1, v1 = STEM_BOX
    for i, p in enumerate(pts):
        if i == 0:
            tangent = (pts[1] - p).normalized()
        elif i == len(pts) - 1:
            tangent = (p - pts[i - 1]).normalized()
        else:
            tangent = (pts[i + 1] - pts[i - 1]).normalized()
        if prev is None:
            normal = tangent.cross(Vector((0, 1, 0))).normalized()
        else:
            normal = (prev - tangent * prev.dot(tangent)).normalized()
        prev = normal
        binormal = tangent.cross(normal)
        t = i / (len(pts) - 1)
        radius = lerp_table(STEM_RADII, t)
        foot = math.exp(-((t / 0.12) ** 2))  # the flared collar spreads its ridges onto the top
        ring = []
        for s in range(STEM_SIDES):
            a = 2 * math.pi * s / STEM_SIDES + 0.55 * t  # the ridges twist along the stem
            rr = radius * (1 + (0.12 + 0.16 * foot) * math.cos(STEM_RIDGES * a))
            ring.append(bm.verts.new(p + (normal * math.cos(a) + binormal * math.sin(a)) * rr))
        rings.append(ring)
    faces = []
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for s in range(STEM_SIDES):
            n = (s + 1) % STEM_SIDES
            f = bm.faces.new((a[s], a[n], b[n], b[s]))
            for loop, (ss, ii) in zip(f.loops, ((s, i), (s + 1, i), (s + 1, i + 1), (s, i + 1))):
                loop[uv].uv = (u0 + (u1 - u0) * ss / STEM_SIDES, v0 + (v1 - v0) * ii / (len(rings) - 1))
            faces.append(f)
    for ring, v, flip in ((rings[0], v0, True), (rings[-1], v1, False)):
        centre = bm.verts.new(sum((vv.co for vv in ring), Vector()) / len(ring))
        for s in range(STEM_SIDES):
            n = (s + 1) % STEM_SIDES
            verts = (centre, ring[n], ring[s]) if flip else (centre, ring[s], ring[n])
            f = bm.faces.new(verts)
            for loop in f.loops:
                loop[uv].uv = ((u0 + u1) / 2, v)
            faces.append(f)
    for f in faces:
        f.smooth = True
    return faces


# ------------------------------------------------------------------------------------------------
# Leaf: one pointed leaf lying on a shoulder, its tip lifting off the body (secondary silhouette).
# ------------------------------------------------------------------------------------------------
LEAF_LEN = 1.05
LEAF_WIDTH = 0.6
LEAF_THICK = 0.035


def build_leaf(bm, uv, base, surface):
    """`surface(x, y)` is the body's top surface height there: the leaf lies on it, its edges
    cupped up along the midrib fold, and its tip curls up off the body."""
    along, across = 9, 5
    u0, v0, u1, v1 = LEAF_BOX
    # Lies toward -X/-Y (away from the stem's lean), down the shoulder.
    direction = Vector((-0.78, -0.62, 0.0)).normalized()
    side = Vector((0, 0, 1)).cross(direction).normalized()
    top, bottom = [], []
    for i in range(along):
        l = i / (along - 1)
        half = LEAF_WIDTH / 2 * math.sin(math.pi * min(l * 1.08, 1.0)) ** 0.75
        row_t, row_b = [], []
        for j in range(across):
            w = (j / (across - 1)) * 2 - 1
            p = base + direction * (l * LEAF_LEN + 0.16) + side * (w * half)
            lift = 0.05 + 0.34 * l**2.4  # the tip curls up off the body
            fold = 0.08 * abs(w) * math.sin(math.pi * min(l * 1.1, 1.0))  # the midrib cup
            ruffle = 0.025 * math.sin(l * 13 + w * 3) * abs(w)
            p.z = surface(p.x, p.y) + lift + fold + ruffle
            row_t.append(bm.verts.new(p))
            row_b.append(bm.verts.new(p - Vector((0, 0, LEAF_THICK * (1 - 0.6 * l)))))
        top.append(row_t)
        bottom.append(row_b)

    def uvs(i, j):
        return (u0 + (u1 - u0) * j / (across - 1), v0 + (v1 - v0) * i / (along - 1))

    faces = []
    for i in range(along - 1):
        for j in range(across - 1):
            for grid, flip in ((top, False), (bottom, True)):
                quad = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                if flip:
                    quad.reverse()
                f = bm.faces.new([grid[a][b] for a, b in quad])
                for loop, (a, b) in zip(f.loops, quad):
                    loop[uv].uv = uvs(a, b)
                faces.append(f)
    # Rim: the border loop of the two sheets, sewn.
    border = [(0, j) for j in range(across)] + [(i, across - 1) for i in range(1, along)]
    border += [(along - 1, j) for j in range(across - 2, -1, -1)] + [(i, 0) for i in range(along - 2, 0, -1)]
    for n, (a, b) in enumerate(border):
        c, d = border[(n + 1) % len(border)]
        f = bm.faces.new((top[a][b], bottom[a][b], bottom[c][d], top[c][d]))
        for loop, (x, y) in zip(f.loops, ((a, b), (a, b), (c, d), (c, d))):
            loop[uv].uv = uvs(x, y)
        faces.append(f)
    for f in faces:
        f.smooth = True
    return faces


# ------------------------------------------------------------------------------------------------
# Texture: painted gradients and baked large-form shading; the emissive mask is the seams.
# ------------------------------------------------------------------------------------------------


def paint():
    vs = (np.arange(TEX) + 0.5) / TEX  # rows: v (Blender images start at the bottom)
    us = (np.arange(TEX) + 0.5) / TEX
    U, V = np.meshgrid(us, vs)
    color = np.zeros((TEX, TEX, 3), np.float32)
    rough = np.full((TEX, TEX), 0.62, np.float32)
    mask = np.zeros((TEX, TEX), np.float32)
    rng = np.random.default_rng(23)

    # Body strip.
    body = U < BODY_U + 0.006
    lobe_f = np.clip(U / BODY_U * LOBES, 0, LOBES - 1e-6)
    k = np.floor(lobe_f).astype(int)
    s = lobe_f - k
    p = lobe_profile(k, s)
    gf = 1 - p  # 1 in a groove
    t = V
    low, mid, high = srgb_to_linear((192, 72, 16)), srgb_to_linear((240, 118, 24)), srgb_to_linear((252, 158, 50))
    w1 = smoothstep(0.0, 0.5, t)[..., None]
    base = low * (1 - w1) + mid * w1
    w2 = (smoothstep(0.45, 0.9, t) ** 1.3)[..., None]
    base = base * (1 - w2) + high * w2
    # Each lobe its own shade: alternately a touch redder or yellower, a touch lighter or darker.
    redder, yellower = srgb_to_linear((236, 100, 20)), srgb_to_linear((248, 138, 34))
    hue = np.array([0.35, 0.7, 0.45, 0.25, 0.65, 0.4, 0.75, 0.3])[k][..., None]
    lobe_col = redder * (1 - hue) + yellower * hue
    base = base * 0.72 + lobe_col * 0.28 * (base / np.maximum(mid, 1e-4))
    base *= np.array([1.0, 0.95, 1.03, 0.94, 1.04, 0.98, 1.01, 0.96])[k][..., None]
    # Burnt grooves (the seams the fuse heats), restrained crown highlights.
    groove_col = srgb_to_linear((150, 52, 14))
    g = (gf**1.4 * 0.62)[..., None]
    col = base * (1 - g) + groove_col * g
    col *= (1 + 0.07 * p**10 * smoothstep(0.35, 0.85, t))[..., None]
    # Brush drags along each lobe, never pixel noise.
    ph1, ph2 = rng.uniform(0, 6.28, LOBES), rng.uniform(0, 6.28, LOBES)
    streak = 0.03 * np.sin(s * np.pi * 7 + ph1[k]) * np.sin(t * np.pi * 2.2 + ph2[k]) + 0.018 * np.sin(s * np.pi * 15 + t * 4 + ph2[k])
    col *= (1 + streak)[..., None]
    # Small painted imperfections: a few soft burnt freckles and scuffs on the lobes (never noise),
    # and dry, lighter streaks along the upper crowns where the skin tightens toward the stem.
    marks = np.zeros_like(U)
    for _ in range(46):
        cu, cv = rng.uniform(0.02, BODY_U - 0.02), rng.uniform(0.12, 0.86)
        r = rng.uniform(0.0035, 0.009)
        stretch = rng.uniform(1.0, 2.6)  # scuffs run along the lobes
        d2 = ((U - cu) / r) ** 2 + ((V - cv) / (r * stretch)) ** 2
        marks = np.maximum(marks, np.exp(-d2) * rng.uniform(0.35, 0.8))
    burnt = srgb_to_linear((118, 44, 14))
    m = (marks * 0.42)[..., None]
    col = col * (1 - m) + burnt * m
    dry = (p**6 * smoothstep(0.68, 0.9, t) * (0.5 + 0.5 * np.sin(s * np.pi * 9 + ph1[k])))[..., None]
    col = col * (1 - 0.18 * dry) + srgb_to_linear((250, 184, 96)) * 0.18 * dry
    # The stem well turns green-brown and shaded; the blossom end darkens.
    ring = smoothstep(0.9, 0.985, t)[..., None]
    col = col * (1 - 0.65 * ring) + srgb_to_linear((112, 88, 34)) * 0.65 * ring
    col *= (1 - 0.3 * smoothstep(0.86, 0.97, t))[..., None]
    col *= (1 - 0.38 * smoothstep(0.13, 0.0, t))[..., None]
    scar = smoothstep(0.035, 0.0, t)[..., None]
    col = col * (1 - scar) + srgb_to_linear((88, 62, 30)) * scar
    color = np.where(body[..., None], np.clip(col, 0, 1), color)
    rough = np.where(body, 0.58 + 0.14 * gf + 0.1 * smoothstep(0.9, 1.0, t), rough)
    # Emissive mask: the grooves (narrow, soft-edged) and the stem well. Fades at the blossom end.
    seam = np.exp(-((np.minimum(s, 1 - s) / 0.065) ** 2)) * smoothstep(0.03, 0.2, t)
    well = 0.85 * smoothstep(0.88, 0.975, t)
    mask = np.where(body, np.clip(np.maximum(seam, well), 0, 1), mask)

    def swatch(box):
        u0, v0, u1, v1 = box
        inside = (U >= u0 - 0.008) & (U <= u1 + 0.008) & (V >= v0 - 0.008) & (V <= v1 + 0.008)
        uu = np.clip((U - u0) / (u1 - u0), 0, 1)
        vv = np.clip((V - v0) / (v1 - v0), 0, 1)
        return inside, uu, vv

    # Stem: green-brown at the foot, brown up the shaft, dark at the hook; the ridges catch light.
    inside, uu, vv = swatch(STEM_BOX)
    a = 2 * np.pi * uu + 0.55 * vv
    foot, shaft, tip = srgb_to_linear((74, 72, 36)), srgb_to_linear((98, 76, 42)), srgb_to_linear((58, 42, 26))
    wa = smoothstep(0.0, 0.45, vv)[..., None]
    sc = foot * (1 - wa) + shaft * wa
    wb = smoothstep(0.6, 1.0, vv)[..., None]
    sc = sc * (1 - wb) + tip * wb
    sc *= (1 + 0.16 * np.cos(STEM_RIDGES * a) + 0.04 * np.sin(a * 23 + vv * 9))[..., None]
    color = np.where(inside[..., None], np.clip(sc, 0, 1), color)
    rough = np.where(inside, 0.74, rough)

    # Leaf: muted olive, a darker midrib, lighter edges.
    inside, uu, vv = swatch(LEAF_BOX)
    edge = np.abs(uu * 2 - 1)
    lc = srgb_to_linear((66, 88, 46)) * (1 - edge[..., None] * 0.4) + srgb_to_linear((100, 114, 60)) * edge[..., None] * 0.4
    rib = np.exp(-((edge / 0.08) ** 2))[..., None]
    lc = lc * (1 - 0.45 * rib) + srgb_to_linear((48, 60, 32)) * 0.45 * rib
    veins = 0.06 * np.cos((vv * 9 - edge * 3) * np.pi)
    lc *= (1 + veins)[..., None]
    color = np.where(inside[..., None], np.clip(lc, 0, 1), color)
    rough = np.where(inside, 0.7, rough)
    return color, rough, mask


def save_image(name, data, srgb):
    os.makedirs(TEX_DIR, exist_ok=True)
    img = bpy.data.images.new(name, TEX, TEX, alpha=False)
    px = np.ones((TEX, TEX, 4), np.float32)
    rgb = data if data.ndim == 3 else np.repeat(data[..., None], 3, axis=2)
    if srgb:
        rgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055)
    px[..., :3] = np.clip(rgb, 0, 1)
    img.pixels = px.ravel()
    path = os.path.join(TEX_DIR, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.filepath = path
    img.source = "FILE"
    img.reload()
    if not srgb:
        img.colorspace_settings.name = "Non-Color"
    return img


def material(color_img, rough_img, mask_img):
    """Colour + roughness; emission = mask x tint x strength (the Lit Fuse). The saved file has
    strength 0 (NORMAL). The render states set the tint and strength like the runtime does."""
    mat = bpy.data.materials.new("M_" + NAME)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    for img, socket in ((color_img, "Base Color"), (rough_img, "Roughness")):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        nt.links.new(node.outputs["Color"], bsdf.inputs[socket])
    mask_node = nt.nodes.new("ShaderNodeTexImage")
    mask_node.image = mask_img
    tint = nt.nodes.new("ShaderNodeRGB")
    tint.name = "FuseTint"
    tint.outputs[0].default_value = (1.0, 0.55, 0.18, 1.0)
    mul = nt.nodes.new("ShaderNodeVectorMath")
    mul.operation = "MULTIPLY"
    nt.links.new(mask_node.outputs["Color"], mul.inputs[0])
    nt.links.new(tint.outputs[0], mul.inputs[1])
    nt.links.new(mul.outputs[0], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 0.0
    return mat


# ------------------------------------------------------------------------------------------------
# Build, validate, export, render
# ------------------------------------------------------------------------------------------------


def orient_islands(bm):
    """Every closed island outward (positive signed volume). recalc_face_normals guesses wrong on
    a thin curved shell (the leaf), so the volume decides."""
    bm.faces.ensure_lookup_table()
    seen = set()
    for start in bm.faces:
        if start.index in seen:
            continue
        island, stack = [], [start]
        seen.add(start.index)
        while stack:
            f = stack.pop()
            island.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        stack.append(g)
        volume = 0.0
        for f in island:
            a = f.verts[0].co
            for b, c in zip(f.verts[1:-1], f.verts[2:]):
                volume += a.dot(b.co.cross(c.co)) / 6
        if volume < 0:
            bmesh.ops.reverse_faces(bm, faces=island)


def make_object(name, bm, mat, origin):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    orient_islands(bm)
    bmesh.ops.translate(bm, verts=bm.verts, vec=-origin)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = origin
    bpy.context.scene.collection.objects.link(obj)
    return obj


def build(mat):
    body = bmesh.new()
    uv = body.loops.layers.uv.new("UVMap")
    build_body(body, uv)
    lowest = min(v.co.z for v in body.verts)
    shift = REST_Z - lowest
    bmesh.ops.translate(body, verts=body.verts, vec=(0, 0, shift))
    well = body_point(0, 0.5, math.pi / 2 - 1e-6) + Vector((0, 0, shift))
    well.x, well.y = LEAN, 0.0
    tree = BVHTree.FromBMesh(body)

    def surface(x, y):
        hit = tree.ray_cast(Vector((x, y, 5.0)), Vector((0, 0, -1)))
        return hit[0].z if hit[0] is not None else well.z

    build_leaf(body, uv, well, surface)
    body_obj = make_object(BODY, body, mat, Vector((0, 0, 0)))
    stem = bmesh.new()
    suv = stem.loops.layers.uv.new("UVMap")
    stem_base = well + Vector((0, 0, 0.06))
    build_stem(stem, suv, stem_base)
    stem_obj = make_object(STEM, stem, mat, stem_base)
    bpy.context.view_layer.update()  # matrix_world is stale until the depsgraph evaluates
    return body_obj, stem_obj, stem_base


def roblox(v):
    """Blender (x, y, z) -> Roblox (-x, z, y) (the FBX importer's mapping, kit2_common)."""
    return [round(-v[0], 3), round(v[2], 3), round(v[1], 3)]


def world_verts(obj):
    return [obj.matrix_world @ v.co for v in obj.data.vertices]


def validate(body_obj, stem_obj, stem_base):
    tris = 0
    nonmanifold = 0
    exposed = 0
    islands_total = 0
    open_total = 0
    uv_ok = True
    parts = {}
    for obj in (body_obj, stem_obj):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        tris += sum(len(f.verts) - 2 for f in bm.faces)
        nonmanifold += sum(1 for e in bm.edges if not e.is_manifold)
        bm.free()
        islands, open_count = validate_skin.inward_islands(obj.data)
        islands_total += len(islands)
        open_total += open_count
        exposed += len([i for i in islands if i["kind"] != "enclosed"])
        uv_ok = uv_ok and all(0 <= d.uv.x <= 1 and 0 <= d.uv.y <= 1 for d in obj.data.uv_layers[0].data)
        pts = world_verts(obj)
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        parts[obj.name] = {
            "triangles": sum(len(p.vertices) - 2 for p in obj.data.polygons),
            # The MeshPart's position (its bounding-box centre) from the ball centre, Roblox axes.
            "boundsCentreFromBody": roblox((lo + hi) / 2),
            "sizeStuds": [round(hi.x - lo.x, 2), round(hi.z - lo.z, 2), round(hi.y - lo.y, 2)],
        }
    allpts = world_verts(body_obj) + world_verts(stem_obj)
    horizontal = max(math.hypot(p.x, p.y) for p in allpts)
    lowest = min(p.z for p in allpts)
    xs, ys, zs = [p.x for p in allpts], [p.y for p in allpts], [p.z for p in allpts]
    problems = []
    if tris > BUDGET:
        problems.append(f"{tris} tris over the {BUDGET} budget")
    if nonmanifold:
        problems.append(f"{nonmanifold} non-manifold edges")
    if exposed:
        problems.append(f"{exposed} exposed inward-facing islands")
    if not uv_ok:
        problems.append("UVs outside 0..1")
    if horizontal > MAX_RADIUS:
        problems.append(f"horizontal radius {horizontal:.2f} over {MAX_RADIUS}")
    if lowest < -1.25:
        problems.append(f"bottom {lowest:.2f} below the ball (-1.25): it would sink into the ground")
    return {
        "name": NAME,
        "status": "modeled",
        "triangles": tris,
        "budget": BUDGET,
        "materials": 1,
        "nonManifoldEdges": nonmanifold,
        "inwardIslands": islands_total,
        "exposedInwardIslands": exposed,
        "openIslands": open_total,
        "sizeStuds": [round(max(xs) - min(xs), 2), round(max(zs) - min(zs), 2), round(max(ys) - min(ys), 2)],
        "horizontalRadius": round(horizontal, 3),
        "bottomBelowCentre": round(-lowest, 3),
        "topAboveCentre": round(max(zs), 3),
        "parts": parts,
        "stemBaseFromBody": roblox(stem_base),
        "collision": "none: the presenter's parts are anchored with CanCollide, CanQuery and CanTouch off; the invisible physics ball is the gameplay body",
        "export": os.path.relpath(os.path.join(EXPORT_DIR, NAME + ".fbx"), REPO).replace("\\", "/"),
        "problems": problems,
        "result": "PASS" if not problems else "FAIL",
    }


def export_fbx(objs):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(EXPORT_DIR, NAME + ".fbx"),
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
        embed_textures=True,
    )


# The Lit Fuse states as render analogs of src/shared/Objective/PumpkinVisual.luau LOOKS:
# (emission strength, tint, inner light energy, inner light colour, squash xy, squash z).
STATES = {
    "Normal": (0.0, (1.0, 0.55, 0.18), 0, (1.0, 0.6, 0.3), 1.0, 1.0),
    "Lit": (0.45, (1.0, 0.58, 0.2), 10, (1.0, 0.62, 0.3), 1.0, 1.0),
    "Hot": (1.3, (1.0, 0.4, 0.1), 32, (1.0, 0.45, 0.16), 1.0, 1.0),
    "NearPop": (3.0, (1.0, 0.24, 0.06), 75, (1.0, 0.32, 0.1), 1.035, 0.94),
}


def set_state(mat, objs, inner, state):
    strength, tint, energy, light_col, sxy, sz = STATES[state]
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Emission Strength"].default_value = strength
    next(n for n in mat.node_tree.nodes if n.type == "RGB").outputs[0].default_value = (*tint, 1.0)
    inner.data.energy = energy
    inner.data.color = light_col
    for obj in objs:
        obj.scale = (sxy, sxy, sz)


def render_set(mat, body_obj, stem_obj, stem_base):
    K.RENDER_DIR = REVIEW_DIR
    K.setup_render_scene()
    ground = bpy.data.materials.get("M_RenderGround")
    if ground:
        next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = 1.0
    body_obj.location = (0, 0, 1.25)  # resting on the ground like the ball
    # The Lit Fuse squash scales the body about its centre; the stem rides on it.
    stem_obj.parent = body_obj
    stem_obj.matrix_parent_inverse.identity()
    stem_obj.location = stem_base
    fill = K.warm_light((2.6, -4.2, 3.6), energy=160, radius=0.6)  # a lamp's warm pool
    fill.data.color = (1.0, 0.86, 0.62)
    inner = K.warm_light((0.0, 0.0, 1.25), energy=0, radius=0.5)
    objs = [body_obj]
    set_state(mat, objs, inner, "Normal")
    centre = (0.05, 0, 1.3)
    K.render("HeroPumpkin_Front", (0.0, -7.6, 2.9), centre, lens=50)
    K.render("HeroPumpkin_ThreeQuarter", (5.2, -5.4, 3.6), centre, lens=50)
    K.render("HeroPumpkin_Side", (7.6, 0.0, 2.7), centre, lens=50)
    K.render("HeroPumpkin_Top", (0.4, -1.6, 8.2), (0.05, 0, 1.6), lens=50)
    # Lit Fuse: the same three-quarter view, darker key so the seams read like they do at night.
    moon = bpy.data.objects.get("Moon")
    if moon:
        moon.data.energy = 0.9
    fill.data.energy = 70
    for state in ("Normal", "Lit", "Hot", "NearPop"):
        set_state(mat, objs, inner, state)
        K.render("HeroPumpkin_LitFuse_" + state, (5.2, -5.4, 3.6), centre, lens=50)
    set_state(mat, objs, inner, "Normal")
    stem_obj.parent = None
    stem_obj.location = stem_base
    body_obj.location = (0, 0, 0)
    for obj in list(bpy.data.objects):
        if obj not in (body_obj, stem_obj):
            bpy.data.objects.remove(obj)


def main():
    if not bpy.app.background:
        raise SystemExit("build_hero_pumpkin_v2.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    color, rough, mask = paint()
    mat = material(
        save_image(NAME + "_Color", color, True),
        save_image(NAME + "_Roughness", rough, False),
        save_image(NAME + "_EmissiveMask", mask, False),
    )
    body_obj, stem_obj, stem_base = build(mat)
    entry = validate(body_obj, stem_obj, stem_base)
    export_fbx([body_obj, stem_obj])
    print(f"HERO {entry['result']} {NAME}: {entry['triangles']} tris, {entry['sizeStuds']} studs {entry['problems']}")
    if "--no-renders" not in sys.argv:
        render_set(mat, body_obj, stem_obj, stem_base)
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(
            {
                "asset": NAME,
                "version": 2,
                "supersedes": "SPK_HeroPumpkin (v1: art/blender/objective/SPK_HeroPumpkin.blend, assets/objective/hero_pumpkin_v1.json)",
                "role": "Keep the Pumpkin objective visual, shared by Keep (Hub Casual, Match) and The First Knock; follows the invisible physics ball",
                "source": os.path.relpath(BLEND, REPO).replace("\\", "/"),
                "builder": "tools/blender/objective/build_hero_pumpkin_v2.py",
                "parts": {"Body": BODY, "Stem": STEM},
                "material": {
                    "name": "M_" + NAME,
                    "size": TEX,
                    "color": f"art/textures/objective/{NAME}_Color.png",
                    "roughness": f"art/textures/objective/{NAME}_Roughness.png",
                    "emissiveMask": f"art/textures/objective/{NAME}_EmissiveMask.png",
                    "emissiveMaskOn": "Body only (the Stem's SurfaceAppearance has no emissive mask)",
                },
                "roblox": {
                    "template": "ReplicatedStorage.ObjectiveArt.HeroPumpkin (Model; WorldPivot at the ball centre)",
                    "children": "Body (MeshPart + SurfaceAppearance with EmissiveMaskContent), Stem (MeshPart + SurfaceAppearance; Attachment StemBase at stemBaseFromBody)",
                },
                "imported": False,
                "validation": entry,
            },
            fh,
            indent=2,
        )
        fh.write("\n")
    print(f"HERO DONE {entry['result']}")


if __name__ == "__main__":
    main()
