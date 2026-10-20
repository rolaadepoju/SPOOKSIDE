"""Midnight Mail, Werewolf: Night Courier (pass tier 30, the final premium reward).

The wolf on the late round: dark umber fur, a postal-navy canvas harness with brass studs, a parchment chest carrying a
perforated postage stamp, a peaked courier cap with a brass badge between the ears, a mail bandolier across the chest and a
leather satchel with a letter at the hip. Budget: the default is 7,950 triangles (body 7,510 + eyes 440); like the premium
Moonlit Inspector, ONLY inside this template the Eyes mesh is replaced by its 120-triangle decimated copy (same UVs, vertex
group and texture; default blend and template untouched; body mesh hash unchanged).

Different from the Coin finish Rainwalker (wet slate fur) and the premium Moonlit Inspector (cool wolf grey, plum cape, top
hat, magnifier): warm dark fur, navy canvas, a cap and a mail bag instead of a cape.
"""

import math

import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
import palette as P
from finish_details import near
from finish_lib import fbm, mix, smooth
from premium_lib import catmull
from werewolf import EYE_TARGET_TRIS, post  # noqa: F401  (the premium template's eye decimation, reused)

OLD = [o for o, _ in fd.FINISHES["Werewolf"]["anchors"]]
NEW = [
    "#3A2A1E",  # fur: dark umber
    "#4A3626",
    "#22180F",
    "#0F0A07",
    "#8D8270",  # muzzle
    "#D8CAA8",  # pale chest stays the brightest large value (parchment)
    "#2B3652",  # rag belt / patches -> postal navy canvas
    "#4A5A80",
    "#1C2338",
    "#6E5030",  # leather -> kraft leather
    "#3E232B",  # gum, small
    "#51303A",
]


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    nz = c.nrm[:, 2]
    pale = near(c, "#CCB99C", 0.09, 0.05)
    canvas = np.maximum.reduce([near(c, "#44434E", 0.045, 0.03), near(c, "#716E79", 0.045, 0.03), near(c, "#3E3C44", 0.045, 0.03)])
    # warm moonlit guard hairs on upward fur, matte canvas weave on the harness, brass studs along it
    tips = fbm(c.W, freq=20.0, octaves=2, seed=6, aniso=(1.0, 1.0, 0.07))
    guard = smooth(tips, 0.62, 0.74) * smooth(nz, -0.1, 0.6)
    rgb = mix(rgb, "#8A735A", guard * 0.16 * (1 - pale))
    weave = 0.5 + 0.5 * np.sin(x * 140.0) * np.sin(z * 140.0)
    rgb = mix(rgb, "#10162A", smooth(weave, 0.55, 0.9) * canvas * 0.35)
    rough = rough + 0.25 * canvas
    f1, f2, rid = fl.voronoi(c.W, 7.0, seed=14)
    stud = smooth(0.032 - f1, 0.0, 0.012) * smooth(canvas, 0.6, 0.9) * (rid > 0.45)
    rgb = mix(rgb, P.BRASS, stud * 0.9)
    rough = rough - 0.45 * stud
    # a perforated postage stamp on the pale chest, right of centre; a faint postmark crossing it
    rgb, rough = P.stamp(c, rgb, rough, 0.50, 3.05, 0.52, 0.64, frame=P.BLUE, mark=P.OXBLOOD, side=-1.0)
    rgb, rough = P.postmark(c, rgb, rough, 0.36, 3.05, 0.34, side=-1.0, amt=0.55, lines=False, color=P.INK)
    return rgb, rough


def build(acc, surf, rig):
    up = Vector((0, 0, 1))
    # ---- peaked courier cap seated on the crown between the ears
    loc, _ = surf.hit((0.0, 0.40, 9.0), (0, 0, -1))
    base = Vector((0.0, 0.12, 5.2))
    U = Vector((0.0, -0.18, 1.0)).normalized()
    R = Vector((1, 0, 0))
    Y = U.cross(R).normalized()
    top = base + U * 0.50
    acc.frustum(base, top, 0.56, 0.50, 8, 0)  # navy crown
    acc.frustum(base + U * 0.04, base + U * 0.17, 0.575, 0.575, 8, 1, caps=False)  # band
    acc.disc(top + U * 0.005, R, Y, U, 0.50, 8, 0)
    # visor: a trapezoid plate, slightly tipped down at the front (-Y)
    v0 = base + U * 0.06
    pts = [v0 + R * -0.44 + Y * -0.48, v0 + R * 0.44 + Y * -0.48, v0 + R * 0.30 + Y * -0.56 + U * 0.04, v0 + R * -0.30 + Y * -0.56 + U * 0.04]
    acc.poly_prism(pts, U, 0.05, 0)
    # brass badge on the band, front
    bc = base + U * 0.115 + Y * -0.57
    acc.disc(bc, R, U, -Y, 0.16, 6, 2, depth=0.05)
    # ---- mail bandolier: a strap over the left shoulder down to the right hip across the chest
    pts = []
    for t in range(0, 9):
        k = t / 8.0
        px = 0.78 - 1.50 * k
        pz = 4.05 - 1.75 * k
        p, n = surf.surf((px, -8.0, pz), (0, 1, 0), lift=0.07, back=0.0)
        pts.append(p)
    path = catmull(pts, 2)
    acc.tube(path, 0.11, 4, 3)
    # brass buckle where the strap crosses the chest
    mid = path[len(path) // 2]
    acc.box(mid, (0.24, 0.07, 0.24), 2, basis=(Vector((1, 0, 0)), Vector((0, -1, 0)), up))
    # ---- satchel at the right hip, flap, clasp and a letter
    hip = path[-1]
    q, m = surf.surf((-8.0, 0.0, 2.15), (1, 0, 0), lift=0.0, back=0.0)
    m = Vector(m)
    ux = Vector((0, 1, 0))
    ux = (ux - m * m.dot(ux)).normalized()
    uz = ux.cross(m).normalized()
    if uz.z < 0:
        uz = -uz
        ux = -ux
    basis = (ux, m, uz)
    ctr = q + m * 0.30
    acc.box(ctr, (1.0, 0.5, 0.86), 4, basis=basis)  # leather body
    acc.box(ctr + uz * 0.34 + m * 0.03, (1.06, 0.54, 0.30), 4, basis=basis, taper=0.96)  # flap
    acc.box(ctr + uz * 0.18 + m * 0.29, (0.2, 0.08, 0.2), 2, basis=basis)  # brass clasp
    tilt = (uz * 0.9 + ux * 0.43).normalized()
    acc.box(ctr + uz * 0.46 - ux * 0.05 + tilt * 0.2, (0.6, 0.05, 0.62), 5, basis=(ux, m, tilt))  # letter


def weight(co):
    """Weight of UpperTorso (bones[0]); Head owns only the cap."""
    return 0.0 if co.z >= 4.9 else 1.0


SPEC = dict(
    display="Night Courier",
    accessory="Peaked courier cap with brass badge, mail bandolier with buckle, leather satchel with a letter",
    monster="Werewolf",
    stem="SS_Mm_Skin_Night_Courier",
    tex_sub="pass",
    acc_name="SS_Mm_Skin_Night_Courier_Accessory",
    acc_mat="M_Werewolf_MM_NightCourier_Accessory",
    body_mat="M_Werewolf_MM_NightCourier_Body",
    report="pass_night_courier_report.json",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    post=post,
    bones=("UpperTorso", "Head"),
    weight=weight,
    bands=[
        ("navy", "#141B30", "#34436C", 0.78),
        ("band", "#2E2218", "#5A4630", 0.80),
        ("brass", "#6A5230", "#D2B574", 0.34),
        ("strap", "#1C2338", "#2F3A5C", 0.80),
        ("leather", "#4A3520", "#8A6A42", 0.74),
        ("paper", "#B9AE92", "#F0E7CD", 0.85),
    ],
    closeup_angle=-20,
    closeup_dist=2.6,
)
