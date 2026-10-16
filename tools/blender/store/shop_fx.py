"""Atmosphere pieces for the Shop v2 sheet: bats against the window moon, dust motes in the light,
four-point glints on the coins."""

import random

import shop_props as S
from shop_props import B, K, curl, mat


def _bat_points():
    right = [(0.0, 0.1), (0.05, 0.2), (0.09, 0.12), (0.22, 0.2), (0.5, 0.3), (0.82, 0.12), (0.72, 0.02), (0.62, 0.07),
             (0.52, -0.06), (0.4, 0.0), (0.27, -0.12), (0.12, -0.03), (0.0, -0.16)]
    left = [(-x, z) for x, z in reversed(right[1:-1])]
    return right + left


def bats(parent, spots, name="Bat"):
    """Flat ink bat silhouettes (wing scallops, a curl tail) hung against the window moon."""
    ink = mat("BatInk", "deepMoon", rough=1.0, grad=None, mottle=0)
    for i, (x, y, z, sc, rot) in enumerate(spots):
        plate = S.poly_extrude(_bat_points(), 0.02)
        b = B().add(plate, 0)
        b.add(curl(0.1, 0.06, 0.012, 1.0, 4), 0, (0, 0.01, -0.15), (0, 0, 0))
        b.build("%s%d" % (name, i), [ink], parent=parent, loc=(x, y, z), rot=(0, rot, 0), scale=sc, shadow=False)


def dust(centre, spread, n, seed=0, strength=5.0):
    """Floating motes: tiny emissive specks that bloom into sparkle in the light shafts."""
    rnd = random.Random(seed)
    b = B()
    for _ in range(n):
        p = (rnd.uniform(-spread[0], spread[0]), rnd.uniform(-spread[1], spread[1]), rnd.uniform(-spread[2], spread[2]))
        b.add(K.sphere(rnd.uniform(0.008, 0.02), 5, 4), 0, p)
    return b.build("Dust", [S.glow_mat("DustGlow", "candle", strength)], loc=centre, shadow=False)


def sparkles(centre, spread, n, seed=0, size=(0.05, 0.14), strength=14.0, name="Sparkles"):
    """Four-point glints (flat stars facing the camera): coin glitter, candle stars."""
    rnd = random.Random(seed)
    b = B()
    for _ in range(n):
        s = rnd.uniform(*size)
        pts = [(0, s), (s * 0.14, s * 0.14), (s, 0), (s * 0.14, -s * 0.14), (0, -s), (-s * 0.14, -s * 0.14), (-s, 0), (-s * 0.14, s * 0.14)]
        plate = S.poly_extrude(pts, 0.002)
        b.add(plate, 0, (rnd.uniform(-spread[0], spread[0]), rnd.uniform(-spread[1], spread[1]), rnd.uniform(-spread[2], spread[2])),
              (0, rnd.uniform(-25, 25), 0))
    return b.build(name, [S.glow_mat("SparkleGlow", "bone", strength)], loc=centre, shadow=False)
