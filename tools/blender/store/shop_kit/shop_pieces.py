"""The Shop v2 production props: coin packs, coin, counter, tray, tag rail, ticket, seal, stage.

Each builder returns a spec: {"name", "parts": [{"name", "asset", "offset", "local"}], "anchors",
"meta"}. A spec is one exported FBX: the main mesh plus its animatable sub-parts, every sub-part
with its own origin at its swing pivot (`offset` from the piece pivot), so the runtime can move it.
Pack pivots are the middle of the footprint on the counter top; front is -Y (Roblox -Z).
"""

import math
import random

from kit_lib import (
    COIN_R,
    COIN_T,
    RIM,
    Kit,
    beam,
    blob,
    box,
    coin_hero,
    coin_hero_extras,
    coin_plain,
    coin_small,
    curl,
    cyl,
    deform,
    extrude,
    arc_pts,
    heap,
    lathe,
    mound,
    scatter,
    sphere,
    stack,
    tube_path,
    wobble,
    candle,
    flame_asset,
)
from mathutils import Vector

PI = math.pi


def P(name, asset, offset=(0, 0, 0), local=True):
    return {"name": name, "asset": asset, "offset": tuple(offset), "local": local}


def rng(name):
    return random.Random(sum(map(ord, name)) * 7919)


# ------------------------------------------------------------------------------------------------
# SHOP_Coin_Single
# ------------------------------------------------------------------------------------------------


def coin_single():
    a = Kit("SHOP_Coin_Single", 300)
    R, t = 0.5, 0.14
    a.add(coin_hero(R, t, 14), ["bell_bronze", "sign_teal", "old_gold", "charcoal_iron"], uv="face")
    smoke, cres = coin_hero_extras(R, t)
    a.add(smoke, "old_gold", uv="face")
    a.add(cres, "charcoal_iron", uv="face")
    return {"name": "SHOP_Coin_Single", "parts": [P("SHOP_Coin_Single", a)], "anchors": {},
            "meta": {"note": "face +Z (lying flat); 1 stud wide; pivot is the middle of the coin"}}


# ------------------------------------------------------------------------------------------------
# Counter, tray, tag rail, ticket, seal, stage
# ------------------------------------------------------------------------------------------------

COUNTER_TOP = 3.7
LEDGE_Z = 1.9


def counter():
    rnd = rng("counter")
    flames = []
    a = Kit("SHOP_Counter", 3000)
    L, D = 13.0, 4.6
    a.add(box(L - 0.4, D - 0.4, 0.35, 0.03), "dark_wood", (0, 0, 0.175))
    a.add(deform(box(L - 0.8, D - 0.8, 3.0, 0.04), taper=(0.99, 0.99), lean=(0.1, 0), twist=0.8), "plum_siding", (0, 0, 1.85))
    # painted front panels, each a crooked frame with a gold Curl
    n = 5
    pw = (L - 1.0) / n
    for i in range(n):
        cx = -L / 2 + 0.5 + pw * (i + 0.5)
        r = 0.4 * (i - 2)
        a.add(box(pw - 0.28, 0.12, 2.2, 0.02), "door_plum", (cx, -D / 2 + 0.35, 1.8), (0, 0, 0), uv=("band", 0.2, 0.8))
        a.add(curl(0.55, 0.5, 0.07, 1.1, 3, 8), "old_gold", (cx - 0.1, -D / 2 + 0.24, 1.2 + 0.1 * r), (0, 0, 0), scale=(1, 0.4, 1))
        a.add(box(0.26, 0.2, 2.6, 0.02), "dark_wood", (cx - pw / 2, -D / 2 + 0.34, 1.85), (0, 0.4 * r, 0.3 * r))
    a.add(box(0.26, 0.2, 2.6, 0.02), "dark_wood", (L / 2 - 0.5, -D / 2 + 0.34, 1.85))
    a.add(box(L - 0.8, 0.2, 0.25, 0.02), "dark_wood", (0, -D / 2 + 0.34, 3.15), (0, 0.4, 0))
    # the top: oak slab with a sagging edge, a plum felt pad, a thin brass border
    a.add(deform(box(L + 0.5, D + 0.3, 0.35, 0.04), sag=0.1), "dark_wood", (0, 0, 3.52))
    fx, fy = 11.6, 3.5
    a.add(box(fx, fy, 0.12, 0.03), "fabric_plum", (0, 0.2, COUNTER_TOP + 0.04), uv=("band", 0.5, 0.95))
    for sy in (-1, 1):
        a.add(box(fx + 0.2, 0.1, 0.1), "old_gold", (0, 0.2 + sy * (fy / 2 + 0.05), COUNTER_TOP + 0.07))
    for sx in (-1, 1):
        a.add(box(0.1, fy, 0.1), "old_gold", (sx * (fx / 2 + 0.05), 0.2, COUNTER_TOP + 0.07))
    # the display ledge in front (the pack tray stands here), on crooked brackets
    a.add(box(11.4, 1.8, 0.3, 0.03), "crate_wood", (0, -D / 2 - 0.9 + 0.2, LEDGE_Z), (0, 0, 0.4), uv=("band", 0.3, 0.9))
    for x in (-4.6, 0.0, 4.6):
        a.add(beam((x, -D / 2 + 0.2, LEDGE_Z - 0.9), (x, -D / 2 - 1.5, LEDGE_Z - 0.2), 0.25, 0.25), "dark_wood")
    a.add(curl(0.5, 0.4, 0.06, 1.1, 4, 8), "charcoal_iron", (-5.7, -D / 2 - 0.5, LEDGE_Z - 1.0), (0, 0, 0))
    a.add(curl(0.5, 0.4, 0.06, 1.1, 4, 8), "charcoal_iron", (5.7, -D / 2 - 0.5, LEDGE_Z - 1.0), (0, 0, 180))
    # counter dressing: service bell, ledger, receipt spike, two candlesticks
    a.add(lathe([(0, 0), (0.5, 0), (0.55, 0.1), (0.4, 0.35), (0.15, 0.55), (0, 0.58)], 9), "bell_bronze", (-5.0, 1.2, COUNTER_TOP + 0.1))
    a.add(sphere(0.12, 6, 4), "old_gold", (-5.0, 1.2, COUNTER_TOP + 0.7))
    a.add(box(1.7, 1.2, 0.3, 0.03), "door_plum", (-3.3, 0.5, COUNTER_TOP + 0.25), (0, 0, 12))
    a.add(box(1.5, 1.0, 0.18), "paper_cream", (-3.28, 0.5, COUNTER_TOP + 0.42), (0, 0, 12), uv=("band", 0.4, 0.8))
    a.add(cyl(0.45, 0.45, 0.12, 8), "dark_wood", (-4.2, -0.8, COUNTER_TOP + 0.16))
    a.add(cyl(0.025, 0.012, 1.0, 4), "charcoal_iron", (-4.2, -0.8, COUNTER_TOP + 0.65))
    candle(a, flames, (5.0, 1.4, COUNTER_TOP + 0.1), 0.9, 0.14, seed=1)
    candle(a, flames, (5.6, 0.7, COUNTER_TOP + 0.1), 0.6, 0.12, seed=2)
    candle(a, flames, (-5.6, -0.2, COUNTER_TOP + 0.1), 0.5, 0.12, seed=3)
    fl = flame_asset("SHOP_Counter_Flames", flames, 200)
    anchors = {"HeroAnchor": (0.0, 0.5, COUNTER_TOP + 0.1), "TrayAnchor": (0.0, -D / 2 - 0.7, LEDGE_Z + 0.15), "BellAnchor": (-5.0, 1.2, COUNTER_TOP + 0.7)}
    return {"name": "SHOP_Counter", "parts": [P("SHOP_Counter", a), P("SHOP_Counter_Flames", fl)], "anchors": anchors,
            "meta": {"topHeight": COUNTER_TOP, "ledgeHeight": LEDGE_Z, "feltRect": [fx, fy]}}


TRAY_L = 10.8
SLOT_PITCH = 2.1


def tray():
    a = Kit("SHOP_PackTray", 700)
    H = 0.4
    a.add(deform(box(TRAY_L, 1.7, H, 0.04), sag=0.04), "dark_wood", (0, 0, H / 2), (0, 0, 0.3))
    a.add(box(TRAY_L - 0.4, 1.3, 0.1), "fabric_plum", (0, 0, H + 0.02), uv=("band", 0.4, 0.95))
    a.add(box(TRAY_L, 0.14, 0.34, 0.02), "crate_wood", (0, -0.78, H + 0.1), (0, 0, 0.3))
    a.add(box(TRAY_L, 0.14, 0.34, 0.02), "crate_wood", (0, 0.78, H + 0.1), (0, 0, 0.3))
    for sx in (-1, 1):
        a.add(curl(0.4, 0.32, 0.06, 1.1, 4, 8), "old_gold", (sx * (TRAY_L / 2 + 0.05), -0.2, H), (0, 0, 0 if sx > 0 else 180))
    parts = [P("SHOP_PackTray", a)]
    anchors = {}
    for i in range(5):
        x = (i - 2) * SLOT_PITCH
        s = Kit("SHOP_PackTray_Step%d" % (i + 1), 200)
        s.add(cyl(0.8, 0.72, 0.28, 10), "barrel_wood", (0, 0, 0.14), uv=("band", 0.3, 0.9))
        s.add(cyl(0.88, 0.88, 0.05, 12), "old_gold", (0, 0, 0.02))
        parts.append(P("SHOP_PackTray_Step%d" % (i + 1), s, (x, 0, H + 0.06)))
        anchors["Slot%d" % (i + 1)] = (x, 0, H + 0.06 + 0.28)
    return {"name": "SHOP_PackTray", "parts": parts, "anchors": anchors, "meta": {"slotPitch": SLOT_PITCH, "miniScaleSuggested": 0.33}}


TAGS = [("FEATURED", 1.7), ("MONSTERS", 1.7), ("SKINS", 1.15), ("ANIMATIONS", 2.0), ("EMOTES", 1.35), ("PROFILE", 1.45), ("CRATES", 1.35), ("COINS", 1.1)]
TAG_H = 0.78
RAIL_L = 12.0
TAG_GAP = 0.18


def tag_rail():
    a = Kit("SHOP_TagRail", 500)
    a.add(deform(box(RAIL_L, 0.34, 0.3, 0.03), sag=0.06), "dark_wood", (0, 0, 0), (0, 0.5, 0))
    for sx in (-1, 1):
        a.add(curl(0.28, 0.24, 0.05, 1.0, 4, 7), "charcoal_iron", (sx * (RAIL_L / 2 + 0.1), 0, -0.1), (0, 0, 0 if sx > 0 else 180))
        a.add(cyl(0.04, 0.04, 1.1, 4), "charcoal_iron", (sx * (RAIL_L / 2 - 0.6), 0, 0.7))
    parts = [P("SHOP_TagRail", a)]
    total = sum(w for _n, w in TAGS) + TAG_GAP * (len(TAGS) - 1)
    x = -total / 2
    anchors = {}
    tags = []
    for i, (label, w) in enumerate(TAGS):
        cx = x + w / 2
        x += w + TAG_GAP
        t = Kit("SHOP_TagRail_Tag%d" % (i + 1), 120)
        h = TAG_H
        poly = [(-w / 2, -0.25 - h + 0.05), (-w / 2 + 0.04, -0.25 - 0.22), (-0.14, -0.25 - 0.05), (0.14, -0.25 - 0.05), (w / 2 - 0.04, -0.25 - 0.22), (w / 2, -0.25 - h), (0.0, -0.25 - h - 0.03)]
        t.add(extrude(poly, "y", -0.03, 0.03), "paper_cream", uv=("band", 0.25, 0.9))
        t.add(cyl(0.07, 0.07, 0.08, 6), "old_gold", (0, 0, -0.27), (90, 0, 0))
        t.add(cyl(0.012, 0.012, 0.25, 3), "plum_bark", (0, 0, -0.125))
        parts.append(P("SHOP_TagRail_Tag%d" % (i + 1), t, (cx, -0.05, -0.0)))
        tags.append({"label": label, "centreX": round(cx, 3), "widthStuds": w, "leanDeg": [-3.5, 2.5, -2.0, 3.0, -2.8, 2.0, -3.0, 1.5][i]})
        anchors["Tag%d" % (i + 1)] = (cx, -0.05, 0.0)
    return {"name": "SHOP_TagRail", "parts": parts, "anchors": anchors, "meta": {"tags": tags, "railLength": RAIL_L, "tagHeight": TAG_H}}


def ticket():
    a = Kit("SHOP_Ticket", 250)
    W, H = 5.6, 2.1
    hw, hh = W / 2, H / 2
    perf = 1.1  # x of the perforation line: price stub left, seal stub right
    poly = [(-hw + 0.18, -hh), (perf - 0.1, -hh)]
    # perforation notches (bottom)
    poly += [(perf, -hh + 0.1), (perf + 0.1, -hh)]
    poly += [(hw - 0.18, -hh), (hw, -hh + 0.18), (hw, hh - 0.18), (hw - 0.18, hh), (perf + 0.1, hh), (perf, hh - 0.1), (perf - 0.1, hh), (-hw + 0.18, hh), (-hw, hh - 0.18), (-hw, -hh + 0.18)]
    a.add(extrude(poly, "y", -0.045, 0.045), "paper_cream", uv=("band", 0.35, 0.95))
    # a thin darker backing so the stub edge reads as card
    a.add(extrude([(x * 0.985, z * 0.97) for x, z in poly], "y", 0.045, 0.08), "aged_cream", uv=("band", 0.2, 0.6))
    return {"name": "SHOP_Ticket", "parts": [P("SHOP_Ticket", a)], "anchors": {"PriceStub": (-1.3, -0.06, 0.0), "SealStub": (perf + 1.7, -0.06, 0.0), "Perforation": (perf, -0.06, 0.0)},
            "meta": {"size": [W, H], "note": "vertical card in XZ, face -Y (Roblox -Z); price stub left, seal stub right"}}


def wax_seal():
    a = Kit("SHOP_WaxSeal", 300)
    n = 14
    R = 0.8
    prof = [(0, -0.08), (R * 0.82, -0.08), (R * 1.05, 0.02), (R * 1.1, 0.1), (R * 1.0, 0.18), (R * 0.62, 0.17), (R * 0.55, 0.13), (0, 0.13)]
    bm = lathe(prof, n)
    wobble(bm, 0.03, 3, (1, 1, 0.4))
    # lathe axis is Z; the seal faces -Y: rotate on add
    a.add(bm, "door_plum", (0, 0, 0), (90, 0, 0), uv="face")
    # a drip and the embossed Curl on the face
    a.add(curl(0.3, 0.26, 0.05, 1.1, 3, 8), "rose_siding", (-0.18, -0.2, -0.36), (0, 0, 0), scale=(1, 0.5, 1), uv="face")
    return {"name": "SHOP_WaxSeal", "parts": [P("SHOP_WaxSeal", a)], "anchors": {"Face": (0, -0.2, 0)},
            "meta": {"note": "face -Y; the verb (BUY / OPEN) is lettering over the face"}}


def stage():
    flames = []
    a = Kit("SHOP_Stage", 1700)
    R = 5.0
    a.add(cyl(R + 0.3, R + 0.3, 0.45, 20), "dark_wood", (0, 0, 0.225))
    a.add(cyl(R - 0.2, R - 0.2, 0.5, 20), "crate_wood", (0, 0, 0.7), uv=("band", 0.3, 0.9))
    a.add(cyl(R - 0.45, R - 0.45, 0.12, 20), "fabric_plum", (0, 0, 1.0), uv=("band", 0.4, 0.95))
    a.add(cyl(R - 0.3, R - 0.3, 0.1, 20), "old_gold", (0, 0, 0.95))
    # Curl painted on the plinth face (front)
    for ang in (-100, -80, -60):
        ar = math.radians(ang)
        a.add(curl(0.3, 0.25, 0.05, 1.0, 3, 7), "old_gold", ((R - 0.18) * math.cos(ar), (R - 0.18) * math.sin(ar), 0.45), (0, 0, ang + 90), scale=(1, 0.4, 1))
    # stanchions and the velvet rope across the front arc
    posts = []
    for ang in (-155, -125, -95, -65, -35):
        ar = math.radians(ang)
        x, y = (R + 0.2) * math.cos(ar), (R + 0.2) * math.sin(ar)
        posts.append((x, y))
        a.add(lathe([(0, 0), (0.32, 0), (0.3, 0.12), (0.1, 0.2), (0.08, 1.7), (0.17, 1.8), (0.0, 2.0)], 7), "old_gold", (x, y, 0.45))
    for (x0, y0), (x1, y1) in zip(posts, posts[1:]):
        pts = [(p.x, p.y, p.z) for p in __import__("kit_lib").catenary_pts((x0, y0, 2.0), (x1, y1, 2.0), 0.35, 7)]
        a.add(tube_path(pts, 0.1, 4), "door_plum", uv=("band", 0.4, 0.9))
    for dx in (-1, 1):
        candle(a, flames, (dx * 1.8, -R - 1.1, 0.0), 0.8, 0.16, seed=dx + 5)
    fl = flame_asset("SHOP_Stage_Flames", flames, 150)
    return {"name": "SHOP_Stage", "parts": [P("SHOP_Stage", a), P("SHOP_Stage_Flames", fl)],
            "anchors": {"StandPoint": (0, 0, 1.06), "RopeFront": (0, -R - 0.2, 2.0)},
            "meta": {"radius": R + 0.3, "topHeight": 1.06}}
