"""Skeleton premium: Crooked Clockwork Curator.

Repaint: paler, cooler matte ivory bone (against the Coin finish's deep yellowed ivory and kintsugi seams), small bronze
hinge cuffs with rivets at every joint, a muted brass rim on the rib shelf, and the rib shelf itself dressed as a dark-wine
waistcoat front (matte cloth, pinstripe, a button line) so the bone/cloth/brass material split reads at a distance.

Accessory (one mesh, Head + UpperTorso): a chunky gear-toothed brass monocle held in front of the right eye on two
short struts (open ring, the amber eye shows through), and a brass pocket watch hanging on a drooping chain that swags
across the rib shelf from collar to collar.
"""

import math

import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
from finish_lib import fbm, mix, smooth, voronoi

OLD = [o for o, _ in fd.FINISHES["Skeleton"]["anchors"]]
NEW = [
    "#DCCFB0",  # lit bone: pale warm ivory (the Coin finish is a deep yellowed #D9C08E)
    "#CDBF9F",
    "#B8A98A",
    "#9B8E73",
    "#7E725C",
    "#8A7E64",
    "#15110F",  # sockets and gaps: soot
]

BRASS = "#B08C4A"
BRONZE = "#7A5A32"
WINE = "#3A1822"


def _band(d, w, soft=0.02):
    """Soft 1 inside |d| < w."""
    return smooth(w - np.abs(d), 0.0, soft)


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    ax = np.abs(x)
    cav = smooth(0.42 - c.lum, 0.0, 0.30)
    stain = smooth(fbm(c.W, 3.0, 3, 6), 0.25, 0.60)
    # soot only in the true cavities, a faint warm grain on the bone, matte
    rgb = mix(rgb, "#26201A", np.clip(cav * (0.45 + 0.4 * stain), 0, 1) * 0.8)
    rgb = mix(rgb, "#B3A27C", smooth(fbm(c.W, 6.0, 3, 21), 0.45, 0.75) * 0.22 * (1.0 - cav))
    rough = rough + 0.12 + 0.1 * stain

    front = smooth(-c.nrm[:, 1], 0.0, 0.5)

    # --- waistcoat on the rib shelf: dark wine wool, pinstripe, centre button line, brass rim
    shelf = smooth(-y - 1.0, 0.0, 0.15) * smooth(z - 3.18, 0.0, 0.07) * smooth(3.84 - z, 0.0, 0.05)
    shelf = shelf * smooth(0.95 - ax, 0.0, 0.08)
    cloth = mix(np.tile(fl.hex_lin(WINE), (len(rgb), 1)), "#52202D", fbm(c.W, 30.0, 2, 8) * 0.6)
    stripe = _band(((x * 7.0) % 1.0) - 0.5, 0.07, 0.05) * smooth(0.0, -1.0, 1.0)
    cloth = mix(cloth, "#8C6B4A", stripe * 0.32)
    rgb = rgb + (cloth - rgb) * shelf[:, None]
    rough = rough + (0.93 - 0.55) * shelf
    rim = shelf * 0 + smooth(0.07 - np.abs(z - 3.82), 0.0, 0.03) * smooth(0.95 - ax, 0.0, 0.05) * smooth(-y - 1.0, 0.0, 0.15)
    rim += smooth(0.06 - np.abs(z - 3.2), 0.0, 0.03) * smooth(0.95 - ax, 0.0, 0.05) * smooth(-y - 1.0, 0.0, 0.15)
    rgb = mix(rgb, BRASS, np.clip(rim, 0, 1) * 0.9)
    rough = rough - 0.62 * np.clip(rim, 0, 1)
    for zc in (3.35, 3.55, 3.75):
        d = np.sqrt((x - 0.0) ** 2 + ((z - zc) * 1.0) ** 2)
        btn = smooth(0.055 - d, 0.0, 0.02) * shelf
        rgb = mix(rgb, BRASS, btn * 0.95)
        rough = rough - 0.6 * btn

    # --- bronze joint cuffs with rivets: shoulders, elbows, wrists, hips, knees, ankles
    cuffs = np.zeros(len(rgb))
    rivet = np.zeros(len(rgb))
    centers = []
    for sx in (-1.0, 1.0):
        centers += [(sx * 1.47, 3.27, 0.20, 0.26), (sx * 1.47, 2.50, 0.20, 0.26), (sx * 0.5, 1.27, 0.20, 0.30), (sx * 0.5, 0.45, 0.20, 0.30), (sx * 0.5, 2.19, 0.20, 0.30)]
    for cx, cz, hw, rr in centers:
        lat = smooth(rr - np.abs(x - cx), 0.0, 0.05)
        cuff = lat * _band(z - cz, 0.07, 0.025)
        cuffs += cuff
        ang = np.arctan2(y, x - cx)
        rv = smooth(0.045 - np.abs(np.sin(ang * 4.0) * 0.13), 0.0, 0.02) * 0  # placeholder (angle dots drawn below)
        dots = smooth(0.035 - np.abs(((x - cx) * 9.0 % 1.0) - 0.5) * 0.12, 0.0, 0.02) * lat * _band(z - cz, 0.03, 0.02)
        rivet += dots
    cuffs = np.clip(cuffs, 0, 1)
    rgb = mix(rgb, BRONZE, cuffs * 0.92)
    rgb = mix(rgb, "#D2B070", np.clip(rivet, 0, 1) * cuffs * 0.8)
    rough = rough - 0.5 * cuffs

    # --- cheek rivets and a brass cranium seam plate
    for sx in (-1.0, 1.0):
        d = np.sqrt((x - sx * 1.0) ** 2 + (z - 4.5) ** 2 + 0.0 * y)
        pl = smooth(0.12 - d, 0.0, 0.03) * smooth(np.abs(x) - 0.75, 0.0, 0.1)
        rgb = mix(rgb, BRASS, pl * 0.9)
        rough = rough - 0.5 * pl
    # --- a painted brass clock-gear on the back ribs (ring plus eight teeth), centred between the shoulder blades
    back = smooth(c.nrm[:, 1], 0.0, 0.4)
    gx, gz = x, z - 3.5
    gr = np.sqrt(gx**2 + gz**2)
    ga = np.arctan2(gz, gx)
    tooth = 0.50 + 0.07 * smooth(np.sin(ga * 8.0), 0.0, 0.5)
    ring = smooth(0.045 - np.abs(gr - tooth + 0.08), 0.0, 0.02)
    hub = smooth(0.09 - gr, 0.0, 0.03)
    spoke = smooth(0.025 - np.minimum(np.abs(np.sin(ga * 2.0)) * gr, 1.0), 0.0, 0.015) * smooth(0.40 - gr, 0.0, 0.03)
    gear = np.clip(ring + hub + spoke, 0, 1) * back * smooth(y - 0.2, 0.0, 0.2)
    rgb = mix(rgb, BRONZE, gear * 0.9)
    rough = rough - 0.45 * gear
    return rgb, rough


# ---------------------------------------------------------------------------------------------------------------------
def build(acc, surf, rig):
    # ---- monocle: open gear-toothed brass ring in front of the +X eye (eye mesh x .31..-.59, y -1.71, z 4.91..5.05)
    cx, cz = 0.66, 5.0
    cy = -1.675
    nrm = Vector((0.03, -1.0, 0.0)).normalized()
    right = Vector((1, 0, 0))
    right = (right - nrm * right.dot(nrm)).normalized()
    up = Vector((0, 0, 1))
    c = Vector((cx, cy, cz))
    r_out, r_in = 0.67, 0.53
    acc.ring_prism(c, right, up, nrm, r_out, r_in, 0.12, 12, 0)
    nt = 8
    for k in range(nt):
        a = 2 * math.pi * (k + 0.5) / nt
        rad = (right * math.cos(a) + up * math.sin(a)).normalized()
        tang = nrm.cross(rad).normalized()
        acc.box(c + rad * (r_out + 0.05), (0.20, 0.12, 0.14), 0, basis=(tang, nrm, rad), taper=0.8)
    # struts back to the skull: top to the brow/forehead, lower-left to the cheek
    for ang, band in ((math.radians(100), 1), (math.radians(215), 1)):
        p0 = c + (right * math.cos(ang) + up * math.sin(ang)) * (r_out - 0.02)
        hit, nn = surf.surf((p0.x, p0.y, p0.z), (0, 1, 0), lift=-0.02, back=6.0)
        acc.frustum(p0, hit, 0.065, 0.075, 4, band, caps=True)

    # ---- pocket watch on a swag chain over the rib shelf
    lift = 0.09
    pts_xz = [(-0.74, 3.82), (-0.58, 3.60), (-0.38, 3.45), (-0.15, 3.38), (0.08, 3.37), (0.30, 3.42), (0.50, 3.54), (0.66, 3.68), (0.76, 3.82)]
    path = []
    for px, pz in pts_xz:
        p, n = surf.surf((px, -3.0, pz), (0, 1, 0), lift=lift, back=0.0)
        path.append(p)
    acc.tube(path, 0.045, 4, 0, radii=None)
    low = path[4]
    wc = Vector((low.x, low.y + 0.22, low.z - 0.72))
    wn = Vector((-0.12, -1.0, 0.08)).normalized()
    wr = Vector((1, 0, 0))
    wr = (wr - wn * wr.dot(wn)).normalized()
    wu = wn.cross(wr).normalized() * -1.0
    wu = Vector((0, 0, 1)) - wn * wn.dot(Vector((0, 0, 1)))
    wu.normalize()
    wr = wu.cross(wn).normalized()
    rw = 0.36
    acc.frustum(wc - wn * 0.06, wc + wn * 0.10, rw, rw, 12, 0, caps=True)
    acc.ring_prism(wc + wn * 0.09, wr, wu, wn, rw + 0.03, rw * 0.78, 0.05, 12, 0)
    acc.disc(wc + wn * 0.115, wr, wu, wn, rw * 0.80, 12, 2)
    # hands: a long and a short stroke from the centre
    d0 = wc + wn * 0.125
    for ang, ln, wd in ((math.radians(70), 0.27, 0.035), (math.radians(-20), 0.18, 0.04)):
        dirv = wr * math.cos(ang) + wu * math.sin(ang)
        side = wn.cross(dirv).normalized() * wd
        quad = [d0 - side, d0 + side, d0 + dirv * ln + side * 0.5, d0 + dirv * ln - side * 0.5]
        acc.poly_prism(quad, wn, 0.025, 3)
    # crown and bow
    top = wc + wu * (rw + 0.02)
    acc.frustum(top, top + wu * 0.12, 0.08, 0.06, 5, 0, caps=True)
    bow_c = top + wu * 0.2
    acc.ring_prism(bow_c, wr, wu, wn, 0.13, 0.07, 0.07, 6, 1)
    acc.tube([low + Vector((0, 0, -0.02)), bow_c + wu * 0.06], 0.04, 4, 0)


SPEC = dict(
    display="Crooked Clockwork Curator",
    accessory="Brass gear monocle and swag-chain pocket watch",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("Head", "UpperTorso"),
    weight=lambda co: float(min(1.0, max(0.0, (co.z - 3.95) / 0.45))),
    bands=[
        ("brass", "#6B4F28", "#D0AC62", 0.30),
        ("bronze", "#3A2A18", "#80603A", 0.42),
        ("dial", "#BDB59E", "#F0EAD6", 0.50),
        ("ink", "#14110F", "#2D251E", 0.58),
    ],
    closeup_angle=25,
    closeup_dist=1.9,
)
