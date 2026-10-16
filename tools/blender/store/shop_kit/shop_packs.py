"""The five Coin pack props (quantity readable from the object) for the Shop v2 kit.

POCKET (300) a tiny teal drawstring pouch and a handful of coins.
POUCH (650) a fat plum tied pouch, gold cord, stitched patch, coins spilling from the mouth.
STASH (1,750) a crooked iron-strapped lockbox, lid ajar, coins to the brim, a padlock hanging open.
HAUL (3,750) a lumpy burlap sack tied with rope, a pile and stacks at its foot.
VAULT (8,000) an iron-banded chest, lid thrown open and lined in plum, coins overflowing the counter.

Each piece = body + `_Lid` (the hinged lid, or the gathered bag mouth with its tie: pivot at the
hinge / neck) + `_Spill` (loose coins, stacks and the heap: pivot is the pack pivot, so the runtime
can hop and settle them as one rig). Pivot: the middle of the footprint on the counter top; front -Y.
"""

import math

from kit_lib import (
    beam,
    COIN_R,
    COIN_T,
    PC,
    Kit,
    blob,
    box,
    coin_small,
    curl,
    cyl,
    deform,
    extrude,
    heap,
    lathe,
    pleat,
    place_coin,
    ruffle,
    scatter,
    sphere,
    stack,
    wobble,
)
from mathutils import Vector
from shop_pieces import P, rng


def tie(a, z, r, th, seed, swatch):
    """A cord ring round the neck, two Curl tails and a tassel knot."""
    a.add(PC.torus(r, th, 12, 4), swatch, (0, 0, z))
    a.add(curl(r * 1.5, r * 1.1, th * 0.8, 1.0, 4, 8), swatch, (r * 0.8, -r * 0.9, z - 0.03), (0, 0, 24))
    a.add(curl(r * 1.2, r * 0.9, th * 0.8, 0.9, 4, 8), swatch, (-r * 0.8, -r * 0.95, z - 0.03), (0, 0, 196))
    a.add(blob(th * 1.7, 1, (1, 1, 1.5), 0.05, seed), swatch, (0, -r * 1.05, z - r * 0.55))


def bag_body(a, prof, swatch, seed, at, rot, neck_z, amp=0.35, k=7, lean=(0.0, 0.0), seg=14, wob=0.02, uv="height"):
    bm = lathe(prof, seg)
    wobble(bm, wob, seed, (1, 1, 0.5))
    pleat(bm, neck_z * 0.55, neck_z, amp, k, seed)
    deform(bm, lean=lean)
    a.add(bm, swatch, at, rot, uv=uv)


def pack_pocket():
    rnd = rng("pocket")
    body, lid, spill = Kit("SHOP_Coin_Pocket", 1100), Kit("SHOP_Coin_Pocket_Lid", 500), Kit("SHOP_Coin_Pocket_Spill", 800)
    prof = [(0, 0), (0.32, 0), (0.54, 0.07), (0.64, 0.3), (0.58, 0.6), (0.38, 0.9), (0.2, 1.06), (0.15, 1.14), (0, 1.14)]
    at = (-0.6, 0.15, 0.0)
    bag_body(body, prof, "awning_teal", 1, at, (0, 0, 8), 1.14, lean=(0.05, -0.02))
    neck = Vector((at[0] + 0.05, at[1] - 0.02, 1.14))
    lid.add(ruffle(0.0, 0.15, 0.5, 0.58, 14, 6, 0.24, 0.5), "awning_teal")
    tie(lid, 0.04, 0.2, 0.045, 3, "plum_bark")
    scatter(spill, rnd, (0.85, -0.5), 3, 3, 0.75, lean=2)
    stack(spill, rnd, (1.55, 0.2, 0), 3)
    return {"name": "SHOP_Coin_Pocket", "parts": [P("SHOP_Coin_Pocket", body), P("SHOP_Coin_Pocket_Lid", lid, neck), P("SHOP_Coin_Pocket_Spill", spill)],
            "anchors": {"Mouth": tuple(neck + Vector((0, 0, 0.5)))}, "meta": {"coins": 300, "lidKind": "bagTop"}}


def pack_pouch():
    rnd = rng("pouch")
    s = 1.6
    body, lid, spill = Kit("SHOP_Coin_Pouch", 1300), Kit("SHOP_Coin_Pouch_Lid", 520), Kit("SHOP_Coin_Pouch_Spill", 1000)
    prof = [(r * s, z * s) for r, z in ((0, 0), (0.32, 0), (0.54, 0.07), (0.66, 0.3), (0.6, 0.62), (0.4, 0.92), (0.21, 1.08), (0.15, 1.16), (0, 1.16))]
    at = (-0.7, 0.2, 0.0)
    bag_body(body, prof, "awning_plum", 2, at, (0, 0, 10), 1.16 * s, amp=0.4, k=8, lean=(0.08, -0.03), seg=16, wob=0.035)
    # cream patch stitched on the belly with a gold Curl
    body.add(box(0.7, 0.07, 0.72, 0.02), "paper_cream", (at[0] - 0.12, at[1] - 1.0, 0.95), (0, 0, 10), uv=("band", 0.4, 0.9))
    body.add(curl(0.22, 0.18, 0.04, 1.1, 3, 8), "old_gold", (at[0] - 0.22, at[1] - 1.05, 0.72), (0, 0, 10), scale=(1, 0.4, 1))
    neck = Vector((at[0] + 0.1, at[1] - 0.03, 1.16 * s))
    lid.add(ruffle(0.0, 0.24, 0.78, 0.8, 16, 7, 0.24, 1.1), "awning_plum")
    tie(lid, 0.06, 0.3, 0.07, 4, "old_gold")
    for i, (x, y, z) in enumerate(((0.05, 0.05, 0.9), (0.28, -0.1, 0.78), (-0.25, -0.05, 0.8))):
        spill.add(coin_small(COIN_R, COIN_T, 8), ["old_gold", "sign_teal"], (neck.x + x, neck.y + y, neck.z + z), (55 - 35 * i, 18 * i, 55 * i), uv="face")
    heap(spill, rnd, (1.1, -0.7, 0), 1.35, 0.9, 0.45, 12, 4, seed=2)
    stack(spill, rnd, (2.25, 0.05, 0), 5)
    stack(spill, rnd, (2.55, -0.45, 0), 3, lean=1)
    return {"name": "SHOP_Coin_Pouch", "parts": [P("SHOP_Coin_Pouch", body), P("SHOP_Coin_Pouch_Lid", lid, neck), P("SHOP_Coin_Pouch_Spill", spill)],
            "anchors": {"Mouth": tuple(neck + Vector((0, 0, 0.8)))}, "meta": {"coins": 650, "lidKind": "bagTop"}}


def pack_stash():
    rnd = rng("stash")
    w, d, h = 3.4, 2.2, 1.5
    body, lid, spill = Kit("SHOP_Coin_Stash", 1700), Kit("SHOP_Coin_Stash_Lid", 520), Kit("SHOP_Coin_Stash_Spill", 800)
    by = 0.1
    body.add(deform(box(w, d, h, 0.07), taper=(0.97, 0.97), lean=(0.05, 0.0)), "crate_wood", (0, by, h / 2), (0, 0, -3))
    for i, dz in enumerate((0.3, 0.75, 1.2)):
        body.add(box(w - 0.12, 0.07, 0.4, 0.02), ["barrel_wood", "crate_wood"][i % 2], (0.01 * (i - 1), by - d / 2 - 0.02, dz), (0, 0, -3 + 0.6 * (i - 1)), uv=("band", 0.3, 0.9))
    for sx in (-1, 1):
        body.add(box(0.28, d + 0.1, h + 0.08, 0.03), "charcoal_iron", (sx * (w / 2 - 0.5), by, h / 2), (0, 0, -3))
        for sy in (-1, 1):
            body.add(box(0.32, 0.32, 0.32, 0.04), "old_gold", (sx * w / 2, by + sy * d / 2, 0.18), (0, 0, -3))
    body.add(box(0.5, 0.09, 0.6, 0.03), "old_gold", (0, by - d / 2 - 0.06, h - 0.35), (0, 0, -3))
    body.add(box(w - 0.2, d - 0.2, 0.1), "awning_plum", (0, by, h - 0.06), (0, 0, -3), uv=("band", 0.4, 0.9))
    heap(body, rnd, (0, by, h - 0.02), 1.3, 0.8, 0.38, 14, 4, seed=2)
    body.add(box(0.38, 0.15, 0.42, 0.04), "old_gold", (0.0, by - d / 2 - 0.2, h - 0.8), (0, 12, 6))
    body.add(curl(0.2, 0.14, 0.035, 1.0, 4, 8), "old_gold", (0.0, by - d / 2 - 0.2, h - 0.62), (0, 12, 6))
    hinge = Vector((0, by + d / 2, h))
    prof = [(-(d / 2) * math.cos(math.radians(t)) - d / 2, 0.55 * math.sin(math.radians(t))) for t in range(0, 181, 30)]
    lid.add(extrude(prof, "x", -w / 2, w / 2), "crate_wood", (0, 0, 0), (0, 0, -3))
    for sx in (-1, 1):
        lid.add(extrude([(y * 1.04, z * 1.18 + 0.01) for y, z in prof], "x", sx * (w / 2 - 0.5) - 0.14, sx * (w / 2 - 0.5) + 0.14), "charcoal_iron", (0, 0, 0), (0, 0, -3))
    lid.add(box(w - 0.5, d - 0.4, 0.07), "awning_plum", (0, -d / 2, -0.05), (0, 0, -3), uv=("band", 0.4, 0.9))
    lid.add(curl(0.2, 0.17, 0.04, 1.0, 4, 8), "old_gold", (0.0, -d / 2 - 0.12, 0.28), (90, 0, 0))
    lid.pose_x(-26)
    stack(spill, rnd, (2.3, 0.2, 0), 7, lean=1)
    stack(spill, rnd, (2.75, -0.45, 0), 9, lean=-1)
    scatter(spill, rnd, (0.2, -1.95), 4, 3, 1.1, lean=2)
    return {"name": "SHOP_Coin_Stash", "parts": [P("SHOP_Coin_Stash", body), P("SHOP_Coin_Stash_Lid", lid, hinge), P("SHOP_Coin_Stash_Spill", spill)],
            "anchors": {"Mouth": (0, by, h + 0.3)}, "meta": {"coins": 1750, "lidKind": "hinge", "lidClosedDeg": 26}}


def pack_haul():
    rnd = rng("haul")
    body, lid, spill = Kit("SHOP_Coin_Haul", 1700), Kit("SHOP_Coin_Haul_Lid", 560), Kit("SHOP_Coin_Haul_Spill", 1300)
    prof = [(0, 0.0), (0.7, 0.0), (1.35, 0.3), (1.72, 0.95), (1.62, 1.85), (1.25, 2.7), (0.75, 3.25), (0.42, 3.55), (0.34, 3.68), (0, 3.68)]
    at = (-0.9, 0.3, 0.0)
    bag_body(body, prof, "burlap", 4, at, (0, 0, 6), 3.68, amp=0.3, k=8, lean=(0.28, -0.1), seg=14, wob=0.07)
    # two crooked hand-stitched seams and a cream patch instead of lumps
    body.add(beam((at[0] - 0.5, at[1] - 1.55, 0.4), (at[0] - 0.2, at[1] - 1.1, 3.0), 0.12, 0.1), "hay_dark")
    body.add(beam((at[0] + 0.7, at[1] - 1.5, 0.5), (at[0] + 0.55, at[1] - 1.0, 2.6), 0.12, 0.1), "hay_dark")
    body.add(box(0.9, 0.08, 0.9, 0.02), "paper_cream", (at[0] + 0.15, at[1] - 1.72, 1.35), (0, 0, 6), uv=("band", 0.4, 0.9))
    body.add(curl(0.28, 0.22, 0.045, 1.1, 3, 8), "old_gold", (at[0] + 0.0, at[1] - 1.78, 1.12), (0, 0, 6), scale=(1, 0.4, 1))
    neck = Vector((at[0] + 0.28, at[1] - 0.1, 3.68))
    lid.add(ruffle(0.0, 0.36, 1.05, 1.1, 16, 7, 0.26, 2.2), "burlap")
    tie(lid, 0.1, 0.46, 0.1, 6, "hay_dark")
    heap(spill, rnd, (1.0, -1.45, 0), 1.9, 1.15, 0.6, 14, 4, seed=3)
    stack(spill, rnd, (2.9, 0.0, 0), 10, lean=1)
    stack(spill, rnd, (3.35, -0.65, 0), 7, lean=-1)
    stack(spill, rnd, (2.7, 0.8, 0), 12)
    return {"name": "SHOP_Coin_Haul", "parts": [P("SHOP_Coin_Haul", body), P("SHOP_Coin_Haul_Lid", lid, neck), P("SHOP_Coin_Haul_Spill", spill)],
            "anchors": {"Mouth": tuple(neck + Vector((0, 0, 1.1)))}, "meta": {"coins": 3750, "lidKind": "bagTop"}}


def pack_vault():
    rnd = rng("vault")
    w, d, h = 6.0, 3.3, 2.4
    body, lid, spill = Kit("SHOP_Coin_Vault", 1700), Kit("SHOP_Coin_Vault_Lid", 700), Kit("SHOP_Coin_Vault_Spill", 1200)
    cy_ = 0.3
    rz = (0, 0, -2.5)
    body.add(deform(box(w, d, h, 0.1), taper=(0.96, 0.96), lean=(0.1, 0)), "dark_wood", (0, cy_, h / 2), rz)
    for i, dz in enumerate((0.25, 0.7, 1.15, 1.6, 2.05)):
        body.add(box(w - 0.1, 0.08, 0.42, 0.02), ["crate_wood", "barrel_wood"][i % 2], (0.02 * (i - 2), cy_ - d / 2 - 0.02, dz), (0, 0, -2.5 + 0.5 * (i - 2)), uv=("band", 0.25, 0.9))
    for dx in (-2.1, 0.0, 2.1):
        body.add(box(0.42, d + 0.12, h + 0.1, 0.05), "charcoal_iron", (dx, cy_, h / 2), rz)
    for sx in (-1, 1):
        for sy in (-1, 1):
            body.add(box(0.58, 0.58, 0.58, 0.06), "charcoal_iron", (sx * w / 2, cy_ + sy * d / 2, 0.3), rz)
    body.add(box(1.0, 0.1, 1.1, 0.04), "old_gold", (0.0, cy_ - d / 2 - 0.1, 1.3), rz)
    body.add(curl(0.3, 0.22, 0.05, 1.15, 4, 9), "charcoal_iron", (0.0, cy_ - d / 2 - 0.19, 0.95), rz)
    for sx in (-1, 1):
        body.add(curl(0.3, 0.24, 0.1, 1.0, 4, 8), "charcoal_iron", (sx * (w / 2 - 0.4), cy_ - d / 2 + 0.2, 0.0), (0, 90, 0))
    body.add(box(w - 0.3, d - 0.3, 0.1), "awning_plum", (0, cy_, h - 0.1), rz, uv=("band", 0.4, 0.9))
    heap(body, rnd, (0, cy_, h - 0.1), 2.5, 1.3, 0.9, 13, 4, seed=4)
    hinge = Vector((0, cy_ + d / 2, h))
    prof = [(-(d / 2) * math.cos(math.radians(t)) - d / 2, 0.95 * math.sin(math.radians(t))) for t in range(0, 181, 30)]
    lid.add(extrude(prof, "x", -w / 2, w / 2), "crate_wood", (0, 0, 0), rz)
    for dx in (-2.1, 0.0, 2.1):
        lid.add(extrude([(y * 1.03, z * 1.12 + 0.02) for y, z in prof], "x", dx - 0.21, dx + 0.21), "charcoal_iron", (0, 0, 0), rz)
    # the lining you see when the lid is thrown open: plum velvet, a brass border and a Curl
    lid.add(box(w - 0.5, d - 0.5, 0.1, 0.03), "awning_plum", (0, -d / 2, -0.05), rz, uv=("band", 0.4, 0.9))
    for sx in (-1, 1):
        lid.add(box(0.1, d - 0.4, 0.07), "old_gold", (sx * (w / 2 - 0.3), -d / 2, -0.1), rz)
    for sy in (0.25, d - 0.25):
        lid.add(box(w - 0.4, 0.1, 0.07), "old_gold", (0, -sy, -0.1), rz)
    lid.add(curl(0.45, 0.36, 0.06, 1.15, 4, 10), "old_gold", (0, -d / 2 - 0.1, -0.12), (90, 0, 0))
    lid.add(curl(0.34, 0.26, 0.05, 1.15, 4, 9), "old_gold", (0, -d / 2 - 0.2, 0.95), (90, 0, 0))
    lid.pose_x(-112)
    # the spill: a cascade over the front-right, loose coins and stacks across the counter
    for i in range(7):
        t = i / 6
        x = rnd.uniform(0.9, 2.4)
        y = cy_ - d / 2 - 0.2 - t * 1.2
        z = max(0.02, (h - 0.2) * (1 - t) ** 1.8)
        place_coin(spill, rnd, (x, y, z), (0, -0.8 * (1 - t), 0.6 + 0.4 * t), full=(i % 3 == 0))
    scatter(spill, rnd, (0.2, -2.7), 3, 3, 1.9, lean=2)
    stack(spill, rnd, (3.9, -0.3, 0), 12, lean=1)
    stack(spill, rnd, (4.35, 0.45, 0), 9)
    stack(spill, rnd, (-3.9, -0.5, 0), 7, lean=-1)
    return {"name": "SHOP_Coin_Vault", "parts": [P("SHOP_Coin_Vault", body), P("SHOP_Coin_Vault_Lid", lid, hinge), P("SHOP_Coin_Vault_Spill", spill)],
            "anchors": {"Mouth": (0, cy_, h + 0.4)}, "meta": {"coins": 8000, "lidKind": "hinge", "lidClosedDeg": 112}}
