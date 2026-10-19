"""Last Train kit: set dressing (visual only, tiered).

Tiers (read by the map builder from the manifest, docs/maps/LAST_TRAIN.md):
  LOW     survives the LOW quality tier: ground, team banners and hearth rings, lamp posts (core).
  MEDIUM  kept on MEDIUM and HIGH: rails, fences, benches, signs, embankment backdrop.
  HIGH    HIGH only: clutter, weeds, puddles, signals, small props.
LOW therefore drops only dressing (rails read from the ground tiles; every collision, objective,
team and landmark piece is core and always built).
"""

import math

import bmesh
from mathutils import Vector

from lt_common import Asset, blob, box, curl, cyl, deform, lantern_box, prism, ring, sphere, tube
from lt_core import B, post, rng, wheel

TAU = math.pi * 2


def dressing(name, budget, tier, note=""):
    return Asset(name, budget=budget, role="dressing", tier=tier, note=note)


def rails(name="LT_Rail_Straight"):
    a = dressing(name, 900, "MEDIUM", "16 long, 5.4 wide track piece along X: ballast bed, rails, sleepers")
    B(a, 16, 5.4, 0.22, 0, 0, 0, "ballast", bevel=0.05)
    for k in range(10):
        B(a, 0.6, 4.4, 0.2, -7.2 + k * 1.6, 0, 0.18, "wood_dark")
    for sy in (-1, 1):
        B(a, 16, 0.3, 0.4, 0, sy * 1.55, 0.36, "iron_rust")
        B(a, 16, 0.12, 0.1, 0, sy * 1.55, 0.78, "steel_pale")
    return a


def buffer_stop():
    a = dressing("LT_Rail_Buffer", 700, "MEDIUM", "end of track: a timber beam on posts with spring buffers; faces +X")
    for sy in (-1, 1):
        post(a, 0, sy * 1.7, 0, 2.2, 0.55, "wood_dark")
        a.add(cyl(0.35, 0.35, 1.0, 8), "steel_pale", (-0.7, sy * 1.7, 1.7), (0, 90, 0))
    B(a, 0.8, 5.0, 0.7, 0.15, 0, 1.6, "wood_plum", bevel=0.05)
    B(a, 0.2, 5.4, 0.25, -0.3, 0, 2.1, "iron_black")
    return a


def ground_tile(name, size, base, a2, seed, tier="LOW"):
    a = dressing(name, 1500, tier, f"{size} x {size} ground tile, dips below z 0 so gameplay collision stays the flat floor")
    a.pivot = "ground"
    rnd = rng(name)
    half = size / 2
    B(a, size, size, 0.4, 0, 0, -0.34, base)
    for k in range(14):
        n = rnd.randint(5, 7)
        cx, cy = rnd.uniform(-half + 5, half - 5), rnd.uniform(-half + 5, half - 5)
        r = rnd.uniform(3.2, 6.5)
        poly = []
        for i in range(n):
            t = TAU * i / n
            rr = r * rnd.uniform(0.7, 1.1)
            poly.append((cx + math.cos(t) * rr, cy + math.sin(t) * rr))
        pb = prism(poly, 0.0, rnd.uniform(0.04, 0.1))
        a.add(pb, (a2, "dirt_path", "ballast_dark")[k % 3], (0, 0, 0), uv="face")
    for k in range(10):
        s = rnd.uniform(0.3, 0.7)
        a.add(blob(s, 1, (1, 1, 0.5), 0.3, k), "stone_grey", (rnd.uniform(-half + 2, half - 2), rnd.uniform(-half + 2, half - 2), 0.1))
    return a


def cobble_apron():
    a = dressing("LT_Ground_Cobble", 1700, "LOW", "24 x 24 cobbled apron for platforms and hearth fronts")
    a.pivot = "ground"
    rnd = rng("cobble")
    B(a, 24, 24, 0.4, 0, 0, -0.34, "ballast_dark")
    for i in range(8):
        for j in range(8):
            x, y = -10.5 + i * 3.0 + rnd.uniform(-0.2, 0.2), -10.5 + j * 3.0 + rnd.uniform(-0.2, 0.2)
            B(a, 2.5, 2.5, rnd.uniform(0.08, 0.16), x, y, 0.0, ("cobble_violet", "stone_grey")[(i + j) % 2], rot=(0, 0, rnd.uniform(-8, 8)))
    return a


def fence_iron():
    a = dressing("LT_Fence_Iron", 1300, "MEDIUM", "16 long iron picket fence with curl tops (visual; the boundary is invisible walls)")
    for x in (-7.8, 0, 7.8):
        B(a, 0.4, 0.4, 3.3, x, 0, 0, "iron_black", bevel=0.04)
    for z in (0.6, 2.6):
        B(a, 16, 0.14, 0.18, 0, 0, z, "iron_black")
    for i in range(20):
        x = -7.6 + i * 0.8
        B(a, 0.12, 0.12, 2.8, x, 0, 0.2, "iron_black")
        if i % 8 == 0:
            a.add(curl(0.14, 0.2, 0.05, turns=0.8, sides=4), "iron_black", (x, 0, 3.0))
        else:
            a.add(cyl(0.1, 0.01, 0.3, 4), "iron_black", (x, 0, 3.15))
    return a


def embankment():
    a = dressing("LT_Embankment", 1200, "MEDIUM", "40 x 16 x 10 far embankment segment (backdrop ring beyond the bounds)")
    rnd = rng("embankment")
    a.add(deform(box(40, 14, 8, bevel=0.0), taper=(0.9, 0.55), sag=0.0), "far_hills", (0, 0, 4.0))
    for k in range(8):
        a.add(blob(rnd.uniform(3.5, 6), 1, (1.6, 1.2, 0.7), 0.25, k), "grass_dark", (-17 + k * 4.8, rnd.uniform(-2, 2), rnd.uniform(5.5, 8.0)))
    for k in range(5):
        a.add(deform(cyl(0.5, 0.15, 7, 5), lean=(rnd.uniform(-0.6, 0.6), 0)), "dead_foliage", (-16 + k * 8 + rnd.uniform(-1, 1), rnd.uniform(-3, 3), 9.5))
    return a


def banner(name, field, mark, kind):
    a = dressing(name, 900, "LOW", "team banner on a pole (M10: kit symbol and pattern); 9 tall; faces -Y")
    post(a, 0, 0, 0, 9.4, 0.4, "wood_dark")
    a.add(sphere(0.35, 8, 6), "brass_old", (0, 0, 9.55))
    B(a, 3.4, 0.14, 0.3, 0, 0, 8.6, "wood_dark")
    cloth = deform(box(3.0, 0.1, 6.2, bevel=0.0), taper=(0.0, 1.0), sag=0.0)
    a.add(box(3.0, 0.1, 6.0), field, (0, -0.1, 5.3))
    if kind == "moon":
        # a crescent: a disc with a bite out, plus three stars (dots)
        a.add(cyl(1.0, 1.0, 0.12, 20), mark, (0, -0.2, 6.2), (90, 0, 0))
        a.add(cyl(0.82, 0.82, 0.14, 20), field, (0.38, -0.24, 6.3), (90, 0, 0))
        for k in range(3):
            a.add(cyl(0.2, 0.2, 0.12, 5), mark, (-0.8 + k * 0.8, -0.2, 3.9 - (k % 2) * 0.5), (90, 0, 0))
    else:
        # a bone: a shaft with two knuckles at each end, crossed
        for ang in (35, -35):
            a.add(box(0.34, 0.1, 3.2, bevel=0.0), mark, (0, -0.2, 5.5), (0, ang, 0))
            for s in (-1, 1):
                x = math.sin(math.radians(ang)) * 1.6 * s
                z = 5.5 + math.cos(math.radians(ang)) * 1.6 * s
                a.add(cyl(0.3, 0.3, 0.12, 8), mark, (x - 0.22, -0.2, z), (90, 0, 0))
                a.add(cyl(0.3, 0.3, 0.12, 8), mark, (x + 0.22, -0.2, z), (90, 0, 0))
    return a


def hearth_ring(name, mark, alt, kind):
    a = dressing(name, 1400, "LOW", "floor decal: the Hearth circle (radius 8), team pattern; flat on the floor")
    a.pivot = "ground"
    a.add(ring(7.2, 8.0, 0.07, 36), mark, (0, 0, 0.0))
    a.add(ring(6.6, 6.9, 0.06, 36), alt, (0, 0, 0.0))
    n = 12
    for k in range(n):
        t = TAU * k / n
        x, y = math.cos(t) * 7.6, math.sin(t) * 7.6
        if kind == "moon":
            a.add(cyl(0.34, 0.34, 0.1, 6), alt, (x, y, 0.07))
        else:
            B(a, 0.7, 0.26, 0.1, x, y, 0.07, alt, rot=(0, 0, math.degrees(t) + 90))
    return a


def signal_post():
    a = dressing("LT_Signal_Post", 600, "HIGH", "semaphore signal, 7 tall; arm faces -Y")
    post(a, 0, 0, 0, 7.0, 0.5, "iron_black", lean=(0.1, 0))
    B(a, 3.4, 0.2, 0.7, 0.6, -0.4, 6.0, "wood_cream", rot=(0, 0, 0))
    a.add(box(0.7, 0.5, 0.7), "signal_glow", (-0.9, -0.5, 6.4))
    B(a, 1.2, 1.2, 0.5, 0, 0, 0, "stone_grey")
    return a


def barrel_cluster():
    a = dressing("LT_Barrel_Cluster", 900, "HIGH", "three barrels and a lid")
    for (x, y, sw) in ((-0.9, 0, "wood_ochre"), (0.9, 0.2, "wood_dark"), (0, -1.2, "wood_plum")):
        a.add(cyl(0.8, 0.8, 1.9, 10, bevel=0.03), sw, (x, y, 0.95))
        for z in (0.4, 1.5):
            a.add(ring(0.78, 0.9, 0.12, 10), "iron_black", (x, y, z))
    a.add(cyl(0.7, 0.7, 0.12, 10), "plank_worn", (1.8, -1.4, 0.1))
    return a


def handcart():
    a = dressing("LT_Handcart", 700, "HIGH", "a luggage handcart with a lantern")
    B(a, 3.6, 2.0, 0.3, 0, 0, 1.0, "plank_worn")
    for sx in (-1, 1):
        wheel(a, sx * 1.9, 0, 0.8, 0.8, axis="x", swatch="iron_black")
    a.add(box(0.15, 0.15, 2.2), "wood_dark", (-1.7, 0, 2.0), (0, 30, 0))
    B(a, 3.6, 0.15, 0.7, 0, 1.0, 1.3, "wood_dark")
    B(a, 1.1, 0.9, 0.7, 0.6, 0, 1.3, "wood_ochre")
    return a


def luggage():
    a = dressing("LT_Luggage", 700, "HIGH", "stacked trunks and a carpet bag")
    B(a, 2.4, 1.4, 1.0, 0, 0, 0, "wood_plum", bevel=0.06)
    B(a, 1.8, 1.2, 0.8, 0.1, 0, 1.0, "wood_ochre", bevel=0.06)
    B(a, 1.4, 0.9, 0.7, 2.0, 0.2, 0, "burlap", bevel=0.1)
    for z in (0.5, 1.4):
        B(a, 2.5, 0.1, 0.1, 0, -0.72, z, "brass_old")
    return a


def coal_pile():
    a = dressing("LT_CoalPile", 500, "HIGH", "a small coal heap with a shovel")
    a.add(blob(2.2, 2, (1.2, 1.0, 0.55), 0.3, 4), "coal_black", (0, 0, 1.3))
    a.add(blob(1.0, 1, (1, 1, 0.6), 0.3, 6), "coal_sheen", (0.8, -0.5, 1.7))
    a.add(box(0.14, 0.14, 2.4), "wood_dark", (-1.4, 0.3, 1.4), (20, 0, 8))
    return a


def weeds():
    a = dressing("LT_Weeds", 500, "HIGH", "a tuft of dry weeds between the sleepers")
    rnd = rng("weeds")
    for k in range(12):
        t = TAU * k / 12
        r = rnd.uniform(0.2, 0.9)
        a.add(deform(cyl(0.16, 0.01, rnd.uniform(1.2, 2.2), 4), lean=(math.cos(t) * 0.5, math.sin(t) * 0.5)), "dead_foliage" if k % 3 else "grass_moss", (math.cos(t) * r, math.sin(t) * r, 0.9))
    return a


def puddle():
    a = dressing("LT_Puddle", 300, "HIGH", "a dark standing puddle, flat")
    a.pivot = "ground"
    pts = [(math.cos(TAU * k / 10) * (2.4 + 0.5 * math.sin(k * 2.3)), math.sin(TAU * k / 10) * (1.6 + 0.4 * math.cos(k * 1.7))) for k in range(10)]
    a.add(prism(pts, 0.0, 0.03), "water_dark", (0, 0, 0.0), uv="face")
    return a


def station_sign():
    a = dressing("LT_Sign_Station", 800, "MEDIUM", "station name board on two posts, faces -Y; 'LAST TRAIN' is painted by the UI/lettering pass")
    for sx in (-1, 1):
        post(a, sx * 3.0, 0, 0, 4.6, 0.4, "wood_dark")
    a.add(box(7.4, 0.35, 1.8, bevel=0.06), "sign_teal", (0, -0.2, 4.0))
    a.add(box(6.6, 0.37, 0.9), "paper_cream", (0, -0.3, 4.0))
    a.add(curl(0.2, 0.4, 0.07), "iron_black", (-3.4, -0.2, 5.0))
    a.add(curl(0.2, 0.4, 0.07), "iron_black", (3.4, -0.2, 5.0), (0, 0, 180))
    return a


def bench():
    a = dressing("LT_Bench_Platform", 600, "MEDIUM", "a platform bench, back to +Y")
    B(a, 4.4, 1.4, 0.2, 0, 0, 1.3, "plank_worn")
    B(a, 4.4, 0.2, 1.4, 0, 0.7, 1.4, "plank_worn", rot=(-10, 0, 0))
    for sx in (-1, 1):
        B(a, 0.3, 1.4, 1.3, sx * 2.0, 0, 0, "iron_black")
    return a


def water_crane():
    a = dressing("LT_Water_Crane", 900, "HIGH", "a water column with a swung-out spout, 8 tall")
    a.add(tube([Vector((0, 0, 0)), Vector((0.1, 0, 4)), Vector((0, 0, 7.4))], [0.5, 0.4, 0.35], 8), "iron_black")
    a.add(tube([Vector((0, 0, 7.4)), Vector((1.4, 0, 8.2)), Vector((3.0, 0, 7.0)), Vector((3.2, 0, 5.6))], [0.3, 0.3, 0.3, 0.26], 6), "iron_black")
    a.add(cyl(0.8, 0.8, 0.8, 8), "stone_grey", (0, 0, 0.4))
    return a


def brazier():
    a = dressing("LT_Brazier", 600, "HIGH", "an oil-drum brazier with a warm ember core (candle, not objective orange)")
    a.add(cyl(0.9, 0.8, 2.0, 10), "iron_rust", (0, 0, 1.0))
    a.add(cyl(0.7, 0.7, 0.3, 8), "lamp_glow", (0, 0, 2.0))
    for k in range(3):
        a.add(box(0.15, 0.15, 1.0), "iron_black", (math.cos(TAU * k / 3) * 0.75, math.sin(TAU * k / 3) * 0.75, 0.5))
    return a


def build_dressing():
    return [
        ground_tile("LT_Ground_Cinder", 48.0, "cinder", "ballast_dark", 1),
        ground_tile("LT_Ground_Yard", 48.0, "dirt_path", "cinder", 2),
        cobble_apron(),
        banner("LT_Banner_Moon", "moon_deep", "moon_silver", "moon"),
        banner("LT_Banner_Bone", "bone_dark", "bone_cream", "bone"),
        hearth_ring("LT_HearthRing_Moon", "moon_silver", "moon_deep", "moon"),
        hearth_ring("LT_HearthRing_Bone", "bone_cream", "bone_dark", "bone"),
        rails(),
        buffer_stop(),
        fence_iron(),
        embankment(),
        station_sign(),
        bench(),
        signal_post(),
        barrel_cluster(),
        handcart(),
        luggage(),
        coal_pile(),
        weeds(),
        puddle(),
        water_crane(),
        brazier(),
    ]
