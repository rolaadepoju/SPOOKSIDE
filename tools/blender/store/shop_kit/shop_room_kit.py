"""The SPOOKSIDE curiosity shop interior (room, shelves, drapes, window glass, moon, flames).

Room space (Blender, studs): origin the floor centre, X across (the room is 44 wide), +Y toward the
back wall (the open front, where the camera stands, is at y = -4), Z up. The back wall's inside
face is y = 16 and the side walls' inside faces are x = +-22; the ceiling is z = 14. In Roblox
model space that is (-x, z, y): the back wall is at +Z.

Crooked half-timbered walls (teal plaster over a plum wainscot), leaning posts and sagging tie
beams, Curl ironwork brackets, six candle niches, an arched moon window with iron lattice and
bat silhouettes. The shelves, drapes and lanterns are separate pieces so a phone build can drop
them; the moon, the window glass and the candle flames are plain parts the code tints.
"""

import math
import random

from kit_lib import Kit, beam, blob, box, curl, cyl, deform, extrude, arc_pts, lathe, sphere, tube_path, candle, flame_asset, wobble
from shop_pieces import P, rng
from mathutils import Vector

HALF_W = 22.0
Y_FRONT = -9.0
Y_BACK = 16.0
H = 14.0
WALL_T = 1.2

WIN_X = -8.0
WIN_X0, WIN_X1 = -11.5, -4.5
WIN_Z0 = 4.0
WIN_SPRING = 10.0
WIN_R = 3.5

NICHES_SIDE = [3.5, 11.0]  # y centres on each side wall
NICHE_W, NICHE_Z0, NICHE_Z1 = 2.6, 4.9, 8.5


def wall_columns(u0, u1, z0, z1, openings):
    """Rectangles (ua, ub, za, zb) of a wall slab with rectangular openings (ua, ub, za, zb)."""
    cuts = sorted({u0, u1} | {o[0] for o in openings} | {o[1] for o in openings})
    out = []
    for ua, ub in zip(cuts, cuts[1:]):
        if ub - ua < 1e-6:
            continue
        mid = (ua + ub) / 2
        holes = sorted((o[2], o[3]) for o in openings if o[0] <= mid <= o[1])
        z = z0
        for ha, hb in holes:
            if ha > z:
                out.append((ua, ub, z, ha))
            z = max(z, hb)
        if z < z1:
            out.append((ua, ub, z, z1))
    return out


def room_shell(flames):
    a = Kit("SHOP_Room", 7600)
    rnd = rng("room")
    # ---- floor: planks running toward the back wall
    n = 20
    pw = 2 * HALF_W / n
    for i in range(n):
        x = -HALF_W + pw * (i + 0.5)
        a.add(box(pw - 0.06, Y_BACK - Y_FRONT + 0.4, 0.5), ["dark_wood", "barrel_wood"][i % 2], (x, (Y_BACK + Y_FRONT) / 2, -0.25 + rnd.uniform(-0.03, 0.03)), (0, 0, rnd.uniform(-0.25, 0.25)), uv=("band", 0.35, 0.95))
    # ---- ceiling slab
    a.add(box(2 * HALF_W + 2.4, Y_BACK - Y_FRONT + 2.4, 0.5), "ink_shingle", (0, (Y_BACK + Y_FRONT) / 2, H + 0.25))
    # ---- back wall (plum wainscot to z = 3.6, teal plaster above) with the arched window opening
    wainscot = 3.6
    opening = [(WIN_X0, WIN_X1, WIN_Z0, WIN_SPRING + WIN_R)]
    for ua, ub, za, zb in wall_columns(-HALF_W - WALL_T, HALF_W + WALL_T, 0.0, H, opening):
        sw = "plum_siding" if zb <= wainscot + 0.01 else "teal_plaster"
        if za < wainscot < zb and not (ub <= WIN_X0 or ua >= WIN_X1):
            sw = "teal_plaster"
        a.add(box(ub - ua, WALL_T, zb - za), sw, ((ua + ub) / 2, Y_BACK + WALL_T / 2, (za + zb) / 2), uv=("band", 0.2, 0.9))
    # arch spandrels filling the corners above the window spring line
    for side in (-1, 1):
        cx = WIN_X
        pts = arc_pts(cx, WIN_SPRING, WIN_R, 90 if side < 0 else 90, 180 if side < 0 else 0, 8)
        edge_x = WIN_X0 if side < 0 else WIN_X1
        poly = [(edge_x, WIN_SPRING)] + pts + [(edge_x, WIN_SPRING + WIN_R)]
        poly = [poly[0]] + [p for p in poly[1:-1]] + [poly[-1]]
        a.add(extrude(poly, "y", Y_BACK, Y_BACK + WALL_T), "teal_plaster", uv=("band", 0.2, 0.9))
    # ---- side walls with candle niches
    for side in (-1, 1):
        x_in = side * HALF_W
        opens = [(yc - NICHE_W / 2, yc + NICHE_W / 2, NICHE_Z0, NICHE_Z1) for yc in NICHES_SIDE]
        for ua, ub, za, zb in wall_columns(Y_FRONT - 1.2, Y_BACK, 0.0, H, opens):
            sw = "plum_siding" if zb <= wainscot + 0.01 else "teal_plaster"
            a.add(box(WALL_T - 0.4, ub - ua, zb - za), sw, (x_in + side * (WALL_T - 0.4) / 2, (ua + ub) / 2, (za + zb) / 2), uv=("band", 0.2, 0.9))
        # the niche backs and the stone shelf, lintel, Curl scrolls and candles
        for yc in NICHES_SIDE:
            xb = x_in + side * (WALL_T - 0.4)
            a.add(box(0.2, NICHE_W + 0.2, NICHE_Z1 - NICHE_Z0 + 0.2), "dark_wood", (xb + side * 0.1, yc, (NICHE_Z0 + NICHE_Z1) / 2))
            a.add(box(0.9, NICHE_W + 0.5, 0.25, 0.03), "bone_stone", (x_in - side * 0.1, yc, NICHE_Z0 - 0.02))
            a.add(beam((x_in - side * 0.3, yc - NICHE_W / 2 - 0.2, NICHE_Z1 + 0.15), (x_in - side * 0.3, yc + NICHE_W / 2 + 0.2, NICHE_Z1 + 0.28), 0.38, 0.5), "dark_wood")
            for sy in (-1, 1):
                a.add(curl(0.6, 0.45, 0.07, 1.1, 4, 8), "charcoal_iron", (x_in - side * 0.35, yc + sy * (NICHE_W / 2 + 0.55), NICHE_Z0 + 0.4), (0, 0, -90 * sy))
            for dy, h in ((-0.55, 0.9), (0.15, 1.3), (0.7, 0.7)):
                candle(a, flames, (x_in + side * 0.0 - side * 0.0, yc + dy, NICHE_Z0 + 0.1), h, 0.14, seed=int(yc * 10 + dy * 10), holder=False)
    # ---- timber framing over the plaster: leaning posts, rails and diagonal braces
    def post(x, y, z0, z1, lean, w=0.9):
        a.add(beam((x, y, z0), (x + lean[0], y + lean[1], z1), w, w * 0.9), "dark_wood")

    for x in (-HALF_W + 0.6, -14.5, -1.0, 6.0, 13.5, HALF_W - 0.6):
        if WIN_X0 - 0.5 < x < WIN_X1 + 0.5:
            continue
        post(x, Y_BACK - 0.25, 0.0, H, (rnd.uniform(-0.3, 0.3), 0))
    a.add(beam((-HALF_W, Y_BACK - 0.25, 3.7), (HALF_W, Y_BACK - 0.2, 3.9), 0.5, 0.5), "dark_wood")  # wainscot rail
    a.add(beam((-HALF_W, Y_BACK - 0.25, H - 0.5), (HALF_W, Y_BACK - 0.25, H - 0.35), 0.6, 0.6), "dark_wood")
    for x0, x1 in ((-21.4, -14.8), (-1.0, 5.8), (6.2, 13.2), (13.8, 21.4)):
        a.add(beam((x0, Y_BACK - 0.3, 4.0), (x1, Y_BACK - 0.3, 13.5), 0.4, 0.34), "dark_wood")
    for yc in (-8.2, -3.2, 7.0, 15.4):
        for side in (-1, 1):
            a.add(beam((side * (HALF_W - 0.5), yc, 0.0), (side * (HALF_W - 0.5 - rnd.uniform(-0.2, 0.25)), yc, H), 0.9, 0.9), "dark_wood")
    for side in (-1, 1):
        a.add(beam((side * (HALF_W - 0.3), Y_FRONT + 1.0, 3.7), (side * (HALF_W - 0.3), Y_BACK - 0.5, 3.9), 0.5, 0.5), "dark_wood")
        a.add(beam((side * (HALF_W - 0.3), Y_FRONT + 1.0, H - 0.5), (side * (HALF_W - 0.3), Y_BACK - 0.5, H - 0.4), 0.6, 0.6), "dark_wood")
        for y0, y1 in ((-2.2, 1.8), (6.8, 9.2), (13.4, 15.2)):
            a.add(beam((side * (HALF_W - 0.3), y0, 9.4), (side * (HALF_W - 0.3), y1, 13.6), 0.4, 0.34), "dark_wood")
    # ---- ceiling: crooked tie beams across, two longitudinal beams, Curl brackets
    for i, yb in enumerate((-2.5, 2.0, 6.5, 11.0, 15.0)):
        sag = 0.25 + 0.15 * (i % 2)
        a.add(deform(box(2 * HALF_W, 0.9, 1.0, 0.04), sag=sag), "dark_wood", (0, yb, H - 0.5), (0, 0.35 * (i - 2), 0.4 * (i - 2) * 0.2))
        for side in (-1, 1):
            a.add(curl(1.1, 0.8, 0.12, 1.1, 4, 9), "charcoal_iron", (side * (HALF_W - 1.2), yb - 0.5, H - 3.1), (0, 0, 0 if side > 0 else 180), uv="height")
    for x in (-9.0, 9.0):
        a.add(beam((x, Y_FRONT, H - 1.0), (x + 0.3, Y_BACK, H - 1.1), 0.8, 0.8), "dark_wood")
    # ---- the moon window: leaning timber frame round the arch, iron lattice and Curl scrolls
    frame = arc_pts(WIN_X, WIN_SPRING, WIN_R + 0.35, 0, 180, 12)
    a.add(tube_path([(x, Y_BACK - 0.1, z) for x, z in frame], 0.34, 4), "dark_wood")
    for edge in (WIN_X0 - 0.35, WIN_X1 + 0.35):
        a.add(beam((edge, Y_BACK - 0.1, WIN_Z0 - 0.3), (edge, Y_BACK - 0.1, WIN_SPRING), 0.68, 0.6), "dark_wood")
    a.add(box(WIN_X1 - WIN_X0 + 1.6, 1.3, 0.45, 0.03), "bone_stone", (WIN_X, Y_BACK - 0.45, WIN_Z0 - 0.2))
    for i in range(-1, 2):
        a.add(beam((WIN_X + i * 2.0, Y_BACK + 0.45, WIN_Z0), (WIN_X + i * 2.0, Y_BACK + 0.45, WIN_SPRING + 2.9 - abs(i) * 1.6), 0.14, 0.14), "charcoal_iron")
    for z in (WIN_Z0 + 2.0, WIN_SPRING - 0.2):
        a.add(beam((WIN_X0, Y_BACK + 0.45, z), (WIN_X1, Y_BACK + 0.45, z), 0.14, 0.14), "charcoal_iron")
    for side in (-1, 1):
        a.add(curl(1.0, 0.8, 0.09, 1.2, 4, 9), "charcoal_iron", (WIN_X + side * 2.9, Y_BACK + 0.35, WIN_SPRING - 0.6), (0, 0, 0 if side > 0 else 180))
    # bats against the moon
    for bx, bz, sc, rot in ((-5.7, 11.7, 0.9, 12), (-10.5, 12.2, 0.6, -18), (-7.2, 8.4, 0.5, 6)):
        wing = [(0, 0), (0.5, 0.35), (1.1, 0.25), (1.6, 0.55), (1.45, 0.0), (0.8, -0.18), (0.3, -0.45), (0.0, -0.3)]
        poly = [(x * sc, z * sc) for x, z in wing] + [(-x * sc, z * sc) for x, z in reversed(wing[1:])]
        poly = [(x * sc, z * sc) for x, z in wing] + [(-x * sc, z * sc) for x, z in reversed(wing[1:])]
        a.add(extrude(poly, "y", Y_BACK + 0.52, Y_BACK + 0.6), "charcoal_iron", (bx, 0, bz), (0, rot, 0))
    # a big gold Curl each side of the window on the plaster
    for side in (-1, 1):
        a.add(curl(1.8, 1.3, 0.12, 1.2, 4, 10), "old_gold", (WIN_X + side * 6.0, Y_BACK - 0.35, 6.0), (0, 0, 0 if side > 0 else 180), scale=(1, 0.5, 1))
    return a


def shelf_unit(a, flames, x0, x1, y, z, wall, seed, props=9, side="back", skew=0.6):
    """A crooked shelf board on Curl brackets with small props. wall: 'back' or +-1 (side walls)."""
    rnd = random.Random(seed)
    length = x1 - x0

    def pos(u, zz, off=0.0):
        """(u along the shelf, height, distance off the wall) in room coordinates."""
        if wall == "back":
            return (x0 + u, y - off, zz)
        return (wall * (HALF_W - 0.4 - off), x0 + u, zz)

    cu = length / 2
    cx, cy, cz = pos(cu, z, 0.55)
    if wall == "back":
        a.add(box(length, 1.1, 0.24, 0.02), "crate_wood", (cx, cy, cz), (0, skew, 0), uv=("band", 0.3, 0.9))
    else:
        a.add(box(1.1, length, 0.24, 0.02), "crate_wood", (cx, cy, cz), (skew, 0, 0), uv=("band", 0.3, 0.9))
    for u in (0.45, length - 0.45):
        bx, by, bz = pos(u, z - 0.15, 0.5)
        if wall == "back":
            a.add(curl(0.55, 0.45, 0.07, 1.1, 4, 7), "charcoal_iron", (bx, by + 0.2, bz - 0.95), (0, 0, 0 if u < length / 2 else 180))
        else:
            a.add(curl(0.55, 0.45, 0.07, 1.1, 4, 7), "charcoal_iron", (bx, by, bz - 0.95), (0, 0, 90 if u < length / 2 else -90))
    u = 0.5
    for i in range(props):
        kind = rnd.choice(("jar", "bottle", "books", "jar", "bottle", "pumpkin", "house", "candle"))
        if u > length - 0.7:
            break
        px, py, pz = pos(u + 0.3, z + 0.12, 0.55)
        if kind == "jar":
            r, h = rnd.uniform(0.28, 0.42), rnd.uniform(0.7, 1.2)
            sw = rnd.choice(("sign_teal", "leaves_amber", "rose_siding", "dim_glow", "moss_foliage"))
            a.add(lathe([(0, 0), (r * 0.75, 0), (r, 0.12 * h), (r, 0.72 * h), (r * 0.62, 0.86 * h), (r * 0.58, h), (0, h)], 7), sw, (px, py, pz), uv="height")
            u += 2 * r + 0.15
        elif kind == "bottle":
            r, h = rnd.uniform(0.17, 0.26), rnd.uniform(0.9, 1.5)
            a.add(lathe([(0, 0), (r, 0), (r, 0.5 * h), (r * 0.4, 0.78 * h), (r * 0.34, h), (0, h)], 6), rnd.choice(("green_copper", "sign_teal", "violet_siding", "leaves_plum")), (px, py, pz), uv="height")
            u += 2 * r + 0.15
        elif kind == "books":
            for k in range(rnd.randint(2, 3)):
                a.add(box(rnd.uniform(0.9, 1.2), 0.7, 0.24), rnd.choice(("door_plum", "teal_trim", "old_gold", "rust_shingle")), (px, py, pz + 0.12 + 0.25 * k), (0, 0, rnd.uniform(-9, 9)), uv=("band", 0.3, 0.9))
            u += 1.3
        elif kind == "pumpkin":
            a.add(blob(0.45, 1, (1.0, 1.0, 0.8), 0.06, i), "pumpkin_warm", (px, py, pz + 0.36), uv="height")
            u += 1.0
        elif kind == "house":
            a.add(box(0.7, 0.6, 0.55), "aged_cream", (px, py, pz + 0.28))
            a.add(extrude([(-0.5, 0.0), (0.5, 0.0), (0.0, 0.5)], "y", -0.38, 0.38), "rust_shingle", (px, py, pz + 0.55), (0, rnd.uniform(-8, 8), 0))
            u += 1.1
        else:
            candle(a, flames, (px, py, pz), rnd.uniform(0.5, 0.9), 0.13, seed=seed + i, holder=True)
            u += 0.7


def shelves():
    flames = []
    a = Kit("SHOP_Room_Shelves", 3400)
    # back wall (right of the window): three crooked boards at different heights
    shelf_unit(a, flames, 1.0, 9.0, Y_BACK - 0.3, 8.6, "back", 11, 9, skew=0.7)
    shelf_unit(a, flames, 11.0, 20.0, Y_BACK - 0.3, 9.8, "back", 12, 9, skew=-0.8)
    shelf_unit(a, flames, 5.0, 14.0, Y_BACK - 0.3, 6.6, "back", 13, 9, skew=0.5)
    # back wall (left of the window)
    shelf_unit(a, flames, -21.0, -13.4, Y_BACK - 0.3, 8.2, "back", 14, 8, skew=-0.6)
    # left side wall shelf toward the back (an apothecary board)
    shelf_unit(a, flames, 5.0, 10.0, 0, 9.4, -1, 15, 5, skew=0.5)
    return a, flames


def curtain(a, x0, width, swatch, flip, seed):
    rnd = random.Random(seed)
    folds = 7
    z0, z1 = 0.4, 12.4
    front, back = [], []
    for i in range(folds * 2 + 1):
        x = x0 + width * i / (folds * 2)
        y = 0.38 * math.sin(i * math.pi / 2 + seed) * (1 if i % 2 == 0 else 1) + rnd.uniform(-0.04, 0.04)
        front.append((x, y))
    for i in reversed(range(folds * 2 + 1)):
        x, y = front[i]
        back.append((x, y + 0.2))
    poly = front + back
    bm = extrude(poly, "z", z0, z1)
    deform(bm, taper=(1.0, 1.0), lean=(flip * 0.5, 0.0))
    a.add(bm, swatch, (0, Y_BACK - 0.8, 0), uv="height")


def drapes():
    flames = []
    a = Kit("SHOP_Room_Drapes", 2300)
    curtain(a, -15.2, 3.7, "fabric_plum", -1, 1)
    curtain(a, -3.7, 3.7, "fabric_plum", 1, 3)
    # swag valance across the window and the rod with Curl finials
    pts = [(x, Y_BACK - 0.9, 12.6) for x in (-15.4, -3.5)]
    a.add(beam(pts[0], pts[1], 0.16, 0.16), "charcoal_iron")
    for sx, ang in ((-15.4, 180), (-3.5, 0)):
        a.add(curl(0.3, 0.25, 0.06, 1.0, 4, 8), "old_gold", (sx, Y_BACK - 0.9, 12.45), (0, 0, ang))
    sw = [(-15.0 + 11.2 * i / 10, 12.4 - 0.9 * math.sin(math.pi * i / 10)) for i in range(11)]
    poly = [(x, z) for x, z in sw] + [(x, z + 0.55) for x, z in reversed(sw)]
    a.add(extrude(poly, "y", Y_BACK - 1.2, Y_BACK - 0.7), "awning_plum", uv=("band", 0.3, 0.95))
    # tie-back cords
    for x in (-11.3, -7.7):
        a.add(cyl(0.12, 0.12, 0.6, 5), "old_gold", (x, Y_BACK - 0.5, 4.2), (0, 90, 0))
    # lanterns hung from the tie beams on chains
    from kit2_world import lantern_cage

    for lx, ly, lz, beam_y in ((-9.5, 6.5, 10.4, 6.5), (7.0, 2.0, 10.8, 2.0), (15.0, 11.0, 10.3, 11.0), (-17.5, 2.0, 10.6, 2.0)):
        a.add(beam((lx, ly, lz + 0.5), (lx, ly, 13.0), 0.12, 0.12), "charcoal_iron")
        lantern_cage(a, lx, ly, lz, "paper_glow", 1.3)
    return a, flames


def window_glass():
    a = Kit("SHOP_Room_MoonGlass", 120)
    pts = [(WIN_X0, WIN_Z0)] + [(WIN_X1, WIN_Z0)] + arc_pts(WIN_X, WIN_SPRING, WIN_R, 0, 180, 10)[0:]
    poly = [(WIN_X0, WIN_Z0), (WIN_X1, WIN_Z0), (WIN_X1, WIN_SPRING)] + arc_pts(WIN_X, WIN_SPRING, WIN_R, 0, 180, 10)[1:-1] + [(WIN_X0, WIN_SPRING)]
    a.add(extrude(poly, "y", Y_BACK + 0.6, Y_BACK + 0.72), "dark_glass")
    return a


def moon_disc():
    a = Kit("SHOP_Room_Moon", 120)
    a.add(cyl(1.5, 1.5, 0.1, 18), "bone_white", (WIN_X + 0.6, Y_BACK + 0.5, WIN_SPRING + 0.8), (90, 0, 0))
    return a
