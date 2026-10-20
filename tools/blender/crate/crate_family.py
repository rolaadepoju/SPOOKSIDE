"""CRATE FAMILY: the four SPOOKSIDE crate types, Blender-authored reveal props.

Background Blender only (never the user's interactive Blender, never another .blend):

  blender -b --factory-startup --python tools/blender/crate/crate_family.py -- [all|norender]

Design: docs/design/CRATE_FAMILY.md (the catalog is src/shared/UX/CrateTypes.luau). Four crates, each a
real object with its own hinge and its own latch mechanism, on the Crooked Suburb pass-2 atlas
(CS_KitAtlas2, already uploaded) so the only new upload is the meshes:

  CRATE_Curio     the CURIO TRUNK: a collector's chest in teal paint and dark wood, a stepped lid on
                  back hinges, three little drawers, a paper label, and a brass TURN-BUTTON latch
                  that turns a quarter about the forward axis to free the lid.
  CRATE_Monster   the MONSTER TRUNK: a hungry, flared trunk on claw feet with fangs on the lid and the
                  rim, two lamp eyes, little horns, a red mouth lining with a tongue cushion, and an
                  iron SLIDING BOLT that draws sideways out of the lid's loop.
  CRATE_Parcel    the PAPER & INK PARCEL: a kraft-paper box tied with twine, ink postmarks and stamps,
                  a quill under the twine, a hinged box lid, and a WAX-SEALED BAND over the seam that
                  peels away and drops.
  CRATE_Seasonal  the SEASONAL PARCEL: a ribbed pumpkin hatbox on gourd feet with a leaf band, a stem
                  handle on a drum lid, and a crescent HOOK that swings down off the lid's pin.

Not eggs, not slot machines, no sparkle stars. Units: 1 BU = 1 stud, Z up, front = -Y. The importer
maps Blender (x, y, z) to Roblox (-x, z, y). Every sub-part is its own mesh whose ORIGIN is its swing
pivot (`originFromPivot` in the contract).

Writes:
  art/blender/crate/CrateFamily.blend                     (source, LFS)
  art/blender/crate/export/CRATE_<Type>.fbx               (one FBX per crate, material-free)
  assets/crate/crate_family.json                          (THE ASSET CONTRACT the catalog codes against)
  docs/art/crate/family/*.png                             (review renders)
"""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
SHOP_KIT = os.path.join(REPO, "tools", "blender", "store", "shop_kit")
sys.path.insert(0, SHOP_KIT)

import build_shop_kit as BK  # noqa: E402  (realize / spawn / camera / lights / render helpers)
import kit_lib as KL  # noqa: E402
import kit2_common as C  # noqa: E402
from kit_lib import Kit, blob, box, curl, cyl, extrude, lathe, pleat, sphere, tube_path, wobble  # noqa: E402

BLEND = os.path.join(REPO, "art", "blender", "crate", "CrateFamily.blend")
EXPORT_DIR = os.path.join(REPO, "art", "blender", "crate", "export")
RENDER_DIR = os.path.join(REPO, "docs", "art", "crate", "family")
MANIFEST = os.path.join(REPO, "assets", "crate", "crate_family.json")

BUDGET_PER_CRATE = 3200  # each crate is alone on the reveal stage (the wardrobe trunk has 4,000)
PART_BUDGETS = {"body": 2100, "lid": 1000, "latch": 320, "glow": 60, "seamGlow": 160}


def mirror_x(bm):
    for v in bm.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return bm


def mirrored_curl(sign, *args, **kwargs):
    bm = curl(*args, **kwargs)
    return mirror_x(bm) if sign < 0 else bm


def ring_lathe(profile, segments):
    """A closed solid of revolution about Z from a CLOSED (radius, z) loop that never touches the
    axis (a ring): every ring joins the next and the last joins the first, so it stays manifold."""
    bm = bmesh.new()
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * s / segments), r * math.sin(2 * math.pi * s / segments), z)) for s in range(segments)] for r, z in profile]
    for i in range(len(rings)):
        a, b = rings[i], rings[(i + 1) % len(rings)]
        for s in range(segments):
            bm.faces.new((a[s], a[(s + 1) % segments], b[(s + 1) % segments], b[s]))
    return bm


def ring_strip(r_out, width, height, segments=20):
    """A closed flat ring (a postmark, a seam light round a round lid): an annulus, `height` thick."""
    r_in = r_out - width
    return ring_lathe([(r_in, -height / 2), (r_out, -height / 2), (r_out, height / 2), (r_in, height / 2)], segments)


def tube_ring(r_out, r_in, z0, z1, segments=20):
    """A closed thick-walled tube about Z (a band, a lid skirt)."""
    return ring_lathe([(r_in, z0), (r_out, z0), (r_out, z1), (r_in, z1)], segments)


def staple(a, swatch, bolt, plate_y, width=0.16, gap=0.17):
    """An iron staple a bolt passes through: a back plate at `plate_y`, two arms reaching forward past
    the bolt (at `bolt`, a Vector), and a front bar closing the loop."""
    x, y, z = bolt
    depth = plate_y - y
    a.add(box(width, 0.08, 2 * gap + 0.16), swatch, (x, plate_y, z), uv=("band", 0.3, 0.8))
    for sz in (-1, 1):
        a.add(box(width, depth + 0.2, 0.07), swatch, (x, y + depth / 2 - 0.1, z + sz * gap), uv=("band", 0.3, 0.8))
    a.add(box(width, 0.07, 2 * gap + 0.07), swatch, (x, y - 0.2, z), uv=("band", 0.3, 0.8))


def part(name, asset, offset=(0, 0, 0)):
    return {"name": name, "asset": asset, "offset": tuple(offset), "local": True}


def glow_plate(name, w, d, at):
    a = Kit(name, PART_BUDGETS["glow"])
    a.add(box(w, d, 0.02), "candle_glow", (0, 0, 0))
    return part(name, a, at)


# ================================================================================================
# CURIO TRUNK
# ================================================================================================

CU = {"W": 6.4, "D": 3.8, "Z0": 0.55, "H": 2.5}
CU["TOP"] = CU["Z0"] + CU["H"]
CU["FRONT"] = -CU["D"] / 2
CU["HINGE"] = Vector((0.0, CU["D"] / 2 + 0.04, CU["TOP"]))
CU["LATCH"] = Vector((0.0, CU["FRONT"] - 0.2, CU["TOP"] - 0.32))
CU_OPEN = 100
CU_TURN = 90  # the turn-button's quarter turn about the forward axis


def curio_body():
    W, D, Z0, H, TOP, FRONT = CU["W"], CU["D"], CU["Z0"], CU["H"], CU["TOP"], CU["FRONT"]
    a = Kit("CRATE_Curio", PART_BUDGETS["body"])
    post = 0.36
    # painted panels between dark posts, each a hair off true
    a.add(box(W - 2 * post + 0.04, 0.16, H - 0.12, 0.02), "sign_teal", (0, FRONT + 0.08, Z0 + H / 2), uv=("band", 0.35, 0.85))
    a.add(box(W - 2 * post + 0.04, 0.16, H - 0.12, 0.02), "teal_plaster", (0, D / 2 - 0.08, Z0 + H / 2), uv=("band", 0.35, 0.85))
    for sx in (-1, 1):
        a.add(box(0.16, D - 2 * post + 0.04, H - 0.12, 0.02), "sign_teal", (sx * (W / 2 - 0.08), 0, Z0 + H / 2), uv=("band", 0.35, 0.85))
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(box(post, post, H + 0.04, 0.04), "dark_wood", (sx * (W / 2 - post / 2), sy * (D / 2 - post / 2), Z0 + H / 2), uv=("band", 0.3, 0.8))
    # plinth and rim
    a.add(box(W + 0.22, D + 0.22, 0.3, 0.05), "dark_wood", (0, 0, Z0 + 0.15), uv=("band", 0.3, 0.8))
    a.add(box(W + 0.08, 0.3, 0.2, 0.03), "dark_wood", (0, FRONT + 0.12, TOP - 0.1), uv=("band", 0.3, 0.8))
    a.add(box(W + 0.08, 0.3, 0.2, 0.03), "dark_wood", (0, D / 2 - 0.12, TOP - 0.1), uv=("band", 0.3, 0.8))
    for sx in (-1, 1):
        a.add(box(0.3, D - 0.5, 0.2, 0.03), "dark_wood", (sx * (W / 2 - 0.12), 0, TOP - 0.1), uv=("band", 0.3, 0.8))
    # the lining: plum floor and walls
    a.add(box(W - 0.6, D - 0.6, 0.1), "fabric_plum", (0, 0, Z0 + 0.55), uv=("band", 0.4, 0.95))
    a.add(box(W - 0.62, 0.05, H - 0.75), "fabric_plum", (0, FRONT + 0.2, Z0 + 0.55 + (H - 0.75) / 2), uv=("band", 0.3, 0.8))
    a.add(box(W - 0.62, 0.05, H - 0.75), "fabric_plum", (0, D / 2 - 0.2, Z0 + 0.55 + (H - 0.75) / 2), uv=("band", 0.3, 0.8))
    for sx in (-1, 1):
        a.add(box(0.05, D - 0.62, H - 0.75), "fabric_plum", (sx * (W / 2 - 0.2), 0, Z0 + 0.55 + (H - 0.75) / 2), uv=("band", 0.3, 0.8))
    # three little drawers along the bottom of the front, gold knobs
    for i, x in enumerate((-2.0, 0.0, 2.0)):
        a.add(box(1.74, 0.12, 0.62, 0.03), "teal_trim", (x, FRONT - 0.04, Z0 + 0.68 + 0.02 * (i - 1)), uv=("band", 0.4, 0.9))
        a.add(sphere(0.1, 6, 4), "old_gold", (x, FRONT - 0.15, Z0 + 0.68), uv=("band", 0.5, 0.95))
    a.add(box(W - 0.6, 0.1, 0.07), "dark_wood", (0, FRONT - 0.03, Z0 + 1.04), uv=("band", 0.3, 0.8))
    # the paper label in a gold frame (the collector's catalogue number)
    a.add(box(1.7, 0.08, 0.72, 0.02), "old_gold", (-1.75, FRONT - 0.03, Z0 + 1.62), uv=("band", 0.4, 0.9))
    a.add(box(1.5, 0.1, 0.54), "paper_cream", (-1.75, FRONT - 0.05, Z0 + 1.62), uv=("band", 0.6, 0.95))
    for k in range(3):
        a.add(box(1.1 - 0.25 * k, 0.11, 0.05), "ink_shingle", (-1.82 + 0.1 * k, FRONT - 0.06, Z0 + 1.76 - 0.14 * k), uv=("band", 0.2, 0.4))
    # a pinned moth specimen card on the right (a Curl for wings)
    a.add(box(1.3, 0.08, 0.9, 0.02), "dark_wood", (1.75, FRONT - 0.03, Z0 + 1.64), uv=("band", 0.3, 0.8))
    a.add(box(1.12, 0.09, 0.72), "aged_cream", (1.75, FRONT - 0.05, Z0 + 1.64), uv=("band", 0.5, 0.9))
    for sx in (-1, 1):
        a.add(mirrored_curl(sx, 0.08, 0.2, 0.05, 1.0, 3, 6), "rose_siding", (1.75 + sx * 0.06, FRONT - 0.1, Z0 + 1.5), (0, 0, 0), uv="face")
    a.add(box(0.06, 0.06, 0.34), "charcoal_iron", (1.75, FRONT - 0.12, Z0 + 1.66), uv=("band", 0.3, 0.6))
    # gold corner brackets (L plates top and bottom on the front corners)
    for sx in (-1, 1):
        for z, s in ((Z0 + 0.4, 1), (TOP - 0.32, -1)):
            a.add(box(0.7, 0.07, 0.14), "old_gold", (sx * (W / 2 - 0.3), FRONT - 0.04, z), uv=("band", 0.4, 0.95))
            a.add(box(0.14, 0.07, 0.6), "old_gold", (sx * (W / 2 - 0.02), FRONT - 0.04, z + s * 0.23), uv=("band", 0.4, 0.95))
    # the turn-button's escutcheon: a gold plate the latch turns on, and the keeper notch
    a.add(box(0.86, 0.07, 0.6, 0.02), "old_gold", (0, FRONT - 0.04, CU["LATCH"].z - 0.04), uv=("band", 0.4, 0.95))
    a.add(cyl(0.12, 0.12, 0.08, 6), "charcoal_iron", (0, FRONT - 0.1, CU["LATCH"].z), (90, 0, 0), uv=("band", 0.3, 0.7))
    # side carrying handles: an iron loop on two gold plates
    for sx in (-1, 1):
        pts = [(sx * (W / 2 + 0.05), 0.7 * math.cos(math.radians(t)), TOP - 0.7 - 0.38 * math.sin(math.radians(t))) for t in range(0, 181, 30)]
        a.add(tube_path(pts, 0.06, 5), "charcoal_iron", uv=("band", 0.3, 0.8))
        for sy in (-1, 1):
            a.add(box(0.06, 0.3, 0.3), "old_gold", (sx * (W / 2 + 0.01), sy * 0.7, TOP - 0.7), uv=("band", 0.4, 0.9))
    # back hinge leaves
    for sx in (-1, 1):
        a.add(box(0.7, 0.07, 0.36), "old_gold", (sx * 1.8, D / 2 + 0.04, TOP - 0.24), uv=("band", 0.4, 0.95))
    # turned bun feet
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(lathe([(0, 0), (0.24, 0.0), (0.33, 0.16), (0.3, 0.32), (0.2, 0.44), (0.26, 0.56), (0, 0.56)], 8), "dark_wood", (sx * (W / 2 - 0.25), sy * (D / 2 - 0.25), 0.0), uv=("band", 0.3, 0.8))
    wobble(a.bm, 0.025, 11, (1.0, 1.0, 0.5))
    return part("CRATE_Curio", a)


def curio_lid():
    W, D = CU["W"], CU["D"]
    a = Kit("CRATE_Curio_Lid", PART_BUDGETS["lid"])
    cy = -D / 2 - 0.04  # the lid's centre from the hinge
    a.add(box(W + 0.2, D + 0.2, 0.28, 0.04), "dark_wood", (0, cy, 0.14), uv=("band", 0.3, 0.8))
    a.add(box(W - 0.5, D - 0.5, 0.2, 0.04), "sign_teal", (0, cy, 0.38), uv=("band", 0.35, 0.85))
    a.add(box(W - 1.5, D - 1.6, 0.18, 0.03), "dark_wood", (0, cy, 0.56), uv=("band", 0.3, 0.8))
    a.add(box(W - 2.2, D - 2.3, 0.12, 0.02), "teal_trim", (0, cy, 0.7), uv=("band", 0.4, 0.9))
    # gold rail round the raised panel
    for sy in (-1, 1):
        a.add(box(W - 0.44, 0.07, 0.07), "old_gold", (0, cy + sy * (D / 2 - 0.22), 0.5), uv=("band", 0.4, 0.95))
    for sx in (-1, 1):
        a.add(box(0.07, D - 0.44, 0.07), "old_gold", (sx * (W / 2 - 0.22), cy, 0.5), uv=("band", 0.4, 0.95))
    # gold corner caps
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(box(0.42, 0.42, 0.34, 0.04), "old_gold", (sx * (W / 2 - 0.1), cy + sy * (D / 2 - 0.1), 0.13), uv=("band", 0.4, 0.95))
    # a carrying handle on top and a carved Curl pair on the front edge
    pts = [(0.62 * math.cos(math.radians(t)), cy, 0.78 + 0.3 * math.sin(math.radians(t))) for t in range(0, 181, 30)]
    a.add(tube_path(pts, 0.06, 5), "old_gold", uv=("band", 0.4, 0.95))
    for sx in (-1, 1):
        a.add(mirrored_curl(sx, 0.05, 0.16, 0.045, 1.1, 3, 7), "old_gold", (sx * 0.8, -D - 0.16, 0.06), (0, 0, 0), uv="face")
    # the lining under
    a.add(box(W - 0.5, D - 0.5, 0.05), "fabric_plum", (0, cy, -0.02), uv=("band", 0.4, 0.95))
    # hinge knuckles
    for x in (-1.8, 1.8):
        a.add(cyl(0.13, 0.13, 0.7, 6), "old_gold", (x, 0.02, 0.0), (0, 90, 0), uv=("band", 0.4, 0.9))
    wobble(a.bm, 0.02, 12, (1.0, 1.0, 0.4))
    return part("CRATE_Curio_Lid", a, CU["HINGE"])


def curio_latch():
    """The brass turn-button: a bar on a rosette that turns a quarter about the forward axis. Closed
    it stands upright and its top reaches over the lid's front edge; turned, it lies flat under it."""
    a = Kit("CRATE_Curio_Latch", PART_BUDGETS["latch"])
    a.add(box(0.24, 0.1, 0.84, 0.03), "old_gold", (0, 0, 0.22), uv=("band", 0.4, 0.95))
    a.add(cyl(0.22, 0.2, 0.08, 10), "old_gold", (0, -0.06, 0), (90, 0, 0), uv=("band", 0.5, 0.95))
    a.add(cyl(0.08, 0.08, 0.12, 6), "charcoal_iron", (0, -0.1, 0), (90, 0, 0), uv=("band", 0.3, 0.7))
    a.add(extrude([(0.0, 0.62), (0.16, 0.74), (0.0, 0.86), (-0.16, 0.74)], "y", -0.08, 0.04), "old_gold", (0, 0, 0), uv=("band", 0.5, 0.95))
    return part("CRATE_Curio_Latch", a, CU["LATCH"])


def curio_seam():
    W, D, FRONT, TOP = CU["W"], CU["D"], CU["FRONT"], CU["TOP"]
    a = Kit("CRATE_Curio_SeamGlow", PART_BUDGETS["seamGlow"])
    a.add(box(W - 0.6, 0.06, 0.06), "candle_glow", (0, FRONT, TOP + 0.01))
    for sx in (-1, 1):
        a.add(box(0.06, D - 0.5, 0.06), "candle_glow", (sx * (W / 2), 0, TOP + 0.01))
    return part("CRATE_Curio_SeamGlow", a)


def curio():
    TOP, FRONT = CU["TOP"], CU["FRONT"]
    glow_at = Vector((0, 0, TOP - 0.3))
    parts = [
        curio_body(),
        curio_lid(),
        curio_latch(),
        glow_plate("CRATE_Curio_Glow", CU["W"] - 0.9, CU["D"] - 0.9, glow_at),
        curio_seam(),
    ]
    return {
        "name": "CRATE_Curio",
        "key": "curio",
        "title": "THE CURIO TRUNK",
        "role": "a collector's chest: teal panels in dark posts, gold brackets, three drawers, a catalogue label and a pinned moth card, a stepped lid with a handle on back hinges, a brass turn-button latch, turned bun feet",
        "parts": parts,
        "anchors": {
            "ItemAnchor": (0.0, -0.3, TOP + 2.2),
            "GlowCentre": tuple(glow_at),
            "LidHinge": tuple(CU["HINGE"]),
            "LatchPivot": tuple(CU["LATCH"]),
            "FloorFront": (0.0, FRONT - 1.4, 0.0),
        },
        "lidOpenDeg": CU_OPEN,
        "latch": {"style": "turn", "axis": "z", "degrees": CU_TURN, "note": "turn the latch about its own local Z (Roblox, the forward axis) by +degrees: the bar lies flat under the lid edge"},
        "open_pose": lambda made: rot_local(made["CRATE_Curio_Latch"], (0, CU_TURN, 0)),
        "lights": {"glow": TOP + 1.0},
    }


# ================================================================================================
# MONSTER TRUNK
# ================================================================================================

MO = {"W": 6.6, "D": 4.2, "Z0": 0.62, "H": 2.6, "FLARE": 0.08}
MO["TOP"] = MO["Z0"] + MO["H"]
MO["FRONT"] = -MO["D"] / 2
MO["WT"] = MO["W"] * (1 + MO["FLARE"])  # the flared width at the rim
MO["DT"] = MO["D"] * (1 + 0.6 * MO["FLARE"])  # the flared depth at the rim
MO["HINGE"] = Vector((0.0, MO["DT"] / 2 + 0.06, MO["TOP"]))
MO["DL"] = MO["DT"] + 0.12  # the lid's depth (it overhangs the flared front a little)
MO["LATCH"] = Vector((0.35, -MO["DT"] / 2 - 0.42, MO["TOP"] - 0.3))
MO_OPEN = 118
MO_SLIDE = 1.45  # the bolt draws this far along Blender +X (Roblox -X)
MO_RISE = 1.25


def flare(a, z0, z1, amount):
    """The hungry flare: the walls widen toward the rim (a mouth that wants to open)."""
    for v in a.bm.verts:
        t = min(max((v.co.z - z0) / (z1 - z0), 0.0), 1.0)
        v.co.x *= 1 + amount * t
        v.co.y *= 1 + amount * 0.6 * t


def front_at(z):
    """The flared front face's y at height z."""
    t = min(max((z - MO["Z0"]) / MO["H"], 0.0), 1.0)
    return MO["FRONT"] * (1 + 0.6 * MO["FLARE"] * t)


def fang(w, h, depth, down):
    poly = [(-w / 2, 0.0), (w / 2, 0.0), (w * 0.08, -h if down else h)]
    return extrude(poly, "y", -depth / 2, depth / 2)


def monster_body():
    W, D, Z0, H, TOP, FRONT = MO["W"], MO["D"], MO["Z0"], MO["H"], MO["TOP"], MO["FRONT"]
    a = Kit("CRATE_Monster", PART_BUDGETS["body"])
    planks = ["violet_siding", "plum_siding", "violet_siding"]
    ph = H / 3
    for i in range(3):
        zc = Z0 + ph * (i + 0.5)
        a.add(box(W - 0.5, 0.2, ph - 0.04, 0.02), planks[i], (0.04 * (i - 1), FRONT + 0.1, zc), (0, 0, 0.6 * (i - 1)), uv=("band", 0.3, 0.9))
        a.add(box(W - 0.5, 0.2, ph - 0.04), planks[(i + 1) % 3], (0, D / 2 - 0.1, zc), uv=("band", 0.3, 0.9))
        for sx in (-1, 1):
            a.add(box(0.2, D - 0.4, ph - 0.04), planks[(i + 2) % 3], (sx * (W / 2 - 0.1), 0, zc), uv=("band", 0.3, 0.9))
    # the mouth: a red lining and a tongue cushion lolling inside
    a.add(box(W - 0.6, D - 0.6, 0.12), "door_plum", (0, 0, Z0 + 0.5), uv=("band", 0.3, 0.9))
    a.add(box(W - 0.62, 0.05, H - 0.7), "door_plum", (0, FRONT + 0.22, Z0 + 0.5 + (H - 0.7) / 2), uv=("band", 0.3, 0.8))
    a.add(box(W - 0.62, 0.05, H - 0.7), "door_plum", (0, D / 2 - 0.22, Z0 + 0.5 + (H - 0.7) / 2), uv=("band", 0.3, 0.8))
    for sx in (-1, 1):
        a.add(box(0.05, D - 0.62, H - 0.7), "door_plum", (sx * (W / 2 - 0.22), 0, Z0 + 0.5 + (H - 0.7) / 2), uv=("band", 0.3, 0.8))
    a.add(blob(1.0, 2, (1.9, 1.15, 0.32), 0.08, 5), "rose_siding", (0.2, 0.25, Z0 + 0.72), uv=("band", 0.4, 0.9))
    # heavy iron: corner posts, two front straps with bone studs, a low band, the rim
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(box(0.44, 0.44, H + 0.04, 0.05), "charcoal_iron", (sx * (W / 2 - 0.12), sy * (D / 2 - 0.12), Z0 + H / 2), uv=("band", 0.25, 0.8))
    for sx in (-1, 1):
        a.add(box(0.5, 0.09, H - 0.1), "charcoal_iron", (sx * 1.65, FRONT - 0.045, Z0 + H / 2), uv=("band", 0.3, 0.85))
        for k in range(3):
            a.add(cyl(0.09, 0.05, 0.12, 5), "bone_white", (sx * 1.65, FRONT - 0.12, Z0 + 0.45 + k * 0.8), (90, 0, 0), uv=("band", 0.5, 0.9))
    a.add(box(W - 0.8, 0.08, 0.28), "charcoal_iron", (0, FRONT - 0.04, Z0 + 0.5), uv=("band", 0.3, 0.85))
    a.add(box(W + 0.06, 0.3, 0.2, 0.03), "charcoal_iron", (0, FRONT + 0.12, TOP - 0.1), uv=("band", 0.3, 0.8))
    a.add(box(W + 0.06, 0.3, 0.2, 0.03), "charcoal_iron", (0, D / 2 - 0.12, TOP - 0.1), uv=("band", 0.3, 0.8))
    for sx in (-1, 1):
        a.add(box(0.3, D - 0.5, 0.2, 0.03), "charcoal_iron", (sx * (W / 2 - 0.12), 0, TOP - 0.1), uv=("band", 0.3, 0.8))
    # the lower jaw: teeth up from the inner rim (hidden by the lid's lip until it opens)
    for k in range(9):
        x = -2.6 + k * 0.65
        if abs(x) < 0.3:
            continue
        a.add(fang(0.34, 0.34 + 0.06 * (k % 2), 0.12, False), "bone_white", (x, FRONT + 0.16, TOP - 0.02), uv=("band", 0.6, 0.95))
    flare(a, Z0, TOP, MO["FLARE"])
    # after the flare: the bolt's two keepers (the bolt stays in them when it draws) and the hinges
    bolt = MO["LATCH"]
    for x in (0.95, 1.4):
        staple(a, "charcoal_iron", Vector((x, bolt.y, bolt.z)), front_at(bolt.z) - 0.04)
    for sx in (-1, 1):
        a.add(box(0.8, 0.34, 0.12), "charcoal_iron", (sx * 1.9, MO["DT"] / 2 + 0.05, TOP - 0.45), uv=("band", 0.3, 0.8))
    # claw feet: a knuckle and three bone claws reaching out
    for sx in (-1, 1):
        for sy in (-1, 1):
            fx, fy = sx * (W / 2 - 0.15), sy * (D / 2 - 0.15)
            a.add(blob(0.36, 1, (1.0, 1.0, 0.9), 0.1, 3 + sx + 2 * sy), "charcoal_iron", (fx, fy, Z0 * 0.55), uv=("band", 0.25, 0.7))
            for k, ang in enumerate((-32, 0, 32)):
                d = Vector((math.sin(math.radians(ang)) * 0.9 + sx * 0.2, -0.9 if sy < 0 else 0.9, 0)).normalized()
                tip = Vector((fx, fy, 0.06)) + d * 0.8
                a.add(tube_path([(fx, fy, 0.3), (fx + d.x * 0.4, fy + d.y * 0.4, 0.2), tuple(tip)], 0.09 - 0.015 * abs(k - 1), 4), "bone_white", uv=("band", 0.5, 0.9))
    wobble(a.bm, 0.025, 21, (1.0, 1.0, 0.6))
    return part("CRATE_Monster", a)


def monster_profile(scale=1.0, n=8):
    DL = MO["DL"]
    pts = []
    for k in range(n + 1):
        t = math.radians(180.0 * k / n)
        y = -(DL / 2) * math.cos(t) - DL / 2
        z = MO_RISE * math.sin(t) ** 0.8
        pts.append((-DL / 2 + (y + DL / 2) * scale, z * scale))
    return pts


def monster_lid():
    W, DL = MO["WT"], MO["DL"]
    a = Kit("CRATE_Monster_Lid", PART_BUDGETS["lid"])
    a.add(extrude(monster_profile(), "x", -W / 2 + 0.05, W / 2 - 0.05), "violet_siding", (0, 0, 0), uv=("band", 0.15, 0.7))
    a.add(box(W - 0.5, DL - 0.5, 0.08), "door_plum", (0, -DL / 2, -0.02), uv=("band", 0.3, 0.9))
    for x in (-2.4, 0.0, 2.4):
        a.add(extrude(monster_profile(1.05), "x", x - 0.24, x + 0.24), "charcoal_iron", (0, 0, 0), uv=("band", 0.3, 0.85))
    for sx in (-1, 1):
        a.add(extrude(monster_profile(1.07), "x", sx * (W / 2 - 0.1) - 0.11, sx * (W / 2 - 0.1) + 0.11), "charcoal_iron", (0, 0, 0), uv=("band", 0.3, 0.85))
    # the front lip and its fangs, hanging just in front of the flared body
    a.add(box(W - 0.1, 0.22, 0.34, 0.03), "charcoal_iron", (0, -DL - 0.06, -0.08), uv=("band", 0.3, 0.8))
    for k in range(10):
        x = -2.9 + k * 0.645
        if abs(x - (MO["LATCH"].x - 0.65)) < 0.3:
            continue
        a.add(fang(0.36, 0.42 + 0.1 * ((k * 7) % 3 == 0), 0.12, True), "bone_white", (x, -DL - 0.12, -0.24), uv=("band", 0.6, 0.95))
    # two lamp eyes under heavy brows on the lid's face
    for sx in (-1, 1):
        eye = [(sx * 0.0, 0.0), (sx * 0.42, 0.14), (sx * 0.62, 0.02), (sx * 0.4, -0.16)]
        a.add(extrude(eye, "y", -0.06, 0.06), "candle_glow", (sx * 0.95, -DL + 0.05, 0.42), (-28, 0, 0), uv=("band", 0.7, 0.95))
        a.add(box(0.9, 0.16, 0.14, 0.03), "charcoal_iron", (sx * 1.25, -DL + 0.12, 0.66), (-28, 0, sx * 14), uv=("band", 0.3, 0.8))
    # little curled horns at the back corners
    for sx in (-1, 1):
        a.add(mirrored_curl(sx, 0.36, 0.22, 0.12, 0.85, 5, 8), "bone_white", (sx * (W / 2 - 0.6), -0.9, MO_RISE * 0.82), (0, 0, 0), uv=("band", 0.5, 0.9))
    # the bolt's loop on the lid (the bolt passes through it when shut)
    hinge = MO["HINGE"]
    bolt = MO["LATCH"] - hinge + Vector((-0.65, 0, 0))
    staple(a, "charcoal_iron", bolt, -DL - 0.18)
    # hinge knuckles
    for x in (-1.9, 1.9):
        a.add(cyl(0.22, 0.22, 0.8, 6), "charcoal_iron", (x, 0.04, 0.0), (0, 90, 0), uv=("band", 0.3, 0.8))
    wobble(a.bm, 0.025, 22, (1.0, 1.0, 0.5))
    return part("CRATE_Monster_Lid", a, MO["HINGE"])


def monster_latch():
    """The iron sliding bolt: a round bar with a bone knob that draws sideways out of the lid's loop
    (it stays in the body's two keepers)."""
    a = Kit("CRATE_Monster_Latch", PART_BUDGETS["latch"])
    a.add(cyl(0.11, 0.11, 2.1, 8), "charcoal_iron", (0.15, 0, 0), (0, 90, 0), uv=("band", 0.3, 0.85))
    a.add(sphere(0.2, 8, 5), "bone_white", (1.42, 0, 0), uv=("band", 0.6, 0.95))
    a.add(box(0.1, 0.1, 0.42), "charcoal_iron", (1.26, 0, 0.18), uv=("band", 0.3, 0.8))
    a.add(cyl(0.14, 0.14, 0.12, 6), "charcoal_iron", (-0.88, 0, 0), (0, 90, 0), uv=("band", 0.3, 0.8))
    return part("CRATE_Monster_Latch", a, MO["LATCH"])


def monster_seam():
    W, DT, TOP = MO["WT"], MO["DT"], MO["TOP"]
    a = Kit("CRATE_Monster_SeamGlow", PART_BUDGETS["seamGlow"])
    a.add(box(W - 0.6, 0.06, 0.06), "candle_glow", (0, -DT / 2 - 0.02, TOP + 0.01))
    for sx in (-1, 1):
        a.add(box(0.06, DT - 0.5, 0.06), "candle_glow", (sx * (W / 2 - 0.02), 0, TOP + 0.01))
    return part("CRATE_Monster_SeamGlow", a)


def monster():
    TOP, FRONT = MO["TOP"], MO["FRONT"]
    glow_at = Vector((0, 0, TOP - 0.34))
    parts = [
        monster_body(),
        monster_lid(),
        monster_latch(),
        glow_plate("CRATE_Monster_Glow", MO["W"] - 0.9, MO["D"] - 0.9, glow_at),
        monster_seam(),
    ]
    return {
        "name": "CRATE_Monster",
        "key": "monster",
        "title": "THE MONSTER TRUNK",
        "role": "a hungry flared trunk: violet planks in heavy iron, bone studs, claw feet, a humped lid with fangs, lamp eyes and curled horns, a lower jaw of teeth on the rim, a red mouth lining with a tongue cushion, an iron sliding bolt",
        "parts": parts,
        "anchors": {
            "ItemAnchor": (0.0, -0.3, TOP + 2.2),
            "GlowCentre": tuple(glow_at),
            "LidHinge": tuple(MO["HINGE"]),
            "LatchPivot": tuple(MO["LATCH"]),
            "FloorFront": (0.0, FRONT - 1.5, 0.0),
        },
        "lidOpenDeg": MO_OPEN,
        "latch": {"style": "slide", "axis": "x", "studs": -MO_SLIDE, "note": "move the latch along its own local X (Roblox) by `studs`: the bolt leaves the lid's loop and stays in the body's keepers"},
        "open_pose": lambda made: move_local(made["CRATE_Monster_Latch"], (MO_SLIDE, 0, 0)),
        "lights": {"glow": TOP + 1.0},
    }


# ================================================================================================
# PAPER & INK PARCEL
# ================================================================================================

PA = {"W": 6.0, "D": 4.0, "Z0": 0.0, "H": 2.7}
PA["TOP"] = PA["Z0"] + PA["H"]
PA["FRONT"] = -PA["D"] / 2
PA["HINGE"] = Vector((0.0, PA["D"] / 2 + 0.14, PA["TOP"] + 0.2))
PA["LATCH"] = Vector((0.0, PA["FRONT"] - 0.17, PA["TOP"] + 0.2))
PA_OPEN = 96
PA_PEEL = 118


def parcel_body():
    W, D, Z0, H, TOP, FRONT = PA["W"], PA["D"], PA["Z0"], PA["H"], PA["TOP"], PA["FRONT"]
    a = Kit("CRATE_Parcel", PART_BUDGETS["body"])
    t = 0.14  # card wall
    # the kraft-paper walls and floor
    a.add(box(W, t, H, 0.02), "burlap", (0, FRONT + t / 2, Z0 + H / 2), uv=("band", 0.4, 0.8))
    a.add(box(W, t, H, 0.02), "burlap", (0, D / 2 - t / 2, Z0 + H / 2), uv=("band", 0.4, 0.8))
    for sx in (-1, 1):
        a.add(box(t, D - 2 * t, H, 0.02), "burlap", (sx * (W / 2 - t / 2), 0, Z0 + H / 2), uv=("band", 0.4, 0.8))
    a.add(box(W - 0.1, D - 0.1, 0.16), "burlap", (0, 0, Z0 + 0.08), uv=("band", 0.3, 0.6))
    # inside: cream tissue lining
    a.add(box(W - 0.4, D - 0.4, 0.08), "paper_cream", (0, 0, Z0 + 0.24), uv=("band", 0.5, 0.9))
    a.add(blob(0.9, 1, (2.4, 1.6, 0.22), 0.14, 9), "paper_cream", (0.3, -0.2, Z0 + 0.34), uv=("band", 0.5, 0.95))
    # the folded wrapping on the side ends: two triangular flaps per side
    for sx in (-1, 1):
        for sz, z in ((1, Z0 + 0.1), (-1, TOP - 0.1)):
            tri = [(-D / 2 + 0.05, 0.0), (D / 2 - 0.05, 0.0), (0.0, sz * H * 0.42)]
            a.add(extrude(tri, "x", -0.025, 0.025), "canvas_cream", (sx * (W / 2 + 0.03), 0, z), uv=("band", 0.4, 0.8))
    # twine round the body: two uprights on the front and back, one band round the middle
    for x in (-1.5, 1.5):
        for y in (FRONT - 0.03, D / 2 + 0.03):
            a.add(box(0.09, 0.06, H - 0.1), "hay_straw", (x, y, Z0 + H / 2 - 0.05), uv=("band", 0.5, 0.9))
    a.add(box(W + 0.06, 0.06, 0.09), "hay_straw", (0, FRONT - 0.04, Z0 + 1.1), uv=("band", 0.5, 0.9))
    a.add(box(W + 0.06, 0.06, 0.09), "hay_straw", (0, D / 2 + 0.04, Z0 + 1.1), uv=("band", 0.5, 0.9))
    for sx in (-1, 1):
        a.add(box(0.06, D + 0.06, 0.09), "hay_straw", (sx * (W / 2 + 0.06), 0, Z0 + 1.1), uv=("band", 0.5, 0.9))
    # the shipping label and ink: a cream label with ruled ink lines, a postmark ring, a stamp
    a.add(box(1.9, 0.06, 1.0, 0.02), "paper_cream", (-0.0, FRONT - 0.06, Z0 + 1.75), (0, 0, -2), uv=("band", 0.6, 0.95))
    for k in range(3):
        a.add(box(1.4 - 0.3 * k, 0.07, 0.06), "ink_shingle", (-0.1 + 0.1 * k, FRONT - 0.08, Z0 + 1.95 - 0.2 * k), (0, 0, -2), uv=("band", 0.2, 0.4))
    a.add(ring_strip(0.48, 0.07, 0.05, 14), "ink_shingle", (-2.1, FRONT - 0.07, Z0 + 0.62), (90, 0, 0), uv=("band", 0.2, 0.4))
    for k in range(3):
        a.add(box(0.8, 0.06, 0.05), "ink_shingle", (-2.1 + 0.15, FRONT - 0.075, Z0 + 0.5 + 0.12 * k), (0, 4, 0), uv=("band", 0.2, 0.4))
    a.add(box(0.72, 0.05, 0.86, 0.01), "paper_cream", (2.15, FRONT - 0.05, Z0 + 1.85), (0, -5, 0), uv=("band", 0.6, 0.95))
    a.add(box(0.56, 0.06, 0.7), "rose_siding", (2.15, FRONT - 0.06, Z0 + 1.85), (0, -5, 0), uv=("band", 0.4, 0.8))
    a.add(curl(0.12, 0.14, 0.04, 1.0, 3, 6), "paper_cream", (2.08, FRONT - 0.1, Z0 + 1.62), (0, -5, 0), uv="face")
    # a FRAGILE-ish ink bar on the side (no words: shapes only)
    for sx in (-1, 1):
        a.add(box(0.07, 1.8, 0.28), "ink_shingle", (sx * (W / 2 + 0.01), -0.3, Z0 + 0.55), uv=("band", 0.2, 0.4))
    # the paper-tape hinge at the back
    a.add(box(W - 1.2, 0.05, 0.5), "canvas_cream", (0, D / 2 + 0.04, TOP - 0.15), uv=("band", 0.5, 0.9))
    wobble(a.bm, 0.03, 31, (1.0, 1.0, 0.4))
    return part("CRATE_Parcel", a)


def parcel_lid():
    W, D = PA["W"], PA["D"]
    a = Kit("CRATE_Parcel_Lid", PART_BUDGETS["lid"])
    cy = -(D / 2 + 0.14)  # the lid's centre from the hinge (the hinge is the top back edge)
    wl, dl = W + 0.28, D + 0.28
    a.add(box(wl, dl, 0.2, 0.03), "burlap", (0, cy, -0.1), uv=("band", 0.45, 0.85))
    a.add(box(wl, 0.12, 0.42, 0.02), "burlap", (0, cy - dl / 2 + 0.06, -0.36), uv=("band", 0.4, 0.8))
    for sx in (-1, 1):
        a.add(box(0.12, dl - 0.5, 0.42, 0.02), "burlap", (sx * (wl / 2 - 0.06), cy - 0.25, -0.36), uv=("band", 0.4, 0.8))
    # tissue under the lid
    a.add(box(W - 0.3, D - 0.3, 0.05), "paper_cream", (0, cy, -0.22), uv=("band", 0.5, 0.9))
    # twine crossed on the lid, a bow at the cross
    a.add(box(0.09, dl + 0.04, 0.06), "hay_straw", (1.5, cy, 0.02), uv=("band", 0.5, 0.9))
    a.add(box(0.09, dl + 0.04, 0.06), "hay_straw", (-1.5, cy, 0.02), uv=("band", 0.5, 0.9))
    a.add(box(wl + 0.04, 0.09, 0.06), "hay_straw", (0, cy + 0.4, 0.02), uv=("band", 0.5, 0.9))
    for sx in (-1, 1):
        loop = [(1.5 + sx * (0.06 + 0.34 * math.sin(math.radians(k * 22.5))), cy + 0.4 + 0.18 * math.sin(math.radians(k * 45)), 0.08 + 0.1 * math.sin(math.radians(k * 22.5))) for k in range(9)]
        a.add(tube_path(loop, 0.045, 4), "hay_straw", uv=("band", 0.5, 0.9))
    a.add(sphere(0.1, 6, 4), "hay_dark", (1.5, cy + 0.4, 0.08), uv=("band", 0.4, 0.8))
    # the quill tucked under the twine: a cream vane and an ink nib
    vane = [(0.0, 0.0), (0.5, 0.22), (1.6, 0.26), (2.4, 0.08), (2.5, 0.0), (1.6, -0.14), (0.5, -0.12)]
    a.add(extrude(vane, "z", -0.025, 0.025), "bone_white", (-2.4, cy - 0.2, 0.06), (0, 0, 24), uv=("band", 0.6, 0.95))
    a.add(cyl(0.035, 0.02, 1.0, 5), "plum_bark", (-1.15, cy + 0.33, 0.06), (0, 90, 24), uv=("band", 0.3, 0.6))
    a.add(cyl(0.05, 0.005, 0.32, 4), "ink_shingle", (-2.55, cy - 0.27, 0.06), (0, -90, 24), uv=("band", 0.2, 0.4))
    # an ink blot and a small postmark on the lid
    a.add(blob(0.28, 1, (1.3, 1.0, 0.08), 0.3, 4), "ink_shingle", (-1.9, cy + 1.05, 0.01), uv=("band", 0.2, 0.4))
    a.add(ring_strip(0.36, 0.06, 0.04, 12), "ink_shingle", (2.25, cy - 0.95, 0.005), uv=("band", 0.2, 0.4))
    wobble(a.bm, 0.025, 32, (1.0, 1.0, 0.3))
    return part("CRATE_Parcel_Lid", a, PA["HINGE"])


def parcel_latch():
    """The wax-sealed band: a cream paper strip from the lid's top edge down over the seam, pressed
    with a wax seal (the Curl). It hangs from its top (the pivot) and peels off toward the camera."""
    a = Kit("CRATE_Parcel_Latch", PART_BUDGETS["latch"])
    # over the lid's top edge, down its skirt, then a step in and down the body's face
    a.add(box(0.6, 0.4, 0.05), "paper_cream", (0, 0.19, 0.0), uv=("band", 0.6, 0.95))
    a.add(box(0.6, 0.05, 0.6), "paper_cream", (0, 0, -0.3), uv=("band", 0.6, 0.95))
    a.add(box(0.6, 0.15, 0.05), "paper_cream", (0, 0.07, -0.58), uv=("band", 0.6, 0.95))
    a.add(box(0.6, 0.05, 0.72), "paper_cream", (0, 0.13, -0.94), uv=("band", 0.6, 0.95))
    a.add(box(0.08, 0.06, 0.56), "ink_shingle", (0.0, -0.03, -0.3), uv=("band", 0.2, 0.4))
    a.add(box(0.08, 0.06, 0.6), "ink_shingle", (0.0, 0.1, -0.96), uv=("band", 0.2, 0.4))
    # the wax seal pressed across the seam, the Curl in it
    seal = [(0.4 * math.cos(math.radians(t)) * (1 + 0.07 * math.sin(math.radians(t * 3))), 0.4 * math.sin(math.radians(t))) for t in range(0, 360, 30)]
    a.add(extrude(seal, "y", -0.13, -0.02), "door_plum", (0, 0, -0.58), uv=("band", 0.3, 0.9))
    a.add(curl(0.1, 0.14, 0.035, 1.1, 3, 7), "rose_siding", (-0.07, -0.15, -0.7), (0, 0, 0), uv="face")
    return part("CRATE_Parcel_Latch", a, PA["LATCH"])


def parcel_seam():
    W, D, FRONT, TOP = PA["W"], PA["D"], PA["FRONT"], PA["TOP"]
    a = Kit("CRATE_Parcel_SeamGlow", PART_BUDGETS["seamGlow"])
    a.add(box(W + 0.2, 0.06, 0.06), "candle_glow", (0, FRONT - 0.18, TOP - 0.38))
    for sx in (-1, 1):
        a.add(box(0.06, D + 0.1, 0.06), "candle_glow", (sx * (W / 2 + 0.18), 0, TOP - 0.38))
    return part("CRATE_Parcel_SeamGlow", a)


def parcel():
    TOP, FRONT = PA["TOP"], PA["FRONT"]
    glow_at = Vector((0, 0, TOP - 0.4))
    parts = [
        parcel_body(),
        parcel_lid(),
        parcel_latch(),
        glow_plate("CRATE_Parcel_Glow", PA["W"] - 0.6, PA["D"] - 0.6, glow_at),
        parcel_seam(),
    ]
    return {
        "name": "CRATE_Parcel",
        "key": "parcel",
        "title": "THE PAPER & INK PARCEL",
        "role": "a kraft-paper box: folded wrapping ends, twine round it and crossed on the lid with a bow, a shipping label with ruled ink, postmarks and a stamp, a quill under the twine, tissue inside, a box lid on a paper-tape hinge, a wax-sealed band over the seam",
        "parts": parts,
        "anchors": {
            "ItemAnchor": (0.0, -0.3, TOP + 2.2),
            "GlowCentre": tuple(glow_at),
            "LidHinge": tuple(PA["HINGE"]),
            "LatchPivot": tuple(PA["LATCH"]),
            "FloorFront": (0.0, FRONT - 1.4, 0.0),
        },
        "lidOpenDeg": PA_OPEN,
        "latch": {"style": "peel", "axis": "x", "degrees": PA_PEEL, "note": "turn the latch about its own local X (Roblox) by +degrees (its bottom lifts toward the camera), then let it fall to the floor"},
        "open_pose": lambda made: parcel_open(made),
        "lights": {"glow": TOP + 1.0},
    }


def parcel_open(made):
    o = made["CRATE_Parcel_Latch"]
    o.location = Vector(o.location) + Vector((0.8, -1.4, -(PA["TOP"] + 0.2) + 0.05))
    o.rotation_euler = (math.radians(-90), 0, math.radians(28))


# ================================================================================================
# SEASONAL PARCEL
# ================================================================================================

SE = {"R": 2.55, "Z0": 0.36, "H": 2.35}
SE["TOP"] = SE["Z0"] + SE["H"]
SE["FRONT"] = -SE["R"]
SE["HINGE"] = Vector((0.0, SE["R"] + 0.14, SE["TOP"] + 0.15))
SE["LATCH"] = Vector((0.0, -SE["R"] - 0.24, SE["TOP"] - 0.42))
SE_OPEN = 104
SE_SWING = 150


def seasonal_body():
    R, Z0, H, TOP = SE["R"], SE["Z0"], SE["H"], SE["TOP"]
    a = Kit("CRATE_Seasonal", PART_BUDGETS["body"])
    wall = 0.14
    cup = lathe([(0, Z0), (R - 0.08, Z0), (R, Z0 + 0.1), (R, TOP - 0.04), (R - 0.04, TOP), (R - wall, TOP), (R - wall, Z0 + 0.22), (0, Z0 + 0.22)], 20)
    pleat(cup, Z0 - 1, Z0, 0.07, 8, 0.2)
    a.add(cup, "pumpkin_warm", (0, 0, 0), uv=("band", 0.3, 0.9))
    # the lining (a moss-green felt floor)
    a.add(cyl(R - wall - 0.04, R - wall - 0.04, 0.06, 16), "moss_foliage", (0, 0, Z0 + 0.25), uv=("band", 0.3, 0.7))
    # the leaf band round the middle and the leaves pressed on it
    band = tube_ring(R + 0.1, R - 0.06, Z0 + 0.95, Z0 + 1.35, 20)
    pleat(band, Z0 - 1, Z0, 0.07, 8, 0.2)
    a.add(band, "gourd_green", (0, 0, 0), uv=("band", 0.35, 0.8))
    leaf = [(0.0, 0.0), (0.18, 0.12), (0.42, 0.13), (0.62, 0.0), (0.42, -0.13), (0.18, -0.12)]
    for k in range(7):
        ang = math.radians(-90 + (k - 3) * 30)
        p = Vector((math.cos(ang) * (R + 0.12), math.sin(ang) * (R + 0.12), Z0 + 1.15))
        sw = "leaves_amber" if k % 2 == 0 else "leaves_plum"
        a.add(extrude(leaf, "y", -0.03, 0.03), sw, tuple(p), (0, (k * 37) % 50 - 25, math.degrees(ang) + 90), uv=("band", 0.4, 0.9))
    # a ribbon bow on the band, a little to the side
    bx = math.cos(math.radians(-60)) * (R + 0.16)
    by = math.sin(math.radians(-60)) * (R + 0.16)
    for sx in (-1, 1):
        lobe = [(0, 0), (sx * 0.45, 0.24), (sx * 0.52, -0.02), (sx * 0.4, -0.2)]
        a.add(extrude(lobe, "y", -0.05, 0.05), "awning_plum", (bx, by, Z0 + 1.15), (0, 0, 30), uv=("band", 0.4, 0.9))
    a.add(sphere(0.12, 6, 4), "awning_plum", (bx, by - 0.04, Z0 + 1.15), uv=("band", 0.4, 0.9))
    # the hook's keeper on the body front: a bronze plate and the pin the hook turns on
    a.add(box(0.5, 0.07, 0.42, 0.02), "bell_bronze", (0, -R - 0.03, SE["LATCH"].z), uv=("band", 0.4, 0.9))
    a.add(cyl(0.07, 0.07, 0.34, 6), "bell_bronze", (0, -R - 0.17, SE["LATCH"].z), (90, 0, 0), uv=("band", 0.4, 0.9))
    # back hinge leaves
    for sx in (-1, 1):
        a.add(box(0.5, 0.07, 0.4), "bell_bronze", (sx * 0.9, R + 0.01, TOP - 0.18), uv=("band", 0.4, 0.9))
    # four squat gourd feet
    for k in range(4):
        ang = math.radians(45 + 90 * k)
        a.add(blob(0.3, 1, (1.0, 1.0, 0.75), 0.18, 40 + k), "gourd_green", (math.cos(ang) * (R - 0.55), math.sin(ang) * (R - 0.55), 0.22), uv=("band", 0.3, 0.8))
    wobble(a.bm, 0.03, 41, (1.0, 1.0, 0.5))
    return part("CRATE_Seasonal", a)


def seasonal_lid():
    R = SE["R"]
    a = Kit("CRATE_Seasonal_Lid", PART_BUDGETS["lid"])
    cy = -(R + 0.14)
    rl = R + 0.12
    drum = lathe([(0, -0.22), (rl, -0.22), (rl + 0.02, -0.02), (rl - 0.1, 0.08), (rl * 0.6, 0.2), (0, 0.24)], 20)
    pleat(drum, -1.0, -0.9, 0.04, 8, 0.2)
    a.add(drum, "pumpkin_warm", (0, cy, 0), uv=("band", 0.35, 0.9))
    a.add(tube_ring(rl + 0.04, rl - 0.06, -0.24, -0.1, 20), "gourd_green", (0, cy, 0), uv=("band", 0.35, 0.8))
    # felt under
    a.add(cyl(R - 0.2, R - 0.2, 0.05, 14), "moss_foliage", (0, cy, -0.25), uv=("band", 0.3, 0.7))
    # the pumpkin-stem handle with a tendril Curl and a leaf
    stem = [(0, cy, 0.2), (0.04, cy, 0.42), (0.16, cy - 0.02, 0.62), (0.34, cy - 0.04, 0.72)]
    a.add(tube_path(stem, 0.13, 6), "root_bark", uv=("band", 0.3, 0.7))
    a.add(curl(0.12, 0.2, 0.04, 1.3, 4, 8), "gourd_green", (-0.12, cy, 0.3), (0, 0, 200), uv="face")
    big_leaf = [(0.0, 0.0), (0.3, 0.26), (0.7, 0.3), (1.05, 0.0), (0.7, -0.3), (0.3, -0.26)]
    a.add(extrude(big_leaf, "z", -0.03, 0.03), "moss_foliage", (0.1, cy + 0.1, 0.24), (0, -10, 140), uv=("band", 0.3, 0.8))
    # the eye the hook catches, on the front of the skirt
    a.add(ring_strip(0.11, 0.045, 0.05, 8), "bell_bronze", (0, -2 * R - 0.34, -0.1), (0, 90, 0), uv=("band", 0.4, 0.9))
    # hinge knuckles
    for x in (-0.9, 0.9):
        a.add(cyl(0.11, 0.11, 0.5, 6), "bell_bronze", (x, 0.02, -0.02), (0, 90, 0), uv=("band", 0.4, 0.9))
    wobble(a.bm, 0.02, 42, (1.0, 1.0, 0.3))
    return part("CRATE_Seasonal_Lid", a, SE["HINGE"])


def seasonal_latch():
    """The crescent hook: a bronze crescent on the body's pin, its tip up through the lid's eye. It
    swings down and out (about its own X) to free the lid."""
    a = Kit("CRATE_Seasonal_Latch", PART_BUDGETS["latch"])
    pts = [(0.0, 0.0, 0.0), (0.0, -0.02, 0.3), (0.0, -0.1, 0.48), (0.0, -0.04, 0.6), (0.0, 0.04, 0.56), (0.0, 0.06, 0.47)]
    a.add(tube_path(pts, 0.05, 5), "bell_bronze", uv=("band", 0.4, 0.9))
    moon = [(0.22 * math.cos(math.radians(t)), 0.22 * math.sin(math.radians(t))) for t in range(-110, 111, 20)]
    moon += [(0.14 * math.cos(math.radians(t)) + 0.06, 0.15 * math.sin(math.radians(t))) for t in range(110, -111, -20)]
    a.add(extrude(moon, "y", -0.04, 0.04), "old_gold", (-0.1, -0.02, 0.06), (0, 0, 0), uv=("band", 0.5, 0.95))
    a.add(cyl(0.09, 0.09, 0.08, 8), "bell_bronze", (0, 0, 0), (90, 0, 0), uv=("band", 0.4, 0.9))
    return part("CRATE_Seasonal_Latch", a, SE["LATCH"])


def seasonal_seam():
    R, TOP = SE["R"], SE["TOP"]
    a = Kit("CRATE_Seasonal_SeamGlow", PART_BUDGETS["seamGlow"])
    a.add(ring_strip(R + 0.17, 0.06, 0.06, 16), "candle_glow", (0, 0, TOP - 0.1))
    return part("CRATE_Seasonal_SeamGlow", a)


def seasonal():
    TOP, FRONT = SE["TOP"], SE["FRONT"]
    glow_at = Vector((0, 0, TOP - 0.32))
    glow = Kit("CRATE_Seasonal_Glow", PART_BUDGETS["glow"])
    glow.add(cyl(SE["R"] - 0.4, SE["R"] - 0.4, 0.02, 12), "candle_glow", (0, 0, 0))
    parts = [seasonal_body(), seasonal_lid(), seasonal_latch(), part("CRATE_Seasonal_Glow", glow, glow_at), seasonal_seam()]
    return {
        "name": "CRATE_Seasonal",
        "key": "seasonal",
        "title": "THE SEASONAL PARCEL",
        "role": "a ribbed pumpkin hatbox on gourd feet: a leaf band with amber and plum leaves and a ribbon bow, a drum lid with a stem handle, tendril and leaf on back hinges, a bronze crescent hook latch",
        "parts": parts,
        "anchors": {
            "ItemAnchor": (0.0, -0.3, TOP + 2.2),
            "GlowCentre": tuple(glow_at),
            "LidHinge": tuple(SE["HINGE"]),
            "LatchPivot": tuple(SE["LATCH"]),
            "FloorFront": (0.0, FRONT - 1.4, 0.0),
        },
        "lidOpenDeg": SE_OPEN,
        "latch": {"style": "swing", "axis": "x", "degrees": -SE_SWING, "note": "turn the latch about its own local X (Roblox) by `degrees`: the hook swings out toward the camera and hangs down"},
        "open_pose": lambda made: rot_local(made["CRATE_Seasonal_Latch"], (SE_SWING, 0, 0)),
        "lights": {"glow": TOP + 1.0},
    }


# ================================================================================================
# Posing helpers (review renders; Blender space)
# ================================================================================================


def rot_local(obj, deg):
    obj.rotation_euler = tuple(math.radians(d) for d in deg)


def move_local(obj, d):
    obj.location = Vector(obj.location) + Vector(d)


# ================================================================================================
# Export + contract
# ================================================================================================


def export_crate(spec):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    objs = spec["objs"]
    mats = [list(o.data.materials) for o in objs]
    for o in objs:
        o.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(EXPORT_DIR, spec["name"] + ".fbx"), use_selection=True, object_types={"MESH"}, **C.FBX_SETTINGS)
    for o, ms in zip(objs, mats):
        for m in ms:
            o.data.materials.append(m)


def rv(v):
    return [round(float(c), 3) for c in C.roblox_local(*v)]


ROLE_KEYS = ["body", "lid", "latch", "glow", "seamGlow"]
PLAIN_KEYS = {"glow", "seamGlow"}


def crate_entry(spec):
    parts = {}
    total = 0
    problems = []
    names = {}
    for key, p in zip(ROLE_KEYS, spec["realized"]):
        e = p["entry"]
        names[key] = p["name"]
        parts[p["name"]] = {
            "role": key,
            "triangles": e["triangles"],
            "budget": e["budget"],
            "sizeStuds": e["sizeStuds"],
            "originFromPivot": rv(p["offset"]),
            "boundsCentreFromPartOrigin": rv(BK.bounds_centre(p["obj"])),
            "nonManifoldEdges": e["nonManifoldEdges"],
            "exposedInwardIslands": e["exposedInwardIslands"],
            "atlas": "none (plain part, the code tints it)" if key in PLAIN_KEYS else "CS_KitAtlas2",
            "problems": e["problems"],
        }
        total += e["triangles"]
        problems += [f"{p['name']}: {x}" for x in e["problems"]]
    if total > BUDGET_PER_CRATE:
        problems.append(f"{spec['name']}: {total} tris over the {BUDGET_PER_CRATE} budget")
    latch = dict(spec["latch"])
    return {
        "key": spec["key"],
        "title": spec["title"],
        "role": spec["role"],
        "fbx": f"art/blender/crate/export/{spec['name']}.fbx",
        "kitFolder": f"ReplicatedStorage.CrateKit.{spec['name']} (a Model holding the five MeshParts by these names)",
        "partNames": names,
        "triangles": total,
        "budget": BUDGET_PER_CRATE,
        "parts": parts,
        "anchors": {k: rv(v) for k, v in spec["anchors"].items()},
        "meta": {
            "lidOpenDeg": spec["lidOpenDeg"],
            "lidAxis": "rotate the lid about its own local X by +lidOpenDeg (Roblox) to open it; 0 is closed",
            "latch": latch,
        },
    }, problems


def write_manifest(specs, renders):
    pieces = {}
    problems = []
    for spec in specs:
        entry, p = crate_entry(spec)
        pieces[spec["name"]] = entry
        problems += p
    data = {
        "asset": "CRATE_Family",
        "version": 1,
        "role": "The crate family: four reveal props, each with its own body, hinged lid and latch (docs/design/CRATE_FAMILY.md)",
        "design": "docs/design/CRATE_FAMILY.md",
        "catalog": "src/shared/UX/CrateTypes.luau",
        "builder": "tools/blender/crate/crate_family.py",
        "source": "art/blender/crate/CrateFamily.blend",
        "uploaded": False,
        "meshIds": None,
        "material": "M_CS_Kit2: the imported CS_KitAtlas2 SurfaceAppearance (EmissiveTint 255/136/36) on body, lid and latch; the _Glow and _SeamGlow parts stay material-free and are tinted Neon by the code. Nothing new to upload but the meshes.",
        "axes": "Roblox model space from the piece pivot: X, Y up, Z; the front (the camera side) is -Z. Import each FBX with 'Set Pivot to Scene Origin' and keep every MeshPart name; each sub-part's mesh origin is its swing pivot (originFromPivot). Blender (x, y, z) maps to Roblox (-x, z, y).",
        "conventions": {
            "pivot": "the middle of the body's footprint on the floor",
            "lid": "rotate about the part's own local X by +meta.lidOpenDeg to open it from closed",
            "latch": "pivot on its named LatchPivot anchor; meta.latch says how it lets go (turn | slide | peel | swing)",
            "glow": "a flat plate under the rim; the code tints it Neon amber and fades its Transparency",
            "noStarDecals": "no sparkle-star decals anywhere; glow comes from the Neon plate and lights",
        },
        "pieces": pieces,
        "renders": renders,
        "triangleSummary": {k: v["triangles"] for k, v in pieces.items()},
        "budgetPerCrate": BUDGET_PER_CRATE,
        "problems": problems,
        "result": "PASS" if not problems else "FAIL",
    }
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", newline="\n") as fh:
        json.dump(data, fh, indent=2)
        fh.write("\n")
    return data


# ================================================================================================
# Review renders
# ================================================================================================


def floor_and_wall(felt):
    for name, size, loc in (("RENDERONLY_Floor", (60, 40, 0.2), (0, 2, -0.1)), ("RENDERONLY_Wall", (60, 0.3, 20), (0, 10.5, 9.9))):
        bm = KL.box(*size)
        me = bpy.data.meshes.new("rp")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(felt)
        o = bpy.data.objects.new(name, me)
        o.location = loc
        bpy.context.scene.collection.objects.link(o)
        BK.temp.append(o)


def lights(glow_z=None, x=0.0):
    BK.add_light("POINT", (x - 6.5, -4.5, 4.0), 900, (1.0, 0.72, 0.42), 0.5)
    BK.add_light("POINT", (x + 6.5, -4.5, 4.0), 700, (1.0, 0.72, 0.42), 0.5)
    BK.add_light("AREA", (x + 4.0, 8.0, 10.0), 2600, (0.55, 0.65, 1.0), (8, 8), (-60, 0, 160))
    BK.add_light("AREA", (x - 5.0, -12.0, 8.0), 1800, (1.0, 0.82, 0.62), (7, 7), (60, 0, -20))
    BK.add_light("SUN", (0, 0, 10), 0.5, (0.6, 0.65, 1.0), 0.0, (40, 0, 30))
    if glow_z is not None:
        BK.add_light("POINT", (x, -0.3, glow_z), 1100, (1.0, 0.62, 0.22), 0.6)


def blender_cam(pose):
    """A Roblox-space camera pose (position, lookAt) from CrateRevealView.CAMERAS in Blender space."""
    (px, py, pz), (lx, ly, lz) = pose
    return (-px, pz, py), (-lx, lz, ly)


# The reveal's own camera poses (CrateRevealView.CAMERAS.main), so the renders show the real framing.
CAM_HERO = ((2.4, 4.9, -12.0), (0.0, 3.2, 0.0), 40)
CAM_REVEAL = ((1.0, 6.0, -11.0), (0.0, 5.2, 0.0), 40)


def spawn_posed(spec, open_lid, at=(0, 0, 0)):
    poses = {}
    if open_lid:
        poses[spec["name"] + "_Lid"] = (-spec["lidOpenDeg"], 0, 0)
    root, made = BK.spawn(spec, at, 0.0, 1.0, poses=poses)
    if open_lid:
        spec["open_pose"](made)
        # the seam light is gone by the end of the reveal (the glow beat fades it out)
        made[spec["name"] + "_SeamGlow"].hide_render = True
    else:
        made[spec["name"] + "_Glow"].hide_render = True
    return made


def render_one(spec, name, cam, size, open_lid):
    BK.clear_temp()
    BK.setup_scene(size)
    felt = BK.flat_mat("M_RenderFloor", (0.09, 0.07, 0.13), 0.9)
    floor_and_wall(felt)
    spawn_posed(spec, open_lid)
    lights(spec["lights"]["glow"] if open_lid else None)
    pos, look = cam[0], cam[1]
    BK.camera("Cam_" + name, pos, look, cam[2], size)
    BK.RENDER_DIR = RENDER_DIR
    BK.render_to(name, size)
    return f"docs/art/crate/family/{name}.png"


def render_all(specs):
    out = []
    size = (1400, 900)
    for spec in specs:
        for o in spec["objs"]:
            o.hide_render = True
    for spec in specs:
        k = spec["key"]
        hero_pos, hero_look = blender_cam(CAM_HERO[:2])
        rev_pos, rev_look = blender_cam(CAM_REVEAL[:2])
        out.append(render_one(spec, f"{k}_closed_hero", (hero_pos, hero_look, CAM_HERO[2]), size, False))
        out.append(render_one(spec, f"{k}_closed_34", ((9.0, -12.5, 7.4), (0.0, 0.0, 2.0), 38), size, False))
        out.append(render_one(spec, f"{k}_open_34", ((8.0, -12.5, 8.2), (0.0, 0.0, 3.2), 40), size, True))
        out.append(render_one(spec, f"{k}_open_reveal", (rev_pos, rev_look, CAM_REVEAL[2]), size, True))
    # the lineup: the four side by side, closed
    BK.clear_temp()
    lsize = (2000, 800)
    BK.setup_scene(lsize)
    felt = BK.flat_mat("M_RenderFloor", (0.09, 0.07, 0.13), 0.9)
    floor_and_wall(felt)
    for i, spec in enumerate(specs):
        spawn_posed(spec, i % 2 == 1, at=(-12.6 + i * 8.4, 0, 0))
    for i in range(4):
        lights(None, -12.6 + i * 8.4)
    BK.camera("Cam_lineup", (0.0, -30.0, 9.0), (0.0, 0.0, 2.2), 30, lsize)
    BK.RENDER_DIR = RENDER_DIR
    BK.render_to("family_lineup", lsize)
    out.append("docs/art/crate/family/family_lineup.png")
    return out


def main():
    if not bpy.app.background:
        raise SystemExit("crate_family.py: run in background Blender only (blender -b --factory-startup)")
    mode = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "all"
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    imgs = []
    for name, srgb in (("CS_Kit2_Color", True), ("CS_Kit2_Roughness", False), ("CS_Kit2_Emissive", True)):
        img = bpy.data.images.load(os.path.join(C.TEX_DIR, name + ".png"))
        if not srgb:
            img.colorspace_settings.name = "Non-Color"
        imgs.append(img)
    mat = C.kit_material(*imgs)
    for key, colour, strength in (("Glow", (1.0, 0.42, 0.08), 0.9), ("SeamGlow", (1.0, 0.42, 0.08), 2.4)):
        for crate in ("Curio", "Monster", "Parcel", "Seasonal"):
            BK.EMISSIVE[f"CRATE_{crate}_{key}"] = (colour, strength)
    specs = [curio(), monster(), parcel(), seasonal()]
    BK.realize({s["name"]: s for s in specs}, mat)
    for spec in specs:
        export_crate(spec)
    renders = render_all(specs) if mode != "norender" else []
    data = write_manifest(specs, renders)
    print("CRATE FAMILY", data["triangleSummary"], data["result"], data["problems"])
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name.startswith(("PLACE_", "RENDERONLY")):
            bpy.data.objects.remove(o)
    for spec in specs:
        for o in spec["objs"]:
            o.hide_render = False
    for i, spec in enumerate(specs):
        for o in spec["objs"]:
            o.location = Vector(o.location) + Vector((-12.6 + i * 8.4, 0, 0))
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("CRATE FAMILY DONE", data["result"])


if __name__ == "__main__":
    main()
