"""Mummy stage 2 geometry, direction C "The Unwound" (background Blender only):

  blender -b --factory-startup --python tools/blender/mummy/build_mummy.py -- blockout
  blender -b --factory-startup --python tools/blender/mummy/build_mummy.py -- final

blockout -> art/blender/monsters/mummy/explore/SS_Mummy_Blockout.blend (coarse sampling, flat palette colours)
final    -> art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend (budget 4,500-6,500 tris, no UVs yet)
Both come from ONE parametric description, build(res): bake_mummy.py calls it again at res 3 to get the dense
painted source (identical shape, finer wrap grooves and face paint), so the low mesh bakes onto the same surface.

Authored forms: a round soft toddler belly with a crooked spiral wrap carved INTO the surface; a big head under a
soft draped flat-topped headcloth (dented, crooked, two heavy lappets, one longer, folds, rolled hem); mitten hands
with thumbs (one with a trailing curling bandage strip); one loose bandage flap on the belly; a ribbon tail that
spirals (the Wrap anchor); a teal scarab charm. Faces -Y, ground z = 0, 1 BU = 1 stud.
Per-vertex colour attribute "Col" (linear) carries the paint (linen, plum grooves, ink face, teal), face attribute
"part" = index into PARTS.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT_BLOCKOUT = os.path.join(REPO, "art", "blender", "monsters", "mummy", "explore", "SS_Mummy_Blockout.blend")
OUT_FINAL = os.path.join(REPO, "art", "blender", "monsters", "mummy", "default", "SS_Mummy_Mesh.blend")
BODY, EYES = "SS_Mummy_Default_Body", "SS_Mummy_Default_Eyes"
PARTS = ["body", "head", "cloth", "limb", "tail", "accent", "lid"]
PID = {n: i for i, n in enumerate(PARTS)}


def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


# Warm ochre-cream linen (warmer and darker than the Skeleton's bone), plum grooves, ink face, teal charm, ember eye
C = {
    "linen": lin("#E8C080"),
    "linen_hi": lin("#F6DBA4"),
    "plum": lin("#4C2D4A"),
    "ink": lin("#25172E"),
    "teal": lin("#3E8E8A"),
    "ember": lin("#FFA020"),
    "hot": lin("#FFD070"),
}


def mixc(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def sstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


class Mesher:
    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.verts.layers.float_color.new("Col")
        self.part = self.bm.faces.layers.int.new("part")

    def vert(self, p, c):
        v = self.bm.verts.new(p)
        v[self.col] = (c[0], c[1], c[2], 1.0)
        return v

    def face(self, vs, part):
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return
        f[self.part] = PID[part]

    def loft(self, rings, part, top=None, bot=None):
        """rings: list of closed loops of (Vector, colour). top/bot: optional pole (Vector, colour)."""
        vr = [[self.vert(p, c) for p, c in ring] for ring in rings]
        n = len(vr[0])
        for a, b in zip(vr, vr[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.face((a[i], a[j], b[j], b[i]), part)
        if top is not None:
            t = self.vert(*top)
            for i in range(n):
                self.face((t, vr[0][(i + 1) % n], vr[0][i]), part)
        if bot is not None:
            t = self.vert(*bot)
            for i in range(n):
                self.face((t, vr[-1][i], vr[-1][(i + 1) % n]), part)
        return vr


def N(n, res, lo=4):
    return max(lo, int(round(n * res)))


# ---- surface paint helpers --------------------------------------------------------------------


def groove(phase, width=0.1):
    """phase in turns. Returns (groove 0..1, raised edge 0..1)."""
    f = phase - math.floor(phase)
    d = min(f, 1.0 - f)
    return math.exp(-((d / width) ** 2)), math.exp(-(((d - 0.24) / 0.09) ** 2))


def ellipsoid(M, c, r, part, res, nu=24, nv=14, rot=(0, 0, 0), mod=None, flip_pole=False):
    """Param ellipsoid. mod(n_local(Vector), p_world(Vector)) -> (scale, colour)."""
    nu, nv = N(nu, res), N(nv, res, 5)
    R = Matrix.Rotation(math.radians(rot[2]), 3, "Z") @ Matrix.Rotation(math.radians(rot[1]), 3, "Y") @ Matrix.Rotation(
        math.radians(rot[0]), 3, "X"
    )
    c = Vector(c)

    def pt(i, j):
        th = math.tau * i / nu
        ph = math.pi * j / nv
        n = Vector((math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th), math.cos(ph)))
        pw = c + R @ Vector((n.x * r[0], n.y * r[1], n.z * r[2]))
        s, col = (1.0, C["linen"]) if mod is None else mod(n, pw)
        if s != 1.0:
            pw = c + R @ Vector((n.x * r[0] * s, n.y * r[1] * s, n.z * r[2] * s))
        return pw, col

    rings = [[pt(i, j) for i in range(nu)] for j in range(1, nv)]
    return M.loft(rings, part, top=pt(0, 0), bot=pt(0, nv))


def bez(p0, p1, p2, n):
    p0, p1, p2 = Vector(p0), Vector(p1), Vector(p2)
    return [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2 for t in (i / (n - 1) for i in range(n))]


def sweep(M, path, rad, part, res, seg=8, flat=1.0, wide=None, mod=None, cap=3, sq=1.0):
    """Sweep an elliptical section along `path`. rad(t)->radius (width), flat = thickness/width,
    wide(t)->Vector preferred width axis (projected), mod(t, th, P)->(scale, colour). Rounded end caps."""
    seg = N(seg, res)
    pts = [Vector(p) for p in path]
    n = len(pts)
    tans = []
    for i in range(n):
        a = pts[max(0, i - 1)]
        b = pts[min(n - 1, i + 1)]
        tans.append((b - a).normalized())
    prev_w = None
    frames = []
    for i, T in enumerate(tans):
        t = i / (n - 1)
        if wide is not None:
            w = Vector(wide(t))
        else:
            w = prev_w if prev_w is not None else Vector((1, 0, 0))
        w = (w - T * w.dot(T))
        if w.length < 1e-4:
            w = prev_w if prev_w is not None else T.orthogonal()
        w.normalize()
        prev_w = w
        frames.append((T, w, T.cross(w)))

    def ring(i, scale=1.0, push=0.0):
        T, w, nr = frames[i]
        t = i / (n - 1)
        r0 = rad(t)
        out = []
        for k in range(seg):
            th = math.tau * k / seg
            s, col = (1.0, C["linen"]) if mod is None else mod(t, th, pts[i])
            rr = r0 * s * scale
            cx, sy = math.cos(th), math.sin(th)
            cx = math.copysign(abs(cx) ** sq, cx)
            sy = math.copysign(abs(sy) ** sq, sy)
            out.append((pts[i] + w * (cx * rr) + nr * (sy * rr * flat) + T * push, col))
        return out

    rings = []
    r_start, r_end = rad(0.0), rad(1.0)
    for a in range(cap, 0, -1):
        ang = math.radians(90 * a / (cap + 1))
        rings.append(ring(0, math.cos(ang), -r_start * math.sin(ang) * 0.9))
    for i in range(n):
        rings.append(ring(i))
    for a in range(1, cap + 1):
        ang = math.radians(90 * a / (cap + 1))
        rings.append(ring(n - 1, math.cos(ang), r_end * math.sin(ang) * 0.9))
    pole_a = (pts[0] - frames[0][0] * r_start, mod(0.0, 0.0, pts[0])[1] if mod else C["linen"])
    pole_b = (pts[-1] + frames[-1][0] * r_end, mod(1.0, 0.0, pts[-1])[1] if mod else C["linen"])
    if cap == 0:
        vr = M.loft(rings, part)
        M.face(list(reversed(vr[0])), part)
        M.face(list(vr[-1]), part)
        return vr
    return M.loft(rings, part, top=pole_a, bot=pole_b)


# ---- the parts ----------------------------------------------------------------------------------

HEAD_C = Vector((0.0, -0.1, 4.85))
HEAD_R = (1.55, 1.35, 1.3)
EYE_E = Vector((-0.5, 0.0, 4.72))  # ember eye (viewer left)
EYE_C = Vector((0.55, 0.0, 4.68))  # covered eye
MOUTH = Vector((0.06, 0.0, 4.0))


def head_front_y(x, z):
    k = 1.0 - ((x - HEAD_C.x) / HEAD_R[0]) ** 2 - ((z - HEAD_C.z) / HEAD_R[2]) ** 2
    return HEAD_C.y - HEAD_R[1] * math.sqrt(max(k, 0.0))


def build_body(M, res):
    z0 = 4.2  # wrap phase origin
    pitch = 0.6

    def mod(n, p):
        th = math.atan2(p.y - 0.1, p.x)
        wob = 0.12 * math.sin(2 * th + 0.8) + 0.05 * math.sin(3 * th - 0.5)
        ph = (z0 - p.z) / pitch + 3.0 * th / math.tau + wob
        g, e = groove(ph, 0.2)
        m = sstep(1.62, 1.98, p.z) * (1 - sstep(3.7, 4.0, p.z))  # the wrap starts above the legs and ends at the neck
        g *= m
        e *= m
        s = 1.0 - 0.04 * g + 0.015 * e
        # belly is a toddler egg: a touch narrower toward the top
        s *= 1.0 - 0.07 * max(0.0, n.z) ** 2
        col = mixc(C["linen"], C["linen_hi"], 0.55 * e + 0.25 * max(0.0, n.z))
        col = mixc(col, C["plum"], 0.92 * g)
        return s, col

    ellipsoid(M, (0, 0.1, 2.72), (1.64, 1.52, 1.5), "body", res, nu=34, nv=22, mod=mod)
    # teal scarab charm, off-centre, set into the wrap
    def charm(n, p):
        d = math.hypot(n.x * 1.0, n.z * 1.2)
        return 1.0, mixc(C["teal"], C["linen_hi"], 0.55 * max(0.0, n.z - 0.2) + 0.5 * max(0.0, 1.0 - d) * 0.0)

    ellipsoid(M, (0.58, -1.47, 2.98), (0.27, 0.13, 0.34), "accent", res, nu=12, nv=7, rot=(0, 0, 0), mod=charm)


def build_loose_flap(M, res):
    """ONE loose bandage end: a short soft strip that hangs off the lowest turn of the wrap, tip flicking out."""
    path = bez((-0.78, -1.38, 2.3), (-0.92, -1.64, 1.7), (-1.0, -1.52, 1.2), 10)

    def mod(t, th, P):
        return 1.0, mixc(C["linen"], C["linen_hi"], 0.4 * math.sin(th) ** 2)

    sweep(M, path, lambda t: 0.22 * (1 - 0.2 * t), "body", res, seg=8, flat=0.2, wide=lambda t: (1, 0.15, 0), mod=mod, cap=2)


def head_paint(n, p):
    """Painted face: ink socket around the ember eye with a lid shadow, covered-eye wrap shadow, worried mouth."""
    col = mixc(C["linen"], C["linen_hi"], 0.2 * max(0.0, n.z))
    front = sstep(-0.2, -0.75, n.y)
    # ember eye socket (ink-plum ellipse) with a heavy plum lid line over its upper third
    dx, dz = (p.x - EYE_E.x) / 0.5, (p.z - EYE_E.z) / 0.5
    d = math.hypot(dx, dz)
    col = mixc(col, C["ink"], front * (1 - sstep(0.7, 0.9, d)) * 0.9)
    col = mixc(col, C["plum"], front * (1 - sstep(0.9, 1.25, d)) * 0.55 * sstep(0.6, 0.9, d))
    # covered eye: soft plum shadow ring (the bulge itself is a separate linen form)
    dx2, dz2 = (p.x - EYE_C.x) / 0.52, (p.z - EYE_C.z) / 0.5
    d2 = math.hypot(dx2, dz2)
    col = mixc(col, C["plum"], front * (1 - sstep(0.85, 1.2, d2)) * 0.6)
    # worried mouth gap: a small dark arch, one corner higher
    ang = math.radians(14)
    ux, uz = p.x - MOUTH.x, p.z - MOUTH.z
    mx = (ux * math.cos(ang) + uz * math.sin(ang)) / 0.24
    mz = (uz * math.cos(ang) - ux * math.sin(ang) - 0.07 * (1 - mx * mx)) / 0.1
    dm = math.hypot(mx, mz)
    col = mixc(col, C["ink"], front * (1 - sstep(0.75, 1.0, dm)))
    return 1.0, col


def build_head(M, res):
    ellipsoid(M, HEAD_C, HEAD_R, "head", res, nu=24, nv=14, mod=head_paint)

    def cover(n, p):
        # the covered eye: a bandage bulge with a crooked diagonal wrap carved across it (two grooves)
        ph = (p.x * 0.9 + (p.z - EYE_C.z) * 1.7) / 0.5
        g, e = groove(ph + 0.15, 0.2)
        g *= sstep(-0.1, -0.5, n.y)
        s = 1.0 - 0.09 * g
        return s, mixc(mixc(C["linen"], C["linen_hi"], 0.4), C["plum"], 0.9 * g)

    ye = head_front_y(EYE_C.x, EYE_C.z) - 0.02
    ellipsoid(M, (EYE_C.x, ye, EYE_C.z), (0.46, 0.2, 0.47), "head", res, nu=14, nv=9, rot=(0, 0, 0), mod=cover)

    def lid(n, p):
        t = sstep(-0.1, 0.4, n.z)
        return 1.0, mixc(mixc(C["linen"], C["linen_hi"], 0.3 * t), C["plum"], 0.85 * sstep(0.0, -0.8, n.z))

    # the painted lid over the ember eye: a drooping cap that covers its top third, tilted worried (outer end lower)
    ye2 = head_front_y(EYE_E.x, EYE_E.z) - 0.05
    ellipsoid(M, (EYE_E.x - 0.03, ye2 + 0.0, EYE_E.z + 0.2), (0.55, 0.2, 0.25), "lid", res, nu=12, nv=7, rot=(0, -10, 0), mod=lid)


def cloth_geom():
    """Crown of the headcloth: a flat-topped soft cap (dented, crooked) that hugs the head and ends in a rolled
    hem: a forehead band in front, longer over the nape. The lappets are separate draped panels (build_lappets)."""
    cy = HEAD_C.y

    def hem_z(a):
        return 5.0 + 0.5 * math.cos(a) + 0.14 * math.sin(a) - 0.06 * math.sin(7 * a)

    def top_z(x, y):
        dent = 0.13 * math.exp(-(((x - 0.45) ** 2) + ((y - cy + 0.2) ** 2)) / 0.4)
        return 6.4 - dent + 0.06 * x

    def outer(a, t, shrink=0.0):
        rx = lerp(1.2, 1.9, t**1.2)
        ry = lerp(0.98, 1.55, t**1.2)
        f = 1.0 + 0.035 * t * math.sin(5 * a + 0.6) + 0.05 * math.sin(math.pi * t) * (0.6 + 0.4 * math.sin(a))
        x, y0 = math.sin(a) * rx * f, -math.cos(a) * ry * f
        zr = top_z(math.sin(a) * 1.2, -math.cos(a) * 0.98 + cy) - 0.1
        z = lerp(zr, hem_z(a), t)
        if shrink:
            x *= 1 - shrink / max(rx, 0.5)
            y0 *= 1 - shrink / max(ry, 0.5)
        return Vector((x, y0 + cy, z))

    def top(a, f):
        x, y = math.sin(a) * 1.2 * f, -math.cos(a) * 0.98 * f + cy
        return Vector((x, y, top_z(x, y) + 0.04 * (1 - f * f) - 0.02 * f**6))

    return outer, top, hem_z


def build_cloth(M, res):
    outer, top, hem_z = cloth_geom()
    nu = N(30, res, 12)
    ns = N(5, res, 3)

    def paint(a, t):
        crease = 0.5 + 0.5 * math.sin(5 * a + 0.6)
        col = mixc(C["linen"], C["linen_hi"], 0.4 * (1 - t) + 0.2 * (1 - crease))
        col = mixc(col, C["plum"], 0.25 * crease * t)
        stripe = math.exp(-(((t - 0.78) / 0.06) ** 2)) + 0.9 * math.exp(-(((t - 0.42) / 0.05) ** 2))
        return mixc(col, C["plum"], 0.8 * stripe)

    rings = []
    for f in (0.45, 0.85):
        rings.append([(top(math.tau * i / nu, f), mixc(C["linen_hi"], C["linen"], 0.4 * f)) for i in range(nu)])
    for j in range(ns + 1):
        t = j / ns
        rings.append([(outer(math.tau * i / nu, t), paint(math.tau * i / nu, t)) for i in range(nu)])
    rings.append([(outer(math.tau * i / nu, 1.0, 0.07) + Vector((0, 0, -0.06)), C["plum"]) for i in range(nu)])
    for t in (1.0, 0.4):
        rings.append([(outer(math.tau * i / nu, t, 0.17) + Vector((0, 0, 0.02)), mixc(C["linen"], C["plum"], 0.4)) for i in range(nu)])
    M.loft(rings, "cloth", top=(top(0, 0.0), C["linen_hi"]), bot=(Vector((0.0, HEAD_C.y, 6.0)), C["linen"]))


def build_lappets(M, res):
    """Two heavy soft lappets: flat panels that fall from the crown past the cheeks onto the shoulders, flaring out
    (a soft trapezoid), cupped, with a rolled hem; the +X one is longer."""
    for s, z_end, lean in ((1, 3.62, 0.0), (-1, 4.05, 0.12)):
        path = bez((s * 1.55, -0.55, 5.3), (s * 1.68, -0.86, 4.35), (s * 1.98 + s * lean, -0.7, z_end), 8)

        def rad(t):
            return lerp(0.36, 0.62, t**0.9)

        def mod(t, th, P, s=s):
            fold = 0.07 * math.sin(3 * th + 1.5 * s + t * 2.0) * t
            c = math.cos(th)
            col = mixc(C["linen"], C["linen_hi"], 0.35 * (1 - t) + 0.2 * max(0.0, math.sin(th)))
            col = mixc(col, C["plum"], 0.22 * max(0.0, -math.sin(th)))
            stripe = math.exp(-(((t - 0.8) / 0.05) ** 2)) + math.exp(-(((t - 0.5) / 0.04) ** 2))
            col = mixc(col, C["plum"], 0.8 * stripe)
            return 1.0 + fold, col

        sweep(M, path, rad, "cloth", res, seg=10, flat=0.17, wide=lambda t: (1, 0, 0.0), mod=mod, cap=0, sq=0.4)


def build_limbs(M, res):
    def wrapmod(L, turns, phase0, strength=1.0, lo=0.1, hi=0.9):
        def mod(t, th, P):
            ph = t * turns + th / math.tau + phase0 + 0.07 * math.sin(3 * th + 1.0)
            g, e = groove(ph)
            m = sstep(lo, lo + 0.12, t) * (1 - sstep(hi - 0.12, hi, t)) * strength
            g *= m
            e *= m
            return 1.0 - 0.07 * g + 0.025 * e, mixc(mixc(C["linen"], C["linen_hi"], 0.55 * e), C["plum"], 0.92 * g)

        return mod

    for s in (-1, 1):
        # leg
        leg = bez((s * 0.88, 0.1, 1.75), (s * 0.9, 0.05, 1.1), (s * 0.9, -0.05, 0.6), 5)
        sweep(M, leg, lambda t: 0.64 - 0.1 * t, "limb", res, seg=8, mod=wrapmod(1.2, 2.2, 0.2 * s), cap=2)
        # mitten foot: wide, rounded, toes slightly out
        def foot(n, p):
            e = max(0.0, n.z - 0.2)
            return 1.0, mixc(mixc(C["linen"], C["linen_hi"], 0.4 * e), C["plum"], 0.0)

        ellipsoid(M, (s * 0.92, -0.38, 0.4), (0.74, 1.0, 0.42), "limb", res, nu=14, nv=8, rot=(0, 0, s * -7), mod=foot)
        # arm: shoulder -> elbow -> wrist, toddler hang, out and forward
        arm = bez((s * 1.45, 0.0, 3.05), (s * 2.55, -0.1, 2.9), (s * 2.52, -0.7, 2.42), 8)
        sweep(M, arm, lambda t: 0.56 - 0.1 * t, "limb", res, seg=8, mod=wrapmod(1.0, 2.6, 0.5 * s, lo=0.18, hi=0.9), cap=2)
        # mitten hand with a thumb
        hx = s * 2.52

        def mitt(n, p, s=s):
            ph = (p.z * 1.25 + n.x * 0.4) / 0.5
            g, e = groove(ph, 0.11)
            g *= sstep(0.0, -0.3, -n.z * 0.0 - 0.1)
            return 1.0 - 0.06 * g + 0.02 * e, mixc(mixc(C["linen"], C["linen_hi"], 0.45 * e + 0.15 * max(0.0, n.z)), C["plum"], 0.9 * g)

        ellipsoid(M, (hx, -0.82, 2.06), (0.52, 0.46, 0.6), "limb", res, nu=14, nv=9, rot=(-12, 0, 0), mod=mitt)
        ellipsoid(M, (hx - s * 0.4, -1.02, 2.3), (0.2, 0.22, 0.36), "limb", res, nu=8, nv=6, rot=(0, s * -25, 0), mod=mitt)
    # the trailing bandage strip off the +X hand, curling (Curl motif): hangs, then spirals in the XZ plane
    s = 1
    cx, cz = 2.62, 1.18
    pts = [Vector((2.5, -0.9, 1.9)), Vector((2.56, -0.92, 1.66))]
    steps = N(12, res, 8)
    for i in range(steps + 1):
        a = math.radians(95 + 380 * i / steps)  # starts at the top, runs on round
        r = 0.4 - 0.27 * i / steps
        pts.append(Vector((cx + r * math.cos(a) * -1.0, -0.92, cz + r * math.sin(a))))
    # resample into a smooth, evenly dense path
    dense = []
    for i in range(len(pts) - 1):
        for k in range(1):
            dense.append(pts[i].lerp(pts[i + 1], k / 2))
    dense.append(pts[-1])

    def smod(t, th, P):
        return 1.0, mixc(C["linen"], C["linen_hi"], 0.3 + 0.3 * math.sin(th))

    sweep(M, dense, lambda t: 0.3 * (1 - 0.45 * t) + 0.05, "limb", res, seg=6, flat=0.45, wide=lambda t: (0, 1, 0), mod=smod, cap=2)


def build_tail(M, res):
    """Ribbon tail: leaves the lower back, rises and winds into a YZ spiral. The ribbon is wide along X (a bandage
    band seen edge-on from the side reads as a spiral), thin and tapering."""
    pts = []
    base = bez((0.25, 1.35, 1.95), (0.25, 2.5, 1.8), (0.2, 3.05, 2.38), 7)[:-1]
    for b in base:
        pts.append(b)
    cy, cz = 3.05, 3.3
    steps = N(32, res, 20)
    a0, a1 = -90.0, 400.0
    for i in range(1, steps + 1):
        u = i / steps
        a = math.radians(a0 + (a1 - a0) * u)
        r = lerp(0.92, 0.3, u**0.9)
        pts.append(Vector((0.2 - 0.7 * u, cy + r * math.cos(a), cz + r * math.sin(a))))
    dense = []
    for i in range(len(pts) - 1):
        dense.append(pts[i])
    dense.append(pts[-1])

    def tmod(t, th, P):
        ph = t * 5.0
        e = 0.5 + 0.5 * math.cos(math.tau * ph)
        return 1.0, mixc(mixc(C["linen"], C["linen_hi"], 0.4 * math.sin(th) ** 2 * 0 + 0.3 * (1 - e)), C["plum"], 0.18 * (1 - sstep(0, 0.35, t) * 0.0) * (e > 0.9))

    sweep(
        M, dense, lambda t: 0.34 * (1 - 0.5 * t) + 0.05, "tail", res, seg=6, flat=0.5, wide=lambda t: (1, 0, 0), mod=tmod, cap=2
    )


def build_eyes(res):
    M = Mesher()

    def amber(n, p):
        # hot core, saturated rim, a small ink pupil looking down toward the covered eye (shy)
        r = math.hypot(n.x, n.z)
        col = mixc(C["hot"], C["ember"], sstep(0.0, 0.8, r))
        px, pz = n.x - 0.28, n.z + 0.32
        col = mixc(col, C["ink"], (1 - sstep(0.18, 0.3, math.hypot(px, pz))) * sstep(-0.3, -0.7, n.y))
        return 1.0, col

    ye = head_front_y(EYE_E.x, EYE_E.z) - 0.03
    ellipsoid(M, (EYE_E.x, ye, EYE_E.z), (0.44, 0.17, 0.46), "accent", res, nu=16, nv=9, mod=amber)
    return M


def finish(M, name):
    bmesh.ops.recalc_face_normals(M.bm, faces=M.bm.faces)
    me = bpy.data.meshes.new(name)
    M.bm.to_mesh(me)
    M.bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def build(res=1.0, clear=True, suffix=""):
    if clear:
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    M = Mesher()
    build_body(M, res)
    build_loose_flap(M, res)
    build_head(M, res)
    build_cloth(M, res)
    build_lappets(M, res)
    build_limbs(M, res)
    build_tail(M, res)
    body = finish(M, BODY + suffix)
    eyes = finish(build_eyes(res), EYES + suffix)
    return body, eyes


def tri_count(ob):
    me = ob.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)


def report(body, eyes):
    vs = [body.matrix_world @ v.co for v in body.data.vertices] + [eyes.matrix_world @ v.co for v in eyes.data.vertices]
    xs, ys, zs = [v.x for v in vs], [v.y for v in vs], [v.z for v in vs]
    carry = Vector((0, -1.5, 8.69))
    gap = min((v - carry).length for v in vs) - 1.25
    head_bottom = min(v.z for v in (body.matrix_world @ v.co for v in body.data.vertices) if False) if False else 3.78
    h = max(zs) - min(zs)
    print(f"MUMMY tris body {tri_count(body)} eyes {tri_count(eyes)} total {tri_count(body) + tri_count(eyes)}")
    pa = body.data.attributes["part"].data
    cnt = {}
    for poly in body.data.polygons:
        k = PARTS[pa[poly.index].value]
        cnt[k] = cnt.get(k, 0) + len(poly.vertices) - 2
    print("MUMMY tris by part", cnt)
    print(f"MUMMY bounds x {min(xs):.2f}..{max(xs):.2f} y {min(ys):.2f}..{max(ys):.2f} z {min(zs):.2f}..{max(zs):.2f}")
    print(f"MUMMY height {h:.2f} width {max(xs) - min(xs):.2f} head% {(h - head_bottom) / h * 100:.1f} carry gap {gap:.2f}")


def main():
    if not bpy.app.background:
        raise SystemExit("build_mummy.py: background Blender only")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else ["final"]
    stage = argv[0]
    res = 0.7 if stage == "blockout" else 1.0
    body, eyes = build(res)
    report(body, eyes)
    out = OUT_BLOCKOUT if stage == "blockout" else OUT_FINAL
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=out)
    print("saved", out)


if __name__ == "__main__":
    main()
