"""Patchwork premium: Stormcoat.

Rubberised storm-slate oilcloth (low roughness) against matte stitched tweed-grey patches and cold bone burlap, with pale
zigzag lightning-stitches painted over dark seam lines (chest, spine, arms, legs, belly). The modelled piece is a buckled
storm collar: a thick slate flare round the neck, a leather strap with a muted brass buckle on the front, two strap tails
down the chest with brass rivets. Weighted UpperTorso (+ Head at the collar top); the X_Curl hair bone, the HatAttachment
crown socket and the eyes are untouched.
"""

import math

import numpy as np
from mathutils import Vector

import finish_lib as fl
from finish_details import near
from finish_lib import fbm, mix, smooth

OLD = [
    "#301A25", "#261520", "#3B2029", "#482831", "#552F38", "#190D18",  # plum/wine cloth -> rubber slate
    "#3F2216", "#4D2B1B", "#5D391F", "#351C11", "#2B150C", "#734B25", "#8A5A29", "#A67237",  # browns, ochre patches
    "#404947", "#2F3736", "#16282B",  # teal trousers / collar
    "#F6D3A0", "#D7BA93", "#B69873", "#917C62", "#776958",  # burlap head, cream cloth
    "#5A564E", "#000000",
]
NEW = [
    "#222C35", "#1B232B", "#27323C", "#2E3A45", "#364450", "#0D1116",
    "#40413C", "#4A4B45", "#55564E", "#32332F", "#242523", "#5C5D53", "#686960", "#74756A",
    "#4C555D", "#363D44", "#20262B",
    "#D3D0C4", "#B9B7AC", "#9D9B93", "#84837D", "#6D6C67",
    "#667380", "#000000",
]
CY = -0.13  # neck axis (the head sits slightly forward of the torso)
SLATE = ["#301A25", "#261520", "#3B2029", "#482831", "#552F38"]
BURLAP = ["#F6D3A0", "#D7BA93", "#B69873"]


def tri(t):
    return np.abs(2.0 * (t - np.floor(t)) - 1.0)


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    nx, ny, nz = c.nrm[:, 0], c.nrm[:, 1], c.nrm[:, 2]
    slate = np.clip(sum(near(c, h, 0.05, 0.04) for h in SLATE), 0, 1)
    burlap = np.clip(sum(near(c, h, 0.06, 0.04) for h in BURLAP), 0, 1)
    patch = np.clip(1.0 - slate - burlap, 0, 1)
    # oilcloth: rubberised slate with a faint crackle mottling; patches and burlap stay matte
    mot = fbm(c.W, freq=9.0, octaves=3, seed=21)
    rgb = rgb * (0.74 + 0.26 * mot[:, None] * slate[:, None] + 0.1 * (1 - slate[:, None]))
    rgb = mix(rgb, "#0F1A24", slate * 0.40)
    wv = fbm(c.W, freq=40.0, octaves=2, seed=4, aniso=(1.0, 1.0, 0.5))
    rgb = rgb * (1.0 + 0.10 * (wv[:, None] - 0.5) * (patch + burlap)[:, None])
    rough = rough - 0.34 * slate + 0.08 * patch + 0.06 * burlap
    # tweed flecks on the grey patches
    f1, _, fid = fl.voronoi(c.W, 20.0, seed=33)
    fleck = smooth(0.016 - f1, 0.0, 0.01) * (fid > 0.5)
    rgb = mix(rgb, "#B6B5A6", patch * fleck * 0.4)

    thread = np.zeros(len(x))
    seam = np.zeros(len(x))

    def vline(x0, zlo, zhi, amp, per, facing, cx=None, w=0.12):
        """Vertical dark seam with a pale zigzag thread across it, on front (facing<0) or back (facing>0) faces."""
        u = x
        face = smooth(-ny * facing, 0.35, 0.65)
        zr = smooth(z - zlo, 0.0, 0.08) * smooth(zhi - z, 0.0, 0.08)
        off = amp * (tri(z / per) * 2 - 1)
        d = np.abs(u - x0 - off)
        th = smooth(0.020 - d, 0.0, 0.010) * np.where(np.abs(u - x0) < w, 1.0, 0.0)
        sm = smooth(0.034 - np.abs(u - x0), 0.0, 0.02)
        return th * face * zr, sm * face * zr

    for (x0, zlo, zhi, amp, per, facing) in (
        (-0.04, 2.95, 3.78, 0.10, 0.20, -1),  # chest centre
        (0.0, 2.55, 3.85, 0.10, 0.20, 1),  # back spine
        (1.47, 2.55, 3.75, 0.09, 0.19, -1),  # arms
        (-1.47, 2.55, 3.75, 0.09, 0.19, -1),
        (0.5, 0.55, 2.0, 0.08, 0.18, -1),  # legs
        (-0.5, 0.55, 2.0, 0.08, 0.18, -1),
    ):
        th, sm = vline(x0, zlo, zhi, amp, per, facing)
        thread = np.maximum(thread, th)
        seam = np.maximum(seam, sm)
    # belly seam round the front of the torso
    ax = np.abs(c.nrm).argmax(axis=1)
    along = np.where(ax == 0, y, x)
    hz = 2.62
    off = 0.09 * (tri(x / 0.2) * 2 - 1)
    hface = smooth(-ny, 0.3, 0.6) * smooth(1.0 - np.abs(x), 0.0, 0.1)
    thread = np.maximum(thread, smooth(0.020 - np.abs(z - hz - off), 0.0, 0.010) * hface)
    seam = np.maximum(seam, smooth(0.034 - np.abs(z - hz), 0.0, 0.02) * hface)
    seam = seam * (1 - burlap)
    thread = thread * (1 - burlap)
    rgb = mix(rgb, "#0B1015", seam * 0.85)
    rgb = mix(rgb, "#BFC1BA", thread * 0.85)
    rough = rough + 0.5 * thread + 0.1 * seam
    return rgb, rough


Z0 = 3.42


def _sm(x, a, b):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def loft(acc, profile, n, bands, closed=True, cx=0.0, cy=CY):
    """Revolve the (r, z) profile round the neck axis. The collar rises and flares toward the back (+y): height scale
    1 at the front up to 2.25 at the back, radius scale 1 to 1.3, so it reads from 3/4 and behind."""
    bm = acc.bm
    rings = []
    for r, z in profile:
        ring = []
        for k in range(n):
            a = 2 * math.pi * k / n
            w = _sm(math.sin(a), -0.2, 0.95)
            sz, sr = 1.0 + 1.25 * w, 1.0 + 0.30 * w
            ring.append(bm.verts.new(Vector((cx + r * sr * math.cos(a), cy + r * sr * math.sin(a), Z0 + (z - Z0) * sz))))
        rings.append(ring)
    segs = len(profile) if closed else len(profile) - 1
    for i in range(segs):
        a, b = rings[i], rings[(i + 1) % len(profile)]
        fs = [bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])) for k in range(n)]
        acc._tag(fs, bands[i])


def build(acc, surf, rig):
    from premium_lib import basis_from

    N = 20
    loft(acc, [(0.97, 3.42), (1.35, 3.42), (1.46, 3.72), (1.44, 3.98), (1.31, 4.10), (1.12, 4.10)], N, [0] * 6)
    # muted brass piping capping the rim (front low, back tall)
    loft(acc, [(1.10, 4.06), (1.34, 4.06), (1.35, 4.17), (1.10, 4.17)], N, [1, 1, 1], closed=False)
    # thick oilcloth strap across the chest, shoulder (viewer left) to belt (viewer right), brass buckle at its middle
    a, b = (-1.12, 3.36), (0.80, 2.46)
    d = Vector((b[0] - a[0], b[1] - a[1])).normalized()
    pr = Vector((-d.y, d.x))
    L, R = [], []
    steps = 8
    for i in range(steps + 1):
        t = i / steps
        cx_, cz_ = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        pl, _ = surf.surf((cx_ + pr.x * 0.19, 0.0, cz_ + pr.y * 0.19), (0, 1, 0), lift=0.07, back=6.0)
        pq, _ = surf.surf((cx_ - pr.x * 0.19, 0.0, cz_ - pr.y * 0.19), (0, 1, 0), lift=0.07, back=6.0)
        L.append(pl)
        R.append(pq)
    acc.quad_strip(L, R, 2, thickness_dir=(0, 1, 0), thickness=0.09)
    mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    pc, nc = surf.surf((mx, 0.0, mz), (0, 1, 0), lift=0.12, back=6.0)
    nc = Vector(nc).normalized()
    dirw = Vector((d.x, 0.0, d.y))
    right = (dirw - nc * dirw.dot(nc)).normalized()
    up = nc.cross(right).normalized()
    acc.ring_front(pc, right, up, nc, 0.42, 0.24, 0.12, 8, 1)
    acc.box(pc + nc * 0.01, (0.08, 0.09, 0.46), 1, basis=(right, nc, up))
    for t in (0.1, 0.9):
        px, pz = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        p2, n2 = surf.surf((px, 0.0, pz), (0, 1, 0), lift=0.075, back=6.0)
        bx, by, bz = basis_from(n2)
        acc.sphere(p2, (0.08, 0.05, 0.08), 1, u=6, v=3, basis=(bx, by, bz))


SPEC = dict(
    display="Stormcoat",
    accessory="Raised storm collar with chest strap and brass buckle",
    anchors=list(zip(OLD, NEW)),
    sigma=0.07,
    details=details,
    build=build,
    bones=("UpperTorso", "Head"),
    weight=lambda co: 1.0 if co.z <= 3.7 else max(0.5, 1.0 - (co.z - 3.7) / 1.3 * 0.5),
    bands=[
        ("slate", "#2A343E", "#6C7C8A", 0.24),
        ("brass", "#6A5230", "#D2B574", 0.34),
        ("oilcloth", "#14181B", "#434E52", 0.42),
    ],
    closeup_angle=20,
    closeup_dist=3.0,
)
