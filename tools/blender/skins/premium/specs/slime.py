"""Slime premium: Glassy Night Parcel.

The Coin finish (Blackberry) paints plump glossy purple drupelets. The premium keeps the jelly read and makes it GLASS:
midnight blue-green body with a very low roughness (the body goes glossy, near 0.05), plus matte opaque parcel-paper scraps
stuck on it (cream kraft with an ink border and address dashes; roughness raised so they read as paper on glass).
The one modelled piece is a parcel stuck to the left front of the belly: a chunky kraft bundle held by two twine wraps
with a luggage tag (punched hole with a brass eyelet, twine loop, a wax-seal dot, three ink address bars) hanging below.
"""

import math

import bmesh
import numpy as np
from mathutils import Matrix, Vector

import finish_defs as fd
import finish_lib as fl
from finish_details import near
from finish_lib import mix, smooth

OLD = [o for o, _ in fd.FINISHES["Slime"]["anchors"]]
NEW = [
    "#06121D",  # midnight blue-green glass (darks lean blue, lights lean jade; never cyan)
    "#09182A",
    "#0B1F2E",
    "#0E2631",
    "#112D35",
    "#143538",
    "#183D3C",
    "#1F4842",
    "#27544A",
    "#2E6050",
    "#356B58",
    "#3A7260",
    "#427C66",
    "#3E7762",
    "#6CA38E",  # glint
    "#A8C8BB",  # belly glow / pale marks (kept pale but not milky)
    "#060A12",
]


def details(c, rgb, rough):
    """Glass: roughness driven to the floor on the body colour. Parcel paper: rectangular cream scraps with an ink border and
    address dashes, matte (+0.55 roughness), kept off the face and off the tag spot."""
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    teal = smooth(-0.012 - c.lab[:, 1], 0.0, 0.03)  # the green-cyan body colour only (mouth, cheeks, belly mark keep their look)
    rough = rough - 0.55 * teal  # glass: clipped at the pipeline's 0.05 floor
    # refracted core: the deeper the default's baked shade, the deeper the glass
    rgb = mix(rgb, "#04101A", teal * smooth(0.16 - c.lum, 0.0, 0.14) * 0.55)
    # parcel paper scraps, planar-projected so they read on every side
    ax = np.abs(c.nrm).argmax(axis=1)
    u = np.where(ax == 0, y, x) / 0.62
    v = np.where(ax == 2, y, z) / 0.62
    cu, cv = np.floor(u), np.floor(v)
    h = np.sin(cu * 12.9898 + cv * 78.233 + ax * 37.719) * 43758.5453
    h = h - np.floor(h)
    fu, fv = u - cu, v - cv
    inside = (np.abs(fu - 0.5) < 0.34) & (np.abs(fv - 0.5) < 0.24)
    edge = (np.abs(fu - 0.5) > 0.30) | (np.abs(fv - 0.5) > 0.20)
    face = smooth(z - 3.0, 0.0, 0.25) * smooth(-1.0 - y, 0.0, 0.2) * smooth(1.9 - np.abs(x), 0.0, 0.2)  # mouth / eyes zone
    tagspot = smooth(1.0 - np.sqrt((x + 1.0) ** 2 + (z - 2.6) ** 2), 0.0, 0.25) * smooth(-0.8 - y, 0.0, 0.2)
    paper = ((h > 0.90) & inside).astype(float) * teal * (1.0 - face) * (1.0 - tagspot)
    paper_f = np.clip(paper, 0, 1)
    rgb = mix(rgb, "#8F8670", paper_f * 0.95)
    rgb = mix(rgb, "#2A241B", paper_f * edge * 0.85)
    lines = ((np.abs(fv - 0.36) < 0.035) | (np.abs(fv - 0.56) < 0.035)) & (np.abs(fu - 0.5) < 0.22) & (np.sin(u * 2 * np.pi * 6.0) > -0.3)
    rgb = mix(rgb, "#2A241B", paper_f * lines * 0.8)
    rough = rough + 0.55 * paper_f + 0.55 * teal * paper_f  # undo the glass floor under the paper and go matte
    return rgb, rough


def _fit_plane(surf, centre, n0, rx, ru):
    """Rays toward the body along -n0 on a (right, up) grid around `centre`; fit a plane through the hits. Returns the
    outward unit normal, the plane centroid and how far (along the normal) the surface sticks out past the plane."""
    n0 = Vector(n0).normalized()
    up0 = (Vector((0, 0, 1)) - n0 * n0.z).normalized()
    right0 = up0.cross(n0).normalized()
    pts = []
    for dr in np.linspace(-rx, rx, 5):
        for du in np.linspace(-ru, ru, 5):
            o = Vector(centre) + right0 * dr + up0 * du
            loc, _ = surf.hit(o + n0 * 8.0, -n0)
            if loc is not None:
                pts.append(np.array(loc))
    P = np.array(pts)
    cen = P.mean(axis=0)
    _, _, vt = np.linalg.svd(P - cen)
    nrm = Vector(vt[2].tolist())
    if nrm.dot(n0) < 0:
        nrm = -nrm
    out = float(((P - cen) @ np.array(nrm)).max())
    return nrm.normalized(), Vector(cen.tolist()), out


def build(acc, surf, rig):
    # the character-right flank (-X), turned toward the front: the front wall is too close to the hull limit (the
    # validator allows 0.3 W past the hull front), the flank has room for a chunky piece
    n, cen, out = _fit_plane(surf, (-2.45, -0.60, 2.50), (-0.96, -0.28, 0.05), 0.9, 0.9)
    up = (Vector((0, 0, 1)) - n * n.z).normalized()
    right = up.cross(n).normalized()
    print("SLIMEFIT out", round(out, 3))
    base = cen + n * (out * 0.25)  # most of the surface hits clear it; the lumps sink into the jelly (it is a soft body)

    def P(r_, u_, n_, tilt=0.0, pivot=(0.0, 0.0)):
        """Local (right, up, out) -> world, rotated by `tilt` radians about the normal around `pivot`."""
        ca, sa = math.cos(tilt), math.sin(tilt)
        rr = pivot[0] + (r_ - pivot[0]) * ca - (u_ - pivot[1]) * sa
        uu = pivot[1] + (r_ - pivot[0]) * sa + (u_ - pivot[1]) * ca
        return base + right * rr + up * uu + n * n_

    # ---- bundle: chunky kraft bundle, tilted 18 degrees ---------------------------------------------------------
    th = math.radians(18.0)
    long_, short_, depth = 1.0, 0.62, 0.30
    R = right * math.cos(th) + up * math.sin(th)
    U = -right * math.sin(th) + up * math.cos(th)
    bc = base + n * (depth / 2 - 0.03) + right * 0.0 + up * 0.28
    acc.box(bc, (long_, depth, short_), 0, basis=(R, n, U), taper=0.94)

    # ---- twine wraps (open tubes over the front and sides, back end tucked against the jelly) -------------------
    hu, t = short_ / 2, 0.045
    front_c = depth - 0.03
    for s in (0.0,):
        pts = []
        for uu, cc in ((-hu - t, 0.01), (-hu - t, front_c * 0.55), (-hu + 0.04, front_c + t), (0.0, front_c + t * 1.2), (hu - 0.04, front_c + t), (hu + t, front_c * 0.55), (hu + t, 0.01)):
            pts.append(bc + R * s + U * uu + n * (cc - depth / 2 + 0.03))
        acc.tube(pts, 0.032, 4, 2, caps=True)

    # the cross string: along the long axis over the front, slightly proud of the first wrap, with a small knot
    cross = []
    for rr, cc in ((-long_ / 2 - t * 0.5, 0.01), (-long_ / 2 + 0.03, front_c + t * 1.4), (-long_ * 0.25, front_c + t * 2.4), (0.0, front_c + t * 2.8), (long_ * 0.25, front_c + t * 2.4), (long_ / 2 - 0.03, front_c + t * 1.4), (long_ / 2 + t * 0.5, 0.01)):
        cross.append(bc + R * rr + n * (cc - depth / 2 + 0.03))
    acc.tube(cross, 0.032, 4, 2, caps=True)
    knot = bc + n * (front_c - depth / 2 + 0.03 + t * 3.0)
    acc.sphere(knot, (0.085, 0.07, 0.085), 2, u=8, v=4, basis=(R, n, U))
    acc.sphere(knot + R * 0.11 + U * 0.04, (0.07, 0.05, 0.045), 2, u=6, v=4, basis=(R, n, U))
    acc.sphere(knot - R * 0.11 + U * 0.04, (0.07, 0.05, 0.045), 2, u=6, v=4, basis=(R, n, U))

    # ---- the hang point (lower twine) and the tag ---------------------------------------------------------------
    hang = bc + R * 0.0 + U * (-hu - t) + n * 0.03
    tag_tilt = math.radians(-12.0)
    tag_c = hang + (-up * 0.50 + right * 0.04)
    w, hgt, th_ = 0.52, 0.76, 0.10
    # outline with clipped top corners, in local (r, u) around the tag centre (counter-clockwise seen from +n)
    outline = [(-w / 2, -hgt / 2), (w / 2, -hgt / 2), (w / 2, hgt / 2 - 0.16), (w / 2 - 0.16, hgt / 2), (-w / 2 + 0.16, hgt / 2), (-w / 2, hgt / 2 - 0.16)]
    ct, st = math.cos(tag_tilt), math.sin(tag_tilt)

    def tp(r_, u_, n_):
        return tag_c + right * (r_ * ct - u_ * st) + up * (r_ * st + u_ * ct) + n * n_

    top = [tp(r_, u_, th_ - 0.03) for r_, u_ in outline]
    bot = [tp(r_, u_, -0.03) for r_, u_ in outline]
    nn = len(top)

    tf = [acc.bm.faces.new([acc.bm.verts.new(p) for p in top])]
    tb = [acc.bm.faces.new([acc.bm.verts.new(p) for p in bot[::-1]])]
    acc._tag(tf + tb, 3)  # cream card stock
    side = []
    vt = [acc.bm.verts.new(p) for p in top]
    vb = [acc.bm.verts.new(p) for p in bot]
    for k in range(nn):
        j = (k + 1) % nn
        side.append(acc.bm.faces.new((vb[k], vb[j], vt[j], vt[k])))
    acc._tag(side, 3)
    # punched hole: dark disc inside a brass eyelet ring
    hole_c = tp(0.0, hgt / 2 - 0.15, th_ - 0.02)
    ring_right = right * ct + up * st
    ring_up = -right * st + up * ct
    acc.ring_front(hole_c, ring_right, ring_up, n, 0.115, 0.06, 0.03, 8, 5)
    acc.disc(hole_c + n * 0.005, ring_right, ring_up, n, 0.062, 8, 6)
    # twine through the eyelet: a loop and the strand up to the lower wrap
    loop = []
    for k in range(8):
        ang = 2 * math.pi * k / 8
        loop.append(hole_c + n * 0.06 + ring_right * math.cos(ang) * 0.075 + ring_up * (math.sin(ang) * 0.075 + 0.02))
    acc.tube(loop, 0.028, 4, 2, closed=True)
    acc.tube([hole_c + n * 0.06 + ring_up * 0.09, (hole_c + hang) / 2 + n * 0.09, hang + n * 0.01], 0.03, 4, 2, caps=True)
    # wax seal dot and three ink address bars
    seal_c = tp(0.0, -hgt / 2 + 0.2, th_ - 0.03)
    acc.frustum(seal_c, seal_c + n * 0.06, 0.135, 0.115, 8, 4)
    acc.frustum(seal_c + n * 0.06, seal_c + n * 0.075, 0.08, 0.05, 8, 4)
    for k, (bw, off) in enumerate(((0.30, 0.10), (0.24, -0.02), (0.30, 0.0))):
        if k == 2:
            continue
        bar_c = tp(0.0, hgt / 2 - 0.37 - 0.0 + (0.0 if k == 0 else -0.10) + 0.0, th_ - 0.03)
        acc.box(bar_c + n * 0.012, (bw, 0.035, 0.045), 6, basis=(ring_right, n, ring_up))

    # scale the whole piece about its contact point so it carries at gameplay distance
    K = 1.24
    bmesh.ops.scale(acc.bm, vec=(K, K, K), space=Matrix.Translation(-base), verts=list(acc.bm.verts))


SPEC = dict(
    display="Glassy Night Parcel",
    accessory="Twine-wrapped kraft parcel with luggage tag, eyelet and wax seal",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    bones=("UpperTorso", "LowerTorso"),
    weight=lambda co: 0.84,  # the body here is ~0.71 UpperTorso, 0.16 LowerTorso, 0.09 Head: follow it as one rigid piece
    bands=[
        ("kraft", "#7F6A45", "#B59B6B", 0.88),
        ("band", "#5A4B34", "#8A7650", 0.85),
        ("twine", "#8A7448", "#BDA470", 0.92),
        ("card", "#9A8F72", "#D2C7A5", 0.80),
        ("seal", "#4A2326", "#7A3D3A", 0.35),
        ("brass", "#5C4528", "#BC9F63", 0.34),
        ("ink", "#14110D", "#2B261E", 0.70),
    ],
    closeup_angle=-70,
    closeup_dist=2.3,
)
