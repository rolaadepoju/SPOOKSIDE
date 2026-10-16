"""Shared geometry helpers for the Shop v2 production kit (build_shop_kit.py).

Everything builds on the Crooked Suburb pass-2 atlas (CS_Kit2 / CS_KitAtlas2, already uploaded):
`Kit` is `kit2_common.Asset` with three extras (several swatches in one mesh, a pre-rotation matrix,
a lid pose), the rest are small closed-mesh builders (coins, stacks, mounds, pouches, candles).
Units are studs, Z up, front = -Y. The Roblox importer maps Blender (x, y, z) to Roblox (-x, z, y).
Rotations handed to `Kit.add` are in DEGREES (X, then Y, then Z), like the other kits.
"""

import math
import os
import random
import sys
import zlib

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
BLENDER_TOOLS = os.path.join(REPO, "tools", "blender")
KIT_DIR = os.path.join(BLENDER_TOOLS, "environment", "crooked_suburb")
for p in (BLENDER_TOOLS, KIT_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

import build_kit as K  # noqa: E402
import kit2_common as C  # noqa: E402
import props_common as PC  # noqa: E402
import validate_skin  # noqa: E402,F401
from build_kit import blob, box, cyl, deform, sphere, tube  # noqa: E402,F401

# Teal cloth is "organic" here (smooth shaded) like the plum and burlap swatches.
C.ORGANIC.add(C.S["awning_teal"])
C.ORGANIC.add(C.S["awning_plum"])
C.ORGANIC.add(C.S["door_plum"])

# Coin language (assets/ui/rewards/reward_coin_hero.png): bronze rim, teal enamel centre, a gold
# crooked house with a smoke Curl, a dark crescent.
RIM = ("muted_pumpkin", "old_gold")


class Kit(C.Asset):
    """A kit asset. `swatch` may be a list: face.material_index then picks from it."""

    def __init__(self, name, budget):
        super().__init__(name, budget)
        self.pivot = "custom"

    def add(self, part, swatch, at=(0, 0, 0), rot=(0, 0, 0), uv="height", scale=None, rotm=None):
        multi = isinstance(swatch, (list, tuple))
        mode, fixed, band = 0, 0.0, None
        if uv == "face":
            mode = 1
        elif isinstance(uv, tuple) and uv[0] == "fixed":
            mode, fixed = 2, uv[1]
        elif isinstance(uv, tuple) and uv[0] == "band":
            mode, band = 2, (uv[1], uv[2])
        part.faces.ensure_lookup_table()
        if multi:
            ids = [C.S[s] for s in swatch]
            per_face = [ids[min(f.material_index, len(ids) - 1)] for f in part.faces]
        else:
            index = C.S[swatch] if isinstance(swatch, str) else swatch
        C.orient_outward(part)
        part.faces.ensure_lookup_table()
        for i, f in enumerate(part.faces):
            f.material_index = per_face[i] if multi else index
        if scale is not None:
            bmesh.ops.scale(part, vec=scale, verts=part.verts)
        if rotm is not None:
            bmesh.ops.transform(part, matrix=rotm, verts=part.verts)
        m = (
            Matrix.Translation(Vector(at))
            @ Matrix.Rotation(math.radians(rot[2]), 4, "Z")
            @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
            @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
        )
        bmesh.ops.transform(part, matrix=m, verts=part.verts)
        mesh = bpy.data.meshes.new("_tmp")
        part.to_mesh(mesh)
        part.free()
        before = len(self.bm.faces)
        self.bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
        self.bm.faces.ensure_lookup_table()
        rnd = self.rnd
        for i in range(before, len(self.bm.faces)):
            f = self.bm.faces[i]
            f[self.mode_layer] = mode
            if band:
                f[self.v_layer] = band[0] + (band[1] - band[0]) * rnd.random()
            else:
                f[self.v_layer] = fixed if mode == 2 else rnd.random()

    def pose_x(self, deg):
        """Bake a rotation about the asset origin's X axis (a lid thrown open on its hinge)."""
        bmesh.ops.rotate(
            self.bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(deg), 3, "X"), verts=self.bm.verts
        )

    def tris(self):
        return sum(len(f.verts) - 2 for f in self.bm.faces)


# ------------------------------------------------------------------------------------------------
# Small shapes (each returns a temporary bmesh for Kit.add)
# ------------------------------------------------------------------------------------------------


def extrude(poly, axis, a0, a1):
    """A closed prism from a 2D polygon. axis 'y': poly is (x, z), extruded along y a0..a1;
    'x': poly is (y, z); 'z': poly is (x, y)."""
    bm = bmesh.new()

    def pt(u, v, w):
        if axis == "y":
            return (u, w, v)
        if axis == "x":
            return (w, u, v)
        return (u, v, w)

    lo = [bm.verts.new(pt(u, v, a0)) for u, v in poly]
    hi = [bm.verts.new(pt(u, v, a1)) for u, v in poly]
    bm.faces.new(list(reversed(lo)))
    bm.faces.new(hi)
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    return bm


def arc_pts(cx, cz, r, a0, a1, n):
    return [
        (cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
        for i in range(n + 1)
    ]


def lathe(profile, seg=10):
    return PC.lathe(profile, seg)


def wobble(bm, amount=0.04, seed=0, axis=(1.0, 1.0, 1.0)):
    return PC.wobble(bm, amount, seed, axis)


def curl(stem, radius, thick, turns=1.15, sides=4, n=9):
    return PC.curl(stem, radius, thick, turns, sides, n)


def beam(a, b, w, d=None, bevel=0.0):
    return PC.beam(Vector(a), Vector(b), w, d, bevel)


def tube_path(points, r, sides=4):
    pts = [Vector(p) for p in points]
    return tube(pts, r, sides)


def catenary_pts(a, b, sag, n):
    a, b = Vector(a), Vector(b)
    out = []
    for i in range(n + 1):
        t = i / n
        p = a.lerp(b, t)
        p.z -= sag * 4 * t * (1 - t)
        out.append(p)
    return out


def orient_to(normal, spin=0.0):
    q = Vector(normal).normalized().to_track_quat("Z", "Y")
    m = q.to_matrix() @ Matrix.Rotation(spin, 3, "Z")
    return m.to_4x4()


# ------------------------------------------------------------------------------------------------
# Coins
# ------------------------------------------------------------------------------------------------

COIN_R = 0.42
COIN_T = 0.1


def coin_small(R=COIN_R, t=COIN_T, n=8):
    """The coin at heap scale: bronze rim (material 0), teal enamel dish (material 1). 46 tris."""
    bm = bmesh.new()
    angles = [2 * math.pi * i / n for i in range(n)]

    def ring(k, z):
        return [bm.verts.new((R * k * math.cos(a), R * k * math.sin(a), z)) for a in angles]

    bot, top, edge, dish = ring(1.0, -t / 2), ring(1.0, t / 2), ring(0.72, t / 2 + 0.012), ring(0.66, t / 2 - 0.02)
    centre = bm.verts.new((0, 0, t / 2 - 0.02))
    bm.faces.new(list(reversed(bot))).material_index = 0
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i])).material_index = 0
        bm.faces.new((top[i], top[j], edge[j], edge[i])).material_index = 0
        bm.faces.new((edge[i], edge[j], dish[j], dish[i])).material_index = 0
        bm.faces.new((dish[i], dish[j], centre)).material_index = 1
    return bm


def coin_plain(R=COIN_R, t=COIN_T, n=8):
    return cyl(R, R, t, n)


def coin_hero(R=0.5, t=0.14, n=14):
    """SHOP_Coin_Single: the real coin language. Face +Z. Crooked bronze disc, raised rim, teal
    enamel centre, a gold crooked house with a smoke Curl and a dark crescent. Material 0 bronze,
    1 teal, 2 gold, 3 dark."""
    bm = bmesh.new()
    angles = [2 * math.pi * i / n for i in range(n)]

    def rad(a, k):
        return R * k * (1 + 0.045 * math.sin(2 * a + 0.7) + 0.03 * math.sin(3 * a + 1.9))

    def ring(k, z):
        return [bm.verts.new((rad(a, k) * math.cos(a), rad(a, k) * math.sin(a), z)) for a in angles]

    def band(a, b, mi):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i])).material_index = mi

    bot_o, top_o = ring(1.0, -t / 2), ring(1.0, t / 2)
    crest, inner, dish = ring(0.9, t / 2 + 0.035), ring(0.74, t / 2 + 0.01), ring(0.7, t / 2 - 0.025)
    band(bot_o, top_o, 0)
    band(top_o, crest, 0)
    band(crest, inner, 0)
    band(inner, dish, 0)
    c = bm.verts.new((0, 0, t / 2 - 0.025))
    for i in range(n):
        bm.faces.new((dish[i], dish[(i + 1) % n], c)).material_index = 1
    # back: a simple dished rim and teal back
    b_edge, b_dish = ring(0.78, -t / 2 - 0.012), ring(0.72, -t / 2 + 0.02)
    bc = bm.verts.new((0, 0, -t / 2 + 0.02))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((b_edge[i], bot_o[i], bot_o[j], b_edge[j])).material_index = 0
        bm.faces.new((b_dish[i], b_edge[i], b_edge[j], b_dish[j])).material_index = 0
        bm.faces.new((b_dish[j], b_dish[i], bc)).material_index = 1
    # house (gold) and chimney, a little off centre
    z0 = t / 2 - 0.025
    s = R * 0.5
    house = [(-0.5 * s, -0.55 * s), (0.5 * s, -0.55 * s), (0.5 * s, 0.1 * s), (0.0, 0.62 * s), (-0.5 * s, 0.1 * s)]
    lo = [bm.verts.new((x - 0.08 * R, y - 0.04 * R, z0)) for x, y in house]
    hi = [bm.verts.new((x - 0.08 * R, y - 0.04 * R, z0 + 0.05)) for x, y in house]
    bm.faces.new(hi).material_index = 2
    for i in range(5):
        j = (i + 1) % 5
        bm.faces.new((lo[i], lo[j], hi[j], hi[i])).material_index = 2
    # the door (dark)
    door = [(-0.1 * s - 0.08 * R, -0.55 * s - 0.04 * R), (0.1 * s - 0.08 * R, -0.55 * s - 0.04 * R), (0.1 * s - 0.08 * R, -0.12 * s - 0.04 * R), (-0.1 * s - 0.08 * R, -0.12 * s - 0.04 * R)]
    dv = [bm.verts.new((x, y, z0 + 0.052)) for x, y in door]
    bm.faces.new(list(reversed(dv))).material_index = 3
    return bm


def coin_hero_extras(R=0.5, t=0.14):
    """The smoke Curl (gold) and crescent (dark) as separate tubes for Kit.add."""
    z = t / 2 - 0.02
    smoke = tube(
        [Vector((0.2 * R + 0.35 * R * math.cos(a) * (1 - 0.6 * k), 0.38 * R + 0.3 * R * math.sin(a) * (1 - 0.6 * k) + 0.0 * k, z + 0.03))
         for k, a in ((i / 8, math.pi * 1.1 - i / 8 * 2 * math.pi * 1.1) for i in range(9))],
        0.028,
        3,
    )
    cres = tube(
        [Vector((-0.42 * R + 0.2 * R * math.cos(math.radians(a)), 0.42 * R + 0.2 * R * math.sin(math.radians(a)), z + 0.03))
         for a in (200, 240, 280, 320, 360, 400)],
        0.022,
        3,
    )
    return smoke, cres


def column(n, R, t, sides, rnd, lean=0.0, top_teal=True):
    """A crooked stack of n coins as one closed prism: rows alternate gold/bronze, the top is a
    teal dish. Material 0 gold, 1 bronze, 2 teal. 2*sides tris per row."""
    bm = bmesh.new()
    rings = []
    for i in range(n + 1):
        k = 1 + rnd.uniform(-0.035, 0.035)
        ox, oy = rnd.uniform(-0.03, 0.03) * R + lean * i * 0.012, rnd.uniform(-0.03, 0.03) * R
        ph = rnd.uniform(-0.2, 0.2)
        z = i * t * 0.96
        rings.append([bm.verts.new((ox + R * k * math.cos(2 * math.pi * s / sides + ph), oy + R * k * math.sin(2 * math.pi * s / sides + ph), z)) for s in range(sides)])
    for i in range(n):
        a, b = rings[i], rings[i + 1]
        for s in range(sides):
            bm.faces.new((a[s], a[(s + 1) % sides], b[(s + 1) % sides], b[s])).material_index = i % 2
    bm.faces.new(list(reversed(rings[0]))).material_index = 1
    top = rings[-1]
    if top_teal:
        cen = bm.verts.new((sum(v.co.x for v in top) / sides, sum(v.co.y for v in top) / sides, top[0].co.z - 0.015))
        for s in range(sides):
            bm.faces.new((top[s], top[(s + 1) % sides], cen)).material_index = 2
    else:
        bm.faces.new(top).material_index = 0
    return bm


def mound(rx, ry, h, seed=0):
    """A heap body: a flattened ellipsoid, half buried (80 tris, lumpy)."""
    return blob(1.0, 1, (rx, ry, h), 0.07, seed)


def place_coin(a, rnd, pos, normal=(0, 0, 1), R=COIN_R, t=COIN_T, full=False, spin=None):
    spin = rnd.uniform(0, math.tau) if spin is None else spin
    n = Vector(normal)
    n += Vector((rnd.uniform(-0.18, 0.18), rnd.uniform(-0.18, 0.18), 0))
    m = orient_to(n, spin)
    if full:
        a.add(coin_small(R, t, 8), RIM_TEAL, pos, uv=("band", 0.25, 0.8), rotm=m)
    else:
        a.add(coin_plain(R, t, 8), RIM[rnd.randint(0, 1)], pos, uv=("band", 0.25, 0.85), rotm=m)


RIM_TEAL = ["muted_pumpkin", "sign_teal"]


def heap(a, rnd, centre, rx, ry, h, plain, full, R=COIN_R, t=COIN_T, mound_swatch="old_gold", with_mound=True, seed=0):
    """A heap of coins on a flattened mound. Coins sit on the surface tilted to the slope."""
    cx, cy, cz = centre
    zc = cz + h * 0.05
    if with_mound:
        a.add(mound(rx * 0.92, ry * 0.92, h * 0.92, seed), mound_swatch, (cx, cy, zc), uv="face")
    total = plain + full
    for i in range(total):
        u = rnd.random() ** 0.6 * 0.96
        ang = rnd.uniform(0, math.tau)
        x, y = u * rx * math.cos(ang), u * ry * math.sin(ang)
        z = zc + h * math.sqrt(max(0.0, 1 - u * u)) * 0.98
        nrm = Vector((x / (rx * rx), y / (ry * ry), (z - zc) / (h * h) if h else 1)).normalized()
        if nrm.z < 0.2:
            nrm = Vector((nrm.x, nrm.y, 0.2)).normalized()
        place_coin(a, rnd, (cx + x, cy + y, z + t * 0.2), nrm, R, t, full=(i >= plain))


def scatter(a, rnd, centre, n_plain, n_full, spread, R=COIN_R, t=COIN_T, lean=2, z=0.0):
    """Loose coins lying on a surface (a few leaning on their edge)."""
    cx, cy = centre
    for i in range(n_plain + n_full):
        full = i >= n_plain
        ang = rnd.uniform(0, math.tau)
        d = spread * math.sqrt(rnd.random())
        pos = (cx + d * math.cos(ang), cy + d * math.sin(ang))
        if full and (i - n_plain) < lean:
            place_coin(a, rnd, (pos[0], pos[1], z + R * 0.8), (math.cos(ang) * 0.9, math.sin(ang) * 0.9, 0.55), R, t, full=True)
        else:
            place_coin(a, rnd, (pos[0], pos[1], z + t * 0.55), (0, 0, 1), R, t, full=full)


def stack(a, rnd, pos, n, R=COIN_R, t=COIN_T, lean=0.0, sides=7):
    a.add(column(n, R, t, sides, rnd, lean), ["muted_pumpkin", "old_gold", "sign_teal"], pos, uv=("band", 0.25, 0.85))


# ------------------------------------------------------------------------------------------------
# Candles and flames
# ------------------------------------------------------------------------------------------------


def candle(a, flames, pos, h=0.9, r=0.13, seed=0, drip=True, flame_scale=1.0, holder=True):
    x, y, z = pos
    rnd = random.Random(seed)
    if holder:
        a.add(cyl(r * 2.1, r * 1.7, 0.14, 7), "old_gold", (x, y, z + 0.07))
        z += 0.14
    a.add(cyl(r, r * 0.9, h, 7), "paper_cream", (x, y, z + h / 2), uv=("band", 0.55, 0.95))
    if drip:
        a.add(blob(r * 0.42, 1, (1, 1, 1.9), 0.1, seed), "paper_cream", (x + r * 0.85, y - r * 0.2, z + h * 0.78), uv=("band", 0.6, 0.95))
    a.add(box(0.035, 0.035, 0.1), "charcoal_iron", (x, y, z + h + 0.04))
    flames.append((x, y, z + h + 0.05, flame_scale * rnd.uniform(0.9, 1.1)))


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def pleat(bm, z0, z1, amp, k=7, phase=0.0, ripple=0.0):
    """Radial folds: from z0 (none) to z1 (full amp) the radius ripples k times round the axis."""
    for v in bm.verts:
        r = math.hypot(v.co.x, v.co.y)
        if r < 1e-5:
            continue
        th = math.atan2(v.co.y, v.co.x)
        f = 1 + amp * smoothstep(z0, z1, v.co.z) * math.sin(k * th + phase)
        v.co.x *= f
        v.co.y *= f
        if ripple:
            v.co.z += ripple * math.sin(k * th + phase) * smoothstep(z0, z1, v.co.z)
    return bm


def ruffle(z0, r_neck, r_out, h, seg=14, k=6, amp=0.2, phase=0.0):
    """The gathered mouth of a tied bag: pinched at the cord, flaring into a crinkled frill."""
    prof = [
        (0, z0), (r_neck, z0), (r_neck * 1.35, z0 + h * 0.22), (r_out * 0.78, z0 + h * 0.55),
        (r_out, z0 + h * 0.86), (r_out * 0.86, z0 + h), (r_out * 0.45, z0 + h * 0.92), (0, z0 + h * 0.88),
    ]
    bm = lathe(prof, seg)
    return pleat(bm, z0 + h * 0.1, z0 + h, amp, k, phase, ripple=h * 0.12)


def flame_asset(name, flames, budget=400):
    a = Kit(name, budget)
    for x, y, z, s in flames:
        a.add(cyl(0.11 * s, 0.012, 0.36 * s, 5), "candle_glow", (x, y, z + 0.17 * s))
        a.add(sphere(0.11 * s, 6, 3), "candle_glow", (x, y, z + 0.0))
    return a
