"""Slime D "MeltLean" shared shape, face placement and painted-feature masks (background Blender only).

Imported by blockout_slime_d.py (flat-colour blockout) and bake_slime.py (final mesh + painted bake).

One continuous leaning teardrop of goo, tallest on the viewer's LEFT (-X), the right shoulder sagging and melting
into a wide puddle skirt, an open soft-serve Curl on the crest, two thick nub arms (right raised with a drip,
left low and melting), four big drips and two puddle lobes. Everything is unioned by a voxel remesh.
Units: 1 BU = 1 stud, Z up, the monster faces -Y.
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
import blockout_slime as bo  # noqa: E402

ellipsoid, chain, drip, arm, puddle = bo.ellipsoid, bo.chain, bo.drip, bo.arm, bo.puddle

NAME = "D_MeltLean"
MASSES = {
    "puddle": ((0.2, 0.15, 0.4), (2.8, 2.0, 0.45)),
    "torso": ((0.1, 0.0, 2.1), (2.2, 1.7, 1.4)),
    "head": ((-0.9, 0.0, 4.3), (2.0, 1.5, 1.4)),
}
# (z, cx, cy, rx, ry, rz): the spine of the single leaning teardrop, widest at the belly / lower head
SPINE = [
    (0.45, 0.2, 0.1, 2.75, 1.9, 0.6),
    (1.1, 0.25, 0.1, 2.55, 1.85, 0.9),
    (1.9, 0.1, 0.05, 2.5, 1.75, 1.0),
    (2.8, -0.25, 0.0, 2.2, 1.6, 1.05),
    (3.8, -0.6, 0.0, 2.05, 1.55, 1.15),
    (4.6, -0.95, 0.05, 1.8, 1.4, 0.95),
    (5.25, -1.35, 0.1, 1.2, 1.0, 0.7),
]
# the face (x, z centres projected onto the front surface) and the painted features
EYE_BIG = (-0.15, 4.4, 0.55, 0.5)  # x, z, rx, rz
EYE_SMALL = (-1.55, 4.85, 0.38, 0.34)
MOUTH = {"x": -0.45, "top": 3.4, "hw": 1.05, "tilt": 0.28, "h": 0.55}
BUTTON = (1.05, 1.9, 0.32)  # x, z, radius


def spine_beads(g):
    for (za, *ka), (zb, *kb) in zip(SPINE, SPINE[1:]):
        n = max(2, int((zb - za) / 0.22))
        for i in range(n):
            t = i / n
            c = [ka[j] + (kb[j] - ka[j]) * t for j in range(5)]
            ellipsoid(g, (c[0], c[1], za + (zb - za) * t), (c[2], c[3], c[4]), segs=20, rings=12)
    c = SPINE[-1]
    ellipsoid(g, (c[1], c[2], c[0]), (c[3], c[4], c[5]), segs=20, rings=12)


def curl_open(g):
    """An OPEN soft-serve flick: thick at the root, leaning back (+Y) and left, hooking over; the tip stops short."""
    pts = [
        (-1.4, 0.15, 5.1),
        (-1.45, 0.35, 5.6),
        (-1.7, 0.55, 6.1),
        (-2.2, 0.7, 6.4),
        (-2.75, 0.7, 6.2),
        (-2.95, 0.65, 5.75),
        (-2.85, 0.6, 5.4),
    ]
    chain(g, pts, 0.62, 0.2, step=0.1)


def teardrop(g, top, bottom, r_top, r_neck, r_bulb):
    """A drip pulled out of the surface: starts fat inside the mass and tapers (cubic) to a thin neck, ending in a
    teardrop bulb, so the neck merges smoothly into the surface (no bead stuck on a wall)."""
    top, bottom = Vector(top), Vector(bottom)
    n = max(4, int((bottom - top).length / 0.07))
    for i in range(n + 1):
        t = i / n
        r = r_neck + (r_top - r_neck) * (1.0 - t) ** 3
        ellipsoid(g, top + (bottom - top) * t, (r, r, r), segs=10, rings=6)
    ellipsoid(g, bottom - Vector((0, 0, r_bulb * 0.15)), (r_bulb, r_bulb, r_bulb * 1.3), segs=16, rings=10)


def build_goo_bm():
    g = bmesh.new()
    puddle(
        g,
        *MASSES["puddle"],
        lobes=[  # four rounded, uneven lobes reaching out of the skirt
            ((-2.95, -0.7, 0.42), (0.95, 0.8, 0.38)),
            ((2.95, 0.25, 0.4), (1.0, 0.75, 0.36)),
            ((-1.3, 2.0, 0.38), (1.0, 0.7, 0.34)),
            ((1.3, -1.3, 0.36), (0.85, 0.45, 0.32)),
            ((0.6, 2.2, 0.34), (0.8, 0.5, 0.3)),
        ],
    )
    spine_beads(g)
    # the right shoulder slumps further, melting down into the puddle skirt
    ellipsoid(g, (1.7, -0.05, 2.45), (1.1, 1.2, 1.0), segs=20, rings=12)
    ellipsoid(g, (2.15, 0.0, 1.4), (1.05, 1.2, 1.0), segs=20, rings=12)
    # the sagging brow/lip overhang on the tall left side
    ellipsoid(g, (-1.9, -0.3, 3.3), (0.8, 0.9, 0.45), segs=20, rings=12)
    # arms: thick stubby nubs pulled out of the body (right raised + drip, left low and melting)
    arm(g, (1.5, -0.7, 3.0), (2.35, -1.0, 4.1), 0.85, 0.5)
    ellipsoid(g, (2.4, -1.0, 4.15), (0.62, 0.55, 0.55), segs=16, rings=10)
    arm(g, (-1.7, -0.8, 2.3), (-2.1, -1.0, 1.35), 0.85, 0.52)
    # teardrop drips: lip, cheek, hand, sagging right shoulder
    teardrop(g, (-2.2, -0.1, 3.6), (-2.6, -0.1, 1.9), 0.85, 0.22, 0.5)
    teardrop(g, (-1.7, -1.0, 3.5), (-1.95, -1.1, 2.6), 0.7, 0.2, 0.36)
    teardrop(g, (2.4, -1.0, 3.9), (2.55, -1.0, 2.8), 0.6, 0.2, 0.4)
    teardrop(g, (2.5, 0.3, 2.7), (2.9, 0.3, 1.2), 0.9, 0.24, 0.5)
    curl_open(g)
    return g


def make_goo(voxel=0.07, smooth_iters=6, name="SS_Slime_D_goo_hi"):
    g = build_goo_bm()
    bmesh.ops.recalc_face_normals(g, faces=g.faces)
    me = bpy.data.meshes.new(name)
    g.to_mesh(me)
    g.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    bo.remesh_goo(obj, voxel, smooth_iters, 10**9)
    return obj


def surface_point(obj, x, z):
    hit, loc, n, _ = obj.ray_cast(Vector((x, -10.0, z)), Vector((0, 1, 0)))
    if not hit:
        raise RuntimeError(f"no surface at x={x} z={z}")
    return loc, n


def eye_object(goo, name="SS_Slime_Eyes"):
    """Two embedded amber eyes: ellipsoids half sunk into the goo, tilted to the surface normal."""
    bm = bmesh.new()
    for (x, z, rx, rz), tilt in ((EYE_BIG, -6), (EYE_SMALL, 16)):
        loc, n = surface_point(goo, x, z)
        rot = Vector((0, -1, 0)).rotation_difference(n).to_matrix().to_4x4()
        spin = Matrix.Rotation(math.radians(tilt), 4, "Y")
        m = Matrix.Translation(loc - n * 0.04) @ rot @ spin @ Matrix.Diagonal((rx, 0.22, rz, 1.0))
        geom = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
        for v in geom["verts"]:
            v.co = m @ v.co
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


# ---- painted features as numpy masks over points (vertices or face centres) -------------------------


def _soft(d, w=0.045):
    return np.clip(d / w + 0.5, 0.0, 1.0)


def _ellipse_in(x, z, cx, cz, rx, rz):
    return 1.0 - np.sqrt(((x - cx) / rx) ** 2 + ((z - cz) / rz) ** 2)  # > 0 inside


def feature_masks(co, nrm):
    """co, nrm: (N,3). Returns dict of (N,) arrays: mouth, socket, glint, button, holes, rim."""
    x, z = co[:, 0], co[:, 2]
    front = np.clip((-nrm[:, 1] - 0.2) / 0.3, 0.0, 1.0) * (co[:, 1] < 0.2)
    sock = np.zeros_like(x)
    for ex, ez, rx, rz in (EYE_BIG, EYE_SMALL):
        d = _ellipse_in(x, z, ex, ez, rx * 1.38, rz * 1.38) * min(rx, rz) * 1.38
        sock = np.maximum(sock, _soft(d, 0.06))
    mu = (x - MOUTH["x"]) / MOUTH["hw"]
    top = MOUTH["top"] + MOUTH["tilt"] * mu + 0.14 * mu * mu
    bot = top - MOUTH["h"] * np.clip(1.0 - mu * mu, 0.0, 1.0) ** 0.7
    d_in = np.minimum(np.minimum(top - z, z - bot), (1.0 - np.abs(mu)) * MOUTH["hw"] * 0.5)
    mouth = _soft(d_in, 0.05)
    gx = MOUTH["x"] + 0.35 * MOUTH["hw"]
    gz = MOUTH["top"] + MOUTH["tilt"] * 0.35 + 0.14 * 0.1225 - 0.3
    glint = _soft(_ellipse_in(x, z, gx, gz, 0.1, 0.07) * 0.07, 0.015)
    bx, bz, br = BUTTON
    r = np.sqrt((x - bx) ** 2 + (z - bz) ** 2)
    button = _soft(br - r, 0.03)
    rim = _soft(0.05 - np.abs(r - br * 0.82), 0.02) * button
    holes = np.zeros_like(x)
    for hx in (-0.1, 0.1):
        holes = np.maximum(holes, _soft(0.055 - np.sqrt((x - bx - hx) ** 2 + (z - bz - 0.07) ** 2), 0.015))
        holes = np.maximum(holes, _soft(0.055 - np.sqrt((x - bx - hx) ** 2 + (z - bz + 0.07) ** 2), 0.015))
    out = {
        "mouth": mouth * front,
        "socket": sock * front * (1.0 - mouth),
        "glint": glint * front * mouth,
        "button": button * front,
        "holes": holes * front * button,
        "rim": rim * front,
    }
    # crisp curved specular streaks on the upper mass (vinyl-toy highlights) as arcs of circles in the front plane
    def arc(cx, cz, rad, a0, a1, w0, w1):
        dx, dz = x - cx, z - cz
        ang = np.degrees(np.arctan2(dz, dx))
        t = np.clip((ang - a0) / (a1 - a0), 0.0, 1.0)
        width = w0 + (w1 - w0) * np.sin(t * math.pi)
        inside = (ang >= a0) & (ang <= a1)
        d = width * 0.5 - np.abs(np.sqrt(dx * dx + dz * dz) - rad)
        return _soft(d, 0.025) * inside

    streak = np.maximum(arc(-0.55, 3.9, 1.95, 112, 162, 0.04, 0.2), arc(-0.55, 3.9, 1.95, 100, 107, 0.05, 0.1))
    out["streak"] = streak * front
    bx2, bz2, _ = BUTTON
    out["haze"] = _soft(0.55 - np.sqrt((x - bx2) ** 2 + (z - bz2) ** 2), 0.3) * front
    bounce = np.zeros_like(x)
    for ex, ez, rx, rz in (EYE_BIG, EYE_SMALL):
        bounce = np.maximum(bounce, _soft(_ellipse_in(x, z, ex, ez - rz * 1.45, rx * 1.1, rz * 0.5) * rz * 0.5, 0.08))
    out["bounce"] = bounce * front * (1.0 - mouth)
    return out


def thinness(co):
    """0 where the goo is thick (the main mass), toward 1 in thin parts: drips, arms, curl, puddle edge and lobes."""
    d = np.full(len(co), 9.0)
    beads = []
    for (za, *ka), (zb, *kb) in zip(SPINE, SPINE[1:]):
        for t in np.linspace(0, 1, 6, endpoint=False):
            c = [ka[j] + (kb[j] - ka[j]) * t for j in range(5)]
            beads.append(((c[0], c[1], za + (zb - za) * t), (c[2], c[3], c[4])))
    beads += [((1.7, -0.05, 2.45), (1.1, 1.2, 1.0)), ((2.15, 0.0, 1.4), (1.05, 1.2, 1.0)), ((-1.9, -0.3, 3.3), (0.8, 0.9, 0.45))]
    for c, r in beads:
        nd = np.sqrt(((co[:, 0] - c[0]) / r[0]) ** 2 + ((co[:, 1] - c[1]) / r[1]) ** 2 + ((co[:, 2] - c[2]) / r[2]) ** 2)
        d = np.minimum(d, nd)
    thin = np.clip((d - 1.12) / 0.4, 0.0, 1.0)
    pc, pr = MASSES["puddle"]
    rn = np.sqrt(((co[:, 0] - pc[0]) / pr[0]) ** 2 + ((co[:, 1] - pc[1]) / pr[1]) ** 2)
    edge = np.clip((rn - 0.85) / 0.25, 0.0, 1.0) * np.clip((1.0 - co[:, 2]) / 0.4, 0.0, 1.0)
    return np.maximum(thin, edge)


def mesh_arrays(me, faces=False):
    if faces:
        co = np.array([p.center[:] for p in me.polygons], dtype=np.float64)
        nr = np.array([p.normal[:] for p in me.polygons], dtype=np.float64)
    else:
        co = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        nr = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("normal", nr)
        nr = nr.reshape(-1, 3)
    return co, nr


def mass_index(co):
    """Face/vertex region id: 0 puddle, 1 torso, 2 head (smallest normalised ellipsoid distance)."""
    ds = []
    for i, name in enumerate(("puddle", "torso", "head")):
        c, r = MASSES[name]
        d = np.sqrt(((co[:, 0] - c[0]) / r[0]) ** 2 + ((co[:, 1] - c[1]) / r[1]) ** 2 + ((co[:, 2] - c[2]) / r[2]) ** 2)
        ds.append(d * (1.15 if name == "puddle" else 1.0))
    return np.argmin(np.stack(ds), axis=0)


def solve_carry(verts, gap=0.65, radius=1.25, x=0.0, y=-1.5):
    """Lowest pumpkin centre z (at x, y) whose nearest monster vertex stays >= radius + gap away."""
    arr = np.array([v[:] for v in verts])
    lo, hi = 3.0, 14.0
    for _ in range(40):
        mid = (lo + hi) / 2
        d = np.sqrt((arr[:, 0] - x) ** 2 + (arr[:, 1] - y) ** 2 + (arr[:, 2] - mid) ** 2).min()
        if d >= radius + gap:
            hi = mid
        else:
            lo = mid
    return Vector((x, y, hi))
