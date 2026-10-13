"""Crooked Suburb pass 2: hero upgrades, ground art, district dressing and the woods.

Every function returns kit2_common.Asset objects (Blender units, front = -Y, origin at the base
centre unless noted). Ground pieces sit at or just above Z = 0 (stones up to ~0.16) and the ground
tiles dip below it, so gameplay collision stays the flat layout floor.
"""

import math
import random
import zlib

import bmesh
from mathutils import Vector

from build_kit import blob, box, curl, cyl, deform, sphere, tube
from kit2_common import Asset
from kit2_houses import half_disc, join, loft_spire, window, door

TAU = math.pi * 2


# ------------------------------------------------------------------------------------------------
# Small geometry helpers
# ------------------------------------------------------------------------------------------------


def prism(poly, z0, z1):
    """A closed prism from a 2D polygon (counter-clockwise) between z0 and z1."""
    bm = bmesh.new()
    bottom = [bm.verts.new((x, y, z0)) for x, y in poly]
    top = [bm.verts.new((x, y, z1)) for x, y in poly]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    return bm


def inset(poly, k):
    cx = sum(p[0] for p in poly) / len(poly)
    cy = sum(p[1] for p in poly) / len(poly)
    return [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in poly]


def stone(a, poly, rnd, swatch, h=(0.08, 0.15), gap=0.86, base=0.02):
    """One paving stone: the polygon shrunk toward its centre (grout gap), a random height and a
    tiny tilt so the paving catches light unevenly."""
    p = inset(poly, gap)
    top = base + rnd.uniform(*h)
    bm = prism(p, base - 0.02, top)
    tilt = (rnd.uniform(-1.5, 1.5), rnd.uniform(-1.5, 1.5))
    cx = sum(q[0] for q in p) / len(p)
    cy = sum(q[1] for q in p) / len(p)
    bmesh.ops.translate(bm, verts=bm.verts, vec=(-cx, -cy, 0))
    a.add(bm, swatch, (cx, cy, 0), (tilt[0], tilt[1], 0), uv="face")


def polar_stones(a, r0, r1, ring_w, seg_len, rnd, pick, angle0=0.0, angle1=TAU, jitter=0.18, base=0.02):
    rings = max(1, int((r1 - r0) / ring_w))
    for ri in range(rings):
        ra = r0 + (r1 - r0) * ri / rings
        rb = r0 + (r1 - r0) * (ri + 1) / rings
        rm = (ra + rb) / 2
        span = angle1 - angle0
        segs = max(3, int(span * rm / seg_len))
        off = rnd.uniform(0, 1) * span / segs
        for si in range(segs):
            t0 = angle0 + off + span * si / segs
            t1 = t0 + span / segs
            if angle1 - angle0 < TAU - 1e-3:
                t0 = max(angle0, min(angle1, t0))
                t1 = max(angle0, min(angle1, t1))
                if t1 - t0 < 0.01:
                    continue
            j = lambda r: r + rnd.uniform(-jitter, jitter)  # noqa: E731
            poly = [
                (j(ra) * math.cos(t0), j(ra) * math.sin(t0)),
                (j(ra) * math.cos(t1), j(ra) * math.sin(t1)),
                (j(rb) * math.cos(t1), j(rb) * math.sin(t1)),
                (j(rb) * math.cos(t0), j(rb) * math.sin(t0)),
            ]
            stone(a, poly, rnd, pick(ri, si, (t0 + t1) / 2, rm), base=base)


def rect_stones(a, x0, x1, y0, y1, sx, sy, rnd, pick, jitter=0.15, bond=True, gap=0.86, h=(0.08, 0.15)):
    rows = max(1, int(round((y1 - y0) / sy)))
    for r in range(rows):
        ya = y0 + (y1 - y0) * r / rows
        yb = y0 + (y1 - y0) * (r + 1) / rows
        off = (sx / 2 if (bond and r % 2) else 0) + rnd.uniform(-0.2, 0.2)
        x = x0 - off
        while x < x1:
            w = sx * rnd.uniform(0.75, 1.3)
            xa, xb = max(x0, x), min(x1, x + w)
            x += w
            if xb - xa < 0.25:
                continue
            j = lambda v: v + rnd.uniform(-jitter, jitter)  # noqa: E731
            poly = [(j(xa), j(ya)), (j(xb), j(ya)), (j(xb), j(yb)), (j(xa), j(yb))]
            stone(a, poly, rnd, pick(r, x), h=h, gap=gap)


def tuft(a, x, y, rnd, swatch="grass_moss", h=0.7, n=5):
    for i in range(n):
        ang = rnd.uniform(0, 360)
        blade = deform(cyl(0.09, 0.0, h * rnd.uniform(0.6, 1.2), 3), lean=(rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25)))
        a.add(blade, swatch, (x + rnd.uniform(-0.25, 0.25), y + rnd.uniform(-0.25, 0.25), h * 0.5), (0, 0, ang))


def leaf(a, x, y, z, rnd, swatch="leaves_amber", s=0.35):
    lf = deform(cyl(s, s * 0.2, 0.04, 5), taper=(1, 1))
    a.add(lf, swatch, (x, y, z), (rnd.uniform(-8, 8), rnd.uniform(-8, 8), rnd.uniform(0, 360)), uv="face")


def lantern_cage(a, x, y, z, glass="candle_glow", s=1.0):
    a.add(box(0.8 * s, 0.8 * s, 1.0 * s, bevel=0.05), "charcoal_iron", (x, y, z))
    a.add(box(0.6 * s, 0.85 * s, 0.75 * s), glass, (x, y, z))
    a.add(box(0.85 * s, 0.6 * s, 0.75 * s), glass, (x, y, z))
    a.add(cyl(0.62 * s, 0.08, 0.45 * s, 4), "charcoal_iron", (x, y, z + 0.7 * s), (0, 0, 45))
    a.add(curl(0.12, 0.2, 0.05), "charcoal_iron", (x, y, z + 0.95 * s))


def pumpkin(a, x, y, r, swatch="pumpkin_warm", seed=0, z=0.0, u=14, v=8, simple_stem=False):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r)
    for v in bm.verts:
        n = v.co.normalized()
        ang = math.atan2(n.y, n.x)
        k = 1 - 0.1 * (1 - abs(math.cos(4 * ang)))
        v.co = Vector((v.co.x * k, v.co.y * k, v.co.z * 0.74))
    a.add(bm, swatch, (x, y, z + r * 0.74))
    if simple_stem:
        a.add(deform(cyl(0.09, 0.05, 0.32, 5), lean=(0.06, 0)), "plum_bark", (x, y, z + r * 1.5))
    else:
        a.add(curl(0.12, 0.14, 0.07, turns=0.8, sides=5), "plum_bark", (x, y, z + r * 1.42), (0, 0, seed * 70))


# ------------------------------------------------------------------------------------------------
# Heroes
# ------------------------------------------------------------------------------------------------


def pumpkin_shrine2():
    """The objective's stage. Collider tiers unchanged (outer r 8 x 0.6, inner r 6.6 x 1.0), pumpkin
    home at Z 1.1. A star-inlaid dais, gold ring, curled cradle arms rising into an open iron crown
    with a hanging shrine lamp, four lantern pillars on the diagonals and low candle clusters."""
    a = Asset("CS_PumpkinShrine2", budget=11000)
    a.collision = "layout dais colliders (two tiers); mesh CanCollide off (arms, crown, pillars never block the pumpkin)"
    rnd = random.Random(31)
    a.add(cyl(8.0, 7.8, 0.6, 32, bevel=0.06), "moss_stone", (0, 0, 0.3))
    for i in range(16):  # carved rim panels
        t = i / 16 * TAU + TAU / 32
        a.add(box(2.2, 0.25, 0.32, bevel=0.04), "stone_dark", (math.cos(t) * 7.92, math.sin(t) * 7.92, 0.3), (0, 0, math.degrees(t) + 90))
    a.add(cyl(6.6, 6.45, 0.42, 32, bevel=0.05), "marble_pale", (0, 0, 0.79))
    # Star inlay: eight paving petals between r 2.2 and 6.2, alternating stone tones.
    polar_stones(a, 2.3, 6.2, 1.3, 1.25, rnd, lambda ri, si, t, rm: "bone_stone" if int((t / TAU) * 8 + 0.5) % 2 == 0 else "cobble_warm", jitter=0.05, base=0.99)
    # Gold ring the pumpkin rests in, and gold curl inlays radiating from it.
    ring = [Vector((math.cos(t) * 1.95, math.sin(t) * 1.95, 1.06)) for t in [i / 32 * TAU for i in range(33)]]
    a.add(tube(ring, 0.13, 6), "old_gold")
    a.add(cyl(1.7, 1.7, 0.1, 24), "old_gold", (0, 0, 1.04))
    for i in range(8):
        t = i / 8 * TAU
        c = curl(0.0001, 0.38, 0.05, turns=1.1, sides=4)
        a.add(c, "old_gold", (math.cos(t) * 3.0, math.sin(t) * 3.0, 1.04), (90, 0, math.degrees(t) + 90))
    # Cradle arms (diagonals) rising into an open crown with the shrine lamp.
    crown_r, crown_z = 1.1, 7.2
    for i in range(4):
        ang = math.radians(45 + i * 90)
        base = Vector((math.cos(ang) * 2.3, math.sin(ang) * 2.3, 1.0))
        knee = Vector((math.cos(ang) * 2.9, math.sin(ang) * 2.9, 4.0))
        top = Vector((math.cos(ang) * crown_r, math.sin(ang) * crown_r, crown_z))
        pts = [base + (knee - base) * t for t in (0, 0.5)] + [knee] + [knee + (top - knee) * t + Vector((0, 0, math.sin(t * math.pi) * 1.2)) for t in (0.33, 0.66, 1.0)]
        a.add(tube(pts, [0.16, 0.15, 0.14, 0.12, 0.1, 0.09], 6), "charcoal_iron")
        a.add(curl(0.2, 0.55, 0.11, turns=1.2), "charcoal_iron", tuple(base), (0, 0, math.degrees(ang) + 180))
        a.add(curl(0.1, 0.35, 0.07, turns=1.1), "old_gold", tuple(knee + Vector((0, 0, 0.1))), (0, 0, math.degrees(ang)))
    crown = [Vector((math.cos(t) * crown_r, math.sin(t) * crown_r, crown_z)) for t in [i / 16 * TAU for i in range(17)]]
    a.add(tube(crown, 0.09, 5), "old_gold")
    a.add(curl(0.5, 0.45, 0.1), "old_gold", (0, 0, crown_z + 0.1))
    a.add(cyl(0.03, 0.03, 0.9, 4), "charcoal_iron", (0, 0, crown_z - 0.45))
    lantern_cage(a, 0, 0, crown_z - 1.35, "candle_glow", 0.75)
    # Lantern pillars on the diagonals (outer tier) and low candle clusters on the cardinals.
    for i in range(4):
        ang = math.radians(45 + i * 90)
        px, py = math.cos(ang) * 7.0, math.sin(ang) * 7.0
        a.add(deform(box(0.8, 0.8, 2.4, bevel=0.06), taper=(0.8, 0.8), lean=(0.08, 0)), "bone_stone", (px, py, 0.6 + 1.2))
        a.add(box(1.05, 1.05, 0.25, bevel=0.04), "marble_pale", (px, py, 3.05))
        lantern_cage(a, px, py, 3.75, "candle_glow", 0.7)
    for i in range(4):
        ang = math.radians(i * 90)
        cx, cy = math.cos(ang) * 5.4, math.sin(ang) * 5.4
        for k, (dx, dy, hh) in enumerate(((0, 0, 0.9), (0.35, 0.2, 0.6), (-0.3, 0.28, 0.45))):
            a.add(cyl(0.16, 0.15, hh, 8), "aged_cream", (cx + dx, cy + dy, 1.0 + hh / 2))
            a.add(deform(cyl(0.1, 0.01, 0.3, 6), lean=(0.04, 0)), "candle_glow", (cx + dx, cy + dy, 1.0 + hh + 0.14))
    a.socket("PumpkinHome", (0, 0, 1.1))
    a.socket("ObjectiveLight", (0, 0, 4.0))
    return a


def quoins(a, x, y, z0, z1, rnd, swatch="bone_stone", size=0.9):
    z = z0 + 0.35
    i = 0
    while z < z1 - 0.3:
        w = size * (1.4 if i % 2 else 1.0)
        a.add(box(w, w * 0.95, 0.55, bevel=0.06), swatch, (x, y, z), uv="face")
        z += 0.62
        i += 1


def bell_tower2():
    """Hero landmark (footprint 15.5 square, collider 44 tall). A stone plinth with entrance steps
    and door lanterns, a leaning twisting plaster shaft with stone quoins, tall arched windows,
    the crooked clock, a curled balcony, an open belfry with two bells, corner pinnacles and a
    lofted twisted copper spire with dormers, a curl and a crescent vane: built to read against
    the moon."""
    a = Asset("CS_BellTower2", budget=15000)
    a.collision = "layout box (15.5 x 44 x 15.5); mesh CanCollide off (MapOccluder)"
    rnd = random.Random(41)
    lean_x, lean_y, height = 1.4, -0.4, 24.0

    def at(z, x=0.0, y=0.0):
        t = max(0.0, (z - 2.0) / height)
        return (x * (1 - 0.22 * t) + lean_x * t, y * (1 - 0.22 * t) + lean_y * t, z)

    # Plinth with corner steps and an entrance stair on the front (-Y).
    a.add(box(15.5, 15.5, 2.0, bevel=0.15), "moss_stone", (0, 0, 1.0))
    rect_stones(a, -7.6, 7.6, -7.6, 7.6, 1.9, 1.6, rnd, lambda r, x: "stone_dark" if rnd.random() < 0.35 else "moss_stone", h=(0.02, 0.06), gap=0.9)
    for i, (w, dd) in enumerate(((7.0, 1.0), (6.0, 1.0))):
        a.add(box(w, dd, 2.0 - i * 0.7, bevel=0.06), "bone_stone", (0, -7.75 - dd / 2 - i * 0.0, (2.0 - i * 0.7) / 2), uv="face")
    for sx in (-1, 1):
        a.add(box(1.0, 1.0, 2.6, bevel=0.06), "bone_stone", (sx * 3.4, -8.1, 1.3))
        lantern_cage(a, sx * 3.4, -8.1, 3.2, "candle_glow", 0.8)
    shaft = deform(box(13, 13, height, bevel=0.2), taper=(0.78, 0.78), lean=(lean_x, lean_y), twist=5)
    a.add(shaft, "teal_plaster", (0, 0, 2.0 + height / 2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b = deform(box(2.2, 2.2, height - 2, bevel=0.12), taper=(0.6, 0.6), lean=(lean_x * 0.9, lean_y * 0.9))
            a.add(b, "moss_stone", (sx * 6.2, sy * 6.2, 2.0 + (height - 2) / 2))
    for z in (2.6, 14.0, 25.4):
        w = 13.8 * (1 - 0.22 * (z - 2) / height)
        a.add(box(w, w, 0.6, bevel=0.08), "aged_cream", at(z))
        a.add(box(w + 0.5, w + 0.5, 0.25, bevel=0.04), "stone_dark", at(z - 0.42))
    # Tall arched windows on the sides and back, two levels.
    for face, rot in ((( 1, 0), 90), ((-1, 0), -90), ((0, 1), 180)):
        for z in (7.5, 16.5):
            fx, fy, _ = at(z, face[0] * 6.25, face[1] * 6.25)
            window(a, "arch", (fx, fy, 0), rot, z, rnd.random() < 0.7 or "dim", "bone_stone", None, 1.15)
    # Front: door, round window, clock.
    dx, dy, _ = at(2.0, 0.0, -6.5)
    door(a, (dx, dy, 0), 0, 0, 2.0, 3.0, 4.8, "door_plum", "bone_stone", True)
    rx, ry, _ = at(10.5, 0.0, -6.4)
    window(a, "round", (rx, ry, 0), 0, 10.5, True, "bone_stone", None, 1.1)
    zc = 19.0
    fx, fy, _ = at(zc, 0.0, -6.5)
    a.add(cyl(3.5, 3.5, 0.5, 28), "aged_cream", (fx, fy - 0.45, zc), (90, 0, 0))
    a.add(cyl(3.0, 3.0, 0.2, 28), "bone_white", (fx, fy - 0.75, zc), (90, 0, 0))
    a.add(cyl(3.75, 3.75, 0.3, 28), "old_gold", (fx, fy - 0.35, zc), (90, 0, 0))
    for i in range(12):
        ang = math.radians(i * 30)
        a.add(box(0.22, 0.2, 0.5 if i % 3 else 0.85), "charcoal_iron", (fx + math.sin(ang) * 2.45, fy - 0.86, zc + math.cos(ang) * 2.45), (0, -i * 30, 0))
    a.add(box(0.3, 0.2, 2.4), "charcoal_iron", (fx + 0.5, fy - 0.95, zc + 0.95), (0, 28, 0))
    a.add(box(0.26, 0.2, 1.6), "charcoal_iron", (fx - 0.55, fy - 0.95, zc + 0.35), (0, -62, 0))
    a.add(curl(0.0001, 0.3, 0.06, turns=1.1, sides=4), "charcoal_iron", (fx + 1.1, fy - 1.0, zc + 2.0), (90, 0, 0))
    a.add(sphere(0.3, 8, 6), "old_gold", (fx, fy - 1.0, zc))
    # Balcony and belfry.
    bx, by, _ = at(26.0)
    a.add(box(13.0, 13.0, 0.6, bevel=0.08), "dark_wood", (bx, by, 26.4))
    ring = [Vector((bx + math.cos(t) * 7.2, by + math.sin(t) * 7.2, 27.7)) for t in [i / 24 * TAU for i in range(25)]]
    a.add(tube(ring, 0.1, 5), "charcoal_iron")
    for i in range(16):
        t = i / 16 * TAU
        a.add(curl(0.5, 0.32, 0.06, turns=1.0, sides=5), "charcoal_iron", (bx + math.cos(t) * 7.2, by + math.sin(t) * 7.2, 26.7), (0, 0, math.degrees(t)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            post = deform(box(1.0, 1.0, 6.6, bevel=0.06), lean=(-0.3 * sx, -0.3 * sy))
            a.add(post, "dark_wood", (bx + sx * 4.9, by + sy * 4.9, 30.0))
            pin = loft_spire(0.7, 3.2, 3, 30, (0.1 * sx, 0.1 * sy), tip=0.03, tiers=False)
            a.add(pin, "green_copper", (bx + sx * 5.6, by + sy * 5.6, 26.7))
    for k in range(4):
        arch = [Vector((-4.9 + 9.8 * t, 0, 32.5 + 1.3 * math.sin(math.pi * t))) for t in [i / 12 for i in range(13)]]
        a.add(tube(arch, 0.32, 6), "dark_wood", (bx, by, 0), (0, 0, k * 90))
    a.add(cyl(2.6, 1.2, 3.0, 20), "bell_bronze", (bx, by, 29.4))
    a.add(sphere(1.25, 16, 8), "bell_bronze", (bx, by, 30.8))
    a.add(cyl(2.7, 2.7, 0.3, 20), "bell_bronze", (bx, by, 27.9))
    a.add(cyl(1.3, 0.7, 1.6, 14), "bell_bronze", (bx + 2.6, by - 1.8, 30.4))
    a.add(sphere(0.65, 12, 6), "bell_bronze", (bx + 2.6, by - 1.8, 31.1))
    a.add(box(0.5, 9.8, 0.5), "dark_wood", (bx, by, 32.7))
    a.add(cyl(0.05, 0.05, 4.0, 4), "canvas_cream", (bx - 0.4, by, 27.2))
    # Spire: lofted, twisted, tiered copper with four little dormers and a crescent vane.
    a.add(box(11.5, 11.5, 0.5, bevel=0.06), "aged_cream", (bx, by, 33.4))
    spire = loft_spire(6.6, 13.0, 8, 34, (-1.9, 1.0), tip=0.05, tiers=True)
    a.add(spire, "green_copper", (bx, by, 33.6), (0, 0, 45))
    for k in range(4):
        ang = math.radians(k * 90)
        ox, oy = math.sin(ang) * 3.7, -math.cos(ang) * 3.7
        dz = 36.2
        a.add(box(1.4, 1.6, 1.6, bevel=0.05), "slate_roof", (bx + ox, by + oy, dz), (0, 0, k * 90))
        window(a, "round", (bx + ox * 1.22, by + oy * 1.22, 0), k * 90, dz, "dim", "aged_cream", None, 0.42)
    tip = (bx - 1.9, by + 1.0, 33.6 + 13.6)
    a.add(cyl(0.07, 0.07, 2.6, 5), "charcoal_iron", (tip[0], tip[1], tip[2] + 1.2))
    a.add(curl(1.2, 1.0, 0.16), "charcoal_iron", (tip[0], tip[1], tip[2] + 0.3))
    a.add(half_disc(0.8, 0.12, 10), "old_gold", (tip[0], tip[1], tip[2] + 3.2), (0, 200, 0))
    a.socket("BellSocket", (bx, by, 30.0))
    return a


def terrace():
    """Bell Tower terrace (layout box 40 x 5 x 10 plus two 8-long ramps at x +-25): a buttressed
    retaining wall with a stone coping, flagstone top, wide stone stairs rising inward at both
    ends, ivy and a cracked plaque. Front (-Y) faces the plaza when placed with yaw 180."""
    a = Asset("CS_Terrace", budget=9000)
    a.collision = "layout terrace box + ramp wedges; mesh CanCollide off"
    rnd = random.Random(51)
    a.add(box(40.0, 10.0, 4.6, bevel=0.1), "moss_stone", (0, 0, 2.3))
    # Wall courses on the front face: staggered blocks.
    for row in range(5):
        z = 0.45 + row * 0.9
        x = -20.0 + (0.9 if row % 2 else 0.0)
        while x < 20.0:
            w = rnd.uniform(1.6, 2.6)
            xb = min(20.0, x + w)
            a.add(box(xb - x - 0.12, 0.3, 0.8, bevel=0.05), rnd.choice(["moss_stone", "stone_dark", "moss_stone"]), ((x + xb) / 2, -5.05, z), uv="face")
            x = xb
    for i in range(7):  # buttress piers
        x = -18 + i * 6
        a.add(deform(box(1.4, 0.7, 5.2, bevel=0.08), taper=(0.8, 0.7)), "bone_stone", (x, -5.3, 2.6), uv="face")
    a.add(box(40.6, 1.2, 0.4, bevel=0.06), "bone_stone", (0, -4.6, 4.8), uv="face")  # coping
    rect_stones(a, -19.6, 19.6, -4.0, 4.8, 2.4, 2.0, rnd, lambda r, x: rnd.choice(["cobble_violet", "cobble_warm", "bone_stone"]), h=(0.04, 0.1), gap=0.9)
    for stair_sign in (-1, 1):
        for k in range(10):  # 8 long, 5 high: rises toward the terrace
            h = 0.5 * (k + 1)
            x = stair_sign * (28.0 - 0.8 * k - 0.4)
            a.add(box(0.85, 10.0, h, bevel=0.04), "bone_stone" if k % 2 else "moss_stone", (x, 0, h / 2), uv="face")
        # Wedge cheek walls beside the stairs, rising with them, capped by stepped coping.
        for yy in (-5.15, 5.15):
            poly = [(stair_sign * 28.3, 0.0), (stair_sign * 20.0, 0.0), (stair_sign * 20.0, 5.3), (stair_sign * 28.3, 0.7)]
            if stair_sign < 0:
                poly = list(reversed(poly))
            cheek = prism(poly, -0.3, 0.3)
            a.add(cheek, "moss_stone", (0, yy, 0), (90, 0, 0), uv="face")
            for k in range(8):
                x = 27.7 - k
                a.add(box(1.05, 0.75, 0.3, bevel=0.04), "bone_stone", (stair_sign * x, yy, 0.7 + (28.3 - x) * 0.554 + 0.1), uv="face")
    for i in range(9):  # ivy clumps on the wall
        x = rnd.uniform(-18, 18)
        a.add(blob(rnd.uniform(0.7, 1.3), 1, (1.3, 0.4, 1.0), 0.18, rnd.randint(0, 99)), "moss_foliage", (x, -5.15, rnd.uniform(1.5, 4.2)))
    a.add(box(3.4, 0.2, 1.4, bevel=0.06), "old_gold", (0, -5.3, 2.4), uv="face")
    a.add(box(3.0, 0.1, 1.0), "stone_dark", (0, -5.42, 2.4))
    return a


def root_pillar(a, x, rnd, h=10.5):
    a.add(deform(box(2.4, 2.4, h, bevel=0.12), taper=(0.8, 0.8), lean=(0.3 * (1 if x > 0 else -1), 0)), "moss_stone", (x, 0, h / 2), uv="face")
    for k in range(5):  # roots twisting up the stone
        ang0 = rnd.uniform(0, TAU)
        pts = []
        for i in range(10):
            t = i / 9
            ang = ang0 + t * 2.4
            r = 1.45 - 0.35 * t
            pts.append(Vector((x + math.cos(ang) * r, math.sin(ang) * r, 0.1 + t * (h * rnd.uniform(0.6, 0.95)))))
        a.add(tube(pts, [0.32 * (1 - 0.7 * i / 9) for i in range(10)], 6), "root_bark")
    a.add(box(3.0, 3.0, 0.5, bevel=0.06), "bone_stone", (x + 0.3 * (1 if x > 0 else -1), 0, h + 0.25))


def woods_gate2():
    """The Old Gate to the Woods (footprint 21 x 3.4, collider 21 x 13 x 3.4): root-wrapped stone
    pillars, a crooked closed double iron gate, a curled arch with a crescent moon and two
    hanging lanterns, roots spilling over the ground."""
    a = Asset("CS_WoodsGate2", budget=9000)
    a.collision = "layout box (21 x 13 x 3.4); mesh CanCollide off (MapOccluder)"
    rnd = random.Random(61)
    for sx in (-1, 1):
        root_pillar(a, sx * 8.6, rnd)
        lantern_cage(a, sx * 6.9, -0.9, 8.0, "candle_glow", 0.8)
        a.add(curl(0.6, 0.6, 0.1), "charcoal_iron", (sx * 7.8, -0.3, 9.4), (0, 0, 90 if sx < 0 else -90))
    # gate leaves: frames + bars, slightly crooked
    for side in (-1, 1):
        cx = side * 3.6
        rot = (0, side * 1.8, side * 4)
        frame = [Vector((cx - 3.4, 0, 0.4)), Vector((cx + 3.4, 0, 0.4)), Vector((cx + 3.4, 0, 8.4 + side * 0.4)), Vector((cx - 3.4, 0, 8.0 - side * 0.3)), Vector((cx - 3.4, 0, 0.4))]
        a.add(tube(frame, 0.13, 5), "charcoal_iron", (0, 0, 0))
        for i in range(8):
            x = cx - 3.0 + i * 0.86
            a.add(cyl(0.06, 0.06, 7.7, 5), "charcoal_iron", (x, 0, 4.3))
            if i % 2:
                a.add(curl(0.15, 0.26, 0.05, turns=1.0, sides=5), "charcoal_iron", (x, 0, 8.0), (0, 0, 0 if side > 0 else 180))
        for z in (2.0, 5.0):
            a.add(box(6.8, 0.1, 0.12), "charcoal_iron", (cx, 0, z))
        a.add(curl(0.0001, 1.0, 0.07, turns=1.3, sides=5), "charcoal_iron", (cx, 0, 3.5), (90, 0, 0))
    arch = [Vector((-7.6 + 15.2 * t, 0, 9.6 + 3.4 * math.sin(math.pi * t))) for t in [i / 18 for i in range(19)]]
    a.add(tube(arch, 0.2, 6), "charcoal_iron")
    arch2 = [Vector((-7.0 + 14.0 * t, 0, 9.4 + 2.4 * math.sin(math.pi * t))) for t in [i / 16 for i in range(17)]]
    a.add(tube(arch2, 0.12, 5), "charcoal_iron")
    for i in range(7):
        t = (i + 0.5) / 7
        a.add(curl(0.2, 0.32, 0.05, turns=1.1, sides=5), "charcoal_iron", (-7.0 + 14.0 * t, 0, 9.4 + 2.4 * math.sin(math.pi * t) + 0.1), (0, 0, 0 if i % 2 else 180))
    a.add(half_disc(1.2, 0.18, 12), "old_gold", (0.0, -0.05, 14.2), (0, 155, 0))
    a.add(half_disc(0.85, 0.2, 12), "far_woods", (0.25, -0.08, 14.15), (0, 155, 0))
    for sx in (-1, 1):  # roots spilling out from the pillars
        for k in range(3):
            pts = [Vector((sx * 8.6 + sx * 0.6, -0.4, 0.4)), Vector((sx * (9.6 + k * 0.7), -1.2 - k * 0.4, 0.15)), Vector((sx * (10.8 + k), -2.0 - k * 0.5, 0.05))]
            a.add(tube(pts, [0.35, 0.22, 0.1], 6), "root_bark")
    return a


def build_heroes():
    return [pumpkin_shrine2(), bell_tower2(), terrace(), woods_gate2()]


# ------------------------------------------------------------------------------------------------
# Ground
# ------------------------------------------------------------------------------------------------


def plaza_paving():
    """Lantern Plaza paving between the shrine dais (r 8) and the ring street (r 22.5): radial
    flagstones with an eight-point star of pale stone pointing at the shrine, and a curb."""
    a = Asset("CS_PlazaPaving", budget=12000)
    a.collision = "none (visual; the floor collider is flat)"
    rnd = random.Random(71)
    a.add(cyl(22.6, 22.6, 0.04, 48), "grout_dark", (0, 0, 0.0))

    def pick(ri, si, t, rm):
        k = (t / TAU) * 8
        if abs(k - round(k)) < 0.09 + 0.02 * (rm < 12):
            return "bone_stone"
        return "cobble_violet" if (ri + si) % 3 else "cobble_warm"

    polar_stones(a, 8.1, 21.8, 1.45, 1.7, rnd, pick)
    for i in range(48):
        t0, t1 = i / 48 * TAU, (i + 0.96) / 48 * TAU
        poly = [(21.8 * math.cos(t0), 21.8 * math.sin(t0)), (21.8 * math.cos(t1), 21.8 * math.sin(t1)), (22.6 * math.cos(t1), 22.6 * math.sin(t1)), (22.6 * math.cos(t0), 22.6 * math.sin(t0))]
        bm = prism(poly, 0.0, 0.2 + rnd.uniform(-0.03, 0.03))
        a.add(bm, "curb_stone", uv="face")
    return a


def ring_paving():
    """A quarter of the ring street (r 22.6 .. 38): cobbles in courses with an outer curb.
    Placed four times, turned 90 degrees each."""
    a = Asset("CS_RingPaving", budget=9000)
    a.collision = "none (visual)"
    rnd = random.Random(81)
    for i in range(12):
        t0, t1 = i / 12 * TAU / 4, (i + 1) / 12 * TAU / 4
        poly = [(22.6 * math.cos(t0), 22.6 * math.sin(t0)), (38.0 * math.cos(t0), 38.0 * math.sin(t0)), (38.0 * math.cos(t1), 38.0 * math.sin(t1)), (22.6 * math.cos(t1), 22.6 * math.sin(t1))]
        a.add(prism(list(reversed(poly)), -0.02, 0.02), "grout_dark")
    polar_stones(a, 22.7, 37.3, 1.25, 1.35, rnd, lambda ri, si, t, rm: "cobble_violet" if rnd.random() < 0.62 else ("cobble_warm" if rnd.random() < 0.8 else "curb_stone"), 0.0, TAU / 4)
    for i in range(24):
        t0, t1 = i / 24 * TAU / 4, (i + 0.94) / 24 * TAU / 4
        poly = [(37.3 * math.cos(t0), 37.3 * math.sin(t0)), (37.3 * math.cos(t1), 37.3 * math.sin(t1)), (38.1 * math.cos(t1), 38.1 * math.sin(t1)), (38.1 * math.cos(t0), 38.1 * math.sin(t0))]
        a.add(prism(poly, 0.0, 0.22 + rnd.uniform(-0.04, 0.04)), "curb_stone", uv="face")
    return a


def path_tile(name, style):
    """A 12-wide, 8-long lane tile along +Y (scaled to the lane width when placed)."""
    a = Asset(name, budget=3000)
    a.collision = "none (visual)"
    rnd = random.Random(zlib.crc32(name.encode()) & 0xFFF)
    if style == "cobble":
        a.add(box(12.0, 8.0, 0.04), "grout_dark", (0, 0, 0.0))
        rect_stones(a, -5.4, 5.4, -4.0, 4.0, 1.75, 1.35, rnd, lambda r, x: "cobble_warm" if rnd.random() < 0.55 else "cobble_violet")
        for sx in (-1, 1):  # curbs, a stone missing here and there
            y = -4.0
            while y < 4.0:
                L = rnd.uniform(1.1, 1.7)
                if rnd.random() > 0.1:
                    a.add(box(0.55, min(L, 4.0 - y) - 0.08, 0.2 + rnd.uniform(-0.03, 0.04), bevel=0.04), "curb_stone", (sx * 5.75, y + min(L, 4.0 - y) / 2, 0.1), uv="face")
                y += L
    elif style == "flag":
        a.add(box(12.0, 8.0, 0.03), "grass_dark", (0, 0, 0.0), uv="face")
        rect_stones(a, -5.6, 5.6, -4.0, 4.0, 2.6, 2.0, rnd, lambda r, x: rnd.choice(["bone_stone", "cobble_violet", "moss_stone"]), jitter=0.3, gap=0.88, h=(0.06, 0.12))
    else:  # dirt
        bm = bmesh.new()
        nx, ny = 6, 4
        verts = {}
        for i in range(nx + 1):
            for j in range(ny + 1):
                x = -6 + 12 * i / nx
                y = -4 + 8 * j / ny
                edge = abs(x) / 6
                z = 0.03 - 0.06 * max(0, 1 - abs(abs(x) - 2.2) / 1.2) + rnd.uniform(-0.01, 0.01)
                if edge > 0.9:
                    z = 0.0
                verts[i, j] = bm.verts.new((x, y, z))
        for i in range(nx):
            for j in range(ny):
                bm.faces.new((verts[i, j], verts[i + 1, j], verts[i + 1, j + 1], verts[i, j + 1]))
        a.add(bm, "dirt_path", uv=("band", 0.35, 0.7))
        for _ in range(5):
            sx = rnd.choice((-1, 1))
            tuft(a, sx * rnd.uniform(4.8, 5.9), rnd.uniform(-3.8, 3.8), rnd, rnd.choice(["grass_moss", "dead_foliage"]), h=rnd.uniform(0.4, 0.8), n=3)
        for _ in range(3):
            leaf(a, rnd.uniform(-5.5, 5.5), rnd.uniform(-3.9, 3.9), 0.06, rnd, rnd.choice(["leaves_amber", "leaves_plum"]))
    return a


def ground_tile(name, seed, leafy=False):
    """A 40 x 40 ground tile: patches of dark grass, moss, bare dirt and fallen leaves, gently
    dipping below Z = 0 (never above, so it never pokes through paving); borders at -0.12 so
    tiles meet seamlessly in any rotation."""
    a = Asset(name, budget=4000)
    a.collision = "none (visual; the flat floor collider stays)"
    a.pivot = "free"
    rnd = random.Random(seed)
    n = 12
    bm = bmesh.new()
    verts = {}
    for i in range(n + 1):
        for j in range(n + 1):
            x, y = -20 + 40 * i / n, -20 + 40 * j / n
            if i in (0, n) or j in (0, n):
                z = -0.12
            else:
                z = -0.12 - 0.1 * (math.sin(x * 0.31 + seed) * math.cos(y * 0.27 - seed) + 1) / 2 + rnd.uniform(-0.02, 0.02)
            verts[i, j] = bm.verts.new((x + (rnd.uniform(-0.7, 0.7) if 0 < i < n else 0), y + (rnd.uniform(-0.7, 0.7) if 0 < j < n else 0), z))
    for i in range(n):
        for j in range(n):
            bm.faces.new((verts[i, j], verts[i + 1, j], verts[i + 1, j + 1], verts[i, j + 1]))
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="ALTERNATE")  # no square patches
    # Swatch per face from a soft noise: grass dominant, dirt patches, leaf drifts.
    bm.faces.index_update()
    faces = list(bm.faces)
    sw = []
    for f in faces:
        c = f.calc_center_median()
        v = math.sin(c.x * 0.21 + seed) + math.cos(c.y * 0.17 - seed * 0.5) + 0.6 * math.sin((c.x + c.y) * 0.4)
        # Mostly dark grass with soft moss mottling; dirt and leaf drifts are rare and only where the
        # noise peaks (large flat-colour patches read as pixels, not ground).
        if v > 1.75:
            sw.append("dirt_dark")
        elif leafy and v < -1.7:
            sw.append("leaves_amber")
        else:
            sw.append("grass_dark" if rnd.random() < 0.72 else "grass_moss")
    groups = {}
    for f, s in zip(faces, sw):
        groups.setdefault(s, []).append(f.index)
    bm.faces.ensure_lookup_table()
    for s, idx in groups.items():
        part = bm.copy()
        part.faces.ensure_lookup_table()
        keep = set(idx)
        bmesh.ops.delete(part, geom=[part.faces[i] for i in range(len(part.faces)) if i not in keep], context="FACES")
        a.add(part, s, uv=("band", 0.25, 0.55))
    bm.free()
    for _ in range(10 if leafy else 6):
        tuft(a, rnd.uniform(-19, 19), rnd.uniform(-19, 19), rnd, rnd.choice(["grass_moss", "dead_foliage", "grass_dark"]), h=rnd.uniform(0.5, 1.0), n=5)
    return a


def scatter_assets():
    out = []
    # Grass clump
    a = Asset("CS_GrassClump", budget=800)
    rnd = random.Random(91)
    for _ in range(7):
        tuft(a, rnd.uniform(-1.2, 1.2), rnd.uniform(-1.2, 1.2), rnd, rnd.choice(["grass_moss", "dead_foliage", "grass_dark"]), h=rnd.uniform(0.6, 1.3), n=6)
    out.append(a)
    # Leaf pile
    a = Asset("CS_LeafPile", budget=900)
    rnd = random.Random(92)
    a.add(blob(1.3, 1, (1.4, 1.0, 0.25), 0.25, 3), "leaves_amber", (0, 0, 0.05))
    for _ in range(28):
        r, t = rnd.uniform(0, 2.4), rnd.uniform(0, TAU)
        leaf(a, math.cos(t) * r, math.sin(t) * r, 0.12 + rnd.uniform(0, 0.25) * (1 - r / 2.4), rnd, rnd.choice(["leaves_amber", "leaves_plum", "leaves_amber"]))
    out.append(a)
    # Roots
    a = Asset("CS_Roots", budget=900)
    rnd = random.Random(93)
    for k in range(4):
        ang = rnd.uniform(0, TAU)
        pts = [Vector((0, 0, 0.35))] + [Vector((math.cos(ang + t * 0.5) * t * 2.2, math.sin(ang + t * 0.5) * t * 2.2, 0.35 * (1 - t))) for t in (0.3, 0.6, 1.0)]
        a.add(tube(pts, [0.35, 0.26, 0.16, 0.06], 6), "root_bark")
    a.add(blob(0.5, 1, (1, 1, 0.6), 0.2, 4), "root_bark", (0, 0, 0.2))
    out.append(a)
    # Stone patch
    a = Asset("CS_StonePatch", budget=500)
    rnd = random.Random(94)
    for _ in range(6):
        r, t = rnd.uniform(0, 1.6), rnd.uniform(0, TAU)
        poly = [(math.cos(k / 6 * TAU) * rnd.uniform(0.35, 0.6), math.sin(k / 6 * TAU) * rnd.uniform(0.35, 0.6)) for k in range(6)]
        bm = prism(poly, 0.0, rnd.uniform(0.06, 0.14))
        a.add(bm, rnd.choice(["bone_stone", "moss_stone", "stone_dark"]), (math.cos(t) * r, math.sin(t) * r, 0), (rnd.uniform(-3, 3), 0, rnd.uniform(0, 90)), uv="face")
    out.append(a)
    # Mushrooms
    a = Asset("CS_Mushrooms", budget=900)
    rnd = random.Random(95)
    for _ in range(6):
        x, y, h = rnd.uniform(-0.8, 0.8), rnd.uniform(-0.8, 0.8), rnd.uniform(0.3, 0.8)
        a.add(deform(cyl(0.08, 0.06, h, 6), lean=(rnd.uniform(-0.1, 0.1), 0)), "bone_white", (x, y, h / 2))
        cap = blob(h * 0.4, 1, (1, 1, 0.45), 0.1, rnd.randint(0, 99))
        a.add(cap, "mushroom_cap", (x, y, h))
    out.append(a)
    # Puddle (reflects the moon: low roughness)
    a = Asset("CS_Puddle", budget=200)
    rnd = random.Random(96)
    poly = [(math.cos(k / 12 * TAU) * rnd.uniform(1.4, 2.2), math.sin(k / 12 * TAU) * rnd.uniform(0.9, 1.5)) for k in range(12)]
    a.add(prism(poly, 0.0, 0.04), "water_dark")
    out.append(a)
    return out


def build_ground():
    return [
        plaza_paving(),
        ring_paving(),
        path_tile("CS_Path_Cobble", "cobble"),
        path_tile("CS_Path_Flag", "flag"),
        path_tile("CS_Path_Dirt", "dirt"),
        ground_tile("CS_Ground_A", 3, False),
        ground_tile("CS_Ground_B", 7, True),
    ] + scatter_assets()


# ------------------------------------------------------------------------------------------------
# Dressing: patch, graveyard, row and plaza props
# ------------------------------------------------------------------------------------------------


def pumpkin_row():
    a = Asset("CS_PumpkinRow", budget=4000)
    rnd = random.Random(101)
    a.add(blob(1.0, 1, (4.2, 0.9, 0.18), 0.2, 2), "dirt_dark", (0, 0, 0.04))
    vine = [Vector((-3.8 + 7.6 * t, math.sin(t * 9) * 0.35, 0.18)) for t in [i / 16 for i in range(17)]]
    a.add(tube(vine, 0.07, 5), "gourd_green")
    for i in range(7):
        x = -3.4 + i * 1.1
        lf = deform(cyl(0.48, 0.3, 0.12, 6), taper=(1, 1))
        a.add(lf, "moss_foliage" if i % 3 else "dead_foliage", (x, rnd.uniform(-0.6, 0.6), 0.2), (rnd.uniform(-8, 8), rnd.uniform(-8, 8), rnd.uniform(0, 180)))
    for i, x in enumerate((-2.9, -1.2, 0.5, 2.0, 3.3)):
        r = rnd.uniform(0.45, 0.85)
        pumpkin(a, x, rnd.uniform(-0.4, 0.4), r, rnd.choice(["muted_pumpkin", "muted_pumpkin", "pumpkin_warm", "gourd_green"]), i, u=10, v=6, simple_stem=True)
    return a


def scarecrow():
    """An original scarecrow: a crooked post, a plum coat stuffed with straw, a stitched burlap
    head with a curl smile, a hat with a curl, a little lantern hanging from one sleeve."""
    a = Asset("CS_Scarecrow", budget=3000)
    a.collision = "small trunk collider (dressing); mesh CanCollide off"
    rnd = random.Random(111)
    a.add(deform(box(0.35, 0.35, 6.4), lean=(0.15, 0)), "dark_wood", (0, 0, 3.2))
    a.add(box(5.2, 0.3, 0.3), "dark_wood", (0.1, 0, 4.9), (0, 4, 0))
    coat = deform(box(1.6, 0.9, 2.4, bevel=0.25), taper=(1.25, 1.1), twist=6)
    a.add(coat, "fabric_plum", (0.05, 0, 3.6), (180, 0, 0))
    for sx in (-1, 1):
        sleeve = deform(cyl(0.34, 0.26, 2.0, 8), taper=(1, 1))
        a.add(sleeve, "fabric_plum", (sx * 1.35, 0, 4.92 + sx * 0.1), (0, 90, 0))
        for k in range(4):
            straw = deform(cyl(0.05, 0.01, 0.6, 3), lean=(rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.2)))
            a.add(straw, "hay_straw", (sx * 2.45, rnd.uniform(-0.15, 0.15), 4.95 + rnd.uniform(-0.2, 0.2)), (0, sx * 90 + rnd.uniform(-30, 30), 0))
    for k in range(6):
        straw = deform(cyl(0.05, 0.01, 0.7, 3), lean=(rnd.uniform(-0.2, 0.2), 0))
        a.add(straw, "hay_straw", (rnd.uniform(-0.6, 0.6), rnd.uniform(-0.3, 0.3), 2.25), (180, 0, 0))
    a.add(box(0.7, 0.92, 0.18), "hay_dark", (0.05, 0, 3.0))  # rope belt
    head = blob(0.75, 2, (1.0, 0.95, 1.1), 0.08, 7)
    a.add(head, "burlap", (0.1, 0, 6.15))
    a.add(curl(0.0001, 0.28, 0.035, turns=1.15, sides=4), "charcoal_iron", (0.1, -0.72, 5.95), (90, 0, 0))
    for sx in (-1, 1):
        a.add(cyl(0.09, 0.09, 0.05, 6), "charcoal_iron", (0.1 + sx * 0.28, -0.72, 6.35), (90, 0, 0))
        for k in range(3):
            a.add(box(0.02, 0.02, 0.16), "charcoal_iron", (0.1 + sx * 0.28 + (k - 1) * 0.07, -0.73, 6.35), (0, 45 * (k - 1), 0))
    a.add(cyl(1.25, 1.25, 0.1, 14), "ink_shingle", (0.15, 0, 6.75))
    hat = deform(cyl(0.6, 0.1, 1.6, 12), lean=(-0.6, 0.2), twist=25)
    a.add(hat, "ink_shingle", (0.15, 0, 7.55))
    a.add(curl(0.15, 0.22, 0.05), "charcoal_iron", (-0.45, 0.2, 8.3))
    a.add(cyl(0.02, 0.02, 0.8, 4), "charcoal_iron", (2.2, 0, 4.4))
    lantern_cage(a, 2.2, 0, 3.75, "candle_glow", 0.5)
    for k in range(5):
        a.add(blob(0.3, 1, (1, 1, 0.4), 0.2, k), "hay_straw", (rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), 0.1))
    return a


def hay_bales():
    a = Asset("CS_HayBales", budget=1200)
    rnd = random.Random(121)
    for x, y, z, rot in ((-1.0, 0, 0.55, 3), (1.05, 0.1, 0.55, -5), (0.0, 0.05, 1.65, 12)):
        a.add(box(2.0, 1.2, 1.1, bevel=0.15, segments=2), "hay_straw", (x, y, z), (0, 0, rot), uv="face")
        for k in (-0.5, 0.5):
            a.add(box(0.08, 1.24, 1.14), "hay_dark", (x + k, y, z), (0, 0, rot))
    for _ in range(8):
        straw = deform(cyl(0.04, 0.01, 0.5, 3), lean=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3)))
        a.add(straw, "hay_straw", (rnd.uniform(-2, 2), rnd.uniform(-0.9, 0.9), 0.05), (rnd.uniform(70, 110), 0, rnd.uniform(0, 180)))
    return a


def hay_mound():
    """Pumpkin Patch hay mound over the layout cylinder (diameter 14, height 4) with bale steps on
    its +Y side over the ramp collider (6 wide, 5 long, rising toward the mound)."""
    a = Asset("CS_HayMound", budget=6000)
    a.collision = "layout cylinder + ramp wedge; mesh CanCollide off"
    rnd = random.Random(131)
    body = blob(7.0, 3, (1.0, 1.0, 0.62), 0.06, 13)
    bmesh.ops.bisect_plane(body, geom=body.verts[:] + body.edges[:] + body.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=True)
    for v in body.verts:
        if v.co.z > 3.85:
            v.co.z = 3.85 + (v.co.z - 3.85) * 0.3
    holes = bmesh.ops.holes_fill(body, edges=[e for e in body.edges if e.is_boundary], sides=0)
    a.add(body, "hay_straw", (0, 0, 0.0))
    for k in range(40):  # straw poking out of the pile
        t, u = rnd.uniform(0, TAU), rnd.uniform(0.15, 0.95)
        r = 6.9 * math.sqrt(1 - u * u) if u < 1 else 0
        z = min(3.9, 4.3 * u)
        straw = deform(cyl(0.06, 0.01, rnd.uniform(0.5, 0.9), 3), lean=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3)))
        a.add(straw, rnd.choice(["hay_straw", "hay_dark"]), (math.cos(t) * r * 0.98, math.sin(t) * r * 0.98, z), (rnd.uniform(-50, 50), rnd.uniform(-50, 50), 0))
    for k in range(12):  # loose bales half-buried around the rim
        t = k / 12 * TAU + 0.2
        if math.sin(t) > 0.75:
            continue
        a.add(box(2.0, 1.2, 1.0, bevel=0.15, segments=2), "hay_straw", (math.cos(t) * 6.7, math.sin(t) * 6.7, 0.45), (rnd.uniform(-8, 8), 0, math.degrees(t) + 90), uv="face")
    for i in range(4):  # bale steps up the ramp (+Y side), 1.0 high each
        y = 11.6 - i * 1.25
        h = 1.0 * (i + 1)
        a.add(box(5.8, 1.3, h, bevel=0.12, segments=2), "hay_straw" if i % 2 == 0 else "hay_dark", (0, y, h / 2), (0, 0, rnd.uniform(-3, 3)), uv="face")
    a.add(box(0.12, 0.12, 3.6), "dark_wood", (2.4, -1.5, 4.6), (16, -12, 0))  # pitchfork
    for k in (-0.22, 0.0, 0.22):
        a.add(cyl(0.035, 0.0, 0.9, 4), "charcoal_iron", (2.4 + k + 0.1, -1.0, 6.4), (16, -12, 0))
    pumpkin(a, -1.6, 0.8, 0.8, "pumpkin_warm", 1, z=3.35)
    pumpkin(a, -0.4, 1.6, 0.5, "gourd_green", 2, z=3.35)
    return a


def pumpkin_cart():
    a = Asset("CS_PumpkinCart", budget=4000)
    a.collision = "box collider (dressing)"
    rnd = random.Random(141)
    a.add(box(3.4, 2.2, 0.25, bevel=0.04), "crate_wood", (0, 0, 1.25))
    for sy in (-1, 1):
        a.add(box(3.4, 0.16, 0.9, bevel=0.03), "crate_wood", (0, sy * 1.05, 1.75), (sy * 6, 0, 0))
    a.add(box(0.16, 2.2, 0.9, bevel=0.03), "crate_wood", (-1.65, 0, 1.75))
    for sy in (-1, 1):
        wheel = cyl(1.0, 1.0, 0.18, 14)
        a.add(wheel, "dark_wood", (0.4, sy * 1.25, 1.0), (90, 0, 0))
        a.add(cyl(0.25, 0.25, 0.3, 8), "charcoal_iron", (0.4, sy * 1.25, 1.0), (90, 0, 0))
        a.add(box(3.0, 0.14, 0.14), "dark_wood", (3.1, sy * 0.55, 1.1), (0, -12, 0))
    a.add(box(0.15, 0.15, 1.0), "dark_wood", (-1.4, 0, 0.6))
    for i in range(7):
        pumpkin(a, rnd.uniform(-1.3, 1.3), rnd.uniform(-0.7, 0.7), rnd.uniform(0.38, 0.6), rnd.choice(["pumpkin_warm", "muted_pumpkin", "gourd_green", "muted_pumpkin"]), i, z=1.35 + (0.3 if i > 4 else 0))
    return a


def fence_iron2():
    """8-stud iron fence segment, light: square posts with gold knobs, two rails, flat-bar
    pickets with spear tips and three small curls (pass-1 CS_Fence_Iron was 1.8k triangles)."""
    a = Asset("CS_Fence_Iron2", budget=800)
    a.collision = "layout box (cover)"
    for x in (-3.85, 3.85):
        a.add(box(0.36, 0.36, 3.2, bevel=0.04), "charcoal_iron", (x, 0, 1.6))
        a.add(sphere(0.24, 6, 4), "old_gold", (x, 0, 3.32))
    for z in (0.5, 2.6):
        a.add(box(7.4, 0.12, 0.16), "charcoal_iron", (0, 0, z))
    for i in range(9):
        x = -3.2 + i * 0.8
        a.add(box(0.1, 0.1, 2.75), "charcoal_iron", (x, 0, 1.62))
        a.add(cyl(0.12, 0.01, 0.32, 4), "charcoal_iron", (x, 0, 3.12), (0, 0, 45))
    a.add(curl(0.0001, 0.22, 0.04, turns=1.1, sides=4), "charcoal_iron", (0.0, 0, 2.15), (90, 0, 0))
    return a


def rail_fence():
    a = Asset("CS_RailFence", budget=700)
    a.collision = "layout box (cover)"
    rnd = random.Random(151)
    for x in (-3.9, 0.0, 3.9):
        a.add(deform(box(0.3, 0.3, 2.6, bevel=0.04), lean=(rnd.uniform(-0.15, 0.15), 0)), "dark_wood", (x, 0, 1.3))
    for z in (0.9, 1.9):
        for k in (-1, 1):
            rail = box(4.2, 0.16, 0.2, bevel=0.03)
            a.add(rail, "dark_wood", (k * 1.95, 0, z + rnd.uniform(-0.1, 0.1)), (0, rnd.uniform(-3, 3), 0))
    return a


def dead_tree(name="CS_Tree_Dead", seed=161, height=12.0):
    a = Asset(name, budget=2200)
    a.collision = "trunk collider (layout/dressing); mesh CanCollide off (MapOccluder)"
    rnd = random.Random(seed)
    pts, radii = [], []
    for i in range(12):
        t = i / 11
        pts.append(Vector((math.sin(t * 3.2) * 0.8 * t, math.cos(t * 2.1) * 0.4 * t, t * height)))
        radii.append(0.85 * (1 - 0.8 * t) + 0.05)
    a.add(tube(pts, radii, 8), "plum_bark")
    a.add(blob(1.3, 1, (1, 1, 0.35), 0.2, 3), "root_bark", (0, 0, 0.4))
    for k in range(6):
        base = pts[4 + k]
        ang = rnd.uniform(0, TAU)
        L = rnd.uniform(2.0, 4.2) * (1 - k / 9)
        bpts = [base + Vector((math.cos(ang) * L * s, math.sin(ang) * L * s, L * 0.55 * s + 0.4 * s * s)) for s in (0, 0.4, 0.75, 1.0)]
        a.add(tube(bpts, [0.3 * (1 - k / 8), 0.2, 0.12, 0.05], 5), "plum_bark")
        a.add(curl(0.1, 0.3, 0.06, turns=1.1, sides=4), "plum_bark", tuple(bpts[-1]), (0, 0, math.degrees(ang)))
        if rnd.random() < 0.5:
            sb = [bpts[2] + Vector((math.cos(ang + 1.2) * u, math.sin(ang + 1.2) * u, u * 0.7)) for u in (0, 0.8, 1.4)]
            a.add(tube(sb, [0.08, 0.05, 0.02], 4), "plum_bark")
    return a


def gravestones2():
    out = []
    a = Asset("CS_Gravestone_D", budget=600)  # broken slab
    a.add(box(2.2, 0.55, 1.6, bevel=0.1), "stone_dark", (0, 0, 0.8), (0, -6, 0))
    a.add(prism([(-1.1, -0.27), (1.1, -0.27), (1.1, 0.27), (-1.1, 0.27)], 0, 0.5), "stone_dark", (1.0, -0.6, 0.25), (80, 10, 30))
    a.add(box(2.6, 1.2, 0.25, bevel=0.06), "moss_foliage", (0, 0, 0.12))
    a.add(blob(0.4, 1, (1.2, 0.5, 1.0), 0.2, 4), "moss_foliage", (-0.6, -0.3, 1.2))
    out.append(a)
    a = Asset("CS_Gravestone_E", budget=700)  # three little markers
    for i, (x, y, h) in enumerate(((-0.9, 0.1, 1.1), (0.0, -0.1, 1.4), (0.85, 0.15, 0.9))):
        a.add(box(0.75, 0.3, h, bevel=0.08), "bone_stone", (x, y, h / 2), (0, (i - 1) * 7, 0))
        a.add(cyl(0.375, 0.375, 0.3, 10), "bone_stone", (x + math.sin(math.radians((i - 1) * 7)) * h * 0.5, y, h), (90, 0, 0))
    a.add(box(3.0, 1.0, 0.18, bevel=0.05), "moss_foliage", (0, 0, 0.09))
    out.append(a)
    a = Asset("CS_Gravestone_F", budget=900)  # tall curled marker with an urn
    a.add(box(1.4, 1.4, 0.5, bevel=0.06), "moss_stone", (0, 0, 0.25))
    a.add(deform(box(0.9, 0.9, 3.4, bevel=0.08), taper=(0.75, 0.75), lean=(0.25, 0), twist=8), "marble_pale", (0, 0, 2.2))
    a.add(curl(0.2, 0.42, 0.12), "charcoal_iron", (0.25, 0, 3.95))
    a.add(cyl(0.3, 0.42, 0.6, 10), "bell_bronze", (0.6, -0.9, 0.3))
    a.add(blob(0.35, 1, (1, 1, 0.8), 0.2, 5), "dead_foliage", (0.6, -0.9, 0.75))
    out.append(a)
    return out


def grave_mound():
    a = Asset("CS_GraveMound", budget=600)
    body = blob(1.0, 2, (1.6, 0.9, 0.22), 0.1, 6)
    a.add(body, "dirt_dark", (0, 0, 0.0), uv="face")
    rnd = random.Random(171)
    for k in range(8):
        t = k / 8 * TAU
        a.add(box(0.5, 0.35, 0.22, bevel=0.04), "stone_dark", (math.cos(t) * 1.75, math.sin(t) * 1.05, 0.1), (0, 0, math.degrees(t)), uv="face")
    for _ in range(3):
        tuft(a, rnd.uniform(-1, 1), rnd.uniform(-0.5, 0.5), rnd, "dead_foliage", h=0.5, n=3)
    return a


def plot_fence():
    a = Asset("CS_PlotFence", budget=1600)
    a.collision = "none (low decorative iron, kept off routes)"
    w, d = 4.2, 3.0
    rail_pts = [Vector((-w / 2, -d / 2, 1.0)), Vector((w / 2, -d / 2, 1.0)), Vector((w / 2, d / 2, 1.0)), Vector((-w / 2, d / 2, 1.0)), Vector((-w / 2, -d / 2, 1.0))]
    a.add(tube(rail_pts, 0.05, 4), "charcoal_iron")
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        a.add(box(0.14, 0.14, 1.4), "charcoal_iron", (sx * w / 2, sy * d / 2, 0.7))
        a.add(sphere(0.14, 6, 4), "old_gold", (sx * w / 2, sy * d / 2, 1.45))
    for x in [(-w / 2 + 0.45 * i) for i in range(1, 10)]:
        for sy in (-1, 1):
            if sy < 0 and abs(x) < 0.6:
                continue  # little gate gap
            a.add(cyl(0.03, 0.03, 1.1, 4), "charcoal_iron", (x, sy * d / 2, 0.55))
    for y in [(-d / 2 + 0.45 * i) for i in range(1, 7)]:
        for sx in (-1, 1):
            a.add(cyl(0.03, 0.03, 1.1, 4), "charcoal_iron", (sx * w / 2, y, 0.55))
    a.add(curl(0.0001, 0.3, 0.04, turns=1.2, sides=4), "charcoal_iron", (0, -d / 2, 1.2), (90, 0, 0))
    return a


def crypt_garden():
    """Set dressing around the pass-1 crypt (placed with the crypt's pivot and yaw): entrance steps
    and urns at the door (-Y), ivy up the walls, a broken column and candles."""
    a = Asset("CS_CryptGarden", budget=3000)
    rnd = random.Random(181)
    for i, (w, d, h) in enumerate(((5.2, 1.2, 0.5), (4.4, 0.9, 0.28))):
        a.add(box(w, d, h, bevel=0.05), "bone_stone", (0, -6.9 - i * 0.9, h / 2), uv="face")
    for sx in (-1, 1):
        a.add(box(0.9, 0.9, 1.2, bevel=0.06), "marble_pale", (sx * 3.2, -7.0, 0.6))
        a.add(cyl(0.45, 0.62, 0.8, 12), "bell_bronze", (sx * 3.2, -7.0, 1.6))
        a.add(blob(0.55, 1, (1, 1, 0.9), 0.2, sx + 3), "dead_foliage", (sx * 3.2, -7.0, 2.2))
        for k in range(3):
            a.add(cyl(0.12, 0.11, 0.5 + k * 0.2, 6), "aged_cream", (sx * 2.2 + k * 0.25, -7.4, (0.5 + k * 0.2) / 2 + 0.5))
            a.add(deform(cyl(0.08, 0.01, 0.22, 5), lean=(0.03, 0)), "candle_glow", (sx * 2.2 + k * 0.25, -7.4, 0.5 + (0.5 + k * 0.2) + 0.11))
    for k in range(10):
        side = rnd.choice((-1, 1))
        a.add(blob(rnd.uniform(0.5, 0.9), 1, (0.4, 1.2, 1.0), 0.2, k), "moss_foliage", (side * 5.6, rnd.uniform(-5, 5), rnd.uniform(0.6, 5.0)))
    a.add(cyl(0.6, 0.55, 2.2, 10), "marble_pale", (4.6, 7.2, 1.1), (6, 0, 0))
    a.add(cyl(0.6, 0.6, 0.8, 10), "marble_pale", (5.6, 8.0, 0.4), (80, 0, 30))
    return a


def iron_arch():
    """Graveyard entrance arch over a 10-wide gate lane: stone posts outside the lane edges, an
    iron arch with curls and a hanging lantern (high above heads)."""
    a = Asset("CS_IronArch", budget=4200)
    a.collision = "two post colliders (outside the lane); arch overhead CanCollide off"
    for sx in (-1, 1):
        a.add(box(1.2, 1.2, 4.4, bevel=0.08), "stone_dark", (sx * 5.6, 0, 2.2), uv="face")
        a.add(box(1.5, 1.5, 0.35, bevel=0.05), "bone_stone", (sx * 5.6, 0, 4.55))
        a.add(sphere(0.4, 8, 6), "bone_stone", (sx * 5.6, 0, 5.0))
    arch = [Vector((-5.6 + 11.2 * t, 0, 4.6 + 4.6 * math.sin(math.pi * t))) for t in [i / 18 for i in range(19)]]
    a.add(tube(arch, 0.16, 6), "charcoal_iron")
    arch2 = [Vector((-5.0 + 10.0 * t, 0, 4.6 + 3.6 * math.sin(math.pi * t))) for t in [i / 16 for i in range(17)]]
    a.add(tube(arch2, 0.1, 5), "charcoal_iron")
    for i in range(9):
        t = (i + 0.5) / 9
        a.add(curl(0.15, 0.26, 0.05, turns=1.0, sides=5), "charcoal_iron", (-5.0 + 10.0 * t, 0, 4.6 + 3.6 * math.sin(math.pi * t)), (0, 0, 0 if i % 2 else 180))
    a.add(cyl(0.03, 0.03, 1.0, 4), "charcoal_iron", (0, 0, 8.4))
    lantern_cage(a, 0, 0, 7.5, "candle_glow", 0.7)
    a.add(curl(0.6, 0.6, 0.12), "charcoal_iron", (0, 0, 9.2))
    return a


def string_lights():
    """Alley string lights: two thin iron poles 18 apart (X) and a sagging wire of paper lanterns."""
    a = Asset("CS_StringLights", budget=2400)
    for sx in (-1, 1):
        a.add(cyl(0.09, 0.09, 11.0, 6), "charcoal_iron", (sx * 9.0, 0, 5.5))
        a.add(curl(0.3, 0.4, 0.07), "charcoal_iron", (sx * 9.0, 0, 11.0), (0, 0, 90 if sx < 0 else -90))
    wire = [Vector((-9.0 + 18.0 * t, 0, 10.6 - 1.6 * math.sin(math.pi * t))) for t in [i / 20 for i in range(21)]]
    a.add(tube(wire, 0.03, 4), "charcoal_iron")
    for i in range(9):
        t = (i + 0.5) / 9
        x, z = -9.0 + 18.0 * t, 10.6 - 1.6 * math.sin(math.pi * t)
        glass = "paper_glow" if i % 3 != 1 else "dim_glow"
        a.add(cyl(0.02, 0.02, 0.35, 4), "charcoal_iron", (x, 0, z - 0.18))
        body = deform(sphere(0.38, 10, 6), taper=(1, 1))
        a.add(body, glass, (x, 0, z - 0.7), scale=(1, 1, 1.25))
        a.add(cyl(0.2, 0.2, 0.08, 8), "charcoal_iron", (x, 0, z - 0.25))
    return a


def small_props():
    out = []
    rnd = random.Random(191)
    # Mailbox
    a = Asset("CS_Mailbox", budget=600)
    a.collision = "none"
    a.add(deform(box(0.2, 0.2, 3.2), lean=(0.2, 0.05)), "dark_wood", (0, 0, 1.6))
    a.add(box(0.75, 1.3, 0.6, bevel=0.06), "door_plum", (0.2, 0, 3.3))
    a.add(cyl(0.375, 0.375, 1.3, 10), "door_plum", (0.2, 0, 3.6), (90, 0, 0), scale=(1, 1, 1))
    a.add(box(0.06, 0.5, 0.06), "old_gold", (0.6, 0.1, 3.6))
    a.add(curl(0.2, 0.18, 0.04), "charcoal_iron", (0.62, 0.3, 3.4))
    out.append(a)
    # Barrel
    a = Asset("CS_Barrel", budget=600)
    a.collision = "cylinder collider (dressing)"
    body = cyl(0.7, 0.7, 1.7, 12)
    for v in body.verts:
        k = 1 + 0.12 * (1 - (v.co.z / 0.85) ** 2)
        v.co.x *= k
        v.co.y *= k
    a.add(body, "barrel_wood", (0, 0, 0.85), uv="face")
    for z in (0.3, 1.4):
        a.add(cyl(0.78, 0.78, 0.1, 12), "charcoal_iron", (0, 0, z))
    a.add(cyl(0.62, 0.62, 0.06, 12), "crate_wood", (0, 0, 1.68))
    out.append(a)
    # Crate stack
    a = Asset("CS_CrateStack", budget=900)
    a.collision = "box collider (dressing)"
    for x, y, z, s, r in ((-0.6, 0, 0.6, 1.2, 4), (0.7, 0.1, 0.55, 1.1, -6), (0.0, 0.0, 1.75, 1.0, 14)):
        a.add(box(s, s, s, bevel=0.05), "crate_wood", (x, y, z), (0, 0, r), uv="face")
        for k in (-0.35, 0.35):
            a.add(box(s * 1.02, 0.08, 0.12), "dark_wood", (x, y - s / 2, z + k * s), (0, 0, r))
    pumpkin(a, 0.1, 0.0, 0.42, "muted_pumpkin", 3, z=2.25)
    out.append(a)
    # Porch clutter: rocking chair, broom, small pumpkins
    a = Asset("CS_PorchClutter", budget=1800)
    for sx in (-1, 1):
        rocker = [Vector((sx * 0.45, -0.9 + 1.8 * t, 0.12 + 0.25 * (2 * t - 1) ** 2)) for t in [i / 8 for i in range(9)]]
        a.add(tube(rocker, 0.06, 4), "dark_wood")
        a.add(box(0.08, 0.08, 1.0), "dark_wood", (sx * 0.45, -0.4, 0.75))
        a.add(box(0.08, 0.08, 2.0), "dark_wood", (sx * 0.45, 0.5, 1.2), (-10, 0, 0))
    a.add(box(1.0, 1.0, 0.1), "dark_wood", (0, 0, 0.95))
    for k in range(4):
        a.add(box(0.12, 0.06, 1.2), "dark_wood", (-0.35 + k * 0.23, 0.6, 1.6), (-10, 0, 0))
    a.add(curl(0.2, 0.3, 0.05), "dark_wood", (0, 0.65, 2.3), (0, 0, 90))
    a.add(box(0.9, 0.06, 0.6), "fabric_plum", (0, 0.0, 1.05))
    a.add(deform(cyl(0.05, 0.05, 2.4, 5), lean=(0.0, 0.0)), "dark_wood", (1.4, 0.5, 1.2), (0, -12, 0))
    a.add(deform(cyl(0.3, 0.12, 0.6, 8), taper=(1, 1)), "hay_straw", (1.65, 0.5, 0.25), (0, -12, 0))
    pumpkin(a, -1.3, -0.3, 0.45, "pumpkin_warm", 4)
    pumpkin(a, -1.0, 0.4, 0.3, "gourd_green", 5)
    out.append(a)
    # Notice board
    a = Asset("CS_NoticeBoard", budget=1200)
    a.collision = "box collider (dressing)"
    for sx in (-1, 1):
        a.add(deform(box(0.3, 0.3, 4.6), lean=(sx * 0.06, 0)), "dark_wood", (sx * 1.7, 0, 2.3))
    a.add(box(3.2, 0.25, 2.2, bevel=0.05), "crate_wood", (0, 0, 2.9))
    roof = deform(box(4.0, 1.4, 0.2, bevel=0.04), sag=0.15)
    a.add(roof, "ink_shingle", (0, -0.1, 4.45), (-12, 0, 0))
    for i in range(7):
        w, h = rnd.uniform(0.5, 0.9), rnd.uniform(0.5, 0.9)
        a.add(box(w, 0.04, h), rnd.choice(["paper_cream", "paper_cream", "awning_teal", "awning_plum"]), (rnd.uniform(-1.2, 1.2), -0.15, rnd.uniform(2.2, 3.6)), (0, rnd.uniform(-10, 10), 0))
    a.add(curl(0.2, 0.3, 0.06), "charcoal_iron", (0, -0.1, 4.6))
    out.append(a)
    # Planter
    a = Asset("CS_Planter", budget=1000)
    a.collision = "cylinder collider (dressing)"
    a.add(cyl(1.4, 1.1, 1.0, 12), "bone_stone", (0, 0, 0.5), uv="face")
    a.add(cyl(1.5, 1.5, 0.2, 12), "marble_pale", (0, 0, 1.05))
    a.add(cyl(1.25, 1.25, 0.1, 12), "dirt_dark", (0, 0, 1.12))
    for k in range(4):
        a.add(blob(rnd.uniform(0.4, 0.6), 1, (1, 1, 0.9), 0.2, k), rnd.choice(["dead_foliage", "moss_foliage"]), (rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), 1.5))
    stem = [Vector((0, 0, 1.1)), Vector((0.2, 0.1, 2.2)), Vector((-0.1, 0, 3.2))]
    a.add(tube(stem, [0.12, 0.08, 0.04], 5), "plum_bark")
    a.add(curl(0.1, 0.3, 0.05), "plum_bark", (-0.1, 0, 3.2))
    out.append(a)
    # Double lantern post (decorative, emissive only: no extra PointLights)
    a = Asset("CS_LampDouble", budget=2000)
    a.collision = "thin post collider (dressing)"
    a.add(box(1.2, 1.2, 0.8, bevel=0.08), "moss_stone", (0, 0, 0.4))
    post = [Vector((0, 0, 0.8)), Vector((0.06, 0, 4.0)), Vector((-0.08, 0, 7.4)), Vector((0, 0, 8.6))]
    a.add(tube(post, [0.24, 0.2, 0.17, 0.15], 8), "charcoal_iron")
    for sx in (-1, 1):
        arm = [Vector((0, 0, 7.6)), Vector((sx * 0.8, 0, 8.1)), Vector((sx * 1.4, 0, 7.9))]
        a.add(tube(arm, 0.07, 5), "charcoal_iron")
        a.add(curl(0.0001, 0.3, 0.05, turns=1.1, sides=4), "charcoal_iron", (sx * 0.6, 0, 7.3), (90, 0, 0 if sx > 0 else 180))
        lantern_cage(a, sx * 1.45, 0, 7.15, "candle_glow", 0.8)
    a.add(curl(0.3, 0.3, 0.07), "charcoal_iron", (0, 0, 8.6))
    out.append(a)
    # Toy wagon
    a = Asset("CS_ToyWagon", budget=1200)
    a.add(box(1.4, 0.8, 0.4, bevel=0.04), "sign_teal", (0, 0, 0.55))
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(cyl(0.22, 0.22, 0.08, 10), "charcoal_iron", (sx * 0.5, sy * 0.44, 0.22), (90, 0, 0))
    handle = [Vector((0.7, 0, 0.55)), Vector((1.3, 0, 0.8)), Vector((1.6, 0, 1.25))]
    a.add(tube(handle, 0.03, 4), "charcoal_iron")
    pumpkin(a, -0.1, 0, 0.32, "muted_pumpkin", 6, z=0.75)
    a.add(sphere(0.18, 8, 6), "bone_white", (0.35, 0.1, 0.9))
    out.append(a)
    # Rocking horse (spooky-cute: plum with a curl mane)
    a = Asset("CS_RockingHorse", budget=1500)
    for sy in (-1, 1):
        rocker = [Vector((-1.0 + 2.0 * t, sy * 0.3, 0.1 + 0.3 * (2 * t - 1) ** 2)) for t in [i / 8 for i in range(9)]]
        a.add(tube(rocker, 0.05, 4), "dark_wood")
    for sx in (-0.5, 0.5):
        for sy in (-0.25, 0.25):
            a.add(box(0.1, 0.1, 0.7), "dark_wood", (sx, sy, 0.5), (0, sx * 20, 0))
    a.add(deform(box(1.3, 0.5, 0.55, bevel=0.15), taper=(1, 1)), "awning_plum", (0, 0, 1.05))
    a.add(deform(box(0.4, 0.4, 0.9, bevel=0.12), lean=(0.4, 0)), "awning_plum", (0.55, 0, 1.55))
    a.add(box(0.6, 0.35, 0.3, bevel=0.1), "awning_plum", (0.95, 0, 2.0))
    a.add(curl(0.0001, 0.25, 0.05, turns=1.3, sides=4), "charcoal_iron", (0.45, 0, 2.0), (90, 0, 90))
    a.add(curl(0.0001, 0.2, 0.05, turns=1.3, sides=4), "charcoal_iron", (-0.7, 0, 1.2), (90, 0, 90))
    a.add(sphere(0.06, 6, 4), "bone_white", (1.05, -0.18, 2.08))
    out.append(a)
    # Street sign (two crooked boards)
    a = Asset("CS_StreetSign", budget=800)
    a.collision = "thin post collider (dressing)"
    a.add(deform(box(0.25, 0.25, 6.0), lean=(0.3, 0.1)), "dark_wood", (0, 0, 3.0))
    a.add(deform(box(2.6, 0.18, 0.6, bevel=0.06), taper=(0.85, 1)), "sign_teal", (1.15, 0, 5.2), (0, 6, 8))
    a.add(cyl(0.3, 0.01, 0.6, 3), "sign_teal", (2.55, 0, 5.35), (0, 90, 0))
    a.add(deform(box(2.4, 0.18, 0.55, bevel=0.06), taper=(0.85, 1)), "awning_plum", (-0.9, 0, 4.4), (0, -4, 70))
    a.add(curl(0.15, 0.25, 0.05), "charcoal_iron", (0.3, 0, 6.0))
    out.append(a)
    return out


def build_dressing():
    return [pumpkin_row(), scarecrow(), hay_bales(), hay_mound(), pumpkin_cart(), rail_fence(), fence_iron2(), dead_tree()] + gravestones2() + [grave_mound(), plot_fence(), crypt_garden(), iron_arch(), string_lights()] + small_props()


# ------------------------------------------------------------------------------------------------
# Woods
# ------------------------------------------------------------------------------------------------


def pine():
    a = Asset("CS_Tree_Pine", budget=1800)
    a.collision = "trunk collider (layout/dressing); mesh CanCollide off (MapOccluder)"
    rnd = random.Random(201)
    trunk = [Vector((0, 0, 0)), Vector((0.2, 0, 6)), Vector((-0.2, 0.1, 12)), Vector((0.4, 0.2, 17))]
    a.add(tube(trunk, [0.6, 0.45, 0.25, 0.08], 7), "root_bark")
    a.add(blob(1.0, 1, (1, 1, 0.3), 0.2, 2), "root_bark", (0, 0, 0.3))
    for i in range(6):
        t = i / 5
        r = 4.0 * (1 - t) + 0.9
        z = 3.5 + t * 12.0
        tier = deform(cyl(r, r * 0.25, 3.2, 9), lean=(0.3 * math.sin(i), 0.2 * math.cos(i)), twist=20 * (1 if i % 2 else -1))
        for v in tier.verts:
            if v.co.z < 0:
                v.co.z -= 0.5 * (1 + math.sin(math.atan2(v.co.y, v.co.x) * 4 + i))
        a.add(tier, "pine_dark", (0.2 * t, 0.1 * t, z), (0, 0, rnd.uniform(0, 40)))
    a.add(curl(0.4, 0.4, 0.08), "pine_dark", (0.45, 0.2, 18.6))
    return a


def broad_tree():
    a = Asset("CS_Tree_Broad", budget=2600)
    a.collision = "trunk collider (layout/dressing); mesh CanCollide off (MapOccluder)"
    rnd = random.Random(211)
    trunk = [Vector((0, 0, 0)), Vector((0.5, 0.1, 3.5)), Vector((-0.3, 0.3, 7.0)), Vector((0.2, 0, 9.5))]
    a.add(tube(trunk, [1.1, 0.8, 0.6, 0.4], 8), "plum_bark")
    a.add(blob(1.6, 1, (1, 1, 0.3), 0.2, 3), "root_bark", (0, 0, 0.4))
    for k, (x, y, z, r) in enumerate(((0, 0, 11.5, 4.2), (3.0, 1.0, 9.8, 3.0), (-3.0, -0.8, 10.0, 3.1), (0.8, -2.6, 10.5, 2.8), (-0.8, 2.8, 10.8, 2.7))):
        sw = "dead_foliage" if k in (1, 3) else "moss_foliage"
        a.add(blob(r, 2, (1.1, 1.0, 0.75), 0.14, k + 20), sw, (x, y, z))
    for k in range(3):
        ang = k / 3 * TAU + 0.4
        br = [Vector((0, 0, 7.5)), Vector((math.cos(ang) * 1.8, math.sin(ang) * 1.8, 9.0)), Vector((math.cos(ang) * 2.8, math.sin(ang) * 2.8, 9.6))]
        a.add(tube(br, [0.35, 0.2, 0.1], 5), "plum_bark")
    return a


def undergrowth():
    a = Asset("CS_Undergrowth", budget=1400)
    a.pivot = "free"  # sunk into the ground on purpose
    rnd = random.Random(221)
    for k in range(5):
        a.add(blob(rnd.uniform(0.7, 1.3), 1, (1.2, 1.0, 0.7), 0.2, k), rnd.choice(["moss_foliage", "dead_foliage", "pine_dark"]), (rnd.uniform(-1.6, 1.6), rnd.uniform(-1.2, 1.2), rnd.uniform(0.4, 0.8)))
    for k in range(10):  # fern spikes
        ang = rnd.uniform(0, TAU)
        frond = deform(cyl(0.18, 0.0, rnd.uniform(1.0, 1.8), 3), lean=(math.cos(ang) * 0.8, math.sin(ang) * 0.8))
        a.add(frond, "moss_foliage", (math.cos(ang) * 1.2, math.sin(ang) * 1.0, 0.6))
    return a


def rocks():
    a = Asset("CS_Rocks", budget=700)
    a.pivot = "free"  # half-buried on purpose
    rnd = random.Random(231)
    for k, (x, y, r) in enumerate(((0, 0, 1.2), (1.5, 0.4, 0.7), (-1.2, 0.6, 0.55))):
        a.add(blob(r, 1, (1.2, 1.0, 0.75), 0.25, k + 40), rnd.choice(["moss_stone", "stone_dark"]), (x, y, r * 0.45), uv="face")
        a.add(blob(r * 0.6, 1, (1.2, 1.0, 0.25), 0.2, k + 50), "moss_foliage", (x, y, r * 0.95))
    return a


def woods_backdrop():
    """Far woods: a 60-wide band of layered tree silhouettes (thin, very low poly, far_woods),
    placed outside the boundary in rings so the horizon is never flat."""
    a = Asset("CS_WoodsBackdrop", budget=2500)
    rnd = random.Random(241)
    x = -30.0
    while x < 30.0:
        h = rnd.uniform(14, 30)
        kind = rnd.random()
        depth = rnd.uniform(-3, 3)
        if kind < 0.55:  # pine silhouette
            pts = [(-2.2, 0), (2.2, 0)]
            levels = 4
            poly = [(-0.4, 0), (0.4, 0)]
            prof = []
            for i in range(levels):
                t = i / levels
                w = 3.4 * (1 - t) + 0.6
                prof.append((w, h * (0.2 + 0.8 * t)))
                prof.append((w * 0.45, h * (0.2 + 0.8 * t) + h * 0.14))
            left = [(-w, z) for w, z in prof]
            right = [(w, z) for w, z in reversed(prof)]
            outline = [(-0.5, 0)] + left + [(0, h * 1.05)] + right + [(0.5, 0)]
        else:  # round crooked crown
            outline = [(-0.6, 0), (-0.6, h * 0.45)]
            for i in range(9):
                ang = math.pi - i / 8 * math.pi
                rr = h * 0.3 * (1 + 0.15 * math.sin(i * 2.3))
                outline.append((math.cos(ang) * rr, h * 0.62 + math.sin(ang) * rr * 0.9))
            outline += [(0.6, h * 0.45), (0.6, 0)]
        bm = bmesh.new()
        fv = [bm.verts.new((x + px, depth - 0.4, pz)) for px, pz in outline]
        bv = [bm.verts.new((x + px, depth + 0.4, pz)) for px, pz in outline]
        res = bmesh.ops.contextual_create(bm, geom=fv)
        res2 = bmesh.ops.contextual_create(bm, geom=bv)
        n = len(outline)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((fv[i], fv[j], bv[j], bv[i]))
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        a.add(bm, "far_woods")
        x += rnd.uniform(3.0, 6.5)
    return a


def build_woods():
    return [pine(), broad_tree(), undergrowth(), rocks(), woods_backdrop(), dead_tree("CS_Tree_Snag", 171, 9.0)]
