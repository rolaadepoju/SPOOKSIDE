"""Crooked Suburb kit pass 2: shared atlas, asset container, finalize/validate/export, renders.

Pass 2 adds architectural variety, district dressing, ground art and hero upgrades on a second
shared painted-gradient atlas (CS_Kit2: 64 swatches, 8 x 8 at 1024², colour + roughness +
emissive). It keeps the 16 pass-1 swatches (same names and colours, so the pass-1 helpers in
build_kit.py work unchanged) and adds siding, roof and trim variants, unlit window glass, ground
(paving, dirt, grass, leaves), harvest, woods and prop swatches. One material, so every pass-2
mesh shares one SurfaceAppearance.

UV modes per added part: "height" (the pass-1 painted gradient up the asset's height), "face"
(each face gets its own shade inside the swatch: flagstones, cobbles, leaves, ground patches
never repeat one flat tone) and ("fixed", v).

Units and axes as pass 1: 1 BU = 1 stud, Z up, ground at Z = 0, origin at the base centre,
front = -Y. The Roblox importer maps Blender (x, y, z) to Roblox (-x, z, y).
"""

import math
import os
import random
import zlib

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
BLEND = os.path.join(REPO, "art", "blender", "environment", "crooked_suburb", "CS_Kit2.blend")
TEX_DIR = os.path.join(REPO, "art", "textures", "environment", "crooked_suburb")
EXPORT_DIR = os.path.join(REPO, "art", "export", "environment", "crooked_suburb", "pass2")
RENDER_DIR = os.path.join(REPO, "art", "renders", "environment", "crooked_suburb", "pass2")
MANIFEST = os.path.join(REPO, "assets", "environment", "crooked_suburb", "manifest2.json")

ATLAS = 1024
GRID = 8
MARGIN = 0.1  # of a cell: mip filtering never bleeds into a neighbour swatch

# (name, bottom RGB, top RGB, roughness, emissive mask (low, high) or None). Palette: Crooked &
# Candlelit (plum, teal, charcoal violet, aged cream, moss, warm amber, muted pumpkin).
SWATCHES = [
    # Pass-1 swatches (same names and colours).
    ("plum_siding", (52, 36, 66), (112, 84, 128), 0.6, None),
    ("teal_plaster", (32, 56, 64), (78, 112, 114), 0.62, None),
    ("ink_shingle", (30, 22, 42), (72, 54, 90), 0.55, None),
    ("aged_cream", (150, 132, 112), (232, 216, 186), 0.5, None),
    ("dark_wood", (40, 28, 30), (92, 68, 60), 0.66, None),
    ("charcoal_iron", (24, 22, 32), (70, 64, 84), 0.42, None),
    ("moss_stone", (62, 66, 64), (128, 132, 118), 0.75, None),
    ("moss_foliage", (24, 44, 40), (70, 104, 82), 0.7, None),
    ("plum_bark", (40, 28, 36), (96, 70, 72), 0.72, None),
    ("candle_glow", (214, 128, 52), (255, 196, 112), 0.3, (0.55, 0.8)),
    ("muted_pumpkin", (122, 66, 34), (178, 108, 58), 0.55, None),
    ("old_gold", (96, 72, 42), (176, 140, 84), 0.45, None),
    ("door_plum", (70, 24, 40), (128, 56, 70), 0.55, None),
    ("bone_stone", (124, 120, 112), (204, 198, 182), 0.68, None),
    ("bell_bronze", (84, 74, 52), (160, 146, 104), 0.4, None),
    ("sign_teal", (34, 82, 88), (86, 146, 140), 0.55, None),
    # Siding variants.
    ("sage_siding", (44, 58, 50), (104, 128, 104), 0.62, None),
    ("slate_siding", (36, 46, 62), (90, 108, 130), 0.6, None),
    ("rose_siding", (66, 38, 54), (150, 96, 112), 0.6, None),
    ("violet_siding", (34, 28, 46), (84, 72, 104), 0.6, None),
    ("cream_siding", (110, 96, 84), (196, 180, 152), 0.55, None),
    ("mustard_siding", (88, 66, 34), (170, 134, 72), 0.6, None),
    # Roofs and trim.
    ("moss_shingle", (34, 44, 38), (76, 96, 78), 0.7, None),
    ("rust_shingle", (58, 30, 30), (120, 66, 56), 0.6, None),
    ("teal_shingle", (24, 40, 48), (56, 92, 96), 0.55, None),
    ("teal_trim", (40, 90, 92), (96, 160, 150), 0.5, None),
    ("plum_trim", (90, 44, 82), (160, 96, 140), 0.5, None),
    # Glass and glows: unlit windows, a dimmer candle, paper lanterns.
    ("dark_glass", (18, 16, 30), (48, 44, 70), 0.2, None),
    ("dim_glow", (170, 92, 40), (226, 150, 80), 0.35, (0.22, 0.34)),
    ("paper_glow", (200, 110, 60), (255, 180, 110), 0.4, (0.45, 0.65)),
    # Ground.
    ("cobble_violet", (52, 48, 62), (104, 98, 116), 0.8, None),
    ("cobble_warm", (70, 60, 58), (128, 114, 104), 0.8, None),
    ("curb_stone", (80, 78, 82), (146, 142, 140), 0.78, None),
    ("grout_dark", (20, 18, 26), (40, 36, 46), 0.9, None),
    ("dirt_path", (48, 36, 32), (104, 82, 64), 0.9, None),
    ("dirt_dark", (30, 24, 26), (66, 52, 48), 0.9, None),
    ("grass_dark", (22, 34, 30), (52, 74, 58), 0.85, None),
    ("grass_moss", (34, 52, 40), (78, 108, 78), 0.82, None),
    ("leaves_amber", (90, 52, 28), (168, 104, 52), 0.75, None),
    ("leaves_plum", (60, 30, 40), (120, 62, 74), 0.75, None),
    # Harvest and woods.
    ("hay_straw", (110, 84, 40), (206, 170, 96), 0.8, None),
    ("hay_dark", (70, 54, 30), (140, 108, 60), 0.8, None),
    ("root_bark", (36, 28, 30), (84, 64, 58), 0.75, None),
    ("dead_foliage", (46, 44, 34), (98, 96, 70), 0.8, None),
    ("pine_dark", (16, 30, 30), (40, 64, 58), 0.78, None),
    ("far_woods", (12, 12, 22), (30, 30, 48), 0.9, None),
    # Props.
    ("crate_wood", (66, 46, 34), (136, 98, 66), 0.7, None),
    ("barrel_wood", (56, 36, 30), (116, 80, 58), 0.68, None),
    ("canvas_cream", (130, 114, 96), (214, 198, 170), 0.7, None),
    ("awning_plum", (70, 34, 56), (140, 80, 110), 0.65, None),
    ("awning_teal", (30, 66, 70), (76, 132, 128), 0.65, None),
    ("pumpkin_warm", (140, 70, 30), (200, 116, 52), 0.55, None),
    ("gourd_green", (48, 64, 36), (104, 128, 70), 0.6, None),
    ("paper_cream", (170, 156, 128), (230, 220, 190), 0.7, None),
    ("stone_dark", (50, 50, 58), (104, 104, 112), 0.72, None),
    ("marble_pale", (140, 136, 132), (220, 214, 204), 0.5, None),
    ("fabric_plum", (54, 30, 48), (112, 66, 92), 0.8, None),
    ("burlap", (96, 76, 52), (170, 144, 104), 0.85, None),
    ("mushroom_cap", (110, 54, 60), (176, 104, 100), 0.6, None),
    ("water_dark", (14, 18, 30), (40, 52, 72), 0.08, None),
    ("slate_roof", (40, 40, 54), (92, 92, 112), 0.6, None),
    ("green_copper", (40, 74, 70), (92, 140, 126), 0.5, None),
    ("brick_plum", (70, 40, 44), (132, 82, 80), 0.8, None),
    ("bone_white", (180, 176, 166), (236, 232, 222), 0.5, None),
]
assert len(SWATCHES) <= GRID * GRID, len(SWATCHES)
S = {name: i for i, (name, *_rest) in enumerate(SWATCHES)}
ORGANIC = {
    S[n]
    for n in (
        "moss_foliage", "plum_bark", "muted_pumpkin", "bell_bronze", "pumpkin_warm",
        "gourd_green", "root_bark", "dead_foliage", "pine_dark", "far_woods", "hay_straw",
        "hay_dark", "mushroom_cap", "fabric_plum", "burlap", "grass_moss", "grass_dark",
    )
}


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
    rng = np.random.default_rng(11)
    for i, (_name, low, high, r, glow) in enumerate(SWATCHES):
        col, row = i % GRID, i // GRID
        lo, hi = srgb_to_linear(np.array(low, float)), srgb_to_linear(np.array(high, float))
        t = ys ** 0.8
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
            emit[y0 : y0 + cell, x0 : x0 + cell, :3] = glow[0] + (glow[1] - glow[0]) * shade[..., None]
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
    mat = bpy.data.materials.new("M_CS_Kit2")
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
    # Linked straight to Emission Color so the FBX carries the emissive map to the 3D Importer (a
    # tint node in between drops it). In Roblox, EmissiveTint (255, 136, 36) on CS_KitAtlas2 turns
    # the mask candle amber; review renders show it paler.
    nt.links.new(e.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 0.9
    return mat


def orient_outward(part):
    """Closed parts face outward: flip a part whose signed volume is negative (thin solidified
    shells can come out inside-out, and a global normal recalculation is not reliable on them)."""
    if not all(e.is_manifold for e in part.edges):
        return
    vol = 0.0
    for f in part.faces:
        vs = [v.co for v in f.verts]
        for i in range(1, len(vs) - 1):
            vol += vs[0].dot(vs[i].cross(vs[i + 1]))
    if vol < 0:
        bmesh.ops.reverse_faces(part, faces=part.faces[:])


class Asset:
    """A pass-2 kit asset: parts are added with a swatch and a UV mode."""

    def __init__(self, name, budget=2500):
        self.name = name
        self.bm = bmesh.new()
        self.mode_layer = self.bm.faces.layers.int.new("uvmode")
        self.v_layer = self.bm.faces.layers.float.new("uvv")
        self.sockets = {}
        self.pivot = "base"
        self.budget = budget
        self.collision = "none (visual only)"
        self.collider = None  # Roblox-local collider data for the map builder (houses)
        self.rnd = random.Random(zlib.crc32(name.encode()))  # stable across builds (hash() is salted)

    def add(self, part, swatch, at=(0, 0, 0), rot=(0, 0, 0), uv="height", scale=None):
        index = S[swatch] if isinstance(swatch, str) else swatch
        mode, fixed, band = 0, 0.0, None
        if uv == "face":
            mode = 1
        elif isinstance(uv, tuple) and uv[0] == "fixed":
            mode, fixed = 2, uv[1]
        elif isinstance(uv, tuple) and uv[0] == "band":
            mode, band = 2, (uv[1], uv[2])  # per-face shade inside a narrow band of the swatch
        orient_outward(part)
        for f in part.faces:
            f.material_index = index
        if scale is not None:
            bmesh.ops.scale(part, vec=scale, verts=part.verts)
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
        before = len(self.bm.faces)
        self.bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
        self.bm.faces.ensure_lookup_table()
        rnd = self.rnd
        for i in range(before, len(self.bm.faces)):
            f = self.bm.faces[i]
            f[self.mode_layer] = mode
            if band:
                f[self.v_layer] = band[0] + (band[1] - band[0]) * rnd.random()
            else:
                f[self.v_layer] = fixed if mode == 2 else rnd.random()

    def socket(self, name, at):
        self.sockets[name] = tuple(round(c, 3) for c in at)


def roblox_local(x, y, z):
    """Blender asset-local (x, y, z) -> Roblox model-local (x, y, z) after import."""
    return (round(-x, 3), round(z, 3), round(y, 3))


def finalize(asset, mat):
    bm = asset.bm  # parts were oriented as they were added (orient_outward)
    zs = [v.co.z for v in bm.verts]
    z0, z1 = min(zs), max(zs)
    asset.snapped = 0.0
    if asset.pivot == "base" and 0 < abs(z0) < 0.25:
        bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, -z0))
        asset.snapped = round(-z0, 3)
        z0, z1 = 0.0, z1 - z0
    h = max(z1 - z0, 1e-6)
    uv = bm.loops.layers.uv.new("UVMap")
    cell = 1.0 / GRID
    mode_layer, v_layer = asset.mode_layer, asset.v_layer
    for f in bm.faces:
        sw = f.material_index
        f.smooth = sw in ORGANIC
        col, row = sw % GRID, sw // GRID
        mode = f[mode_layer]
        for loop in f.loops:
            co = loop.vert.co
            if mode == 0:
                v = min(max((co.z - z0) / h, 0.0), 1.0)
            else:
                v = f[v_layer]
            u = 0.5 + 0.4 * math.sin(co.x * 0.37 + co.y * 0.29)
            loop[uv].uv = (
                (col + MARGIN + u * (1 - 2 * MARGIN)) * cell,
                (row + MARGIN + v * (1 - 2 * MARGIN)) * cell,
            )
        f.material_index = 0
    bm.faces.layers.int.remove(mode_layer)
    bm.faces.layers.float.remove(v_layer)
    mesh = bpy.data.meshes.new(asset.name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(asset.name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def validate(obj, asset, inward_islands):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    nonmanifold = sum(1 for e in bm.edges if not e.is_manifold)
    bm.free()
    islands, open_count = inward_islands(mesh)
    exposed = [i for i in islands if i["kind"] != "enclosed"]
    dims = obj.dimensions
    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    uv_ok = all(0 <= d.uv.x <= 1 and 0 <= d.uv.y <= 1 for d in mesh.uv_layers[0].data)
    problems = []
    if tris > asset.budget:
        problems.append(f"{tris} tris over the {asset.budget} budget")
    if tris > 20000:
        problems.append("over the Roblox 20k-triangle mesh limit")
    if exposed:
        problems.append(
            f"{len(exposed)} exposed inward-facing islands at "
            + "; ".join(f"({i['centre'].x:.1f}, {i['centre'].y:.1f}, {i['centre'].z:.1f}) size ({i['size'].x:.1f}, {i['size'].y:.1f}, {i['size'].z:.1f}) {i['faces']}f" for i in exposed)
        )
    if asset.pivot == "base" and abs(min(zs)) > 0.3:
        problems.append(f"base at z {min(zs):.2f}, expected ~0")
    if not uv_ok:
        problems.append("UVs outside 0..1")
    if len(mesh.materials) != 1:
        problems.append(f"{len(mesh.materials)} materials")
    return {
        "name": asset.name,
        "status": "modeled",
        "atlas": 2,
        "triangles": tris,
        "budget": asset.budget,
        "materials": len(mesh.materials),
        "nonManifoldEdges": nonmanifold,
        "inwardIslands": len(islands),
        "exposedInwardIslands": len(exposed),
        "openIslands": open_count,
        "sizeStuds": [round(dims.x, 2), round(dims.z, 2), round(dims.y, 2)],
        "bounds": {
            "minX": round(min(xs), 2), "maxX": round(max(xs), 2),
            "minY": round(min(ys), 2), "maxY": round(max(ys), 2),
            "minZ": round(min(zs), 2), "maxZ": round(max(zs), 2),
        },
        # Sockets in Roblox model space (after the importer's axis change).
        "sockets": {k: roblox_local(*v) for k, v in asset.sockets.items()},
        "pivot": asset.pivot,
        "groundSnap": asset.snapped,
        "collision": asset.collision,
        "collider": asset.collider,
        "export": os.path.relpath(os.path.join(EXPORT_DIR, asset.name + ".fbx"), REPO).replace("\\", "/"),
        "problems": problems,
        "result": "PASS" if not problems else "FAIL",
    }


FBX_SETTINGS = dict(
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


def export_fbx(objs, filename):
    """Export objects at the origin (each keeps its own base-centre pivot)."""
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    saved = []
    for obj in objs:
        saved.append(obj.location.copy())
        obj.location = (0, 0, 0)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(EXPORT_DIR, filename),
        use_selection=True,
        object_types={"MESH"},
        **FBX_SETTINGS,
    )
    for obj, loc in zip(objs, saved):
        obj.location = loc


# ------------------------------------------------------------------------------------------------
# Review renders (night, moon + warm candles, mirrors the Studio grade roughly)
# ------------------------------------------------------------------------------------------------


def setup_render_scene():
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError as err:
        print("engine fallback:", err)
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    world = bpy.data.worlds.new("CS_Night2")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.03, 0.028, 0.06, 1)
    bg.inputs["Strength"].default_value = 1.0
    scene.world = world
    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    moon = bpy.data.lights.new("Moon", "SUN")
    moon.energy = 1.5
    moon.color = (0.6, 0.68, 0.95)
    moon_obj = bpy.data.objects.new("Moon", moon)
    moon_obj.rotation_euler = (math.radians(58), 0, math.radians(200))
    scene.collection.objects.link(moon_obj)
    rim = bpy.data.lights.new("Rim", "SUN")
    rim.energy = 0.55
    rim.color = (0.75, 0.55, 0.95)
    rim_obj = bpy.data.objects.new("Rim", rim)
    rim_obj.rotation_euler = (math.radians(70), 0, math.radians(20))
    scene.collection.objects.link(rim_obj)
    return scene


def warm_light(at, energy=700, radius=0.3):
    light = bpy.data.lights.new("Candle", "POINT")
    light.energy = energy
    light.color = (1.0, 0.78, 0.48)
    light.shadow_soft_size = radius
    obj = bpy.data.objects.new("Candle", light)
    obj.location = at
    bpy.context.scene.collection.objects.link(obj)
    return obj


def render(name, cam_at, look_at, lens=35, extra_lights=(), size=(1600, 900)):
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = size
    cam_data = bpy.data.cameras.new("Cam_" + name)
    cam_data.lens = lens
    cam_data.clip_end = 2000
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
    bpy.data.objects.remove(cam)
