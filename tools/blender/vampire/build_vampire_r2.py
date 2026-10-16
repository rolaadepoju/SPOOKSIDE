"""Vampire round 2: ONE refined design, "The Velvet Flicker" (background Blender only).

  blender -b --factory-startup --python tools/blender/vampire/build_vampire_r2.py

Form language follows the shipped monsters (tools/blender/witch/witch_round3.py, ghost/ghost_round2.py,
skeleton build scripts): lofted rings with soft folds for the big mass, swept tubes for limbs, ellipsoid
blobs for chunky rounded pieces, carved dark sockets with separate luminous eye plates, every form soft
and smooth-shaded. The head and the mitten hands are voxel-remeshed and smoothed so overlapping blobs
merge into one soft surface (no capsule joints).

Design: a stooped question-mark aristocrat on long legs. A single tall pear-shaped frock coat (narrow
shoulders, flaring to a scalloped hem above the knees), a SHORT shoulder capelet whose hem is three rounded
bat-wing lobes (teal lining), one tall crooked collar curling outward on ONE side, a big egg head with
droopy notched bat ears, asymmetric carved-light eyes, tiny fang nubs, one slicked hair curl. No spikes,
no claws, no accessory (a monocle or bat companion would not read at 64 px).

Blender coordinates: 1 BU = 1 stud, Z up, faces -Y, origin on the ground under the root. Contract: front
y >= -1.76, width 1.79..6.31, height <= 8.19, nothing within 1.75 of the carry point (0, -1.5, 8.69).
Saves art/blender/monsters/vampire/explore/SS_Vampire_R2.blend.
"""

import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND_OUT = os.path.join(
    REPO, "art", "blender", "monsters", "vampire", "explore", "SS_Vampire_R2.blend"
)
CARRY = Vector((0, -1.5, 8.69))
CLEAR_R = 1.75

PALETTE = {
    "coat": "#4A2F5E",  # deep plum frock coat
    "cape": "#38234D",  # capelet outside, a touch deeper
    "lining": "#2E7782",  # teal capelet and collar lining
    "face": "#CDBFE0",  # moonlit lilac skin
    "skin2": "#A68FC4",  # ear inner, deeper lilac
    "ink": "#241733",  # hair, trousers, shoes
    "eyes": "#FFB347",  # carved-light amber
    "accent": "#F2C14E",  # candle-yellow buttons and buckles
    "cream": "#F2EAD8",  # fang nubs
    "dark": "#120C1C",  # carved sockets, mouth
}
PART_MATS = {
    "coat": ["coat"],
    "cape": ["cape", "lining"],
    "head": ["face"],
    "hands": ["face"],
    "ears": ["face", "skin2"],
    "ink": ["ink"],
    "eyes": ["eyes"],
    "dark": ["dark"],
    "cream": ["cream"],
    "accent": ["accent"],
}
# voxel remesh (size, smooth iterations) per part: merges overlapping blobs into one soft mass
REMESH = {"head": (0.16, 6), "hands": (0.12, 4)}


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


# ---- vocabulary (same ideas as witch_round3: loft, sweep, blob) ---------------------------------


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
            out.append(
                0.5
                * (
                    (2 * p1)
                    + (p2 - p0) * t
                    + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                    + (3 * p1 - p0 - 3 * p2 + p3) * t**3
                )
            )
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
    pairs = list(zip(vr, vr[1:])) + ([(vr[-1], vr[0])] if close else [])
    for a, b in pairs:
        for i in range(n):
            j = (i + 1) % n
            q = (a[i], a[j], b[j], b[i])
            bm.faces.new(q[::-1] if flip else q)
    if caps and not close:
        bm.faces.new(list(reversed(vr[0])) if not flip else vr[0])
        bm.faces.new(vr[-1] if not flip else list(reversed(vr[-1])))
    tag_new(bm, before, mi)
    return vr


def sweep(bm, path, radius, segs=12, mi=0, front=(0, -1, 0)):
    """Tube along a polyline with parallel-transported frames."""
    m = len(path)
    tans = [(path[min(i + 1, m - 1)] - path[max(i - 1, 0)]).normalized() for i in range(m)]
    ref = Vector(front)
    n = (ref - tans[0] * ref.dot(tans[0])).normalized()
    rings = []
    for i, (p, t) in enumerate(zip(path, tans)):
        if i:
            n = tans[i - 1].rotation_difference(t) @ n
            n = (n - t * n.dot(t)).normalized()
        b = t.cross(n)
        r = radius(i / (m - 1))
        rings.append(
            [p + (n * math.cos(k / segs * math.tau) + b * math.sin(k / segs * math.tau)) * r for k in range(segs)]
        )
    return loft(bm, rings, mi=mi)


def blob(bm, center, radii, fwd=(0, -1, 0), up=(0, 0, 1), segs=14, rings=8, mi=0):
    """Ellipsoid with local y along fwd and z toward up."""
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
    bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segs, radius1=r_base, radius2=max(r_tip, 0.001), depth=axis.length, matrix=m
    )
    tag_new(bm, before, mi)


def lobed_outline(ang0, ang1, lobes, r_tip, r_notch, per=7):
    """Star-shaped outline from the origin: ROUNDED lobes with cusps between them (a membrane scallop)."""
    pts = [(0.0, 0.0)]
    for j in range(lobes):
        for k in range(0 if j == 0 else 1, per + 1):
            t = k / per
            a = math.radians(ang0 + (ang1 - ang0) * (j + t) / lobes)
            r = r_notch + (r_tip - r_notch) * math.sin(math.pi * t) ** 0.55
            pts.append((math.cos(a) * r, math.sin(a) * r))
    return pts


def panel(bm, xf, outline, thick=0.18, bend=0.0, rings=3, mi_front=0, mi_back=0, mi_wall=0):
    """Thin membrane panel from a star-shaped outline in the local XZ plane, transformed by xf. A quadratic
    bend (in local Y) cups it. The grid keeps it smooth. Returns the world positions of nothing; use xf."""
    rim = outline[1:]
    n = len(rim)

    def vert(u, v, side):
        return bm.verts.new(xf @ Vector((u, bend * u * u + side * thick * (1 - 0.0), v)))

    grid = []
    for side in (0, 1):
        grid.append([[vert(p[0] * (r / rings), p[1] * (r / rings), side) for p in rim] for r in range(1, rings + 1)])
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


def xf_of(anchor, euler_deg, base=None):
    m = Matrix.Translation(Vector(anchor)) @ (base if base is not None else Matrix.Identity(4))
    return m @ Euler([math.radians(a) for a in euler_deg], "XYZ").to_matrix().to_4x4()


class Parts:
    def __init__(self):
        self.bms = {p: bmesh.new() for p in PART_MATS}

    def __getitem__(self, k):
        return self.bms[k]


# ---- the design ---------------------------------------------------------------------------------

# Line of action: hips back, chest forward, head forward and cocked.
COAT_CTRL = [  # (half-width rx, centre y, z) from hem to the top under the head
    (1.34, 0.95, 1.42),
    (1.1, 0.9, 1.95),
    (0.88, 0.66, 2.75),
    (0.84, 0.28, 3.55),
    (0.72, -0.15, 4.2),
    (0.56, -0.48, 4.7),
    (0.36, -0.58, 4.95),
]


def coat_at(z):
    """Coat centre y and half-width at height z (interpolated from the control points)."""
    pts = COAT_CTRL
    if z <= pts[0][2]:
        return pts[0][1], pts[0][0]
    for a, b in zip(pts, pts[1:]):
        if z <= b[2]:
            t = (z - a[2]) / (b[2] - a[2])
            return a[1] + (b[1] - a[1]) * t, a[0] + (b[0] - a[0]) * t
    return pts[-1][1], pts[-1][0]


def build_coat(P):
    bm = P["coat"]
    segs = 22
    ctrl = spline([Vector(c) for c in COAT_CTRL], 2)
    rings = []
    for c in ctrl:
        rx, cy, z = c.x, c.y, c.z
        ring = []
        wt = 1 - smoothstep(1.4, 2.5, z)
        for k in range(segs):
            th = k / segs * math.tau
            drop = 0.42 * abs(math.sin(3 * th)) ** 0.6  # 6 rounded scallops
            zz = z + (drop - 0.42) * wt
            fold = 1 + 0.045 * math.cos(5 * th + 0.8) * (0.35 + wt)
            r = rx * fold
            cx = 0.3 * smoothstep(2.0, 4.9, z)  # a slight crooked lean to one side
            ring.append(Vector((cx + math.sin(th) * r, cy - math.cos(th) * r * 0.82, zz)))
        rings.append(ring)
    vr = loft(bm, rings, caps=False)
    bm.faces.new(vr[-1])  # the hem stays open
    # buttons and a clasp in candle amber (small blobs sitting on the coat front)
    A = P["accent"]
    for z, rr in ((3.9, 0.105), (3.25, 0.1), (2.6, 0.095)):
        cy, rx = coat_at(z)
        blob(A, (0.3 * smoothstep(2.0, 4.9, z), cy - rx * 0.82 + 0.015, z), (rr, 0.07, rr), segs=8, rings=5)


def lobe_fn(th, k=3):
    return max(0.0, math.cos(k * (th - math.pi))) ** 0.8


def build_capelet(P):
    """Short shoulder capelet: three rounded bat-wing lobes (60, 180, 300 degrees), teal lining inside."""
    bm = P["cape"]
    segs, R = 28, 5
    z_top, z_cusp, drop = 4.95, 4.15, 0.85

    def ring_pts(inset):
        out = []
        for i in range(R + 1):
            u = i / R
            ring = []
            for k in range(segs):
                th = k / segs * math.tau
                lb = lobe_fn(th)
                z = z_top - (z_top - z_cusp) * u**1.1 - drop * lb * u**2
                r = 0.6 + 0.6 * u**0.8 + 0.3 * lb * u**2 - inset
                cy, _ = coat_at(z)
                cx = 0.3 * smoothstep(2.0, 4.9, z)
                ring.append(Vector((cx + math.sin(th) * r, cy - math.cos(th) * r * 0.86, z)))
            out.append(ring)
        return out

    outer, inner = ring_pts(0.0), ring_pts(0.1)
    loft(bm, outer, caps=False, mi=0)
    loft(bm, inner, caps=False, mi=1, flip=True)
    # hem rim and neck rim join the two skins
    before = set(bm.faces)
    for ring_a, ring_b in ((outer[-1], inner[-1]), (outer[0], inner[0])):
        va = [bm.verts.new(p) for p in ring_a]
        vb = [bm.verts.new(p) for p in ring_b]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((va[i], va[j], vb[j], vb[i]))
    tag_new(bm, before, 1)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


# head frame
HC = Vector((0.05, -0.8, 5.5))
HR = Euler((math.radians(14), math.radians(17), 0), "XYZ").to_matrix()
RX, RY, RZ = 0.84, 0.74, 0.96


def hs(x, z):
    """Surface point and outward normal on the head egg, in head-local coordinates."""
    y = -RY * math.sqrt(max(1e-6, 1 - (x / RX) ** 2 - (z / RZ) ** 2))
    n = Vector((x / RX**2, y / RY**2, z / RZ**2)).normalized()
    return Vector((x, y, z)), n


def hw(p):
    return HC + HR @ Vector(p)


def hn(n):
    return HR @ Vector(n)


def on_head(bm, x, z, radii, off=0.0, mi=0, segs=12, rings=7, roll=0.0):
    p, n = hs(x, z)
    up = hn(Vector((math.sin(math.radians(roll)), 0, math.cos(math.radians(roll)))))
    blob(bm, hw(p + n * off), radii, fwd=hn(n), up=up, segs=segs, rings=rings, mi=mi)


def build_head(P):
    H, E, D, C, I = P["head"], P["eyes"], P["dark"], P["cream"], P["ink"]
    blob(H, hw((0, 0, 0)), (RX, RY, RZ), fwd=hn((0, -1, 0)), up=hn((0, 0, 1)), segs=24, rings=14)
    blob(H, hw((0, -0.1, -0.62)), (0.66, 0.62, 0.52), fwd=hn((0, -1, 0)), up=hn((0, 0, 1)), segs=18, rings=10)  # chin
    for s in (1, -1):  # real cheeks
        blob(H, hw((0.52 * s, -0.52, -0.3)), (0.34, 0.3, 0.3), fwd=hn((0, -1, 0)), up=hn((0, 0, 1)), segs=14, rings=8)
    on_head(H, 0, -0.1, (0.12, 0.1, 0.1), off=0.02)  # little button nose
    # heavy brows: the (screen) right one lower, a squint; the left one lifted
    on_head(H, 0.36, 0.36, (0.4, 0.16, 0.12), off=-0.01, roll=-14)
    on_head(H, -0.36, 0.42, (0.36, 0.15, 0.11), off=-0.01, roll=10)
    # overbite: an upper lip pad over the small mouth
    on_head(H, 0.02, -0.34, (0.3, 0.1, 0.1), off=0.0, roll=6)
    # carved sockets (dark) and luminous eye plates (amber), asymmetric
    for s, big, lid in ((1, 0.88, True), (-1, 1.08, False)):
        x, z = 0.36 * s, 0.1
        on_head(D, x, z, (0.31 * big, 0.08, 0.36 * big), off=-0.02, roll=-8 * s, segs=10, rings=6)
        on_head(E, x, z - 0.015, (0.21 * big, 0.05, 0.27 * big), off=0.045, roll=-8 * s, segs=10, rings=6)
        on_head(I, x + 0.02 * s, z - 0.02, (0.075, 0.03, 0.14 * big), off=0.085, roll=-8 * s, segs=8, rings=6)
        if lid:  # the heavy lid: a skin-coloured pad that covers the top of the eye
            on_head(H, x, z + 0.2, (0.33, 0.12, 0.17), off=0.075, roll=-16 * s, segs=14, rings=8)
    # small crooked mouth and two tiny rounded fang nubs
    on_head(D, 0.03, -0.43, (0.22, 0.05, 0.07), off=0.0, roll=8, segs=12, rings=6)
    for fx in (-0.1, 0.12):
        p, n = hs(fx, -0.44)
        base = hw(p + n * 0.02 + Vector((0, 0, 0)))
        tip = base + HR @ Vector((0, -0.01, -0.15))
        cone(C, base, tip, 0.065, 0.02, segs=8)
    # hair: a slicked cap, and ONE curl on top
    blob(I, hw((0, 0.14, 0.44)), (0.88, 0.86, 0.62), fwd=hn((0, -0.2, -1)), up=hn((0, 0, 1)), segs=14, rings=8)
    path = [
        hw(p)
        for p in spline(
            [(0.0, -0.1, 1.0), (0.0, -0.28, 1.2), (0.1, -0.42, 1.22), (0.3, -0.46, 1.1), (0.38, -0.36, 0.98), (0.28, -0.28, 0.98)],
            4,
        )
    ]
    sweep(I, path, lambda t: 0.19 * (1 - t) + 0.06, segs=8)


def build_ears(P):
    """Droopy notched bat ears (never upright): the screen-left one long and falling, the other short and
    folded down under the collar."""
    bm = P["ears"]
    # screen-left (-X): long, droops outward and down
    out_l = lobed_outline(-138, -72, 3, 1.6, 0.9)
    xf = Matrix.Translation(hw((-0.7, 0.1, 0.5))) @ HR.to_4x4() @ Euler((0, math.radians(0), math.radians(20)), "XYZ").to_matrix().to_4x4()
    panel(bm, xf, out_l, thick=0.2, bend=0.1, mi_front=0, mi_back=1)
    # screen-right (+X): shorter, folded sideways and down
    out_r = lobed_outline(-110, -55, 2, 1.15, 0.7)
    xf = Matrix.Translation(hw((0.72, 0.1, 0.5))) @ HR.to_4x4() @ Euler((0, math.radians(0), math.radians(-20)), "XYZ").to_matrix().to_4x4()
    panel(bm, xf, out_r, thick=0.2, bend=-0.1, mi_front=0, mi_back=1)


def build_collar(P):
    """One tall crooked collar on one side only, curling outward at the tip (the Curl motif)."""
    bm = P["cape"]
    outline = lobed_outline(25, 115, 2, 2.1, 1.25)
    xf = Matrix.Translation(Vector((0.5, -0.3, 4.7))) @ Euler((math.radians(-4), math.radians(24), math.radians(-8)), "XYZ").to_matrix().to_4x4()
    panel(bm, xf, outline, thick=0.2, bend=-0.07, mi_front=1, mi_back=0, mi_wall=0)
    # outward curl on the tip of the outer lobe (a rolled edge)
    tip = xf @ Vector((math.cos(math.radians(48)) * 2.1, 0, math.sin(math.radians(48)) * 2.1))
    path = spline(
        [tip + Vector(d) for d in ((-0.05, 0.0, -0.1), (0.1, -0.02, 0.05), (0.32, -0.04, 0.12), (0.52, -0.04, 0.0), (0.54, -0.04, -0.22), (0.38, -0.03, -0.32))],
        4,
    )
    sweep(bm, path, lambda t: 0.17 * (1 - t) + 0.07, segs=10, mi=0)


def build_limbs(P):
    I, Hn, Cc = P["ink"], P["hands"], P["coat"]
    A = P["accent"]
    for s in (1, -1):
        # short soft arm: sleeve in the coat colour, rolled shoulder, mitten hand with three finger nubs
        sh, el, wr = Vector((0.72 * s, -0.38, 4.05)), Vector((0.98 * s, -0.68, 3.35)), Vector((1.05 * s, -0.95, 2.75))
        sweep(Cc, spline([sh, el, wr], 3), lambda t: 0.36 - 0.07 * t, segs=10)
        blob(Cc, sh, (0.45, 0.42, 0.42), segs=14, rings=8)
        c = wr + Vector((0.0, -0.1, -0.32))
        blob(Hn, c, (0.34, 0.3, 0.38), up=(0, 0, 1), segs=14, rings=8)
        blob(Hn, c + Vector((0.3 * s * -1, -0.05, 0.06)), (0.15, 0.16, 0.22), segs=10, rings=6)  # thumb nub
        for k in (-1, 0, 1):
            blob(Hn, c + Vector((0.19 * k, -0.07, -0.33)), (0.13, 0.14, 0.24), segs=10, rings=6)
        # cuff
        sweep(P["cape"], [wr + Vector((0, 0.03, 0.12)), wr + Vector((0, -0.03, -0.1))], lambda t: 0.4, segs=12, mi=1)
        # trousers, chunky and slightly knock-kneed, and a rounded shoe with an upturned toe
        leg = spline([Vector((0.42 * s, 0.85, 1.9)), Vector((0.42 * s, 0.62, 1.25)), Vector((0.44 * s, 0.4, 0.65)), Vector((0.45 * s, 0.28, 0.34))], 2)
        sweep(I, leg, lambda t: 0.32 - 0.07 * t, segs=10)
        blob(I, (0.46 * s, -0.2, 0.3), (0.4, 0.9, 0.3), segs=12, rings=8)
        toe = spline([Vector((0.46 * s, -0.75, 0.32)), Vector((0.46 * s, -1.08, 0.42)), Vector((0.46 * s, -1.25, 0.64))], 3)
        sweep(I, toe, lambda t: 0.26 - 0.1 * t, segs=10)
        blob(A, (0.46 * s, -0.3, 0.6), (0.14, 0.07, 0.09), segs=8, rings=5)  # buckle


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
    build_head(P)
    build_ears(P)
    build_collar(P)
    build_limbs(P)
    mats = {}
    for k, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Vampire_R2_" + k)
        m.diffuse_color = hex_to_linear(hx)
        mats[k] = m
    root = bpy.data.objects.new("SS_Vampire_R2", None)
    bpy.context.scene.collection.objects.link(root)
    for part, mat_names in PART_MATS.items():
        bm = P.bms[part]
        if not bm.verts:
            bm.free()
            continue
        mesh = bpy.data.meshes.new("SS_Vampire_R2_" + part)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new("SS_Vampire_R2_" + part, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = root
        if part in REMESH:
            remesh_part(obj, *REMESH[part])
        for mn in mat_names:
            obj.data.materials.append(mats[mn])
        for poly in obj.data.polygons:
            poly.use_smooth = True
            if poly.material_index >= len(mat_names):
                poly.material_index = 0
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
    width = hi.x - lo.x
    ok = lo.y >= -1.76 and 1.79 <= width <= 6.31 and hi.z <= 8.19 and near >= CLEAR_R and lo.z <= 1.0
    print(
        f"CONTRACT R2: front {lo.y:.2f} width {width:.2f} (x {lo.x:.2f}..{hi.x:.2f}) top {hi.z:.2f} "
        f"bottom {lo.z:.2f} carryDist {near:.2f} (min {CLEAR_R}) tris {tris} -> {'OK' if ok else 'VIOLATION'}"
    )
    for o in root.children:
        print("  part", o.name, len(o.data.loop_triangles), "tris", "ymin %.2f" % min((o.matrix_world @ v.co).y for v in o.data.vertices), "xrange %.2f..%.2f" % (min(v.co.x for v in o.data.vertices), max(v.co.x for v in o.data.vertices)))


def main():
    require_background()
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    root = build()
    contract_report(root)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
