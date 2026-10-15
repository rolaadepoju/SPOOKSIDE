"""The reward prints for the match results (Rewards V2): the SPOOKSIDE Coin, the Account XP tally
tag and the crooked prize board they land on. Background Blender only:

  blender -b --factory-startup --python tools/blender/ui/build_reward_art.py

Each object is modelled here, rendered with a transparent film (orthographic, painted key light
from the candle side, cool moonlit rim), supersampled, and finished with SPOOKSIDE's one ink outline
(#1B1626) so it sits with the hand-inked Midnight Paper & Ink UI. No Toolbox, web or AI art.

  THE COIN   a chunky, slightly crooked brass coin with a hammered copper-brass rim, a teal patina
             field (the coin identity of docs/ui/CURRENCY_UI_V1.md), the town mark embossed on it (a
             crooked little house whose chimney smoke rolls into the Curl), a punched crescent and a
             nicked edge. Not Robux, not a gold disc with a letter. Two prints: an icon that still
             reads at 16-32 px (near face-on, a thick outline) and a large hero (tilted to show its
             thickness).
  THE XP TAG a parchment tally tag on a string: a brass eyelet, a torn bottom, a curled corner, the
             town's seal stamped in Moon Blue ink (the XP accent) and a tally of strokes under it.
             A tag, never a disc: its silhouette cannot be confused with the coin, and it is paper,
             not the Mastery candle.
  THE BOARD  the dark crooked prize board the artifacts land on: uneven plum-brown planks, iron
             corner straps ending in Curls, nails, and a candle stub on each top corner. Drawn for
             a 9-slice (the corners keep the candles; the planks stretch).

Writes (each PNG is a pending upload in assets/ui/ui_art.json; the runtime falls back to its TEMP
look while the id is 0):
  assets/ui/rewards/reward_coin_icon.png    128 x 128
  assets/ui/rewards/reward_coin_hero.png    512 x 512
  assets/ui/rewards/reward_xp_icon.png      128 x 128
  assets/ui/rewards/reward_xp_hero.png      512 x 512
  assets/ui/rewards/reward_board.png       1024 x 512   (9-slice centre 200, 160, 824, 400)
  docs/art/review/rewards/RewardArt_Review.png          (the prints at 16, 24, 32, 64 px and full
                                                          size on paper and on night, for review)
"""

import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb"))
from build_kit import curl_points, cyl, sphere, tube  # noqa: E402
from kit2_world import prism  # noqa: E402

OUT = os.path.join(REPO, "assets", "ui", "rewards")
REVIEW = os.path.join(REPO, "docs", "art", "review", "rewards")
TMP = os.path.join(REPO, "art", "export", "ui_rewards_tmp")

INK = (27 / 255, 22 / 255, 38 / 255)  # Theme.palette.ink


def srgb(hex_):
    """'#RRGGBB' -> linear RGBA for shader inputs."""
    c = [int(hex_[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    lin = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return (*lin, 1.0)


# ------------------------------------------------------------------------------------------------
# Scene, materials, lights
# ------------------------------------------------------------------------------------------------


def clear():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)


def setup_scene():
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError as err:
        print("engine fallback:", err)
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    scene.view_settings.exposure = 0.0
    world = bpy.data.worlds.new("RewardWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.05, 0.05, 0.09, 1)
    bg.inputs["Strength"].default_value = 0.6
    scene.world = world
    return scene


def sun(name, rot, color, energy):
    light = bpy.data.lights.new(name, "SUN")
    light.energy = energy
    light.color = color
    light.angle = math.radians(8)
    obj = bpy.data.objects.new(name, light)
    obj.rotation_euler = [math.radians(a) for a in rot]
    bpy.context.scene.collection.objects.link(obj)
    return obj


def point(name, at, color, energy, radius=0.2):
    light = bpy.data.lights.new(name, "POINT")
    light.energy = energy
    light.color = color
    light.shadow_soft_size = radius
    obj = bpy.data.objects.new(name, light)
    obj.location = at
    bpy.context.scene.collection.objects.link(obj)
    return obj


def lights():
    # Key: warm candle light from the upper left front; fill: cool moon from the right; rim: plum.
    sun("Key", (38, -28, -32), (1.0, 0.88, 0.7), 3.6)
    sun("Fill", (60, 30, 110), (0.6, 0.68, 1.0), 0.9)
    sun("Rim", (-120, 0, 150), (0.78, 0.6, 1.0), 1.6)


def material(name, color, rough=0.5, metal=0.0, emit=None, image=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = srgb(color)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = srgb(emit[0])
        bsdf.inputs["Emission Strength"].default_value = emit[1]
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def grain_material(name, low, high, scale=14.0, stretch=6.0, rough=0.7):
    """Painted wood: two tones mixed by a stretched noise (the grain runs along X)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = rough
    coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1.0, stretch, 1.0)
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 3.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = srgb(low)
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = srgb(high)
    nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def obj_from(bm, name, mat, smooth=False):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def transformed(bm, at=(0, 0, 0), rot=(0, 0, 0)):
    m = (
        Matrix.Translation(Vector(at))
        @ Matrix.Rotation(math.radians(rot[2]), 4, "Z")
        @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
        @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
    )
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def ring_solid(outer, inner, z0, z1, top_jitter=None):
    """A closed ring between two closed polylines (same count, XY) from z0 to z1."""
    bm = bmesh.new()
    n = len(outer)
    tops = [z1 + (top_jitter[i] if top_jitter else 0.0) for i in range(n)]
    ob = [bm.verts.new((x, y, z0)) for x, y in outer]
    ot = [bm.verts.new((x, y, tops[i])) for i, (x, y) in enumerate(outer)]
    ib = [bm.verts.new((x, y, z0)) for x, y in inner]
    it = [bm.verts.new((x, y, tops[i])) for i, (x, y) in enumerate(inner)]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((ob[i], ob[j], ot[j], ot[i]))
        bm.faces.new((it[i], it[j], ib[j], ib[i]))
        bm.faces.new((ot[i], ot[j], it[j], it[i]))
        bm.faces.new((ib[i], ib[j], ob[j], ob[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


# ------------------------------------------------------------------------------------------------
# The coin
# ------------------------------------------------------------------------------------------------

COIN_T = 0.3


def coin_radius(theta):
    """A hand-struck, slightly crooked outline with one nick on the upper right."""
    r = 1.0 + 0.03 * math.sin(3 * theta + 0.6) + 0.018 * math.sin(5 * theta + 2.1) + 0.012 * math.sin(9 * theta)
    nick = 0.6  # the nick's angle (radians)
    d = math.atan2(math.sin(theta - nick), math.cos(theta - nick))
    if abs(d) < 0.12:
        r -= 0.07 * (1 - abs(d) / 0.12)
    return r


def build_coin():
    n = 72
    pts = [(coin_radius(2 * math.pi * i / n) * math.cos(2 * math.pi * i / n), coin_radius(2 * math.pi * i / n) * math.sin(2 * math.pi * i / n)) for i in range(n)]
    brass = material("M_CoinBrass", "#C9963F", rough=0.38, metal=0.55)
    rim_mat = material("M_CoinRim", "#D58F48", rough=0.34, metal=0.6)
    patina = material("M_CoinPatina", "#5FB39B", rough=0.7, metal=0.0)
    relief = material("M_CoinRelief", "#E8BE5E", rough=0.3, metal=0.6)
    punch = material("M_CoinPunch", "#2A1A14", rough=0.9)
    parts = []
    # The body (its edge is the coin's thickness), bevelled so it reads chunky.
    body = prism(pts, -COIN_T / 2, COIN_T / 2)
    rim_edges = [e for e in body.edges if len(e.link_faces) == 2 and abs(e.calc_face_angle(0)) > 0.9]
    bmesh.ops.bevel(body, geom=rim_edges, offset=0.05, offset_type="OFFSET", segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
    parts.append(obj_from(body, "CoinBody", brass, smooth=False))
    # The hammered rim: a raised ring whose top wanders (struck by hand).
    rnd = random.Random(7)
    outer = [(x * 0.95, y * 0.95) for x, y in pts]
    inner = [(x * 0.77, y * 0.77) for x, y in pts]
    jitter = [0.014 * math.sin(i * 0.9) + 0.009 * math.sin(i * 2.3 + 1.0) for i in range(n)]  # softly hammered
    parts.append(obj_from(ring_solid(outer, inner, COIN_T / 2 - 0.02, COIN_T / 2 + 0.075, jitter), "CoinRim", rim_mat, smooth=True))
    # The patina field inside the rim.
    field = prism([(x * 0.775, y * 0.775) for x, y in pts], COIN_T / 2 - 0.01, COIN_T / 2 + 0.012)
    parts.append(obj_from(field, "CoinField", patina))
    z = COIN_T / 2 + 0.012
    # The town mark: a crooked little house (a lean, a sagging roof) ...
    house = [(-0.38, -0.46), (0.28, -0.5), (0.22, -0.04), (0.34, -0.03), (-0.08, 0.36), (-0.5, -0.02), (-0.4, -0.04)]
    parts.append(obj_from(prism(house, z - 0.01, z + 0.07), "CoinHouse", relief))
    chimney = [(0.06, 0.18), (0.17, 0.09), (0.2, 0.37), (0.09, 0.4)]
    parts.append(obj_from(prism(chimney, z - 0.01, z + 0.07), "CoinChimney", relief))
    # ... with a door and a lit window punched into it ...
    door = [(-0.2, -0.47), (-0.04, -0.48), (-0.04, -0.25), (-0.12, -0.19), (-0.2, -0.25)]
    parts.append(obj_from(prism(door, z + 0.065, z + 0.085), "CoinDoor", punch))
    win = cyl(0.07, 0.07, 0.02, 10)
    parts.append(obj_from(transformed(win, (0.08, -0.2, z + 0.075)), "CoinWindow", punch))
    # ... and the chimney smoke rolling up into the Curl.
    cp = curl_points(0.05, 0.2, 1.3, 18)
    smoke = tube([Vector((p.x, p.z, 0)) for p in cp], [0.06 * (1 - 0.45 * i / (len(cp) - 1)) for i in range(len(cp))], 6)
    parts.append(obj_from(transformed(smoke, (0.14, 0.39, z + 0.045)), "CoinCurl", relief, smooth=True))
    # The punched crescent (the coin's identity mark), upper left of the field.
    moon = []
    for i in range(17):
        a = math.pi * 0.25 + math.pi * 1.1 * i / 16
        moon.append((0.17 * math.cos(a), 0.17 * math.sin(a)))
    for i in range(16, -1, -1):
        a = math.pi * 0.25 + math.pi * 1.1 * i / 16
        moon.append((0.06 + 0.13 * math.cos(a), 0.035 + 0.13 * math.sin(a)))
    parts.append(obj_from(transformed(prism(moon, z + 0.0, z + 0.03), (-0.42, 0.42, 0)), "CoinMoon", punch))
    return parts


# ------------------------------------------------------------------------------------------------
# The XP tally tag (its face is a painted texture drawn here with numpy)
# ------------------------------------------------------------------------------------------------

TAG_W, TAG_H = 0.82, 1.12


def tag_texture():
    """Parchment with a Moon Blue town seal and a tally of strokes (straight, painted ink)."""
    w, h = 512, 700
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xs / w, ys / h  # v from the top
    rng = np.random.default_rng(3)
    paper = np.array([239, 227, 202], np.float32) / 255
    shade = np.array([205, 186, 150], np.float32) / 255
    fib = (np.sin(xs * 0.9 + np.sin(ys * 0.05) * 6) * 0.5 + 0.5) * 0.04 + rng.random((h, w)).astype(np.float32) * 0.035
    edge = np.clip(np.minimum.reduce([u, 1 - u, v, 1 - v]) / 0.12, 0, 1)
    k = (1 - edge) ** 1.6 * 0.75 + fib
    img = paper[None, None, :] * (1 - k[..., None]) + shade[None, None, :] * k[..., None]
    ink = np.array([47, 95, 168], np.float32) / 255  # Theme.palette.blueInk
    alpha = np.zeros((h, w), np.float32)

    def stroke(points, width):
        nonlocal alpha
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            dx, dy = x1 - x0, y1 - y0
            ll = dx * dx + dy * dy + 1e-6
            t = np.clip(((xs - x0) * dx + (ys - y0) * dy) / ll, 0, 1)
            d = np.hypot(xs - (x0 + t * dx), ys - (y0 + t * dy))
            alpha = np.maximum(alpha, np.clip(width - d, 0, 1))

    def fill(poly):
        nonlocal alpha
        inside = np.zeros((h, w), bool)
        n = len(poly)
        for i in range(n):
            x0, y0 = poly[i]
            x1, y1 = poly[(i + 1) % n]
            cond = (y0 > ys) != (y1 > ys)
            xint = (x1 - x0) * (ys - y0) / (y1 - y0 + 1e-9) + x0
            inside ^= cond & (xs < xint)
        alpha = np.maximum(alpha, inside.astype(np.float32))

    # The seal: a double ring, wobbling like a real stamp.
    cx, cy, r = 256, 300, 150
    ang = np.arctan2(ys - cy, xs - cx)
    rad = np.hypot(xs - cx, ys - cy) / (1 + 0.02 * np.sin(ang * 3 + 1))
    alpha = np.maximum(alpha, np.clip(11 - np.abs(rad - r), 0, 1))
    alpha = np.maximum(alpha, np.clip(4.5 - np.abs(rad - (r - 24)), 0, 1))
    # Inside: three crooked rooftops of the town and the Curl rising over them.
    roofs = [
        [(150, 380), (150, 322), (186, 286), (220, 326), (220, 380)],
        [(214, 380), (214, 300), (262, 246), (306, 296), (306, 380)],
        [(300, 380), (300, 334), (334, 302), (366, 330), (366, 380)],
    ]
    for roof in roofs:
        fill(roof)
    alpha[(ys > 380) & (ys < 392) & (xs > 140) & (xs < 376)] = 1.0
    cp = curl_points(0.0, 52.0, 1.3, 26)
    stroke([(262 + p.x, 236 - p.z) for p in cp], 6.0)
    # Knock the lit windows out of the rooftops (paper shows through).
    for (wx, wy, wr) in ((185, 345, 10), (262, 330, 14), (334, 352, 9)):
        alpha = np.where(np.hypot(xs - wx, ys - wy) < wr, 0.0, alpha)
    # The tally: four strokes and the fifth across them, under the seal.
    jit = np.random.default_rng(9)
    for i in range(4):
        x = 176 + i * 34 + jit.uniform(-3, 3)
        stroke([(x, 498 + jit.uniform(-4, 4)), (x + jit.uniform(-5, 5), 600 + jit.uniform(-4, 4))], 7.0)
    stroke([(158, 590), (318, 506)], 7.5)
    # A second, fainter tally group started (progress toward the next level).
    for i in range(2):
        x = 350 + i * 32
        stroke([(x, 502), (x + 3, 598)], 6.5)
    # Ink soaks unevenly into paper.
    soak = 0.82 + 0.18 * rng.random((h, w)).astype(np.float32)
    a = np.clip(alpha * soak, 0, 1)[..., None]
    img = img * (1 - a) + ink[None, None, :] * a
    rgba = np.concatenate([img, np.ones((h, w, 1), np.float32)], axis=2)
    image = bpy.data.images.new("XP_TagFace", w, h, alpha=True)
    image.pixels = np.flipud(rgba).ravel()  # Blender rows run bottom-up
    image.pack()
    return image


def tag_outline():
    """The tag in XY (centred): clipped top corners, a torn bottom edge."""
    w, h = TAG_W, TAG_H
    rnd = random.Random(14)
    pts = [(-w / 2, h / 2 - 0.2), (-w / 2 + 0.2, h / 2), (w / 2 - 0.2, h / 2), (w / 2, h / 2 - 0.2)]
    pts.append((w / 2, -h / 2 + 0.04))
    steps = 9
    for i in range(1, steps):
        x = w / 2 - w * i / steps
        pts.append((x, -h / 2 + (0.05 if i % 2 else -0.02) + rnd.uniform(-0.025, 0.025)))
    pts.append((-w / 2, -h / 2 + 0.02))
    return pts


def build_tag():
    tex = tag_texture()
    face = material("M_TagFace", "#EFE3CA", rough=0.85, image=tex)
    edge = material("M_TagEdge", "#CDB993", rough=0.9)
    brass = material("M_TagEyelet", "#C9963F", rough=0.35, metal=0.6)
    string = material("M_TagString", "#B9A27A", rough=0.9)
    pts = tag_outline()
    bm = prism(pts, -0.012, 0.012)
    # Subdivide so the paper can bend, then UV the top face from its XY.
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=3, use_grid_fill=True)
    bm.normal_update()
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        top = all(v.co.z > 0.0 for v in f.verts)  # the printed face (the outline winds clockwise)
        f.material_index = 0 if top else 1
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = ((co.x + TAG_W / 2) / TAG_W, (co.y + TAG_H / 2) / TAG_H)
    # A curled lower-right corner and a gentle wave (paper, not a card).
    for vtx in bm.verts:
        x, y = vtx.co.x, vtx.co.y
        corner = max(0.0, (x - 0.05) + (-y - 0.2))
        vtx.co.z += 0.18 * corner ** 2 + 0.025 * math.sin(y * 4.0)
    mesh = bpy.data.meshes.new("XPTag")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(face)
    mesh.materials.append(edge)
    obj = bpy.data.objects.new("XPTag", mesh)
    bpy.context.scene.collection.objects.link(obj)
    parts = [obj]
    # The brass eyelet and the string loop through it.
    ey = TAG_H / 2 - 0.13
    eye = ring_solid(
        [(0.075 * math.cos(2 * math.pi * i / 16), 0.075 * math.sin(2 * math.pi * i / 16)) for i in range(16)],
        [(0.04 * math.cos(2 * math.pi * i / 16), 0.04 * math.sin(2 * math.pi * i / 16)) for i in range(16)],
        0.0,
        0.03,
    )
    parts.append(obj_from(transformed(eye, (0.0, ey, 0.012)), "Eyelet", brass, smooth=True))
    hole = cyl(0.04, 0.04, 0.03, 12)
    parts.append(obj_from(transformed(hole, (0.0, ey, 0.01)), "Hole", material("M_TagHole", "#1B1626", rough=1.0)))
    loop_pts = [Vector((0.0, ey, 0.03)), Vector((-0.06, ey + 0.16, 0.04)), Vector((-0.02, ey + 0.32, 0.03)), Vector((0.09, ey + 0.36, 0.02)), Vector((0.14, ey + 0.22, 0.03)), Vector((0.03, ey + 0.02, 0.03))]
    parts.append(obj_from(tube(loop_pts, 0.016, 6), "String", string, smooth=True))
    return parts


# ------------------------------------------------------------------------------------------------
# The prize board
# ------------------------------------------------------------------------------------------------


def build_board():
    rnd = random.Random(21)
    planks = grain_material("M_Planks", "#2B1F26", "#4E3A3C", scale=9.0, stretch=7.0)
    planks2 = grain_material("M_Planks2", "#33242A", "#5A4244", scale=11.0, stretch=8.0)
    iron = material("M_Iron", "#2C2838", rough=0.45, metal=0.5)
    wax = material("M_Wax", "#E9DCC0", rough=0.6)
    flame = material("M_Flame", "#FFD98A", rough=0.4, emit=("#FFA53A", 3.0))
    parts = []
    # Five planks of uneven width, each a little out of true; the board is 2:1.
    widths = [0.36, 0.3, 0.34, 0.28, 0.32]
    total = sum(widths) + 0.02 * (len(widths) - 1)
    y = total / 2
    for i, wdt in enumerate(widths):
        cy = y - wdt / 2
        x0 = -1.62 + rnd.uniform(-0.1, 0.06)
        x1 = 1.62 + rnd.uniform(-0.06, 0.1)
        tilt = rnd.uniform(-0.035, 0.035)
        poly = [(x0, cy - wdt / 2 - tilt), (x1, cy - wdt / 2 + tilt), (x1 - 0.01, cy + wdt / 2 + tilt), (x0 + 0.01, cy + wdt / 2 - tilt)]
        bm = prism(poly, -0.06, 0.06 + rnd.uniform(-0.01, 0.01))
        e = [ed for ed in bm.edges if len(ed.link_faces) == 2]
        bmesh.ops.bevel(bm, geom=e, offset=0.012, offset_type="OFFSET", segments=1, affect="EDGES", clamp_overlap=True)
        parts.append(obj_from(bm, "Plank%d" % i, planks if i % 2 == 0 else planks2))
        y -= wdt + 0.02
    # Two battens across the back show at the ends; iron corner straps with Curl ends; nails.
    top, bottom = total / 2, -total / 2
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * 1.5, sy * (total / 2 - 0.16)
            strap = prism([(-0.02, -0.06), (0.36, -0.06), (0.36, 0.06), (-0.02, 0.06)], 0.06, 0.1)
            parts.append(obj_from(transformed(strap, (cx - sx * 0.02, cy, 0), (0, 0, 180 if sx > 0 else 0)), "StrapH", iron))
            strap2 = prism([(-0.06, -0.02), (0.06, -0.02), (0.06, 0.3), (-0.06, 0.3)], 0.06, 0.1)
            parts.append(obj_from(transformed(strap2, (cx, cy, 0), (0, 0, 180 if sy > 0 else 0)), "StrapV", iron))
            cp = curl_points(0.0, 0.07, 1.1, 10)
            c = tube([Vector((p.x, p.z, 0)) for p in cp], 0.02, 5)
            parts.append(obj_from(transformed(c, (cx - sx * 0.38, cy - 0.02, 0.09), (0, 0, 0 if sx > 0 else 180)), "StrapCurl", iron, smooth=True))
            for k in range(2):
                n = sphere(0.025, 6, 4)
                parts.append(obj_from(transformed(n, (cx - sx * (0.08 + 0.2 * k), cy, 0.1)), "Nail", iron))
    # Candle stubs on the two top corners, standing on the board's top edge.
    for sx, h in ((-1, 0.26), (1, 0.2)):
        cx = sx * 1.5
        base = top + 0.0
        parts.append(obj_from(transformed(cyl(0.11, 0.13, 0.04, 12), (cx, base + 0.02, 0.0), (90, 0, 0)), "Dish", iron))
        stub = cyl(0.07, 0.065, h, 12)
        parts.append(obj_from(transformed(stub, (cx, base + 0.04 + h / 2, 0.0), (-90, 0, 0)), "Candle", wax, smooth=True))
        fl = sphere(0.04, 8, 6)
        bmesh.ops.scale(fl, vec=(1.0, 1.9, 1.0), verts=fl.verts)
        parts.append(obj_from(transformed(fl, (cx, base + 0.04 + h + 0.07, 0.0)), "Flame", flame, smooth=True))
        point("CandleLight", (cx, base + h + 0.1, 0.25), (1.0, 0.75, 0.42), 8.0, 0.05)
    return parts, (top, bottom)


# ------------------------------------------------------------------------------------------------
# Rendering and the ink finish
# ------------------------------------------------------------------------------------------------


def camera(scale, centre=(0.0, 0.0)):
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = scale
    cam = bpy.data.objects.new("Cam", cam_data)
    cam.location = (centre[0], centre[1], 10.0)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    return cam


def render(name, size):
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = size
    os.makedirs(TMP, exist_ok=True)
    path = os.path.join(TMP, name + ".png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    return np.flipud(px)  # top row first


def dilate(mask, radius):
    out = mask.copy()
    r = int(math.ceil(radius))
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy > radius * radius:
                continue
            shifted = np.roll(np.roll(mask, dy, axis=0), dx, axis=1)
            out = np.maximum(out, shifted)
    return out


def ink_finish(px, outline, shadow=0.0):
    """The ink outline around the alpha (and an optional offset ink shadow), straight alpha."""
    a = px[..., 3]
    soft = np.clip(dilate(a, outline), 0, 1)
    rgb = px[..., :3] * a[..., None] + np.array(INK)[None, None, :] * (1 - a[..., None])
    alpha = np.maximum(a, soft)
    if shadow > 0:
        off = int(round(shadow))
        sh = np.roll(np.roll(soft, off, axis=0), off, axis=1) * 0.35
        rgb = rgb * alpha[..., None] + np.array(INK)[None, None, :] * sh[..., None] * (1 - alpha[..., None])
        alpha = np.maximum(alpha, sh)
        rgb = rgb / np.maximum(alpha[..., None], 1e-6)
    return np.concatenate([np.clip(rgb, 0, 1), alpha[..., None]], axis=2)


def downsample(px, factor):
    h, w = px.shape[0] // factor, px.shape[1] // factor
    pre = px.copy()
    pre[..., :3] *= pre[..., 3:4]
    small = pre.reshape(h, factor, w, factor, 4).mean(axis=(1, 3))
    a = small[..., 3:4]
    small[..., :3] = np.where(a > 1e-6, small[..., :3] / np.maximum(a, 1e-6), 0)
    return small


def save_png(px, path):
    h, w = px.shape[:2]
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    img.pixels = np.flipud(px).ravel()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def pose(parts, rot):
    for o in parts:
        o.rotation_euler = [math.radians(a) for a in rot]


def hide(parts, hidden):
    for o in parts:
        o.hide_render = hidden


def review_sheet(prints):
    """Each print at 16, 24, 32, 64 px and full, on paper and on night (nearest-free box resize)."""
    paper = np.array([239, 227, 202], np.float32) / 255
    night = np.array([21, 24, 39], np.float32) / 255
    W, H = 1600, 900
    sheet = np.zeros((H, W, 4), np.float32)
    sheet[..., 3] = 1
    sheet[: H // 2, :, :3] = paper
    sheet[H // 2 :, :, :3] = night

    def resize(px, size):
        """Area-average resize to `size` px tall (what a GPU's minified texture roughly shows)."""
        h, w = px.shape[:2]
        tw = max(1, int(round(size * w / h)))
        pre = px.copy()
        pre[..., :3] *= pre[..., 3:4]
        ii = np.zeros((h + 1, w + 1, 4), np.float64)
        ii[1:, 1:] = pre.cumsum(axis=0).cumsum(axis=1)
        y = np.linspace(0, h, size + 1).astype(int)
        x = np.linspace(0, w, tw + 1).astype(int)
        y0, y1, x0, x1 = y[:-1][:, None], y[1:][:, None], x[:-1][None, :], x[1:][None, :]
        total = ii[y1, x1] - ii[y0, x1] - ii[y1, x0] + ii[y0, x0]
        area = ((y1 - y0) * (x1 - x0))[..., None]
        out = (total / np.maximum(area, 1)).astype(np.float32)
        a = out[..., 3:4]
        out[..., :3] = np.where(a > 1e-6, out[..., :3] / np.maximum(a, 1e-6), 0)
        return out

    def paste(px, x, y):
        h, w = px.shape[:2]
        region = sheet[y : y + h, x : x + w]
        a = px[..., 3:4]
        region[..., :3] = region[..., :3] * (1 - a) + px[..., :3] * a

    for half, y0 in ((0, 0), (1, H // 2)):
        x = 30
        for name in ("reward_coin_icon", "reward_xp_icon"):
            for size in (16, 24, 32, 64):
                paste(resize(prints[name], size), x, y0 + 40)
                x += size + 22
            x += 30
        paste(resize(prints["reward_coin_hero"], 180), 30, y0 + 160)
        paste(resize(prints["reward_xp_hero"], 180), 230, y0 + 160)
        board = prints["reward_board"]
        paste(resize(board, 330), 440, y0 + 60)
        paste(resize(prints["reward_coin_hero"], 120), 560, y0 + 160)
        paste(resize(prints["reward_xp_hero"], 120), 700, y0 + 150)
    save_png(sheet, os.path.join(REVIEW, "RewardArt_Review.png"))


def main():
    if not bpy.app.background:
        raise SystemExit("build_reward_art.py: run in background Blender only (blender -b --factory-startup)")
    clear()
    setup_scene()
    lights()
    prints = {}
    coin = build_coin()
    tag = build_tag()
    hide(tag, True)
    # The coin icon: nearly face-on, a fat outline (it must read at 16 px).
    pose(coin, (-12, 8, 0))
    camera(2.55)
    prints["reward_coin_icon"] = downsample(ink_finish(render("coin_icon", (512, 512)), 26), 4)
    # The coin hero: tilted to show its thickness and the hammered rim.
    pose(coin, (-34, 16, -10))
    prints["reward_coin_hero"] = downsample(ink_finish(render("coin_hero", (1024, 1024)), 14, shadow=10), 2)
    hide(coin, True)
    hide(tag, False)
    pose(tag, (-8, 6, -7))
    camera(1.55, (0.0, 0.06))
    prints["reward_xp_icon"] = downsample(ink_finish(render("xp_icon", (512, 512)), 24), 4)
    pose(tag, (-16, 14, -11))
    prints["reward_xp_hero"] = downsample(ink_finish(render("xp_hero", (1024, 1024)), 14, shadow=10), 2)
    hide(tag, True)
    board, (top, bottom) = build_board()
    cam = camera(4.4, (0.0, 0.2))
    prints["reward_board"] = downsample(ink_finish(render("board", (2048, 1024)), 8), 2)
    bpy.data.objects.remove(cam)
    for name, px in prints.items():
        save_png(px, os.path.join(OUT, name + ".png"))
        print(f"REWARD ART {name}: {px.shape[1]}x{px.shape[0]}")
    review_sheet(prints)
    print("REWARD ART DONE")


if __name__ == "__main__":
    main()
