"""Werewolf premium: Moonlit Inspector (v3, the night-detective rework of Lamplit Detective).

Why: v2 (tweed capelet, open chest) read as a recolor of the default from the front. v3 commits to the magnifier pendant's
theme with a silhouette you can read at phone size from the FRONT: a crooked battered top hat seated on the crown between
the ears, a short plum inverness cape over the upper back and shoulders (stiff shell, reads from the 3/4 and back views), a
waistcoat panel with two brass buttons over the cream chest, and the larger brass magnifier pendant on the waistcoat.
Fur stays wolf-grey with a cooler moonlit sheen; harness and belt patches turn plum leather.

Budget: the default is 7,950 triangles (body 7,510 + eyes 440) against the validator's 8,000. As in v2 (LEAD DECISION), only
inside this PREMIUM template the 440-triangle Eyes mesh is replaced by a decimated copy of itself (120 triangles, same UVs,
vertex group and texture; default blend and template untouched; body mesh hash unchanged). The freed budget pays for the
accessory. Everything is skinned to the existing Head and UpperTorso bones (no new bones).
"""

import math

import bpy
import numpy as np
from mathutils import Vector

import finish_defs as fd
import finish_lib as fl
from finish_lib import fbm, mix, smooth

OLD = [o for o, _ in fd.FINISHES["Werewolf"]["anchors"]]
NEW = [
    "#3C3D46",  # mid fur -> cool wolf grey
    "#52535C",
    "#1F1E25",
    "#121115",
    "#ABACB2",  # muzzle
    "#D9D7CC",  # pale chest stays the brightest large value (cream)
    "#46324A",  # rag belt / patches -> plum leather
    "#6B5878",
    "#241A2A",
    "#3F2D3A",  # leather
    "#3E232B",  # gum, small
    "#51303A",
]
EYE_TARGET_TRIS = 120

# pendant and waistcoat placement (shared by details() and build())
PEND_Z = 3.25
CHAIN_TOP_Z = 4.1


def details(c, rgb, rough):
    """Cooler wolf grey with a moonlit sheen on upward-facing fur, silver guard hairs, and a painted brass chain from the
    neck to the pendant on the pale chest."""
    nz = c.nrm[:, 2]
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    from finish_details import near

    pale = near(c, "#CCB99C", 0.09, 0.05)
    tips = fbm(c.W, freq=20.0, octaves=2, seed=6, aniso=(1.0, 1.0, 0.07))
    guard = smooth(tips, 0.62, 0.74) * smooth(nz, -0.1, 0.6)
    rgb = mix(rgb, "#A9ABB8", guard * 0.14 * (1 - pale))
    rgb = rgb * (1.0 - 0.38 * (1 - pale))[:, None]
    sheen =smooth(nz, 0.78, 0.98) * (1 - pale)
    rgb = mix(rgb, "#A6AAB4", sheen * 0.22)
    rough = rough + 0.04 * guard - 0.05 * sheen
    chain_t = np.clip((CHAIN_TOP_Z - z) / 0.38, 0.0, 1.0)
    chain = (
        smooth(0.034 - np.abs(np.abs(x) - (0.60 * (1 - chain_t))), 0.0, 0.02)
        * smooth(z - (CHAIN_TOP_Z - 0.40), 0.0, 0.03)
        * smooth(CHAIN_TOP_Z + 0.55 - z, 0.0, 0.05)
        * smooth(-y - 0.7, 0.0, 0.15)
        * smooth(-c.nrm[:, 1], 0.1, 0.5)
    )
    rgb = mix(rgb, "#B79A62", chain * 0.85)
    rough = rough - 0.5 * chain
    return rgb, rough


def paint(color, rough):
    """Coat region of the accessory atlas (u 0.5..1): deep plum-ink wool herringbone with a moon-silver pinstripe."""
    h, w = color.shape[:2]
    x0 = w // 2
    yy, xx = np.mgrid[0:h, 0:w - x0]
    base = np.array([0x2A, 0x17, 0x33]) / 255.0
    rng = np.random.default_rng(7)
    noise = rng.random((h, w - x0))
    herring = 0.5 + 0.5 * np.sin((xx + np.where((yy // 8) % 2 == 0, yy, -yy)) * 0.9)
    col = base[None, None, :] * (0.88 + 0.16 * noise[..., None] + 0.16 * herring[..., None])
    silver = np.array([0x8E, 0x96, 0xA8]) / 255.0
    stripe = (xx % 28) < 2
    col[stripe] = col[stripe] * 0.55 + silver[None, :] * 0.45
    color[:, x0:] = np.clip(col, 0, 1)
    rough[:, x0 // 2 :] = 0.92


def ring_pts(surf, centre, z, a0, a1, n, lift, flare=0.0, rmax=99.0):
    """Points around the body at height z, radius = median over nearby rays (so thin spikes do not poke the shell)."""
    pts = []
    for k in range(n):
        ang = a0 + (a1 - a0) * k / (n - 1)
        rs = []
        for off in (-8, -4, 0, 4, 8):
            a = math.radians(ang + off)
            d = Vector((math.cos(a), math.sin(a), 0.0))
            o = Vector((centre[0], centre[1], z))
            loc, nrm = surf.hit(o + d * 6.0, -d)
            if loc is not None:
                rs.append((loc.x - centre[0]) * d.x + (loc.y - centre[1]) * d.y)
        if not rs:
            raise RuntimeError(f"no hit z={z} a={ang:.0f}")
        rs.sort()
        r = min(rs[len(rs) // 2], rmax)
        a = math.radians(ang)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        pts.append(Vector((centre[0], centre[1], z)) + d * (r + lift + flare))
    return pts


def grid_faces(acc, rings, band):
    bm = acc.bm
    vs = [[bm.verts.new(p) for p in r] for r in rings]
    faces = []
    for i in range(len(vs) - 1):
        for j in range(len(vs[i]) - 1):
            faces.append(bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j])))
    acc._tag(faces, band)
    return faces


def want(acc, faces, fn):
    """Remember the outward direction fn(face_centre) wanted for open-shell faces (applied by orient())."""
    w = acc.__dict__.setdefault("want", {})
    for f in faces:
        w[f] = fn


def orient(acc):
    acc.bm.normal_update()
    import bmesh

    bad = [f for f, fn in acc.__dict__.get("want", {}).items() if f.is_valid and f.normal.dot(fn(f.calc_center_median())) < 0]
    if bad:
        bmesh.ops.reverse_faces(acc.bm, faces=bad)
    print("ORIENT flipped", len(bad), "of", len(acc.__dict__.get("want", {})))


CAPE_A0, CAPE_RANGE = 15.0, 150.0


def build(acc, surf, rig):
    radial = lambda c: Vector((c.x, c.y - 0.1, 0.0))  # noqa: E731
    # --- short plum inverness cape over the shoulders (fitted like v2 so it hugs the hump); last row is silver piping
    zs = [4.8, 4.45, 4.1, 3.75, 3.55]
    lifts = [0.08, 0.10, 0.12, 0.15, 0.18]
    flares = [0.0, 0.0, 0.0, 0.0, 0.03]
    spans = [(50, 130), (42, 138), (34, 146), (27, 153), (20, 160)]
    rings = [ring_pts(surf, (0.0, 0.1), z, sp[0], sp[1], 15, lf, flare=fl_) for z, lf, sp, fl_ in zip(zs, lifts, spans, flares)]
    cape = grid_faces(acc, rings, 5)
    want(acc, cape, radial)
    per_row = 14

    def uvfn(co):
        ang = (math.degrees(math.atan2(co.y - 0.1, co.x)) - CAPE_A0) % 360.0
        t = min(max(ang / CAPE_RANGE, 0.0), 1.0)
        v = (co.z - zs[-1]) / (zs[0] - zs[-1])
        return (0.53 + 0.44 * t, 0.06 + 0.88 * min(max(v, 0.0), 1.0))

    coat = cape[: 3 * per_row]
    acc.uvfn = {f: uvfn for f in coat}
    for f in cape[3 * per_row :]:
        acc.band[f] = 2  # silver piping
    # --- waistcoat panel on the cream chest (inverted-trapezoid V) with two brass buttons flanking the pendant
    hz = [3.7, 3.4, 3.0, 2.6]
    hw = [0.22, 0.52, 0.56, 0.38]
    wr = []
    for z, w in zip(hz, hw):
        wr.append([surf.surf((w * (k / 3.0 - 1.0), 0.0, z), (0, 1, 0), lift=0.07, back=8.0)[0] for k in range(7)])
    wf = grid_faces(acc, wr, 3)
    want(acc, wf, lambda c: Vector((0, -1, 0)))
    for x in (-0.62, 0.62):
        p, n = surf.surf((x, 0.0, 3.05), (0, 1, 0), lift=0.07, back=8.0)
        acc.frustum(p, p + Vector(n) * 0.085, 0.085, 0.05, 5, 0)
    # --- crooked battered top hat seated on the crown between the ears
    loc, _ = surf.hit((0.0, 0.40, 9.0), (0, 0, -1))
    base = Vector((0.0, 0.40, loc.z - 0.40))
    U = Vector((0.20, 0.0, 1.0)).normalized()
    R = (Vector((1, 0, 0)) - U * U.x).normalized()
    Y = U.cross(R).normalized()
    top = base + U * 0.95
    crown = acc.frustum(base, top, 0.60, 0.50, 8, 3, caps=False)
    want(acc, crown, lambda c, b=base, u=U: (c - b) - u * (c - b).dot(u))
    cap = acc.disc(top, R, Y, U, 0.50, 8, 3)
    want(acc, cap, lambda c, u=U: u)
    brim = acc.ring_front(base + U * 0.12, R, Y, U, 0.88, 0.58, 0.05, 8, 3)
    want(acc, brim[0::2], lambda c, u=U: u)
    band = acc.frustum(base + U * 0.15, base + U * 0.36, 0.615, 0.595, 8, 2, caps=False)
    want(acc, band, lambda c, b=base, u=U: (c - b) - u * (c - b).dot(u))
    # --- brass magnifier pendant on the waistcoat (a little larger than v2, glinting lens)
    p, n = surf.surf((0.0, 0.0, PEND_Z), (0, 1, 0), lift=0.17, back=8.0)
    n = Vector(n)
    right = Vector((1, 0, 0))
    up = (Vector((0, 0, 1)) - n * n.dot(Vector((0, 0, 1)))).normalized()
    r_out, r_in = 0.47, 0.34
    acc.ring_front(p, right, up, n, r_out, r_in, 0.11, 8, 0)
    acc.disc(p - n * 0.02, right, up, n, r_in * 1.02, 8, 1)
    a = p + (right * 0.707 - up * 0.707) * r_out * 0.95
    b = a + (right * 0.707 - up * 0.707) * 0.5
    acc.frustum(a, b, 0.08, 0.10, 3, 0)


def weight(co):
    """Weight of UpperTorso: Head owns the hat; the cape/scarf/waistcoat ride the torso with a smooth blend near the head."""
    if co.z >= 4.9:
        return 0.0
    d = math.sqrt((co.x / 1.0) ** 2 + ((co.y + 0.8) / 1.0) ** 2 + ((co.z - 4.4) / 1.25) ** 2)
    wh = min(1.0, max(0.0, (1.55 - d) / 0.45)) if co.z > 3.7 else 0.0
    return 1.0 - wh


def post():
    """PREMIUM TEMPLATE ONLY: replace the 440-triangle Eyes mesh with a decimated copy (same UVs and vertex group)."""
    eyes = bpy.data.objects["SS_Werewolf_Default_Eyes"]
    me = eyes.data
    me.calc_loop_triangles()
    before = len(me.loop_triangles)
    bpy.ops.object.select_all(action="DESELECT")
    eyes.select_set(True)
    bpy.context.view_layer.objects.active = eyes
    mod = eyes.modifiers.new("DecimateEyes", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = EYE_TARGET_TRIS / before
    mod.use_collapse_triangulate = True
    # apply (the Armature modifier stays after it in the stack; move decimate first)
    while eyes.modifiers[0] != mod:
        bpy.ops.object.modifier_move_up(modifier=mod.name)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    eyes.data.calc_loop_triangles()
    print("EYES decimated", before, "->", len(eyes.data.loop_triangles))


SPEC = dict(
    display="Moonlit Inspector",
    accessory="Crooked top hat, plum inverness cape, scarf, waistcoat with brass buttons and brass magnifier pendant",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    paint=paint,
    post=post,
    orient=orient,
    bones=("UpperTorso", "Head"),
    weight=weight,
    bands=[
        ("brass", "#6A5230", "#D2B574", 0.34),
        ("glass", "#7C8E94", "#EDEFDD", 0.08),
        ("silver", "#7A8394", "#CBD2DD", 0.30),
        ("plum", "#241330", "#38204A", 0.80),
        ("scarf", "#4A2848", "#693B61", 0.90),
    ],
    closeup_angle=-20,
    closeup_dist=2.4,
)
