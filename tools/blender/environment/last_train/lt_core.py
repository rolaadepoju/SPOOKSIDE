"""Last Train kit: core assets (collision anchors, objective, team and landmark pieces).

Core assets are never dropped by a quality tier. Every asset's footprint matches the collision box
that carries it in src/shared/Maps/LastTrain/Layout.luau (see the box comment next to each builder).
Blender axes: front = -Y, base at Z = 0, 1 BU = 1 stud. Crooked silhouettes (leans, sags, twists) keep
the Crooked & Candlelit language; every roof and wall top stays at or above the collision height.
"""

import math
import random
import zlib

from mathutils import Vector

from lt_common import (
    Asset,
    battens,
    battens_x,
    blob,
    box,
    curl,
    cyl,
    deform,
    lantern_box,
    planks,
    prism,
    ring,
    roof_crooked,
    roof_gable,
    shingle_courses,
    shutters,
    sphere,
    tube,
    wedge,
)

TAU = math.pi * 2


def rng(name):
    return random.Random(zlib.crc32(name.encode()))


def B(a, sx, sy, sz, x, y, z0, swatch, bevel=0.0, rot=(0, 0, 0)):
    """A box with its base at z0 (centre x, y)."""
    a.add(box(sx, sy, sz, bevel=bevel), swatch, (x, y, z0 + sz / 2), rot)


def post(a, x, y, z0, h, w, swatch, lean=(0.0, 0.0)):
    a.add(deform(box(w, w, h, bevel=min(0.06, w / 6)), lean=lean), swatch, (x, y, z0 + h / 2))


def wheel(a, x, y, z, r, axis="x", swatch="iron_black"):
    """A spoked-look wheel: a rim cylinder and a hub (axis along X or Y)."""
    rot = (0, 90, 0) if axis == "x" else (90, 0, 0)
    a.add(cyl(r, r, 0.55, 14), swatch, (x, y, z), rot)
    a.add(cyl(r * 0.45, r * 0.45, 0.7, 8), "steel_pale", (x, y, z), rot)


def window_pair(a, x, y_face, z, w, h, glow="window_glow", frame="wood_cream"):
    """A framed window on a wall facing -Y (frame proud of the wall, lit glass behind)."""
    a.add(box(w + 0.5, 0.35, h + 0.5, bevel=0.04), frame, (x, y_face - 0.1, z))
    a.add(box(w, 0.2, h), glow, (x, y_face - 0.28, z))
    a.add(box(0.12, 0.24, h), "iron_black", (x, y_face - 0.38, z))
    a.add(box(w, 0.24, 0.12), "iron_black", (x, y_face - 0.38, z))


# ------------------------------------------------------------------------------------------------
# Depots (Layout: depot_shell, 50 x 18 x 43.5, yaw -90 so the gate faces east; walls are collision)
# ------------------------------------------------------------------------------------------------


def depot(name, scheme):
    a = Asset(name, budget=5200, note="hearth hall; front (the platform gate) at -Y; walls match hall_* boxes")
    walls, trim, roof, banner = scheme["walls"], scheme["trim"], scheme["roof"], scheme["mark"]
    W, D, H, T = 50.0, 43.5, 18.0, 3.0
    fy = -(D / 2 - T / 2)  # front wall centre
    by = D / 2 - T / 2
    rnd = rng(name)

    def seg(x0, x1, z0, z1, y, sw=walls, t=T):
        if x1 - x0 > 0.01 and z1 - z0 > 0.01:
            B(a, x1 - x0, t, z1 - z0, (x0 + x1) / 2, y, z0, sw)

    # Back wall, side walls with their doors, front wall with the gate and two throw windows.
    seg(-W / 2, W / 2, 0, H, by)
    for side in (-1, 1):
        x = side * (W / 2 - T / 2)
        # side wall along Y: door gap y in [-10.75, 5.25] (world door 16 wide), lintel from z 10
        B(a, T, (-10.75) - (-D / 2), H, x, (-D / 2 + -10.75) / 2, 0, walls)
        B(a, T, D / 2 - 5.25, H, x, (D / 2 + 5.25) / 2, 0, walls)
        B(a, T, 16.0, H - 10.0, x, -2.75, 10.0, walls)
        # door frame and a hanging lantern bracket
        B(a, T + 0.6, 0.6, 10.4, x, -10.75, 0, trim)
        B(a, T + 0.6, 0.6, 10.4, x, 5.25, 0, trim)
        B(a, T + 0.6, 17.2, 0.7, x, -2.75, 10.0, trim)
    # front wall (gate 16 wide, windows 8 wide with a 3-stud sill and a head from 9)
    seg(-W / 2, -20, 0, H, fy)
    seg(20, W / 2, 0, H, fy)
    seg(-12, -8, 0, H, fy)
    seg(8, 12, 0, H, fy)
    for wx in (-16, 16):
        seg(wx - 4, wx + 4, 0, 3, fy)
        seg(wx - 4, wx + 4, 9, H, fy)
        window_pair(a, wx, -D / 2, 6, 7.4, 5.4, glow="window_glow", frame=trim)
    seg(-8, 8, 11, H, fy)
    a.add(box(17.2, 0.7, 0.8), trim, (0, -D / 2 - 0.1, 11.1))
    for gx in (-8.3, 8.3):
        B(a, 0.7, 0.9, 11.0, gx, -D / 2 - 0.1, 0, trim)
    # plinth band of uneven stones, crooked corner buttresses (each leans its own way)
    for sx in (-1, 1):
        for sy in (-1, 1):
            lean = (sx * rnd.uniform(0.25, 0.55), sy * rnd.uniform(0.15, 0.4))
            post(a, sx * (W / 2 - 0.2), sy * (D / 2 - 0.2), 0, H + 1.2, 1.8, trim, lean=lean)
    x = -W / 2 - 0.4
    while x < W / 2 + 0.4:
        w = min(rnd.uniform(2.2, 3.6), W / 2 + 0.4 - x)
        B(a, w - 0.12, 0.6, rnd.uniform(1.9, 2.5), x + w / 2, -D / 2 - 0.1, 0, "stone_grey" if rnd.random() < 0.6 else "stone_pale", bevel=0.06)
        x += w
    # board-and-batten over the plum walls: front (beside the gate and windows), back and sides
    for x0, x1 in ((-W / 2 + 1.2, -20.4), (-11.6, -8.4), (8.4, 11.6), (20.4, W / 2 - 1.2)):
        battens(a, x0, x1, -D / 2, 2.4, H - 0.4, spacing=2.4, swatch=trim, seed=zlib.crc32(f"{name}{x0}".encode()))
    battens(a, -W / 2 + 1.2, W / 2 - 1.2, D / 2 + 0.4, 0.4, H - 0.4, spacing=3.0, swatch=trim, seed=7, out=1.0)
    for side in (-1, 1):
        for y0, y1 in ((-D / 2 + 1.2, -11.6), (6.1, D / 2 - 1.2)):
            battens_x(a, y0, y1, side * W / 2, 0.4, H - 0.4, spacing=2.8, swatch=trim, seed=zlib.crc32(f"{name}{side}{y0}".encode()), out=side)
    # the two hall pillars behind the stand (Layout hall_pillar_n/s: cylinders r 1.4, 18 tall at
    # x +-10, y +9.25 in this frame): iron-banded timber posts with a stone foot and a cream capital
    for px in (-10.0, 10.0):
        a.add(cyl(1.4, 1.4, H - 1.4, 12), "wood_dark", (px, 9.25, (H - 1.4) / 2 + 0.7))
        a.add(cyl(1.75, 1.85, 1.2, 12), "stone_grey", (px, 9.25, 0.6))
        a.add(cyl(1.85, 1.6, 0.9, 12), trim, (px, 9.25, H - 0.45))
        for bz in (5.0, 11.0):
            a.add(cyl(1.5, 1.5, 0.35, 12), "iron_black", (px, 9.25, bz))
    # crooked shutters on the two throw windows
    for wx in (-16, 16):
        shutters(a, wx, -D / 2, 6, 7.4, 5.4, swatch=banner, seed=zlib.crc32(f"{name}{wx}".encode()))
    # the gable roof: ridge along Y (front-to-back), crooked: it sags and one end sits higher
    rise = 7.6
    gable = roof_crooked(D, W, rise, thick=0.6, overhang=1.4, sag=1.6, skew=1.2)
    a.add(gable, roof, (0, 0, H - 0.2), (0, 0, 90))
    shingle_courses(a, D, W, rise, (0, 0, H - 0.2), overhang=1.4, rows=6, swatch=roof, yaw=90, sag=1.6, skew=1.2, seed=len(name))
    # the platform gate's canopy: a sagging slab on two iron brackets, scalloped fascia, two lanterns
    canopy = deform(box(20.0, 4.2, 0.45, bevel=0.06), sag=0.35)
    a.add(canopy, roof, (0, -D / 2 - 2.3, 12.3), (-9, 0, 0))
    for k in range(-4, 5):
        a.add(cyl(0.75, 0.75, 0.3, 8), "wood_cream", (k * 2.2, -D / 2 - 4.35, 11.85), (90, 0, 0))
    for gx in (-9.2, 9.2):
        a.add(deform(box(0.4, 4.0, 0.4), lean=(0.0, 0.0)), "iron_black", (gx, -D / 2 - 2.0, 11.6), (-38, 0, 0))
        a.add(curl(0.45, 0.4, 0.07), "iron_black", (gx, -D / 2 - 3.6, 11.2), (90, 0, 0))
        lantern_box(a, (gx, -D / 2 - 4.0, 10.0), s=1.0)
    # front gable face: a round clock window under the ridge and a bargeboard curl
    a.add(prism([(-W / 2 - 0.4, 0), (W / 2 + 0.4, 0), (0, rise - 0.9)], 0, 0.9), walls, (0, -D / 2 + 0.2, H), (90, 0, 0))
    a.add(cyl(2.3, 2.3, 0.5, 18), "wood_cream", (0, -D / 2 - 0.35, H + 3.1), (90, 0, 0))
    a.add(cyl(1.9, 1.9, 0.3, 18), "paper_glow", (0, -D / 2 - 0.62, H + 3.1), (90, 0, 0))
    a.add(box(0.2, 0.4, 3.6), "iron_black", (0, -D / 2 - 0.8, H + 3.1))
    a.add(box(3.6, 0.4, 0.2), "iron_black", (0, -D / 2 - 0.8, H + 3.1))
    # chimney with a curl cap
    post(a, 12, 8, H + 3.2, 6.2, 2.4, "brick_dark", lean=(0.5, 0.3))
    a.add(curl(0.5, 0.45, 0.08), "iron_black", (12.5, 8.3, H + 9.5))
    # station sign board over the gate and the team mark (a board, banners are dressing)
    a.add(box(9.5, 0.5, 2.2, bevel=0.06), banner, (0, -D / 2 - 0.55, H + 0.3))
    a.add(box(7.0, 0.52, 0.8), "paper_cream", (0, -D / 2 - 0.85, H + 0.3))
    if scheme["cote"]:
        # bell cote on the ridge (Depot B)
        post(a, 0, 6, H + rise - 0.6, 3.4, 0.5, "iron_black")
        a.add(box(3.4, 3.4, 0.5), roof, (0, 6, H + rise + 2.8), (0, 0, 0))
        a.add(cyl(1.0, 0.6, 1.4, 10), "brass_old", (0, 6, H + rise + 1.6))
    else:
        # clock gable finial (Depot A)
        a.add(cyl(0.15, 0.15, 3.2, 6), "iron_black", (0, -D / 2 + 1.2, H + rise + 0.4))
        a.add(sphere(0.45, 8, 6), "brass_old", (0, -D / 2 + 1.2, H + rise + 2.2))
    a.socket("Gate", (0, -D / 2, 0))
    a.collision = "none on the mesh: invisible hall_* wall boxes are the collision (the depot's walls, lintels, sills)"
    return a


# ------------------------------------------------------------------------------------------------
# Stand dais, platforms
# ------------------------------------------------------------------------------------------------


def stand_dais():
    a = Asset("LT_StandDais", budget=1200, note="Hearth stand: the team pumpkin rests on top (1.0)")
    a.add(cyl(7.0, 6.7, 0.5, 28), "stone_grey", (0, 0, 0.25))
    a.add(cyl(6.2, 6.0, 0.55, 28, bevel=0.0), "stone_pale", (0, 0, 0.78))
    a.add(ring(2.6, 3.4, 0.08, 24), "brass_old", (0, 0, 1.0))
    # three candle stubs on iron posts around the stand (no collision)
    for k in range(3):
        t = TAU * (k / 3 + 0.08)
        x, y = math.cos(t) * 5.4, math.sin(t) * 5.4
        a.add(cyl(0.18, 0.18, 2.2, 6), "iron_black", (x, y, 2.1))
        a.add(cyl(0.34, 0.26, 0.5, 8), "iron_black", (x, y, 3.3))
        a.add(cyl(0.2, 0.12, 0.45, 6), "lamp_glow", (x, y, 3.78))
    a.collision = "walkable layout cylinder (stand_dais); candle stubs CanCollide off"
    return a


def platform(name, trim):
    a = Asset(name, budget=4200, note="lantern-lit platform: track side at -X (A faces east)")
    # deck 18 (X) x 44 (Y) top 1.2, aprons beyond (ramp boxes: 4 studs W/E, 4 N/S)
    for i in range(0, 44):
        pass
    B(a, 18, 44, 1.0, 0, 0, 0, "stone_grey")
    planks(a, -8.6, 8.6, -21.6, 21.6, 1.2, n=40)
    # coping stones on both long edges
    for sx in (-1, 1):
        B(a, 1.0, 44.4, 0.5, sx * 8.9, 0, 0.9, "stone_pale", bevel=0.05)
    # track-side edge stripe in the team's mark colour (moon silver / bone cream) every 2.2 studs
    for k in range(-9, 10):
        B(a, 0.7, 1.1, 0.12, -8.9, k * 2.3, 1.2, trim)
    # ramp aprons: W/E (width 16) and N/S (width 14)
    for sx in (-1, 1):
        a.add(wedge(16, 4, 1.2), "stone_grey", (sx * 11, 0, 0), (0, 0, 90 if sx > 0 else -90))
    for sy in (-1, 1):
        a.add(wedge(14, 4, 1.2), "stone_grey", (0, sy * 24, 0), (0, 0, 0 if sy > 0 else 180))
    # canopy: four iron posts (match platform_post_* colliders), a gently pitched roof and fascia
    posts = [(-6, -21), (-6, 21), (6, -21), (6, 21)]
    for (x, y) in posts:
        a.add(deform(box(1.5, 1.5, 12, bevel=0.08), lean=(0.1, 0.0)), "iron_black", (x, y, 7.2))
        a.add(curl(0.2, 0.55, 0.08), "iron_black", (x, y, 12.2), (0, 0, 0 if x < 0 else 180))
    roof = deform(box(15.5, 45, 0.5, bevel=0.06), sag=0.25)
    a.add(roof, "plum_shingle" if "moon" in trim else "teal_shingle", (0, 0, 13.0), (0, 6, 0))
    for sy in (-1, 1):
        a.add(box(15.6, 0.5, 1.2), "wood_dark", (0, sy * 22.4, 12.4))
    # scalloped fascia on the track side
    for k in range(-10, 11):
        a.add(cyl(0.9, 0.9, 0.35, 8), "wood_cream", (-7.9, k * 2.1, 12.2), (0, 90, 0))
    # lamp brackets under the canopy: the lanterns themselves are map lamps; these are the hooks
    for y in (-12, 12):
        a.add(box(0.3, 0.3, 2.2), "iron_black", (-6, y, 10.9))
    a.collision = "walkable layout box (platform) with four ramp boxes; canopy posts are solid cylinders"
    return a


# ------------------------------------------------------------------------------------------------
# Buildings of the flanks and the main field
# ------------------------------------------------------------------------------------------------


def ticket_office():
    a = Asset("LT_TicketOffice", budget=3000, note="18 x 12, 14 tall; ticket window and door at -Y")
    W, D, WH = 18.0, 12.0, 9.0
    B(a, W, D, 1.0, 0, 0, 0, "stone_grey")
    B(a, W - 0.4, D - 0.4, WH, 0, 0, 1.0, "brick_plum")
    # corner quoins and a cream string course
    for sx in (-1, 1):
        for sy in (-1, 1):
            B(a, 1.0, 1.0, WH + 0.4, sx * (W / 2 - 0.3), sy * (D / 2 - 0.3), 1.0, "stone_pale")
    B(a, W + 0.3, D + 0.3, 0.5, 0, 0, 1.0 + WH - 0.3, "stone_pale")
    # gable roof (ridge along X) to 14
    a.add(roof_crooked(W, D, 4.2, thick=0.55, overhang=1.2, sag=0.7, skew=-0.5), "teal_shingle", (0, 0, 1.0 + WH + 0.1))
    shingle_courses(a, W, D, 4.2, (0, 0, 1.0 + WH + 0.1), overhang=1.2, rows=3, swatch="teal_shingle", sag=0.7, skew=-0.5, seed=3)
    # ticket window with a counter hood and a lit pane; double door beside it
    window_pair(a, -4, -D / 2 - 0.1, 5.4, 4.0, 2.6, glow="lamp_glow", frame="wood_cream")
    a.add(box(4.8, 1.4, 0.35), "wood_dark", (-4, -D / 2 - 0.9, 3.9))
    a.add(box(2.8, 0.35, 4.6, bevel=0.05), "wood_plum", (4.2, -D / 2 - 0.1, 3.5))
    a.add(box(3.4, 0.5, 0.5), "wood_cream", (4.2, -D / 2 - 0.15, 5.9))
    # hood roof over the front
    a.add(deform(box(W - 2.0, 3.4, 0.35, bevel=0.05), sag=0.2), "slate_roof", (0, -D / 2 - 1.5, 7.4), (-10, 0, 0))
    for sx in (-1, 1):
        post(a, sx * (W / 2 - 1.4), -D / 2 - 2.9, 1.0, 6.2, 0.5, "wood_dark")
    # chimney, a station clock on a bracket, a sign
    post(a, 5.5, 2.0, 1.0 + WH + 1.5, 4.8, 1.8, "brick_dark", lean=(0.3, 0.2))
    a.add(cyl(1.1, 1.1, 0.4, 14), "wood_cream", (0, -D / 2 - 0.5, 8.6), (90, 0, 0))
    a.add(cyl(0.85, 0.85, 0.3, 14), "paper_glow", (0, -D / 2 - 0.72, 8.6), (90, 0, 0))
    a.add(box(5.2, 0.35, 1.0), "sign_teal", (-4, -D / 2 - 0.3, 7.6))
    a.collision = "solid layout box (ticket_office)"
    return a


def freight_shed():
    a = Asset("LT_FreightShed", budget=3200, note="26 x 12, 14 tall; sliding doors at -Y")
    W, D = 26.0, 12.0
    rnd = rng("shed")
    B(a, W, D, 0.8, 0, 0, 0, "stone_grey")
    # timber shed walls (vertical boards: three tones) 8 tall
    for i in range(13):
        x = -W / 2 + 1 + i * 2
        sw = ("wood_dark", "wood_plum", "wood_moss")[i % 3]
        for sy in (-1, 1):
            B(a, 1.95, 0.5, 8.4, x, sy * (D / 2 - 0.25), 0.8, sw)
    for sx in (-1, 1):
        B(a, 0.5, D - 0.1, 8.4, sx * (W / 2 - 0.25), 0, 0.8, "wood_dark")
    # big sliding door on the front: two leaves, one open a crooked bit
    a.add(box(7.2, 0.5, 6.4, bevel=0.05), "wood_teal", (-3.8, -D / 2 - 0.35, 4.2))
    a.add(box(7.2, 0.5, 6.4, bevel=0.05), "wood_teal", (2.4, -D / 2 - 0.6, 4.2))
    a.add(box(15.5, 0.3, 0.5), "iron_black", (-0.5, -D / 2 - 0.9, 7.8))
    for x in (-5.5, 0.0, 5.2):
        a.add(cyl(0.4, 0.4, 0.3, 8), "iron_black", (x, -D / 2 - 1.1, 7.8), (90, 0, 0))
    # cross braces on the door leaves
    for x, y in ((-3.8, -D / 2 - 0.65), (2.4, -D / 2 - 0.9)):
        a.add(box(8.2, 0.12, 0.3), "wood_cream", (x, y, 4.2), (0, 28, 0))
        a.add(box(8.2, 0.12, 0.3), "wood_cream", (x, y, 4.2), (0, -28, 0))
    # roof: low gable to 14, with a loft hatch and a lamp bracket
    a.add(roof_crooked(W, D, 4.6, thick=0.55, overhang=1.3, sag=0.9, skew=0.6), "tar_roof", (0, 0, 9.2))
    B(a, 3.0, 0.4, 2.2, 8.0, -D / 2 - 0.2, 10.2, "wood_plum")
    a.add(box(3.4, 0.5, 0.35), "wood_cream", (8.0, -D / 2 - 0.3, 12.5))
    # loading dock ledge along the front (in the footprint) and a crate
    B(a, 12.0, 1.4, 1.1, 5.5, -D / 2 - 0.1, 0, "plank_worn")
    B(a, 1.6, 1.6, 1.6, 10.2, -D / 2 - 0.9, 1.1, "wood_ochre", bevel=0.05)
    # side vents
    for sx in (-1, 1):
        a.add(box(0.4, 2.4, 1.2), "dark_glass", (sx * (W / 2 + 0.05), 0, 7.4))
    a.collision = "solid layout box (freight_shed)"
    return a


def annex():
    a = Asset("LT_Annex", budget=3200, note="26 x 12, 14 tall; ticket-yard annex, arched windows at -Y")
    W, D, WH = 26.0, 12.0, 9.6
    B(a, W, D, 1.0, 0, 0, 0, "stone_grey")
    B(a, W - 0.4, D - 0.4, WH, 0, 0, 1.0, "brick_dark")
    for k in range(-5, 6):
        B(a, 0.7, 0.4, WH, k * 2.2, -D / 2 - 0.0, 1.0, "brick_plum")
    # five arched windows on the front, some lit
    lit = ("window_glow", "dark_glass", "window_glow", "dark_glass", "window_glow")
    for i, x in enumerate((-9.2, -4.6, 0.0, 4.6, 9.2)):
        a.add(box(2.4, 0.4, 3.6, bevel=0.05), "wood_cream", (x, -D / 2 - 0.1, 4.8))
        a.add(cyl(1.2, 1.2, 0.4, 12), "wood_cream", (x, -D / 2 - 0.1, 6.6), (90, 0, 0))
        a.add(box(1.8, 0.2, 3.4), lit[i], (x, -D / 2 - 0.32, 4.7))
        a.add(cyl(0.9, 0.9, 0.2, 12), lit[i], (x, -D / 2 - 0.32, 6.4), (90, 0, 0))
    a.add(box(3.0, 0.5, 4.6, bevel=0.05), "wood_plum", (-W / 2 + 3.5, -D / 2 - 0.15, 3.3))
    B(a, W + 0.4, D + 0.4, 0.6, 0, 0, 1.0 + WH - 0.2, "stone_pale")
    # hip-ish copper roof: a low gable to 14
    a.add(roof_crooked(W, D, 3.9, thick=0.55, overhang=1.2, sag=0.6, skew=0.5), "copper_green", (0, 0, 1.0 + WH + 0.4))
    # two chimneys and a weather vane
    for x in (-8.0, 7.5):
        post(a, x, 1.5, 1.0 + WH + 1.2, 3.8, 1.6, "brick_plum", lean=(0.3, 0.1))
    a.add(cyl(0.1, 0.1, 2.4, 6), "iron_black", (0.0, 0.0, 1.0 + WH + 4.2))
    a.add(box(1.6, 0.1, 0.5), "iron_black", (0.4, 0.0, 1.0 + WH + 5.2))
    a.collision = "solid layout box (annex)"
    return a


def coal_hill(name, radius, height, seed):
    a = Asset(name, budget=1800, note="coal mound; unreachable (>= 11 tall)")
    rnd = rng(name)
    a.add(deform(cyl(radius, radius * 0.18, height, 20), lean=(1.0, 0.5), twist=18), "coal_black", (0, 0, height / 2))
    for k in range(7):
        t = TAU * k / 7 + rnd.uniform(-0.2, 0.2)
        r = radius * rnd.uniform(0.35, 0.62)
        s = rnd.uniform(0.18, 0.3) * radius
        a.add(blob(s, 1, (1.0, 1.0, 0.7), 0.25, seed + k), "coal_sheen" if k % 2 else "coal_black", (math.cos(t) * r, math.sin(t) * r, max(s * 0.75, rnd.uniform(0.4, height * 0.5))))
    # a plank ramp and a shovel standing in the pile, a lantern pole at the top (dressing the silhouette)
    a.add(box(2.4, 9.0, 0.3), "plank_worn", (radius * 0.55, -radius * 0.2, height * 0.32), (-40, 0, 20))
    a.add(box(0.2, 0.2, 3.2), "wood_dark", (-radius * 0.3, radius * 0.2, height * 0.8), (12, 0, 0))
    a.add(box(1.0, 0.1, 1.0), "iron_black", (-radius * 0.3, radius * 0.18, height * 0.8 + 1.6), (0, 0, 0))
    a.collision = "solid layout cylinder"
    return a


def coal_trestle():
    a = Asset("LT_CoalTrestle", budget=2200, note="10 x 8, 12 tall; hopper on a timber trestle")
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(deform(box(0.8, 0.8, 8.4, bevel=0.05), taper=(0.9, 0.9)), "wood_dark", (sx * 3.8, sy * 2.8, 4.2), (sy * 3, -sx * 3, 0))
    for z in (2.0, 5.0):
        for sy in (-1, 1):
            a.add(box(7.6, 0.4, 0.4), "wood_dark", (0, sy * 2.8, z))
        for sx in (-1, 1):
            a.add(box(0.4, 5.6, 0.4), "wood_dark", (sx * 3.8, 0, z))
    for sy in (-1, 1):
        a.add(box(8.4, 0.3, 0.35), "wood_dark", (0, sy * 2.8, 3.5), (0, 36, 0))
        a.add(box(8.4, 0.3, 0.35), "wood_dark", (0, sy * 2.8, 3.5), (0, -36, 0))
    # hopper: a tapered iron bin to 12 with a chute and a lamp
    a.add(deform(box(8.4, 6.2, 3.6, bevel=0.1), taper=(0.7, 0.7)), "iron_rust", (0, 0, 10.2), (180, 0, 0))
    a.add(box(8.8, 6.6, 0.5), "iron_black", (0, 0, 12.0))
    a.add(box(1.4, 3.6, 0.5), "iron_black", (0, -3.3, 7.9), (30, 0, 0))
    a.add(blob(2.4, 1, (1.4, 1.0, 0.6), 0.3, 3), "coal_black", (0, -4.6, 1.6))
    lantern_box(a, (4.4, -3.2, 9.0), s=0.9)
    a.collision = "solid layout box (coal_trestle)"
    return a


def coal_wagons():
    a = Asset("LT_CoalWagons", budget=3600, note="22 x 8, 11 tall; two coal wagons under a loader arch")
    rnd = rng("wagons")
    for x in (-5.6, 5.6):
        # wagon body (open top, coal heaped), on four wheels
        B(a, 9.6, 6.4, 2.6, x, 0, 1.6, "wood_plum", bevel=0.08)
        B(a, 9.0, 5.8, 0.4, x, 0, 4.2, "iron_black")
        a.add(blob(3.6, 1, (1.3, 0.9, 0.5), 0.3, int(x)), "coal_black", (x, 0, 4.6))
        for dx in (-3.2, 3.2):
            for sy in (-1, 1):
                wheel(a, x + dx, sy * 3.0, 1.1, 1.1, axis="y")
        B(a, 9.8, 0.5, 0.5, x, 0, 1.2, "iron_black")
        for k in range(-3, 4):
            B(a, 0.5, 6.6, 0.12, x + k * 1.3, 0, 3.0, "wood_dark")
    # loader arch across both wagons: two iron legs, a beam at 11 and a hanging bucket
    for sx in (-1, 1):
        post(a, sx * 10.2, 0, 0, 10.4, 0.9, "iron_blue")
        post(a, sx * 10.2, 3.2, 0, 10.4, 0.7, "iron_blue")
    a.add(box(22.4, 1.1, 0.8), "iron_blue", (0, 0, 10.6))
    a.add(box(22.4, 0.5, 0.5), "iron_black", (0, 3.2, 10.9))
    a.add(deform(box(2.4, 2.4, 1.8, bevel=0.1), taper=(0.6, 0.6)), "iron_rust", (0, 0, 8.4), (180, 0, 0))
    a.add(box(0.15, 0.15, 1.6), "iron_black", (0, 0, 9.7))
    lantern_box(a, (9.2, -1.4, 9.4), s=0.8)
    a.collision = "solid layout box (wagons_*)"
    return a


def water_tower():
    a = Asset("LT_WaterTower", budget=3200, note="d 13, 30 tall; stilted tank")
    R = 6.0
    # four crooked legs with cross bracing
    for k in range(4):
        t = TAU * (k / 4 + 0.125)
        x, y = math.cos(t) * 4.2, math.sin(t) * 4.2
        a.add(deform(box(0.9, 0.9, 19, bevel=0.06), lean=(-x * 0.1, -y * 0.1)), "wood_dark", (x, y, 9.5))
    for z in (5.0, 10.0, 15.0):
        a.add(ring(3.6 - z * 0.0, 3.9, 0.35, 16), "iron_black", (0, 0, z))
    for k in range(4):
        t = TAU * (k / 4 + 0.125)
        a.add(box(0.2, 0.2, 7.4), "iron_black", (math.cos(t) * 4.0, math.sin(t) * 4.0, 7.5), (0, 0, 0))
    # tank (staves, hoops), deck, conical roof, finial
    a.add(cyl(R, R, 8.6, 20), "wood_ochre", (0, 0, 19.2 + 4.3))
    for z in (20.2, 23.0, 26.0):
        a.add(ring(R - 0.05, R + 0.18, 0.36, 20), "iron_black", (0, 0, z))
    a.add(cyl(R + 0.5, R + 0.5, 0.5, 20), "plank_worn", (0, 0, 19.1))
    a.add(cyl(R + 0.9, 0.5, 3.6, 20), "teal_shingle", (0, 0, 29.0 - 1.0))
    a.add(cyl(0.15, 0.15, 1.6, 6), "iron_black", (0, 0, 29.8))
    # ladder and a filler spout with a lantern
    for z in range(1, 19, 2):
        a.add(box(0.2, 1.1, 0.2), "iron_black", (5.1, 0, z))
    a.add(box(0.2, 0.2, 18), "iron_black", (5.1, 0.55, 9.5))
    a.add(box(0.2, 0.2, 18), "iron_black", (5.1, -0.55, 9.5))
    lantern_box(a, (R + 1.0, 2.0, 22.0), s=0.7)
    a.collision = "solid layout cylinder (water_tower)"
    return a


def pump_house():
    a = Asset("LT_PumpHouse", budget=2200, note="12 x 12, 12 tall; brick pump house, copper hip roof")
    B(a, 12, 12, 0.8, 0, 0, 0, "stone_grey")
    B(a, 11.4, 11.4, 7.6, 0, 0, 0.8, "brick_plum")
    for sx in (-1, 1):
        for sy in (-1, 1):
            B(a, 1.0, 1.0, 8.0, sx * 5.4, sy * 5.4, 0.8, "stone_pale")
    # hip roof: a four-sided pyramid frustum to 12
    a.add(cyl(9.0, 1.8, 3.6, 4), "copper_green", (0, 0, 8.4 + 1.8), (0, 0, 45))
    a.add(cyl(1.6, 1.0, 0.8, 4), "iron_black", (0, 0, 12.0 - 0.2), (0, 0, 45))
    window_pair(a, -2.6, -6.0, 5.0, 2.6, 2.8, glow="window_glow", frame="wood_cream")
    a.add(box(2.6, 0.5, 4.2, bevel=0.05), "wood_teal", (2.8, -6.0, 3.0))
    # pipe along the side and a valve wheel
    a.add(tube([Vector((6.0, 2.0, 1.0)), Vector((6.6, 2.0, 4.0)), Vector((6.6, -3.0, 6.0))], [0.5, 0.45, 0.45], 8), "copper_green")
    a.add(cyl(0.9, 0.9, 0.2, 10), "iron_rust", (6.9, 0.0, 5.0), (0, 90, 0))
    a.collision = "solid layout box (pump_house)"
    return a


def boxcar_rake():
    a = Asset("LT_BoxcarRake", budget=4200, note="26 x 9, 12 tall; two crooked boxcars, doors at -Y")
    rnd = rng("rake")
    schemes = [("wood_plum", "wood_cream", "plum_shingle"), ("wood_teal", "wood_ochre", "tar_roof")]
    for i, x in enumerate((-6.6, 6.6)):
        body, door, roof = schemes[i]
        L, Wd = 12.4, 8.4
        # underframe, bogies
        B(a, L, Wd - 0.6, 0.6, x, 0, 1.6, "iron_black")
        for dx in (-4.0, 4.0):
            for sy in (-1, 1):
                for ox in (-0.9, 0.9):
                    wheel(a, x + dx + ox, sy * 3.5, 1.05, 1.05, axis="y")
            B(a, 0.5, Wd - 1.2, 0.4, x + dx, 0, 1.0, "iron_black")
        # body: vertical board walls 7.6 tall, then a pitched roof to 12 with a roof walk
        B(a, L, Wd, 7.6, x, 0, 2.2, body, bevel=0.06)
        for k in range(-5, 6):
            B(a, 0.18, Wd + 0.1, 7.4, x + k * 1.1, 0, 2.3, "wood_dark")
        a.add(roof_gable(L, Wd, 2.3, thick=0.4, overhang=0.5), roof, (x, 0, 9.8), (0, 0, 0))
        a.add(box(L - 1.2, 0.8, 0.25), "plank_worn", (x, 0, 12.2))
        # sliding door (a bit ajar), door track, iron wheel, a ladder at one end and buffers
        a.add(box(4.6, 0.4, 5.4, bevel=0.05), door, (x + 0.8, -Wd / 2 - 0.35, 5.2))
        a.add(box(8.0, 0.25, 0.3), "iron_black", (x + 1.2, -Wd / 2 - 0.55, 8.4))
        a.add(cyl(0.45, 0.45, 0.2, 8), "iron_black", (x - 1.0, -Wd / 2 - 0.62, 5.2), (90, 0, 0))
        a.add(box(0.15, 0.15, 7.4), "iron_black", (x + L / 2 - 0.4, -Wd / 2 - 0.2, 6.0))
        for z in range(3, 10, 2):
            a.add(box(0.15, 0.9, 0.15), "iron_black", (x + L / 2 - 0.4, -Wd / 2 - 0.45, z))
        for sy in (-1, 1):
            a.add(cyl(0.38, 0.38, 0.9, 8), "steel_pale", (x + L / 2 + 0.4, sy * 2.4, 2.0), (0, 90, 0))
            a.add(cyl(0.38, 0.38, 0.9, 8), "steel_pale", (x - L / 2 - 0.4, sy * 2.4, 2.0), (0, 90, 0))
        # a painted number and a lantern hook
        a.add(box(1.8, 0.1, 0.6), "paper_cream", (x - 3.0, -Wd / 2 - 0.12, 7.4))
    a.add(box(1.2, 0.5, 0.4), "iron_black", (0, 0, 2.0))  # coupling
    a.collision = "solid layout box (rake_*)"
    return a


def crate_stack():
    a = Asset("LT_CrateStack", budget=700, note="6 x 6, 4 tall; three stacked crates")
    for (x, y, z, s, sw) in ((-1.5, 0.6, 0.0, 2.9, "wood_ochre"), (1.5, -0.4, 0.0, 2.9, "wood_plum"), (-0.2, 0.0, 2.9, 2.2, "wood_dark")):
        B(a, s * 1.1, s, s * 0.94 if z == 0 else 1.1, x, y, z, sw, bevel=0.06)
        for k in (-1, 1):
            B(a, 0.2, s * 1.02, s * 0.96 if z == 0 else 1.14, x + k * s * 0.5, y, z, "wood_dark")
    a.collision = "cover layout box (crates_*), 4 tall"
    return a


# ------------------------------------------------------------------------------------------------
# The yard's centre: turntable, engine, tender, gantry
# ------------------------------------------------------------------------------------------------


def turntable():
    a = Asset("LT_Turntable", budget=5000, note="d 50: apron 0.5, deck 1.0 (r 21), hub dais 1.5 (r 7)")
    rnd = rng("turntable")
    a.add(ring(21.0, 25.0, 0.5, 40), "cobble_violet", (0, 0, 0))
    # kerb ring and the pit edge stones
    a.add(ring(24.4, 25.0, 0.7, 40), "stone_pale", (0, 0, 0))
    a.add(ring(20.8, 21.4, 0.9, 40), "iron_black", (0, 0, 0.5))
    # deck: a ring of radial planks (24 sectors, two tones)
    segs = 24
    for i in range(segs):
        t0, t1 = TAU * i / segs, TAU * (i + 1) / segs
        poly = [
            (7.0 * math.cos(t0), 7.0 * math.sin(t0)),
            (20.8 * math.cos(t0 + 0.01), 20.8 * math.sin(t0 + 0.01)),
            (20.8 * math.cos(t1 - 0.01), 20.8 * math.sin(t1 - 0.01)),
            (7.0 * math.cos(t1), 7.0 * math.sin(t1)),
        ]
        a.add(prism(poly, 0, 1.0), "plank_worn" if i % 2 else "wood_dark", (0, 0, 0), uv="face")
    # bridge rails across the deck (N-S, along Y) and the engine's track stubs beyond the rim
    for sx in (-1, 1):
        B(a, 0.32, 42.0, 0.22, sx * 1.6, 0, 1.0, "iron_blue")
    for k in range(-13, 14):
        B(a, 4.6, 0.5, 0.18, 0, k * 1.55, 1.0, "wood_dark")
    # hub: a stepped dais with a brass pivot cap and four lamp sockets' ring
    a.add(cyl(7.0, 6.6, 1.5, 28), "stone_pale", (0, 0, 0.75))
    a.add(ring(4.4, 5.0, 0.08, 24), "brass_old", (0, 0, 1.5))
    a.add(cyl(1.4, 1.2, 0.35, 16), "brass_old", (0, 0, 1.66))
    for k in range(8):
        t = TAU * k / 8
        B(a, 0.5, 2.0, 0.1, math.cos(t) * 5.9, math.sin(t) * 5.9, 1.5, "bone_cream", rot=(0, 0, math.degrees(t) + 90))
    # the guard rail at the pit lip in short iron posts (no collision)
    for k in range(32):
        t = TAU * (k + 0.5) / 32
        x, y = math.cos(t) * 24.2, math.sin(t) * 24.2
        a.add(cyl(0.12, 0.12, 0.9, 5), "iron_black", (x, y, 0.95))
    a.collision = "walkable layout cylinders (turntable_rim, turntable_deck, hub_dais); mesh CanCollide off"
    return a


def locomotive():
    a = Asset("LT_Engine", budget=5200, note="9 x 24, 14 tall; steam engine, nose at -Y, stands north of the hub")
    # frame and boiler
    B(a, 7.4, 22.0, 1.0, 0, 0, 2.0, "iron_black")
    a.add(cyl(3.1, 3.1, 14.0, 18), "engine_teal", (0, -3.0, 6.4), (90, 0, 0))
    for yb in (-8.0, -4.6, -1.2, 2.2):
        a.add(cyl(3.28, 3.28, 0.45, 18), "brass_old", (0, yb, 6.4), (90, 0, 0))
    # smokebox, headlamp, stack (tall, crooked) and steam dome
    a.add(cyl(3.2, 3.2, 3.2, 18), "iron_black", (0, -11.4, 6.4), (90, 0, 0))
    a.add(deform(cyl(0.9, 1.5, 4.2, 10), lean=(0.4, -0.2)), "iron_black", (0, -11.0, 11.8))
    a.add(cyl(1.8, 0.9, 0.7, 10), "iron_black", (0.3, -11.1, 14.0 - 0.3))
    a.add(sphere(1.4, 10, 6), "brass_old", (0, -2.6, 9.8))
    a.add(cyl(1.0, 1.0, 1.3, 8), "brass_old", (0, 0.4, 9.7))
    lantern_box(a, (0, -13.2, 7.4), s=1.2)
    # cowcatcher and buffers
    a.add(deform(box(7.0, 2.6, 1.6), taper=(1.0, 0.5)), "iron_black", (0, -12.6, 2.3), (0, 0, 0))
    for sx in (-1, 1):
        a.add(cyl(0.5, 0.5, 1.0, 8), "steel_pale", (sx * 2.7, -12.9, 3.6), (90, 0, 0))
    # cab: walls, a crooked roof, side windows lit, a number plate
    B(a, 8.2, 7.2, 8.6, 0, 8.0, 2.4, "wood_plum", bevel=0.08)
    a.add(deform(box(9.4, 8.4, 0.7, bevel=0.08), sag=0.3), "tar_roof", (0, 8.0, 11.3), (0, -2, 0))
    for sx in (-1, 1):
        a.add(box(0.3, 2.6, 2.4), "window_glow", (sx * 4.15, 7.6, 8.0))
        a.add(box(0.2, 1.8, 0.9), "brass_old", (sx * 4.14, 5.0, 6.6))
    a.add(box(5.2, 0.3, 1.2), "brass_old", (0, 4.35, 6.0))
    # drivers: three big wheels per side, rods; a leading bogey pair
    for sx in (-1, 1):
        for yy in (-4.6, -0.8, 3.0):
            wheel(a, sx * 3.9, yy, 2.15, 2.1, axis="x")
        B(a, 0.3, 8.6, 0.4, sx * 4.35, -0.8, 2.15, "steel_pale")
        for yy in (-10.4, -8.2):
            wheel(a, sx * 3.4, yy, 1.1, 1.1, axis="x")
    a.socket("Chimney", (0.3, -11.1, 14.0))
    a.collision = "solid layout box (engine); mesh CanCollide off"
    return a


def tender():
    a = Asset("LT_Tender", budget=4600, note="9 x 24, 14 tall; crew carriage with a tall lookout mast, mirrors the engine's footprint")
    B(a, 7.4, 22.0, 1.0, 0, 0, 2.0, "iron_black")
    # carriage body on two bogies: a coal tender front, a crew cabin back
    B(a, 8.0, 10.6, 3.6, 0, -5.6, 3.0, "engine_plum", bevel=0.08)
    a.add(blob(4.2, 2, (0.95, 1.9, 0.42), 0.25, 5), "coal_black", (0, -5.6, 6.9))
    B(a, 8.0, 10.2, 7.0, 0, 5.4, 3.0, "wood_teal", bevel=0.08)
    a.add(deform(box(9.2, 11.4, 0.7, bevel=0.08), sag=0.3), "plum_shingle", (0, 5.4, 10.35), (0, 2, 0))
    for sx in (-1, 1):
        for yy in (3.2, 6.0, 8.4):
            a.add(box(0.3, 1.8, 2.0), "window_glow" if yy != 6.0 else "dark_glass", (sx * 4.05, yy, 7.4))
    a.add(box(1.6, 0.3, 3.6, bevel=0.05), "wood_dark", (0, 10.55, 5.2))
    for sx in (-1, 1):
        for yy in (-5.4, -0.2, 5.0, 8.4):
            wheel(a, sx * 3.7, yy, 1.1, 1.1, axis="x")
    # the lookout mast: a crooked iron mast to 14 with a signal lantern and a crow's nest
    a.add(deform(box(0.6, 0.6, 3.6, bevel=0.05), lean=(0.3, -0.4)), "iron_black", (0, 3.4, 12.2))
    a.add(box(2.6, 2.6, 0.3), "plank_worn", (0.1, 3.2, 12.1))
    lantern_box(a, (0.2, 3.3, 13.3), s=1.1)
    # water tank hump on the carriage roof of the tender section
    a.collision = "solid layout box (tender); mesh CanCollide off"
    return a


def signal_gantry():
    a = Asset("LT_SignalGantry", budget=5200, note="60 x 10 deck at 12 over the hub; origin at the deck UNDERSIDE, legs reach z -11")
    a.pivot = "deck"
    # deck: planks over two girders, edge curbs, no side collision (drop-offs are intended)
    planks(a, -29.8, 29.8, -4.8, 4.8, 1.0, n=9, swatch="plank_worn", thick=0.3)
    a.add(box(60, 0.7, 0.9), "iron_blue", (0, -3.6, 0.35))
    a.add(box(60, 0.7, 0.9), "iron_blue", (0, 3.6, 0.35))
    for sy in (-1, 1):
        a.add(box(60.4, 0.22, 0.4), "iron_black", (0, sy * 4.95, 1.15))
    # truss diagonals under the deck
    for k in range(-14, 14):
        x = k * 2.1
        a.add(box(0.2, 0.2, 1.7), "iron_blue", (x + 1.05, -3.6, -0.35), (0, 38 if k % 2 else -38, 0))
        a.add(box(0.2, 0.2, 1.7), "iron_blue", (x + 1.05, 3.6, -0.35), (0, 38 if k % 2 else -38, 0))
    # four legs to the ground (match gantry_post_* colliders) with sway braces
    for (x, y) in ((-18, -5.8), (-18, 5.8), (18, -5.8), (18, 5.8)):
        a.add(deform(box(1.4, 1.4, 12.0, bevel=0.08), lean=(0.0, 0.0)), "iron_blue", (x, y, -5.5))
        a.add(box(2.4, 2.4, 0.5), "stone_grey", (x, y, -10.9))
    for x in (-18, 18):
        a.add(box(0.2, 12.0, 0.2), "iron_black", (x, 0, -3.0), (0, 0, 0))
        a.add(box(0.2, 12.4, 0.2), "iron_black", (x, 0, -7.0), (0, 0, 0))
    # handrails: slim iron posts and a top rail (visual only)
    for sy in (-1, 1):
        for k in range(-12, 13):
            a.add(box(0.14, 0.14, 2.6), "iron_black", (k * 2.4, sy * 4.9, 2.6))
        a.add(box(60.2, 0.16, 0.16), "iron_black", (0, sy * 4.9, 3.9))
    # two signal masts with semaphore arms and lamps
    for x in (-24, 24):
        a.add(deform(box(0.9, 0.9, 9.0, bevel=0.06), lean=(0.2, 0.0)), "iron_black", (x, 0, 5.5))
        a.add(box(4.6, 0.3, 0.8), "wood_cream", (x, -0.9, 9.4), (0, 0, 0))
        a.add(box(1.0, 0.7, 1.0), "signal_glow", (x - 2.0, -1.0, 9.4))
        a.add(box(1.0, 0.7, 1.0), "dark_glass", (x + 2.0, -1.0, 9.4))
        lantern_box(a, (x + 0.2, -0.9, 10.7), s=0.9)
    a.collision = "solid gantry_post cylinders and the walkable gantry_deck box; mesh CanCollide off"
    return a


def gantry_ramp():
    a = Asset("LT_GantryRamp", budget=3200, note="10 x 40, rising 12 toward +Y; entered from -Y")
    a.add(wedge(10, 40, 12), "wood_dark", (0, 0, 0))
    # tread cleats on the slope
    L, H = 40.0, 12.0
    slope = math.degrees(math.atan2(H, L))
    n = 36
    for k in range(n):
        t = (k + 0.5) / n
        y = -L / 2 + L * t
        z = H * t
        a.add(box(9.2, 0.7, 0.16), "plank_worn", (0, y, z + 0.08), (slope, 0, 0))
    # side beams and railing posts along both edges
    for sx in (-1, 1):
        a.add(box(0.5, math.hypot(L, H) + 0.6, 0.5), "iron_blue", (sx * 4.9, 0, H / 2 + 0.2), (slope, 0, 0))
        for k in range(0, 9):
            t = (k + 0.4) / 9
            a.add(box(0.14, 0.14, 2.6), "iron_black", (sx * 4.85, -L / 2 + L * t, H * t + 1.5))
        a.add(box(0.16, math.hypot(L, H), 0.16), "iron_black", (sx * 4.85, 0, H / 2 + 2.7), (slope, 0, 0))
    # timber trestle bents under the slope
    for k in (2, 4, 6, 8):
        t = k / 10
        h = H * t
        for sx in (-1, 1):
            a.add(box(0.5, 0.5, h), "wood_plum", (sx * 3.8, -L / 2 + L * t, h / 2))
        a.add(box(8.4, 0.4, 0.4), "wood_plum", (0, -L / 2 + L * t, h * 0.55))
    a.collision = "ramp layout wedge (gantry_ramp_*); mesh CanCollide off"
    return a


# ------------------------------------------------------------------------------------------------
# Spawn pods and the lamp post
# ------------------------------------------------------------------------------------------------


def pod(name, mirror, scheme):
    """The walled spawn yard (40 x 36, 14 tall). North pod: gaps in its south wall (x_b -9..5) and its
    east wall (y -9..5); the south pod is the same piece mirrored in Y."""
    a = Asset(name, budget=4200, note="spawn pod; two exits: toward the hall door and forward (east)")
    walls, trim, roof = scheme
    m = mirror
    H, T = 14.0, 3.0

    def Y(v):
        return v * m

    # blender local: x_b = -(world dx); west wall at +x_b, east wall at -x_b
    def wall_x(x, y0, y1, gaps):
        # a wall along Y at x between y0..y1 with gaps (list of (g0, g1))
        cur = y0
        for g0, g1 in sorted(gaps):
            B(a, T, g0 - cur, H, x, (cur + g0) / 2, 0, walls)
            B(a, T + 0.6, 0.6, H + 0.8, x, g0, 0, trim)
            B(a, T + 0.6, 0.6, H + 0.8, x, g1, 0, trim)
            B(a, T + 0.6, g1 - g0 + 0.6, 0.7, x, (g0 + g1) / 2, 9.5, trim)
            cur = g1
        B(a, T, y1 - cur, H, x, (cur + y1) / 2, 0, walls)

    def wall_y(y, x0, x1, gaps):
        cur = x0
        for g0, g1 in sorted(gaps):
            B(a, g0 - cur, T, H, (cur + g0) / 2, y, 0, walls)
            B(a, 0.6, T + 0.6, H + 0.8, g0, y, 0, trim)
            B(a, 0.6, T + 0.6, H + 0.8, g1, y, 0, trim)
            cur = g1
        B(a, x1 - cur, T, H, (cur + x1) / 2, y, 0, walls)

    # east wall (forward exit) at x_b = -18.5: gap y in [-9,5] (north pod); west wall at +18.5
    wall_x(-18.5, Y(-18.0) if m > 0 else Y(18.0), Y(18.0) if m > 0 else Y(-18.0), [tuple(sorted((Y(-9), Y(5))))])
    wall_x(18.5, -18.0, 18.0, [])
    # the toward-the-hall wall (south wall of the north pod) at y = Y(+16.5): gap x_b in [-9, 5]
    wall_y(Y(16.5), -20.0, 20.0, [(-9, 5)])
    wall_y(Y(-16.5), -20.0, 20.0, [])
    # lean-to roofs along the west and the far wall (open to the sky over the yard)
    for sx in (1,):
        a.add(deform(box(4.6, 34.0, 0.4, bevel=0.05), sag=0.2), roof, (16.4, 0, 12.4), (0, -14, 0))
    a.add(deform(box(38.0, 4.6, 0.4, bevel=0.05), sag=0.2), roof, (0, Y(-14.2), 12.4), (0, 0, 0))
    for y in range(-14, 15, 7):
        post(a, 15.4, y, 0, 12.2, 0.6, "wood_dark")
    # lanterns on brackets at both gaps (the lamp posts are placed by the map)
    a.add(box(0.3, 0.3, 3.4), "iron_black", (-18.5, Y(-9.9), 11.0))
    lantern_box(a, (-18.5, Y(-9.9), 9.0), s=0.9)
    a.add(box(0.3, 0.3, 3.4), "iron_black", (-9.9, Y(16.5), 11.0))
    lantern_box(a, (-9.9, Y(16.5), 9.0), s=0.9)
    # rails running through the yard and a buffer stop at the west end (set dressing proper is separate)
    a.collision = "solid wall boxes pod_*_{e,w,s,n}; mesh CanCollide off"
    return a


def lamp_post():
    a = Asset("LT_LampPost", budget=900, note="railway lamp: iron post, hooded lantern on -X (socket for the map light)")
    B(a, 1.3, 1.3, 0.7, 0, 0, 0, "stone_grey", bevel=0.1)
    pts = [Vector((0, 0, 0.7)), Vector((0.05, 0, 3.2)), Vector((-0.1, 0, 5.6)), Vector((0.08, 0, 7.7)), Vector((0.14, 0, 8.4))]
    a.add(tube(pts, [0.26, 0.22, 0.2, 0.18, 0.17], 8), "iron_black")
    a.add(curl(0.2, 0.55, 0.09, turns=0.9), "iron_black", (0.14, 0, 8.3))
    a.add(box(0.5, 0.5, 0.5), "iron_black", (0.14, 0, 4.4))
    lantern_box(a, (0.95, 0, 7.15), s=1.0)
    a.socket("LightSocket", (0.95, 0, 7.15))
    a.collision = "builder adds a 1 x 8.4 x 1 invisible collider"
    return a


def build_core():
    depot_a = {"walls": "wood_plum", "trim": "wood_cream", "roof": "slate_roof", "mark": "moon_deep", "cote": False}
    depot_b = {"walls": "wood_teal", "trim": "wood_ochre", "roof": "plum_shingle", "mark": "bone_dark", "cote": True}
    return [
        depot("LT_DepotA", depot_a),
        depot("LT_DepotB", depot_b),
        stand_dais(),
        platform("LT_Platform_A", "moon_silver"),
        platform("LT_Platform_B", "bone_cream"),
        ticket_office(),
        freight_shed(),
        annex(),
        coal_hill("LT_CoalHill", 12.0, 12.0, 3),
        coal_hill("LT_CoalHill_S", 10.0, 11.0, 7),
        coal_trestle(),
        coal_wagons(),
        water_tower(),
        pump_house(),
        boxcar_rake(),
        crate_stack(),
        turntable(),
        locomotive(),
        tender(),
        signal_gantry(),
        gantry_ramp(),
        pod("LT_EngineShed", 1, ("wood_dark", "wood_moss", "tar_roof")),
        pod("LT_TicketYard", -1, ("brick_dark", "stone_pale", "slate_roof")),
        lamp_post(),
    ]
