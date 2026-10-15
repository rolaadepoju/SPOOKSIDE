"""The Curiosity Shop PROTOTYPE design sheet (docs/architecture/STORE_PROTOTYPE.md).

Run in a separate background Blender only:
  blender -b --factory-startup --python tools/blender/store/build_store_sheet.py

Composes an ORIGINAL design reference from the real default monster skins (appended read-only
from art/blender/monsters/<m>/default/SS_<M>_Default.blend) staged in a crooked curiosity shop:
a tall dressing mirror with the previewed look on a display plinth, a shelf rod of hanging paper
tags (one per look, each with its ownership stamp), a lower display shelf, and the paper catalog
page with the DEV ONLY price placeholder and the disabled "Not available in this test" action.

The shop dressing here (mirror frame, rod, tags, plinth, page) is greybox REFERENCE geometry for
the sheet only: it is not a production asset and is never exported. No source .blend is saved
or modified.

Writes:
  docs/art/reference/store/Store_DesignSheet.png
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "docs", "art", "reference", "store", "Store_DesignSheet.png")

# Midnight Paper & Ink (src/client/UI/Theme.luau), sRGB hex.
PALETTE = {
    "deepMoon": "0E1018",
    "moonBase": "151827",
    "nightRaised": "2A3048",
    "paper": "EFE3CA",
    "paperShade": "D9C9A8",
    "ink": "1B1626",
    "inkMuted": "5E5669",
    "candle": "F6C55E",
    "candleDeep": "C98E2A",
    "plumDeep": "24162F",
    "tealDeep": "13283A",
    "moss": "7DCB7A",
    "mossInk": "276A31",
    "locked": "5C5568",
    "wood": "3A2A26",
}


def lin(hex_value):
    out = []
    for i in (0, 2, 4):
        c = int(hex_value[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def material(name, hex_value, emission=0.0, roughness=0.8, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = lin(hex_value)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission > 0:
        for key in ("Emission Color", "Emission"):
            if key in bsdf.inputs:
                bsdf.inputs[key].default_value = lin(hex_value)
                break
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def box(name, size, at, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.data.materials.append(mat)
    return obj


def cylinder(name, radius, depth, at, mat, rot=(0, 0, 0), vertices=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=at, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def text(name, body, at, size, mat, align="LEFT", rot=(math.radians(90), 0, 0)):
    curve = bpy.data.curves.new(name, "FONT")
    curve.body = body
    curve.size = size
    curve.align_x = align
    curve.extrude = 0.004
    obj = link(bpy.data.objects.new(name, curve))
    obj.location = at
    obj.rotation_euler = rot
    curve.materials.append(mat)
    return obj


def arch_points(width, height, segments=24):
    """An arch outline (flat bottom, round top) in the XZ plane, counter-clockwise."""
    r = width / 2
    straight = height - r
    pts = [(-r, 0), (r, 0), (r, straight)]
    for i in range(1, segments):
        a = math.pi * i / segments
        pts.append((r * math.cos(a), straight + r * math.sin(a)))
    pts.append((-r, straight))
    return pts


def arch_frame(name, width, height, at, mat, bevel=0.09):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = bevel
    curve.bevel_resolution = 3
    spline = curve.splines.new("POLY")
    pts = arch_points(width, height)
    spline.points.add(len(pts) - 1)
    for p, (x, z) in zip(spline.points, pts):
        p.co = (x, 0, z, 1)
    spline.use_cyclic_u = True
    obj = link(bpy.data.objects.new(name, curve))
    obj.location = at
    curve.materials.append(mat)
    return obj


def arch_glass(name, width, height, at, mat):
    pts = arch_points(width, height)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, 0, z) for x, z in pts], [], [list(range(len(pts)))])
    obj = link(bpy.data.objects.new(name, mesh))
    obj.location = at
    mesh.materials.append(mat)
    return obj


def append_monster(monster):
    path = os.path.join(REPO, "art", "blender", "monsters", monster, "default",
                        f"SS_{monster.capitalize()}_Default.blend")
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects
                       if not n.startswith("SS_VFX") and not n.startswith("SS_Trail") and not n.endswith("Attachment")]
    root = None
    meshes = []
    for obj in dst.objects:
        if obj is None:
            continue
        link(obj)
        if obj.type == "ARMATURE":
            root = obj
        elif obj.type == "MESH":
            meshes.append(obj)
    return root, meshes


def world_bounds(meshes):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    bpy.context.view_layer.update()
    for m in meshes:
        for corner in m.bound_box:
            w = m.matrix_world @ Vector(corner)
            lo = Vector((min(lo[i], w[i]) for i in range(3)))
            hi = Vector((max(hi[i], w[i]) for i in range(3)))
    return lo, hi


def stage_monster(monster, height, foot, yaw_deg):
    root, meshes = append_monster(monster)
    top = root if root else meshes[0]
    for m in meshes:
        if m.parent is None and root is not None and m is not root:
            m.parent = root
    lo, hi = world_bounds(meshes)
    scale = height / max(hi.z - lo.z, 1e-4)
    top.scale = (top.scale[0] * scale, top.scale[1] * scale, top.scale[2] * scale)
    top.rotation_euler[2] += math.radians(yaw_deg)
    bpy.context.view_layer.update()
    lo, hi = world_bounds(meshes)
    centre = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    top.location += Vector(foot) - centre
    return top


def main():
    if not bpy.app.background:
        raise SystemExit("build_store_sheet.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)

    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError as err:
        print("engine fallback:", err)
    scene.render.resolution_x = 2400
    scene.render.resolution_y = 1350
    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    world = bpy.data.worlds.new("Shop_Night")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = lin(PALETTE["deepMoon"])
    bg.inputs["Strength"].default_value = 0.6
    scene.world = world

    M = {
        "wood": material("M_Wood", PALETTE["wood"], roughness=0.9),
        "plum": material("M_PlumWall", PALETTE["plumDeep"], roughness=1.0),
        "brass": material("M_Brass", PALETTE["candleDeep"], roughness=0.35, metallic=0.8),
        "glass": material("M_MirrorGlass", PALETTE["tealDeep"], emission=0.35, roughness=0.05),
        "paper": material("M_Paper", PALETTE["paper"], emission=0.25),
        "paperShade": material("M_PaperShade", PALETTE["paperShade"], emission=0.15),
        "ink": material("M_Ink", PALETTE["ink"]),
        "inkMuted": material("M_InkMuted", PALETTE["inkMuted"]),
        "candle": material("M_CandleText", PALETTE["candle"], emission=2.5),
        "moss": material("M_MossInk", PALETTE["mossInk"]),
        "locked": material("M_Locked", PALETTE["locked"]),
        "night": material("M_Night", PALETTE["nightRaised"], roughness=0.9),
        "string": material("M_String", PALETTE["paperShade"]),
        "moonText": material("M_MoonText", "B9C0D8", emission=1.2),
    }

    # The shop: a crooked back wall and a plank floor.
    box("Floor", (30, 14, 0.2), (0, 3, -0.1), M["wood"])
    box("BackWall", (30, 0.3, 16), (0, 6.5, 7.5), M["plum"], rot=(0, math.radians(0.8), 0))

    # The dressing mirror (left): an arched brass frame, the night glass, a round display plinth.
    mx = -5.2
    arch_frame("MirrorFrame", 5.2, 8.6, (mx, 2.6, 0.5), M["brass"], bevel=0.16)
    arch_glass("MirrorGlass", 5.0, 8.4, (mx, 2.72, 0.6), M["glass"])
    cylinder("Plinth", 1.7, 0.5, (mx, 0.4, 0.25), M["night"])
    cylinder("PlinthRim", 1.78, 0.08, (mx, 0.4, 0.52), M["brass"])
    stage_monster("werewolf", 5.6, (mx, 0.4, 0.56), 0)
    text("MirrorKicker", "PREVIEW · EQUIPPED", (mx - 2.2, 2.4, 8.2), 0.32, M["candle"])
    # Turn seals at the mirror's foot (drag, the seals, LB / RB).
    for side, label in ((-1, "<"), (1, ">")):
        cylinder("TurnSeal", 0.42, 0.08, (mx + side * 2.0, 0.0, 1.2), M["candle"], rot=(math.radians(90), 0, 0))
        text("TurnGlyph", label, (mx + side * 2.0, -0.06, 1.05), 0.42, M["ink"], align="CENTER")
    # The "wearing now" inset (current vs preview).
    box("InsetSlip", (1.3, 0.05, 1.7), (mx + 1.85, 2.3, 6.6), M["night"], rot=(0, math.radians(2), 0))
    text("InsetCaption", "Wearing now", (mx + 1.85, 2.22, 5.85), 0.17, M["moonText"], align="CENTER")

    # The shelf rod and its hanging tags (right, top).
    rod_z = 9.3
    cylinder("Rod", 0.07, 13.5, (5.2, 1.6, rod_z), M["brass"], rot=(0, math.radians(90), 0))
    tags = [
        ("No. 01", "Hunchback Hunter", "EQUIPPED", "moss", -1.5),
        ("No. 02", "The Hat That Walks", "OWNED", "inkMuted", 1.2),
        ("No. 03", "Taffy Phantom", "LOCKED", "locked", -0.9),
        ("No. 04", "Rattle Bruiser", "LOCKED", "locked", 1.8),
    ]
    for i, (number, name, state, tone, tilt) in enumerate(tags):
        x = 0.8 + i * 2.9
        locked = state == "LOCKED"
        box("TagString", (0.02, 0.02, 0.7), (x, 1.6, rod_z - 0.35), M["string"])
        tag = box("Tag", (2.3, 0.04, 3.1), (x, 1.6, rod_z - 2.25), M["paperShade" if locked else "paper"],
                  rot=(0, math.radians(tilt), 0))
        text("TagNumber", number, (x - 1.0, 1.55, rod_z - 1.1), 0.24, M["inkMuted"])
        text("TagName", name, (x, 1.55, rod_z - 3.25), 0.2, M["ink"], align="CENTER")
        text("TagState", state, (x, 1.55, rod_z - 3.65), 0.22, M[tone], align="CENTER")
        if i == 0:
            box("PreviewMark", (1.4, 0.03, 0.08), (x, 1.55, rod_z - 3.95), M["candle"])
        del tag

    # The lower display shelf with the other looks standing on it.
    box("DisplayShelf", (11.6, 1.6, 0.22), (5.2, 2.6, 2.9), M["wood"])
    box("ShelfLip", (11.6, 0.1, 0.4), (5.2, 1.82, 3.0), M["brass"])
    for monster, x in (("witch", 2.2), ("ghost", 5.2), ("skeleton", 8.2)):
        stage_monster(monster, 2.5, (x, 2.6, 3.01), -10)
        if monster != "witch":
            # The veil a locked look wears on the shelf.
            box("Veil", (2.2, 0.03, 2.7), (x, 1.75, 4.35), M["locked"])
            text("VeilLine", "Unlocks with a level", (x, 1.7, 4.3), 0.17, M["moonText"], align="CENTER")

    # The paper catalog page (right, bottom).
    page_x, page_z = 5.2, 1.15
    box("CatalogPage", (11.6, 0.05, 2.2), (page_x, 0.4, page_z), M["paper"], rot=(0, math.radians(-0.6), 0))
    text("PageKicker", "MONSTER LOOKS · No. 01", (page_x - 5.5, 0.34, page_z + 0.72), 0.2, M["inkMuted"])
    text("PageName", "Hunchback Hunter", (page_x - 5.5, 0.34, page_z + 0.2), 0.42, M["ink"])
    text("PagePrice", "Price   DEV ONLY · no price", (page_x - 5.5, 0.34, page_z - 0.35), 0.22, M["inkMuted"])
    box("Action", (3.8, 0.05, 0.6), (page_x + 3.6, 0.32, page_z - 0.55), M["paperShade"])
    text("ActionLabel", "Not available in this test", (page_x + 3.6, 0.26, page_z - 0.62), 0.2, M["inkMuted"],
         align="CENTER")
    text("Stamp", "EQUIPPED", (page_x + 4.3, 0.3, page_z + 0.45), 0.34, M["moss"], align="CENTER",
         rot=(math.radians(90), math.radians(-6), 0))

    # Sheet title and notes.
    text("Title", "THE CURIOSITY SHOP", (-7.7, 0.2, 11.7), 0.62, M["candle"])
    text("Subtitle", "Store prototype design sheet · DEV ONLY · nothing is for sale · no Robux price",
         (-7.7, 0.2, 11.1), 0.24, M["moonText"])
    text("Note", "Dressing mirror (drag / seals / LB RB to turn)  ·  hanging tags = shelf  ·  paper page = catalog",
         (-7.7, 0.2, -0.62), 0.2, M["moonText"])

    # Light: a warm candle key over the mirror and the page, a cool moon fill.
    def light(kind, name, at, energy, colour, rot=None, size=0.5):
        data = bpy.data.lights.new(name, kind)
        data.energy = energy
        data.color = colour
        if kind != "SUN":
            data.shadow_soft_size = size
        obj = link(bpy.data.objects.new(name, data))
        obj.location = at
        if rot:
            obj.rotation_euler = rot
        return obj

    light("SUN", "Moon", (0, 0, 10), 1.2, (0.62, 0.7, 0.95), rot=(math.radians(55), 0, math.radians(200)))
    light("POINT", "CandleMirror", (mx + 2.5, -3.5, 7.5), 2200, (1.0, 0.78, 0.48), size=1.5)
    light("POINT", "CandleShelf", (5.0, -3.0, 8.0), 1800, (1.0, 0.8, 0.52), size=2.0)
    light("POINT", "CandlePage", (5.0, -2.5, 2.5), 700, (1.0, 0.82, 0.55), size=1.5)

    cam_data = bpy.data.cameras.new("SheetCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 20.0
    cam = link(bpy.data.objects.new("SheetCam", cam_data))
    cam.location = (0.0, -20.0, 5.8)
    cam.rotation_euler = (math.radians(90), 0, 0)
    scene.camera = cam

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    scene.render.filepath = OUT
    bpy.ops.render.render(write_still=True)
    print("STORE SHEET", OUT)


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:  # noqa: BLE001
        print("STORE SHEET FAILED", exc)
        sys.exit(1)
