"""Vampire round 3b (one internal iteration after the R3 self-review; background Blender only):

  blender -b --factory-startup --python tools/blender/vampire/build_vampire_r4.py

Keeps R2's face (asymmetric amber carved-light eyes, heavy lid, fang nubs, egg head with cheeks, droopy notched
ears), enlarged 1.25x, and refits everything else to the shipped family: chunky, squat, big-headed.

 - Proportions: total about 6.0 (Skeleton 6.0, Ghost 6.15), head about 44 percent of it, short stout legs, a
   pear coat that is widest at the hem (about 1.6x the shoulder width), thick sleeves, big mitten hands.
 - Pose: stoop (head forward, chin down, eyes looking up from under the heavy lid), head cocked about 10 deg, one
   hand resting at the chest and the other bent slightly out.
 - Collar: a thick rolled stand-up funnel round the back and sides of the neck, 3 rounded lobes, tallest on the
   left, plum outside / teal inside, its lip rolling outward into ONE curl.
 - Hair: a sleek painted shape flush to the skull with a centre parting and one curl lifting off the crown.
 - Hem: 5 big rounded scallops with amber trim; capelet lobes drape over the shoulders and show from the front.
 - Painted gradients as vertex colours (the method of tools/blender/werewolf/render_review.py: a CORNER
   FLOAT_COLOR attribute). 4 meshes, tuned toward the 6,000 triangle budget.

Blender coordinates: 1 BU = 1 stud, Z up, faces -Y, origin on the ground under the root.
Saves art/blender/monsters/vampire/explore/SS_Vampire_R3.blend.
"""

import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "vampire", "explore", "SS_Vampire_R4.blend")
CARRY = Vector((0, -1.5, 8.69))
CLEAR_R = 1.75

PALETTE = {
    "coat": "#4A2F5E",
    "cape": "#5B3A74",
    "lining": "#2E7782",
    "face": "#CDBFE0",
    "skin2": "#B58FB8",
    "ink": "#241733",
    "eyes": "#FFC25A",
    "accent": "#F2C14E",
    "cream": "#F2EAD8",
    "dark": "#120C1C",
}
PART_MATS = {
    "coat": ["coat"],
    "cape": ["cape", "lining"],
    "collar": ["cape", "lining"],
    "head": ["face"],
    "hands": ["face"],
    "ears": ["face", "skin2"],
    "hair": ["ink"],
    "ink": ["ink"],
    "eyes": ["eyes"],
    "dark": ["dark"],
    "cream": ["cream"],
    "accent": ["accent"],
}
GROUPS = {  # final meshes
    "Body": ["coat", "ink", "accent"],
    "Cape": ["cape", "collar"],
    "Head": ["head", "hands", "ears", "hair", "cream"],
    "Face": ["eyes", "dark"],
}
REMESH = {"head": (0.3, 6), "hands": (0.27, 4), "ears": (0.2, 6)}
K = 1.25  # head scale versus round 2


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


def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def spline(ctrl, n=8):
    p = [Vector(c) for c in ctrl]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(len(ctrl) - 1):
        p0, p1, p2, p3 = p[i], p[i + 1], p[i + 2], p[i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t**3))
    out.append(p[-2].copy())
    return out


def tag_new(bm, before, mi):
    for f in bm.faces:
        if f not in before:
            f.material_index = mi


def loft(bm, rings, close=False, caps=True, mi=0, flip=False):
    before = set(bm.faces)
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    span = n if close else n - 1
    for a, b in zip(vr, vr[1:]):
        for i in range(n if close else span):
            j = (i + 1) % n
            q = (a[i], a[j], b[j], b[i])
            bm.faces.new(q[::-1] if flip else q)
    if caps and close:
        bm.faces.new(list(reversed(vr[0])) if not flip else vr[0])
        bm.faces.new(vr[-1] if not flip else list(reversed(vr[-1])))
    tag_new(bm, before, mi)
    return vr


def sweep(bm, path, radius, segs=10, mi=0, front=(0, -1, 0), caps=True):
    m = len(path)
    tans = [(path[min(i + 1, m - 1)] - path[max(i - 1, 0)]).normalized() for i in range(m)]
    ref = Vector(front)
    if abs(ref.dot(tans[0])) > 0.95:
        ref = Vector((1, 0, 0))
    n = (ref - tans[0] * ref.dot(tans[0])).normalized()
    rings = []
    for i, (p, t) in enumerate(zip(path, tans)):
        if i:
            n = tans[i - 1].rotation_difference(t) @ n
            n = (n - t * n.dot(t)).normalized()
        b = t.cross(n)
        r = radius(i / (m - 1))
        rings.append([p + (n * math.cos(k / segs * math.tau) + b * math.sin(k / segs * math.tau)) * r for k in range(segs)])
    return loft(bm, rings, close=True, caps=caps, mi=mi)


def blob(bm, center, radii, fwd=(0, -1, 0), up=(0, 0, 1), segs=12, rings=7, mi=0):
    before = set(bm.faces)
    f = Vector(fwd).normalized()
    r = f.cross(Vector(up)).normalized()
    u = r.cross(f)
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    for v in geom["verts"]:
        x, y, z = v.co
        v.co = Vector(center) + r * x * radii[0] + f * y * radii[1] + u * z * radii[2]
    tag_new(bm, before, mi)


def cone(bm, base, tip, r_base, r_tip=0.0, segs=8, mi=0):
    before = set(bm.faces)
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation((base + tip) / 2) @ rot
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r_base, radius2=max(r_tip, 0.001), depth=axis.length, matrix=m)
    tag_new(bm, before, mi)


def lobed_outline(ang0, ang1, lobes, r_tip, r_notch, per=4):
    pts = [(0.0, 0.0)]
    for j in range(lobes):
        for k in range(0 if j == 0 else 1, per + 1):
            t = k / per
            a = math.radians(ang0 + (ang1 - ang0) * (j + t) / lobes)
            r = r_notch + (r_tip - r_notch) * math.sin(math.pi * t) ** 0.55
            pts.append((math.cos(a) * r, math.sin(a) * r))
    return pts


def panel(bm, xf, outline, thick=0.2, bend=0.0, rings=2, mi_front=0, mi_back=0, mi_wall=0):
    rim = outline[1:]
    n = len(rim)

    def vert(u, v, side):
        return bm.verts.new(xf @ Vector((u, bend * u * u + side * thick, v)))

    grid = [[[vert(p[0] * (r / rings), p[1] * (r / rings), side) for p in rim] for r in range(1, rings + 1)] for side in (0, 1)]
    centers = [vert(0, 0, 0), vert(0, 0, 1)]
    made = []

    def face(vs, mi):
        try:
            f = bm.faces.new(vs)
            f.material_index = mi
            made.append(f)
        except ValueError:
            pass

    for side, mi in ((0, mi_front), (1, mi_back)):
        ring0 = grid[side][0]
        for i in range(n):
            j = (i + 1) % n
            face((centers[side], ring0[i], ring0[j]) if side == 0 else (centers[side], ring0[j], ring0[i]), mi)
        for r in range(rings - 1):
            for i in range(n):
                j = (i + 1) % n
                a, b = grid[side][r][i], grid[side][r][j]
                c, d = grid[side][r + 1][j], grid[side][r + 1][i]
                face((a, b, c, d) if side == 0 else (a, d, c, b), mi)
    for i in range(n):
        j = (i + 1) % n
        face((grid[0][-1][i], grid[1][-1][i], grid[1][-1][j], grid[0][-1][j]), mi_wall)
    face((centers[0], centers[1], grid[1][0][0], grid[0][0][0]), mi_wall)
    face((centers[0], grid[0][0][n - 1], grid[1][0][n - 1], centers[1]), mi_wall)
    bmesh.ops.recalc_face_normals(bm, faces=made)


class Parts:
    def __init__(self):
        self.bms = {p: bmesh.new() for p in PART_MATS}

    def __getitem__(self, k):
        return self.bms[k]


# ---- coat: a squat pear, widest at the hem ------------------------------------------------------

COAT_CTRL = [  # (half-width rx, centre y, z) hem to the top under the head
    (1.66, 0.7, 0.98),
    (1.5, 0.64, 1.5),
    (1.25, 0.48, 2.1),
    (1.05, 0.2, 2.6),
    (0.9, -0.1, 3.0),
    (0.62, -0.22, 3.4),
]
LEAN_X = 0.28


def coat_at(z):
    pts = COAT_CTRL
    if z <= pts[0][2]:
        return pts[0][1], pts[0][0]
    for a, b in zip(pts, pts[1:]):
        if z <= b[2]:
            t = (z - a[2]) / (b[2] - a[2])
            return a[1] + (b[1] - a[1]) * t, a[0] + (b[0] - a[0]) * t
    return pts[-1][1], pts[-1][0]


def lean(z):
    return LEAN_X * smoothstep(1.6, 3.4, z)


def build_coat(P):
    bm, A = P["coat"], P["accent"]
    segs = 25
    ctrl = spline([Vector(c) for c in COAT_CTRL], 2)
    rings = []
    for c in ctrl:
        rx, cy, z = c.x, c.y, c.z
        wt = 1 - smoothstep(0.95, 1.9, z)
        ring = []
        for k in range(segs):
            th = k / segs * math.tau
            drop = 0.5 * abs(math.sin(2.5 * th)) ** 0.55  # 5 big rounded scallops with a slight point
            zz = z + (0.5 - drop) * wt
            fold = 1 + 0.03 * math.cos(4 * th + 0.8) * (0.35 + wt)
            r = rx * fold
            ring.append(Vector((lean(z) + math.sin(th) * r, cy - math.cos(th) * r * 0.82, zz)))
        rings.append(ring)
    vr = loft(bm, rings, close=True, caps=False)
    bm.faces.new(vr[-1])
    # amber hem trim along the scalloped edge
    hem = [v.co.copy() for v in vr[0]]
    hem.append(hem[0].copy())
    sweep(A, hem, lambda t: 0.055, segs=4, caps=False)
    # lapel edge trim, a shallow V down the front
    for s in (1, -1):
        pts = []
        for z in (3.3, 2.95, 2.55, 2.1, 1.7, 1.3):
            cy, rx = coat_at(z)
            x = s * (0.14 + 0.5 * (3.3 - z) / 2.0)
            y = cy - rx * 0.82 * math.sqrt(max(0.01, 1 - (x / rx) ** 2)) - 0.02
            pts.append(Vector((lean(z) + x, y, z)))
        sweep(A, pts, lambda t: 0.05, segs=4, caps=True)
    blob(bm, (0.2, -0.3, 3.55), (0.56, 0.5, 0.32), segs=10, rings=5)  # neck stub closes the gap under the chin
    for z, rr in ((3.05, 0.13), (2.55, 0.125), (2.05, 0.12)):
        cy, rx = coat_at(z)
        blob(A, (lean(z), cy - rx * 0.82 + 0.0, z), (rr, 0.08, rr), segs=8, rings=5)


def lobe_fn(th, k=3):
    return max(0.0, math.cos(k * (th - math.pi))) ** 0.8


def build_capelet(P):
    """Short capelet over the shoulders; three rounded lobes (60, 180, 300 degrees) draping slightly forward."""
    bm = P["cape"]
    segs, R = 27, 3
    z_top, z_cusp, drop = 3.1, 2.4, 1.05

    def ring_pts(inset):
        out = []
        for i in range(R + 1):
            u = i / R
            ring = []
            for k in range(segs):
                th = k / segs * math.tau
                lb = lobe_fn(th)
                w = 1.15 if abs(math.sin(th)) > 0.5 else 0.8  # the side lobes are the long ones
                z = z_top - (z_top - z_cusp) * u**1.1 - drop * lb * w * u**2
                r = 0.8 + 0.62 * u**0.7 + 0.5 * lb * u**2 - inset
                cy, _ = coat_at(z)
                ring.append(Vector((lean(z) + math.sin(th) * r, cy - 0.12 - math.cos(th) * r * 0.9, z)))
            for _ in range(2):
                ring = [0.25 * ring[k - 1] + 0.5 * ring[k] + 0.25 * ring[(k + 1) % len(ring)] for k in range(len(ring))]
            out.append(ring)
        return out

    outer, inner = ring_pts(0.0), ring_pts(0.11)
    loft(bm, outer, close=True, caps=False, mi=0)
    loft(bm, inner, close=True, caps=False, mi=1, flip=True)
    before = set(bm.faces)
    for ra, rb in ((outer[-1], inner[-1]), (outer[0], inner[0])):
        va = [bm.verts.new(p) for p in ra]
        vb = [bm.verts.new(p) for p in rb]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((va[i], va[j], vb[j], vb[i]))
    tag_new(bm, before, 1)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rim = [v.copy() for v in outer[-1]]
    rim.append(rim[0].copy())
    sweep(bm, rim, lambda t: 0.1, segs=6, caps=False, mi=1)  # teal lining edge, not amber


def build_collar(P):
    """Thick rolled stand-up funnel round the back and sides of the neck: 3 rounded lobes, tallest on the
    left (+X), plum outside, teal inside, the lip rolling outward into ONE curl."""
    bm = P["collar"]
    N, S = 18, 3
    a0, a1 = 40.0, 320.0
    z0 = 3.0
    lobes = ((108.0, 0.78), (180.0, 0.92), (252.0, 0.66))

    def ztop(deg):
        h = 0.3
        for c, hh in lobes:
            h = max(h, hh * math.sqrt(max(0.0, 1 - ((deg - c) / 44.0) ** 2)))
        return z0 + h

    def point(deg, s, inset):
        th = math.radians(deg)
        h = ztop(deg) - z0
        r = 0.7 + 0.3 * s**1.3 - inset
        z = z0 + h * s
        return Vector((0.14 + math.sin(th) * r, -0.12 + 0.1 * s - math.cos(th) * r * 0.78, z))

    degs = [a0 + (a1 - a0) * i / (N - 1) for i in range(N)]
    outer = [[point(d, s / S, 0.0) for d in degs] for s in range(S + 1)]
    inner = [[point(d, s / S, 0.17) for d in degs] for s in range(S + 1)]
    loft(bm, outer, close=False, caps=False, mi=0)
    loft(bm, inner, close=False, caps=False, mi=1, flip=True)
    before = set(bm.faces)
    for idx in (0, -1):  # side walls and base seam
        va = [bm.verts.new(r[idx]) for r in outer]
        vb = [bm.verts.new(r[idx]) for r in inner]
        for s in range(S):
            bm.faces.new((va[s], vb[s], vb[s + 1], va[s + 1]))
    va = [bm.verts.new(p) for p in outer[0]]
    vb = [bm.verts.new(p) for p in inner[0]]
    for i in range(N - 1):
        bm.faces.new((va[i], va[i + 1], vb[i + 1], vb[i]))
    tag_new(bm, before, 0)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # thick tube lip along the top edge, then the single outward curl past the left end
    lip = [point(d, 1.0, -0.03) for d in degs[::-1]]
    e = lip[-1]
    curl = [e + Vector(d) for d in ((0.12, -0.1, 0.05), (0.26, -0.15, 0.09), (0.37, -0.16, 0.0), (0.37, -0.14, -0.1), (0.28, -0.12, -0.17))]
    path = spline(lip[::2] + [lip[-1]] + curl, 2)
    sweep(bm, path, lambda t: 0.15 - 0.08 * max(0.0, (t - 0.6) / 0.4), segs=8, mi=0)


# ---- head -----------------------------------------------------------------------------------------

HC = Vector((0.05, -0.3, 5.1))
HR = Euler((math.radians(16), math.radians(10), 0), "XYZ").to_matrix()
RX, RY, RZ = 0.84 * K, 0.76 * K, 0.96 * K


def hs(x, z):
    y = -RY * math.sqrt(max(1e-6, 1 - (x / RX) ** 2 - (z / RZ) ** 2))
    return Vector((x, y, z)), Vector((x / RX**2, y / RY**2, z / RZ**2)).normalized()


def hw(p):
    return HC + HR @ Vector(p)


def hn(n):
    return HR @ Vector(n)


def on_head(bm, x, z, radii, off=0.0, mi=0, segs=8, rings=5, roll=0.0):
    """R2-unit placement scaled by K."""
    p, n = hs(x * K, z * K)
    up = hn(Vector((math.sin(math.radians(roll)), 0, math.cos(math.radians(roll)))))
    blob(bm, hw(p + n * off * K), (radii[0] * K, radii[1] * K, radii[2] * K), fwd=hn(n), up=up, segs=segs, rings=rings, mi=mi)


def build_head(P):
    H, E, D, C = P["head"], P["eyes"], P["dark"], P["cream"]
    fw, up = hn((0, -1, 0)), hn((0, 0, 1))
    blob(H, hw((0, 0, 0)), (RX, RY, RZ), fwd=fw, up=up, segs=22, rings=12)
    blob(H, hw((0, -0.1 * K, -0.62 * K)), (0.66 * K, 0.62 * K, 0.52 * K), fwd=fw, up=up, segs=14, rings=8)
    for s in (1, -1):
        blob(H, hw((0.52 * K * s, -0.52 * K, -0.3 * K)), (0.34 * K, 0.3 * K, 0.3 * K), fwd=fw, up=up, segs=12, rings=7)
    on_head(H, 0, -0.1, (0.12, 0.1, 0.1), off=0.02)
    on_head(H, 0.36, 0.36, (0.4, 0.16, 0.12), off=-0.01, roll=-14)
    on_head(H, -0.36, 0.42, (0.36, 0.15, 0.11), off=-0.01, roll=10)
    on_head(H, 0.02, -0.34, (0.3, 0.1, 0.1), roll=6)
    for s, big, lid in ((1, 0.88, True), (-1, 1.08, False)):
        x, z = 0.36 * s, 0.1
        on_head(D, x, z, (0.31 * big, 0.08, 0.36 * big), off=-0.02, roll=-8 * s, segs=10, rings=6)
        on_head(E, x, z - 0.015, (0.21 * big, 0.05, 0.27 * big), off=0.045, roll=-8 * s, segs=8, rings=5)
        # pupils sit high: looking up from under the heavy lid
        on_head(D, x + 0.02 * s, z + 0.085, (0.075, 0.03, 0.13 * big), off=0.085, roll=-8 * s, segs=8, rings=5)
        if lid:
            on_head(H, x, z + 0.2, (0.33, 0.12, 0.17), off=0.075, roll=-16 * s, segs=10, rings=6)
    on_head(D, 0.03, -0.43, (0.22, 0.05, 0.07), roll=8, segs=10, rings=5)
    for fx in (-0.1, 0.12):
        p, n = hs(fx * K, -0.44 * K)
        base = hw(p + n * 0.02 * K)
        cone(C, base, base + HR @ Vector((0, -0.01 * K, -0.15 * K)), 0.065 * K, 0.02 * K, segs=8)
    build_hair(P)


def ell(az, el, off):
    """Head-local point on the egg: azimuth 0 faces front, +az toward +X; el is elevation."""
    ce = math.cos(el)
    p = Vector((RX * math.sin(az) * ce, -RY * math.cos(az) * ce, RZ * math.sin(el)))
    n = Vector((p.x / RX**2, p.y / RY**2, p.z / RZ**2)).normalized()
    return p + n * off


def build_hair(P):
    """ONE small curl lifting off the crown, slightly off-centre. The hair itself is painted on the head mesh."""
    bm = P["hair"]
    pts = [(0.3, 0.22, 1.08), (0.33, 0.2, 1.24), (0.4, 0.06, 1.34), (0.48, -0.12, 1.33), (0.5, -0.24, 1.22)]
    path = [hw(p) for p in spline(pts, 3)]
    sweep(bm, path, lambda t: 0.12 * (1 - t) + 0.065, segs=7)
    blob(bm, path[-1], (0.075, 0.075, 0.075), segs=7, rings=5)


EAR_OUT = [  # (u outward along the ear, v up), root inside the head, 2 soft scallops on the trailing edge
    (-0.35, 0.55), (0.3, 0.7), (0.9, 0.62), (1.4, 0.38), (1.78, 0.05), (1.9, -0.2), (1.75, -0.5), (1.55, -0.6),
    (1.36, -0.52), (1.2, -0.4), (1.06, -0.58), (0.86, -0.74), (0.66, -0.66), (0.5, -0.48), (0.1, -0.5), (-0.35, -0.45),
]


def build_ears(P):
    """Wide soft bat ears drooping outward and DOWN (world-space droop), notched trailing edge; the slab is later
    voxel-remeshed and smoothed into soft lobes."""
    bm = P["ears"]
    for side, L, droop, W in ((1, 1.0, 27.0, 0.9), (-1, 0.86, 22.0, 0.85)):
        root = hw(ell(side * math.radians(88), math.radians(30), -0.1))
        d = math.radians(droop)
        du = Vector((side * math.cos(d), 0.0, -math.sin(d)))
        dv = Vector((side * math.sin(d), 0.0, math.cos(d)))
        thick = 0.3
        rings = []
        for sgn in (-1, 1):
            ring = []
            for u, v in EAR_OUT:
                uu, vv = u * L, v * W * L
                cup = -0.16 * max(0.0, uu / 1.9) ** 2  # tips cup slightly forward
                ring.append(bm.verts.new(root + du * uu + dv * vv + Vector((0, cup + sgn * thick * 0.5, 0))))
            rings.append(ring)
        n = len(EAR_OUT)
        bm.faces.new(rings[0])
        bm.faces.new(list(reversed(rings[1])))
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((rings[0][j], rings[0][i], rings[1][i], rings[1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


# ---- limbs ----------------------------------------------------------------------------------------


def mitten(P, c, fdir, side):
    """Big mitten: palm blob, a thumb nub, three chubby finger nubs along fdir."""
    Hn = P["hands"]
    f = Vector(fdir).normalized()
    r = f.cross(Vector((0, -1, 0)))
    r = r.normalized() if r.length > 1e-3 else Vector((1, 0, 0))
    blob(Hn, c, (0.44, 0.38, 0.44), fwd=(0, -1, 0), up=f, segs=12, rings=7)
    blob(Hn, c + r * 0.4 * side + f * 0.1 + Vector((0, -0.08, 0)), (0.17, 0.17, 0.25), fwd=(0, -1, 0), up=f, segs=8, rings=5)
    for k in (-1, 0, 1):
        blob(Hn, c + f * 0.44 + r * 0.2 * k + Vector((0, -0.04, 0)), (0.14, 0.15, 0.26), fwd=(0, -1, 0), up=f, segs=8, rings=5)


def arm(P, pts, fdir, side):
    Cc, Cp = P["coat"], P["cape"]
    sh, el, wr = [Vector(p) for p in pts]
    sweep(Cc, spline([sh, el, wr], 2), lambda t: 0.45 - 0.08 * t, segs=8)
    blob(Cc, sh, (0.5, 0.46, 0.44), segs=10, rings=6)
    d = (wr - el).normalized()
    sweep(Cp, [wr - d * 0.12, wr + d * 0.1], lambda t: 0.5, segs=8, mi=1)
    mitten(P, wr + d * 0.42, fdir, side)


def build_limbs(P):
    I, A = P["ink"], P["accent"]
    # right arm (-X): the hand rests at the chest, fingers toward the opposite shoulder
    arm(P, [(-0.9, -0.15, 2.85), (-1.4, -0.45, 2.2), (-0.72, -0.92, 2.35)], (0.55, 0, 0.85), -1)
    # left arm (+X): bent slightly out, an open hand
    arm(P, [(0.92 + LEAN_X * 0.5, -0.15, 2.85), (1.5, -0.3, 2.15), (1.7, -0.62, 1.5)], (0.15, -0.2, -0.95), 1)
    for s in (1, -1):
        leg = spline([Vector((0.62 * s, 0.9, 1.4)), Vector((0.64 * s, 0.62, 0.9)), Vector((0.64 * s, 0.45, 0.5))], 2)
        sweep(I, leg, lambda t: 0.44 - 0.05 * t, segs=8)
        blob(I, (0.64 * s, -0.3, 0.36), (0.54, 1.0, 0.38), segs=12, rings=7)
        toe = spline([Vector((0.64 * s, -0.85, 0.42)), Vector((0.64 * s, -1.22, 0.55)), Vector((0.64 * s, -1.42, 0.7)), Vector((0.64 * s, -1.3, 0.84)), Vector((0.64 * s, -1.16, 0.78))], 2)
        sweep(I, toe, lambda t: 0.27 * (1 - t) + 0.1, segs=8)
        blob(A, (0.64 * s, -0.55, 0.78), (0.15, 0.08, 0.1), segs=8, rings=5)


# ---- painted vertex colours ---------------------------------------------------------------------------


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(4))


def hair_paint(c, p):
    """Sleek centre-parted hair as a painted region flush to the skull: forehead and the very top stay lilac."""
    pn = Vector((p.x / RX, p.y / RY, p.z / RZ)).normalized()
    az = math.atan2(pn.x, -pn.y)
    el = math.asin(max(-1.0, min(1.0, pn.z)))
    a = abs(az) / math.pi
    hl = math.radians(40 - 46 * smoothstep(0.0, 1.0, a) ** 0.7 + 4 * math.sin(3 * az + 0.5))
    m = smoothstep(hl - 0.05, hl + 0.08, el)
    m *= 1 - 0.6 * smoothstep(math.radians(76), math.radians(90), el)  # skull shows through at the top
    part_w = 0.05 + 0.06 * (1 - smoothstep(math.radians(40), math.radians(85), el))
    m *= smoothstep(part_w * 0.5, part_w * 1.6, abs(pn.x))  # centre parting: a lilac line
    hair_lo, hair_hi = hex_to_linear("#2B1A40"), hex_to_linear("#5A4078")
    hc = lerp(hair_lo, hair_hi, 0.15 + 0.6 * smoothstep(0.2, 1.0, pn.z) + 0.1 * math.sin(14 * az))
    return lerp(c, hc, m * 0.92)


def paint(obj, part):
    """FLOAT_COLOR CORNER attribute 'Col' (the render_review.py method), painted gradients per part."""
    mesh = obj.data
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    L = hex_to_linear
    ink, plum, plum_hi = L(PALETTE["ink"]), L(PALETTE["coat"]), L("#6B4686")
    teal, teal_glow = L("#1F5A66"), L("#5BC9BC")
    cape_a, cape_b = L(PALETTE["coat"]), L(PALETTE["cape"])
    skin, warm, deep = L(PALETTE["face"]), L("#E9B8C6"), L("#9C86BA")
    ink2 = L("#3A2A52")
    amber = L(PALETTE["accent"])
    HRi = HR.inverted()
    for poly in mesh.polygons:
        mi = poly.material_index
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index]
            co, n = v.co, v.normal
            z = co.z
            if part in ("coat",):
                c = lerp(ink, plum, smoothstep(0.7, 2.4, z))
                c = lerp(c, plum_hi, 0.55 * smoothstep(2.7, 3.8, z) + 0.12 * max(0.0, n.z))
            elif part in ("cape", "collar"):
                if mi == 0:
                    c = lerp(L("#58377A"), L("#8660AE"), 0.75 * smoothstep(1.9, 3.2, z) if part == "cape" else 0.7 * smoothstep(3.0, 4.0, z))
                else:
                    t = smoothstep(3.2, 2.0, z) if part == "cape" else smoothstep(3.2, 5.0, z)
                    c = lerp(teal, teal_glow, t)
            elif part == "ink":
                c = lerp(ink, ink2, smoothstep(0.2, 1.4, z))
            elif part == "accent":
                c = lerp(amber, L("#FFE08A"), 0.3 * max(0.0, n.z))
            elif part in ("head", "hands", "ears"):
                if part == "ears":
                    inner = smoothstep(0.0, 0.5, -n.y)  # the front/inner face
                    c = lerp(lerp(L("#8A68A6"), L("#76589A"), 0.4), lerp(L("#CBA3D0"), L("#B48CC2"), 0.35), inner)
                else:
                    c = skin
                    p = HRi @ (co - HC)
                    for cx in (-1, 1):
                        d = (p - Vector((cx * 0.65 * K, -0.7 * K, -0.35 * K))).length
                        c = lerp(c, warm, 0.5 * (1 - smoothstep(0.1, 0.62 * K, d)))
                    c = lerp(c, deep, 0.28 * smoothstep(-0.4, -1.2, p.z) * (1 if n.z < 0 else 0.4))
                    if part == "head":
                        c = hair_paint(c, p)
            elif part == "hair":
                c = lerp(ink, ink2, 0.25 + 0.75 * smoothstep(4.6, 5.9, z))
            elif part == "eyes":
                c = lerp(L("#FFB347"), L("#FFE9A0"), 0.7)
            elif part == "cream":
                c = L(PALETTE["cream"])
            else:
                c = L(PALETTE["dark"])
            col.data[li].color = c
    mesh.color_attributes.active_color = col
    mesh.color_attributes.render_color_index = list(mesh.color_attributes.keys()).index("Col")


def post_process(objs):
    """Baked painted-edge response on the vertex colours: cavity/AO, darker toward silhouette edges (front and
    3/4 views), lighter rim on the top planes, low-frequency value/hue breakup. Eyes are left alone."""
    from mathutils import noise
    from mathutils.bvhtree import BVHTree

    verts, tris, off = [], [], 0
    for o in objs:
        verts += [o.matrix_world @ v.co for v in o.data.vertices]
        o.data.calc_loop_triangles()
        tris += [tuple(off + i for i in t.vertices) for t in o.data.loop_triangles]
        off += len(o.data.vertices)
    bvh = BVHTree.FromPolygons(verts, tris)
    golden = math.pi * (3 - math.sqrt(5))
    views = [Vector((0, -1, 0)), Vector((-0.6, -0.8, 0)), Vector((0.6, -0.8, 0)), Vector((1, 0, 0)), Vector((-1, 0, 0))]
    cool, warm_t = Vector((0.9, 0.97, 1.12)), Vector((1.1, 1.0, 0.9))
    rim_col = Vector((1.0, 0.9, 1.0))
    for o in objs:
        if "Face" in o.name:
            continue
        me = o.data
        col = me.color_attributes["Col"]
        vf = []
        for v in me.vertices:
            n = v.normal.normalized()
            t = n.cross(Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))).normalized()
            b = n.cross(t)
            occ = 0.0
            K_RAYS = 14
            for i in range(K_RAYS):
                u = (i + 0.5) / K_RAYS
                el = math.asin(0.25 + 0.75 * u)
                ph = i * golden
                d = (n * math.sin(el) + (t * math.cos(ph) + b * math.sin(ph)) * math.cos(el)).normalized()
                hit = bvh.ray_cast(v.co + n * 0.03, d, 1.0)
                if hit[0] is not None:
                    occ += 1.0 - hit[3] / 1.0
            occ /= K_RAYS
            ao = 1.0 - 0.75 * min(1.0, occ * 1.6)
            facing = max(n.dot(w) for w in views)
            edge = 0.76 + 0.24 * smoothstep(0.0, 0.7, facing)
            val = ao * edge * 1.1
            q = v.co * 0.45
            n1 = noise.noise(q + Vector((3.1, 7.7, 1.3)))
            n2 = noise.noise(q * 1.7 + Vector((9.2, 2.4, 5.5)))
            val *= 1.0 + 0.055 * n1
            tint = cool.lerp(warm_t, 0.5 + 0.5 * n2).lerp(Vector((1, 1, 1)), 0.55)
            rim = 0.2 * smoothstep(0.45, 0.95, n.z)
            vf.append((val, tint, rim))
        for poly in me.polygons:
            for li in poly.loop_indices:
                val, tint, rim = vf[me.loops[li].vertex_index]
                c = col.data[li].color
                r = [c[0] * val * tint.x, c[1] * val * tint.y, c[2] * val * tint.z]
                r = [r[k] + (rim_col[k] * max(r) * 1.35 - r[k]) * rim * 0.6 for k in range(3)]
                col.data[li].color = (r[0], r[1], r[2], 1.0)


def remesh_part(obj, voxel, smooth_iters):
    mod = obj.modifiers.new("remesh", "REMESH")
    mod.mode = "VOXEL"
    mod.voxel_size = voxel
    mod.use_smooth_shade = True
    sm = obj.modifiers.new("smooth", "SMOOTH")
    sm.factor = 0.7
    sm.iterations = smooth_iters
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    obj.modifiers.clear()
    old = obj.data
    obj.data = me
    bpy.data.meshes.remove(old)
    me.materials.clear()


def build():
    P = Parts()
    build_coat(P)
    build_capelet(P)
    build_collar(P)
    build_head(P)
    build_ears(P)
    build_limbs(P)
    mats = {}
    for k, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Vampire_R4_" + k)
        m.diffuse_color = hex_to_linear(hx)
        mats[k] = m
    root = bpy.data.objects.new("SS_Vampire_R4", None)
    bpy.context.scene.collection.objects.link(root)
    made = {}
    for part, mat_names in PART_MATS.items():
        bm = P.bms[part]
        if not bm.verts:
            bm.free()
            continue
        mesh = bpy.data.meshes.new("SS_Vampire_R4_" + part)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new("SS_Vampire_R4_" + part, mesh)
        bpy.context.scene.collection.objects.link(obj)
        if part in REMESH:
            remesh_part(obj, *REMESH[part])
        for mn in mat_names:
            obj.data.materials.append(mats[mn])
        for poly in obj.data.polygons:
            poly.use_smooth = True
            if poly.material_index >= len(mat_names):
                poly.material_index = 0
        paint(obj, part)
        made[part] = obj
    head_vs = [v.co for v in made["head"].data.vertices]
    coat_vs = [v.co for v in made["coat"].data.vertices]
    root["head_zmin"] = min(v.z for v in head_vs)
    root["head_zmax"] = max(v.z for v in head_vs)
    root["leg_top"] = min(v.z for v in coat_vs)
    for part, obj in made.items():  # clearance of every part to the pumpkin (centre distance and surface gap)
        d = min((v.co - CARRY).length for v in obj.data.vertices)
        root["clear_" + part] = d
        print(f"  CLEAR {part}: {d:.2f} from the carry point, {d - 1.25:.2f} studs from the pumpkin surface")
    for gname, parts in GROUPS.items():
        objs = [made[p] for p in parts if p in made]
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        joined = bpy.context.view_layer.objects.active
        joined.name = joined.data.name = "SS_Vampire_R4_" + gname
        joined.parent = root
    post_process(list(root.children) if False else [o for o in bpy.data.objects if o.parent == root])
    return root


def contract_report(root):
    vs = []
    for obj in root.children:
        vs += [obj.matrix_world @ v.co for v in obj.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    near = min((v - CARRY).length for v in vs)
    tris = 0
    for o in root.children:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
        print("  mesh", o.name, len(o.data.loop_triangles), "tris", len(o.data.materials), "materials")
    width = hi.x - lo.x
    ok = lo.y >= -1.76 and 1.79 <= width <= 6.31 and hi.z <= 8.19 and near >= CLEAR_R and lo.z <= 1.0 and tris <= 6000
    print(
        f"CONTRACT R4: front {lo.y:.2f} width {width:.2f} (x {lo.x:.2f}..{hi.x:.2f}) top {hi.z:.2f} bottom {lo.z:.2f} "
        f"carryDist {near:.2f} (min {CLEAR_R}) tris {tris} -> {'OK' if ok else 'CHECK'}"
    )


def main():
    require_background()
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    root = build()
    bpy.context.view_layer.update()
    contract_report(root)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
