"""Midnight Mail, Mummy: Airmail (pass tier 26, premium track).

The bandages ARE the airmail tape: parchment-cream wraps with muted airmail-blue wrap bands edged in oxblood, a cream hood
with a blue-and-oxblood dashed border, the chest medallion turned into a wax seal. Accessory (budget 1,584 triangles: the
default is 6,416): a courier strap across the chest with a brass AIR MAIL badge, and a folded paper aeroplane tucked behind it.

Different from the Coin finish Tea-Stained Linen (tea-dyed bands) and the premium Midnight Bellhop (indigo linen, gilt braid,
stand collar, buttons): cream and airmail blue, a strap and a paper plane.
"""

import math

import numpy as np
from mathutils import Vector

import palette as P
from finish_details import near
from finish_lib import fbm, mix, smooth
from premium_lib import catmull

OLD = [
    "#FEEAAF", "#EFD4A0", "#DDC290", "#C8AE7F", "#B49D76", "#9D8E71",  # pale wraps, hood, eye patch
    "#DCB471", "#D4AA66", "#EEBB6B", "#FCC875", "#C9A061", "#BB955A", "#AE8A54",  # body linen
    "#9C7D4E", "#87623C", "#8A714A", "#6A5135", "#46362A", "#1F1913",
    "#2E8480", "#226965", "#211229",
]
NEW = [
    "#EAE0C4", "#DDD2B2", "#CCC1A0", "#B9AE8E", "#A39A7C", "#8C8570",  # parchment hood, headcloth, pale wraps
    "#D8CAA6", "#CFC09A", "#E2D5B0", "#EDE1BC", "#C1B28E", "#B4A581", "#A49676",  # cream linen
    "#8E8062", "#7A6D52", "#7E7258", "#60563F", "#3F392D", "#1B1813",
    "#70343C", "#4E2428", "#10101A",  # chest medallion -> wax seal
]


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    wv = fbm(c.W, freq=46.0, octaves=2, seed=3, aniso=(1.0, 1.0, 0.35))
    rgb = rgb * (0.88 + 0.12 * wv[:, None])
    # airmail wrap bands: blue bands round the limbs and torso, a thin oxblood line at each band edge
    wob = fbm(c.W, 2.5, 2, 5) * 2.4
    phase = z * np.pi * 4.2 + wob
    bands = 0.5 + 0.5 * np.sin(phase)
    body = 1.0 - smooth((rgb * np.array([0.2126, 0.7152, 0.0722])).sum(1), 0.52, 0.66) * 0.0  # all linen, hood handled below
    hood = smooth(c.H, 0.775, 0.80)
    kband = np.floor(phase / (2 * np.pi)) % 3  # only every third wrap is an airmail-bar wrap; the rest stay cream
    zone = smooth(bands, 0.5, 0.62) * (kband == 0) * (1.0 - hood)
    blue = zone
    edge = smooth(0.04 - np.abs(bands - 0.56), 0.0, 0.03) * (kband == 0) * (1.0 - hood)
    rgb, rough = P.airmail_band(c, rgb, rough, zone, 0.0, density=20.0, slant=5.0)
    rgb = mix(rgb, P.OXBLOOD, edge * 0.5)
    fray = smooth(fbm(c.W, 14.0, 2, 3, aniso=(1.0, 1.0, 0.25)), 0.45, 0.7)
    rgb = mix(rgb, "#F1E8CC", smooth(0.06 - np.abs(bands - 0.50), 0.0, 0.05) * fray * 0.6 * (1.0 - hood))
    rough = rough + 0.10 * blue
    # hood border: dashed airmail blue / oxblood just under the crown line
    ax = np.abs(c.nrm).argmax(axis=1)
    along = np.where(ax == 0, y, x)
    line = smooth(0.016 - np.abs(c.H - 0.835), 0.0, 0.010) * smooth(c.H, 0.78, 0.80)
    dash = (np.sin(along * 2 * np.pi / 0.22) > 0.0).astype(float)
    rgb = mix(rgb, P.BLUE, np.clip(line, 0, 1) * dash * 0.95)
    rgb = mix(rgb, P.OXBLOOD, np.clip(line, 0, 1) * (1.0 - dash) * 0.95)
    # a postmark on the back, between the shoulder blades
    rgb, rough = P.postmark(c, rgb, rough, 0.0, 3.2, 0.42, side=1.0, amt=0.7, lines=False, color=P.INK)
    return rgb, rough


def build(acc, surf, rig):
    up = Vector((0, 0, 1))
    # courier strap across the chest, right shoulder to left hip (screen left to right from the front)
    pts = []
    for t in range(0, 8):
        k = t / 7.0
        p, n = surf.surf((0.95 - 1.55 * k, -8.0, 3.85 - 1.25 * k), (0, 1, 0), lift=0.05, back=0.0)
        pts.append(p)
    path = catmull(pts, 2)
    acc.tube(path, 0.13, 4, 0)
    mid = path[len(path) // 2]
    mn = Vector((0, -1, 0))
    acc.disc(mid + mn * 0.12, Vector((1, 0, 0)), up, mn, 0.32, 8, 1, depth=0.08)  # brass badge
    acc.disc(mid + mn * 0.13, Vector((1, 0, 0)), up, mn, 0.18, 6, 2)  # blue enamel centre
    # folded paper aeroplane tucked behind the strap, nose up and to the right of the badge
    p, n = surf.surf((1.0, -8.0, 3.45), (0, 1, 0), lift=0.05, back=0.0)
    n = Vector(n)
    u0 = (up - n * n.dot(up)).normalized()
    r0 = u0.cross(n).normalized() * -1.0
    a = math.radians(40)  # nose up and out, towards the shoulder
    u = u0 * math.cos(a) + r0 * math.sin(a)
    r = r0 * math.cos(a) - u0 * math.sin(a)
    c0 = p
    nose = c0 + u * 0.62
    tail = c0 - u * 0.5
    wl = c0 - u * 0.4 - r * 0.58
    wr = c0 - u * 0.4 + r * 0.58
    acc.poly_prism([nose, wl, tail], n, 0.025, 3)  # left wing (paper)
    acc.poly_prism([nose, tail, wr], n, 0.025, 3)  # right wing
    acc.poly_prism([nose, tail, tail + n * 0.10], r, 0.03, 4)  # keel fold (blue)


SPEC = dict(
    display="Airmail",
    accessory="Courier strap with brass AIR MAIL badge and a folded paper aeroplane",
    monster="Mummy",
    stem="SS_Mm_Skin_Airmail",
    tex_sub="pass",
    acc_name="SS_Mm_Skin_Airmail_Accessory",
    acc_mat="M_Mummy_MM_Airmail_Accessory",
    body_mat="M_Mummy_MM_Airmail_Body",
    report="pass_airmail_report.json",
    anchors=list(zip(OLD, NEW)),
    sigma=0.07,
    details=details,
    build=build,
    bones=("UpperTorso", "Head"),
    weight=lambda co: 0.0 if co.z >= 4.3 else 1.0,
    bands=[
        ("strap", "#2E3D63", "#5A78AA", 0.80),
        ("brass", "#6A5230", "#D2B574", 0.34),
        ("enamel", "#2F4670", "#6A84B4", 0.5),
        ("paper", "#BDB293", "#F2EAD2", 0.86),
        ("fold", "#364A74", "#7C94C0", 0.8),
    ],
    closeup_angle=15,
    closeup_dist=3.0,
)
