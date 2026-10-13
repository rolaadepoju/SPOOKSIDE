"""Crooked Suburb environment kit, pass 1. Background Blender only:

  blender -b --factory-startup --python tools/blender/environment/crooked_suburb/build_kit.py

Builds the first modular kit for THE CROOKED SUBURB (art-bible §9, §17): storybook houses with
leaning storeys, sagging roofs, tapered chimneys and round/keyhole windows; the crooked bell tower
and the pumpkin shrine (hero landmarks); lamp post, fences, gravestones, spiral tree, sign,
pumpkin cluster, curl bench, hedge, crypt and the old gate to the woods.

Material language: ONE shared painted-gradient palette atlas for the whole kit (16 swatches,
1024², colour + roughness + emissive), so every kit mesh is a single SurfaceAppearance and the
kit reads as one family. Faces are UV'd into their swatch with the gradient running up the
asset's height (darker base, lighter top: painted large-form shading). Glowing saturated orange
is NOT used (reserved for the objective); windows glow candle-yellow.

Units: 1 Blender unit = 1 stud, Z up, ground at Z = 0, origin at the base centre, front = -Y.
Writes:
  art/blender/environment/crooked_suburb/CS_Kit.blend         (source, LFS)
  art/textures/environment/crooked_suburb/CS_Kit_*.png         (atlas, LFS)
  art/export/environment/crooked_suburb/<asset>.fbx            (gitignored, regenerated)
  art/renders/environment/crooked_suburb/*.png                 (review renders, LFS)
  assets/environment/crooked_suburb/manifest.json              (validation + import data)
"""

import json
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import validate_skin  # noqa: E402  (inward_islands)

BLEND = os.path.join(REPO, "art", "blender", "environment", "crooked_suburb", "CS_Kit.blend")
TEX_DIR = os.path.join(REPO, "art", "textures", "environment", "crooked_suburb")
EXPORT_DIR = os.path.join(REPO, "art", "export", "environment", "crooked_suburb")
RENDER_DIR = os.path.join(REPO, "art", "renders", "environment", "crooked_suburb")
MANIFEST = os.path.join(REPO, "assets", "environment", "crooked_suburb", "manifest.json")

ATLAS = 1024
GRID = 4
MARGIN = 0.08  # of a cell, so mip filtering never bleeds into the neighbour swatch

# Swatches: (name, bottom RGB, top RGB, roughness, emissive)
SWATCHES = [
    ("plum_siding", (52, 36, 66), (112, 84, 128), 0.6, False),
    ("teal_plaster", (32, 56, 64), (78, 112, 114), 0.62, False),
    ("ink_shingle", (30, 22, 42), (72, 54, 90), 0.55, False),
    ("aged_cream", (150, 132, 112), (232, 216, 186), 0.5, False),
    ("dark_wood", (40, 28, 30), (92, 68, 60), 0.66, False),
    ("charcoal_iron", (24, 22, 32), (70, 64, 84), 0.42, False),
    ("moss_stone", (62, 66, 64), (128, 132, 118), 0.75, False),
    ("moss_foliage", (24, 44, 40), (70, 104, 82), 0.7, False),
    ("plum_bark", (40, 28, 36), (96, 70, 72), 0.72, False),
    ("candle_glow", (214, 128, 52), (255, 196, 112), 0.3, True),
    ("muted_pumpkin", (122, 66, 34), (178, 108, 58), 0.55, False),
    ("old_gold", (96, 72, 42), (176, 140, 84), 0.45, False),
    ("door_plum", (70, 24, 40), (128, 56, 70), 0.55, False),
    ("bone_stone", (124, 120, 112), (204, 198, 182), 0.68, False),
    ("bell_bronze", (84, 74, 52), (160, 146, 104), 0.4, False),
    ("sign_teal", (34, 82, 88), (86, 146, 140), 0.55, False),
]
S = {name: i for i, (name, *_rest) in enumerate(SWATCHES)}

ORGANIC = {S["moss_foliage"], S["plum_bark"], S["muted_pumpkin"], S["bell_bronze"]}

random.seed(1031)


# ------------------------------------------------------------------------------------------------
# Atlas
# ------------------------------------------------------------------------------------------------


def srgb_to_linear(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def build_atlas():
    color = np.zeros((ATLAS, ATLAS, 4), dtype=np.float32)
    rough = np.zeros((ATLAS, ATLAS, 4), dtype=np.float32)
    emit = np.zeros((ATLAS, ATLAS, 4), dtype=np.float32)
    cell = ATLAS // GRID
    ys = np.linspace(0, 1, cell)[:, None]
    xs = np.linspace(0, 1, cell)[None, :]
    rng = np.random.default_rng(7)
    for i, (_name, low, high, r, glow) in enumerate(SWATCHES):
        col, row = i % GRID, i // GRID
        lo, hi = srgb_to_linear(np.array(low, float)), srgb_to_linear(np.array(high, float))
        # Painted gradient: an ease so the base darkens quickly (grounding) and the top glows.
        t = ys ** 0.8
        # Brush streaks: soft horizontal bands and a few vertical drags, never noise-fine.
        phase = rng.uniform(0, 6.28, 3)
        streak = (
            0.035 * np.sin(ys * 9.0 + phase[0])
            + 0.02 * np.sin(ys * 23.0 + xs * 2.0 + phase[1])
            + 0.015 * np.sin(xs * 13.0 + ys * 3.0 + phase[2])
        )
        shade = np.clip(t + streak, 0, 1)
        block = lo[None, None, :] * (1 - shade[..., None]) + hi[None, None, :] * shade[..., None]
        y0, x0 = row * cell, col * cell
        color[y0 : y0 + cell, x0 : x0 + cell, :3] = block
        rough[y0 : y0 + cell, x0 : x0 + cell, :3] = r + 0.03 * np.sin(ys * 17 + phase[0])
        if glow:
            emit[y0 : y0 + cell, x0 : x0 + cell, :3] = 0.55 + 0.25 * shade[..., None]
    for a in (color, rough, emit):
        a[..., 3] = 1.0
    return color, rough, emit


def save_image(name, pixels, srgb):
    os.makedirs(TEX_DIR, exist_ok=True)
    img = bpy.data.images.new(name, ATLAS, ATLAS, alpha=False)
    if srgb:
        rgb = pixels[..., :3]
        pixels = pixels.copy()
        pixels[..., :3] = np.where(
            rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055
        )
    img.pixels = np.clip(pixels, 0, 1).ravel()
    path = os.path.join(TEX_DIR, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.filepath = path
    img.source = "FILE"
    img.reload()
    if not srgb:
        img.colorspace_settings.name = "Non-Color"
    return img


def kit_material(color_img, rough_img, emit_img):
    mat = bpy.data.materials.new("M_CS_Kit")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    c = nt.nodes.new("ShaderNodeTexImage")
    c.image = color_img
    nt.links.new(c.outputs["Color"], bsdf.inputs["Base Color"])
    r = nt.nodes.new("ShaderNodeTexImage")
    r.image = rough_img
    nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    e = nt.nodes.new("ShaderNodeTexImage")
    e.image = emit_img
    nt.links.new(e.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 0.9
    return mat


# ------------------------------------------------------------------------------------------------
# Geometry helpers (each returns a temporary bmesh; Asset.add places it with a swatch)
# ------------------------------------------------------------------------------------------------


def box(sx, sy, sz, bevel=0.0, segments=1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel,
            offset_type="OFFSET",
            segments=segments,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    return bm


def cyl(r1, r2, depth, segments=16, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segments, radius1=r1, radius2=r2, depth=depth
    )
    if bevel > 0:
        rim = [e for e in bm.edges if len(e.link_faces) == 2 and abs(e.calc_face_angle(0)) > 0.6]
        bmesh.ops.bevel(
            bm, geom=rim, offset=bevel, offset_type="OFFSET", segments=1, profile=0.5,
            affect="EDGES", clamp_overlap=True,
        )
    return bm


def sphere(r, u=12, v=8):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r)
    return bm


def blob(r, subdivisions=2, squash=(1, 1, 0.75), wobble=0.12, seed=0):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=r)
    rnd = random.Random(seed)
    for v in bm.verts:
        n = v.co.normalized()
        k = 1 + wobble * (math.sin(n.x * 5 + seed) * math.cos(n.y * 4) + rnd.uniform(-0.3, 0.3))
        v.co = Vector((n.x * r * k * squash[0], n.y * r * k * squash[1], n.z * r * k * squash[2]))
    return bm


def deform(bm, taper=(1.0, 1.0), lean=(0.0, 0.0), twist=0.0, sag=0.0):
    """Crooked silhouettes: taper the top, lean it, twist about Z, sag the middle of the top."""
    zs = [v.co.z for v in bm.verts]
    z0, z1 = min(zs), max(zs)
    h = max(z1 - z0, 1e-6)
    xs = [v.co.x for v in bm.verts]
    half = max(max(xs) - min(xs), 1e-6) / 2
    for v in bm.verts:
        t = (v.co.z - z0) / h
        x = v.co.x * (1 + (taper[0] - 1) * t)
        y = v.co.y * (1 + (taper[1] - 1) * t)
        a = math.radians(twist) * t
        x, y = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
        z = v.co.z - sag * t * (1 - (v.co.x / half) ** 2) if sag else v.co.z
        v.co = Vector((x + lean[0] * t, y + lean[1] * t, z))
    return bm


def tube(points, radii, sides=8):
    """Swept tube along a polyline (the Curl motif, branches, iron work). Closed with caps."""
    bm = bmesh.new()
    rings = []
    prev_normal = None
    for i, p in enumerate(points):
        if i == 0:
            tangent = (points[1] - p).normalized()
        elif i == len(points) - 1:
            tangent = (p - points[i - 1]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()
        if prev_normal is None:
            helper = Vector((0, 0, 1)) if abs(tangent.z) < 0.9 else Vector((1, 0, 0))
            normal = tangent.cross(helper).normalized()
        else:
            normal = (prev_normal - tangent * prev_normal.dot(tangent)).normalized()
        prev_normal = normal
        binormal = tangent.cross(normal)
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        ring = []
        for s in range(sides):
            a = 2 * math.pi * s / sides
            ring.append(bm.verts.new(p + (normal * math.cos(a) + binormal * math.sin(a)) * r))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for s in range(sides):
            bm.faces.new((a[s], a[(s + 1) % sides], b[(s + 1) % sides], b[s]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return bm


def curl_points(stem=1.0, radius=0.5, turns=1.15, n=22, start=Vector((0, 0, 0))):
    """The SPOOKSIDE Curl: a stem rising then rolling over into a tightening spiral (XZ plane)."""
    pts = [start + Vector((0, 0, stem * i / 4)) for i in range(4)]
    top = start + Vector((0, 0, stem))
    centre = top + Vector((radius, 0, 0))
    for i in range(n + 1):
        t = i / n
        a = math.pi - t * turns * 2 * math.pi
        r = radius * (1 - 0.72 * t)
        pts.append(centre + Vector((r * math.cos(a), 0, r * math.sin(a))))
    return pts


def curl(stem, radius, thickness, turns=1.15, sides=6):
    pts = curl_points(stem, radius, turns)
    radii = [thickness * (1 - 0.55 * i / (len(pts) - 1)) for i in range(len(pts))]
    return tube(pts, radii, sides)


class Asset:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.sockets = {}
        self.pivot = "base"  # "hinge": the origin is a swing pivot, not the ground

    def add(self, part, swatch, at=(0, 0, 0), rot=(0, 0, 0)):
        for f in part.faces:
            f.material_index = S[swatch] if isinstance(swatch, str) else swatch
        m = (
            Matrix.Translation(Vector(at))
            @ Matrix.Rotation(math.radians(rot[2]), 4, "Z")
            @ Matrix.Rotation(math.radians(rot[1]), 4, "Y")
            @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
        )
        bmesh.ops.transform(part, matrix=m, verts=part.verts)
        mesh = bpy.data.meshes.new("_tmp")
        part.to_mesh(mesh)
        part.free()
        self.bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)

    def socket(self, name, at):
        self.sockets[name] = tuple(round(c, 3) for c in at)


# ------------------------------------------------------------------------------------------------
# Shared house pieces (the modular kit: walls, roofs, windows, doors, porch, chimney)
# ------------------------------------------------------------------------------------------------


def round_window(a, x, z, y_face, r=1.25, rot_z=0):
    """A round carved-light window on the wall plane y = y_face (front faces -Y)."""
    frame = cyl(r + 0.28, r + 0.28, 0.5, 18)
    a.add(frame, "aged_cream", (x, y_face - 0.12, z), (90, 0, rot_z))
    glass = cyl(r, r, 0.12, 18)
    a.add(glass, "candle_glow", (x, y_face - 0.4, z), (90, 0, rot_z))
    bar = box(0.12, 0.14, r * 2)
    a.add(bar, "charcoal_iron", (x, y_face - 0.5, z), (0, 0, rot_z))


def keyhole_window(a, x, z, y_face):
    """Keyhole window: a round head over a flared slot, in a cream frame (art-bible §9)."""
    a.add(cyl(1.1, 1.1, 0.5, 18), "aged_cream", (x, y_face - 0.12, z + 0.9), (90, 0, 0))
    slot = deform(box(1.5, 0.5, 2.2), taper=(0.55, 1.0))
    a.add(slot, "aged_cream", (x, y_face - 0.12, z - 0.4), (180, 0, 0))
    a.add(cyl(0.8, 0.8, 0.12, 18), "candle_glow", (x, y_face - 0.4, z + 0.9), (90, 0, 0))
    glow = deform(box(1.05, 0.12, 1.9), taper=(0.5, 1.0))
    a.add(glow, "candle_glow", (x, y_face - 0.42, z - 0.35), (180, 0, 0))


def arched_door(a, x, z0, y_face, w=2.4, h=3.8):
    a.add(box(w + 0.6, 0.45, h + 0.3, bevel=0.06), "aged_cream", (x, y_face - 0.1, z0 + h / 2))
    a.add(cyl(w / 2 + 0.3, w / 2 + 0.3, 0.45, 16), "aged_cream", (x, y_face - 0.1, z0 + h), (90, 0, 0))
    a.add(box(w, 0.3, h, bevel=0.05), "door_plum", (x, y_face - 0.3, z0 + h / 2))
    a.add(cyl(w / 2, w / 2, 0.3, 16), "door_plum", (x, y_face - 0.3, z0 + h), (90, 0, 0))
    a.add(sphere(0.16, 8, 6), "old_gold", (x + w * 0.3, y_face - 0.55, z0 + h * 0.45))


def gable_roof(a, length, depth, base_z, rise, overhang=1.0, sag=0.8, skew=0.4, swatch="ink_shingle"):
    """A sagging gable: ridge along X, crooked (one end higher), solidified shingle slab."""
    bm = bmesh.new()
    hl, hd = length / 2 + overhang * 0.6, depth / 2 + overhang
    cols = 9
    grid = []
    for row, (y, z) in enumerate(((-hd, base_z - 0.3), (0, base_z + rise), (hd, base_z - 0.3))):
        line = []
        for c in range(cols):
            t = c / (cols - 1)
            x = -hl + 2 * hl * t
            zz = z
            if row == 1:
                zz -= sag * math.sin(math.pi * t)  # the ridge sags in the middle
                zz += skew * (t - 0.5) * 2  # and one end sits higher (crooked)
            line.append(bm.verts.new((x, y, zz)))
        grid.append(line)
    for r in range(2):
        for c in range(cols - 1):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.45)
    a.add(bm, swatch)
    # Attic gable wall under the roof (closed prism).
    prism = bmesh.new()
    tri = [(-depth / 2, base_z), (0, base_z + rise - sag - 0.3), (depth / 2, base_z)]
    left = [prism.verts.new((-length / 2, y, z)) for y, z in tri]
    right = [prism.verts.new((length / 2, y, z)) for y, z in tri]
    prism.faces.new(left)
    prism.faces.new(list(reversed(right)))
    for i in range(3):
        j = (i + 1) % 3
        prism.faces.new((left[j], left[i], right[i], right[j]))
    return prism


def chimney(a, x, y, z0, height):
    stack = deform(box(1.7, 1.7, height, bevel=0.08), taper=(0.7, 0.7), lean=(0.5, 0.2), twist=9)
    a.add(stack, "moss_stone", (x, y, z0 + height / 2))
    a.add(box(1.6, 1.6, 0.35, bevel=0.06), "aged_cream", (x + 0.5, y + 0.2, z0 + height + 0.1))
    a.add(curl(0.5, 0.35, 0.07), "charcoal_iron", (x + 0.5, y + 0.2, z0 + height + 0.25))


def porch(a, x, y_face, width=6.0, depth=3.2):
    """Porch: two steps, a deck, two crooked posts and a little curled-bracket roof."""
    a.add(box(width, depth, 0.5, bevel=0.05), "dark_wood", (x, y_face - depth / 2, 1.0))
    for i, h in enumerate((0.5, 0.25)):
        a.add(box(width * 0.6, 0.9, h, bevel=0.04), "moss_stone", (x, y_face - depth - 0.45 - i * 0.9, h / 2))
    for side in (-1, 1):
        post = deform(box(0.4, 0.4, 4.2), lean=(0.15 * side, 0))
        a.add(post, "dark_wood", (x + side * (width / 2 - 0.4), y_face - depth + 0.4, 3.3))
        a.add(curl(0.2, 0.5, 0.08), "charcoal_iron", (x + side * (width / 2 - 0.4), y_face - depth + 0.4, 4.8), (0, 0, 90 if side < 0 else -90))
    roof = deform(box(width + 1.2, depth + 0.6, 0.35, bevel=0.06), lean=(0, 0.0), sag=0.25)
    a.add(roof, "ink_shingle", (x, y_face - depth / 2 + 0.2, 5.6), (-9, 0, 0))


# ------------------------------------------------------------------------------------------------
# Assets
# ------------------------------------------------------------------------------------------------


def house_a():
    a = Asset("CS_House_A")
    a.add(box(16.4, 14.4, 1.0, bevel=0.1), "moss_stone", (0, 0, 0.5))
    lower = deform(box(16, 14, 8, bevel=0.15), taper=(0.97, 0.98))
    a.add(lower, "plum_siding", (0, 0, 5.0))
    a.add(box(16.6, 14.6, 0.5, bevel=0.08), "aged_cream", (0, 0, 9.1))
    upper = deform(box(15, 13, 7.2, bevel=0.15), lean=(0.8, 0.2), twist=2.5)
    a.add(upper, "plum_siding", (0.3, 0, 13.0), (0, 0, 2.5))
    prism = gable_roof(a, 15.4, 13.2, 16.6, 7.0, overhang=1.1, sag=0.9, skew=0.5)
    a.add(prism, "plum_siding", (0.6, 0, 0), (0, 0, 2.5))
    chimney(a, 4.6, 2.5, 18.0, 8.5)
    fy = -7.0
    round_window(a, -4.6, 5.0, fy)
    round_window(a, 4.6, 5.0, fy)
    keyhole_window(a, -3.2, 13.0, fy + 0.5)
    round_window(a, 3.6, 13.2, fy + 0.5, r=1.1)
    round_window(a, 0.6, 19.3, -5.0, r=0.8)  # attic
    for side in (-1, 1):
        a.add(box(0.5, 2.6, 3.0, bevel=0.06), "teal_plaster", (side * 8.1, 0, 5.0))
        round_window(a, side * 8.05, 5.0, 0, r=1.0, rot_z=90 * side)
    arched_door(a, 0, 1.0, fy, w=2.4, h=3.9)
    porch(a, 0, fy, 6.2, 3.2)
    for x in (-7.8, 7.8):
        a.add(box(0.4, 0.4, 16.0, bevel=0.05), "aged_cream", (x, -7.15, 8.6))
    a.add(curl(0.6, 0.6, 0.1), "charcoal_iron", (-6.8, -6.8, 22.4))  # roof finial
    return a


def house_b():
    a = Asset("CS_House_B")
    a.add(box(12.4, 12.4, 1.0, bevel=0.1), "moss_stone", (0, 0, 0.5))
    body = deform(box(12, 12, 19, bevel=0.15), taper=(0.9, 0.92), lean=(1.2, 0.4), twist=4)
    a.add(body, "teal_plaster", (0, 0, 10.5))
    for z in (7.4, 13.8):
        band = deform(box(12.5, 12.5, 0.45, bevel=0.06), lean=(1.2 * (z - 1) / 19, 0.4 * (z - 1) / 19))
        a.add(band, "aged_cream", (1.2 * (z - 1) / 19, 0.4 * (z - 1) / 19, z))
    roof = deform(cyl(9.6, 0.4, 9.0, 4), lean=(-1.0, 0.6), twist=8)
    a.add(roof, "ink_shingle", (1.2, 0.4, 24.4), (0, 0, 45))
    a.add(curl(0.9, 0.7, 0.14), "charcoal_iron", (0.2, 1.0, 28.6))
    # Turret with a witch-hat cone at the front-left corner.
    a.add(deform(cyl(2.4, 2.2, 15, 14, bevel=0.06), lean=(-0.3, 0)), "plum_siding", (-5.4, -5.4, 10.5))
    hat = deform(cyl(3.3, 0.25, 8.5, 14), lean=(-1.4, -0.6), twist=20)
    a.add(hat, "ink_shingle", (-5.7, -5.4, 22.2))
    a.add(curl(0.4, 0.55, 0.1), "charcoal_iron", (-7.1, -6.0, 26.4))
    round_window(a, -5.6, 14.0, -7.5, r=0.9)
    fy = -6.0
    for z in (4.0, 10.6, 16.6):
        keyhole_window(a, 2.6 + (z - 1) / 19 * 1.2, z, fy + 0.25)
    round_window(a, -1.6 + 0.9, 17.2, fy + 0.4, r=0.85)
    arched_door(a, -1.2, 1.0, fy, w=2.2, h=3.6)
    porch(a, -1.2, fy, 5.0, 2.8)
    chimney(a, 3.6, 3.0, 20.0, 7.5)
    return a


def bell_tower():
    """The Crooked Bell Tower, hero landmark: a leaning, twisting plaster shaft with stone
    buttresses, a clock stuck at a crooked hour, a curled iron balcony, an open belfry with the
    bell and a twisted spire ending in a curl. Silhouette reads against the moon in the intro."""
    a = Asset("CS_BellTower")
    lean_x, lean_y, height = 1.5, -0.4, 24.0

    def at(z, x=0.0, y=0.0):
        t = (z - 2.0) / height
        return (x * (1 - 0.22 * t) + lean_x * t, y * (1 - 0.22 * t) + lean_y * t, z)

    a.add(box(15.5, 15.5, 2.0, bevel=0.15), "moss_stone", (0, 0, 1.0))
    shaft = deform(box(13, 13, height, bevel=0.2), taper=(0.78, 0.78), lean=(lean_x, lean_y), twist=5)
    a.add(shaft, "teal_plaster", (0, 0, 2.0 + height / 2))
    # Stone buttresses on the corners, leaning with the shaft.
    for sx in (-1, 1):
        for sy in (-1, 1):
            b = deform(box(2.2, 2.2, height - 2, bevel=0.12), taper=(0.6, 0.6), lean=(lean_x * 0.9, lean_y * 0.9))
            a.add(b, "moss_stone", (sx * 6.2, sy * 6.2, 2.0 + (height - 2) / 2))
    for z in (2.6, 14.0, 25.4):
        w = 13.6 * (1 - 0.22 * (z - 2) / height)
        a.add(box(w, w, 0.6, bevel=0.08), "aged_cream", at(z))
    # Clock on the front face (front = -Y), dial proud of the leaning wall.
    zc = 19.0
    fx, fy, _ = at(zc, 0.0, -6.5)
    a.add(cyl(3.4, 3.4, 0.5, 28), "aged_cream", (fx, fy - 0.45, zc), (90, 0, 0))
    a.add(cyl(2.9, 2.9, 0.2, 28), "bone_stone", (fx, fy - 0.75, zc), (90, 0, 0))
    for i in range(12):
        ang = math.radians(i * 30)
        a.add(box(0.22, 0.2, 0.5 if i % 3 else 0.8), "charcoal_iron", (fx + math.sin(ang) * 2.4, fy - 0.86, zc + math.cos(ang) * 2.4), (0, -i * 30, 0))
    a.add(box(0.28, 0.2, 2.3), "charcoal_iron", (fx + 0.5, fy - 0.95, zc + 0.9), (0, 28, 0))
    a.add(box(0.24, 0.2, 1.5), "charcoal_iron", (fx - 0.55, fy - 0.95, zc + 0.35), (0, -62, 0))
    a.add(sphere(0.3, 8, 6), "old_gold", (fx, fy - 1.0, zc))
    # Slit windows on the sides, glowing.
    for side in (-1, 1):
        for z in (8.0, 14.5):
            sx, sy, _ = at(z, side * 6.4, 0.0)
            a.add(box(0.4, 1.0, 2.6, bevel=0.08), "aged_cream", (sx + side * 0.15, sy, z))
            a.add(box(0.2, 0.6, 2.1), "candle_glow", (sx + side * 0.3, sy, z))
    dx, dy, _ = at(2.0, 0.0, -6.5)
    arched_door(a, dx, 2.0, dy, w=3.0, h=4.6)
    # Curled iron balcony around the belfry deck.
    bx, by, _ = at(26.0)
    a.add(box(12.6, 12.6, 0.6, bevel=0.08), "dark_wood", (bx, by, 26.4))
    ring = [Vector((bx + math.cos(t) * 7.0, by + math.sin(t) * 7.0, 27.6)) for t in [i / 24 * 2 * math.pi for i in range(25)]]
    a.add(tube(ring, 0.1, 5), "charcoal_iron")
    for i in range(12):
        t = i / 12 * 2 * math.pi
        a.add(curl(0.5, 0.32, 0.06, turns=1.0, sides=5), "charcoal_iron", (bx + math.cos(t) * 7.0, by + math.sin(t) * 7.0, 26.7), (0, 0, math.degrees(t)))
    # Belfry: leaning posts joined by arches, the bell hanging inside.
    for sx in (-1, 1):
        for sy in (-1, 1):
            post = deform(box(1.0, 1.0, 6.4, bevel=0.06), lean=(-0.3 * sx, -0.3 * sy))
            a.add(post, "dark_wood", (bx + sx * 4.9, by + sy * 4.9, 29.9))
    for k in range(4):
        rot = k * 90
        arch = [Vector((-4.9 + 9.8 * t, 0, 32.4 + 1.2 * math.sin(math.pi * t))) for t in [i / 12 for i in range(13)]]
        mesh = tube(arch, 0.3, 6)
        a.add(mesh, "dark_wood", (bx + (0 if k % 2 else 0), by, 0), (0, 0, rot))
    bell = cyl(2.6, 1.2, 3.0, 20)
    a.add(bell, "bell_bronze", (bx, by, 29.4))
    a.add(sphere(1.25, 16, 8), "bell_bronze", (bx, by, 30.8))
    a.add(cyl(2.7, 2.7, 0.3, 20), "bell_bronze", (bx, by, 27.9))
    a.add(box(0.5, 9.8, 0.5), "dark_wood", (bx, by, 32.6))
    # Twisted spire with a curl at the tip and a little dormer.
    spire = deform(cyl(8.6, 0.3, 11.5, 4), lean=(-1.8, 0.9), twist=18)
    a.add(spire, "ink_shingle", (bx, by, 38.8), (0, 0, 45))
    a.add(deform(box(1.6, 1.4, 2.0, bevel=0.06), lean=(0, 0)), "ink_shingle", (bx, by - 4.0, 35.6), (-20, 0, 0))
    round_window(a, bx, 35.7, by - 4.7, r=0.5)
    a.add(curl(1.4, 1.1, 0.18), "charcoal_iron", (bx - 1.8, by + 0.9, 44.4))
    a.socket("BellSocket", (bx, by, 30.0))
    return a


def pumpkin_shrine():
    """Objective staging: a two-tier dais, a gold ring the pumpkin rests in, four curled iron
    cradle arms and four candle posts. The pumpkin home sits at Z 1.1 on the ring."""
    a = Asset("CS_PumpkinShrine")
    a.add(cyl(8.0, 7.8, 0.6, 32, bevel=0.08), "moss_stone", (0, 0, 0.3))
    a.add(cyl(6.6, 6.4, 0.4, 32, bevel=0.06), "bone_stone", (0, 0, 0.8))
    a.add(cyl(1.7, 1.7, 0.12, 24), "old_gold", (0, 0, 1.06))
    for i in range(4):
        ang = 45 + i * 90
        arm = curl(2.2, 0.8, 0.16, turns=1.25, sides=7)
        a.add(arm, "charcoal_iron", (math.cos(math.radians(ang)) * 2.0, math.sin(math.radians(ang)) * 2.0, 1.0), (0, 0, ang + 180))
    for i in range(4):
        ang = math.radians(i * 90)
        x, y = math.cos(ang) * 5.6, math.sin(ang) * 5.6
        a.add(deform(box(0.55, 0.55, 1.5, bevel=0.05), lean=(0.1, 0)), "moss_stone", (x, y, 1.75))
        a.add(cyl(0.22, 0.2, 0.7, 10), "aged_cream", (x, y, 2.85))
        a.add(deform(cyl(0.14, 0.02, 0.45, 8), lean=(0.05, 0)), "candle_glow", (x, y, 3.42))
    a.socket("PumpkinHome", (0, 0, 1.1))
    a.socket("ObjectiveLight", (0, 0, 4.0))
    return a


def lamp_post():
    a = Asset("CS_LampPost")
    a.add(box(1.3, 1.3, 0.8, bevel=0.1), "moss_stone", (0, 0, 0.4))
    pts = [Vector((0, 0, 0.8)), Vector((0.08, 0, 3.0)), Vector((-0.12, 0, 5.4)), Vector((0.1, 0, 7.6)), Vector((0.18, 0, 8.4))]
    a.add(tube(pts, [0.26, 0.22, 0.2, 0.18, 0.17], 8), "charcoal_iron")
    arm = curl(0.2, 0.55, 0.09, turns=0.9)
    a.add(arm, "charcoal_iron", (0.18, 0, 8.3), (0, 0, 0))
    a.add(box(1.0, 1.0, 1.25, bevel=0.06), "charcoal_iron", (0.95, 0, 7.15))
    a.add(box(0.75, 1.06, 0.95), "candle_glow", (0.95, 0, 7.15))
    a.add(box(1.06, 0.75, 0.95), "candle_glow", (0.95, 0, 7.15))
    a.add(cyl(0.8, 0.1, 0.6, 4), "charcoal_iron", (0.95, 0, 8.05), (0, 0, 45))
    a.socket("LightSocket", (0.95, 0, 7.15))
    return a


def fence_picket():
    a = Asset("CS_Fence_Picket")
    rnd = random.Random(4)
    for x in (-3.8, 3.8):
        a.add(box(0.42, 0.42, 3.4, bevel=0.05), "dark_wood", (x, 0, 1.7))
        a.add(sphere(0.28, 8, 6), "dark_wood", (x, 0, 3.55))
    for z in (1.0, 2.4):
        a.add(deform(box(7.6, 0.18, 0.3), lean=(0, 0)), "aged_cream", (0, 0.2, z), (0, rnd.uniform(-1.5, 1.5), 0))
    for i in range(7):
        x = -3.0 + i
        h = rnd.uniform(2.6, 3.1)
        tilt = rnd.uniform(-4, 4)
        a.add(box(0.5, 0.14, h, bevel=0.03), "aged_cream", (x, -0.05, h / 2), (0, tilt, 0))
        a.add(cyl(0.36, 0.02, 0.45, 4), "aged_cream", (x + math.sin(math.radians(tilt)) * h * 0.5, -0.05, h + 0.2), (0, tilt, 45))
    return a


def fence_iron():
    a = Asset("CS_Fence_Iron")
    for x in (-3.85, 3.85):
        a.add(box(0.36, 0.36, 3.2, bevel=0.04), "charcoal_iron", (x, 0, 1.6))
        a.add(sphere(0.26, 8, 6), "old_gold", (x, 0, 3.35))
    for z in (0.5, 2.6):
        a.add(box(7.4, 0.12, 0.16), "charcoal_iron", (0, 0, z))
    for i in range(9):
        x = -3.2 + i * 0.8
        a.add(cyl(0.065, 0.065, 2.7, 6), "charcoal_iron", (x, 0, 1.6))
        if i % 2 == 0:
            a.add(curl(0.15, 0.22, 0.05, turns=1.0, sides=5), "charcoal_iron", (x, 0, 2.95), (0, 0, 0 if i % 4 == 0 else 180))
        else:
            a.add(cyl(0.12, 0.01, 0.35, 4), "charcoal_iron", (x, 0, 3.12))
    return a


def gravestones():
    out = []
    a = Asset("CS_Gravestone_A")  # round-top slab, leaning
    slab = box(2.4, 0.6, 2.4, bevel=0.12)
    a.add(slab, "bone_stone", (0, 0, 1.2), (0, 0, 0))
    a.add(cyl(1.2, 1.2, 0.6, 18), "bone_stone", (0, 0, 2.4), (90, 0, 0))
    a.add(box(1.4, 0.2, 0.18), "moss_stone", (0, -0.32, 1.9))
    a.add(box(2.8, 1.0, 0.3, bevel=0.06), "moss_foliage", (0, 0, 0.15))
    out.append(a)
    b = Asset("CS_Gravestone_B")  # keyhole stone
    b.add(deform(box(1.9, 0.6, 2.2, bevel=0.1), taper=(0.7, 1.0)), "bone_stone", (0, 0, 1.1))
    b.add(sphere(0.95, 14, 8), "bone_stone", (0, 0, 2.5))
    b.add(cyl(0.35, 0.35, 0.7, 12), "moss_stone", (0, -0.05, 2.5), (90, 0, 0))
    b.add(box(2.4, 0.9, 0.28, bevel=0.06), "moss_foliage", (0, 0, 0.14))
    out.append(b)
    c = Asset("CS_Gravestone_C")  # crooked obelisk with a curl
    c.add(box(1.6, 1.6, 0.6, bevel=0.08), "moss_stone", (0, 0, 0.3))
    c.add(deform(cyl(0.75, 0.2, 3.6, 4), lean=(0.4, 0.1), twist=12), "bone_stone", (0, 0, 2.4), (0, 0, 45))
    c.add(curl(0.15, 0.3, 0.07), "charcoal_iron", (0.4, 0.1, 4.2))
    out.append(c)
    return out


def tree_spiral():
    a = Asset("CS_Tree_Spiral")
    pts, radii = [], []
    for i in range(16):
        t = i / 15
        ang = t * 2.6 * math.pi
        pts.append(Vector((math.cos(ang) * 0.7 * t, math.sin(ang) * 0.7 * t, t * 13.5)))
        radii.append(1.25 * (1 - 0.72 * t))
    a.add(tube(pts, radii, 9), "plum_bark")
    a.add(blob(1.8, 1, (1, 1, 0.35), 0.15, 3), "plum_bark", (0, 0, 0.7))  # root flare
    tips = []
    for i, (h, ang, length) in enumerate(((7.0, 20, 3.6), (9.5, 150, 3.2), (11.5, 270, 2.6))):
        r = math.radians(ang)
        base = Vector((math.cos(r) * 0.4, math.sin(r) * 0.4, h))
        bpts = [base + Vector((math.cos(r) * length * s, math.sin(r) * length * s, length * 0.6 * s * s)) for s in (0, 0.35, 0.7, 1.0)]
        a.add(tube(bpts, [0.42, 0.32, 0.24, 0.18], 6), "plum_bark")
        tips.append(bpts[-1])
        twig = curl(0.1, 0.35, 0.08, turns=1.0, sides=5)
        a.add(twig, "plum_bark", tuple(bpts[-1]), (0, 0, ang))
    for i, (tip, size) in enumerate(zip(tips, (3.4, 2.9, 2.4))):
        a.add(blob(size, 3, (1.1, 1.0, 0.72), 0.14, 10 + i), "moss_foliage", tuple(tip + Vector((0, 0, 0.9))))
    a.add(blob(3.0, 3, (1, 1, 0.8), 0.14, 20), "moss_foliage", (0.5, 0.3, 14.6))
    return a


def sign_crooked():
    a = Asset("CS_Sign_Crooked")
    a.add(deform(box(0.5, 0.5, 5.4, bevel=0.05), lean=(0.4, 0)), "dark_wood", (0, 0, 2.7), (0, 4, 0))
    a.add(box(3.4, 0.35, 0.35, bevel=0.04), "dark_wood", (1.5, 0, 5.0), (0, -3, 0))
    a.add(curl(0.1, 0.35, 0.07, turns=1.1), "charcoal_iron", (3.1, 0, 5.1))
    for x in (0.6, 2.4):
        a.add(cyl(0.04, 0.04, 0.7, 5), "charcoal_iron", (x, 0, 4.55))
    a.socket("BoardHinge", (1.5, 0, 4.2))
    board = Asset("CS_Sign_Crooked_Board")  # separate mesh so the client can sway it
    board.pivot = "hinge"
    board.add(deform(box(3.2, 0.24, 1.4, bevel=0.08), taper=(0.92, 1.0)), "sign_teal", (0, 0, -0.7), (0, 3, 0))
    board.add(box(3.4, 0.16, 0.18), "aged_cream", (0, -0.06, -0.02))
    board.add(box(3.0, 0.16, 0.14), "aged_cream", (0, -0.06, -1.38))
    return a, board


def pumpkin(r, ribs=8, seed=0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=r)
    for v in bm.verts:
        n = v.co.normalized()
        ang = math.atan2(n.y, n.x)
        k = 1 - 0.09 * (1 - abs(math.cos(ribs * ang / 2)))
        v.co = Vector((v.co.x * k, v.co.y * k, v.co.z * 0.78))
    return bm


def pumpkin_cluster():
    a = Asset("CS_Pumpkin_Cluster")
    for i, (x, y, r) in enumerate(((0, 0, 1.0), (1.3, 0.6, 0.7), (-0.9, 0.9, 0.55))):
        a.add(pumpkin(r, 8, i), "muted_pumpkin", (x, y, r * 0.78))
        stem = curl(0.15, 0.18, 0.08, turns=0.8, sides=5)
        a.add(stem, "plum_bark", (x, y, r * 1.5), (0, 0, i * 70))
    for i in range(3):
        leaf = blob(0.6, 1, (1.4, 0.8, 0.12), 0.1, 40 + i)
        a.add(leaf, "moss_foliage", (math.cos(i * 2.1) * 1.4, math.sin(i * 2.1) * 1.4, 0.08), (0, 0, i * 60))
    return a


def bench_curl():
    a = Asset("CS_Bench_Curl")
    for i in range(3):
        a.add(box(6.2, 0.5, 0.18, bevel=0.04), "dark_wood", (0, -0.6 + i * 0.6, 1.4), (0, 0, (i - 1) * 0.8))
    for i in range(2):
        a.add(box(6.2, 0.16, 0.45, bevel=0.03), "dark_wood", (0, 0.95, 2.0 + i * 0.6), (-12, 0, 0))
    for side in (-1, 1):
        leg = curl(0.9, 0.55, 0.1, turns=1.0)
        a.add(leg, "charcoal_iron", (side * 2.8, -0.2, 0), (0, 0, 90 if side < 0 else -90))
        a.add(box(0.16, 1.6, 0.16), "charcoal_iron", (side * 2.8, 0, 1.25))
        a.add(curl(0.2, 0.4, 0.07, turns=1.1), "charcoal_iron", (side * 3.0, -0.6, 1.5), (0, 0, 90 if side < 0 else -90))
    return a


def hedge_curl():
    a = Asset("CS_Hedge_Curl")
    for i in range(5):
        x = -4.4 + i * 2.2
        a.add(blob(1.55, 2, (1.0, 0.75, 1.15), 0.12, 60 + i), "moss_foliage", (x, 0, 2.05))
    a.add(box(10.6, 1.6, 2.6, bevel=0.6, segments=2), "moss_foliage", (0, 0, 1.4))
    for i, x in enumerate((-3.0, 0.4, 3.3)):
        a.add(curl(0.3, 0.45, 0.2, turns=1.1, sides=6), "moss_foliage", (x, 0, 3.0), (0, 0, i * 60))
    return a


def crypt():
    a = Asset("CS_Crypt")
    a.add(box(10.6, 12.6, 1.0, bevel=0.1), "moss_stone", (0, 0, 0.5))
    a.add(deform(box(9.6, 11.6, 6.0, bevel=0.15), taper=(0.95, 0.97), lean=(0.3, 0)), "bone_stone", (0, 0, 4.0))
    prism = gable_roof(a, 10.4, 10.0, 7.1, 3.4, overhang=0.8, sag=0.4, skew=0.2, swatch="moss_stone")
    a.add(prism, "bone_stone", (0.3, 0, 0))
    arched_door(a, 0, 1.0, -5.85, w=2.6, h=3.4)
    for x in (-3.2, 3.2):
        a.add(curl(1.0, 0.5, 0.1), "charcoal_iron", (x, -5.9, 7.0))
    return a


def woods_gate():
    a = Asset("CS_WoodsGate")
    for side in (-1, 1):
        x = side * 8.5
        a.add(deform(box(3, 3, 10, bevel=0.15), taper=(0.85, 0.85), lean=(0.3 * side, 0)), "moss_stone", (x, 0, 5))
        a.add(box(3.4, 3.4, 0.6, bevel=0.08), "aged_cream", (x + 0.3 * side, 0, 10.2))
        a.add(curl(0.8, 0.6, 0.12), "charcoal_iron", (x + 0.3 * side, 0, 10.5), (0, 0, 90 if side < 0 else -90))
    arch = [Vector((-7.0 + 14.0 * t, 0, 9.0 + 3.6 * math.sin(math.pi * t))) for t in [i / 16 for i in range(17)]]
    a.add(tube(arch, 0.16, 6), "charcoal_iron")
    for i in range(13):
        x = -6.0 + i
        h = 8.0 + 3.0 * math.sin(math.pi * (i + 1) / 14)
        a.add(cyl(0.07, 0.07, h, 6), "charcoal_iron", (x, 0, h / 2))
        if i % 3 == 1:
            a.add(curl(0.15, 0.3, 0.05, turns=1.0, sides=5), "charcoal_iron", (x, 0, h - 0.2), (0, 0, 0 if i % 2 else 180))
    for z in (1.0, 4.5):
        a.add(box(13.0, 0.14, 0.18), "charcoal_iron", (0, 0, z))
    return a


# ------------------------------------------------------------------------------------------------
# Finalize, validate, export, render
# ------------------------------------------------------------------------------------------------

BUDGETS = {
    "CS_House_A": 7000,
    "CS_House_B": 7000,
    "CS_BellTower": 7000,
    "CS_PumpkinShrine": 4000,
    "CS_Crypt": 4000,
    "CS_WoodsGate": 4000,
    "CS_Tree_Spiral": 4000,
}
PROP_BUDGET = 2500

COLLISION = {
    "CS_House_A": "box proxy (keep the layout solid box as an invisible collider; mesh CanCollide off)",
    "CS_House_B": "box proxy (keep the layout solid box as an invisible collider; mesh CanCollide off)",
    "CS_BellTower": "box proxy (layout solid box); mesh CanCollide off",
    "CS_PumpkinShrine": "mesh CollisionFidelity Hull for the dais only; cradle arms and candles CanCollide off",
    "CS_LampPost": "CollisionFidelity Box",
    "CS_Fence_Picket": "CollisionFidelity Box",
    "CS_Fence_Iron": "CollisionFidelity Box",
    "CS_Gravestone_A": "CollisionFidelity Box",
    "CS_Gravestone_B": "CollisionFidelity Box",
    "CS_Gravestone_C": "CollisionFidelity Box",
    "CS_Tree_Spiral": "trunk proxy cylinder (layout); foliage CanCollide off",
    "CS_Sign_Crooked": "CollisionFidelity Box",
    "CS_Sign_Crooked_Board": "CanCollide off (sways on the client)",
    "CS_Pumpkin_Cluster": "CanCollide off (decor)",
    "CS_Bench_Curl": "CollisionFidelity Box",
    "CS_Hedge_Curl": "CollisionFidelity Box",
    "CS_Crypt": "box proxy (layout solid box); mesh CanCollide off",
    "CS_WoodsGate": "box proxy (layout solid box); mesh CanCollide off",
}


def finalize(asset, mat):
    bm = asset.bm
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    zs = [v.co.z for v in bm.verts]
    z0, z1 = min(zs), max(zs)
    asset.snapped = 0.0
    if asset.pivot == "base" and 0 < abs(z0) < 0.25:
        # Small modelling slop on organic forms (tilted tube caps, blobs): sit it on the ground.
        bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, -z0))
        asset.snapped = round(-z0, 3)
        z0, z1 = 0.0, z1 - z0
    h = max(z1 - z0, 1e-6)
    uv = bm.loops.layers.uv.new("UVMap")
    cell = 1.0 / GRID
    for f in bm.faces:
        sw = f.material_index
        f.smooth = sw in ORGANIC
        col, row = sw % GRID, sw // GRID
        for loop in f.loops:
            co = loop.vert.co
            v = min(max((co.z - z0) / h, 0.0), 1.0)
            u = 0.5 + 0.4 * math.sin(co.x * 0.37 + co.y * 0.29)
            loop[uv].uv = (
                (col + MARGIN + u * (1 - 2 * MARGIN)) * cell,
                (row + MARGIN + v * (1 - 2 * MARGIN)) * cell,
            )
        f.material_index = 0
    mesh = bpy.data.meshes.new(asset.name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(asset.name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def validate(obj, asset):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    nonmanifold = sum(1 for e in bm.edges if not e.is_manifold)
    bm.free()
    islands, open_count = validate_skin.inward_islands(mesh)
    exposed = [i for i in islands if i["kind"] != "enclosed"]
    dims = obj.dimensions
    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    uv_ok = all(0 <= d.uv.x <= 1 and 0 <= d.uv.y <= 1 for d in mesh.uv_layers[0].data)
    budget = BUDGETS.get(asset.name, PROP_BUDGET)
    problems = []
    if tris > budget:
        problems.append(f"{tris} tris over the {budget} budget")
    if exposed:
        problems.append(f"{len(exposed)} exposed inward-facing islands")
    if asset.pivot == "base" and abs(min(zs)) > 0.05:
        problems.append(f"base at z {min(zs):.2f}, expected 0")
    if not uv_ok:
        problems.append("UVs outside 0..1")
    if len(mesh.materials) != 1:
        problems.append(f"{len(mesh.materials)} materials")
    return {
        "name": asset.name,
        "status": "modeled",
        "triangles": tris,
        "budget": budget,
        "materials": len(mesh.materials),
        "nonManifoldEdges": nonmanifold,
        "inwardIslands": len(islands),
        "exposedInwardIslands": len(exposed),
        "openIslands": open_count,
        # Roblox axes: X, Y = height, Z (front = -Z after export)
        "sizeStuds": [round(dims.x, 2), round(dims.z, 2), round(dims.y, 2)],
        "bounds": {
            "minX": round(min(xs), 2), "maxX": round(max(xs), 2),
            "minY": round(min(ys), 2), "maxY": round(max(ys), 2),
            "maxZ": round(max(zs), 2),
        },
        "sockets": asset.sockets,
        "pivot": asset.pivot,
        "groundSnap": asset.snapped,
        "collision": COLLISION.get(asset.name, "CollisionFidelity Box"),
        "export": os.path.relpath(os.path.join(EXPORT_DIR, asset.name + ".fbx"), REPO).replace("\\", "/"),
        "problems": problems,
        "result": "PASS" if not problems else "FAIL",
    }


def export_fbx(obj):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    saved = obj.location.copy()
    obj.location = (0, 0, 0)
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(EXPORT_DIR, obj.name + ".fbx"),
        use_selection=True,
        object_types={"MESH", "EMPTY"},
        # Same settings as tools/blender/export_skin.py (1 BU = 1 stud after the 0.01 scale).
        global_scale=0.01,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        axis_forward="-Z",
        axis_up="Y",
        use_mesh_modifiers=False,
        mesh_smooth_type="FACE",
        bake_anim=False,
        path_mode="COPY",
        embed_textures=True,
    )
    obj.location = saved


def setup_render_scene():
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError as err:
        print("engine fallback:", err)
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("CS_Night")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.022, 0.018, 0.04, 1)
    bg.inputs["Strength"].default_value = 1.0
    scene.world = world
    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    ground_mesh = bpy.data.meshes.new("Ground")
    gbm = bmesh.new()
    bmesh.ops.create_grid(gbm, x_segments=1, y_segments=1, size=200)
    gbm.to_mesh(ground_mesh)
    gbm.free()
    ground = bpy.data.objects.new("RenderGround", ground_mesh)
    gmat = bpy.data.materials.new("M_RenderGround")
    gmat.use_nodes = True
    gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.045, 0.07, 1)
    ground_mesh.materials.append(gmat)
    scene.collection.objects.link(ground)
    moon = bpy.data.lights.new("Moon", "SUN")
    moon.energy = 1.6
    moon.color = (0.62, 0.7, 0.95)
    moon_obj = bpy.data.objects.new("Moon", moon)
    moon_obj.rotation_euler = (math.radians(58), 0, math.radians(200))
    scene.collection.objects.link(moon_obj)
    rim = bpy.data.lights.new("Rim", "SUN")
    rim.energy = 0.6
    rim.color = (0.75, 0.55, 0.95)
    rim_obj = bpy.data.objects.new("Rim", rim)
    rim_obj.rotation_euler = (math.radians(70), 0, math.radians(20))
    scene.collection.objects.link(rim_obj)
    return scene


def warm_light(at, energy=900, radius=0.3):
    light = bpy.data.lights.new("Candle", "POINT")
    light.energy = energy
    light.color = (1.0, 0.78, 0.48)
    light.shadow_soft_size = radius
    obj = bpy.data.objects.new("Candle", light)
    obj.location = at
    bpy.context.scene.collection.objects.link(obj)
    return obj


def render(name, cam_at, look_at, lens=35, extra_lights=()):
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("Cam_" + name)
    cam_data.lens = lens
    cam = bpy.data.objects.new("Cam_" + name, cam_data)
    cam.location = cam_at
    direction = Vector(look_at) - Vector(cam_at)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    lights = [warm_light(at, e) for at, e in extra_lights]
    scene.camera = cam
    os.makedirs(RENDER_DIR, exist_ok=True)
    scene.render.filepath = os.path.join(RENDER_DIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    for obj in lights:
        bpy.data.objects.remove(obj)


def main():
    if not bpy.app.background:
        raise SystemExit("build_kit.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    color, rough, emit = build_atlas()
    mat = kit_material(
        save_image("CS_Kit_Color", color, True),
        save_image("CS_Kit_Roughness", rough, False),
        save_image("CS_Kit_Emissive", emit, True),
    )
    assets = [house_a(), house_b(), bell_tower(), pumpkin_shrine(), lamp_post(), fence_picket(), fence_iron()]
    assets += gravestones()
    assets.append(tree_spiral())
    assets += list(sign_crooked())
    assets += [pumpkin_cluster(), bench_curl(), hedge_curl(), crypt(), woods_gate()]
    report = []
    objects = {}
    for asset in assets:
        obj = finalize(asset, mat)
        entry = validate(obj, asset)
        report.append(entry)
        objects[asset.name] = obj
        export_fbx(obj)
        print(f"KIT {entry['result']} {asset.name}: {entry['triangles']} tris, {entry['sizeStuds']} studs {entry['problems']}")

    # Lay the kit out for review renders (export happened at the origin).
    layout = {
        "CS_House_A": (-22, 12), "CS_House_B": (-2, 14), "CS_BellTower": (20, 18),
        "CS_PumpkinShrine": (0, -8), "CS_LampPost": (-11, -8), "CS_Fence_Picket": (-22, -4),
        "CS_Fence_Iron": (12, -4), "CS_Gravestone_A": (9, -11), "CS_Gravestone_B": (13, -12),
        "CS_Gravestone_C": (17, -11), "CS_Tree_Spiral": (34, 2), "CS_Sign_Crooked": (-32, -8),
        "CS_Sign_Crooked_Board": (-30.5, -8), "CS_Pumpkin_Cluster": (-5, -16), "CS_Bench_Curl": (6, -18),
        "CS_Hedge_Curl": (-18, -16), "CS_Crypt": (34, -18), "CS_WoodsGate": (-36, 10),
    }
    for name, (x, y) in layout.items():
        if name in objects:
            objects[name].location = (x, y, 4.2 if name == "CS_Sign_Crooked_Board" else 0)
    setup_render_scene()
    render(
        "kit_sheet",
        (0, -92, 44), (0, 4, 12), lens=30,
        extra_lights=[((-11 + 0.95, -8, 7.2), 700), ((0, -8, 4.0), 900), ((-22, 5, 5), 500), ((-2, 7, 5), 500)],
    )
    for name, cam, look, lens in (
        ("hero_house_a", (-36, -10, 9), (-22, 12, 9), 40),
        ("hero_house_b", (-14, -12, 12), (-2, 14, 13), 38),
        ("hero_bell_tower", (34, -20, 12), (20, 18, 22), 34),
        ("hero_shrine", (9, -22, 7), (0, -8, 2), 45),
        ("props_lineup", (6, -40, 6), (6, -12, 2), 40),
    ):
        render(name, cam, look, lens, extra_lights=[((-11 + 0.95, -8, 7.2), 700), ((0, -8, 4.0), 900), ((-22, 3, 5), 500), ((-2, 5, 5), 500), ((20, 9, 4), 600)])

    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8") as fh:
        json.dump(
            {
                "kit": "crooked_suburb",
                "pass": 1,
                "source": os.path.relpath(BLEND, REPO).replace("\\", "/"),
                "builder": "tools/blender/environment/crooked_suburb/build_kit.py",
                "material": {
                    "name": "M_CS_Kit",
                    "atlas": ATLAS,
                    "color": "art/textures/environment/crooked_suburb/CS_Kit_Color.png",
                    "roughness": "art/textures/environment/crooked_suburb/CS_Kit_Roughness.png",
                    "emissive": "art/textures/environment/crooked_suburb/CS_Kit_Emissive.png",
                    "swatches": [s[0] for s in SWATCHES],
                },
                "assets": report,
            },
            fh,
            indent=2,
        )
    failed = [e["name"] for e in report if e["result"] != "PASS"]
    print(f"KIT DONE {len(report)} assets, {len(failed)} failed: {failed}")


# Pass 2 (build_kit2.py) imports the geometry helpers from this module without building pass 1.
if __name__ == "__main__":
    main()
