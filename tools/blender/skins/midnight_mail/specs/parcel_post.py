"""Midnight Mail, Skeleton: Parcel Post (pass tier 10, premium track).

The skeleton IS the parcel: warm paper-white bone, the rib shelf wrapped in kraft paper with twine crossed over it, airmail
tape wound round the elbows and knees. Accessory (budget 770 triangles: the default is 7,230): a twine-bound kraft parcel on
the back (strapped over both shoulders, address label on the lid) and a brass-eyeleted shipping tag hanging at the chest on
a twine loop.

Different from the Coin finish Aged Ivory (yellowed ivory, kintsugi seams) and the premium Crooked Clockwork Curator (cool
ivory, wine waistcoat, brass gear monocle and pocket watch): kraft and airmail trim, a pack on the BACK.
"""

import math

import numpy as np
from mathutils import Vector
from premium_lib import catmull

import finish_defs as fd
import finish_lib as fl
import palette as P
from finish_lib import fbm, mix, smooth

OLD = [o for o, _ in fd.FINISHES["Skeleton"]["anchors"]]
NEW = [
    "#E4DAC0",  # lit bone: warm paper white
    "#D3C8AB",
    "#BBAF90",
    "#9E9273",
    "#7E7358",
    "#8B7F63",
    "#15110F",  # sockets and gaps: soot
]


def _band(d, w, soft=0.02):
    return smooth(w - np.abs(d), 0.0, soft)


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    ax = np.abs(x)
    cav = smooth(0.42 - c.lum, 0.0, 0.30)
    rgb = mix(rgb, "#26201A", np.clip(cav, 0, 1) * 0.55)
    rough = rough + 0.14
    front = smooth(-c.nrm[:, 1], -0.1, 0.5)
    # kraft-paper wrap round the ribcage: a band all the way round (front and back) between the collar and the waist
    torso = smooth(1.15 - ax, 0.0, 0.08) * smooth(z - 3.10, 0.0, 0.05) * smooth(3.92 - z, 0.0, 0.05)
    rgb = P.tint(c, rgb, "#8B6A44", torso * 0.96, lo=0.7, hi=1.3, ref=0.35)
    fold = smooth(fbm(c.W, 9.0, 3, 4, aniso=(1.0, 1.0, 0.3)), 0.55, 0.72)
    rgb = mix(rgb, P.KRAFT_DARK, fold * torso * 0.4)
    rough = rough + (0.82 - 0.55) * torso
    # paper edge lines top and bottom
    edge = (_band(z - 3.10, 0.018, 0.012) + _band(z - 3.90, 0.018, 0.012)) * smooth(1.1 - ax, 0.0, 0.05)
    rgb = mix(rgb, P.PARCH_DARK, np.clip(edge, 0, 1) * 0.8)
    # twine X over the front of the wrap, and a twine ring round the middle
    d1 = np.abs((x + (z - 3.5) * 0.62))
    d2 = np.abs((x - (z - 3.5) * 0.62))
    cross = np.maximum(smooth(0.030 - d1, 0.0, 0.012), smooth(0.030 - d2, 0.0, 0.012)) * torso * front
    rgb = mix(rgb, P.TWINE, cross * 0.95)
    ring = _band(z - 3.5, 0.026, 0.01) * torso
    rgb = mix(rgb, P.TWINE, ring * 0.9)
    # a postmark stamped on the front of the wrap
    rgb, rough = P.postmark(c, rgb, rough, -0.52, 3.50, 0.27, side=-1.0, amt=0.85, lines=False)
    # airmail tape wound round the elbows and knees
    centers = []
    for sx in (-1.0, 1.0):
        centers += [(sx * 1.47, 2.50, 0.30), (sx * 0.5, 1.27, 0.34)]
    for cx, cz, rr in centers:
        lat = smooth(rr - np.abs(x - cx), 0.0, 0.05)
        zone = lat * _band(z - cz, 0.15, 0.02)
        ang = np.arctan2(y, x - cx)
        rgb, rough = P.airmail_band(c, rgb, rough, zone, 0.0, density=18.0, slant=0.0, ang=ang)
        tape_edge = lat * (_band(z - (cz + 0.16), 0.014, 0.008) + _band(z - (cz - 0.16), 0.014, 0.008))
        rgb = mix(rgb, P.PARCHMENT, np.clip(tape_edge, 0, 1) * 0.9)
    return rgb, rough


def weight(co):
    return 0.0  # everything rides UpperTorso: the pack, its straps and the tag hang from the ribcage


def build(acc, surf, rig):
    # ---- the parcel on the back (kraft box, twine bands, label)
    up = Vector((0, 0, 1))
    hit, nb = surf.surf((0.0, 8.0, 3.45), (0, -1, 0), lift=0.0, back=0.0)
    back_y = hit.y
    bx = Vector((1, 0, 0))
    by = Vector((0, 1, 0))
    bz = up
    centre = Vector((0.0, back_y + 0.62, 3.45))
    acc.box(centre, (1.55, 0.95, 1.50), 0, basis=(bx, by, bz))  # kraft box
    acc.box(centre + bz * 0.76, (1.62, 1.02, 0.07), 1, basis=(bx, by, bz))  # lid lip
    for sx in (-0.38, 0.38):  # twine bands, vertical, over the lid and down the front/back faces
        acc.box(centre + bx * sx, (0.07, 1.00, 1.58), 2, basis=(bx, by, bz))
    acc.box(centre + bz * 0.10, (1.62, 1.00, 0.07), 2, basis=(bx, by, bz))  # twine band, horizontal
    # bow on the lid
    acc.box(centre + bz * 0.82 + bx * 0.12, (0.22, 0.12, 0.10), 2, basis=(bx, by, bz))
    acc.box(centre + bz * 0.82 - bx * 0.12, (0.22, 0.12, 0.10), 2, basis=(bx, by, bz))
    # address label on the back face of the parcel
    acc.box(centre + by * 0.49 + bz * -0.2 + bx * 0.1, (0.56, 0.03, 0.36), 3, basis=(bx, by, bz))
    acc.box(centre + by * 0.51 + bz * -0.2 + bx * 0.10, (0.40, 0.02, 0.05), 4, basis=(bx, by, bz))  # address line
    # ---- shoulder straps: from the parcel's top corners over the shoulders and down the front of the ribcage
    for sx in (-0.5, 0.5):
        sg = 1.0 if sx > 0 else -1.0
        start = Vector((sg * 0.62, back_y + 0.45, 4.2))
        top, _ = surf.surf((sg * 1.22, 0.0, 10.0), (0, 0, -1), lift=0.08, back=0.0)
        mid_back, _ = surf.surf((sg * 1.05, 8.0, 4.0), (0, -1, 0), lift=0.08, back=0.0)
        front, _ = surf.surf((sg * 1.08, -8.0, 3.7), (0, 1, 0), lift=0.08, back=0.0)
        low, _ = surf.surf((sg * 0.98, -8.0, 3.25), (0, 1, 0), lift=0.08, back=0.0)
        acc.tube(catmull([start, mid_back, top, front, low], 2), 0.07, 4, 2)
    # ---- shipping tag on a twine loop at the chest
    p, n = surf.surf((0.0, -8.0, 3.9), (0, 1, 0), lift=0.07, back=0.0)
    n = Vector(n)
    right = Vector((1, 0, 0))
    upv = (up - n * n.dot(up)).normalized()
    loop_top = p + upv * 0.0
    tag_c = p - upv * 0.50 + n * 0.10
    w, h = 0.44, 0.48
    pts = [
        tag_c + upv * h * 0.55,
        tag_c + right * w * 0.5 + upv * h * 0.2,
        tag_c + right * w * 0.5 - upv * h,
        tag_c - right * w * 0.5 - upv * h,
        tag_c - right * w * 0.5 + upv * h * 0.2,
    ]
    acc.poly_prism(pts, -n, 0.035, 3)  # paper tag
    acc.disc(tag_c + upv * h * 0.28 + n * 0.02, right, upv, n, 0.045, 6, 4)  # brass eyelet (band 4)
    acc.tube([p + n * 0.02, tag_c + upv * h * 0.28 + n * 0.02], 0.025, 3, 2)
    acc.box(tag_c - upv * h * 0.4 + n * 0.025, (0.22, 0.02, 0.05), 3, basis=(right, n, upv))  # stamped line


SPEC = dict(
    display="Parcel Post",
    accessory="Twine-bound kraft parcel on the back with shoulder straps and address label, brass-eyeleted shipping tag",
    monster="Skeleton",
    stem="SS_Mm_Skin_Parcel_Post",
    tex_sub="pass",
    acc_name="SS_Mm_Skin_Parcel_Post_Accessory",
    acc_mat="M_Skeleton_MM_ParcelPost_Accessory",
    body_mat="M_Skeleton_MM_ParcelPost_Body",
    report="pass_parcel_post_report.json",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("Head", "UpperTorso"),
    weight=weight,
    bands=[
        ("kraft", "#7A5E3C", "#BC9A68", 0.80),
        ("kraft_dark", "#4E3A26", "#8A6B44", 0.78),
        ("twine", "#7A6A44", "#C9B380", 0.88),
        ("paper", "#B9AE92", "#F0E7CD", 0.85),
        ("brass", "#6C5230", "#D3B576", 0.30),
    ],
    closeup_angle=160,
    closeup_dist=2.4,
)
