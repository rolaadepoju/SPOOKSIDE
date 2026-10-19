"""Witch premium: Candlewick Archivist.

Budget finding: the default is 7,797 triangles (body 7,401 + glow 396), so the accessory has 203 triangles (validator 8,000).
The costume is: a brass-cupped dripping-wax candle brooch on the collar, a bound ledger on the left hip, and a repaint
that carries the rest (ruled-ledger lines on the robe, wax drips on the hat, brass trim).
"""

import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
from finish_details import near
from finish_lib import fbm, mix, smooth, voronoi
from premium_lib import basis_from

OLD = [o for o, _ in fd.FINISHES["Witch"]["anchors"]]
NEW = [
    "#7A5A32",  # plum trim (hat band, hem) -> candle brass, small
    "#5C4326",
    "#82643A",
    "#2D3B35",  # teal robe -> deep moss slate
    "#232F2A",
    "#19221E",
    "#374A41",
    "#141C19",
    "#0E1412",
    "#3F5750",  # small green trim stays dull sage
    "#DCD1B6",  # cream (skin, band) stays the brightest value
    "#A89E88",
]


def details(c, rgb, rough):
    """Moss-slate robe ruled like a ledger page (faint horizontal rules, one muted margin rule), matte felt hat dripped
    with glossy cream candle wax from the tip, wax splashes on the shoulders, brass trim glossier than the cloth."""
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    H, nz = c.H, c.nrm[:, 2]
    cloth = smooth(0.50 - c.lum**0.45, 0.0, 0.2)
    robe = smooth(0.50 - H, 0.0, 0.04) * cloth  # everything below the hat brim
    hat = smooth(H - 0.50, 0.0, 0.04) * cloth
    # ledger rules: fine horizontal lines on the robe, a margin rule down the front
    rule_p = z / 0.17
    rule = smooth(0.07 - np.abs(rule_p - np.round(rule_p)), 0.0, 0.05) * smooth(c.H, 0.03, 0.12)
    faceclear = 1.0 - smooth(0.95 - np.hypot(x * 0.9, (z - 2.85) * 1.2), 0.0, 0.25) * smooth(-c.nrm[:, 1], -0.2, 0.3)
    rgb = mix(rgb, "#8F8670", rule * robe * 0.15 * faceclear)
    margin = smooth(0.03 - np.abs(x - 0.62), 0.0, 0.02) * smooth(c.H, 0.04, 0.12) * smooth(-c.nrm[:, 1], 0.0, 0.5)
    rgb = mix(rgb, "#7A5A32", margin * robe * 0.5)
    # woven felt grain on the hat (matte), robe has a faint satin sheen
    grain = fbm(c.W, freq=30.0, octaves=2, seed=3)
    rgb = mix(rgb, "#0C1210", grain * hat * 0.25)
    rough = rough + 0.06 * hat - 0.10 * robe
    # wax drips from the hat tip: a cap, then tongues of different lengths running down the cone
    cap = smooth(H, 0.88, 0.90)
    ln = fbm(c.W, freq=6.5, octaves=2, seed=22, aniso=(1.0, 1.0, 0.03))
    tongue = smooth(ln, 0.50, 0.55)
    ext = np.clip((ln - 0.5) / 0.16, 0.0, 1.0)
    reach = 0.89 - 0.30 * ext
    drip = np.maximum(cap, tongue * smooth(H - reach, 0.0, 0.012) * smooth(0.9 - H, -0.02, 0.02)) * hat
    rgb = mix(rgb, "#E4DAC0", drip * 0.95)
    rough = rough - 0.62 * drip
    # wax splashes on the shoulders
    g1, g2, gid = voronoi(c.W, 3.0, seed=41)
    splash = smooth(0.06 - g1, 0.0, 0.03) * (gid > 0.8) * smooth(nz, 0.2, 0.7) * robe * smooth(H, 0.30, 0.38)
    rgb = mix(rgb, "#DDD3B8", splash * 0.9)
    rough = rough - 0.55 * splash
    # brass trim goes glossy where the default was plum
    plum = near(c, "#5C2C4E", 0.08, 0.05)
    rough = rough - 0.35 * plum
    return rgb, rough


def build(acc, surf, rig):
    # candle brooch on the collar rim, left of centre, leaning outward a touch
    p, n = surf.surf((-0.78, 0.0, 2.5), (0, 1, 0), lift=0.02, back=8.0)
    n = Vector(n)
    right, nrm, up = basis_from(n)
    up = (Vector((0, 0, 1)) - n * n.dot(Vector((0, 0, 1)))).normalized()
    out = nrm
    base = p + out * 0.10
    top = base + up * 0.10
    acc.frustum(base, top, 0.17, 0.14, 6, 0)  # brass cup
    c0 = top
    c1 = c0 + up * 0.36
    acc.frustum(c0, c1, 0.11, 0.105, 6, 1)  # candle (wax ivory)
    acc.frustum(c1, c1 + up * 0.14, 0.055, 0.0, 4, 2, caps=False)  # flame (warm, small)
    # wax drip running down the candle
    d0 = c1 - up * 0.02 + right * 0.085 + out * 0.03
    acc.frustum(d0, d0 - up * 0.2, 0.04, 0.05, 3, 1)
    # bound ledger on the left hip, standing proud of the robe's side
    q, m = surf.surf((1.0, 0.0, 2.15), (-1, 0, 0), lift=0.0, back=7.0)
    m = Vector(m)
    ux = Vector((0, 1, 0))
    ux = (ux - m * m.dot(ux)).normalized()
    uz = m.cross(ux).normalized()
    if uz.z < 0:
        uz = -uz
    uy = m  # outward
    basis = (ux, uy, uz)
    ctr = q + m * 0.10
    acc.box(ctr, (0.64, 0.17, 0.86), 3, basis=basis)  # leather cover
    acc.box(ctr + ux * 0.045 + uy * 0.0, (0.60, 0.15, 0.79), 4, basis=basis)  # page block (cream fore-edge)
    for sz in (-1, 1):  # brass corner plates on the fore-edge
        acc.box(ctr + ux * 0.30 + uz * (sz * 0.40), (0.14, 0.19, 0.14), 0, basis=basis)


SPEC = dict(
    display="Candlewick Archivist",
    accessory="Dripping-wax candle brooch and bound ledger",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("UpperTorso", "LowerTorso"),
    weight=lambda co: float(min(1.0, max(0.0, (co.z - 2.75) / 0.5))),
    bands=[
        ("brass", "#6C5230", "#D3B576", 0.30),
        ("wax", "#BDB296", "#F1E9D2", 0.28),
        ("flame", "#C99A52", "#F0D79A", 0.35),
        ("leather", "#2A1B16", "#5A4333", 0.40),
        ("pages", "#B9AE92", "#E6DDC4", 0.85),
    ],
    closeup_angle=25,
    closeup_dist=3.0,
)
