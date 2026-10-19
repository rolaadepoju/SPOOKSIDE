"""Scarecrow premium: Harvest Host.

The Coin finish (Blue Harvest) turns the purple coat to faded indigo denim with oat-straw mends. The premium instead makes
the coat a deep olive-charcoal wool frock with a wine-umber hat, russet-umber trousers and stitched burlap, and adds ONE
modelled piece: a thick satin sash worn from the left shoulder (opposite the crow) to the right hip, carrying a layered
pressed-leaf rosette at the shoulder and a knot with two swallow-tail ends at the hip.
"""

import math

import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
from finish_details import near
from finish_lib import fbm, mix, smooth

OLD = [o for o, _ in fd.FINISHES["Scarecrow"]["anchors"]]
NEW = [
    "#1C2A20",  # purple cloth -> deep forest-olive wool
    "#223127",
    "#101A14",
    "#2C3C30",
    "#2A3A2E",
    "#304234",
    "#3A4D3C",
    "#455A45",
    "#58704F",
    "#293A2D",
    "#A58E66",  # burlap / straw: kept readable, a touch greyer than the default
    "#7E6746",
    "#CDB88F",
    "#4D392C",  # teal patch / trousers -> umber leather
    "#241B15",
    "#000000",
]

WINE = "#4E2B2A"


def details(c, rgb, rough):
    """Olive wool frock with a herringbone twill, wine-umber hat, umber trousers, burlap with a visible weave and dark
    stitch lines. Matte everywhere (0.9+); the satin lives on the sash (accessory atlas)."""
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    nz = c.nrm[:, 2]
    cloth = np.clip(near(c, "#3A2A52", 0.12) + near(c, "#70437D", 0.12) + near(c, "#522F5D", 0.10), 0, 1)
    straw = np.clip(near(c, "#9B7D53", 0.10) + near(c, "#CEAA74", 0.10) + near(c, "#7D5E37", 0.08), 0, 1)
    # herringbone twill on the wool: two opposing diagonals flipping every few threads
    ax = np.abs(c.nrm).argmax(axis=1)
    u = np.where(ax == 0, y, x)
    v = np.where(ax == 2, y, z)
    cell = np.floor(u / 0.16)
    flip = np.where((cell % 2) == 0, 1.0, -1.0)
    tw = np.sin((v * flip + u) * 2 * np.pi / 0.075) * 0.5 + 0.5
    rgb = mix(rgb, "#0F110B", cloth * smooth(tw, 0.55, 0.95) * 0.30)
    rgb = mix(rgb, "#757A58", cloth * smooth(tw, 0.05, 0.4) * 0.10)
    rgb = mix(rgb, "#8C8466", cloth * smooth(nz, 0.3, 0.95) * 0.06)  # sun-dusted shoulders
    rgb = mix(rgb, "#1B281C", cloth * 0.50)  # the default is bright; the frock sits deeper and more olive
    teal = smooth(-0.004 - c.lab[:, 1], 0.0, 0.02) * np.clip(smooth(2.3 - z, 0.0, 0.1) + near(c, "#34474B", 0.09), 0, 1)
    shade = np.clip(c.lum / 0.10, 0.45, 1.5)
    umber_c = fl.hex_lin("#4C392B")[None, :] * shade[:, None]
    rgb = rgb + (umber_c - rgb) * np.clip(teal * 0.95, 0, 1)[:, None]
    # the hat (above the head) goes deep wine-umber; the crow (x > 1.6) stays ink
    hat = cloth * smooth(z - 5.05, 0.0, 0.25) * smooth(1.7 - x, 0.0, 0.2)
    rgb = mix(rgb, "#3A1E21", hat * 0.92)
    # burlap: a visible coarse weave of dark and light threads, stitched
    wx = (np.sin(u * 2 * np.pi / 0.06) * 0.5 + 0.5) * (np.sin(v * 2 * np.pi / 0.06) * 0.5 + 0.5)
    grain = fbm(c.W, 30.0, 2, 5)
    rgb = mix(rgb, "#4A3822", straw * smooth(1 - wx, 0.5, 0.95) * 0.30)
    rgb = mix(rgb, "#D8C7A0", straw * smooth(wx, 0.7, 1.0) * 0.14)
    rgb = mix(rgb, "#5B4429", straw * smooth(grain, 0.6, 0.8) * 0.15)
    # patches (the default's teal squares and the trousers) get a pale running stitch around their edge
    umber = np.clip(near(c, "#34474B", 0.09) + near(c, "#1D3136", 0.08), 0, 1)
    rgb = mix(rgb, "#6F5340", umber * smooth(fbm(c.W, 9.0, 2, 8), 0.55, 0.8) * 0.18)
    rough = rough + 0.10 * cloth + 0.08 * straw + 0.10 * teal
    return rgb, rough


def _hit_y(surf, x, z):
    for k in range(14):  # a miss is the gap beside the torso: step toward the centre line until the coat is hit
        xx = x - math.copysign(0.05 * k, x) if abs(x) > 0.05 * k else 0.0
        loc, n = surf.hit((xx, -8.0, z), (0, 1, 0))
        if loc is not None:
            return loc.y
    raise RuntimeError(f"no front surface at x={x} z={z}")


def _front(surf, x, z, lift):
    """Front-surface point at (x, z) ray cast along +Y, lifted toward the viewer (-Y)."""
    return Vector((x, _hit_y(surf, x, z) - lift, z))


def _leaf(length, width):
    """6-point leaf outline in (right, up) coordinates with the base at the origin, tip at +up."""
    L, w = length, width / 2
    return [(0.0, 0.0), (w * 0.8, L * 0.22), (w, L * 0.50), (w * 0.45, L * 0.82), (0.0, L), (-w * 0.45, L * 0.82), (-w, L * 0.50), (-w * 0.8, L * 0.22)][
        ::-1
    ]


def build(acc, surf, rig):
    """Sash (12 segments, 0.07 thick) from the left shoulder to the right hip, hip knot with two swallow tails, and the
    rosette (8 outer + 6 inner chunky leaf prisms and a brass button) at the shoulder."""
    # --- sash ------------------------------------------------------------------------------------------------
    A = Vector((-0.60, 4.28))
    B = Vector((0.38, 2.78))
    d = (B - A).normalized()
    perp = Vector((-d.y, d.x))  # in the (x, z) plane
    half = 0.23
    N = 12
    left_y, right_y, cs = [], [], []
    for i in range(N + 1):
        t = i / N
        c = A + (B - A) * t
        # gentle S fold: the sash bows out then settles
        c = c + perp * (0.05 * math.sin(math.pi * t))
        cs.append(c)
        l = c + perp * half
        r = c - perp * half
        left_y.append(_hit_y(surf, l.x, l.y))
        right_y.append(_hit_y(surf, r.x, r.y))

    def env(vals):
        # surface is bumpy (coat panels): take the front-most value in a 3-sample window, then smooth
        e = [min(vals[max(i - 1, 0) : i + 2]) for i in range(len(vals))]
        return [(e[max(i - 1, 0)] + 2 * e[i] + e[min(i + 1, len(e) - 1)]) / 4 for i in range(len(e))]

    ly, ry = env(left_y), env(right_y)
    lift = 0.075
    lp, rp = [], []
    for i, c in enumerate(cs):
        fold = 0.025 * math.sin(2 * math.pi * (i / N) * 1.4)
        l = c + perp * half
        r = c - perp * half
        lp.append(Vector((l.x, ly[i] - lift - fold, l.y)))
        rp.append(Vector((r.x, ry[i] - lift - fold, r.y)))
    acc.quad_strip(lp, rp, 0, thickness_dir=(0, 1, 0), thickness=0.075)

    # --- hip knot and swallow tails ---------------------------------------------------------------------------
    kc = cs[-1] + d * 0.03
    ky = min(ly[-1], ry[-1]) - lift - 0.04
    right = Vector((1, 0, 0))
    up = Vector((0, 0, 1))
    nrm = Vector((0, -1, 0))
    acc.box((kc.x, ky, kc.y), (0.26, 0.17, 0.24), 4, basis=(right, Vector((0, 1, 0)), up), taper=0.85)

    def tail(x0, z0, w, ln, skew, band):
        pts = []
        for px, pz in ((-w / 2, 0.0), (w / 2, 0.0), (w / 2 + skew, -ln), (skew, -ln + w * 0.42), (-w / 2 + skew, -ln)):
            p = _front(surf, x0 + px, z0 + pz, lift + 0.01)
            pts.append(p)
        # counter-clockwise seen from the viewer (-Y): bottom-left first
        pts = [pts[0], pts[4], pts[3], pts[2], pts[1]][::-1]
        acc.poly_prism(pts, (0, -1, 0), 0.07, band)

    # the tails hang just under the knot, hiding the sash end (the coat hem is near z=2.2)
    tail(kc.x - 0.10, kc.y - 0.10, 0.20, 0.62, -0.04, 0)
    tail(kc.x + 0.10, kc.y - 0.10, 0.19, 0.50, 0.05, 4)

    # --- rosette ---------------------------------------------------------------------------------------------
    rc = Vector((-0.33, 3.93))
    # smoothed local frame from a few surface samples
    ys = [_hit_y(surf, rc.x + dx, rc.y + dz) for dx in (-0.2, 0.0, 0.2) for dz in (-0.2, 0.0, 0.2)]
    base_y = min(ys) - 0.10
    p0 = Vector((rc.x, base_y, rc.y))
    # tilt the rosette a little toward the face-side so it reads from the 3/4 view
    n = Vector((-0.10, -1.0, 0.16)).normalized()
    rx = Vector((1, 0, 0))
    rx = (rx - n * rx.dot(n)).normalized()
    ru = n.cross(rx).normalized() * -1.0
    if ru.z < 0:
        ru = -ru
    ring = [(0.30, 0.48, 0.26, 1), (0.22, 0.38, 0.20, 2)]
    # outer layer: 8 large sage leaves; inner layer: 6 darker, shorter leaves, offset by half a step
    for layer, (z_off, length, width, band) in enumerate(((0.0, 0.58, 0.34, 1), (0.065, 0.42, 0.25, 2))):
        count = 8 if layer == 0 else 6
        for k in range(count):
            ang = 2 * math.pi * (k + (0.5 if layer else 0.0)) / count + (0.15 if layer == 0 else 0.0)
            dirv = rx * math.cos(ang) + ru * math.sin(ang)  # petal axis in the rosette plane
            sidev = n.cross(dirv).normalized()
            pts2 = _leaf(length, width)
            pts = [p0 - n * (0.0) + n * 0.0 + dirv * pb + sidev * pa for pa, pb in pts2]
            # raise by layer toward the viewer (-Y side is the normal n)
            pts = [p + n * z_off for p in pts]
            # poly_prism wants CCW seen from +n and extrudes back along -n
            if (pts[1] - pts[0]).cross(pts[2] - pts[1]).dot(n) < 0:
                pts = pts[::-1]
            acc.poly_prism(pts, n, 0.07, band)
    # brass button centre
    acc.frustum(p0 + n * 0.12, p0 + n * 0.25, 0.15, 0.12, 8, 3)
    acc.frustum(p0 + n * 0.25, p0 + n * 0.27, 0.12, 0.06, 8, 3)


SPEC = dict(
    display="Harvest Host",
    accessory="Satin sash with pressed-leaf rosette and swallow-tail knot",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("UpperTorso", "LowerTorso"),
    weight=lambda co: float(min(1.0, max(0.0, (co.z - 2.75) / 0.45))),
    bands=[
        ("sash satin", "#4A2326", "#8A4E3E", 0.30),
        ("leaf sage", "#6A7D57", "#B2C192", 0.72),
        ("leaf moss", "#3F5136", "#74875B", 0.78),
        ("brass", "#5C4528", "#BC9F63", 0.34),
        ("sash lining", "#2F1C1C", "#553331", 0.55),
    ],
    closeup_angle=-20,
    closeup_dist=2.4,
)
