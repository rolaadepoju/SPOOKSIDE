"""Ghost premium: Bottled Moonlight (v2, after the lead review).

Budget: the default is 7,716 triangles (body 6,432 + face 1,284), so the accessory has 284 triangles. v2 makes the costume
legible at gameplay distance: a larger moon-bottle lantern charm on a visible cord loop, and a stronger sheet treatment: the
pearl sheet falls into a deep night-blue tail with glass-like highlight bands and bubble rings. The glow is colour and
roughness only (no emissive, no transparency).
"""

import math

import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
from finish_lib import fbm, mix, smooth, voronoi

OLD = [o for o, _ in fd.FINISHES["Ghost"]["anchors"]]
NEW = [
    "#EAEEF4",  # lit sheet: pearl
    "#D6E0EC",
    "#A9BDD6",
    "#6F8FB6",
    "#4A6C98",  # shade: night blue
    "#3A5A84",
    "#22385A",
]


def details(c, rgb, rough):
    """Night-blue gradient toward the tail, glass highlight bands (glossy), big bubble rings with bright rims."""
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    H = c.H
    low = smooth(0.62 - H, 0.0, 0.5)
    rgb = mix(rgb, "#16284A", low * 0.55)
    rough = rough - 0.20 - 0.14 * low
    # glass highlight bands: diagonal soft bands, brightest on the tail
    wob = fbm(c.W, 2.0, 3, 3) * 2.5
    band = 0.5 + 0.5 * np.sin((z * 7.0 + x * 2.2) + wob)
    gl = smooth(band, 0.86, 0.97) * smooth(0.75 - H, 0.0, 0.2)
    rgb = mix(rgb, "#DCE9F7", gl * 0.65)
    rough = rough - 0.18 * gl
    # bubbles: larger rings with bright rims and a darker inside, strongest low down
    for scale, seed, lim, amt in ((2.6, 5, 0.52, 0.9), (4.8, 9, 0.42, 0.7)):
        f1, f2, rid = voronoi(c.W, scale, seed=seed)
        r0 = 0.30 / scale
        ring = smooth(0.028 / scale * 3.0 - np.abs(f1 - r0), 0.0, 0.02 / scale * 3.0) * (rid > 0.5) * smooth(lim - H, 0.0, 0.2)
        inner = smooth(r0 - f1, 0.0, 0.02) * (rid > 0.5) * smooth(lim - H, 0.0, 0.2)
        rgb = mix(rgb, "#F4FAFF", ring * amt)
        rgb = mix(rgb, "#0F1D38", inner * 0.28)
        rough = rough - 0.25 * ring
    # frayed hem: matte dark band
    hem = smooth(0.14 - H, 0.0, 0.07) * smooth(H, 0.0, 0.02)
    rgb = mix(rgb, "#0E1B33", hem * 0.6)
    rough = rough + 0.4 * hem
    return rgb, rough


def build(acc, surf, rig):
    ctr = Vector((0.0, -0.86, 1.95))
    acc.sphere(ctr, (0.52, 0.52, 0.58), 1, u=8, v=5)  # glowing moon core
    acc.frustum(ctr - Vector((0, 0, 0.56)), ctr - Vector((0, 0, 0.34)), 0.32, 0.50, 8, 0)  # pewter foot
    cap1 = ctr + Vector((0, 0, 0.70))
    acc.frustum(ctr + Vector((0, 0, 0.46)), cap1, 0.46, 0.27, 8, 0)  # pewter cap
    acc.frustum(cap1, cap1 + Vector((0, 0, 0.20)), 0.20, 0.19, 6, 2)  # cork
    for k in range(4):  # glass ribs
        a = math.radians(45 + 90 * k)
        pts = [ctr + Vector((math.cos(a) * 0.55 * s, math.sin(a) * 0.55 * s, z)) for z, s in ((-0.36, 0.86), (0.0, 1.0), (0.48, 0.88))]
        acc.tube(pts, 0.05, 3, 3)
    # cord loop: out from the cork to either side, up over the neck crease (visible under the chin)
    top = cap1 + Vector((0, 0, 0.18))
    for sx in (-1, 1):
        acc.tube([top, top + Vector((sx * 0.22, 0.02, 0.14)), top + Vector((sx * 0.55, 0.12, 0.28)), top + Vector((sx * 0.85, 0.3, 0.40))], 0.05, 3, 4)


SPEC = dict(
    display="Bottled Moonlight",
    accessory="Large moon-bottle lantern charm on a cord loop",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("UpperTorso", "Head"),
    weight=lambda co: float(1.0 - min(1.0, max(0.0, (co.z - 2.7) / 0.6))),
    bands=[
        ("pewter", "#4E555C", "#B6BEC4", 0.36),
        ("moon", "#8FA8D8", "#F6FAFF", 0.12),
        ("cork", "#6E5238", "#A98862", 0.85),
        ("glass", "#6E8F98", "#C7DDE0", 0.08),
        ("cord", "#241F2C", "#4E4858", 0.7),
    ],
    closeup_angle=20,
    closeup_dist=3.0,
)
