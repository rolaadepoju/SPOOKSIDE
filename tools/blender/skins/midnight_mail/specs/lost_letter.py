"""Midnight Mail, Ghost: Lost Letter (pass tier 20, premium track).

The ghost is a letter that never arrived: a warm writing-paper sheet ruled with faint blue lines, tea-ring stains, an airmail
bar border running down the tail, and on the back a postmark with cancellation lines and a scribbled, crossed-out address.
Accessory (budget 284 triangles: the default is 7,716): a wax-sealed envelope held against the chest, with two stamps on it
and a forwarding label pinned to the corner.

Different from the Coin finish Moonwash (moonlight ripples) and the premium Bottled Moonlight (night-blue sheet, moon-bottle
lantern on a cord): warm paper, a letter in hand.
"""

import math

import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
import palette as P
from finish_lib import fbm, mix, smooth, voronoi

OLD = [o for o, _ in fd.FINISHES["Ghost"]["anchors"]]
NEW = [
    "#EFE5CA",  # lit sheet: writing paper
    "#E0D5B6",
    "#C4B793",
    "#A89A74",
    "#8A7C5C",
    "#76694E",
    "#4A402F",
]


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    H = c.H
    front = smooth(-c.nrm[:, 1], 0.0, 0.4)
    back = smooth(c.nrm[:, 1], 0.0, 0.4)
    rough = rough + 0.10  # matte paper, not the glassy sheet
    # faint ruled lines over the upper body (writing paper), margin rule down the left
    rule_p = z / 0.20
    rule = smooth(0.06 - np.abs(rule_p - np.round(rule_p)), 0.0, 0.04) * smooth(H - 0.30, 0.0, 0.08) * smooth(0.93 - H, 0.0, 0.05)
    rgb = mix(rgb, "#7C8CAA", rule * 0.26)
    # tea ring stains
    f1, f2, rid = voronoi(c.W, 1.5, seed=7)
    ring = smooth(0.020 - np.abs(f1 - 0.26), 0.0, 0.02) * (rid > 0.62) * smooth(fbm(c.W, 5.0, 2, 3), 0.4, 0.6)
    inside = smooth(0.26 - f1, 0.0, 0.14) * (rid > 0.62) * smooth(fbm(c.W, 3.0, 2, 4), 0.4, 0.6)
    rgb = mix(rgb, "#9A7B52", inside * 0.16)
    rgb = mix(rgb, "#6A4E32", ring * 0.5)
    # airmail bars down the tail (diagonal world stripes), edged with cream lines
    tail = smooth(0.30 - H, 0.0, 0.05) * smooth(H - 0.03, 0.0, 0.02)
    t = ((x * 0.8 + y * 0.6 + z * 2.6) * 1.9) % 1.0
    blue = smooth(0.26 - np.abs(t - 0.12), 0.0, 0.03)
    red = smooth(0.26 - np.abs(t - 0.62), 0.0, 0.03)
    cream = np.clip(1.0 - blue - red, 0, 1)
    rgb = mix(rgb, P.BLUE, blue * tail * 0.92)
    rgb = mix(rgb, P.OXBLOOD, red * tail * 0.92)
    rgb = mix(rgb, P.PARCHMENT, cream * tail * 0.5)
    edge = smooth(0.012 - np.abs(H - 0.30), 0.0, 0.006)
    rgb = mix(rgb, P.PARCHMENT, edge * 0.9)
    # back: a postmark with cancellation lines, and a scribbled, struck-out address
    rgb, rough = P.postmark(c, rgb, rough, 0.35, 3.95, 0.34, side=1.0, amt=0.85, lines=True)
    for k, (zl, half) in enumerate(((3.05, 0.52), (2.88, 0.40), (2.71, 0.47), (2.54, 0.28))):
        wob = 0.015 * np.sin(x * 21.0 + k * 2.1)
        ln = smooth(0.011 - np.abs(z - zl - wob), 0.0, 0.006) * smooth(half - np.abs(x + 0.05 + 0.05 * k), 0.0, 0.015)
        rgb = mix(rgb, P.INK, ln * back * 0.8)
    strike = smooth(0.012 - np.abs(z - 2.96 - (x + 0.05) * 0.5), 0.0, 0.006) * smooth(0.62 - np.abs(x + 0.05), 0.0, 0.02)
    rgb = mix(rgb, P.OXBLOOD, strike * back * 0.85)
    return rgb, rough


def build(acc, surf, rig):
    up = Vector((0, 0, 1))
    p, n = surf.surf((0.05, -8.0, 1.80), (0, 1, 0), lift=0.22, back=0.0)
    n = Vector(n)
    right = Vector((1, 0, 0))
    upv = (up - n * n.dot(up)).normalized()
    right = upv.cross(n).normalized() * -1.0
    right = (right - n * right.dot(n)).normalized()
    ctr = p + n * 0.06
    tilt = (upv * 0.97 + right * 0.24).normalized()
    ex = (right - tilt * right.dot(tilt)).normalized()
    ez = tilt
    basis = (ex, n, ez)
    # envelope: body, flap (a triangle prism pointing down), seal, stamps
    acc.box(ctr, (1.5, 0.07, 1.0), 0, basis=basis)  # paper envelope
    hw, hh = 0.75, 0.50
    base_l = ctr + ex * (-hw) + ez * hh + n * 0.06
    base_r = ctr + ex * hw + ez * hh + n * 0.06
    tip = ctr + ez * 0.02 + n * 0.06
    acc.poly_prism([base_l, tip, base_r], n, 0.025, 1)  # flap (slightly darker paper)
    acc.disc(tip + n * 0.10, ex, ez, n, 0.24, 8, 2, depth=0.09)  # wax seal
    acc.disc(tip + n * 0.11, ex, ez, n, 0.11, 6, 4)  # brass pressed centre
    # two stamps on the top right corner
    for k, (ox, oz) in enumerate(((0.33, 0.34), (0.18, 0.31))):
        c0 = ctr + ex * (hw - 0.20 - 0.26 * k) + ez * (hh + 0.0 - 0.09) + n * 0.04
        acc.box(c0, (0.26, 0.014, 0.30), 3 if k == 0 else 4, basis=basis)
    # forwarding label pinned to the lower left corner
    acc.box(ctr - ex * 0.38 - ez * 0.34 + n * 0.04, (0.55, 0.02, 0.24), 3, basis=basis)
    acc.box(ctr - ex * 0.38 - ez * 0.34 + n * 0.05, (0.42, 0.012, 0.035), 5, basis=basis)
    # a twine loop from the envelope's top up toward the shoulder, so it looks held, not floating
    pins = [ctr + ez * (hh + 0.02) + ex * 0.1 + n * 0.02, ctr + ez * (hh + 0.4) + ex * 0.28 + n * 0.0]
    acc.tube(pins, 0.025, 3, 5)


SPEC = dict(
    display="Lost Letter",
    accessory="Wax-sealed envelope with stamps and forwarding label held against the chest",
    monster="Ghost",
    stem="SS_Mm_Skin_Lost_Letter",
    tex_sub="pass",
    acc_name="SS_Mm_Skin_Lost_Letter_Accessory",
    acc_mat="M_Ghost_MM_LostLetter_Accessory",
    body_mat="M_Ghost_MM_LostLetter_Body",
    report="pass_lost_letter_report.json",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("UpperTorso", "Head"),
    weight=lambda co: float(1.0 - min(1.0, max(0.0, (co.z - 2.7) / 0.6))),
    bands=[
        ("paper", "#C4B793", "#F2E9CE", 0.86),
        ("flap", "#A89A74", "#DCD0B0", 0.86),
        ("wax", "#4A2428", "#8A4A50", 0.40),
        ("stamp_blue", "#2F4670", "#6A84B4", 0.7),
        ("stamp_brass", "#6C5230", "#D3B576", 0.30),
        ("ink_twine", "#26212C", "#6A5C46", 0.8),
    ],
    closeup_angle=15,
    closeup_dist=2.8,
)
