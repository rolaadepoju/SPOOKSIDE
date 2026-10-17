"""Scarecrow blockout: "The Straw Stalker" (Gentleman Tatters in the kit matrix). Background Blender only:

  blender -b --factory-startup --python tools/blender/scarecrow/blockout_scarecrow.py

Builds three flat silhouette options from primitives (A Coat Hanger, B Wilted Lamppost, C Straw Crown), picks A
and builds it as the blockout (shapes, proportions, flat palette colours, one mesh object per material part under
the empty SS_Scarecrow_Blockout), prints a contract report and saves
art/blender/monsters/scarecrow/explore/SS_Scarecrow_Blockout.blend. Renders: review_scarecrow.py.

Design rules from the lead brief: a long thin pole-and-straw torso, crooked crossbar shoulders, long bent forearms,
thin legs, the head tilted off-axis, straw as grouped bundles, a wide drooping brim with a LOW BENT FLAT crown (no
cone, no bell, no pointed triangle: the Witch owns that), one small perched crow, the brim tilted back off the
carry zone. Blender units are studs, Z up, the monster faces -Y, ground z = 0, centred on x = 0.
"""

import contextlib
import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "scarecrow", "explore", "SS_Scarecrow_Blockout.blend")

CARRY = Vector((0, -1.5, 8.69))
PUMPKIN_R = 1.25
MIN_GAP = 0.5

# Flat blockout palette (sRGB hex). Moonlit plum / teal family colours, warm straw amber accents, ink hat and
# boots. No red (Pounce signal), no emissive orange (the objective).
PALETTE = {
    "coat": "#4B3A50",  # dusty grey-plum patched coat (greyer than the Vampire's plum)
    "trousers": "#3B5257",  # weathered teal-grey wool
    "hat": "#231A2E",  # ink plum felt
    "boots": "#2A2130",  # ink plum leather
    "burlap": "#C7AD7C",  # sack head
    "facepatch": "#E2D3A8",  # the lighter stitched-on face patch
    "straw": "#D6A94B",  # straw bundles (matte gold, never emissive)
    "wood": "#7B6650",  # old painted wood: pole and crossbar
    "rope": "#B08A55",  # twine ties, belt, hat band
    "patch_teal": "#2E6A75",
    "patch_mustard": "#9A7A3A",
    "patch_plum": "#5E3F66",
    "stalk": "#6E7A3C",  # the pumpkin-stalk nose
    "mouth": "#2A1E2C",  # the stitched grin groove
    "eyes": "#FFB347",  # carved-light amber (emissive in the final material)
    "crow": "#1C1620",  # the one perched crow and the hat feather
}
PARTS = list(PALETTE)
LOD = 1.0  # 1.0 = blockout density; build_scarecrow.py lowers it for the final triangle budget
FLAT_PARTS = {"patch_teal", "patch_mustard", "patch_plum"}


def hex_to_linear(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def require_background():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b --factory-startup, never in a live Blender session")


def reset_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


def smooth01(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


# ---- shape vocabulary (every helper adds to a bmesh and returns the new verts) ----------------------------


def ls(n, lo=5):
    """Segment count scaled by the level of detail (the final mesh uses LOD < 1)."""
    return max(lo, int(round(n * LOD)))


@contextlib.contextmanager
def lod_at_least(value):
    """Raise the level of detail for hero pieces (the head, the crow) while they are built."""
    global LOD
    old = LOD
    LOD = max(old, value)
    try:
        yield
    finally:
        LOD = old


def spline(ctrl, radii, per=3):
    """Catmull-Rom path through the control points with the radius eased between them (stuffed cloth profile)."""
    pts = [Vector(c) for c in ctrl]
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out, rad = [], []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = ext[i], ext[i + 1], ext[i + 2], ext[i + 3]
        for k in range(per):
            t = k / per
            q = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t**3)
            out.append(q)
            rad.append(radii[i] + (radii[i + 1] - radii[i]) * smooth01(t))
    out.append(pts[-1])
    rad.append(radii[-1])
    return out, rad


def tube(bm, ctrl, radii, n=12, per=3, flat=1.0):
    """A soft round tube swept along a smooth path (rings by parallel transport): sleeves, trouser legs, lapel rolls.
    Round cross-sections, a radius that bulges and pinches, closed ends."""
    pts, rad = spline(ctrl, radii, per)
    tans = []
    for i in range(len(pts)):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        tans.append((b - a).normalized())
    ref = Vector((0, 1, 0)) if abs(tans[0].dot(Vector((0, 1, 0)))) < 0.9 else Vector((1, 0, 0))
    u = (ref - tans[0] * ref.dot(tans[0])).normalized()
    rings = []
    for p, t, r in zip(pts, tans, rad):
        u = (u - t * u.dot(t)).normalized()
        v = t.cross(u)
        rings.append([p + (u * math.cos(2 * math.pi * k / n) * r + v * math.sin(2 * math.pi * k / n) * r * flat) for k in range(n)])
    loft(bm, rings)
    return pts, tans, rad


def prism(bm, pts, thick):
    """A flat extruded polygon in the local XZ plane (pts are (x, z)), thickness along local Y."""
    front = [bm.verts.new((x, -thick / 2, z)) for x, z in pts]
    back = [bm.verts.new((x, thick / 2, z)) for x, z in pts]
    n = len(pts)
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], back[i], back[j], front[j]))
    return front + back


def ellipsoid(bm, center, radii, rot=(0, 0, 0), segs=16, rings=10):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=ls(segs), v_segments=ls(rings, 3), radius=1.0)
    m = Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    for v in geom["verts"]:
        v.co = m @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    return geom["verts"]


def cone(bm, base, tip, r_base, r_tip=0.0, segs=10):
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation((base + tip) / 2) @ rot
    geom = bmesh.ops.create_cone(
        bm, cap_ends=True, segments=ls(segs, 4), radius1=r_base, radius2=max(r_tip, 0.001), depth=axis.length, matrix=m
    )
    return geom["verts"]


def limb(bm, a, b, r_a, r_b, segs=18):
    """A capsule-ish limb between two points: a tapered tube plus end balls."""
    vs = cone(bm, a, b, r_a, r_b, segs=segs)
    vs += ellipsoid(bm, a, (r_a,) * 3, segs=segs, rings=segs // 2)
    vs += ellipsoid(bm, b, (r_b,) * 3, segs=segs, rings=segs // 2)
    return vs


def chain(bm, points, r_start, r_end, flat=1.0):
    """A tapered tube from ellipsoid beads along a polyline (rope ends, the stalk curl)."""
    pts = [Vector(p) for p in points]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    walked = 0.0
    out = []
    for a, b in zip(pts, pts[1:]):
        seg = (b - a).length
        steps = max(2, int(seg / (0.06 / LOD)))
        for i in range(steps):
            t = (walked + seg * i / steps) / total
            r = r_start + (r_end - r_start) * t
            out += ellipsoid(bm, a + (b - a) * (i / steps), (r, r * flat, r), segs=8, rings=5)
        walked += seg
    return out


def box(bm, center, half, rot=(0, 0, 0)):
    m = Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    geom = bmesh.ops.create_cube(bm, size=2.0)
    for v in geom["verts"]:
        v.co = m @ Vector((v.co.x * half[0], v.co.y * half[1], v.co.z * half[2]))
    return geom["verts"]


def tuft(bm, origin, direction, count, length, spread, r, seed=0.0):
    """A grouped straw bundle: a fan of fat tapered blades around `direction` (never thousands of hairs)."""
    o = Vector(origin)
    d = Vector(direction).normalized()
    a = d.cross(Vector((0, 0, 1)))
    if a.length < 1e-3:
        a = Vector((1, 0, 0))
    a.normalize()
    b = d.cross(a).normalized()
    out = []
    for i in range(count):
        t = 0.0 if count == 1 else (i - (count - 1) / 2) / ((count - 1) / 2)
        rot = Matrix.Rotation(math.radians(spread) * t, 4, b) @ Matrix.Rotation(
            math.radians(spread * 0.4) * math.sin(i * 2.1 + seed), 4, a
        )
        dd = (rot @ d).normalized()
        length_i = length * (0.78 + 0.22 * math.cos(i * 1.7 + seed))
        out += cone(bm, o + dd * 0.02, o + dd * length_i, r * (0.85 + 0.3 * abs(t)), 0.0, segs=6)
    return out


def loft(bm, rings, cap_bottom=True, cap_top=True):
    """Closed rings (same length, bottom to top) joined by quads, with optional n-gon caps."""
    vr = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    n = len(rings[0])
    for lo, hi in zip(vr, vr[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    if cap_bottom:
        bm.faces.new(list(reversed(vr[0])))
    if cap_top:
        bm.faces.new(vr[-1])
    return [v for ring in vr for v in ring]


def ring(z, hw, hd, cx=0.0, cy=0.0, n=20, boxy=0.8, dz=None, fixed=False):
    """A superellipse ring in XY at height z (boxy < 1 squares the section a little)."""
    n = n if fixed else ls(n, 12)
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        x = cx + hw * math.copysign(abs(c) ** boxy, c)
        y = cy + hd * math.copysign(abs(s) ** boxy, s)
        pts.append((x, y, z + (dz[i * len(dz) // n] if dz else 0.0)))
    return pts


def brim(bm, r_front, r_back, r_side, thick, droop_dir, droop_amt, curl=0.05, ripple=0.04, segs=36, rings=5, flip_dir=(0.0, 0.0), flip_amt=0.0, front_drop=0.0):
    """A warped felt brim: an asymmetric ellipse (shorter in front) with a droop on one side, a slight rim curl
    and a soft ripple. Built in the hat frame, the brim centre at the origin."""
    segs, rings = ls(segs, 12), ls(rings, 3)
    top, bot = [], []
    for ri in range(1, rings + 1):
        s = ri / rings
        rt, rb = [], []
        for si in range(segs):
            a = 2 * math.pi * si / segs
            dx, dy = math.sin(a), -math.cos(a)  # a = 0 points to the front (-Y)
            front_w = (1 + math.cos(a)) / 2
            r_fb = r_back + (r_front - r_back) * front_w
            rr = (r_side * r_fb) / math.sqrt((r_side * dy) ** 2 + (r_fb * dx) ** 2)
            x, y = dx * rr * s, dy * rr * s
            side = max(0.0, dx * droop_dir[0] + dy * droop_dir[1])
            flip = max(0.0, dx * flip_dir[0] + dy * flip_dir[1])
            z = (
                -droop_amt * s * s * smooth01(side)
                + flip_amt * s * s * smooth01(flip)
                - front_drop * s * s * smooth01(max(0.0, -dy))
                - curl * s * s
                + ripple * s * s * math.sin(3 * a + 0.7)
            )
            rt.append(bm.verts.new((x, y, z + thick / 2)))
            rb.append(bm.verts.new((x, y, z - thick / 2)))
        top.append(rt)
        bot.append(rb)
    ct, cb = bm.verts.new((0, 0, thick / 2)), bm.verts.new((0, 0, -thick / 2))
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((ct, top[0][i], top[0][j]))
        bm.faces.new((cb, bot[0][j], bot[0][i]))
    for ri in range(rings - 1):
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((top[ri][i], top[ri + 1][i], top[ri + 1][j], top[ri][j]))
            bm.faces.new((bot[ri][j], bot[ri + 1][j], bot[ri + 1][i], bot[ri][i]))
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((top[-1][i], bot[-1][i], bot[-1][j], top[-1][j]))
    return [v for r in top + bot for v in r] + [ct, cb]


def crown(bm, levels, lean=-0.28, crush=0.1, dent=0.2, n=20, pinch=0.0):
    """A low crushed felt crown: a loft of elliptical rings that leans to -X, a crushed top ring and a dented
    cap. levels: (h, rx, ry). No cone, no point."""
    n = ls(n, 12)
    rings = []
    for k, (h, rx, ry) in enumerate(levels):
        pts = []
        for i in range(n):
            a = 2 * math.pi * i / n
            z = h + (crush * math.sin(a) - pinch * smooth01(-math.sin(a)) if k == len(levels) - 1 else 0.0)
            pts.append((lean * h + rx * math.cos(a), ry * math.sin(a), z))
        rings.append(pts)
    vs = loft(bm, rings, cap_bottom=True, cap_top=False)
    top = vs[-n:]
    h_top = levels[-1][0]
    c = bm.verts.new((lean * h_top, 0.0, h_top - dent))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((top[i], top[j], c))
    return vs + [c]


class Parts:
    """One bmesh per palette part, plus a stack of local frames applied to everything built inside them."""

    def __init__(self):
        self.bms = {p: bmesh.new() for p in PARTS}
        self._marks = []

    def __getattr__(self, name):
        if name in ("bms", "_marks"):
            raise AttributeError(name)
        return self.bms[name]

    def push(self):
        self._marks.append({p: set(bm.verts) for p, bm in self.bms.items()})

    def pop(self, matrix):
        marks = self._marks.pop()
        for p, bm in self.bms.items():
            new = [v for v in bm.verts if v not in marks[p]]
            if new:
                bmesh.ops.transform(bm, matrix=matrix, verts=new)


def frame(location, rot=(0, 0, 0)):
    return Matrix.Translation(Vector(location)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()


# ---- the picked design: A "Coat Hanger" (corrected after Checkpoint A) -----------------------------------

HEAD_C = (-0.02, -0.12, 5.6)
HEAD_ROT = (5.0, -11.0, 6.0)  # pitch (top forward), roll (top to -X), yaw
HEAD_SCALE = 1.15
HAT_OFF = (-0.06, 0.12, 0.38)  # brim centre in the head frame
HAT_ROT = (-20.0, -9.0, 0.0)  # tilted BACK off the carry zone, drooping to -X
COAT_LEAN = (0.06, -0.05)  # x and y lean per stud above the hem (crooked, leaning forward)


def coat_centre(z):
    return COAT_LEAN[0] * (z - 2.0), 0.05 + COAT_LEAN[1] * (z - 2.0)


def rot_to(direction):
    """Euler degrees that turn local +Z onto `direction`."""
    e = Vector((0, 0, 1)).rotation_difference(Vector(direction).normalized()).to_euler()
    return tuple(math.degrees(a) for a in e)


def hem_flaps(P):
    """4-5 chunky tattered points and patches of uneven length: the coat has no clean skirt edge."""
    specs = [  # angle (0 = +X, -90 = front), half width, length, part
        (-122, 0.22, 0.55, "coat"),
        (-70, 0.26, 0.82, "patch_plum"),
        (-8, 0.22, 0.42, "coat"),
        (92, 0.26, 0.62, "coat"),
        (172, 0.22, 0.5, "patch_mustard"),
    ]
    cx, cy = coat_centre(2.1)
    for deg, w, ln, part in specs:
        a = math.radians(deg)
        pos = (cx + 0.84 * math.cos(a), cy + 0.56 * math.sin(a), 2.28)
        nrm = math.atan2(math.sin(a) / 0.56, math.cos(a) / 0.84)
        yaw = math.degrees(nrm) - 90
        pts = [(-w, 0.0), (w, 0.0), (w * 1.05, -ln * 0.5), (w * 0.45, -ln * 0.72), (0.05, -ln), (-w * 0.45, -ln * 0.66), (-w * 1.0, -ln * 0.42)]
        P.push()
        prism(P.bms[part], pts, 0.08)
        P.pop(frame(pos, (8, 0, yaw)))


def build_torso(P):
    tatters = [0, 0.22, 0.05, 0.3, 0.1, 0, 0.25, 0.08, 0.18, 0, 0.28, 0.06, 0.15, 0.32, 0.02, 0.2, 0.08, 0.26, 0, 0.12]
    levels = [
        (2.05, 0.86, 0.58, tatters),
        (2.35, 0.8, 0.55, None),
        (2.62, 0.7, 0.55, None),
        (2.88, 0.62, 0.52, None),
        (3.15, 0.5, 0.43, None),
        (3.6, 0.6, 0.47, None),
        (4.05, 0.68, 0.5, None),
        (4.42, 0.74, 0.5, None),
        (4.62, 0.58, 0.4, None),
    ]
    rings = []
    for z, hw, hd, dz in levels:
        cx, cy = coat_centre(z)
        rings.append(ring(z, hw, hd, cx, cy, dz=dz, fixed=True, boxy=0.92))
    loft(P.coat, rings)
    hem_flaps(P)
    # soft rolled lapels running from the collar down the chest
    for sx in (1, -1):
        tube(P.coat, [(0.3 * sx, -0.4, 4.6), (0.24 * sx, -0.5, 4.2), (0.14 * sx, -0.56, 3.75)], [0.12, 0.11, 0.06], n=10, per=3)
    # rope belt: beads around the waist, a knot and two hanging ends
    cx, cy = coat_centre(3.15)
    for p in ring(3.15, 0.57, 0.46, cx, cy, n=18, fixed=False):
        ellipsoid(P.rope, p, (0.065, 0.065, 0.065), segs=8, rings=5)
    ellipsoid(P.rope, (cx + 0.26, cy - 0.47, 3.1), (0.1, 0.1, 0.1), segs=8, rings=6)
    chain(P.rope, [(cx + 0.3, cy - 0.5, 3.05), (cx + 0.4, cy - 0.55, 2.72), (cx + 0.44, cy - 0.5, 2.42)], 0.05, 0.035)
    chain(P.rope, [(cx + 0.22, cy - 0.5, 3.02), (cx + 0.16, cy - 0.56, 2.8)], 0.045, 0.03)
    # mismatched buttons down a crooked front
    ellipsoid(P.wood, (0.1, -0.59, 4.1), (0.09, 0.04, 0.09), segs=10, rings=6)
    ellipsoid(P.patch_teal, (0.0, -0.54, 3.66), (0.07, 0.035, 0.07), segs=10, rings=6)
    ellipsoid(P.wood, (0.14, -0.5, 3.36), (0.11, 0.04, 0.11), segs=10, rings=6)
    # patches: a few flat squares, each a little crooked
    box(P.patch_teal, (0.38, -0.49, 3.85), (0.22, 0.035, 0.2), rot=(0, 0, -22))
    box(P.patch_mustard, (-0.42, -0.4, 2.72), (0.2, 0.035, 0.17), rot=(0, 0, 28))
    box(P.patch_plum, (0.05, 0.5, 3.4), (0.26, 0.035, 0.24), rot=(0, 0, 5))
    # the neck pole shows between the collar flaps, then the sack is tied around it
    cone(P.wood, (0.0, 0.0, 4.3), (0.0, -0.08, 4.85), 0.15, 0.15, segs=8)
    # turned-up collar, one flap high, one folded lower
    box(P.coat, (0.36, -0.3, 4.7), (0.26, 0.05, 0.24), rot=(10, 0, -18))
    box(P.coat, (-0.36, -0.3, 4.54), (0.26, 0.05, 0.18), rot=(-5, 0, 22))
    box(P.coat, (0.0, 0.36, 4.66), (0.5, 0.05, 0.2), rot=(-15, 0, 0))
    tuft(P.straw, (-0.18, -0.28, 4.62), (-0.5, -0.7, 0.5), 3, 0.46, 30, 0.08, seed=1.0)  # the collar tuft


ARMS = {
    # droop from the crossbar, a sharp elbow, then the long forearm hangs crooked and inward
    1: dict(sh=(0.72, 0.1, 4.42), el=(1.74, 0.05, 3.8), mid=(1.7, -0.18, 3.06), wr=(1.52, -0.4, 2.34)),
    -1: dict(sh=(-0.7, 0.08, 4.3), el=(-1.64, 0.0, 3.62), mid=(-1.5, -0.2, 2.86), wr=(-1.3, -0.5, 2.16)),
}


def build_crossbar_and_arms(P):
    # the crossbar: a crooked bar through the shoulders, the +X end higher, straw at the -X end, the crow on +X
    cone(P.wood, (-2.1, 0.12, 4.36), (2.2, 0.12, 4.56), 0.11, 0.11, segs=8)
    tuft(P.straw, (-2.1, 0.12, 4.36), (-1, 0.05, -0.2), 4, 0.46, 30, 0.09, seed=2.0)
    for s, a in ARMS.items():
        sh, el, mid, wr = (Vector(a[k]) for k in ("sh", "el", "mid", "wr"))
        ellipsoid(P.coat, sh, (0.38, 0.34, 0.34))  # the shoulder bulge over the crossbar
        # a soft stuffed sleeve: bulges, a rope-tied pinch above the elbow, a rumpled elbow, a pinch at the cuff
        ctrl = [sh, sh.lerp(el, 0.28), sh.lerp(el, 0.52), sh.lerp(el, 0.78), el, mid, wr]
        radii = [0.3, 0.35, 0.25, 0.36, 0.34, 0.32, 0.15]
        pts, tans, rad = tube(P.coat, ctrl, radii, n=12, per=2)
        ellipsoid(P.coat, el, (0.37, 0.35, 0.37), segs=16, rings=10)  # the rumpled elbow fold
        tie = sh.lerp(el, 0.52)
        ellipsoid(P.rope, tie, (0.3, 0.3, 0.055), rot=rot_to(el - sh), segs=14, rings=6)  # upper-arm twine tie
        down = (wr - mid).normalized()
        cone(P.coat, wr, wr + down * 0.26, 0.17, 0.33, segs=12)  # the ruffled cuff below the tie
        ellipsoid(P.rope, wr, (0.23, 0.23, 0.06), rot=rot_to(down), segs=14, rings=6)  # the cuff twine tie
        base = wr + down * 0.2
        twist = Vector((0.5 * s, 0.0, 0.0))  # a slight hand twist: the bundles fan sideways, not straight down
        tuft(P.straw, base, down + twist * 0.9, 3, 0.74, 20, 0.11, seed=3.0 + s)
        tuft(P.straw, base, down + Vector((-0.3 * s, -0.5, 0)), 3, 0.62, 20, 0.1, seed=5.0 + s)
        tuft(P.straw, base, down + Vector((-0.1 * s, 0.5, 0)), 3, 0.56, 20, 0.1, seed=7.0 + s)
    box(P.patch_plum, (-1.7, -0.3, 3.0), (0.14, 0.035, 0.18), rot=(0, -8, 15))


def boot(P, pos, yaw):
    P.push()
    ellipsoid(P.boots, (0, -0.1, 0.24), (0.3, 0.5, 0.24))
    ellipsoid(P.boots, (0, -0.56, 0.3), (0.22, 0.2, 0.19))  # the toe curls up a little
    box(P.boots, (0, 0.3, 0.1), (0.24, 0.16, 0.1))
    P.pop(frame(pos, (0, 0, yaw)))


LEGS = {
    # one knee bent forward, the stance a little pigeon-toed, baggy at the knee, pinched at the ankle
    1: dict(hip=(0.4, 0.05, 2.45), kn=(0.36, -0.08, 1.38), an=(0.44, 0.0, 0.55), yaw=-17),
    -1: dict(hip=(-0.4, 0.05, 2.45), kn=(-0.5, -0.38, 1.36), an=(-0.46, -0.02, 0.55), yaw=19),
}


def build_legs(P):
    for s, l in LEGS.items():
        hip, kn, an0 = Vector(l["hip"]), Vector(l["kn"]), Vector(l["an"])
        # baggy trouser leg: thigh bulge, a rumpled knee, a garter-tied pinch below it, a shin bulge, a pinched ankle
        ctrl = [hip, hip.lerp(kn, 0.4), kn, kn.lerp(an0, 0.34), kn.lerp(an0, 0.68), an0]
        radii = [0.27, 0.32, 0.34, 0.22, 0.29, 0.15]
        tube(P.trousers, ctrl, radii, n=12, per=2)
        ellipsoid(P.trousers, kn, (0.36, 0.34, 0.36), segs=16, rings=10)  # the knee fold
        gt = kn.lerp(an0, 0.34)
        ellipsoid(P.rope, gt, (0.27, 0.27, 0.05), rot=rot_to(an0 - kn), segs=14, rings=6)  # the garter tie
        an = Vector(l["an"])
        cone(P.trousers, an + Vector((0, 0, 0.22)), an, 0.15, 0.27, segs=12)
        ellipsoid(P.rope, an + Vector((0, 0, 0.22)), (0.2, 0.2, 0.05), segs=12, rings=5)
        tuft(P.straw, an, (0.3 * s, -0.3, -0.9), 3, 0.4, 35, 0.07, seed=7.0 + s)
        boot(P, (an.x, an.y - 0.05, 0.0), l["yaw"])
    box(P.patch_plum, (0.34, -0.22, 1.4), (0.14, 0.035, 0.16), rot=(0, 0, 10))


def face_surface(x, z, patch=(0.02, -0.66, -0.05), radii=(0.56, 0.14, 0.5)):
    """A point just in front of the face patch surface at (x, z)."""
    u = (x - patch[0]) / radii[0]
    w = (z - patch[2]) / radii[2]
    inside = max(0.0, 1 - u * u - w * w)
    return Vector((x, patch[1] - radii[1] * math.sqrt(inside) - 0.02, z))


def build_head(P):
    P.push()
    # the burlap sack: lumpy, gathered and tied at the neck, one corner poking out, one folded down
    with lod_at_least(0.75):
        ellipsoid(P.burlap, (0, 0, 0.05), (0.8, 0.76, 0.95), segs=24, rings=14)
        ellipsoid(P.facepatch, (0.02, -0.66, -0.05), (0.56, 0.14, 0.5), rot=(0, 0, -6), segs=20, rings=12)
    ellipsoid(P.burlap, (-0.35, 0.1, 0.55), (0.5, 0.45, 0.42))
    ellipsoid(P.burlap, (0.4, -0.1, -0.2), (0.42, 0.4, 0.4))
    cone(P.burlap, (0, 0, -0.75), (0, 0, -1.1), 0.5, 0.24, segs=12)
    cone(P.burlap, (0.6, 0.05, 0.5), (1.0, 0.05, 0.9), 0.2, 0.03, segs=8)
    cone(P.burlap, (-0.62, 0.1, 0.35), (-0.85, 0.1, 0.05), 0.16, 0.03, segs=8)
    ellipsoid(P.rope, (0, 0, -1.02), (0.3, 0.3, 0.07), segs=14, rings=6)
    ellipsoid(P.rope, (0.2, -0.2, -1.0), (0.09, 0.09, 0.09), segs=8, rings=6)
    chain(P.rope, [(0.22, -0.22, -1.02), (0.3, -0.3, -1.2), (0.26, -0.26, -1.38)], 0.045, 0.03)
    # the stitched-on face patch, the carved X eyes, the crooked stitched grin, the stalk-curl nose
    for cx, cz, r, rots in ((0.3, 0.1, 0.2, (42, -42)), (-0.28, 0.14, 0.16, (30, -55))):
        c = face_surface(cx, cz) + Vector((0, -0.02, 0))
        for ry in rots:
            ellipsoid(P.eyes, c, (r, 0.05, 0.06), rot=(0, ry, 0), segs=12, rings=6)
    xs = [-0.36 + 0.7 * i / 8 for i in range(9)]
    for x in xs:
        z = -0.32 + 0.6 * (x + 0.05) ** 2 - 0.08 * x
        ellipsoid(P.mouth, face_surface(x, z), (0.05, 0.04, 0.045), segs=8, rings=5)
    for x in (-0.2, 0.05, 0.25):
        z = -0.32 + 0.6 * (x + 0.05) ** 2 - 0.08 * x
        ellipsoid(P.straw, face_surface(x, z) + Vector((0, -0.015, 0)), (0.03, 0.03, 0.1), rot=(0, 12, 0), segs=8, rings=5)
    chain(P.stalk, [(0.03, -0.7, -0.06), (0.07, -0.92, -0.02), (0.16, -1.06, 0.1), (0.26, -1.08, 0.26), (0.26, -0.96, 0.36)], 0.09, 0.045)
    # straw hair poking out from under the brim: two grouped bundles, back-left and back-right
    tuft(P.straw, (-0.5, 0.4, 0.5), (-0.75, 0.55, -0.25), 3, 0.62, 32, 0.1, seed=9.0)
    tuft(P.straw, (0.45, 0.55, 0.4), (0.5, 0.8, -0.2), 3, 0.48, 30, 0.09, seed=11.0)
    # the hat, in its own tilted frame: a floppy bent brim (low on the -X side, flipped up on the +X/back side),
    # a low crushed, pinched crown
    P.push()
    with lod_at_least(0.8):
        brim(P.hat, 1.25, 1.75, 1.7, 0.16, (-1, 0), 0.75, flip_dir=(0.75, 0.65), flip_amt=0.3, front_drop=0.12)
    crown(P.hat, [(0.0, 0.82, 0.76), (0.2, 0.75, 0.7), (0.4, 0.8, 0.74), (0.52, 0.72, 0.66)], crush=0.12, dent=0.24, pinch=0.18)
    nb = ls(20, 12)
    loft(
        P.rope,
        [
            [(-0.28 * h + (rx + 0.05 + 0.04 * k) * math.cos(2 * math.pi * i / nb), (ry + 0.05 + 0.04 * k) * math.sin(2 * math.pi * i / nb), h) for i in range(nb)]
            for k, (h, rx, ry) in ((0, (0.07, 0.8, 0.74)), (1, (0.15, 0.79, 0.73)), (0, (0.24, 0.78, 0.72)))
        ],
    )
    # one flat quill feather tucked in the band (a feather charm, not an antenna)
    P.push()
    prism(P.crow, [(0.0, 0.0), (0.08, 0.2), (0.075, 0.46), (0.0, 0.74), (-0.07, 0.44), (-0.08, 0.2)], 0.03)
    P.pop(frame((0.66, 0.26, 0.1), (-24, 32, 10)))
    P.pop(frame(HAT_OFF, HAT_ROT))
    P.pop(frame(HEAD_C, HEAD_ROT) @ Matrix.Scale(HEAD_SCALE, 4))


def build_crow(P):
    """ONE crow (1.5x the first blockout) perched on the high end of the crossbar, in profile so the beak and the
    tail wedge show in the front silhouette. Outside the carry zone, never over the face."""
    P.push()
    ellipsoid(P.crow, (0, 0.02, 0.28), (0.2, 0.3, 0.2), rot=(-12, 0, 0))
    ellipsoid(P.crow, (0.0, -0.26, 0.52), (0.15, 0.15, 0.14))
    cone(P.crow, (0.0, -0.37, 0.5), (0.0, -0.66, 0.43), 0.065, 0.0, segs=6)  # a clear beak
    P.push()
    prism(P.crow, [(-0.07, 0.0), (0.07, 0.0), (0.17, -0.46), (0.06, -0.58), (-0.06, -0.52), (-0.17, -0.44)], 0.03)
    P.pop(frame((0.0, 0.2, 0.36), (100, 0, 0)))  # the tail wedge, trailing and a little raised
    for sx in (1, -1):
        ellipsoid(P.crow, (0.2 * sx, 0.05, 0.3), (0.05, 0.26, 0.15), rot=(8, 0, 12 * sx), segs=8, rings=5)  # folded wings
        ellipsoid(P.eyes, (0.09 * sx, -0.36, 0.56), (0.035, 0.03, 0.035), segs=8, rings=5)
        cone(P.crow, (0.08 * sx, 0.0, 0.12), (0.1 * sx, -0.02, 0.0), 0.03, 0.02, segs=5)
    P.pop(frame((2.02, 0.12, 4.68), (0, 0, -75)) @ Matrix.Scale(1.5, 4))


def build_main(P):
    build_torso(P)
    build_crossbar_and_arms(P)
    build_legs(P)
    build_head(P)
    with lod_at_least(0.75):
        build_crow(P)


# ---- the two rejected silhouette options (silhouette-level sketches only) -------------------------------


def build_option_b(P):
    """B "Wilted Lamppost": a stooped S-curve pole, a mushroom brim drooping all round, one arm to the ground."""
    chain(P.coat, [(0, 0.3, 2.2), (0.1, 0.5, 3.2), (0.0, 0.1, 4.2), (-0.2, -0.4, 5.0)], 0.55, 0.4)
    loft(P.coat, [ring(2.0, 0.9, 0.6), ring(2.5, 0.7, 0.5), ring(3.0, 0.55, 0.42)])
    ellipsoid(P.burlap, (-0.3, -0.5, 5.6), (0.78, 0.74, 0.9))
    P.push()
    brim(P.hat, 1.7, 1.7, 1.8, 0.16, (0, 1), 0.0, curl=0.55)
    crown(P.hat, [(0.0, 0.8, 0.75), (0.4, 0.74, 0.7), (0.7, 0.7, 0.66)], lean=-0.35, crush=0.12)
    P.pop(frame((-0.35, -0.45, 6.2), (-6, -14, 0)))
    limb(P.coat, (0.6, 0.0, 4.3), (1.5, -0.3, 3.3), 0.26, 0.22)
    limb(P.coat, (1.5, -0.3, 3.3), (2.0, -0.5, 0.5), 0.22, 0.2)
    tuft(P.straw, (2.0, -0.5, 0.5), (0.3, -0.2, -1), 5, 0.6, 30, 0.08)
    limb(P.coat, (-0.65, 0.1, 4.25), (-1.3, 0.0, 3.6), 0.26, 0.22)
    tuft(P.straw, (-1.3, 0.0, 3.6), (-0.6, -0.2, -0.8), 5, 0.7, 26, 0.08)
    for s in (1, -1):
        limb(P.trousers, (0.35 * s, 0.1, 2.3), (0.4 * s, 0.0, 0.5), 0.22, 0.18)
        boot(P, (0.42 * s, -0.05, 0.0), 10 * s)


def build_option_c(P):
    """C "Straw Crown": no hat; a sideways straw crown bursting from the head, a crossbar, a big collar and
    tattered coat tails spread wide."""
    loft(P.coat, [ring(2.1, 1.1, 0.6), ring(2.6, 0.75, 0.5), ring(3.2, 0.55, 0.42), ring(4.0, 0.66, 0.48), ring(4.5, 0.7, 0.48), ring(4.7, 0.5, 0.36)])
    box(P.coat, (0, -0.2, 4.9), (0.8, 0.12, 0.42), rot=(0, 0, 8))  # the big turned-up collar
    ellipsoid(P.burlap, (0.05, -0.15, 5.75), (0.82, 0.76, 0.92), rot=(4, 14, 0))
    tuft(P.straw, (0.3, -0.1, 6.3), (0.9, 0.0, 0.35), 7, 1.5, 38, 0.13, seed=2.0)  # the sideways crown
    tuft(P.straw, (-0.4, 0.0, 6.4), (-0.8, 0.1, 0.5), 3, 0.7, 30, 0.09, seed=4.0)
    cone(P.wood, (-2.0, 0.1, 4.4), (2.0, 0.1, 4.5), 0.11, 0.11, segs=8)
    for s in (1, -1):
        limb(P.coat, (0.7 * s, 0.1, 4.45), (1.6 * s, 0.0, 3.8), 0.27, 0.25)
        limb(P.coat, (1.6 * s, 0.0, 3.8), (1.8 * s, -0.3, 2.2), 0.25, 0.2)
        tuft(P.straw, (1.8 * s, -0.3, 2.2), (0.2 * s, -0.1, -1), 5, 0.75, 26, 0.09)
        box(P.coat, (0.9 * s, 0.25, 1.6), (0.5, 0.08, 0.7), rot=(0, 0, -35 * s))  # the spread coat tails
        limb(P.trousers, (0.4 * s, 0.05, 2.3), (0.42 * s, 0.0, 0.5), 0.23, 0.18)
        boot(P, (0.44 * s, -0.05, 0.0), 12 * s)


# ---- assembly ---------------------------------------------------------------------------------------------


def make_materials():
    mats = {}
    for part, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Scarecrow_Blockout_" + part)
        m.diffuse_color = hex_to_linear(hx)
        m.roughness = 0.35 if part == "eyes" else 0.7
        mats[part] = m
    return mats


def assemble(name, build_fn, mats):
    P = Parts()
    build_fn(P)
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    for part in PARTS:
        bm = P.bms[part]
        if not bm.verts:
            bm.free()
            continue
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(f"{name}_{part}")
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(mats[part])
        obj = bpy.data.objects.new(f"{name}_{part}", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = root
        for poly in mesh.polygons:
            poly.use_smooth = part not in FLAT_PARTS
    return root


def report(root):
    vs = [obj.matrix_world @ v.co for obj in root.children for v in obj.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    near = min((v - CARRY).length for v in vs)
    tris = sum(len(p.vertices) - 2 for o in root.children for p in o.data.polygons)
    gap = near - PUMPKIN_R
    ok = lo.y >= -1.76 and 1.79 <= hi.x - lo.x <= 6.31 and hi.z <= 8.19 and gap >= MIN_GAP and lo.z <= 0.05
    print(
        f"CONTRACT {root.name}: front {lo.y:.2f} width {hi.x - lo.x:.2f} (x {lo.x:.2f}..{hi.x:.2f}) "
        f"top {hi.z:.2f} bottom {lo.z:.2f} carryNear {near:.2f} gap {gap:.2f} tris {tris} -> {'OK' if ok else 'VIOLATION'}"
    )
    root["height"] = hi.z - lo.z
    root["carry_gap"] = gap
    root["tris"] = tris


def main():
    require_background()
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    reset_scene()
    mats = make_materials()
    main_root = assemble("SS_Scarecrow_Blockout", build_main, mats)
    opt_b = assemble("SS_Scarecrow_OptB_WiltedLamppost", build_option_b, mats)
    opt_c = assemble("SS_Scarecrow_OptC_StrawCrown", build_option_c, mats)
    for r in (main_root, opt_b, opt_c):
        report(r)
    # the options are parked out of the way; the review script moves them for the options sheet
    opt_b.location = (-12, 0, 0)
    opt_c.location = (12, 0, 0)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
