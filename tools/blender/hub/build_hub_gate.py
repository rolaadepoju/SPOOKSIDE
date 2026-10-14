"""The Hub's Gate: the Current Game portal at the centre of the Hub. Background Blender only:

  blender -b --factory-startup --python tools/blender/hub/build_hub_gate.py

HUB_MINIMUM_SLICE lists the Gate as a required hero asset: centre stage, the warmest and brightest
light in the Hub, with a live board (mode, map, players, state) on an in-world surface, and walking
through it = PLAY (HUB_UX §2). This replaces the stand-in (the Crooked Suburb woods gate, tagged
TEMP_GateStandIn in Maps/HubPlaza) once imported.

Design (art bible §1, §9, §17):

- two crooked stone pillars banded with timber, leaning in;
- a stone voussoir arch with a marble keystone whose two crescent eyes glow (carved-light DNA);
- a warm light veil filling the arch, the portal players walk into;
- hanging lanterns and an iron Curl crest with a gold crescent moon;
- shallow steps;
- a signboard on iron posts to the right for the live Current Game board.

The lighting is warm candle and paper light, never pumpkin orange (that colour belongs to matches).

Built on the Crooked Suburb pass-2 atlas (CS_Kit2), already imported under RolaWorks, so the import
uploads one material-free mesh and reuses the kit's SurfaceAppearance (CS_KitAtlas2). The atlas
PNGs are loaded, never rewritten.

Units and axes as the kit: 1 BU = 1 stud, Z up, ground at Z = 0, origin at the base centre,
front = -Y. Sockets are recorded in Roblox model space (kit2_common.roblox_local).

Writes:
  art/blender/hub/HUB_Gate.blend              (source, LFS)
  art/export/hub/HUB_Gate.fbx                 (with material; gitignored)
  art/export/hub/HUB_Gate_NoMat.fbx           (the import file: material-free, UVs kept)
  art/renders/hub/*.png                       (review renders, LFS)
  assets/hub/hub_gate.json                    (validation, sockets, colliders, import manifest)
"""

import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
KIT = os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb")
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, KIT)
import validate_skin  # noqa: E402
import kit2_common as C  # noqa: E402
from build_kit import box, curl, cyl, deform, gable_roof, tube  # noqa: E402
from kit2_houses import half_disc  # noqa: E402
from kit2_world import lantern_cage, prism  # noqa: E402

NAME = "HUB_Gate"
BLEND = os.path.join(REPO, "art", "blender", "hub", NAME + ".blend")
EXPORT_DIR = os.path.join(REPO, "art", "export", "hub")
RENDER_DIR = os.path.join(REPO, "art", "renders", "hub")
MANIFEST = os.path.join(REPO, "assets", "hub", "hub_gate.json")

PILLAR_X = 6.3
PILLAR_H = 11.5
LEAN = 0.5  # each pillar leans in at the top
SPRING_Z = 13.05  # the arch springs from the top of the capitals
SPAN = 5.7  # arch half-span (to the voussoir centre line, over the capitals)
RISE = 3.4
ROOF_Z = 17.7  # the hood's eaves line
BOARD = {"centre": (9.0, -1.78, 3.5), "size": (3.2, 2.0)}  # the live board's face (Blender)


def kit_material():
    """M_CS_Kit2 from the existing atlas PNGs (loaded, not rebuilt)."""
    images = []
    for name, srgb in (("CS_Kit2_Color", True), ("CS_Kit2_Roughness", False), ("CS_Kit2_Emissive", True)):
        img = bpy.data.images.load(os.path.join(C.TEX_DIR, name + ".png"))
        if not srgb:
            img.colorspace_settings.name = "Non-Color"
        images.append(img)
    return C.kit_material(*images)


def arch_point(t):
    """The arch's centre line, t from 0 (left spring) to 1 (right spring); slightly crooked."""
    a = math.pi * (1 - t)
    x = SPAN * math.cos(a)
    z = SPRING_Z + RISE * math.sin(a) + 0.25 * math.sin(2 * math.pi * t)  # a gentle sag-and-lift
    return Vector((x, 0.0, z))


def pillar(a, sx, rnd):
    x = sx * PILLAR_X
    lean = -sx * LEAN  # both lean in: crooked, never upright
    a.add(box(3.4, 3.4, 0.9, bevel=0.1), "bone_stone", (x, 0, 0.45), uv="face")
    body = deform(box(2.6, 2.6, PILLAR_H, bevel=0.14), taper=(0.78, 0.78), lean=(lean, 0), twist=-sx * 4)
    a.add(body, "stone_dark", (x, 0, 0.9 + PILLAR_H / 2), uv="face")
    for z in (3.4, 7.8):  # timber bands
        t = (z - 0.9) / PILLAR_H
        w = 2.6 * (1 - 0.16 * t) + 0.25
        a.add(box(w, w, 0.32, bevel=0.04), "dark_wood", (x + lean * t, 0, z))
    top = 0.9 + PILLAR_H
    a.add(box(3.0, 3.0, 0.6, bevel=0.08), "bone_stone", (x + lean, 0, top + 0.3), uv="face")
    # A timber post from the capital up to the hood's eaves, with a curled bracket under it.
    post = deform(box(0.55, 0.55, ROOF_Z - top - 0.6), lean=(lean * 0.4, 0))
    a.add(post, "dark_wood", (x + lean, 0, (top + 0.6 + ROOF_Z) / 2))
    a.add(curl(0.25, 0.45, 0.08), "charcoal_iron", (x + lean - sx * 0.35, -0.5, ROOF_Z - 1.2), (0, 0, 90 if sx < 0 else -90))
    # A Curl on each capital (one to three curls per silhouette: these and the crest).
    a.add(curl(0.35, 0.42, 0.09), "charcoal_iron", (x + lean - sx * 0.6, -0.2, top + 0.6), (0, 0, 90 if sx < 0 else -90))
    # Ivy-like root runners up the outer face (moss, sculpted, sparse).
    for k in range(2):
        ang0 = rnd.uniform(0, math.tau)
        pts = []
        for i in range(8):
            t = i / 7
            ang = ang0 + t * 2.0
            r = 1.45 - 0.3 * t
            pts.append(Vector((x + lean * t + math.cos(ang) * r, math.sin(ang) * r, 0.9 + t * PILLAR_H * rnd.uniform(0.45, 0.7))))
        a.add(tube(pts, [0.16 * (1 - 0.6 * i / 7) for i in range(8)], 5), "moss_foliage")


def arch(a, rnd):
    n = 13

    def off(p, d):
        # Outward from the arch's spring centre (an ellipse, so this is close enough to normal).
        nrm = Vector((p.x, 0.0, p.z - SPRING_Z))
        nrm.normalize()
        return p + nrm * d

    for i in range(n):
        if i == n // 2:
            continue  # the keystone
        # Hand-cut wedges with mortar gaps and uneven depths (bevelled boxes read machine-made).
        p0 = arch_point((i + 0.05) / n)
        p1 = arch_point((i + 0.95) / n)
        inner = 0.52 * rnd.uniform(0.88, 1.08)
        outer = 0.62 * rnd.uniform(0.9, 1.2)
        quad = [off(p0, -inner), off(p1, -inner * rnd.uniform(0.92, 1.06)), off(p1, outer), off(p0, outer * rnd.uniform(0.9, 1.1))]
        depth = 1.25 * rnd.uniform(0.94, 1.04)
        wedge = prism([(q.x, q.z) for q in quad], -depth, depth)
        swatch = "bone_stone" if i % 2 == 0 else "stone_dark"
        a.add(wedge, swatch, (0, 0, 0), (90, 0, 0), uv="face")
    k = arch_point(0.5)
    a.add(deform(box(2.2, 2.9, 2.0, bevel=0.12), taper=(1.18, 1.0)), "marble_pale", (k.x, 0, k.z + 0.1), uv="face")
    # The Gate's carved-light eyes: two big crescents glowing out of the keystone, looking at you.
    for sx in (-1, 1):
        a.add(half_disc(0.5, 0.18, 12), "candle_glow", (k.x + sx * 0.55, -1.48, k.z + 0.35), (0, sx * 14, 0))
    return k


def veil(a):
    """The portal: a deep plum veil filling the arch with a glowing Curl spiral and a glowing rim,
    just behind the arch's front face. Walkers pass through it (no collision)."""
    poly = [(-5.0, 0.15), (5.0, 0.15)]
    rim = [Vector((4.75, -0.7, 0.3))]
    steps = 22
    for i in range(steps + 1):
        t = 1 - i / steps
        p = arch_point(0.03 + 0.94 * t)
        poly.append((p.x * 0.88, p.z - 0.8))
        rim.append(Vector((p.x * 0.84, -0.7, p.z - 1.0)))
    rim.append(Vector((-4.75, -0.7, 0.3)))
    # prism() builds in XY and extrudes along Z; rotate +90° about X to stand it in XZ.
    sheet = prism(poly, -0.62, -0.5)
    a.add(sheet, "fabric_plum", (0, 0, 0), (90, 0, 0), uv=("fixed", 0.35))
    a.add(tube(rim, 0.11, 5), "candle_glow")
    # The swirl: a Curl spiral of light, widest at the outside, drawn on the veil.
    centre = Vector((0.0, -0.66, 7.6))
    pts = []
    turns, n = 2.4, 70
    for i in range(n):
        t = i / (n - 1)
        ang = math.tau * turns * t
        r = 0.35 + 3.5 * t
        pts.append(centre + Vector((r * math.cos(ang) * 0.9, 0.0, r * math.sin(ang))))
    a.add(tube(pts, [0.06 + 0.12 * (i / (n - 1)) for i in range(n)], 5), "candle_glow")


def hood(a):
    """A crooked shingled hood over the arch (a storybook lychgate), with Curl finials."""
    wall = gable_roof(a, 13.2, 3.6, ROOF_Z, 2.6, overhang=0.7, sag=0.55, skew=0.5, swatch="ink_shingle")
    a.add(wall, "plum_siding")
    for sx in (-1, 1):
        a.add(curl(0.5, 0.42, 0.1), "charcoal_iron", (sx * 7.0, 0, ROOF_Z + 2.6 - 0.2 + sx * 0.5), (0, 0, 90 if sx < 0 else -90))
    # The gold crescent moon hanging under the ridge, between the eaves.
    a.add(half_disc(0.75, 0.16, 12), "old_gold", (0.4, -1.95, ROOF_Z + 0.9), (0, 150, 0))


def steps_and_lanterns(a, k):
    a.add(box(15.0, 4.2, 0.22, bevel=0.05), "bone_stone", (0, -0.9, 0.11), uv="face")
    a.add(box(12.2, 3.0, 0.22, bevel=0.05), "curb_stone", (0, -0.45, 0.33), uv="face")
    for sx in (-1, 1):
        x = sx * 3.9
        top = arch_point(0.5 + sx * 0.33)
        a.add(cyl(0.05, 0.05, top.z - 11.3, 5), "charcoal_iron", (x, -1.3, (top.z + 11.3) / 2))
        lantern_cage(a, x, -1.3, 10.8, "candle_glow", 0.85)


def board(a):
    """The live Current Game board on two iron posts beside the right pillar."""
    cx, cy, cz = BOARD["centre"]
    for dx in (-1.55, 1.55):
        a.add(cyl(0.11, 0.09, 4.9, 6), "charcoal_iron", (cx + dx, cy + 0.3, 2.45))
        a.add(curl(0.2, 0.22, 0.05), "charcoal_iron", (cx + dx, cy + 0.3, 4.9))
    a.add(box(3.6, 0.28, 2.4, bevel=0.06), "dark_wood", (cx, cy + 0.2, cz))
    a.add(box(BOARD["size"][0], 0.1, BOARD["size"][1]), "sign_teal", (cx, cy + 0.02, cz))
    a.add(box(3.9, 0.36, 0.22, bevel=0.04), "dark_wood", (cx, cy + 0.2, cz + 1.3))


def build():
    rnd = random.Random(2026)
    a = C.Asset(NAME, budget=9000)
    a.collision = (
        "mesh CanCollide off (MapOccluder for the camera); colliders below; the arch opening is "
        "walkable and the veil never collides"
    )
    for sx in (-1, 1):
        pillar(a, sx, rnd)
    k = arch(a, rnd)
    veil(a)
    hood(a)
    steps_and_lanterns(a, k)
    board(a)
    a.socket("PortalCentre", (0.0, -0.6, 5.5))
    a.socket("GateLight", (0.0, -3.2, 9.0))
    a.socket("BoardSocket", BOARD["centre"])
    a.collider = {
        # Roblox model space boxes (centre, size) for the Hub builder's invisible colliders.
        "pillars": [
            {"centre": C.roblox_local(sx * PILLAR_X, 0, 6.6), "size": [3.3, 13.2, 3.3]} for sx in (-1, 1)
        ],
        "boardPosts": {"centre": C.roblox_local(BOARD["centre"][0], BOARD["centre"][1] + 0.3, 2.45), "size": [3.4, 4.9, 0.4]},
        "steps": {"centre": C.roblox_local(0, -0.9, 0.22), "size": [15.0, 0.44, 4.2]},
    }
    return a


def render_set(obj):
    C.RENDER_DIR = RENDER_DIR
    C.setup_render_scene()
    lights = [((0, -3.2, 9.0), 2600), ((-3.9, -1.3, 10.8), 500), ((3.9, -1.3, 10.8), 500), ((9.0, -3.0, 3.5), 400)]
    C.render("hub_gate_front", (0, -44, 12), (0, 0, 10.5), lens=35, extra_lights=lights)
    C.render("hub_gate_three_quarter", (25, -34, 13), (1, 0, 10.5), lens=35, extra_lights=lights)
    C.render("hub_gate_player_eye", (2.5, -14, 2.8), (0, 0, 7), lens=28, extra_lights=lights)


def main():
    if not bpy.app.background:
        raise SystemExit("build_hub_gate.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    mat = kit_material()
    asset = build()
    obj = C.finalize(asset, mat)
    entry = C.validate(obj, asset, validate_skin.inward_islands)
    entry["export"] = "art/export/hub/" + NAME + "_NoMat.fbx"
    C.EXPORT_DIR = EXPORT_DIR
    C.export_fbx([obj], NAME + ".fbx")
    obj.data.materials.clear()
    C.export_fbx([obj], NAME + "_NoMat.fbx")
    obj.data.materials.append(mat)
    print(f"GATE {entry['result']} {NAME}: {entry['triangles']} tris, {entry['sizeStuds']} studs {entry['problems']}")
    render_set(obj)
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(
            {
                "asset": NAME,
                "role": "The Hub's Gate (Current Game portal); replaces TEMP_GateStandIn in Maps/HubPlaza",
                "source": os.path.relpath(BLEND, REPO).replace("\\", "/"),
                "builder": "tools/blender/hub/build_hub_gate.py",
                "material": "M_CS_Kit2 (the imported CS_KitAtlas2 SurfaceAppearance; nothing new to upload)",
                "board": {"socket": "BoardSocket", "faceSizeStuds": list(BOARD["size"]), "faces": "-Z in Roblox (front)"},
                "imported": False,
                "validation": entry,
            },
            fh,
            indent=2,
        )
        fh.write("\n")
    print(f"GATE DONE {entry['result']}")


if __name__ == "__main__":
    main()
