"""Shop v2 MERCHANDISING kit: the Patron / Permanent Pass shelf props, the bundle package and the room's
modular scenery. Built with the same Kit pipeline, atlas and conventions as shop_pieces.py.

Every piece is ONE mesh authored once and instanced by data (SCENERY below, mirrored in
src/shared/UX/ShopMerchView.luau): "one mesh, many instances". Units are studs, Z up, front = -Y; a
piece stands with its base on z = 0 and its footprint centred on x = y = 0 (the client re-bases a kit
piece on its bounding box either way). Budgets are per piece and checked by the kit validator.

  Pass shelf (Game Passes, one hero prop each + the shared plinth)
    SHOP_Pass_Plinth      the velvet display plinth with two candles (the Patron area's centre)
    SHOP_Pass_Key         Night Patron: a crooked engraved membership key on a stand, with its tag
    SHOP_Pass_Plaque      Night Patron: the candle-lit patron plaque with a stamped patron card
    SHOP_Pass_Keyring     Wardrobe+: a wardrobe keyring on a hook post (3 base keys, 5 gold ones)
    SHOP_Pass_TicketRack  Wardrobe+: a coat-check ticket rack, eight pegs (3 base tickets, 5 gold)
    SHOP_Pass_MusicBox    Emote Wheel+: a wind-up music box with a six-peg wheel (4 base, 2 gold)
    SHOP_Pass_Cabinet     Showcase+: a crooked display cabinet, six niches (3 base, 3 gold-trimmed)
    SHOP_Pass_Scrapbook   Showcase+: an open scrapbook on an easel

  Bundles
    SHOP_Bundle_Box (+_Lid)  the gift package a bundle is presented in (lid hinged at the back)
    SHOP_Parcel              a wrapped parcel (also the parcel stacks of the scenery)

  Scenery (placed by SCENERY)
    SHOP_Mannequin  SHOP_WardrobeRack  SHOP_TitleBoard  SHOP_FrameWall  SHOP_BannerRack
    SHOP_BadgeBoard  SHOP_Register  SHOP_CrateCorner  SHOP_TicketRoll  SHOP_CandleStand
    SHOP_Sign  SHOP_BPBoard  SHOP_EmoteStage  SHOP_Shelf
"""

import math

from kit_lib import (
    Kit,
    beam,
    blob,
    box,
    candle,
    curl,
    cyl,
    deform,
    extrude,
    flame_asset,
    lathe,
    sphere,
    tube_path,
)
from shop_pieces import P, rng

# ------------------------------------------------------------------------------------------------
# helpers
# ------------------------------------------------------------------------------------------------


def bx(a, size, at, sw, rot=(0, 0, 0), bevel=0.02, uv="height"):
    a.add(box(size[0], size[1], size[2], bevel), sw, at, rot, uv=uv)


def cy(a, r, h, at, sw, seg=8, r2=None, rot=(0, 0, 0), uv="height"):
    a.add(cyl(r, r if r2 is None else r2, h, seg), sw, at, rot, uv=uv)


def ring_xz(a, centre, r, tube, sw, n=12, y=0.0):
    """A ring standing in the XZ plane (facing -Y), as a swept tube."""
    cx, cz = centre
    pts = [(cx + r * math.cos(2 * math.pi * i / n), y, cz + r * math.sin(2 * math.pi * i / n)) for i in range(n + 1)]
    a.add(tube_path(pts, tube, 4), sw)


def spec(name, parts, anchors=None, meta=None):
    return {"name": name, "parts": parts, "anchors": anchors or {}, "meta": meta or {}}


def small_key(a, at, length, sw, rot=(0, 0, 0)):
    """A little key lying along local -Z from its bow (used by the keyring)."""
    x, y, z = at
    cy(a, 0.13, 0.05, (x, y, z), sw, 6, rot=(90, 0, 0))
    bx(a, (0.05, 0.05, length), (x, y, z - length / 2 - 0.1), sw, bevel=0.0)
    bx(a, (0.14, 0.05, 0.07), (x + 0.07, y, z - length - 0.04), sw, bevel=0.0)


# ------------------------------------------------------------------------------------------------
# Pass shelf
# ------------------------------------------------------------------------------------------------

PLINTH_TOP = 0.95


def pass_plinth():
    flames = []
    a = Kit("SHOP_Pass_Plinth", 800)
    cy(a, 2.7, 0.5, (0, 0, 0.25), "dark_wood", 12)
    cy(a, 2.45, 0.28, (0, 0, 0.64), "crate_wood", 12, uv=("band", 0.3, 0.9))
    cy(a, 2.25, 0.1, (0, 0, 0.83), "old_gold", 12)
    cy(a, 2.1, 0.14, (0, 0, 0.9), "fabric_plum", 12, uv=("band", 0.4, 0.95))
    # three crooked Curls on the plinth face
    for ang in (-115, -90, -65):
        ar = math.radians(ang)
        a.add(curl(0.28, 0.24, 0.05, 1.0, 3, 7), "old_gold", (2.6 * math.cos(ar), 2.6 * math.sin(ar), 0.3), (0, 0, ang + 90), scale=(1, 0.4, 1))
    for sx in (-1, 1):
        candle(a, flames, (sx * 2.9, 0.4, 0.0), 0.8, 0.15, seed=sx + 9)
    fl = flame_asset("SHOP_Pass_Plinth_Flames", flames, 120)
    return spec("SHOP_Pass_Plinth", [P("SHOP_Pass_Plinth", a), P("SHOP_Pass_Plinth_Flames", fl)],
                {"Top": (0, 0, PLINTH_TOP)}, {"topHeight": PLINTH_TOP, "radius": 2.7})


def pass_key():
    a = Kit("SHOP_Pass_Key", 700)
    # stand: a brass foot and a slotted holder
    cy(a, 0.7, 0.16, (0, 0, 0.08), "bell_bronze", 10)
    cy(a, 0.28, 0.5, (0, 0, 0.4), "bell_bronze", 8, r2=0.2)
    # the key: bow ring, collar, crooked shaft, three teeth
    ring_xz(a, (0, 3.15), 0.7, 0.14, "old_gold", 14)
    ring_xz(a, (0, 3.15), 0.32, 0.07, "old_gold", 8)
    a.add(curl(0.28, 0.22, 0.05, 1.0, 3, 7), "old_gold", (0, -0.1, 3.15), (90, 0, 0))
    cy(a, 0.17, 0.22, (0, 0, 2.3), "old_gold", 8, rot=(0, 0, 0))
    a.add(deform(box(0.22, 0.2, 2.0, 0.02), taper=(0.9, 0.9), lean=(0.05, 0.0), twist=6), "old_gold", (0, 0, 1.3))
    for i, (zz, ww) in enumerate(((0.62, 0.55), (0.94, 0.4), (1.26, 0.62))):
        bx(a, (ww, 0.2, 0.2), (ww / 2 + 0.05, 0, zz), "old_gold", bevel=0.01)
    # the hanging tag with an engraved crescent
    bx(a, (0.9, 0.08, 0.6), (0.95, -0.12, 2.35), "paper_cream", (0, 12, 0))
    cy(a, 0.06, 0.1, (0.62, -0.12, 2.6), "old_gold", 6, rot=(90, 0, 0))
    a.add(tube_path([(0.78, -0.2, 2.25), (0.9, -0.2, 2.15), (1.05, -0.2, 2.18), (1.15, -0.2, 2.3)], 0.025, 3), "charcoal_iron")
    return spec("SHOP_Pass_Key", [P("SHOP_Pass_Key", a)], {"BaseTop": (0, 0, 0.0)}, {"height": 3.9, "note": "stands on the plinth top"})


def pass_plaque():
    flames = []
    a = Kit("SHOP_Pass_Plaque", 1100)
    # crooked wooden board with a brass frame and a plum felt panel
    a.add(deform(box(4.0, 0.3, 3.0, 0.03), taper=(0.98, 1.0), lean=(0.05, 0), twist=0.0), "dark_wood", (0, 0, 2.0))
    bx(a, (3.5, 0.1, 2.5), (0, -0.19, 2.0), "fabric_plum", uv=("band", 0.4, 0.95))
    for sx in (-1, 1):
        bx(a, (0.12, 0.14, 2.7), (sx * 1.82, -0.2, 2.0), "old_gold", bevel=0.01)
    for sz in (-1, 1):
        bx(a, (3.76, 0.14, 0.12), (0, -0.2, 2.0 + sz * 1.3), "old_gold", bevel=0.01)
    # the stamped patron card pinned on: a cream card, a moth-shaped stamp ring, a wax seal
    bx(a, (2.2, 0.06, 1.5), (-0.1, -0.3, 2.0), "paper_cream", (0, 4, 0), uv=("band", 0.35, 0.9))
    ring_xz(a, (-0.1, 2.2), 0.45, 0.04, "door_plum", 12, y=-0.36)
    a.add(lathe([(0, 0), (0.34, 0), (0.4, 0.04), (0.36, 0.1), (0, 0.11)], 10), "door_plum", (0.9, -0.36, 1.45), (90, 0, 0))
    for sx in (-1, 1):
        cy(a, 0.05, 0.1, (-0.1 + sx * 0.95, -0.34, 2.72), "old_gold", 6, rot=(90, 0, 0))
    # two candle sconces and a foot brace
    for sx in (-1, 1):
        bx(a, (0.7, 0.55, 0.12), (sx * 2.3, -0.1, 1.5), "old_gold", bevel=0.01)
        candle(a, flames, (sx * 2.3, -0.1, 1.56), 0.85, 0.14, seed=sx + 21)
    bx(a, (3.4, 1.0, 0.3), (0, 0.1, 0.15), "crate_wood")
    bx(a, (0.3, 0.2, 1.2), (0, 0.5, 0.9), "dark_wood", (-18, 0, 0))
    fl = flame_asset("SHOP_Pass_Plaque_Flames", flames, 120)
    return spec("SHOP_Pass_Plaque", [P("SHOP_Pass_Plaque", a), P("SHOP_Pass_Plaque_Flames", fl)], {}, {"height": 3.6, "width": 4.7})


def pass_keyring():
    a = Kit("SHOP_Pass_Keyring", 1000)
    # hook post: a pole with a Curl arm, on a round base
    cy(a, 0.75, 0.22, (0, 0, 0.11), "dark_wood", 10)
    cy(a, 0.1, 3.9, (0, 0, 2.0), "dark_wood", 6)
    a.add(curl(0.5, 0.4, 0.08, 1.1, 4, 8), "old_gold", (0.15, 0, 3.75), (90, 0, 0))
    # the great ring, hanging, with eight keys fanned below
    ring_xz(a, (0.7, 3.2), 0.62, 0.09, "old_gold", 14)
    for i in range(8):
        ang = math.radians(-75 + i * (150 / 7))
        # the key hangs from the ring's lower arc
        px = 0.7 + 0.62 * math.sin(ang)
        pz = 3.2 - 0.62 * math.cos(ang)
        sw = "bell_bronze" if i < 3 else "old_gold"
        L = 1.05 + 0.12 * ((i * 5) % 3)
        small_key(a, (px, 0.04 * ((i % 2) * 2 - 1), pz - 0.05), L, sw)
    # a brass tag with a number blank
    bx(a, (0.7, 0.06, 0.45), (0.7, -0.14, 2.35), "paper_cream", (0, -8, 0))
    return spec("SHOP_Pass_Keyring", [P("SHOP_Pass_Keyring", a)], {}, {"keys": 8, "baseKeys": 3, "extraKeys": 5, "height": 4.0})


def pass_ticketrack():
    a = Kit("SHOP_Pass_TicketRack", 1100)
    # a crooked board on two legs with a peaked header
    a.add(deform(box(4.6, 0.26, 2.8, 0.03), lean=(0.04, 0)), "dark_wood", (0, 0, 2.2))
    bx(a, (4.2, 0.1, 2.4), (0, -0.17, 2.2), "fabric_plum", uv=("band", 0.4, 0.95))
    a.add(extrude([(-2.3, 0), (2.3, 0), (0, 0.85)], "y", -0.13, 0.13), "dark_wood", (0, 0, 3.6))
    for sx in (-1, 1):
        bx(a, (0.28, 0.5, 1.0), (sx * 1.9, 0.1, 0.5), "dark_wood", (0, 0, sx * 3))
    bx(a, (4.8, 0.7, 0.14), (0, 0.05, 0.07), "crate_wood")
    # eight pegs in two rows with a ticket each: the first three are the base wardrobe, the next
    # five (gold-trimmed) are Wardrobe+
    for i in range(8):
        row, col = divmod(i, 4)
        x = -1.5 + col * 1.0
        z = 2.95 - row * 1.25
        cy(a, 0.07, 0.3, (x, -0.28, z), "charcoal_iron", 6, rot=(90, 0, 0))
        extra = i >= 3
        a.add(box(0.7, 0.05, 0.92, 0.01), "old_gold" if extra else "paper_cream", (x, -0.36, z - 0.5), (0, 3 * ((i % 3) - 1), 0), uv=("band", 0.35, 0.9))
        bx(a, (0.5, 0.03, 0.64), (x, -0.4, z - 0.5), "paper_cream" if extra else "aged_cream", (0, 3 * ((i % 3) - 1), 0), bevel=0.0, uv=("band", 0.3, 0.8))
        cy(a, 0.05, 0.04, (x, -0.42, z - 0.28), "door_plum", 6, rot=(90, 0, 0))
    return spec("SHOP_Pass_TicketRack", [P("SHOP_Pass_TicketRack", a)], {}, {"tickets": 8, "baseTickets": 3, "extraTickets": 5, "height": 4.4})


def pass_musicbox():
    a = Kit("SHOP_Pass_MusicBox", 1500)
    # the case: a crooked wooden box with a brass band, a front lip and an open lid at the back
    a.add(deform(box(3.4, 2.3, 1.2, 0.04), taper=(0.97, 0.97), lean=(0.04, 0)), "dark_wood", (0, 0, 0.7))
    bx(a, (3.2, 2.1, 0.12), (0, 0, 1.32), "fabric_plum", uv=("band", 0.4, 0.95))
    bx(a, (3.5, 0.1, 0.16), (0, -1.15, 0.5), "old_gold", bevel=0.01)
    bx(a, (3.35, 2.25, 0.5), (0, 0, 0.25), "crate_wood")
    bx(a, (3.4, 0.14, 1.6), (0, 1.1, 2.2), "dark_wood", (-12, 0, 0))
    bx(a, (3.0, 0.06, 1.3), (0, 1.0, 2.2), "fabric_plum", (-12, 0, 0), uv=("band", 0.4, 0.95))
    # the comb and the pinned cylinder
    bx(a, (2.2, 0.35, 0.05), (0, 0.45, 1.42), "old_gold", bevel=0.0)
    cy(a, 0.28, 2.0, (0, 0.0, 1.55), "bell_bronze", 9, rot=(0, 90, 0))
    for i in range(7):
        cy(a, 0.03, 0.12, (-0.8 + i * 0.27, 0.0, 1.9 + 0.0), "old_gold", 4)
    # the dancer: spring pin, tiny figure in a skirt
    cy(a, 0.025, 0.55, (-1.15, -0.5, 1.72), "charcoal_iron", 4)
    a.add(lathe([(0, 0), (0.28, 0), (0.2, 0.18), (0.07, 0.34), (0.09, 0.5), (0.0, 0.52)], 7), "awning_plum", (-1.15, -0.5, 1.95))
    a.add(sphere(0.1, 6, 4), "paper_cream", (-1.15, -0.5, 2.55))
    # the crank on the right side
    cy(a, 0.05, 0.4, (1.9, 0.1, 1.0), "charcoal_iron", 5, rot=(0, 90, 0))
    a.add(tube_path([(2.08, 0.1, 1.0), (2.08, 0.1, 1.35), (2.08, 0.4, 1.4)], 0.035, 4), "charcoal_iron")
    cy(a, 0.1, 0.12, (2.08, 0.5, 1.4), "old_gold", 6, rot=(90, 0, 0))
    # the six-peg wheel standing against the front: pegs 1-4 are the base wheel, 5-6 are gold
    wheel_c = (0.0, -1.4, 1.1)
    cy(a, 0.9, 0.1, wheel_c, "crate_wood", 14, rot=(90, 0, 0))
    ring_xz(a, (wheel_c[0], wheel_c[2]), 0.9, 0.05, "old_gold", 14, y=wheel_c[1] - 0.06)
    cy(a, 0.12, 0.16, (wheel_c[0], wheel_c[1] - 0.06, wheel_c[2]), "old_gold", 6, rot=(90, 0, 0))
    for i in range(6):
        ang = math.radians(90 - i * 60)
        px = wheel_c[0] + 0.62 * math.cos(ang)
        pz = wheel_c[2] + 0.62 * math.sin(ang)
        cy(a, 0.14 if i >= 4 else 0.12, 0.16, (px, wheel_c[1] - 0.1, pz), "old_gold" if i >= 4 else "bone_white", 6, rot=(90, 0, 0))
    return spec("SHOP_Pass_MusicBox", [P("SHOP_Pass_MusicBox", a)], {}, {"pegs": 6, "basePegs": 4, "extraPegs": 2, "height": 3.0})


def pass_cabinet():
    a = Kit("SHOP_Pass_Cabinet", 1700)
    W, D, H = 4.4, 1.1, 4.6
    # frame: two crooked sides, top with a Curl crown, base with feet; plum back
    a.add(deform(box(0.22, D, H, 0.03), lean=(0.04, 0)), "dark_wood", (-W / 2, 0, H / 2 + 0.2))
    a.add(deform(box(0.22, D, H, 0.03), lean=(0.04, 0)), "dark_wood", (W / 2, 0, H / 2 + 0.2))
    bx(a, (W + 0.5, D + 0.1, 0.22), (0, 0, H + 0.3), "dark_wood", (0, 0, 0.8))
    a.add(curl(0.5, 0.4, 0.07, 1.1, 4, 8), "old_gold", (-0.5, -D / 2 - 0.02, H + 0.6), (90, 0, 0))
    a.add(curl(0.5, 0.4, 0.07, 1.1, 4, 8), "old_gold", (0.5, -D / 2 - 0.02, H + 0.6), (90, 0, 180))
    bx(a, (W, 0.1, H), (0, D / 2 - 0.1, H / 2 + 0.2), "fabric_plum", uv=("band", 0.4, 0.95))
    bx(a, (W + 0.4, D + 0.1, 0.4), (0, 0, 0.2), "crate_wood")
    for sx in (-1, 1):
        bx(a, (0.3, 0.3, 0.3), (sx * (W / 2 + 0.05), -D / 2 + 0.2, 0.0), "dark_wood")
    # six niches: shelves and uprights; the top row (3) is the base shelf, the lower row (3, trimmed
    # in gold) is Showcase+
    for zz in (0.55, 2.55, 4.55):
        bx(a, (W, D, 0.14), (0, 0, zz), "dark_wood")
    for sx in (-1, 1):
        bx(a, (0.1, D * 0.95, 4.0), (sx * 0.72, 0, 2.55), "dark_wood")
    for k, zz in enumerate((1.0, 3.0)):
        extra = k == 0
        for i, cx in enumerate((-1.45, 0.0, 1.45)):
            if extra:
                bx(a, (1.2, 0.06, 0.07), (cx, -D / 2 - 0.0, zz + 1.35), "old_gold", bevel=0.0)
                bx(a, (0.5, 0.05, 0.26), (cx, -D / 2 + 0.02, 0.8), "paper_cream", bevel=0.0)
            else:
                # a small keepsake in each base niche: a pumpkin, a book and a little house
                if i == 0:
                    a.add(blob(0.36, 1, (1, 1, 0.85), 0.05, seed=3), "pumpkin_warm", (cx, 0, zz + 0.1), uv="face")
                elif i == 1:
                    bx(a, (0.7, 0.5, 0.18), (cx, 0, zz - 0.28), "door_plum")
                    bx(a, (0.62, 0.44, 0.14), (cx, 0, zz - 0.12), "aged_cream")
                else:
                    bx(a, (0.5, 0.4, 0.4), (cx, 0, zz - 0.15), "teal_plaster")
                    a.add(extrude([(-0.32, 0), (0.32, 0), (0, 0.32)], "y", -0.22, 0.22), "plum_siding", (cx, 0, zz + 0.05))
    return spec("SHOP_Pass_Cabinet", [P("SHOP_Pass_Cabinet", a)], {}, {"niches": 6, "baseNiches": 3, "extraNiches": 3, "height": 5.5, "width": 4.9})


def pass_scrapbook():
    a = Kit("SHOP_Pass_Scrapbook", 1100)
    # a tripod easel holding an open book at an angle
    for sx, ay in ((-1, 14), (1, -14)):
        a.add(beam((sx * 1.3, 0.5, 0.0), (sx * 0.4, 0.0, 2.3), 0.16, 0.16), "dark_wood")
    a.add(beam((0.0, 1.2, 0.0), (0.0, 0.2, 2.2), 0.16, 0.16), "dark_wood")
    bx(a, (3.2, 0.3, 0.14), (0, -0.1, 1.45), "old_gold", bevel=0.01)
    # the book: cover, two page blocks, spine, ribbon
    rot = (-14, 0, 0)
    a.add(box(3.6, 0.1, 2.5, 0.03), "door_plum", (0, 0.1, 2.55), rot)
    for sx in (-1, 1):
        a.add(box(1.7, 0.1, 2.25, 0.01), "paper_cream", (sx * 0.9, -0.06, 2.58), (-14, 0, sx * -1.5), uv=("band", 0.35, 0.9))
    bx(a, (0.1, 0.16, 2.4), (0, -0.04, 2.55), "plum_bark", rot, bevel=0.0)
    bx(a, (0.07, 0.03, 1.1), (0.15, -0.14, 1.75), "door_plum", (-14, 0, 4), bevel=0.0)
    # pinned photographs (three), a ticket stub and a sticker moon
    for (px, pz, w, h, r) in ((-1.05, 2.9, 0.8, 0.6, -6), (-0.7, 2.1, 0.55, 0.7, 5), (1.0, 2.75, 0.9, 0.65, 4)):
        a.add(box(w + 0.1, 0.03, h + 0.1, 0.0), "aged_cream", (px, -0.15, pz), (-14, 0, r))
        a.add(box(w, 0.03, h, 0.0), "sign_teal" if px < 0.2 else "plum_siding", (px, -0.17, pz), (-14, 0, r))
        bx(a, (0.22, 0.03, 0.08), (px - w / 2, -0.19, pz + h / 2), "canvas_cream", (-14, 0, 40), bevel=0.0)
    cy(a, 0.2, 0.04, (0.95, -0.18, 2.0), "old_gold", 8, rot=(76, 0, 0))
    return spec("SHOP_Pass_Scrapbook", [P("SHOP_Pass_Scrapbook", a)], {}, {"height": 4.0})


# ------------------------------------------------------------------------------------------------
# Bundles
# ------------------------------------------------------------------------------------------------


def parcel():
    a = Kit("SHOP_Parcel", 450)
    a.add(deform(box(1.6, 1.2, 0.95, 0.03), taper=(0.97, 0.97), lean=(0.04, 0)), "canvas_cream", (0, 0, 0.48))
    # string crossing both ways, a bow and a tag
    bx(a, (0.07, 1.25, 0.99), (0, 0, 0.5), "burlap", bevel=0.0)
    bx(a, (1.65, 0.07, 0.99), (0, 0, 0.5), "burlap", bevel=0.0)
    for sx in (-1, 1):
        a.add(blob(0.17, 1, (1.3, 0.8, 0.6), 0.1, seed=sx + 4), "burlap", (sx * 0.17, 0, 1.0))
    cy(a, 0.07, 0.1, (0, 0, 1.0), "burlap", 6)
    bx(a, (0.34, 0.04, 0.44), (0.5, -0.64, 0.58), "paper_cream", (0, 0, -10), bevel=0.0)
    a.add(lathe([(0, 0), (0.18, 0), (0.2, 0.04), (0, 0.06)], 8), "door_plum", (-0.5, -0.62, 0.78), (90, 0, 0))
    return spec("SHOP_Parcel", [P("SHOP_Parcel", a)], {}, {"size": [1.6, 1.2, 1.1]})


def bundle_box():
    a = Kit("SHOP_Bundle_Box", 800)
    W, D, H = 3.2, 3.0, 1.9
    a.add(deform(box(W, D, H, 0.04), taper=(0.99, 0.99), lean=(0.03, 0)), "door_plum", (0, 0, H / 2))
    # gold edge band and a gold ribbon around the box, a tag card on its front
    bx(a, (W + 0.06, D + 0.06, 0.16), (0, 0, 0.1), "old_gold", bevel=0.01)
    bx(a, (0.36, D + 0.08, H + 0.02), (0, 0, H / 2), "old_gold", bevel=0.01)
    bx(a, (W + 0.08, 0.36, H + 0.02), (0, 0, H / 2), "old_gold", bevel=0.01)
    bx(a, (1.1, 0.06, 0.8), (0.9, -D / 2 - 0.05, 1.0), "paper_cream", (0, 4, 0), uv=("band", 0.35, 0.9))
    a.add(curl(0.3, 0.26, 0.05, 1.0, 3, 7), "door_plum", (0.9, -D / 2 - 0.1, 1.0), (90, 0, 0))
    # the lid: modelled closed, its pivot is the back hinge (rotate about local X to open)
    lid = Kit("SHOP_Bundle_Box_Lid", 500)
    lid.add(deform(box(W + 0.24, D + 0.24, 0.5, 0.05), taper=(0.97, 0.97)), "plum_siding", (0, -(D + 0.24) / 2, 0.25))
    lid.add(box(0.36, D + 0.3, 0.06, 0.0), "old_gold", (0, -(D + 0.24) / 2, 0.52))
    lid.add(box(W + 0.28, 0.36, 0.06, 0.0), "old_gold", (0, -(D + 0.24) / 2, 0.52))
    for sx in (-1, 1):
        lid.add(blob(0.3, 1, (1.4, 0.8, 0.7), 0.1, seed=sx + 6), "old_gold", (sx * 0.28, -(D + 0.24) / 2, 0.66))
    lid.add(cyl(0.12, 0.12, 0.14, 7), "old_gold", (0, -(D + 0.24) / 2, 0.64))
    hinge = (0.0, D / 2 + 0.12, H)
    a.add(cyl(0.07, 0.07, W * 0.6, 6), "charcoal_iron", (0, D / 2 + 0.05, H - 0.1), (0, 90, 0))
    return spec("SHOP_Bundle_Box", [P("SHOP_Bundle_Box", a), P("SHOP_Bundle_Box_Lid", lid, hinge)],
                {"Inside": (0, 0, H - 0.1), "LidHinge": hinge}, {"size": [W, D, H], "lidClosedDeg": 0, "lidOpenDeg": 115})


# ------------------------------------------------------------------------------------------------
# Scenery
# ------------------------------------------------------------------------------------------------


def mannequin():
    a = Kit("SHOP_Mannequin", 900)
    # tripod base, pole, a wasp-waisted dress form with a cape and a hat
    cy(a, 0.9, 0.16, (0, 0, 0.08), "dark_wood", 10)
    for ang in (90, 210, 330):
        ar = math.radians(ang)
        a.add(beam((0, 0, 0.3), (1.1 * math.cos(ar), 1.1 * math.sin(ar), 0.12), 0.14, 0.14), "dark_wood")
    cy(a, 0.07, 1.9, (0, 0, 1.05), "charcoal_iron", 6)
    a.add(lathe([(0, 0), (0.7, 0), (0.74, 0.3), (0.5, 0.9), (0.42, 1.2), (0.6, 1.7), (0.62, 2.0), (0.3, 2.3), (0.2, 2.45), (0, 2.5)], 9), "canvas_cream", (0, 0, 1.7))
    cy(a, 0.14, 0.4, (0, 0, 4.25), "dark_wood", 6)
    a.add(sphere(0.34, 8, 5), "canvas_cream", (0, 0, 4.7))
    # a cape draped from the shoulders (a wedge) and a brass pin
    a.add(extrude([(-0.75, 0), (0.75, 0), (1.0, -1.9), (-1.0, -1.9)], "y", 0.46, 0.6), "fabric_plum", (0, 0, 4.1), uv=("band", 0.4, 0.95))
    cy(a, 0.07, 0.1, (0, -0.1, 4.05), "old_gold", 6, rot=(90, 0, 0))
    return spec("SHOP_Mannequin", [P("SHOP_Mannequin", a)], {}, {"height": 5.1})


def wardrobe_rack():
    a = Kit("SHOP_WardrobeRack", 1200)
    for sx in (-1, 1):
        a.add(beam((sx * 2.1, -0.5, 0.0), (sx * 2.1, 0.0, 4.4), 0.18, 0.18), "dark_wood")
        a.add(beam((sx * 2.1, 0.5, 0.0), (sx * 2.1, 0.0, 4.4), 0.18, 0.18), "dark_wood")
        bx(a, (0.22, 1.5, 0.14), (sx * 2.1, 0, 0.1), "dark_wood")
    cy(a, 0.08, 4.5, (0, 0, 4.4), "charcoal_iron", 6, rot=(0, 90, 0))
    cols = ["fabric_plum", "sign_teal", "door_plum", "awning_teal", "plum_siding", "fabric_plum"]
    for i, sw in enumerate(cols):
        x = -1.65 + i * 0.66
        bx(a, (0.05, 0.05, 0.26), (x, 0, 4.25), "old_gold", bevel=0.0)
        a.add(extrude([(-0.28, 0), (0.28, 0), (0.36, -1.9 + 0.1 * (i % 3)), (-0.36, -1.9 + 0.1 * (i % 3))], "y", -0.12, 0.12), sw, (x, 0, 4.2), (0, 0, (i - 2.5) * 1.2), uv=("band", 0.4, 0.95))
    bx(a, (4.6, 0.7, 0.1), (0, 0, 0.5), "crate_wood")
    return spec("SHOP_WardrobeRack", [P("SHOP_WardrobeRack", a)], {}, {"height": 4.8})


def title_board():
    a = Kit("SHOP_TitleBoard", 450)
    # a plank hung on two chains from a top ring; engraved bars stand for the title lines
    a.add(deform(box(3.8, 0.2, 1.1, 0.03), lean=(0.05, 0), sag=0.04), "crate_wood", (0, 0, 0.55), (0, 0, 1.2), uv=("band", 0.3, 0.9))
    bx(a, (3.9, 0.24, 0.1), (0, 0, 1.1), "dark_wood", (0, 0, 1.2), bevel=0.0)
    for sx in (-1, 1):
        for k in range(5):
            cy(a, 0.045, 0.14, (sx * 1.6, 0, 1.2 + 0.2 + k * 0.28), "charcoal_iron", 4)
        cy(a, 0.1, 0.1, (sx * 1.6, 0, 1.18), "old_gold", 6, rot=(90, 0, 0))
    bx(a, (2.2, 0.06, 0.12), (0, -0.13, 0.6), "dark_wood", (0, 0, 1.2), bevel=0.0)
    bx(a, (1.5, 0.06, 0.1), (0, -0.13, 0.38), "dark_wood", (0, 0, 1.2), bevel=0.0)
    bx(a, (3.4, 0.14, 0.14), (0, 0, 2.7), "dark_wood")
    return spec("SHOP_TitleBoard", [P("SHOP_TitleBoard", a)], {}, {"height": 2.8, "note": "wall or beam hung"})


def frame_wall():
    a = Kit("SHOP_FrameWall", 1000)
    a.add(deform(box(4.2, 0.2, 3.6, 0.03), lean=(0.03, 0)), "plum_siding", (0, 0, 1.8))
    frames = [(-1.1, 2.3, 1.2, 1.2, 3), (0.5, 2.5, 0.9, 1.3, -4), (1.35, 1.7, 0.9, 0.9, 2), (-1.05, 0.95, 0.9, 0.7, -2), (0.2, 0.95, 1.4, 0.8, 3)]
    for (cx, cz, w, h, r) in frames:
        a.add(box(w + 0.22, 0.12, h + 0.22, 0.02), "old_gold" if (r % 2) else "dark_wood", (cx, -0.15, cz), (0, 0, r))
        a.add(box(w, 0.06, h, 0.0), "fabric_plum", (cx, -0.2, cz), (0, 0, r), uv=("band", 0.4, 0.95))
        cy(a, 0.04, 0.1, (cx, -0.2, cz + h / 2 + 0.12), "charcoal_iron", 4, rot=(90, 0, 0))
    return spec("SHOP_FrameWall", [P("SHOP_FrameWall", a)], {}, {"height": 3.6, "width": 4.2, "note": "wall mounted"})


def banner_rack():
    a = Kit("SHOP_BannerRack", 1000)
    cy(a, 0.8, 0.18, (0, 0, 0.09), "dark_wood", 10)
    cy(a, 0.09, 4.6, (0, 0, 2.3), "dark_wood", 6)
    bx(a, (3.4, 0.12, 0.12), (0, 0, 4.4), "dark_wood")
    for sx in (-1, 1):
        a.add(sphere(0.12, 6, 4), "old_gold", (sx * 1.7, 0, 4.4))
    for i, (sw, x) in enumerate((("fabric_plum", -1.1), ("sign_teal", 0.0), ("door_plum", 1.1))):
        a.add(extrude([(-0.42, 0), (0.42, 0), (0.42, -2.2), (0, -1.8), (-0.42, -2.2)], "y", -0.04, 0.04), sw, (x, 0, 4.3 - 0.0), (0, 0, (i - 1) * 2), uv=("band", 0.4, 0.95))
        bx(a, (0.2, 0.09, 0.6), (x, -0.07, 3.0), "old_gold", (0, 0, (i - 1) * 2), bevel=0.0)
    return spec("SHOP_BannerRack", [P("SHOP_BannerRack", a)], {}, {"height": 4.8})


def badge_board():
    a = Kit("SHOP_BadgeBoard", 1000)
    for sx in (-1, 1):
        a.add(beam((sx * 1.3, 0.6, 0.0), (sx * 1.0, 0.1, 3.6), 0.16, 0.16), "dark_wood")
    a.add(deform(box(3.8, 0.24, 2.6, 0.03), lean=(0.03, 0)), "dark_wood", (0, 0, 2.6))
    bx(a, (3.4, 0.1, 2.2), (0, -0.14, 2.6), "fabric_plum", uv=("band", 0.4, 0.95))
    n = 0
    for row in range(3):
        for col in range(4):
            x = -1.3 + col * 0.87
            z = 3.4 - row * 0.7
            sw = ("old_gold", "bell_bronze", "sign_teal", "paper_cream")[(row + col) % 4]
            cy(a, 0.27 if (row + col) % 2 else 0.22, 0.07, (x, -0.22, z), sw, 8, rot=(90, 0, 0))
            cy(a, 0.12, 0.05, (x, -0.26, z), "door_plum", 6, rot=(90, 0, 0))
            n += 1
    bx(a, (0.9, 0.06, 0.4), (0.95, -0.2, 1.55), "paper_cream", (0, 0, 8), bevel=0.0)
    return spec("SHOP_BadgeBoard", [P("SHOP_BadgeBoard", a)], {}, {"height": 3.9, "badges": n})


def register():
    a = Kit("SHOP_Register", 800)
    a.add(deform(box(1.9, 1.5, 0.9, 0.04), taper=(0.96, 0.96)), "bell_bronze", (0, 0, 0.45))
    a.add(deform(box(1.7, 1.1, 0.9, 0.04), taper=(0.8, 0.9), lean=(0, 0.1)), "bell_bronze", (0, 0.15, 1.15), (-4, 0, 0))
    # key grid
    for i in range(3):
        for j in range(4):
            cy(a, 0.07, 0.06, (-0.5 + j * 0.34, -0.3, 1.0 + i * 0.2), "paper_cream", 5, rot=(75, 0, 0))
    # the drawer ajar with coins, the crank, the bell on top
    bx(a, (1.7, 0.7, 0.28), (0, -0.78, 0.4), "dark_wood", bevel=0.01)
    for k in range(5):
        cy(a, 0.14, 0.04, (-0.5 + k * 0.28, -0.78, 0.56), "old_gold", 7)
    cy(a, 0.04, 0.4, (1.0, 0.2, 1.2), "charcoal_iron", 5, rot=(0, 90, 0))
    cy(a, 0.1, 0.1, (1.28, 0.2, 1.2), "dark_wood", 6, rot=(0, 90, 0))
    a.add(lathe([(0, 0), (0.34, 0), (0.38, 0.08), (0.28, 0.28), (0.1, 0.42), (0, 0.44)], 9), "old_gold", (0, 0.1, 1.55))
    a.add(sphere(0.07, 5, 3), "old_gold", (0, 0.1, 2.0))
    return spec("SHOP_Register", [P("SHOP_Register", a)], {}, {"height": 2.0})


def crate_corner():
    a = Kit("SHOP_CrateCorner", 1000)
    spots = [(-0.8, -0.2, 0.0, 1.6, 4), (0.95, -0.4, 0.0, 1.4, -6), (-0.5, -0.1, 1.6, 1.3, -10), (0.9, 0.9, 0.0, 1.2, 18)]
    for (x, y, z, s, r) in spots:
        a.add(box(s, s, s, 0.04), "crate_wood", (x, y, z + s / 2), (0, 0, r), uv=("band", 0.3, 0.9))
        for sx in (-1, 1):
            a.add(box(0.1, s + 0.04, s + 0.04, 0.0), "dark_wood", (x + sx * s * 0.38, y, z + s / 2), (0, 0, r))
        a.add(box(s * 0.8, 0.04, 0.16, 0.0), "paper_cream", (x, y - s / 2 - 0.02, z + s / 2), (0, 0, r))
    cy(a, 0.55, 1.3, (-1.8, 0.9, 0.65), "barrel_wood", 9, r2=0.5, uv=("band", 0.3, 0.9))
    cy(a, 0.57, 0.08, (-1.8, 0.9, 0.35), "charcoal_iron", 9)
    cy(a, 0.57, 0.08, (-1.8, 0.9, 0.95), "charcoal_iron", 9)
    a.add(blob(0.5, 1, (1.4, 1.0, 0.4), 0.1, seed=2), "hay_straw", (1.5, -1.0, 0.18))
    return spec("SHOP_CrateCorner", [P("SHOP_CrateCorner", a)], {}, {"height": 2.9})


def ticket_roll():
    a = Kit("SHOP_TicketRoll", 400)
    bx(a, (1.3, 0.7, 0.14), (0, 0, 0.07), "dark_wood")
    for sx in (-1, 1):
        bx(a, (0.12, 0.5, 0.9), (sx * 0.55, 0, 0.55), "dark_wood", bevel=0.01)
    cy(a, 0.05, 1.3, (0, 0, 0.75), "charcoal_iron", 5, rot=(0, 90, 0))
    cy(a, 0.4, 0.8, (0, 0, 0.75), "paper_cream", 10, rot=(0, 90, 0), uv=("band", 0.35, 0.9))
    cy(a, 0.42, 0.06, (-0.4, 0, 0.75), "door_plum", 10, rot=(0, 90, 0))
    cy(a, 0.42, 0.06, (0.4, 0, 0.75), "door_plum", 10, rot=(0, 90, 0))
    bx(a, (0.7, 0.4, 0.03), (0, -0.55, 0.3), "paper_cream", (0, 0, 0), bevel=0.0)
    return spec("SHOP_TicketRoll", [P("SHOP_TicketRoll", a)], {}, {"height": 1.2})


def candle_stand():
    flames = []
    a = Kit("SHOP_CandleStand", 700)
    cy(a, 0.7, 0.14, (0, 0, 0.07), "old_gold", 9)
    a.add(lathe([(0, 0), (0.22, 0), (0.12, 0.5), (0.2, 0.9), (0.08, 1.5), (0.1, 3.0), (0.05, 3.1), (0, 3.1)], 7), "old_gold", (0, 0, 0.14))
    for sx in (-1, 0, 1):
        arm_h = 3.1 - abs(sx) * 0.4
        a.add(tube_path([(0, 0, 2.7), (sx * 0.5, 0, 2.6), (sx * 0.85, 0, arm_h - 0.1)], 0.045, 4), "old_gold")
        candle(a, flames, (sx * 0.85, 0, arm_h), 0.7 + 0.1 * abs(sx), 0.13, seed=sx + 31)
    fl = flame_asset("SHOP_CandleStand_Flames", flames, 130)
    return spec("SHOP_CandleStand", [P("SHOP_CandleStand", a), P("SHOP_CandleStand_Flames", fl)], {}, {"height": 4.3})


def sign():
    a = Kit("SHOP_Sign", 450)
    bx(a, (0.18, 0.18, 2.6), (-1.6, 0, 1.3), "dark_wood")
    bx(a, (2.3, 0.16, 0.16), (-0.5, 0, 2.55), "dark_wood")
    a.add(curl(0.4, 0.3, 0.06, 1.1, 4, 8), "charcoal_iron", (-1.55, 0, 2.2), (90, 0, 0))
    for sx in (-1, 1):
        cy(a, 0.03, 0.4, (-0.5 + sx * 0.9, 0, 2.3), "charcoal_iron", 4)
    a.add(deform(box(2.2, 0.12, 1.0, 0.02), lean=(0.04, 0), sag=0.03), "crate_wood", (-0.5, 0, 1.75), (0, 4, 0), uv=("band", 0.3, 0.9))
    bx(a, (2.3, 0.15, 0.08), (-0.5, 0, 1.28), "dark_wood", (0, 4, 0), bevel=0.0)
    bx(a, (2.3, 0.15, 0.08), (-0.5, 0, 2.22), "dark_wood", (0, 4, 0), bevel=0.0)
    return spec("SHOP_Sign", [P("SHOP_Sign", a)], {}, {"height": 2.7, "boardCentre": [-0.5, 0, 1.75], "boardSize": [2.2, 1.0]})


def bp_board():
    a = Kit("SHOP_BPBoard", 1200)
    a.add(deform(box(5.2, 0.26, 3.6, 0.03), lean=(0.03, 0)), "dark_wood", (0, 0, 2.2))
    bx(a, (4.8, 0.1, 3.2), (0, -0.17, 2.2), "teal_plaster", uv=("band", 0.3, 0.9))
    # the header and a rosette
    a.add(deform(box(3.2, 0.2, 0.7, 0.03), sag=0.04), "plum_siding", (0, -0.2, 4.3), (0, 0, -1))
    # the track: ten pegs along a winding twine, the premium ones gold
    pts = []
    for i in range(10):
        x = -2.1 + i * 0.467
        z = 2.2 + 0.7 * math.sin(i * 0.9)
        pts.append((x, -0.26, z))
    a.add(tube_path(pts, 0.03, 3), "burlap")
    for i, (x, y, z) in enumerate(pts):
        prem = i % 2 == 1
        cy(a, 0.19, 0.08, (x, y - 0.04, z), "old_gold" if prem else "paper_cream", 7, rot=(90, 0, 0))
        cy(a, 0.08, 0.06, (x, y - 0.09, z), "door_plum" if prem else "sign_teal", 6, rot=(90, 0, 0))
    cy(a, 0.4, 0.06, (2.0, -0.26, 3.6), "door_plum", 10, rot=(90, 0, 0))
    for sx in (-1, 1):
        a.add(extrude([(-0.1, 0), (0.1, 0), (0.16 * sx, -0.7)], "y", -0.02, 0.02), "old_gold", (2.0, -0.3, 3.4))
    bx(a, (4.0, 0.9, 0.2), (0, 0.25, 0.1), "crate_wood")
    bx(a, (0.3, 0.2, 1.4), (0, 0.5, 0.9), "dark_wood", (-16, 0, 0))
    return spec("SHOP_BPBoard", [P("SHOP_BPBoard", a)], {}, {"height": 4.8, "pegs": 10})


def emote_stage():
    flames = []
    a = Kit("SHOP_EmoteStage", 1500)
    W, D = 5.4, 3.4
    bx(a, (W, D, 0.5), (0, 0, 0.25), "crate_wood", uv=("band", 0.3, 0.9))
    bx(a, (W + 0.3, D + 0.3, 0.14), (0, 0, 0.55), "dark_wood")
    bx(a, (W - 0.4, D - 0.4, 0.06), (0, 0.0, 0.64), "fabric_plum", uv=("band", 0.4, 0.95))
    # the proscenium: two posts and a header with a Curl crown, a back drop
    for sx in (-1, 1):
        a.add(deform(box(0.4, 0.4, 4.4, 0.03), lean=(sx * 0.03, 0)), "dark_wood", (sx * (W / 2 - 0.1), D / 2 - 0.2, 2.75))
    bx(a, (W + 0.4, 0.4, 0.5), (0, D / 2 - 0.2, 5.1), "dark_wood", (0, 0, 0.8))
    a.add(curl(0.5, 0.4, 0.07, 1.1, 4, 8), "old_gold", (-0.5, D / 2 - 0.45, 5.1), (90, 0, 0))
    a.add(curl(0.5, 0.4, 0.07, 1.1, 4, 8), "old_gold", (0.5, D / 2 - 0.45, 5.1), (90, 0, 180))
    bx(a, (W - 0.6, 0.1, 3.6), (0, D / 2 - 0.1, 2.5), "sign_teal", uv=("band", 0.3, 0.9))
    # curtains drawn to the sides with swag
    for sx in (-1, 1):
        a.add(extrude([(0, 0), (1.0 * sx, 0), (0.7 * sx, 3.9), (0.1 * sx, 4.4)], "y", D / 2 - 0.55, D / 2 - 0.4), "fabric_plum", (sx * (W / 2 - 0.6), 0, 0.64), uv=("band", 0.4, 0.95))
    for i in range(5):
        x = -2.0 + i * 1.0
        a.add(blob(0.5, 1, (1.1, 0.4, 0.5), 0.1, seed=i), "fabric_plum", (x, D / 2 - 0.5, 4.6))
    # footlights: three candles along the front lip
    for i, sx in enumerate((-1.8, 0.0, 1.8)):
        candle(a, flames, (sx, -D / 2 - 0.2, 0.0), 0.5, 0.12, seed=sx + 41, holder=True)
    fl = flame_asset("SHOP_EmoteStage_Flames", flames, 130)
    return spec("SHOP_EmoteStage", [P("SHOP_EmoteStage", a), P("SHOP_EmoteStage_Flames", fl)],
                {"StandPoint": (0, 0, 0.67)}, {"height": 5.6, "width": W, "depth": D})


def shelf():
    a = Kit("SHOP_Shelf", 1000)
    W, D, H = 4.2, 1.0, 5.0
    for sx in (-1, 1):
        a.add(deform(box(0.22, D, H, 0.02), lean=(0.05 * sx, 0)), "dark_wood", (sx * W / 2, 0, H / 2))
    for i, zz in enumerate((0.3, 1.9, 3.5, 4.95)):
        a.add(deform(box(W + 0.2, D, 0.16, 0.02), sag=0.06), "crate_wood", (0, 0, zz), (0, 0.8 * ((i % 2) * 2 - 1), 0), uv=("band", 0.3, 0.9))
    bx(a, (W, 0.08, H), (0, D / 2 - 0.05, H / 2), "plum_siding")
    # jars, a book stack and a pumpkin: modest, reads at a distance
    for i, x in enumerate((-1.3, -0.3, 0.8)):
        cy(a, 0.27, 0.6, (x, 0, 1.9 + 0.38), "sign_teal" if i != 1 else "green_copper", 7, r2=0.24)
        cy(a, 0.14, 0.12, (x, 0, 1.9 + 0.74), "old_gold", 6)
    bx(a, (0.9, 0.6, 0.18), (1.0, 0, 3.5 + 0.17), "door_plum")
    bx(a, (0.8, 0.55, 0.16), (1.0, 0, 3.5 + 0.33), "aged_cream")
    bx(a, (0.7, 0.5, 0.16), (1.0, 0.0, 3.5 + 0.5), "plum_siding")
    a.add(blob(0.4, 1, (1, 1, 0.8), 0.06, seed=7), "pumpkin_warm", (-1.2, 0, 3.5 + 0.38), uv="face")
    bx(a, (0.8, 0.5, 0.3), (-0.2, 0, 0.3 + 0.23), "burlap")
    return spec("SHOP_Shelf", [P("SHOP_Shelf", a)], {}, {"height": 5.1, "width": 4.4})


def build_specs():
    out = {}
    for fn in (
        pass_plinth, pass_key, pass_plaque, pass_keyring, pass_ticketrack, pass_musicbox, pass_cabinet, pass_scrapbook,
        parcel, bundle_box,
        mannequin, wardrobe_rack, title_board, frame_wall, banner_rack, badge_board, register, crate_corner,
        ticket_roll, candle_stand, sign, bp_board, emote_stage, shelf,
    ):
        s = fn()
        out[s["name"]] = s
    return out


# ------------------------------------------------------------------------------------------------
# The contract: roles, and where the scenery stands (Blender room space; the manifest gets Roblox space)
# ------------------------------------------------------------------------------------------------

ROLES = {
    "SHOP_Pass_Plinth": "the Patron area's velvet display plinth with two candles",
    "SHOP_Pass_Key": "Night Patron: a crooked engraved membership key on a brass stand with its tag",
    "SHOP_Pass_Plaque": "Night Patron: the candle-lit patron plaque with a stamped patron card and wax seal",
    "SHOP_Pass_Keyring": "Wardrobe+: a keyring of eight keys on a hook post (three base, five gold)",
    "SHOP_Pass_TicketRack": "Wardrobe+: a coat-check ticket rack, eight pegs (three base tickets, five gold)",
    "SHOP_Pass_MusicBox": "Emote Wheel+: a wind-up music box with a six-peg wheel (four base pegs, two gold)",
    "SHOP_Pass_Cabinet": "Showcase+: a crooked display cabinet with six niches (three base, three gold-trimmed)",
    "SHOP_Pass_Scrapbook": "Showcase+: an open scrapbook on an easel with pinned photographs",
    "SHOP_Parcel": "a wrapped parcel (parcel stacks and bundle packaging)",
    "SHOP_Bundle_Box": "the gift package a bundle is presented in (lid hinged at the back)",
    "SHOP_Mannequin": "a skin mannequin: dress form on a tripod with a plum cape",
    "SHOP_WardrobeRack": "a rolling wardrobe rack with six hung coats",
    "SHOP_TitleBoard": "a title board hung on two chains",
    "SHOP_FrameWall": "a wall of empty profile frames",
    "SHOP_BannerRack": "a banner rack with three hanging pennants",
    "SHOP_BadgeBoard": "a felt badge and stamp board on an easel",
    "SHOP_Register": "the coin counter's brass register with the drawer ajar",
    "SHOP_CrateCorner": "the crate corner: stacked crates, a barrel, straw",
    "SHOP_TicketRoll": "a roll of tickets on a spindle stand",
    "SHOP_CandleStand": "a three-armed brass candle stand",
    "SHOP_Sign": "a hanging shop sign (a blank board the paper layer letters)",
    "SHOP_BPBoard": "the Battle Pass preview board: a winding ten-peg track",
    "SHOP_EmoteStage": "the small curtained emote stage with footlights",
    "SHOP_Shelf": "a crooked shelving unit with jars, books and a pumpkin",
}

# Where the scenery stands, in BLENDER room space (x across, y toward the back wall, z up; the camera
# looks along +y). piece, (x, y, z), yaw degrees (0 = front toward the camera), scale, group.
# One mesh, many instances: SHOP_Parcel and SHOP_CandleStand repeat. Mirrored in
# src/shared/UX/ShopMerchView.luau (a headless spec compares the two).
SCENERY = [
    # left flank: skins and the wardrobe
    ("SHOP_Mannequin", (-19.2, 2.2, 0.0), 78, 1.0, "wardrobe"),
    ("SHOP_Mannequin", (-16.4, 4.6, 0.0), 62, 0.92, "wardrobe"),
    ("SHOP_WardrobeRack", (-19.0, 8.0, 0.0), 90, 1.0, "wardrobe"),
    ("SHOP_TitleBoard", (-20.4, 5.8, 7.6), 90, 1.0, "titles"),
    ("SHOP_TitleBoard", (-20.4, 9.6, 8.2), 90, 0.9, "titles"),
    ("SHOP_CandleStand", (-14.6, -0.4, 0.0), 0, 1.0, "light"),
    # right flank: profile frames, banners, badges
    ("SHOP_FrameWall", (20.9, 6.6, 3.0), -90, 1.0, "profile"),
    ("SHOP_BannerRack", (18.6, 2.2, 0.0), -70, 1.0, "profile"),
    ("SHOP_BadgeBoard", (19.0, 12.4, 0.0), -90, 0.95, "profile"),
    ("SHOP_Sign", (18.4, -1.8, 4.2), -80, 1.0, "signs"),
    # the coin corner, behind the counter's right end
    ("SHOP_Register", (6.2, 9.6, 3.7), 8, 1.0, "coins"),
    ("SHOP_CrateCorner", (12.8, 14.0, 0.0), 200, 1.0, "crates"),
    ("SHOP_TicketRoll", (14.6, 8.4, 3.7), 0, 1.0, "coins"),
    # the Battle Pass board and the emote stage, centre-back
    ("SHOP_BPBoard", (18.0, 15.3, 0.4), 0, 0.95, "pass"),
    ("SHOP_EmoteStage", (-17.6, 13.4, 0.0), 165, 0.9, "emotes"),
    # the Patron area, near the front right where the pass shelf is shown
    ("SHOP_Pass_Plinth", (10.6, -3.6, 0.0), 0, 0.8, "patron"),
    ("SHOP_CandleStand", (14.4, -3.0, 0.0), 0, 0.9, "patron"),
    # shelving and parcels
    ("SHOP_Shelf", (2.6, 15.2, 0.0), 0, 1.0, "shelving"),
    ("SHOP_Parcel", (-0.2, 14.4, 0.0), 12, 1.0, "parcels"),
    ("SHOP_Parcel", (1.2, 14.2, 0.0), -20, 0.8, "parcels"),
    ("SHOP_Parcel", (0.4, 14.3, 0.9), 35, 0.7, "parcels"),
    ("SHOP_Parcel", (-15.2, 14.8, 0.0), -8, 1.1, "parcels"),
    ("SHOP_Parcel", (-13.7, 15.0, 0.0), 24, 0.85, "parcels"),
]
