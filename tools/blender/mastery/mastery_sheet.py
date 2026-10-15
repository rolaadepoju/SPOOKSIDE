"""The Mastery shrine design sheet, composed in Blender (no image generators, no copied art).
Imported by build_mastery_shrine.py after its review renders; never runs on its own.

The sheet is an orthographic render of image planes (the builder's own renders), Blender text
objects and flat colour chips:
  A  front silhouette with the Werewolf for scale and the stud grid
  B  three-quarter render
  C  monster scale: the Witch, the tallest skin, under the moon
  D  Locker framing with the UI safe areas and the ten candle hit targets
  E  the candle family, I to X (height, lean, drips, wick angle, base)
  F  candle states: unlit, current (wick ember), lit, milestone lit
  G  all ten lit: the shrine awake, the seal on the plaque
  H  material notes: kit swatches and the runtime-coloured parts
"""

import math
import os

import bmesh
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

W, H = 24.0, 15.0  # sheet units (ortho), rendered at 2400 x 1500

INK = (0.035, 0.03, 0.05)
PAPER = (0.86, 0.8, 0.68)
CANDLE = (1.0, 0.77, 0.37)
MOON = (0.72, 0.75, 0.86)
TEAL = (0.36, 0.72, 0.69)


def lin(c):
    return tuple(max(0.0, x) ** 2.2 for x in c)


def flat(name, rgb, strength=1.0):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*lin(rgb), 1)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def image_mat(path):
    img = bpy.data.images.load(path)
    mat = bpy.data.materials.new("M_Sheet_" + os.path.basename(path))
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat, img.size[0] / max(1, img.size[1])


def plane(name, cx, cy, w, h, mat, z=0.0):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    vs = [bm.verts.new((cx - w / 2, cy - h / 2, z)), bm.verts.new((cx + w / 2, cy - h / 2, z)),
          bm.verts.new((cx + w / 2, cy + h / 2, z)), bm.verts.new((cx - w / 2, cy + h / 2, z))]
    f = bm.faces.new(vs)
    uv = bm.loops.layers.uv.new("UVMap")
    for loop, (u, v) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def frame_rect(name, x0, y0, x1, y1, mat, t=0.03, z=0.02, dash=False):
    parts = []
    if dash:
        n = max(2, int((x1 - x0) / 0.3))
        for k in range(n):
            if k % 2 == 0:
                a = x0 + (x1 - x0) * k / n
                b = x0 + (x1 - x0) * (k + 1) / n
                parts.append(plane(name, (a + b) / 2, y0, b - a, t, mat, z))
                parts.append(plane(name, (a + b) / 2, y1, b - a, t, mat, z))
        n = max(2, int((y1 - y0) / 0.3))
        for k in range(n):
            if k % 2 == 0:
                a = y0 + (y1 - y0) * k / n
                b = y0 + (y1 - y0) * (k + 1) / n
                parts.append(plane(name, x0, (a + b) / 2, t, b - a, mat, z))
                parts.append(plane(name, x1, (a + b) / 2, t, b - a, mat, z))
        return parts
    parts.append(plane(name, (x0 + x1) / 2, y0, x1 - x0 + t, t, mat, z))
    parts.append(plane(name, (x0 + x1) / 2, y1, x1 - x0 + t, t, mat, z))
    parts.append(plane(name, x0, (y0 + y1) / 2, t, y1 - y0, mat, z))
    parts.append(plane(name, x1, (y0 + y1) / 2, t, y1 - y0, mat, z))
    return parts


def text(body, x, y, size, mat, align="LEFT", z=0.03, bold=False):
    curve = bpy.data.curves.new("T", type="FONT")
    curve.body = body
    curve.size = size
    curve.align_x = align
    curve.align_y = "TOP"
    if bold:
        curve.extrude = 0.0
        curve.offset = size * 0.018
    obj = bpy.data.objects.new("SheetText", curve)
    obj.location = (x, y, z)
    obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def panel(path, cx, cy, w, title, caption, mats):
    mat, aspect = image_mat(path)
    h = w / aspect
    plane("SheetImage", cx, cy, w, h, mat)
    frame_rect("SheetFrame", cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2, mats["line"], t=0.035)
    text(title.upper(), cx - w / 2, cy + h / 2 + 0.52, 0.3, mats["candle"], bold=True)
    if caption:
        text(caption, cx - w / 2, cy - h / 2 - 0.1, 0.19, mats["paper"])
    return cx - w / 2, cy - h / 2, w, h


def projected(scene, cam, points):
    out = []
    for p in points:
        co = world_to_camera_view(scene, cam, Vector(p))
        out.append((co.x, co.y))
    return out


def compose(out_path, renders, notes, hit_boxes):
    """Builds the sheet scene from finished renders and renders it to out_path."""
    scene = bpy.context.scene
    for o in list(scene.objects):
        o.hide_render = True
    mats = {
        "ink": flat("M_SheetInk", INK),
        "paper": flat("M_SheetPaper", PAPER),
        "candle": flat("M_SheetCandle", CANDLE),
        "line": flat("M_SheetLine", (0.42, 0.38, 0.5)),
        "teal": flat("M_SheetTeal", TEAL),
        "moon": flat("M_SheetMoon", MOON),
        "hit": flat("M_SheetHit", (1.0, 0.86, 0.5)),
    }
    made_before = set(bpy.data.objects)
    plane("SheetBack", 0, 0, W + 2, H + 2, mats["ink"], z=-0.05)
    text("THE CANDLE MOON", -11.4, 7.25, 0.62, mats["candle"], bold=True)
    text("Mastery shrine design sheet  ·  SPOOKSIDE  ·  tools/blender/mastery/build_mastery_shrine.py  ·  "
         "kit atlas only, Blender-authored, no new texture", -11.4, 6.5, 0.2, mats["paper"])
    pw = 7.4
    xs = (-7.75, 0.0, 7.75)
    top_y = 3.25
    a = panel(renders["silhouette"], xs[0], top_y, pw, "A  Front silhouette",
              "A crescent cradle, horns up, the right horn higher (candle X); a leaning witch-hat hood;\n"
              "the moon window and its Curl branch frame the head. Werewolf (5.4 studs) for scale.", mats)
    panel(renders["three_quarter"], xs[1], top_y, pw, "B  Three-quarter",
          "Carved dark wood, plum-bark shelf, gold cups and saucers, wax build-up; the rear wall\n"
          "is plum with a moonlit teal arch. 9.6k tris for the whole scene (phone budget 11k).", mats)
    panel(renders["witch"], xs[2], top_y, pw, "C  Monster scale",
          "Skins stand 5.4 to 7.0 studs on the dais (0.36). The tallest, the Witch's hat,\n"
          "still sits inside the moon; candles stand 0.95 to 2.2 studs.", mats)
    dx, dy, dw, dh = panel(renders["portrait"], xs[0], -2.35, pw, "D  Locker framing + UI safe areas",
                           "Dashed: UI zones (name top-left, candles count top-right, MASTERED by the plaque).\n"
                           "Gold: the ten invisible hit targets (min 44 px on a phone), I to X.", mats)
    for name, (u0, v0, u1, v1) in notes["safe"].items():
        frame_rect("SheetSafe", dx + u0 * dw, dy + (1 - v1) * dh, dx + u1 * dw, dy + (1 - v0) * dh, mats["teal"], t=0.03, dash=True)
        text(name, dx + u0 * dw + 0.08, dy + (1 - v0) * dh - 0.06, 0.15, mats["teal"])
    for index, (u0, v0, u1, v1) in enumerate(hit_boxes, start=1):
        frame_rect("SheetHit", dx + u0 * dw, dy + v0 * dh, dx + u1 * dw, dy + v1 * dh, mats["hit"], t=0.022)
        numeral = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][index - 1]
        text(numeral, dx + (u0 + u1) / 2 * dw, dy + v1 * dh + 0.2, 0.15, mats["hit"], align="CENTER")
    fx, fy, fw, fh = panel(renders["family"], xs[1], -1.35, pw, "E  The candle family, I to X",
                           "", mats)
    text("Height 0.95-2.2, radius 0.21-0.31, lean -6 to +5.5 deg, 1-4 drips, wick bend -12 to +12 deg; bases:\n"
         "iron-gold cup, gold saucer with a finger loop, or a wax puddle. V and X wear a gold collar.",
         fx, fy - 0.1, 0.17, mats["paper"])
    panel(renders["states"], xs[1], -4.85, pw, "F  Candle states", "Unlit: cold lavender wax, dark wick.  Current: the wick's ember glows with the\n"
          "progress.  Lit: warm cream wax, amber flame, halo.  Milestone lit: a bigger flame.", mats)
    panel(renders["mastered"], xs[2], -2.35, pw, "G  All ten lit: the shrine wakes",
          "Every flame up, the moon warms, the plum wax seal lands on the plaque.\n"
          "No confetti, no rings, no slot-machine light.", mats)
    # H: material notes, swatch chips with their kit names.
    hx, hy = xs[2] - pw / 2, -5.55
    text("H  MATERIAL NOTES", hx, hy + 0.42, 0.3, mats["candle"], bold=True)
    for k, (label, rgb) in enumerate(notes["swatches"]):
        col, row = k % 4, k // 4
        x = hx + col * 1.86
        y = hy - row * 0.62
        plane("SheetChip", x + 0.22, y - 0.22, 0.4, 0.4, flat("M_Chip_" + label, rgb))
        text(label, x + 0.5, y - 0.1, 0.15, mats["paper"])
    # The runtime contract, bottom left, under D.
    cx = xs[0] - pw / 2
    text("RUNTIME", cx, -5.25, 0.3, mats["candle"], bold=True)
    text("ReplicatedStorage.MasteryKit.MasteryShrine: Mantle, Rear, MoonGlass, Seal, Candle01-10\n"
         "+ CandleWick, CandleFlame templates. One pivot: the monster's stand point.\n"
         "Built in a ViewportFrame + WorldModel: one directional light and ambient, so warmth is\n"
         "the light colour, Neon flames and soft halo shells. No lights, no particles, no loops\n"
         "while closed. Reduced Motion: no camera push or idle sway; ignition, fades, stamp stay.",
         cx, -5.75, 0.17, mats["paper"])
    created = [o for o in bpy.data.objects if o not in made_before]
    cam_data = bpy.data.cameras.new("SheetCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = W
    cam = bpy.data.objects.new("SheetCam", cam_data)
    cam.location = (0, 0, 10)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x = 2400
    scene.render.resolution_y = 1500
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    world = scene.world
    bg = world.node_tree.nodes.get("Background")
    old = tuple(bg.inputs["Color"].default_value)
    bg.inputs["Color"].default_value = (*INK, 1)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    bg.inputs["Color"].default_value = old
    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    for o in created + [cam]:
        bpy.data.objects.remove(o)
    for o in scene.objects:
        o.hide_render = False
