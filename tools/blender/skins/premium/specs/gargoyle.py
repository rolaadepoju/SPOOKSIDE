"""Gargoyle premium: Bell-Tower Custodian.

Repaint: lighter, neutral cool limestone-slate (the Coin finish is a dark green-grey slate under moss), chisel-grain on
matte rough stone, smooth polished wear on the high spots, verdigris patina (grey-teal, not moss green) that gathers in
crevices and runs in streaks under the bronze, and small muted bronze trims: horn and claw caps, two bands on each arm.

Accessory (one mesh, LowerTorso + UpperTorso): a bronze handbell hanging from a leather sash across the belly, and a rope
belt round the front of the waist ending in a knot with two tassel tails. Everything sits within 0.36 studs of the belly so
the carry pose, the wings and the BOUNDS_REACH rule are untouched.
"""

import math

import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
from finish_details import near
from finish_lib import fbm, mix, smooth, voronoi

OLD = [o for o, _ in fd.FINISHES["Gargoyle"]["anchors"]]
NEW = [
    "#454A52",  # violet-grey stone -> neutral cool slate
    "#51565E",
    "#595F66",
    "#383D44",
    "#656B72",
    "#72787E",
    "#4A4F57",
    "#22262B",
    "#797A78",
    "#6A6D6D",
    "#5C6165",
    "#82877F",
    "#8C6435",  # horn / claw bone -> muted bronze caps
    "#765530",
    "#5D8A7B",  # the default's green cap -> verdigris
    "#3F6B60",
]

BRONZE = "#A06C32"
VERDIGRIS = "#6BB09C"


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    ax = np.abs(x)
    nz = c.nrm[:, 2]
    horn = near(c, "#CCBBA7", 0.08, 0.05)
    cav = smooth(0.075 - c.lum, 0.0, 0.05)
    rgb = rgb * (1.0 - 0.26 * (1 - horn))[:, None]
    # chisel grain: fine anisotropic marks on the stone, plus broad tonal drift
    grain = fbm(c.W, 26.0, 2, 4, aniso=(1.0, 1.0, 0.35))
    rgb = mix(rgb, "#2F343A", smooth(grain, 0.55, 0.8) * 0.20 * (1 - horn))
    rgb = mix(rgb, "#A5ABAE", smooth(fbm(c.W, 5.0, 3, 8), 0.55, 0.8) * 0.16 * (1 - horn))
    # polished wear: the high spots of the old paint (its lit lumps) go smooth and a little paler
    wear = smooth(c.lum - 0.10, 0.0, 0.10) * smooth(fbm(c.W, 3.5, 3, 11), 0.35, 0.6) * (1 - horn)
    rgb = mix(rgb, "#C3C7C6", wear * 0.35)
    rough = rough + 0.08 * (1 - wear) - 0.30 * wear
    # bronze bands on the arms (elbow-ish and above the claws) with a verdigris run below each
    bands = np.zeros_like(x)
    runs = np.zeros_like(x)
    for zc in (1.85, 0.85):
        arm = smooth(ax - 1.15, 0.0, 0.1)
        band = arm * smooth(0.16 - np.abs(z - zc), 0.0, 0.03)
        bands += band
        below = arm * smooth(zc - z, 0.0, 0.03) * smooth(0.5 - (zc - z), 0.0, 0.25)
        streak = smooth(fbm(c.W, 22.0, 2, 13, aniso=(1.0, 1.0, 0.08)), 0.45, 0.7)
        runs += below * streak
    bands = np.clip(bands, 0, 1)
    runs = np.clip(runs, 0, 1)
    # verdigris: upward faces and crevices, plus the runs and a little around the bronze
    up = smooth(nz, 0.2, 0.75)
    m = fbm(c.W, 3.2, 4, 17)
    patina = np.clip(up * smooth(m, 0.45, 0.62) * 0.7 + cav * smooth(m, 0.42, 0.56) * 0.9 + runs * 0.8, 0, 1)
    patina = patina * (1 - horn * 0.6)
    rgb = mix(rgb, VERDIGRIS, patina * 0.9)
    rgb = mix(rgb, "#8DB5A5", patina * smooth(fbm(c.W, 12.0, 2, 5), 0.55, 0.8) * 0.35)
    rough = rough + 0.2 * patina
    rgb = mix(rgb, BRONZE, bands * 0.95)
    rough = rough - 0.55 * bands
    # the horn and claw caps are bronze: polished with a verdigris tide mark on their rough side
    rough = rough - 0.5 * horn
    rgb = mix(rgb, "#B58A4C", horn * smooth(c.lum - 0.35, 0.0, 0.2) * 0.35)
    # a thin streak of rain on the stone below the belly line
    rain = smooth(fbm(c.W, 9.0, 2, 6, aniso=(1.0, 1.0, 0.1)), 0.58, 0.78)
    rgb = mix(rgb, "#1E2328", rain * (1 - patina) * 0.22 * (1 - horn))
    return rgb, rough


# ---------------------------------------------------------------------------------------------------------------------
def lathe(acc, c, profile, sides, band, closed_top=True, sy=1.0):
    """Surface of revolution about the vertical axis through c. profile = [(radius, dz)] from the top down."""
    c = Vector(c)
    rings = []
    for r, dz in profile:
        rings.append([acc.bm.verts.new(c + Vector((math.cos(2 * math.pi * k / sides) * r, math.sin(2 * math.pi * k / sides) * r * sy, dz))) for k in range(sides)])
    faces = []
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(sides):
            j = (k + 1) % sides
            faces.append(acc.bm.faces.new((a[k], b[k], b[j], a[j])))
    if closed_top:
        faces.append(acc.bm.faces.new(rings[0][::-1]))
    acc._tag(faces, band)
    return rings


def build(acc, surf, rig):
    lift = 0.04

    def on_belly(px, pz, extra=0.0):
        p, n = surf.surf((px, -3.0, pz), (0, 1, 0), lift=lift + extra, back=0.0)
        return p, Vector(n)

    # ---- wide leather sash across the belly, upper right to lower left (ends tuck under the arms)
    n_pts = 7
    zhi, zlo = 2.80, 2.20
    left, right_ = [], []
    tang = Vector((-1.96, 0.0, zlo - zhi)).normalized()
    for k in range(n_pts):
        t = k / (n_pts - 1)
        px = 0.98 - 1.96 * t
        pz = zhi - (zhi - zlo) * t - 0.06 * math.sin(math.pi * t)
        p, n = on_belly(px, pz, -0.03)
        side = n.cross(tang).normalized() * 0.23
        left.append(p + side)
        right_.append(p - side)
    acc.quad_strip(left, right_, 1, thickness_dir=(0, -1, 0), thickness=0.09)

    # ---- big handbell hung from the sash (flattened front to back so it stays inside BOUNDS_REACH)
    s = 1.45
    sy = 0.52
    bx = 0.12
    zs = zhi - (zhi - zlo) * ((0.98 - bx) / 1.96) - 0.05
    lip_p, _ = on_belly(bx, zs - 0.60 * s, 0.0)
    bc = Vector((bx, max(lip_p.y - 0.10, -1.43), zs - 0.10 * s))
    profile = [(0.045 * s, 0.14 * s), (0.12 * s, 0.10 * s), (0.17 * s, 0.0), (0.21 * s, -0.12 * s), (0.255 * s, -0.26 * s), (0.30 * s, -0.38 * s), (0.335 * s, -0.46 * s)]
    lathe(acc, bc, profile, 8, 0, sy=sy)
    lathe(acc, bc, [(0.335 * s, -0.46 * s), (0.28 * s, -0.45 * s), (0.235 * s, -0.36 * s)], 8, 0, closed_top=False, sy=sy)
    acc.sphere(Vector((bc.x, bc.y, bc.z - 0.46 * s)), (0.12, 0.09, 0.12), 0, u=6, v=4)  # clapper
    hy = (bc.y + (lip_p.y + 0.1)) / 2 - 0.02
    acc.ring_prism(Vector((bx, hy, bc.z + 0.14 * s + 0.05)), (1, 0, 0), (0, 0, 1), (0, -1, 0), 0.17, 0.09, 0.09, 6, 0)

    # ---- bronze sash buckle following the sash direction
    bt = (0.98 + 0.62) / 1.96 * 0 + (0.98 - 0.72) / 1.96
    bz = zhi - (zhi - zlo) * bt - 0.06 * math.sin(math.pi * bt)
    bp, bn = on_belly(0.72, bz, 0.07)
    sd = tang
    sup = Vector((0, 1, 0)).cross(sd).normalized()
    acc.ring_prism(bp, sd, sup, (0, -1, 0), 0.27, 0.15, 0.10, 4, 0)

    # ---- rope belt: a front arc round the waist, knot at the left
    zr = 1.30
    path = []
    for k in range(9):
        px = -1.02 + 2.04 * k / 8
        p, n = on_belly(px, zr, 0.03)
        path.append(p)
    acc.tube(path, 0.11, 4, 2)
    kn, _ = on_belly(-0.50, zr, 0.10)
    acc.sphere(kn, (0.17, 0.14, 0.16), 2, u=6, v=4)

    # ---- ring of keys hanging from the knot: an iron ring and three chunky bronze keys
    ring_c = kn + Vector((0.0, -0.10, -0.34))
    acc.ring_prism(ring_c, (1, 0, 0), (0, 0, 1), (0, -1, 0), 0.32, 0.19, 0.11, 8, 3)
    for dx, ln in ((-0.30, 0.52), (0.0, 0.66), (0.30, 0.47)):
        top = ring_c + Vector((dx, -0.02, -0.12))
        bot = top + Vector((dx * 0.25, -0.02, -ln))
        acc.frustum(top, bot, 0.085, 0.085, 4, 0, caps=True)  # shaft
        acc.ring_prism(top + Vector((0, -0.01, 0.0)), (1, 0, 0), (0, 0, 1), (0, -1, 0), 0.20, 0.085, 0.09, 4, 0)  # bow
        acc.box(bot + Vector((dx * 0.0 + 0.08, 0.0, 0.10)), (0.22, 0.09, 0.13), 0)  # bit


SPEC = dict(
    display="Bell-Tower Custodian",
    accessory="Bronze handbell on a leather sash and a knotted rope belt",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("LowerTorso", "UpperTorso"),
    weight=lambda co: float(min(1.0, max(0.0, (2.75 - co.z) / 0.6))),
    bands=[
        ("bronze", "#4E3217", "#D9A85C", 0.26),
        ("leather", "#2A1B12", "#5E4430", 0.50),
        ("rope", "#6B5A3E", "#B7A27C", 0.88),
        ("iron", "#1E2124", "#575C60", 0.5),
    ],
    closeup_angle=20,
    closeup_dist=2.2,
)
