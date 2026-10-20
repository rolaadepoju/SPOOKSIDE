"""Midnight Mail, Witch: Dead Letter Clerk (pass tier 1, premium track).

A clerk of the Dead Letter Office: the robe is dead-letter slate with an airmail-bar hem border and an addressed label
stitched to the front, the hat is a kraft-paper cone with a twine band and a postmark. Accessory (203 triangle budget: the
default is 7,797): a twine-and-leather belt around the waist, a mail satchel on the right hip with an envelope poking out,
and a brass buckle holding a wax seal at the front.

Different from the Coin finish Tea & Ink (ink robe, tea hat) and the premium Candlewick Archivist (moss ledger robe,
wax-dripped hat, ledger on the LEFT hip): slate-lilac robe with airmail trim, kraft hat, satchel on the RIGHT hip.
"""

import math

import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
import palette as P
from finish_lib import fbm, mix, smooth

OLD = [o for o, _ in fd.FINISHES["Witch"]["anchors"]]
NEW = [
    "#A08C5E",  # plum trim -> twine
    "#7D6C46",
    "#A89460",
    "#5E6580",  # teal robe -> dead-letter slate
    "#4D5470",
    "#3A4058",
    "#6A7189",
    "#2B3047",
    "#1E2236",
    "#8A7C55",  # small green trim -> twine
    "#DDD0AE",  # cream (skin, band) stays the brightest large value, now envelope paper
    "#ABA085",
]


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    H = c.H
    cloth = smooth(0.52 - c.lum**0.45, 0.0, 0.2)
    robe = smooth(0.50 - H, 0.0, 0.04) * cloth
    hat = smooth(H - 0.51, 0.0, 0.03) * cloth
    front = smooth(-c.nrm[:, 1], 0.0, 0.4)
    # kraft-paper hat: brown wrap with creases and a few darker folds, matte
    rgb = P.tint(c, rgb, "#85603A", hat * 0.96)
    crease = smooth(fbm(c.W, 11.0, 3, 5, aniso=(1.0, 1.0, 0.25)), 0.58, 0.72)
    rgb = mix(rgb, P.KRAFT_DARK, crease * hat * 0.45)
    rough = rough + 0.12 * hat
    # postmark and cancellation lines on the hat cone, and a second faint one around the side
    rgb, rough = P.postmark(c, rgb, rough, 0.0, 4.9, 0.24, side=-1.0, amt=0.95, lines=False)
    # airmail bar border around the hem
    hem = smooth(0.078 - H, 0.0, 0.006) * smooth(H - 0.012, 0.0, 0.006) * robe
    rgb, rough = P.airmail_band(c, rgb, rough, hem, 0.0, density=22.0, slant=3.0)
    edge = smooth(0.0095 - np.abs(H - 0.086), 0.0, 0.004) * robe
    rgb = mix(rgb, P.PARCHMENT, edge * 0.9)
    # addressed label stitched to the front: parchment rectangle, ruled address lines, stitches around it
    lab = smooth(0.34 - np.abs(x + 0.20), 0.0, 0.015) * smooth(0.30 - np.abs(z - 1.62), 0.0, 0.015) * front * robe
    rgb = mix(rgb, P.PARCHMENT, lab * 0.95)
    for zl, half in ((1.77, 0.26), (1.64, 0.24), (1.51, 0.15)):
        ln = smooth(0.012 - np.abs(z - zl), 0.0, 0.006) * smooth(half - np.abs(x + 0.20 + (half - 0.26)), 0.0, 0.01)
        rgb = mix(rgb, P.INK, ln * lab * 0.8)
    stitch = smooth(0.012 - np.abs(np.abs(z - 1.62) - 0.33), 0.0, 0.005) * (((x * 22.0) % 1.0) < 0.55) * smooth(0.36 - np.abs(x + 0.2), 0.0, 0.01)
    stitch += smooth(0.012 - np.abs(np.abs(x + 0.2) - 0.37), 0.0, 0.005) * (((z * 22.0) % 1.0) < 0.55) * smooth(0.33 - np.abs(z - 1.62), 0.0, 0.01)
    rgb = mix(rgb, P.TWINE, np.clip(stitch, 0, 1) * front * robe * 0.85)
    rgb, rough = P.postmark(c, rgb, rough, 0.55, 1.2, 0.30, side=-1.0, amt=0.9, lines=True)
    # felt nap on the robe
    rough = rough - 0.04 * robe + 0.10 * lab
    return rgb, rough


def ring_pt(surf, phi_deg, z, lift):
    phi = math.radians(phi_deg)
    d = Vector((math.sin(phi), -math.cos(phi), 0.0))
    # cast from inside the robe, outward: the first hit is the robe wall, never a hand
    loc, nrm = surf.hit(Vector((0.0, 0.25, z)), d)
    return loc + Vector(nrm) * lift, Vector(nrm)


def build(acc, surf, rig):
    z0 = 1.92
    # belt: a strip around the waist (front 300 degrees), twine
    phis = [-150 + 12.5 * k for k in range(25)]
    L, R = [], []
    for ph in phis:
        p, n = ring_pt(surf, ph, z0, 0.06)
        L.append(p + Vector((0, 0, 0.085)))
        R.append(p - Vector((0, 0, 0.085)))
    acc.quad_strip(R, L, 0)
    # satchel on the right hip, towards the back (the casting hand covers the flank from the front)
    q, m = ring_pt(surf, -125, z0 - 0.38, 0.0)
    m = Vector(m)
    uy = m
    ux = Vector((0, 1, 0))
    ux = (ux - m * m.dot(ux)).normalized()
    uz = ux.cross(uy).normalized()
    if uz.z < 0:
        uz = -uz
        ux = -ux
    basis = (ux, uy, uz)
    ctr = q + m * 0.19
    acc.box(ctr, (0.66, 0.30, 0.56), 0, basis=basis)  # kraft leather body
    acc.box(ctr + uz * 0.22 + m * 0.03, (0.70, 0.34, 0.20), 0, basis=basis, taper=0.96)  # flap
    acc.box(ctr + uz * 0.11 + m * 0.19, (0.14, 0.06, 0.12), 1, basis=basis)  # brass clasp
    # envelope poking out of the top, tilted
    env_b = ctr + uz * 0.30 - ux * 0.08
    tilt = (uz * 0.92 + ux * 0.38).normalized()
    ex = ux
    ey = m
    ez = tilt
    acc.box(env_b + tilt * 0.20, (0.40, 0.04, 0.46), 3, basis=(ex, ey, ez))
    # front buckle with a wax seal
    pf, nf = ring_pt(surf, 0, z0, 0.05)
    right = Vector((1, 0, 0))
    up = Vector((0, 0, 1))
    acc.box(pf, (0.46, 0.07, 0.34), 1, basis=(right, nf, up))
    acc.disc(pf + nf * 0.07, right, up, nf, 0.24, 8, 2, depth=0.08)  # wax seal
    acc.disc(pf + nf * 0.09, right, up, nf, 0.12, 8, 1)  # brass stamp face


SPEC = dict(
    display="Dead Letter Clerk",
    accessory="Twine belt, kraft mail satchel with envelope, brass buckle with wax seal",
    monster="Witch",
    stem="SS_Mm_Skin_Dead_Letter_Clerk",
    tex_sub="pass",
    acc_name="SS_Mm_Skin_Dead_Letter_Clerk_Accessory",
    acc_mat="M_Witch_MM_DeadLetterClerk_Accessory",
    body_mat="M_Witch_MM_DeadLetterClerk_Body",
    report="pass_dead_letter_clerk_report.json",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("UpperTorso", "LowerTorso"),
    weight=lambda co: float(min(1.0, max(0.0, (co.z - 2.75) / 0.5))),
    bands=[
        ("kraft", "#4E3A26", "#A98756", 0.78),
        ("brass", "#6C5230", "#D3B576", 0.30),
        ("wax", "#4A2428", "#8A4A50", 0.40),
        ("paper", "#B9AE92", "#EFE6CC", 0.85),
        ("twine", "#7A6A44", "#C2AC78", 0.88),
    ],
    closeup_angle=-60,
    closeup_dist=3.0,
)
