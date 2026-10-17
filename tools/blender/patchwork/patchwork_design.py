"""Patchwork "Old Stitch" design v2 (Checkpoint A correction): a pillowy stuffed rag-quilt heavy.

Shared by blockout_patchwork.py (flat palette parts) and build_patchwork.py (final mesh). Pure geometry, no scene
side effects. 1 BU = 1 stud, Z up, faces -Y, origin on the ground. Every form is a stuffed fabric pillow
(superellipsoid with sag); the heavy arm is painted wood barrels with metal bands and a big mitten fist.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
import blockout_vampire as bv  # noqa: E402

PALETTE = {
    "cloth_a": "#5C3846",  # faded raisin quilt
    "cloth_b": "#B58A3C",  # muted ochre patches
    "cloth_c": "#3B6766",  # dusty teal
    "head": "#D8C7A4",  # warm linen cream (head sack)
    "cream": "#D8C7A4",  # cream (soft mitten)
    "wood": "#7B4B32",  # painted wood
    "metal": "#8A8782",  # pewter fasteners
    "thread": "#241A28",  # ink thread
    "seam": "#D98A32",  # glowing amber seam thread
    "mouth": "#3B1F3D",  # dark plum mouth
    "eyes": "#FFB347",  # carved-light amber
}
PARTS = list(PALETTE)
CARRY = Vector((0, -1.5, 8.69))
PUMPKIN_R = 1.25
BIG = float(os.environ.get("PW_BIG", "1.35"))  # extra segments on the big silhouette forms (head, torso)


def rotm(rot):
    return Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()


def xform(center, rot):
    return Matrix.Translation(Vector(center)) @ rotm(rot)


def merge(bm, tmp):
    me = bpy.data.meshes.new("_tmp_merge")
    tmp.to_mesh(me)
    tmp.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def _pw(w, fn, p):
    c = fn(w)
    return math.copysign(abs(c) ** p, c)


def pillow(bm, center, radii, rot=(0, 0, 0), E=2.5, sag=0.0, segs=16, rings=10, belly=0.0):
    """Superellipsoid (E=2 ellipsoid, 2.5-3 plump cushion). sag > 0 widens the bottom and narrows the top;
    belly pushes the -Y face out."""
    p = 2.0 / E
    tmp = bmesh.new()
    top = tmp.verts.new((0, 0, radii[2]))
    bot = tmp.verts.new((0, 0, -radii[2]))
    grid = []
    for j in range(1, rings):
        v = -math.pi / 2 + math.pi * j / rings
        row = []
        for i in range(segs):
            u = 2 * math.pi * i / segs
            cv = _pw(v, math.cos, p)
            x = cv * _pw(u, math.cos, p)
            y = cv * _pw(u, math.sin, p)
            z = _pw(v, math.sin, p)
            k = 1.0 - sag * z
            x, y = x * k, y * k
            if belly:
                y -= belly * max(0.0, -y) * (1 - abs(z))
            row.append(tmp.verts.new((x * radii[0], y * radii[1], z * radii[2])))
        grid.append(row)
    for i in range(segs):
        j = (i + 1) % segs
        tmp.faces.new((bot, grid[0][j], grid[0][i]))
        tmp.faces.new((top, grid[-1][i], grid[-1][j]))
        for r in range(len(grid) - 1):
            tmp.faces.new((grid[r][i], grid[r][j], grid[r + 1][j], grid[r + 1][i]))
    m = xform(center, rot)
    for v in tmp.verts:
        v.co = m @ v.co
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    merge(bm, tmp)


def front_y(c, r, x, z, E=2.5):
    """-Y surface of an unrotated pillow at world (x, z) (centre c, radii r)."""
    a = abs((x - c[0]) / r[0]) ** E + abs((z - c[2]) / r[2]) ** E
    a = min(a, 0.999)
    return c[1] - r[1] * (1 - a) ** (1 / E)


def tube(bm, pts, r, segs=6):
    pts = [Vector(p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        bv.cone(bm, a, b, r, r, segs=segs)
    for p in pts:
        bv.ellipsoid(bm, p, (r,) * 3, segs=6, rings=4)


def torus(bm, center, big_r, small_r, rot=(0, 0, 0), segs=18, rings=6):
    tmp = bmesh.new()
    grid = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        ring = []
        for j in range(rings):
            b = 2 * math.pi * j / rings
            rr = big_r + small_r * math.cos(b)
            ring.append(tmp.verts.new((rr * math.cos(a), rr * math.sin(a), small_r * math.sin(b))))
        grid.append(ring)
    for i in range(segs):
        for j in range(rings):
            tmp.faces.new((grid[i][j], grid[(i + 1) % segs][j], grid[(i + 1) % segs][(j + 1) % rings], grid[i][(j + 1) % rings]))
    m = xform(center, rot)
    for v in tmp.verts:
        v.co = m @ v.co
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    merge(bm, tmp)


def stitches(bm, pts, count, length=0.3, r=0.045, normal=(0, -1, 0)):
    pts = [Vector(p) for p in pts]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    marks = [total * (i + 0.5) / count for i in range(count)]
    walked = 0.0
    n = Vector(normal).normalized()
    for a, b in zip(pts, pts[1:]):
        seg = (b - a).length
        for m in marks:
            if walked <= m < walked + seg:
                p = a + (b - a) * ((m - walked) / seg)
                across = (b - a).normalized().cross(n).normalized()
                bv.cone(bm, p - across * length / 2, p + across * length / 2, r, r, segs=5)
        walked += seg


def sweep(bm, pts, radii, segs=8):
    """Tapered tube swept along a polyline (parallel-transport frame), capped at both ends."""
    pts = [Vector(p) for p in pts]
    tmp = bmesh.new()
    rings = []
    n0 = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if n0 is None:
            n0 = t.cross(Vector((0, 1, 0)))
            if n0.length < 0.1:
                n0 = t.cross(Vector((1, 0, 0)))
        n0 = (n0 - t * n0.dot(t)).normalized()
        b0 = t.cross(n0)
        rings.append([tmp.verts.new(p + (n0 * math.cos(2 * math.pi * j / segs) + b0 * math.sin(2 * math.pi * j / segs)) * radii[i]) for j in range(segs)])
    for a, b in zip(rings, rings[1:]):
        for j in range(segs):
            tmp.faces.new((a[j], a[(j + 1) % segs], b[(j + 1) % segs], b[j]))
    tmp.faces.new(rings[0][::-1])
    tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    merge(bm, tmp)


class Parts:
    def __init__(self):
        self.bms = {p: bmesh.new() for p in PARTS}

    def __getattr__(self, name):
        if name == "bms":
            raise AttributeError(name)
        return self.bms[name]

    def apply(self, other, m):
        """Merge another Parts into this one after transforming it by matrix m (a rigid group, e.g. the head)."""
        for k, b in other.bms.items():
            if b.verts:
                for v in b.verts:
                    v.co = m @ v.co
                bmesh.ops.recalc_face_normals(b, faces=b.faces)
                merge(self.bms[k], b)
            else:
                b.free()


# ---- the design ---------------------------------------------------------------------------------------------------
HEAD_C = (0.32, -0.12, 4.72)
HEAD_ROT = (-2, 10, 5)
HEAD_R = (1.72, 1.42, 1.26)
HEAD_E = 2.35

TORSO = {
    "chest": ((-0.05, 0.02, 2.62), (1.78, 1.25, 1.12), (0, -4, 2), 2.7, 0.0),
    "belly": ((0.12, 0.1, 1.68), (1.62, 1.22, 0.9), (0, 3, -3), 2.6, 0.12),
}


def build_head(k):
    """Everything on the head in head-local coords (origin at the head centre, face -Y)."""
    H = Parts()

    def s(n):
        return max(6, int(n * k))

    pillow(H.head, (0, 0, 0), HEAD_R, E=HEAD_E, sag=-0.04, segs=s(26 * BIG), rings=s(16 * BIG))
    # crooked cheeks: the +X cheek fat and high, the -X cheek low and smaller (lopsided sack)
    pillow(H.head, (0.95, -0.35, -0.38), (0.82, 0.78, 0.62), E=2.1, segs=s(14), rings=s(10))
    pillow(H.head, (-0.9, -0.3, -0.5), (0.7, 0.68, 0.55), E=2.1, segs=s(14), rings=s(10))

    def fy(x, z):
        return front_y((0, 0, 0), HEAD_R, x, z, HEAD_E)

    # eyes in carved ink sockets: big amber eye low on +X (sleepy lid), small eye higher on -X; dark pupils look
    # slightly off-centre (toward -X, down)
    big, sm = (0.56, 0.12), (-0.52, 0.55)
    bv.ellipsoid(H.thread, (big[0], fy(*big) + 0.1, big[1]), (0.46, 0.16, 0.5), segs=s(14), rings=s(8))
    bv.ellipsoid(H.eyes, (big[0], fy(*big), big[1]), (0.37, 0.2, 0.41), segs=s(14), rings=s(8))
    bv.ellipsoid(H.thread, (big[0] - 0.07, fy(*big) - 0.13, big[1] - 0.06), (0.15, 0.09, 0.2), segs=s(10), rings=s(6))
    bv.ellipsoid(H.thread, (sm[0], fy(*sm) + 0.1, sm[1]), (0.3, 0.14, 0.32), segs=s(12), rings=s(7))
    bv.ellipsoid(H.eyes, (sm[0], fy(*sm), sm[1]), (0.22, 0.17, 0.24), segs=s(12), rings=s(7))
    bv.ellipsoid(H.thread, (sm[0] - 0.04, fy(*sm) - 0.1, sm[1] - 0.03), (0.09, 0.08, 0.12), segs=s(8), rings=s(5))
    # eyelid over the big eye (sleepy-shy) with a dark lash line under it
    pillow(H.head, (big[0] + 0.02, fy(*big) - 0.01, big[1] + 0.3), (0.5, 0.25, 0.23), rot=(0, -8, 0), E=2.1, segs=s(14), rings=s(8))
    tube(H.thread, [(big[0] - 0.42, fy(*big) - 0.2, big[1] + 0.12), (big[0], fy(*big) - 0.26, big[1] + 0.07), (big[0] + 0.45, fy(*big) - 0.2, big[1] + 0.16)], 0.04)
    # lopsided stitched grin rising to +X, on the cheek pillows' front
    grin = [(-0.85, -0.62), (-0.4, -0.78), (0.1, -0.8), (0.6, -0.7), (1.05, -0.45)]
    gp = []
    for x, z in grin:
        y = min(fy(x, z), front_y((0.95, -0.35, -0.38), (0.82, 0.78, 0.62), x, z, 2.1), front_y((-0.9, -0.3, -0.5), (0.7, 0.68, 0.55), x, z, 2.1))
        gp.append((x, y + 0.01, z))
    tube(H.thread, gp, 0.07)
    stitches(H.seam, gp[3:], 2, length=0.26)
    # dark plum mouth behind the grin, opening a little at the +X corner
    for (x0, z0), (x1, z1), (hh, rh) in zip(grin, grin[1:], ((0.14, 0.0), (0.17, 0.0), (0.17, 0.0), (0.16, 0.0))):
        mx, mz = (x0 + x1) / 2, (z0 + z1) / 2 + 0.02
        ln = math.hypot(x1 - x0, z1 - z0)
        my = min(fy(mx, mz), front_y((0.95, -0.35, -0.38), (0.82, 0.78, 0.62), mx, mz, 2.1), front_y((-0.9, -0.3, -0.5), (0.7, 0.68, 0.55), mx, mz, 2.1))
        pillow(H.mouth, (mx, my + 0.03, mz), (ln / 2 + 0.14, 0.05, hh * 0.8), rot=(0, -math.degrees(math.atan2(z1 - z0, x1 - x0)), 0), E=3.2, segs=s(10), rings=s(6))
    my = min(fy(1.1, -0.38), front_y((0.95, -0.35, -0.38), (0.82, 0.78, 0.62), 1.1, -0.38, 2.1))
    pillow(H.mouth, (1.1, my + 0.03, -0.36), (0.2, 0.06, 0.2), E=2.6, segs=s(10), rings=s(6))
    # teal cheek patch on the -X low cheek with stitches; ochre patch on the forehead
    cx, cz = -1.0, -0.15
    cy = front_y((-0.9, -0.3, -0.5), (0.7, 0.68, 0.55), cx, cz, 2.1)
    pillow(H.cloth_c, (cx, cy + 0.02, cz), (0.36, 0.1, 0.32), E=3.0, segs=s(10), rings=s(6))
    stitches(H.seam, [(cx - 0.4, cy + 0.1, cz + 0.22), (cx + 0.4, cy + 0.1, cz + 0.22)], 3, length=0.18, r=0.035)
    ox, oz = 0.85, 0.85
    pillow(H.cloth_b, (ox, fy(ox, oz) + 0.03, oz), (0.34, 0.1, 0.3), E=3.0, segs=s(10), rings=s(6))
    # top knot: a button and one curling thread (the Curl)
    pillow(H.wood, (-0.15, -0.1, HEAD_R[2] * 0.93), (0.3, 0.3, 0.13), E=2.4, segs=s(12), rings=s(6))
    # one thick tapered yarn curl rising from the button, curling forward over itself
    pts, rad = [], []
    for i in range(4):
        pts.append((-0.15, -0.1, 1.2 + 0.1 * i))
    cx0, cz0 = 0.23, 1.5
    n = 14
    for i in range(1, n + 1):
        a = 1.85 * math.pi * i / n
        R = 0.38 * (1 - 0.6 * i / n)
        pts.append((cx0 - R * math.cos(a), -0.1 - 0.12 * i / n, cz0 + R * math.sin(a)))
    rad = [0.135 - 0.075 * i / (len(pts) - 1) for i in range(len(pts))]
    sweep(H.thread, pts, rad, segs=8)
    return H


def build(P, lod=1.0, detail=True):
    k = lod

    def s(n):
        return max(6, int(n * k))

    # legs: short stubby stuffed sacks (teal) on small wooden clogs; the right (-X) one turned out more
    for sx, yaw in ((-1, -16), (1, 6)):
        pillow(P.wood, (sx * 0.78, -0.18, 0.28), (0.62, 0.86, 0.3), rot=(0, 0, yaw), E=2.6, segs=s(14), rings=s(8))
        pillow(P.cloth_c, (sx * 0.78, 0.02, 0.88), (0.64, 0.62, 0.62), rot=(0, 0, yaw * 0.5), E=2.3, sag=0.1, segs=s(14), rings=s(9))
    # torso: belly and chest cushions, offset and tilted, the join pinched into the crooked seam
    for name, (c, r, rot, E, belly) in TORSO.items():
        pillow(P.cloth_a, c, r, rot=rot, E=E, sag=0.1 if name == "belly" else -0.08, segs=s(20 * BIG), rings=s(12 * BIG), belly=belly)
    # shoulders: +X soft round and high, -X lower and squarer
    pillow(P.cloth_a, (1.72, 0.0, 3.5), (0.9, 0.85, 0.78), E=2.2, segs=s(14), rings=s(9))
    pillow(P.cloth_a, (-1.55, 0.0, 3.1), (0.9, 0.85, 0.72), E=2.6, segs=s(14), rings=s(9))
    # scarf band under the head (teal)
    pillow(P.cloth_c, (0.15, -0.12, 3.62), (1.3, 1.0, 0.34), rot=(0, 6, 3), E=2.4, segs=s(16), rings=s(7))
    # soft stuffed arm (+X): droopy plump sacks ending in a stuffed cream mitten
    pillow(P.cloth_a, (2.25, -0.02, 2.75), (0.66, 0.62, 0.95), rot=(0, -4, 0), E=2.2, sag=0.12, segs=s(14), rings=s(10))
    pillow(P.cloth_a, (2.42, -0.28, 1.65), (0.62, 0.58, 0.82), rot=(0, -6, 0), E=2.2, sag=0.18, segs=s(14), rings=s(9))
    pillow(P.cream, (2.5, -0.42, 0.78), (0.56, 0.5, 0.62), E=2.1, sag=0.1, segs=s(12), rings=s(8))
    pillow(P.cream, (2.0, -0.62, 1.0), (0.24, 0.24, 0.34), rot=(0, 25, 0), E=2.1, segs=s(8), rings=s(6))
    # heavy constructed arm (-X): painted wood barrels, metal bands, a big mitten fist
    pillow(P.wood, (-2.05, -0.02, 2.55), (0.74, 0.74, 0.62), E=3.2, segs=s(16), rings=s(8))
    torus(P.metal, (-2.07, -0.02, 2.0), 0.76, 0.1, segs=s(18), rings=6)
    pillow(P.wood, (-2.24, -0.12, 1.45), (0.8, 0.82, 0.7), E=3.2, segs=s(16), rings=s(8))
    torus(P.metal, (-2.28, -0.12, 0.92), 0.82, 0.1, segs=s(18), rings=6)
    pillow(P.wood, (-2.4, -0.3, 0.52), (0.76, 0.74, 0.45), E=2.4, segs=s(16), rings=s(9))  # fist mitten
    pillow(P.wood, (-1.82, -0.55, 0.58), (0.3, 0.28, 0.32), rot=(0, 0, 20), E=2.2, segs=s(10), rings=s(6))  # thumb
    # the head, forward and off-centre
    P.apply(build_head(k), xform(HEAD_C, HEAD_ROT))
    if not detail:
        return
    # the crooked torso seam between chest and belly with crossbar stitches
    seam = []
    for x, z in ((-1.55, 2.12), (-0.8, 2.02), (0.0, 2.2), (0.8, 2.08), (1.5, 2.28)):
        y = min(front_y(c, r, x, z, E) for (c, r, rot, E, b) in TORSO.values())
        seam.append((x, y + 0.02, z))
    tube(P.seam, seam, 0.075)
    stitches(P.seam, seam, 5, length=0.34)
    # two restrained patches, a sewn-on button on the chest, a metal button on the belly
    for x, z, size, part in ((-0.95, 2.95, (0.5, 0.1, 0.42), "cloth_b"), (0.95, 1.4, (0.46, 0.1, 0.38), "cloth_c")):
        tor = TORSO["chest"] if z > 2.2 else TORSO["belly"]
        y = front_y(tor[0], tor[1], x, z, tor[3]) + 0.03
        pillow(P.bms[part], (x, y, z), size, rot=(0, 0, 6), E=3.0, segs=s(10), rings=s(6))
    cb = TORSO["chest"]
    y = front_y(cb[0], cb[1], 0.75, 3.0, cb[3])
    pillow(P.wood, (0.75, y + 0.02, 3.0), (0.33, 0.12, 0.33), E=2.2, segs=s(12), rings=s(6))
    bv.ellipsoid(P.thread, (0.75, y - 0.08, 3.0), (0.09, 0.05, 0.09), segs=6, rings=4)
    bt = TORSO["belly"]
    y = front_y(bt[0], bt[1], -0.7, 1.55, bt[3])
    pillow(P.metal, (-0.7, y + 0.02, 1.55), (0.24, 0.1, 0.24), E=2.2, segs=s(10), rings=s(6))
    # ochre patch on the soft forearm, strap buckle on the wooden forearm
    pillow(P.cloth_b, (2.62, -0.8, 1.7), (0.3, 0.1, 0.34), E=3.0, segs=s(10), rings=s(6))
    pillow(P.metal, (-2.28, -0.92, 1.25), (0.2, 0.1, 0.24), E=3.0, segs=s(8), rings=s(5))
