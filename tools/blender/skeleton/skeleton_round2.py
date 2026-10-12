"""Skeleton silhouette exploration, round 2: "The Rattle Bruiser" (background Blender only).

  blender -b --factory-startup --python tools/blender/skeleton/skeleton_round2.py

Round 1 was rejected as a stock cartoon skeleton (a ball skull with googly sockets, ladder ribs,
bead-chain limbs). Round 2 builds every piece from carved superellipse slabs, not balls:

- the signature is HEAVY BROW + HUGE UNDER-SLUNG LANTERN JAW + BARREL RIBCAGE;
- ribs are a few wide bands wrapped around a dark plum barrel core (volume, not a ladder);
- limbs are one flared bone per segment with big, uneven joint gaps (no bead chains);
- a low, forward knuckle-walking brawler stance with intended asymmetry.

Every piece stays a separate chunk, so the gaps are real and Rattle Apart can pop them loose.
Renders art/renders/skeleton/s2_* (the blockout views from tools/blender/witch/witch_round3.py)
plus s2_lineup_silhouette.png and s2_lineup_night.png beside the production Werewolf, Witch and
Ghost, and saves art/blender/monsters/skeleton/explore/SS_Skeleton_Round2.blend.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import review_witch as rv  # noqa: E402
import witch_round3 as w3  # noqa: E402  (also loads the shared blockout helpers)

bv = w3.bv
REPO = bv.REPO
RENDERS = os.path.join(REPO, "art", "renders", "skeleton")
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "skeleton", "explore", "SS_Skeleton_Round2.blend")
MONSTERS = [
    ("werewolf", os.path.join(REPO, "art", "blender", "monsters", "werewolf", "default", "SS_Werewolf_Default.blend")),
    ("witch", os.path.join(REPO, "art", "blender", "monsters", "witch", "default", "SS_Witch_Default.blend")),
    ("ghost", os.path.join(REPO, "art", "blender", "monsters", "ghost", "default", "SS_Ghost_Default.blend")),
]

# Carved bone / old ivory vinyl (review): warm ivory, a cooler shade plane colour, dark plum
# cavities, ember carved-light pupils (candlelit; never the Ghost's Phase cyan).
PAL = [
    ("Bone", (0.86, 0.79, 0.62)),
    ("Shade", (0.66, 0.62, 0.56)),
    ("Plum", (0.11, 0.045, 0.09)),
    ("Ember", (1.0, 0.68, 0.22)),
]
BONE, SHADE, PLUM, EMBER = range(len(PAL))
ADAPT = 0.0  # > 0: slab resolution scales with piece size (segments per stud of the largest radius)
BAND_N = 30  # samples around each rib band
BAND_SEGS = 14  # cross-section segments of a rib band
BONE_SEGS = 16  # cross-section segments of a bone shaft


def slab(bm, c, radii, mat=BONE, fwd=(0, -1, 0), up=(0, 0, 1), p=0.6, taper=(0.0, 0.0), segs=20, rings=14):
    """Carved rounded block (superellipsoid). p < 1 squares it off; taper widens x / y toward +z
    (negative: wider at the bottom, the lantern jaw)."""
    if ADAPT:
        k = max(radii)
        segs, rings = max(6, min(segs, round(k * ADAPT))), max(5, min(rings, round(k * ADAPT * 0.7)))
    f = Vector(fwd).normalized()
    r = Vector(up).cross(f).normalized()
    u = f.cross(r)
    start = w3.snap(bm)
    geom = bmesh.ops.create_uvsphere(bm, u_segments=w3.lod(segs), v_segments=w3.lod(rings, 4), radius=1.0)
    for v in geom["verts"]:
        x, y, z = (math.copysign(abs(k) ** p, k) for k in v.co)
        x *= 1 + taper[0] * z
        y *= 1 + taper[1] * z
        v.co = Vector(c) + r * x * radii[0] + f * y * radii[1] + u * z * radii[2]
    w3.mark(bm, start, mat)


def bone(bm, a, b, r, flare=0.55, squash=1.0, mat=BONE, round_caps=False):
    """One chunky toy bone per segment: a thick shaft flaring into carved knuckle ends."""
    a, b = Vector(a), Vector(b)
    n = 5 if round_caps else 10  # near-straight shafts need few rings
    path = [a.lerp(b, i / n) for i in range(n + 1)]

    def radius(t):
        return r * (1 + flare * (max(0.0, 1 - t / 0.24) ** 2 + max(0.0, (t - 0.76) / 0.24) ** 2))

    start = w3.snap(bm)
    w3.sweep(bm, path, radius, segs=BONE_SEGS, shape=lambda th, t: 1 / math.sqrt(math.cos(th) ** 2 + (math.sin(th) / squash) ** 2))
    w3.mark(bm, start, mat)
    d = (b - a).normalized()
    side = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, -1, 0))
    for p_end in (a, b):
        if round_caps:  # a rounded end exactly as wide as the flare: one continuous bone, no discs
            k = r * (1 + flare)
            slab(bm, p_end, (k, k * 0.62, k * squash), mat, fwd=d, up=side, p=0.95)
        else:
            slab(bm, p_end, (r * (1 + flare) * 0.95, r * (1 + flare) * 0.5, r * (1 + flare) * 0.95 * squash), mat, fwd=d, up=side, p=0.7)


def fist(bm, c, size, fwd=(0, -1, 0), knuckles=(1.0, 1.1, 0.95, 0.85), mat=BONE, down=False, p=0.62):
    """Oversized carved fist; uneven knuckle row on the striking face (the bottom when knuckle-walking)."""
    w, d, h = size
    c = Vector(c)
    f = Vector(fwd).normalized()
    slab(bm, c, (w, d, h), mat, fwd=f, p=p)
    r = Vector((0, 0, 1)).cross(f).normalized()
    n = len(knuckles)
    for i, k in enumerate(knuckles):
        x = (i - (n - 1) / 2) * (w * 1.7 / n)
        face = c + f * d * 0.62 + (Vector((0, 0, -h * 0.75)) if down else Vector((0, 0, h * 0.15)))
        slab(bm, face + r * x, (w * 0.42 / n * 2 * k * 0.5 + 0.06, d * 0.42 * k, h * 0.42 * k), mat, fwd=f, p=max(p, 0.7))
    slab(bm, c - r * w * 0.95 + f * d * 0.2, (w * 0.28, d * 0.45, h * 0.32), SHADE, fwd=f, p=0.7)  # thumb


def foot(bm, c, size, toe=(0, -1, 0)):
    w, d, h = size
    slab(bm, (c[0], c[1], h), (w, d, h), BONE, fwd=toe, p=0.55, taper=(0.0, -0.18))


def barrel(bm, c, R, D, H, bands, lean=0.0, sternum=True):
    """True barrel: a dark plum core wrapped by a few wide rib bands (z, height, a0, a1, bulge) that
    droop toward the front and leave the front open for a chunky sternum plate."""
    c = Vector(c)
    up = Vector((0, math.sin(lean), math.cos(lean)))
    slab(bm, c, (R * 0.84, D * 0.84, H * 0.5), PLUM, up=up, p=0.7)
    for z, h, a0, a1, bulge in bands:
        n = 30
        path = []
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            s = 1 + bulge
            front = max(0.0, math.cos(a))
            local = Vector((R * s * math.sin(a), -D * s * math.cos(a), z - 0.28 * front * h))
            path.append(c + Vector((local.x, local.y, 0)) + up * local.z)
        thick = 0.17
        start = w3.snap(bm)
        w3.sweep(bm, path, lambda t: 1.0,
                 shape=lambda th, t, hh=h: (thick * (hh * 0.5)) / math.sqrt((thick * math.cos(th)) ** 2 + (hh * 0.5 * math.sin(th)) ** 2),
                 segs=14, front=(0, 0, 1))
        w3.mark(bm, start, BONE)
    if sternum:
        slab(bm, c + Vector((0, -D * 1.02, 0)) + up * 0.05, (0.36, 0.2, H * 0.42), SHADE, up=up, p=0.55, taper=(-0.25, 0))
    slab(bm, c + Vector((0, D * 0.98, 0)), (0.3, 0.24, H * 0.5), SHADE, up=up, p=0.6)  # spine


def skull(bm, c, s):
    """Carved crooked skull: dome, brow shelf, cheekbones, angled plum sockets with ember slits, a
    nose notch, upper teeth, and the separate huge lantern jaw under a visible gap."""
    c = Vector(c)
    tilt = math.radians(s.get("tilt", 0))
    up = Vector((math.sin(tilt), 0, math.cos(tilt)))
    rx, ry, rz = s["dome"]
    slab(bm, c, (rx, ry, rz), BONE, up=up, p=0.8, taper=(0.08, 0.0))
    bw, bd, bh, broll, bover = s["brow"]
    brow_c = c + Vector((0, -ry * 0.62 - bover, rz * 0.18))
    slab(bm, brow_c, (bw, bd, bh), BONE, up=(math.sin(math.radians(broll)), 0, math.cos(math.radians(broll))), p=0.5, taper=(0.1, 0.25))
    face_y = c.y - ry * 0.9
    for side, (dx, dz, w, h, roll, size) in zip((1, -1), s["sockets"]):
        sc = Vector((c.x + dx * side, face_y, c.z + dz))
        slab(bm, sc, (w * size, 0.22, h * size), PLUM, up=(math.sin(math.radians(roll * side)), 0, math.cos(math.radians(roll * side))),
             p=0.55, taper=(0.3, 0.0))
        px, pz = s.get("look", (0.0, 0.0))
        slab(bm, sc + Vector((px * side * 0.0 + px, -0.2, pz - h * size * 0.15)), (w * size * 0.42, 0.06, h * size * 0.16), EMBER, p=0.6)
    for side, k in zip((1, -1), s["cheeks"]):
        slab(bm, (c.x + side * rx * 0.78, c.y - ry * 0.55, c.z - rz * 0.5), (0.42 * k, 0.4 * k, 0.32 * k), BONE, p=0.55)
    slab(bm, (c.x, face_y + 0.02, c.z - rz * 0.42), (0.14, 0.15, 0.17), PLUM, p=0.6, taper=(-0.6, 0))  # nose notch
    for i, x in enumerate((-0.32, -0.1, 0.12, 0.33)):  # upper teeth under the cheek line
        slab(bm, (c.x + x, c.y - ry * 0.72, c.z - rz * 0.86), (0.1, 0.1, 0.15 + 0.03 * (i % 2)), BONE, p=0.6)
    jw, jd, jh, drop, jut, skew, jroll, missing = s["jaw"]
    jc = Vector((c.x + skew, c.y - jut, c.z - rz - drop - jh))
    jup = (math.sin(math.radians(jroll)), 0, math.cos(math.radians(jroll)))
    slab(bm, jc, (jw, jd, jh), BONE, up=jup, p=0.55, taper=(-0.22, -0.12))  # the lantern jaw: wider at the chin
    slab(bm, jc + Vector((0, -jd * 0.15, jh * 0.62)), (jw * 0.72, jd * 0.62, jh * 0.32), PLUM, up=jup, p=0.6)  # mouth cavity
    n = 6
    for i in range(n):
        if i == missing:
            continue
        x = (i - (n - 1) / 2) * (jw * 1.5 / n)
        tall = 0.2 + 0.06 * ((i * 7) % 3)
        slab(bm, jc + Vector((x, -jd * 0.72, jh * 0.85)), (jw * 0.11, 0.12, tall), BONE, up=jup, p=0.6)


def arm(bm, shoulder, elbow, wrist, r, gaps=(0.36, 0.3), fist_c=None, fist_size=(0.7, 0.6, 0.6), fist_fwd=(0, -1, 0), down=True):
    """Upper bone, a big elbow gap, a broad forearm (thicker toward the wrist), a wrist gap, the fist."""
    s, e, w = Vector(shoulder), Vector(elbow), Vector(wrist)
    d1, d2 = (e - s).normalized(), (w - e).normalized()
    bone(bm, s, e - d1 * gaps[0], r, flare=0.5)
    bone(bm, e + d2 * gaps[0] * 0.3, w - d2 * gaps[1], r * 1.18, flare=0.45, squash=0.8)
    fist(bm, fist_c or (w + d2 * 0.4), fist_size, fwd=fist_fwd, down=down)


def leg(bm, hip, knee, ankle, r, foot_c, foot_size, gap=0.32):
    h, k, a = Vector(hip), Vector(knee), Vector(ankle)
    d1, d2 = (k - h).normalized(), (a - k).normalized()
    bone(bm, h, k - d1 * gap * 0.5, r, flare=0.45)
    bone(bm, k + d2 * gap * 0.5, a, r * 0.92, flare=0.45)
    foot(bm, foot_c, foot_size)


def shoulder_cap(bm, c, size, roll=0.0):
    slab(bm, c, size, BONE, up=(math.sin(math.radians(roll)), 0, math.cos(math.radians(roll))), p=0.55, taper=(-0.1, 0))


def pelvis(bm, c, size):
    slab(bm, c, size, SHADE, p=0.6, taper=(0.25, 0))


def a_knuckle_bruiser(bm):
    """Lowest stance: skull nested low and forward between high shoulders, huge brow, medium jaw,
    compact forward-tilted barrel, the widest fists planted on their knuckles."""
    barrel(bm, (0, 0.25, 3.55), 1.35, 1.05, 1.85, [(0.62, 0.62, 0.45, 5.83, 0.02), (-0.08, 0.6, 0.45, 5.83, 0.06), (-0.75, 0.48, 0.55, 5.3, 0.0)], lean=-0.22)
    skull(bm, (0.05, -0.55, 4.95), {
        "dome": (1.0, 0.95, 0.82), "tilt": -5, "brow": (1.12, 0.36, 0.3, 4, 0.12),
        "sockets": [(0.42, -0.05, 0.27, 0.22, 10, 1.0), (0.4, 0.0, 0.3, 0.27, -4, 1.12)],
        "cheeks": (1.0, 0.82), "look": (0.03, 0.0),
        "jaw": (0.95, 0.62, 0.36, 0.14, 0.38, 0.06, 3, 4)})
    shoulder_cap(bm, (1.45, 0.25, 4.45), (0.62, 0.55, 0.4), roll=-12)
    shoulder_cap(bm, (-1.4, 0.25, 4.3), (0.55, 0.5, 0.36), roll=10)
    slab(bm, (0, 0.55, 2.2), (0.32, 0.3, 0.2), SHADE, p=0.6)  # one chunky vertebra in a big gap
    pelvis(bm, (0, 0.45, 1.65), (0.92, 0.6, 0.34))
    arm(bm, (1.7, 0.2, 4.3), (2.15, 0.0, 3.05), (2.15, -0.45, 1.65), 0.3, fist_c=(2.15, -0.7, 0.72), fist_size=(0.82, 0.72, 0.62))
    arm(bm, (-1.65, 0.2, 4.15), (-2.0, 0.05, 3.0), (-2.0, -0.35, 1.75), 0.28, fist_c=(-2.0, -0.55, 0.85), fist_size=(0.68, 0.6, 0.55))
    leg(bm, (0.55, 0.45, 1.35), (0.72, 0.15, 0.85), (0.75, 0.3, 0.42), 0.27, (0.78, 0.0, 0), (0.48, 0.62, 0.22))
    leg(bm, (-0.55, 0.45, 1.35), (-0.7, 0.35, 0.88), (-0.75, 0.4, 0.42), 0.27, (-0.78, 0.12, 0), (0.46, 0.6, 0.22))


def b_lantern_maw(bm):
    """The jaw dominates: a taller crooked skull with deep sockets over a huge jutting lantern jaw;
    a heavy barrel; fists up in a stubborn guard either side of the jaw."""
    barrel(bm, (0, 0.3, 3.2), 1.38, 1.08, 1.9, [(0.6, 0.62, 0.45, 5.83, 0.03), (-0.1, 0.62, 0.45, 5.83, 0.07), (-0.78, 0.5, 0.5, 5.4, 0.0)], lean=-0.12)
    skull(bm, (-0.05, -0.25, 5.35), {
        "dome": (1.0, 0.92, 0.95), "tilt": 6, "brow": (1.05, 0.34, 0.28, -6, 0.1),
        "sockets": [(0.38, 0.12, 0.25, 0.3, 14, 1.0), (0.4, 0.05, 0.27, 0.24, -8, 1.08)],
        "cheeks": (0.95, 1.0), "look": (0.0, 0.03),
        "jaw": (1.22, 0.78, 0.5, 0.16, 0.55, -0.06, -3, 1)})
    shoulder_cap(bm, (1.45, 0.3, 4.15), (0.55, 0.5, 0.36), roll=-10)
    shoulder_cap(bm, (-1.45, 0.3, 4.05), (0.55, 0.5, 0.36), roll=8)
    slab(bm, (0, 0.6, 1.95), (0.3, 0.28, 0.2), SHADE, p=0.6)
    pelvis(bm, (0, 0.5, 1.45), (0.9, 0.6, 0.32))
    arm(bm, (1.7, 0.25, 4.0), (2.05, -0.25, 2.75), (1.75, -0.95, 3.35), 0.28, fist_c=(1.65, -1.1, 3.75), fist_size=(0.66, 0.6, 0.6), fist_fwd=(0, -0.3, 1), down=False)
    arm(bm, (-1.7, 0.25, 3.9), (-2.05, -0.1, 2.65), (-1.8, -0.7, 2.25), 0.28, fist_c=(-1.75, -0.95, 2.0), fist_size=(0.62, 0.58, 0.56), down=False)
    leg(bm, (0.55, 0.5, 1.2), (0.75, 0.2, 0.75), (0.78, 0.35, 0.4), 0.27, (0.8, 0.05, 0), (0.48, 0.62, 0.22))
    leg(bm, (-0.55, 0.5, 1.2), (-0.72, 0.45, 0.78), (-0.78, 0.45, 0.4), 0.27, (-0.8, 0.18, 0), (0.46, 0.6, 0.22))


def c_crooked_tank(bm):
    """Most stubborn: a broader, lopsided barrel (a merged rib on the left, a missing gap), one
    oversized right shoulder and fist, the jaw skewed and set, the skull cocked toward the big arm."""
    barrel(bm, (0.1, 0.25, 3.4), 1.6, 1.15, 2.0, [(0.7, 0.62, 0.45, 5.83, 0.04), (-0.05, 0.6, 0.45, 3.2, 0.08), (-0.05, 1.25, 3.2, 5.83, 0.04), (-0.8, 0.5, 0.55, 3.0, 0.0)], lean=-0.18)
    skull(bm, (-0.2, -0.45, 5.15), {
        "dome": (0.98, 0.92, 0.85), "tilt": -12, "brow": (1.1, 0.36, 0.3, 10, 0.12),
        "sockets": [(0.4, 0.0, 0.28, 0.2, 18, 1.0), (0.42, 0.08, 0.28, 0.27, -6, 1.1)],
        "cheeks": (0.75, 1.05), "look": (-0.04, -0.02),
        "jaw": (1.05, 0.66, 0.42, 0.12, 0.42, 0.2, -8, 2)})
    shoulder_cap(bm, (-1.65, 0.2, 4.7), (0.85, 0.7, 0.5), roll=14)  # the oversized shoulder (character's right)
    shoulder_cap(bm, (1.55, 0.3, 4.15), (0.5, 0.48, 0.34), roll=-8)
    slab(bm, (0.05, 0.6, 2.1), (0.34, 0.3, 0.22), SHADE, p=0.6)
    pelvis(bm, (0.05, 0.5, 1.55), (0.95, 0.62, 0.34))
    arm(bm, (-1.95, 0.15, 4.45), (-2.3, -0.1, 3.0), (-2.25, -0.5, 1.75), 0.34, fist_c=(-2.2, -0.75, 0.82), fist_size=(0.92, 0.8, 0.7))
    arm(bm, (1.8, 0.25, 4.0), (2.05, 0.05, 2.9), (1.95, -0.4, 1.9), 0.26, fist_c=(1.9, -0.6, 1.4), fist_size=(0.58, 0.54, 0.5))
    leg(bm, (0.6, 0.5, 1.3), (0.78, 0.2, 0.8), (0.82, 0.35, 0.42), 0.28, (0.85, 0.05, 0), (0.5, 0.64, 0.22))
    leg(bm, (-0.5, 0.5, 1.3), (-0.75, 0.4, 0.84), (-0.82, 0.42, 0.42), 0.28, (-0.85, 0.15, 0), (0.5, 0.64, 0.22))


# Round 2b (after A-C read as blocky robots/golems): rounder carved vinyl forms (p ~0.75-0.85), a
# bigger skull whose dome rises above the brow, ribs sweeping diagonally down to a tapered sternum,
# one thick bone per leg segment, knuckles facing forward (not paws on the ground), the pelvis tucked
# under the barrel, and an overall size matched to the other three monsters.


def rbarrel(bm, c, R, D, H, bands, lean=-0.2, droop=0.38):
    """Rounder barrel: ribs (z, height, a0, a1) sweep down toward the front and thin toward the sternum."""
    c = Vector(c)
    up = Vector((0, math.sin(lean), math.cos(lean)))
    slab(bm, c, (R * 0.86, D * 0.86, H * 0.5), PLUM, up=up, p=0.85)
    for z, h, a0, a1 in bands:
        path, hs = [], []
        for i in range(BAND_N + 1):
            a = a0 + (a1 - a0) * i / BAND_N
            front = max(0.0, math.cos(a))
            path.append(c + Vector((R * math.sin(a), -D * math.cos(a), 0)) + up * (z - droop * front ** 1.5))
            hs.append(h * (1 - 0.45 * front ** 2))
        thick = 0.18
        start = w3.snap(bm)
        w3.sweep(bm, path, lambda t: 1.0, segs=BAND_SEGS, front=(0, 0, 1),
                 shape=lambda th, t, hs=hs: (thick * hs[min(BAND_N, round(t * BAND_N))] * 0.5)
                 / math.sqrt((thick * math.cos(th)) ** 2 + (hs[min(BAND_N, round(t * BAND_N))] * 0.5 * math.sin(th)) ** 2))
        w3.mark(bm, start, BONE)
    slab(bm, c + Vector((0, -D * 1.0, 0)) + up * -0.05, (0.3, 0.18, H * 0.4), SHADE, up=up, p=0.75, taper=(-0.35, 0))
    slab(bm, c + Vector((0, D * 0.96, 0)), (0.28, 0.22, H * 0.48), SHADE, up=up, p=0.75)


def rskull(bm, c, dome, tilt, brow, sockets, cheeks, jaw, look=(0.0, 0.0), missing=2, jaw_bm=None, brow_bm=None, eye_bms=None, ember=(0.45, 0.2)):
    """Rounder carved skull: the dome rises above a brow shelf; deep angled sockets with ember slits;
    a big separate lantern jaw (w, d, h, drop, jut, skew, roll) under a visible gap."""
    c = Vector(c)
    t = math.radians(tilt)
    up = Vector((math.sin(t), 0, math.cos(t)))
    rx, ry, rz = dome
    slab(bm, c, (rx, ry, rz), BONE, up=up, p=0.85, taper=(0.06, 0.0))
    bw, bd, bh, broll = brow
    slab(brow_bm or bm, c + Vector((0, -ry * 0.72, rz * 0.1)), (bw, bd, bh), BONE,
         up=(math.sin(math.radians(broll)), 0, math.cos(math.radians(broll))), p=0.68, taper=(0.12, 0.3))
    face_y = c.y - ry * 0.88
    for i, (side, (dx, dz, w, h, roll)) in enumerate(zip((1, -1), sockets)):
        sc = Vector((c.x + dx * side, face_y, c.z + dz))
        sup = (math.sin(math.radians(roll * side)), 0, math.cos(math.radians(roll * side)))
        slab(bm, sc, (w, 0.24, h), PLUM, up=sup, p=0.65, taper=(0.35, 0.0))
        slab(eye_bms[i] if eye_bms else bm, sc + Vector((look[0], -0.22, look[1] - h * 0.1)),
             (w * ember[0], 0.06, max(0.05, h * ember[1])), EMBER, up=sup, p=0.6)
    for side, k in zip((1, -1), cheeks):
        slab(bm, (c.x + side * rx * 0.74, c.y - ry * 0.52, c.z - rz * 0.52), (0.4 * k, 0.4 * k, 0.3 * k), BONE, p=0.7)
    slab(bm, (c.x, face_y + 0.03, c.z - rz * 0.38), (0.13, 0.14, 0.16), PLUM, p=0.65, taper=(-0.6, 0))
    for i, x in enumerate((-0.3, -0.1, 0.1, 0.3)):
        slab(bm, (c.x + x, c.y - ry * 0.7, c.z - rz * 0.86), (0.09, 0.1, 0.14 + 0.03 * (i % 2)), BONE, p=0.7)
    jw, jd, jh, drop, jut, skew, jroll = jaw
    bm = jaw_bm or bm  # the jaw can go to its own mesh (it rides X_Jaw)
    jc = Vector((c.x + skew, c.y - jut, c.z - rz - drop - jh))
    jup = (math.sin(math.radians(jroll)), 0, math.cos(math.radians(jroll)))
    slab(bm, jc, (jw, jd, jh), BONE, up=jup, p=0.7, taper=(-0.28, -0.12))
    slab(bm, jc + Vector((0, -jd * 0.12, jh * 0.62)), (jw * 0.72, jd * 0.6, jh * 0.3), PLUM, up=jup, p=0.7)
    for i in range(6):
        if i == missing:
            continue
        x = (i - 2.5) * (jw * 1.5 / 6)
        slab(bm, jc + Vector((x, -jd * 0.7, jh * 0.85)), (jw * 0.1, 0.12, 0.18 + 0.06 * ((i * 7) % 3)), BONE, up=jup, p=0.7)


def rarm(bm, shoulder, elbow, wrist, r, fist_c, fist_size, fist_fwd, gaps=(0.4, 0.28)):
    s, e, w = Vector(shoulder), Vector(elbow), Vector(wrist)
    d1, d2 = (e - s).normalized(), (w - e).normalized()
    slab(bm, s, (0.52, 0.48, 0.36), BONE, p=0.75)  # shoulder cap
    bone(bm, s + d1 * 0.3, e - d1 * gaps[0], r * 1.05, flare=0.12, round_caps=True)
    bone(bm, e + d2 * gaps[0] * 0.25, w - d2 * gaps[1], r * 1.35, flare=0.1, squash=0.8, round_caps=True)
    fist(bm, fist_c, fist_size, fwd=fist_fwd, p=0.75)


def rleg(bm, hip, knee, ankle, r, foot_c, gap=0.34):
    h, k, a = Vector(hip), Vector(knee), Vector(ankle)
    d1, d2 = (k - h).normalized(), (a - k).normalized()
    bone(bm, h, k - d1 * gap * 0.5, r * 1.08, flare=0.06, round_caps=True)
    bone(bm, k + d2 * gap * 0.5, a, r * 1.15, flare=0.06, round_caps=True)
    slab(bm, (foot_c[0], foot_c[1], 0.24), (0.46, 0.64, 0.24), BONE, p=0.72, taper=(0.0, -0.15))


def rlower(bm, stance=0.5):
    slab(bm, (0, 0.4, 2.3), (0.26, 0.24, 0.16), SHADE, p=0.75)  # one vertebra in the waist gap
    slab(bm, (0, 0.35, 1.92), (0.78, 0.52, 0.3), SHADE, p=0.75, taper=(0.25, 0))
    for s in (1, -1):
        rleg(bm, (s * stance, 0.35, 1.72), (s * (stance + 0.12), 0.12, 1.02), (s * (stance + 0.15), 0.3, 0.45), 0.3,
             (s * (stance + 0.15), 0.05))


def d_maw_bruiser(bm):
    """Knuckle-walking bruiser with the lantern maw: shoulders and skull pitched forward, long heavy
    arms, fists hanging low with the knuckles forward; right fist bigger; jaw set and skewed."""
    rbarrel(bm, (0, 0.3, 3.3), 1.15, 0.92, 1.55, [(0.5, 0.5, 0.42, 5.86), (-0.08, 0.5, 0.42, 5.86), (-0.6, 0.38, 0.6, 5.1)], lean=-0.28)
    rskull(bm, (0.0, -0.5, 5.15), (1.1, 1.0, 0.95), -6, (1.02, 0.3, 0.24, 5),
           [(0.42, -0.05, 0.26, 0.17, 12), (0.4, 0.02, 0.28, 0.25, -5)], (1.0, 0.78),
           (1.05, 0.66, 0.42, 0.14, 0.48, 0.08, 4), look=(0.03, 0.0), missing=4)
    rarm(bm, (-1.35, 0.15, 4.2), (-1.8, 0.05, 2.95), (-1.85, -0.4, 1.8), 0.29, (-1.85, -0.72, 1.2), (0.72, 0.6, 0.64), (0, -1, -0.6))
    rarm(bm, (1.3, 0.15, 4.05), (1.72, 0.05, 2.9), (1.75, -0.35, 1.85), 0.27, (1.75, -0.65, 1.3), (0.62, 0.54, 0.56), (0, -1, -0.6))
    rlower(bm, 0.5)


def e_maw_guard(bm):
    """Stubborn guard: a taller skull with the biggest jaw; fists up either side of the jaw,
    one high and forward, one low; a wider stance."""
    rbarrel(bm, (0, 0.3, 3.3), 1.18, 0.95, 1.6, [(0.52, 0.52, 0.42, 5.86), (-0.1, 0.52, 0.42, 5.86), (-0.62, 0.38, 0.6, 5.1)], lean=-0.15)
    rskull(bm, (0.0, -0.3, 5.4), (1.08, 0.98, 1.0), 5, (1.0, 0.3, 0.24, -6),
           [(0.4, 0.05, 0.25, 0.24, 14), (0.42, 0.0, 0.27, 0.19, -8)], (0.8, 1.0),
           (1.18, 0.74, 0.5, 0.16, 0.5, -0.08, -3), look=(0.0, 0.03), missing=1)
    rarm(bm, (-1.38, 0.2, 4.25), (-1.85, -0.15, 3.05), (-1.6, -0.75, 3.35), 0.29, (-1.5, -1.0, 3.7), (0.66, 0.58, 0.6), (0, -0.5, 1))
    rarm(bm, (1.35, 0.2, 4.15), (1.8, -0.05, 2.95), (1.65, -0.65, 2.45), 0.27, (1.6, -0.9, 2.2), (0.6, 0.54, 0.55), (0, -1, -0.2))
    rlower(bm, 0.58)


VARIANTS_B = [
    ("D_MawBruiser", d_maw_bruiser),
    ("E_MawGuard", e_maw_guard),
]


VARIANTS = [
    ("A_KnuckleBruiser", a_knuckle_bruiser),
    ("B_LanternMaw", b_lantern_maw),
    ("C_CrookedTank", c_crooked_tank),
]


def vertex_material():
    """EEVEE review material that reads the blockout's vertex colours (for the lit lineup)."""
    mat = bpy.data.materials.new("SS_Skeleton_Blockout")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.55
    return mat


def build(name, fn, mat):
    bm = bmesh.new()
    fn(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p in mesh.polygons:
        p.use_smooth = True
        c = PAL[p.material_index][1]
        for li in p.loop_indices:
            col.data[li].color = (*c, 1.0)
        p.material_index = 0
    mesh.color_attributes.active_color = col
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("SS_Skeleton_" + name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def report(objs):
    carry = Vector((0, -1.5, 8.69))
    for o in objs:
        vs = [v.co for v in o.data.vertices]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        near = min((v - carry).length for v in vs)
        ok = lo.y >= -1.76 and hi.x - lo.x <= 6.31 and hi.z <= 8.19 and near >= 1.75 and lo.z <= 0.15
        print(f"CONTRACT {o.name}: front {lo.y:.2f} width {hi.x - lo.x:.2f} top {hi.z:.2f} low {lo.z:.2f} "
              f"carryDist {near:.2f} tris~{sum(len(p.vertices) - 2 for p in o.data.polygons)} -> {'OK' if ok else 'VIOLATION'}")


def lineup(objs, prefix="s2"):
    """Black silhouettes and a night gameplay view beside the production Werewolf, Witch and Ghost."""
    rigs = []
    for name, path in MONSTERS:
        with bpy.data.libraries.load(path) as (src, dst):
            dst.objects = list(src.objects)
        for o in dst.objects:
            if o is not None and o.type in ("ARMATURE", "MESH"):
                bpy.context.scene.collection.objects.link(o)
                if o.type == "ARMATURE":
                    rigs.append(o)
    row = rigs + objs
    n = len(row)
    for i, o in enumerate(row):
        o.location = ((i - (n - 1) / 2) * 6.5, 0, 0)
        o.rotation_euler = (0, 0, math.radians(-25))
    bv.camera("Cam_Lineup", (0, -60, 3.4), (90, 0, 0), ortho_scale=6.5 * n + 2)
    bv.setup_render(2400, 520, "silhouette")
    bv.render(os.path.join(RENDERS, f"{prefix}_lineup_silhouette.png"))
    g = rv.ground()
    world, lights = rv.RIGS["moonkey"]
    made = [rv.light(nm, k, loc, (0, 0, 3.4), e, c, s) for nm, k, loc, e, c, s in lights]
    rv.setup(1920, 640, world)
    rv.camera((0, -44, 15), (0, 1, 2.6), lens=32)
    rv.render(os.path.join(RENDERS, f"{prefix}_lineup_night.png"))
    for o in made + [g]:
        bpy.data.objects.remove(o, do_unlink=True)
    for o in objs:
        o.location = (0, 0, 0)
        o.rotation_euler = (0, 0, 0)


def main():
    bv.require_background()
    os.makedirs(RENDERS, exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bv.reset_scene()
    mat = vertex_material()
    sub = "--b" in sys.argv
    objs = [build(name, fn, mat) for name, fn in (VARIANTS_B if sub else VARIANTS)]
    report(objs)
    w3.RENDERS = RENDERS
    w3.render_row(objs, "s2b" if sub else "s2", center_z=3.3)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT.replace(".blend", "b.blend") if sub else BLEND_OUT)
    lineup(objs, "s2b" if sub else "s2")
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
