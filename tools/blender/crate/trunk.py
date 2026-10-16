"""CRATE HERO: the SPOOKSIDE wardrobe trunk (CRATE_Trunk), a Blender-authored reveal prop.

Background Blender only (never the user's interactive Blender, never another .blend):

  blender -b --factory-startup --python tools/blender/crate/trunk.py

Design: docs/design/CRATE_REVEAL.md, docs/design/SHOP_PRESENTATION_V2.md (item 7, "The Wardrobe
Trunk"). A crooked travelling trunk: dark wood planks, charcoal iron straps and corner posts, old-gold
rivets, Curl feet and Curl ironwork, a lid hinged at the back as its own mesh, a wax seal pressed over
a padlock that hangs on the hasp staple, an inner glow plane, and two floor candles. Not an egg, not a
slot machine, no sparkle stars. It uses the Crooked Suburb pass-2 atlas (CS_KitAtlas2, already
uploaded) so the only new upload is the meshes.

Units: 1 BU = 1 stud, Z up, front = -Y. The importer maps Blender (x, y, z) to Roblox (-x, z, y).
Every sub-part is its own mesh whose ORIGIN is its swing pivot (`originFromPivot` in the contract).

Writes:
  art/blender/crate/CrateTrunk.blend                      (source, LFS)
  art/blender/crate/export/CRATE_Trunk.fbx                (one FBX, material-free: the import file)
  assets/crate/crate_kit.json                             (THE ASSET CONTRACT the runtime codes against)
  docs/art/crate/*.png                                    (review renders)
"""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
SHOP_KIT = os.path.join(REPO, "tools", "blender", "store", "shop_kit")
sys.path.insert(0, SHOP_KIT)

import build_shop_kit as BK  # noqa: E402  (spawn / camera / lights / realize / export helpers)
import kit_lib as KL  # noqa: E402
import kit2_common as C  # noqa: E402
from kit_lib import Kit, arc_pts, beam, box, candle, curl, cyl, extrude, flame_asset, lathe, tube_path, wobble  # noqa: E402

BLEND = os.path.join(REPO, "art", "blender", "crate", "CrateTrunk.blend")
EXPORT_DIR = os.path.join(REPO, "art", "blender", "crate", "export")
RENDER_DIR = os.path.join(REPO, "docs", "art", "crate")
MANIFEST = os.path.join(REPO, "assets", "crate", "crate_kit.json")

BUDGET_TOTAL = 4000

# ------------------------------------------------------------------------------------------------
# Dimensions (studs). The body stands on its feet at z = 0; the lid is hinged at the back rim.
# ------------------------------------------------------------------------------------------------

W, D = 7.2, 4.4  # width (x) and depth (y) of the body
Z0 = 0.42  # the body's underside (the feet are this tall)
H = 2.8  # the body's wall height
TOP = Z0 + H  # the rim: the lid's hinge height and the seam
LID_RISE = 1.75  # how far the arched lid rises above the rim
HINGE = Vector((0.0, D / 2 - 0.05, TOP))  # the lid's pivot, in trunk space
FRONT = -D / 2  # the front face of the body (y)
OPEN_DEG = 108  # the lid thrown open: rotate about the hinge's local X (Roblox) by +OPEN_DEG
LOCK_AT = Vector((0.0, FRONT - 0.34, TOP - 0.42))  # the staple bar the padlock hangs from
SEAL_AT = Vector((0.0, FRONT - 0.5, TOP - 0.12))  # the wax seal's centre
SEAL_R = 0.95
CANDLE_X = W / 2 + 1.05

PART_NAMES = [
    "CRATE_Trunk",
    "CRATE_Trunk_Lid",
    "CRATE_Trunk_Lock",
    "CRATE_Trunk_SealL",
    "CRATE_Trunk_SealR",
    "CRATE_Trunk_Glow",
    "CRATE_Trunk_SeamGlow",
    "CRATE_Trunk_Candles",
    "CRATE_Trunk_Flames",
]
# Plain parts: no atlas in Roblox, the code tints them (Neon / emissive).
PLAIN = {"CRATE_Trunk_Glow", "CRATE_Trunk_SeamGlow", "CRATE_Trunk_Flames"}


def mirror_x(bm):
    """Mirror a closed bmesh across x = 0 (and flip its faces back outward)."""
    for v in bm.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return bm


def mirrored_curl(sign, *args, **kwargs):
    bm = curl(*args, **kwargs)
    return mirror_x(bm) if sign < 0 else bm


# ------------------------------------------------------------------------------------------------
# The body
# ------------------------------------------------------------------------------------------------


def build_body():
    a = Kit("CRATE_Trunk", 2300)
    post = 0.4
    plank_h = H / 4
    inner_w = W - 2 * post  # width between the corner posts
    inner_d = D - 2 * post
    wood = ["ink_shingle", "plum_bark"]

    # planks: four per face, alternating, each a hair off true (a crooked travelling trunk)
    for i in range(4):
        zc = Z0 + plank_h * (i + 0.5)
        sw = wood[i % 2]
        j = ((i * 5) % 3 - 1) * 0.035
        a.add(box(inner_w, 0.2, plank_h - 0.03), sw, (j, FRONT + 0.1, zc), (0, 0, 0.5 * (1 - i % 3)), uv=("band", 0.3, 0.9))
        a.add(box(0.2, inner_d, plank_h - 0.03), wood[(i + 1) % 2], (W / 2 - 0.1, j, zc), (0, 0, 0), uv=("band", 0.3, 0.9))
        a.add(box(0.2, inner_d, plank_h - 0.03), wood[(i + 1) % 2], (-W / 2 + 0.1, -j, zc), (0, 0, 0), uv=("band", 0.3, 0.9))
    # the back: two broad boards
    for i in range(2):
        a.add(box(inner_w, 0.2, H / 2 - 0.03), wood[i], (0, D / 2 - 0.1, Z0 + H / 4 + i * H / 2), uv=("band", 0.3, 0.9))

    # the lining: a plum floor and four thin plum walls just inside the planks
    a.add(box(W - 0.64, D - 0.64, 0.12), "fabric_plum", (0, 0, Z0 + 0.62), uv=("band", 0.4, 0.95))
    a.add(box(W - 0.66, 0.06, H - 0.7), "fabric_plum", (0, FRONT + 0.23, Z0 + 0.62 + (H - 0.7) / 2), uv=("band", 0.3, 0.8))
    a.add(box(W - 0.66, 0.06, H - 0.7), "fabric_plum", (0, D / 2 - 0.23, Z0 + 0.62 + (H - 0.7) / 2), uv=("band", 0.3, 0.8))
    for sx in (-1, 1):
        a.add(box(0.06, D - 0.66, H - 0.7), "fabric_plum", (sx * (W / 2 - 0.23), 0, Z0 + 0.62 + (H - 0.7) / 2), uv=("band", 0.3, 0.8))

    # the iron rim that the lid closes on, with a lip of old gold at the front
    a.add(box(W + 0.1, 0.34, 0.22, 0.03), "charcoal_iron", (0, FRONT + 0.12, TOP - 0.1), uv=("band", 0.3, 0.8))
    a.add(box(W + 0.1, 0.34, 0.22, 0.03), "charcoal_iron", (0, D / 2 - 0.12, TOP - 0.1), uv=("band", 0.3, 0.8))
    for sx in (-1, 1):
        a.add(box(0.34, D - 0.5, 0.22, 0.03), "charcoal_iron", (sx * (W / 2 - 0.12), 0, TOP - 0.1), uv=("band", 0.3, 0.8))

    # corner posts and their gold caps
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.add(box(0.46, 0.46, H + 0.06, 0.05), "charcoal_iron", (sx * (W / 2 - 0.12), sy * (D / 2 - 0.12), Z0 + H / 2), uv=("band", 0.25, 0.8))
            a.add(box(0.56, 0.56, 0.2, 0.04), "old_gold", (sx * (W / 2 - 0.12), sy * (D / 2 - 0.12), Z0 + 0.18), uv=("band", 0.4, 0.95))
            a.add(box(0.15, 0.15, 0.12), "old_gold", (sx * (W / 2 - 0.12), sy * (D / 2 - 0.12) + (-0.26 if sy < 0 else 0.26), Z0 + H * 0.58), uv=("band", 0.4, 0.95))

    # front straps (vertical) and a low horizontal band, riveted
    for sx in (-1, 1):
        x = sx * 1.95
        a.add(box(0.52, 0.09, H - 0.1, 0.02), "charcoal_iron", (x, FRONT - 0.045, Z0 + H / 2 - 0.05), uv=("band", 0.3, 0.85))
        for k in range(3):
            a.add(box(0.15, 0.1, 0.15), "old_gold", (x, FRONT - 0.1, Z0 + 0.55 + k * 0.85), uv=("band", 0.4, 0.95))
    a.add(box(W - 0.9, 0.08, 0.3, 0.02), "charcoal_iron", (0, FRONT - 0.04, Z0 + 0.82), uv=("band", 0.3, 0.85))
    for sx in (-1, 1):
        a.add(box(0.12, 0.1, 0.12), "old_gold", (sx * 1.0, FRONT - 0.09, Z0 + 0.82), uv=("band", 0.4, 0.95))
        a.add(box(0.12, 0.1, 0.12), "old_gold", (sx * 2.9, FRONT - 0.09, Z0 + 0.82), uv=("band", 0.4, 0.95))

    # Curl ironwork on the front panels and the sides
    for sx in (-1, 1):
        a.add(mirrored_curl(sx, 0.55, 0.5, 0.09, 1.2, 4, 10), "charcoal_iron", (sx * 1.2, FRONT - 0.05, Z0 + 1.45), (0, 0, 0), uv="face")
        a.add(mirrored_curl(sx, 0.5, 0.46, 0.085, 1.2, 4, 10), "charcoal_iron", (sx * (W / 2 + 0.01), 0.0, Z0 + 1.45), (0, 0, -90 if sx > 0 else 90), uv="face")

    # the hasp: a gold plate under the lid seam and the staple bar the padlock hangs on
    a.add(box(1.1, 0.1, 1.18, 0.03), "old_gold", (0, FRONT - 0.05, TOP - 0.74), uv=("band", 0.4, 0.95))
    a.add(box(0.7, 0.08, 0.7, 0.02), "charcoal_iron", (0, FRONT - 0.13, TOP - 0.82), uv=("band", 0.3, 0.8))
    for sx in (-1, 1):
        a.add(box(0.1, 0.34, 0.1), "charcoal_iron", (sx * 0.3, FRONT - 0.3, LOCK_AT.z), uv=("band", 0.3, 0.8))
    a.add(box(0.72, 0.1, 0.1), "charcoal_iron", (0, LOCK_AT.y, LOCK_AT.z), uv=("band", 0.3, 0.8))

    # the back hinge leaves on the body rim
    for sx in (-1, 1):
        a.add(box(0.7, 0.34, 0.1), "charcoal_iron", (sx * 1.9, D / 2 + 0.05, TOP - 0.45), uv=("band", 0.3, 0.8))

    # feet: a tapered block and a Curl scrolling out of each corner
    for sx in (-1, 1):
        for sy in (-1, 1):
            fx, fy = sx * (W / 2 - 0.12), sy * (D / 2 - 0.12)
            a.add(cyl(0.34, 0.24, Z0 + 0.04, 6), "charcoal_iron", (fx, fy, (Z0 + 0.04) / 2 - 0.02), uv=("band", 0.25, 0.8))
            a.add(mirrored_curl(sx, 0.22, 0.2, 0.06, 1.0, 3, 7), "charcoal_iron", (fx + sx * 0.3, fy + sy * 0.25, 0.3), (0, 0, 0 if sx > 0 else 0), scale=(1, 1, 0.9), uv="face")

    wobble(a.bm, 0.035, 2, (1.0, 1.0, 0.6))
    return {"name": "CRATE_Trunk", "asset": a, "offset": (0, 0, 0), "local": True}


# ------------------------------------------------------------------------------------------------
# The lid (pivot = the hinge)
# ------------------------------------------------------------------------------------------------


def lid_profile(scale=1.0, n=10):
    pts = []
    for k in range(n + 1):
        t = math.radians(180.0 * k / n)
        y = -(D / 2) * math.cos(t) - D / 2
        z = LID_RISE * math.sin(t)
        pts.append((-D / 2 + (y + D / 2) * scale, z * scale))
    return pts


def build_lid():
    a = Kit("CRATE_Trunk_Lid", 1200)
    prof = lid_profile()
    # the dome (a half-ellipse in section), then a plum lining under it
    a.add(extrude(prof, "x", -W / 2 + 0.05, W / 2 - 0.05), "plum_siding", (0, 0, 0), uv=("band", 0.15, 0.7))
    a.add(box(W - 0.5, D - 0.5, 0.08), "fabric_plum", (0, -D / 2, -0.02), uv=("band", 0.4, 0.95))
    # iron bands over the dome, and a heavier band at each end
    for x in (-2.55, -1.2, 1.2, 2.55):
        a.add(extrude(lid_profile(1.045), "x", x - 0.22, x + 0.22), "charcoal_iron", (0, 0, 0), uv=("band", 0.3, 0.85))
    for sx in (-1, 1):
        a.add(extrude(lid_profile(1.07), "x", sx * (W / 2 - 0.1) - 0.1, sx * (W / 2 - 0.1) + 0.1), "charcoal_iron", (0, 0, 0), uv=("band", 0.3, 0.85))
    # a gold rivet on each band at the crown
    for x in (-2.55, -1.2, 1.2, 2.55):
        a.add(box(0.14, 0.14, 0.12), "old_gold", (x, -D / 2, LID_RISE * 1.045 + 0.01), uv=("band", 0.4, 0.95))
    # the hasp tongue hanging over the body's plate, with the slot the staple passes through
    tongue_z = (TOP - 0.2) - TOP  # local to the hinge height
    a.add(box(0.96, 0.1, 1.0, 0.03), "old_gold", (0, -D - 0.06, tongue_z + 0.22), uv=("band", 0.4, 0.95))
    # knuckle barrels of the back hinge
    for x in (-1.9, 1.9):
        a.add(cyl(0.2, 0.2, 0.7, 6), "charcoal_iron", (x, 0.02, 0.0), (0, 90, 0), uv=("band", 0.3, 0.8))
        a.add(box(0.7, 0.4, 0.09), "charcoal_iron", (x, -0.22, 0.06), uv=("band", 0.3, 0.8))
    wobble(a.bm, 0.03, 5, (1.0, 1.0, 0.5))
    return {"name": "CRATE_Trunk_Lid", "asset": a, "offset": tuple(HINGE), "local": True}


# ------------------------------------------------------------------------------------------------
# The lock (pivot = the staple bar it hangs on)
# ------------------------------------------------------------------------------------------------


def build_lock():
    a = Kit("CRATE_Trunk_Lock", 420)
    # the shackle, an arch round the staple bar
    pts = [(math.cos(math.radians(t)) * 0.34, 0.0, -0.1 + math.sin(math.radians(t)) * 0.34) for t in range(0, 181, 30)]
    a.add(tube_path(pts, 0.065, 4), "charcoal_iron", uv=("band", 0.3, 0.85))
    # the case, a chunky gold-cheeked padlock with an iron band
    a.add(box(1.0, 0.5, 0.86, 0.07), "old_gold", (0, 0, -0.54), uv=("band", 0.4, 0.95))
    a.add(box(1.04, 0.54, 0.16, 0.03), "charcoal_iron", (0, 0, -0.34), uv=("band", 0.3, 0.8))
    a.add(box(1.04, 0.54, 0.16, 0.03), "charcoal_iron", (0, 0, -0.78), uv=("band", 0.3, 0.8))
    # keyhole plate and a Curl pressed in the face
    a.add(box(0.2, 0.06, 0.34, 0.02), "charcoal_iron", (0, -0.27, -0.58), uv=("band", 0.2, 0.5))
    a.add(curl(0.2, 0.17, 0.03, 1.0, 3, 7), "charcoal_iron", (0.0, -0.27, -0.36), (0, 0, 0), uv="face")
    return {"name": "CRATE_Trunk_Lock", "asset": a, "offset": tuple(LOCK_AT), "local": True}


# ------------------------------------------------------------------------------------------------
# The wax seal, cracked in two (pivot = the seal's centre; the halves part along the crack)
# ------------------------------------------------------------------------------------------------

ZIG = [(0.0, SEAL_R), (0.16, SEAL_R * 0.55), (-0.1, SEAL_R * 0.18), (0.17, -SEAL_R * 0.2), (-0.05, -SEAL_R * 0.55), (0.0, -SEAL_R)]


def seal_half(sign):
    """One shard of the seal as a polygon in (x, z), extruded along y: the crack is a zig-zag."""
    n = 11
    arc = [(sign * SEAL_R * math.sin(math.radians(a)), SEAL_R * math.cos(math.radians(a))) for a in [180.0 * k / n for k in range(1, n)]]
    crack = [(x, z) for x, z in reversed(ZIG[1:-1])]
    poly = [ZIG[0]] + arc + [ZIG[-1]] + crack
    if sign < 0:
        poly = [ZIG[0]] + arc + [ZIG[-1]] + crack
    return poly


def build_seal(sign, name):
    a = Kit(name, 260)
    poly = seal_half(sign)
    a.add(extrude(poly, "y", -0.12, 0.12), "door_plum", (0, 0, 0), uv=("band", 0.3, 0.9))
    # the raised boss with the Curl pressed into it
    boss = [(x * 0.62, z * 0.62) for x, z in poly]
    a.add(extrude(boss, "y", -0.2, -0.1), "door_plum", (0, 0, 0), uv=("band", 0.5, 0.95))
    a.add(mirrored_curl(sign, 0.34, 0.3, 0.05, 1.1, 3, 8), "rose_siding", (sign * 0.28, -0.2, -0.28), (0, 0, 0), uv="face")
    return {"name": name, "asset": a, "offset": tuple(SEAL_AT), "local": True}


# ------------------------------------------------------------------------------------------------
# The glow plane (inside the body, just under the rim) and the floor candles
# ------------------------------------------------------------------------------------------------

GLOW_AT = Vector((0.0, 0.0, TOP - 0.34))


def build_glow():
    a = Kit("CRATE_Trunk_Glow", 60)
    a.add(box(W - 0.84, D - 0.84, 0.02), "candle_glow", (0, 0, 0))
    return {"name": "CRATE_Trunk_Glow", "asset": a, "offset": tuple(GLOW_AT), "local": True}


def build_seam():
    """A thin plain strip along the seam: amber light leaking from the lid line (the glow beat)."""
    a = Kit("CRATE_Trunk_SeamGlow", 80)
    a.add(box(W - 0.7, 0.06, 0.07), "candle_glow", (0, FRONT + 0.0, TOP + 0.01))
    for sx in (-1, 1):
        a.add(box(0.06, D - 0.5, 0.07), "candle_glow", (sx * (W / 2 - 0.0), 0.0, TOP + 0.01))
    return {"name": "CRATE_Trunk_SeamGlow", "asset": a, "offset": (0, 0, 0), "local": True}


SHEAR = 0.07  # the whole trunk leans: x += SHEAR * z (a crooked travelling trunk)


def shear(part):
    off = Vector(part["offset"])
    for v in part["asset"].bm.verts:
        v.co.x += SHEAR * (v.co.z + off.z)
    off.x += SHEAR * off.z
    part["offset"] = tuple(off)


def build_candles():
    flames = []
    a = Kit("CRATE_Trunk_Candles", 450)
    for sx, h, seed in ((-1, 1.25, 3), (1, 0.9, 8)):
        candle(a, flames, (sx * CANDLE_X, -0.9, 0.0), h, 0.17, seed=seed)
    fl = flame_asset("CRATE_Trunk_Flames", flames, 200)
    return {"name": "CRATE_Trunk_Candles", "asset": a, "offset": (0, 0, 0), "local": True}, {"name": "CRATE_Trunk_Flames", "asset": fl, "offset": (0, 0, 0), "local": True}


def build_specs():
    candles, flames = build_candles()
    parts = [build_body(), build_lid(), build_lock(), build_seal(-1, "CRATE_Trunk_SealL"), build_seal(1, "CRATE_Trunk_SealR"), build_glow(), build_seam(), candles, flames]
    for p in parts[:7]:
        shear(p)
    anchors = {
        "ItemAnchor": (0.0, -0.35, TOP + 2.2),
        "GlowCentre": tuple(GLOW_AT),
        "LidHinge": tuple(HINGE),
        "LockHang": tuple(LOCK_AT),
        "SealCentre": tuple(SEAL_AT),
        "FloorFront": (0.0, FRONT - 1.4, 0.0),
    }
    return {
        "name": "CRATE_Trunk",
        "parts": parts,
        "anchors": anchors,
        "meta": {
            "note": "pivot = the middle of the body's footprint on the floor; the front (camera side) is Roblox -Z",
            "lidOpenDeg": OPEN_DEG,
            "lidAxis": "rotate CRATE_Trunk_Lid about its own local X by +lidOpenDeg (Roblox) to open it; 0 is closed on the rim",
            "lockDrop": "CRATE_Trunk_Lock hangs from the staple bar (its pivot); let it fall along -Y(Roblox) and tumble about X",
            "sealCrack": "CRATE_Trunk_SealL / _SealR part along +-X(Roblox) from the seal centre, then fall",
            "glow": "CRATE_Trunk_Glow is a plain flat plate (code tints it Neon amber and fades Transparency)",
        },
    }


# ------------------------------------------------------------------------------------------------
# Export + contract
# ------------------------------------------------------------------------------------------------


def export_all(spec, mat):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    objs = spec["objs"]
    for o in objs:
        o.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(EXPORT_DIR, "CRATE_Trunk.fbx"), use_selection=True, object_types={"MESH"}, **C.FBX_SETTINGS)
    for o in objs:
        o.data.materials.append(mat)


def rv(v):
    return [round(float(c), 3) for c in C.roblox_local(*v)]


def cam_pose(pos, look, fov, **extra):
    return {"position": [round(c, 2) for c in pos], "lookAt": [round(c, 2) for c in look], "fov": fov, **extra}


def cameras():
    # Roblox model space from the trunk pivot (floor centre of the body). The camera side is -Z.
    # The ItemAnchor floats at roughly y = TOP + 2.2 just in front of the open lid.
    return {
        "note": "SUGGESTED starting CFrames (position + lookAt) from the render review; FieldOfView is vertical degrees. Tune in Studio. The runtime derives the Reduced Motion pose from `reveal`.",
        "CameraMain": {
            "approach": cam_pose((5.5, 4.6, -19.0), (0.0, 2.6, 0.0), 48),
            "hero": cam_pose((2.4, 4.9, -12.0), (0.0, 3.2, 0.0), 40),
            "reveal": cam_pose((1.0, 6.0, -11.0), (0.0, 5.2, 0.0), 40),
        },
        "CameraPhone": {
            "approach": cam_pose((5.8, 5.4, -22.0), (0.0, 3.2, 0.0), 50),
            "hero": cam_pose((2.2, 6.2, -15.5), (0.0, 3.8, 0.0), 44),
            "reveal": cam_pose((0.8, 7.2, -14.5), (0.0, 5.6, 0.0), 44),
        },
        "phoneNote": "Phone (tall thumbs): the trunk is framed lower and farther so the title and the two buttons own the bottom and the item still clears the top.",
    }


def write_manifest(spec):
    parts = {}
    total = 0
    problems = []
    for p in spec["realized"]:
        e = p["entry"]
        parts[p["name"]] = {
            "triangles": e["triangles"],
            "budget": e["budget"],
            "sizeStuds": e["sizeStuds"],
            "originFromPivot": rv(p["offset"]),
            "boundsCentreFromPartOrigin": rv(BK.bounds_centre(p["obj"])),
            "nonManifoldEdges": e["nonManifoldEdges"],
            "exposedInwardIslands": e["exposedInwardIslands"],
            "atlas": "none (plain part, the code tints it)" if p["name"] in PLAIN else "CS_KitAtlas2",
            "problems": e["problems"],
        }
        total += e["triangles"]
        problems += [f"{p['name']}: {x}" for x in e["problems"]]
    if total > BUDGET_TOTAL:
        problems.append(f"{total} tris over the {BUDGET_TOTAL} budget")
    data = {
        "asset": "CRATE_Kit",
        "version": 1,
        "role": "The crate hero: the SPOOKSIDE wardrobe trunk reveal prop (docs/design/CRATE_REVEAL.md)",
        "design": "docs/design/CRATE_REVEAL.md",
        "builder": "tools/blender/crate/trunk.py",
        "source": "art/blender/crate/CrateTrunk.blend",
        "uploaded": False,
        "meshIds": None,
        "material": "M_CS_Kit2: the imported CS_KitAtlas2 SurfaceAppearance (EmissiveTint 255/136/36) on every part except the plain parts (CRATE_Trunk_Glow, CRATE_Trunk_SeamGlow, CRATE_Trunk_Flames), which stay material-free and are tinted/Neon by the code. Nothing new to upload but the meshes.",
        "axes": "Roblox model space from the piece pivot: X, Y up, Z; the front (the camera side) is -Z. Import the FBX with 'Set Pivot to Scene Origin' and keep every MeshPart name; each sub-part's mesh origin is its swing pivot (originFromPivot). Blender (x, y, z) maps to Roblox (-x, z, y).",
        "kitFolder": "ReplicatedStorage.CrateKit.CRATE_Trunk (a Model holding the nine MeshParts by these names)",
        "conventions": {
            "pivot": "the middle of the body's footprint on the floor",
            "CRATE_Trunk_Lid": "rotate about the part's own local X by +meta.lidOpenDeg to open it from closed",
            "CRATE_Trunk_Lock": "pivot on the staple bar it hangs from; drops and tumbles in the 'lock drop' beat",
            "CRATE_Trunk_SealL/R": "the wax seal split by a crack; pivot at the seal centre, they part and fall in the 'seal crack' beat",
            "CRATE_Trunk_Glow": "a flat plate under the rim; the code tints it Neon amber and fades its Transparency",
            "noStarDecals": "no sparkle-star decals anywhere; glow comes from the Neon plate and lights",
        },
        "pieces": {
            "CRATE_Trunk": {
                "role": "a crooked wardrobe trunk: plank walls, iron straps and corner posts, gold rivets, Curl feet and ironwork, an arched lid hinged at the back, a padlock under a cracked wax seal, a glow plane, floor candles",
                "fbx": "art/blender/crate/export/CRATE_Trunk.fbx",
                "triangles": total,
                "parts": parts,
                "anchors": {k: rv(v) for k, v in spec["anchors"].items()},
                "meta": spec["meta"],
            }
        },
        "cameras": cameras(),
        "triangleSummary": {"total": total, "budget": BUDGET_TOTAL},
        "problems": problems,
        "result": "PASS" if not problems else "FAIL",
    }
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", newline="\n") as fh:
        json.dump(data, fh, indent=2)
        fh.write("\n")
    return data


# ------------------------------------------------------------------------------------------------
# Review renders
# ------------------------------------------------------------------------------------------------

BK.EMISSIVE["CRATE_Trunk_Flames"] = ((1.0, 0.36, 0.06), 2.6)
BK.EMISSIVE["CRATE_Trunk_Glow"] = ((1.0, 0.42, 0.08), 0.9)
BK.EMISSIVE["CRATE_Trunk_SeamGlow"] = ((1.0, 0.42, 0.08), 2.4)


def floor_and_wall(felt):
    for name, size, loc in (("RENDERONLY_Floor", (40, 30, 0.2), (0, 2, -0.1)), ("RENDERONLY_Wall", (40, 0.3, 18), (0, 9.5, 8.9))):
        bm = KL.box(*size)
        me = bpy.data.meshes.new("rp")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(felt)
        o = bpy.data.objects.new(name, me)
        o.location = loc
        bpy.context.scene.collection.objects.link(o)
        BK.temp.append(o)


def lights(open_lid):
    BK.add_light("POINT", (-6.5, -4.5, 4.0), 900, (1.0, 0.72, 0.42), 0.5)
    BK.add_light("POINT", (6.5, -4.5, 4.0), 700, (1.0, 0.72, 0.42), 0.5)
    BK.add_light("AREA", (4.0, 8.0, 10.0), 2600, (0.55, 0.65, 1.0), (8, 8), (-60, 0, 160))
    BK.add_light("AREA", (-5.0, -12.0, 8.0), 1800, (1.0, 0.82, 0.62), (7, 7), (60, 0, -20))
    BK.add_light("SUN", (0, 0, 10), 0.5, (0.6, 0.65, 1.0), 0.0, (40, 0, 30))
    if open_lid:
        BK.add_light("POINT", (0, -0.3, TOP + 1.1), 1100, (1.0, 0.62, 0.22), 0.6)


def render_one(spec, name, cam_pos, target, fov, size, open_lid=False, trunk_rot=0.0):
    BK.clear_temp()
    BK.setup_scene(size)
    felt = BK.flat_mat("M_RenderFloor", (0.09, 0.07, 0.13), 0.9)
    floor_and_wall(felt)
    poses = {}
    if open_lid:
        poses["CRATE_Trunk_Lid"] = (-OPEN_DEG, 0, 0)
    root, made = BK.spawn(spec, (0, 0, 0), trunk_rot, 1.0, poses=poses)
    if open_lid:
        # the cracked seal parted and the lock fallen to the floor, as at the end of the beats
        made["CRATE_Trunk_SealL"].location = SEAL_AT + Vector((-1.3, -0.3, -2.3))
        made["CRATE_Trunk_SealL"].rotation_euler = (math.radians(70), 0, math.radians(18))
        made["CRATE_Trunk_SealR"].location = SEAL_AT + Vector((1.4, -0.9, -2.45))
        made["CRATE_Trunk_SealR"].rotation_euler = (math.radians(75), 0, math.radians(-24))
        made["CRATE_Trunk_Lock"].location = (0.9, FRONT - 1.5, 0.45)
        made["CRATE_Trunk_Lock"].rotation_euler = (math.radians(86), 0, math.radians(20))
    else:
        made["CRATE_Trunk_Glow"].hide_render = True
    lights(open_lid)
    BK.camera("Cam_" + name, cam_pos, target, fov, size)
    BK.RENDER_DIR = RENDER_DIR
    BK.render_to(name, size)


def render_all(spec):
    for o in spec["objs"]:
        o.hide_render = True
    size = (1600, 1000)
    render_one(spec, "trunk_front", (0.0, -17.0, 4.4), (0.0, 0.0, 2.3), 38, size)
    render_one(spec, "trunk_34", (9.5, -13.5, 7.6), (0.0, 0.0, 2.1), 38, size, trunk_rot=0)
    render_one(spec, "trunk_open_34", (8.0, -13.0, 8.2), (0.0, 0.0, 3.4), 40, size, open_lid=True)
    render_one(spec, "trunk_open_front", (0.0, -15.0, 6.2), (0.0, 0.0, 3.6), 42, size, open_lid=True)


def main():
    if not bpy.app.background:
        raise SystemExit("trunk.py: run in background Blender only (blender -b --factory-startup)")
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
    spec = build_specs()
    BK.realize({"CRATE_Trunk": spec}, mat)
    export_all(spec, mat)
    data = write_manifest(spec)
    print("CRATE TOTAL", data["triangleSummary"], data["result"], data["problems"])
    if mode != "norender":
        render_all(spec)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name.startswith(("PLACE_", "RENDERONLY")):
            bpy.data.objects.remove(o)
    for o in spec["objs"]:
        o.hide_render = False
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("CRATE DONE", data["result"])


if __name__ == "__main__":
    main()
