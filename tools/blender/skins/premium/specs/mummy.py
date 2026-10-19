"""Mummy premium: Midnight Bellhop.

The linen is repainted ink-navy with the default's wrap structure kept (pale cream wrap edges, bone-cream headcloth and eye
wrap); matte linen against satin gilt braid at the cuffs, shoulders and hood band. The modelled piece is a pillbox
stand collar (navy satin, brass piping) with a column of domed brass buttons down the chest and a gilt aiguillette cord
with a tassel on the wearer's right chest. Everything sits on the neck/chest, weighted UpperTorso (+ Head for the collar top);
the headcloth flaps, the eyes and the HatAttachment crown socket are untouched.
"""

import math

import numpy as np
from mathutils import Vector

import finish_lib as fl
from finish_details import near
from finish_lib import fbm, mix, smooth

OLD = [
    "#FEEAAF", "#EFD4A0", "#DDC290", "#C8AE7F", "#B49D76", "#9D8E71",  # pale wraps, hood, eye patch
    "#DCB471", "#D4AA66", "#EEBB6B", "#FCC875", "#C9A061", "#BB955A", "#AE8A54",  # body linen
    "#9C7D4E", "#87623C", "#8A714A", "#6A5135", "#46362A", "#1F1913",
    "#2E8480", "#226965", "#211229",
]
NEW = [
    "#D9D3C0", "#C9C3B2", "#B7B3A6", "#A5A3A0", "#8C8E96", "#767A88",  # bone-cream headcloth, cool cream wraps
    "#3A4688", "#323D7A", "#44519A", "#4E5BA6", "#2A3468", "#232C5A", "#1E2650",  # indigo linen, lit to shadow
    "#1A2048", "#151A38", "#171C3A", "#0E1226", "#080A16", "#04050A",
    "#9A8244", "#6E5C30", "#10101A",  # chest medallion -> brass crest badge
]
CX, CY = 0.0, 0.05  # neck axis


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    nz = c.nrm[:, 2]
    ax = np.abs(c.nrm).argmax(axis=1)
    along = np.where(ax == 0, y, x)
    lum = (rgb * np.array([0.2126, 0.7152, 0.0722])).sum(1)
    cream = smooth(lum, 0.28, 0.5)  # pale wraps / headcloth (kept matte)
    navy = 1.0 - cream
    # fine linen weave (matte), heavier on the navy so it reads as cloth not plastic
    wv = fbm(c.W, freq=46.0, octaves=2, seed=3, aniso=(1.0, 1.0, 0.35))
    thread = 0.5 + 0.5 * np.sin(z * 2 * np.pi / 0.05 + 2.0 * fbm(c.W, 5.0, 2, 8)) * 0.6
    rgb = mix(rgb * 0.78, "#16205A", navy * 0.38)
    rgb = rgb * (0.80 + 0.16 * wv[:, None] + 0.02 * thread[:, None])
    # pale cream wrap edges on the navy (frayed): where the old paint changed from light to dark
    wob = fbm(c.W, 2.5, 2, 5) * 2.4
    bands = 0.5 + 0.5 * np.sin(c.W[:, 2] * np.pi * 4.2 + wob)
    edge = smooth(0.06 - np.abs(bands - 0.5), 0.0, 0.06)
    fray = smooth(fbm(c.W, 16.0, 2, 3, aniso=(1.0, 1.0, 0.25)), 0.45, 0.72)
    rgb = mix(rgb, "#BDB8A8", edge * fray * navy * 0.38)
    rough = rough + 0.10 + 0.06 * edge
    # gilt braid: cuff rings on both forearms (double line), shoulder epaulette panel with fringe lines
    arm = smooth(np.abs(x) - 1.05, 0.0, 0.1)
    cuff = (smooth(0.05 - np.abs(z - 2.78), 0.0, 0.015) + smooth(0.028 - np.abs(z - 2.64), 0.0, 0.012)) * arm
    cuff = np.clip(cuff, 0, 1) * navy
    rgb = mix(rgb, "#0B0E1E", np.clip(smooth(0.085 - np.abs(z - 2.78), 0.0, 0.02) * arm * navy * (1 - cuff), 0, 1) * 0.7)
    rgb = mix(rgb, "#A98F52", cuff * 0.95)
    ep_z = smooth(z - 3.72, 0.0, 0.05) * smooth(4.12 - z, 0.0, 0.06)
    ep = ep_z * smooth(np.abs(x) - 0.98, 0.0, 0.05) * smooth(1.95 - np.abs(x), 0.0, 0.05) * smooth(nz, 0.25, 0.6) * navy
    fringe = smooth(np.sin(along * 2 * np.pi / 0.11) * 0.5 + 0.5, 0.35, 0.6)
    rgb = mix(rgb, "#1B2347", ep * 0.8)
    rgb = mix(rgb, "#A98F52", ep * smooth(0.9 - np.abs(np.abs(x) - 1.45), 0.0, 0.1) * fringe * 0.0)
    ep_rim = ep * (smooth(0.07 - np.abs(np.abs(x) - 1.05), 0.0, 0.025) + smooth(0.06 - np.abs(z - 3.78), 0.0, 0.02))
    rgb = mix(rgb, "#A98F52", np.clip(ep_rim, 0, 1) * 0.9)
    # hood band: a gilt line round the headcloth rim with dark ticks, like a bellhop cap band
    h1 = smooth(0.016 - np.abs(c.H - 0.835), 0.0, 0.008)
    h2 = smooth(0.009 - np.abs(c.H - 0.805), 0.0, 0.006)
    gate = smooth(c.H, 0.78, 0.80)
    tick = (np.sin(along * 2 * np.pi / 0.17) > -0.2).astype(float)
    rgb = mix(rgb, "#A98F52", np.clip(h1, 0, 1) * gate * 0.9)
    rgb = mix(rgb, "#2A3258", np.clip(h2, 0, 1) * tick * gate * 0.9)
    trim = np.clip(cuff + ep_rim + h1 * gate, 0, 1)
    badge = near(c, "#2E8480", 0.09, 0.05)
    rgb = mix(rgb, "#8E7640", badge * 0.9)
    rough = rough - 0.42 * trim - 0.35 * badge
    rough = rough - 0.18 * navy * smooth(wv, 0.5, 0.8) * 0.0
    return rgb, rough


def loft(acc, profile, n, bands, closed=True, cx=CX, cy=CY):
    """Revolve the (r, z) profile polyline round the neck axis; bands = band index per profile segment."""
    bm = acc.bm
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new(Vector((cx + r * math.cos(2 * math.pi * k / n), cy + r * math.sin(2 * math.pi * k / n), z))) for k in range(n)])
    segs = len(profile) if closed else len(profile) - 1
    for i in range(segs):
        a, b = rings[i], rings[(i + 1) % len(profile)]
        fs = [bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])) for k in range(n)]
        acc._tag(fs, bands[i])


def build(acc, surf, rig):
    # pillbox stand collar: navy satin wall (outer wall, rim, inside), brass piping rib at the bottom
    N = 14
    loft(acc, [(1.10, 3.66), (1.34, 3.66), (1.28, 4.06), (1.12, 4.06)], N, [0, 0, 0, 0])
    loft(acc, [(1.30, 3.60), (1.40, 3.60), (1.40, 3.74), (1.30, 3.74)], N, [1, 1, 1, 1])
    loft(acc, [(1.12, 4.0), (1.27, 4.0), (1.29, 4.11), (1.10, 4.11)], N, [1, 1, 1], closed=False)
    # domed brass buttons down the chest centre
    for zb in (3.50, 3.27, 3.04, 2.81, 2.58):
        p, n = surf.surf((0.0, 0.0, zb), (0, 1, 0), lift=0.0, back=6.0)
        from premium_lib import basis_from

        bx, by, bz = basis_from(n)
        acc.sphere(p + Vector(n).normalized() * 0.02, (0.13, 0.075, 0.13), 1, u=6, v=3, basis=(bx, by, bz))
    # gilt aiguillette cord on the wearer's right (viewer left) chest, ending in a tassel
    pts = []
    for (px, pz) in ((-0.92, 3.62), (-0.82, 3.36), (-0.62, 3.14), (-0.40, 3.10), (-0.34, 3.02)):
        p, n = surf.surf((px, 0.0, pz), (0, 1, 0), lift=0.075, back=6.0)
        pts.append(p)
    acc.tube(pts, 0.062, 6, 2, caps=True)
    p0, n0 = surf.surf((-0.34, 0.0, 3.02), (0, 1, 0), lift=0.09, back=6.0)
    p1, n1 = surf.surf((-0.34, 0.0, 2.64), (0, 1, 0), lift=0.09, back=6.0)
    acc.frustum(p0, p1, 0.07, 0.15, 6, 2, caps=True)


SPEC = dict(
    display="Midnight Bellhop",
    accessory="Pillbox stand collar with brass buttons and gilt cord",
    anchors=list(zip(OLD, NEW)),
    sigma=0.07,
    details=details,
    build=build,
    bones=("UpperTorso", "Head"),
    weight=lambda co: 1.0 if co.z <= 3.72 else max(0.5, 1.0 - (co.z - 3.72) / 0.34 * 0.5),
    bands=[
        ("navy", "#0C1230", "#2F3C78", 0.58),
        ("brass", "#6A5230", "#D2B574", 0.34),
        ("gilt", "#6F5A2E", "#C2A363", 0.46),
    ],
    closeup_angle=25,
    closeup_dist=3.0,
)
