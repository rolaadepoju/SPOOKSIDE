"""Werewolf premium: Lamplit Detective (v2, after the lead review).

Budget: the default is 7,950 triangles (body 7,510 + eyes 440) against the validator's 8,000. DECISION (lead): inside this
PREMIUM template only the Eyes mesh is replaced by a decimated copy (about 120 triangles, same UVs, vertex group and
texture; the default blend and template are untouched). That frees about 320 triangles which pay for a modelled tweed
capelet with a velvet stand collar, leather hem piping and brass buttons, and the brass magnifier pendant stays.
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
    "#4A4541",  # mid fur -> warm charcoal
    "#625B53",
    "#2B2825",
    "#12100F",
    "#7A736A",  # muzzle
    "#C9C0AE",  # pale chest stays the brightest large value
    "#5A4631",  # rag belt / patches -> leather
    "#7F6A4C",
    "#2E2418",
    "#4A3426",  # leather
    "#3E232B",  # gum, small
    "#51303A",
]
EYE_TARGET_TRIS = 120


def details(c, rgb, rough):
    """Charcoal fur with silver guard hairs (matte); the capelet is a modelled accessory now, so the body only keeps a
    painted brass watch chain from the neck to the pendant on the pale chest."""
    nz = c.nrm[:, 2]
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    from finish_details import near

    pale = near(c, "#CCB99C", 0.09, 0.05)
    tips = fbm(c.W, freq=20.0, octaves=2, seed=6, aniso=(1.0, 1.0, 0.07))
    guard = smooth(tips, 0.62, 0.74) * smooth(nz, -0.1, 0.6)
    rgb = mix(rgb, "#9A958C", guard * 0.20 * (1 - pale))
    rough = rough + 0.04 * guard
    chain_t = np.clip((4.05 - z) / 1.0, 0.0, 1.0)
    chain = (
        smooth(0.032 - np.abs(np.abs(x) - (0.62 * (1 - chain_t))), 0.0, 0.02)
        * smooth(z - 3.15, 0.0, 0.05)
        * smooth(4.05 - z, 0.0, 0.05)
        * smooth(-y - 0.7, 0.0, 0.15)
        * smooth(-c.nrm[:, 1], 0.1, 0.5)
    )
    rgb = mix(rgb, "#B79A62", chain * 0.85)
    rough = rough - 0.5 * chain
    return rgb, rough


def paint(color, rough):
    """Tweed region of the accessory atlas (u 0.5..1): bottle-green wool with a muted gold windowpane overcheck."""
    h, w = color.shape[:2]
    x0 = w // 2
    yy, xx = np.mgrid[0:h, 0:w - x0]
    base = np.array([0x1C, 0x36, 0x2F]) / 255.0
    rng = np.random.default_rng(5)
    noise = rng.random((h, w - x0))
    # twill: faint diagonal weave
    twill = 0.5 + 0.5 * np.sin((xx + yy) * 1.1)
    col = base[None, None, :] * (0.85 + 0.25 * noise[..., None] * 0.6 + 0.12 * twill[..., None])
    gold = np.array([0xB7, 0x9A, 0x62]) / 255.0
    px, py = 32, 32
    line = ((xx % px) < 3) | ((yy % py) < 3)
    col[line] = col[line] * 0.4 + gold[None, :] * 0.6
    color[:, x0:] = np.clip(col, 0, 1)
    rough[:, x0 // 2 :] = 0.95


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


def build(acc, surf, rig):
    # --- tweed capelet over the shoulders and back (front open over the pale chest), 4 bands x 14 quads
    zs = [4.8, 4.5, 4.15, 3.8, 3.55]
    lifts = [0.08, 0.10, 0.12, 0.15, 0.18]
    spans = [(50, 130), (42, 138), (34, 146), (27, 153), (20, 160)]
    rings = [ring_pts(surf, (0.0, 0.1), z, sp[0], sp[1], 15, lf) for z, lf, sp in zip(zs, lifts, spans)]
    # hem sags a little lower at the sides; keep it simple and clean
    cape = grid_faces(acc, rings, 4)
    a0 = 15.0

    def uvfn(co):  # angle 20..160 maps across the tweed region
        ang = (math.degrees(math.atan2(co.y - 0.1, co.x)) - a0) % 360.0
        t = min(max(ang / 150.0, 0.0), 1.0)
        v = (co.z - zs[-1]) / (zs[0] - zs[-1])
        return (0.53 + 0.44 * t, 0.06 + 0.88 * min(max(v, 0.0), 1.0))

    acc.uvfn = {f: uvfn for f in cape}
    # leather hem piping along the bottom ring
    acc.tube(rings[-1], 0.06, 3, 2)
    # --- velvet stand collar around the head base, open at the muzzle
    crings = [ring_pts(surf, (0.0, -0.8), z, 25, 155, 13, lf, rmax=1.6) for z, lf in ((4.75, 0.12), (4.2, 0.2))]
    grid_faces(acc, crings, 3)
    # brass buttons on the capelet front edges
    for sgn, ring_i in ((1, 0), (-1, 0)):
        p = rings[2][0] if sgn > 0 else rings[2][-1]
        d = Vector((p.x, p.y - 0.1, 0.0)).normalized()
        acc.frustum(p, p + d * 0.07, 0.10, 0.07, 5, 0)
    # --- brass magnifier pendant (unchanged, 46 triangles)
    p, n = surf.surf((0.0, 0.0, 3.0), (0, 1, 0), lift=0.09, back=8.0)
    n = Vector(n)
    right = Vector((1, 0, 0))
    up = (Vector((0, 0, 1)) - n * n.dot(Vector((0, 0, 1)))).normalized()
    r_out, r_in = 0.46, 0.33
    acc.ring_front(p, right, up, n, r_out, r_in, 0.11, 8, 0)
    acc.disc(p - n * 0.02, right, up, n, r_in * 1.02, 8, 1)
    a = p + (right * 0.707 - up * 0.707) * r_out * 0.95
    b = a + (right * 0.707 - up * 0.707) * 0.45
    acc.frustum(a, b, 0.075, 0.095, 3, 2)


def weight(co):
    """UpperTorso for the capelet and pendant, Head for the collar (smooth blend near the head)."""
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
    for m in list(eyes.modifiers):
        if m.type == "ARMATURE":
            continue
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
    display="Lamplit Detective",
    accessory="Tweed capelet with velvet stand collar and brass magnifier pendant",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    build=build,
    paint=paint,
    post=post,
    bones=("UpperTorso", "Head"),
    weight=weight,
    bands=[
        ("brass", "#6A5230", "#D2B574", 0.34),
        ("glass", "#3F5E66", "#B7D3D4", 0.07),
        ("leather", "#2B1D14", "#5B432F", 0.42),
        ("velvet", "#0E1D17", "#22392F", 0.55),
        ("tweed", "#1C362F", "#1C362F", 0.95),
    ],
    closeup_angle=-35,
    closeup_dist=2.6,
)
