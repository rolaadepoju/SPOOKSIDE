"""Shared helpers for the hero prop builders (The First Knock and THE YARD). Imported by
tools/blender/firstknock/build_firstknock_props.py and tools/blender/yard/build_yard_props.py; it
never runs on its own and never touches an interactive Blender (the builders refuse to run outside
`blender -b --factory-startup`).

Conventions (the same as tools/blender/yard/build_yard_doors.py):
  - the Crooked Suburb kit atlas (build_kit.py swatches; the uploaded colour 110862611782267 and
    roughness 103757705399792), so only the meshes are new;
  - units are studs, Z up, front = -Y; Roblox axes after the FBX export are (-x, z, y);
  - a prop is a model of named parts. Each part is one mesh whose origin is either the model's
    pivot ("base") or its own swing pivot ("hinge": a door leaf's hinge, a bell's axle);
  - every model exports alone, its pivot at the origin, to one FBX (global scale 0.01, -Z forward,
    Y up), and the manifest records each part's mesh name, triangles, Roblox size, its bounding-box
    centre from the pivot (the importer centres a MeshPart on its bounds) and every attachment the
    code reads, in Roblox model space.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "environment", "crooked_suburb"))
import build_kit as K  # noqa: E402

KIT_TEX = os.path.join(REPO, "art", "textures", "environment", "crooked_suburb")
ATLAS = {
    "color": "rbxassetid://110862611782267",
    "roughness": "rbxassetid://103757705399792",
    "note": "the Crooked Suburb kit atlas, already uploaded; these meshes use its swatch UVs",
}
PROP_BUDGET = 2500
# Hero pieces the player walks right up to (build_kit's hero gates have 4000).
BUDGETS = {"FK_KnockDoor": 4000, "FK_TownGate": 5000}


def require_background(script):
    if not bpy.app.background:
        raise SystemExit(f"{script}: run in background Blender only (blender -b --factory-startup)")


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)


def kit_material():
    imgs = []
    for name in ("CS_Kit_Color", "CS_Kit_Roughness", "CS_Kit_Emissive"):
        img = bpy.data.images.load(os.path.join(KIT_TEX, name + ".png"))
        if name != "CS_Kit_Color":
            img.colorspace_settings.name = "Non-Color" if name == "CS_Kit_Roughness" else "sRGB"
        imgs.append(img)
    return K.kit_material(*imgs)


# ------------------------------------------------------------------------------------------------
# Extra shape helpers (each returns a temporary bmesh for Asset.add, like build_kit's)
# ------------------------------------------------------------------------------------------------


def scaled(bm, sx, sy, sz):
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    return bm


def torus(major, minor, u=16, v=6, arc=1.0):
    """A ring in the XY plane (rotate it to stand it up). `arc` < 1 makes an open, capped arc."""
    if arc < 1.0:
        pts = [Vector((major * math.cos(2 * math.pi * arc * i / u), major * math.sin(2 * math.pi * arc * i / u), 0)) for i in range(u + 1)]
        return K.tube(pts, minor, v)
    bm = bmesh.new()
    rings = []
    for i in range(u):
        a = 2 * math.pi * i / u
        centre = Vector((math.cos(a), math.sin(a), 0))
        ring = []
        for j in range(v):
            b = 2 * math.pi * j / v
            ring.append(bm.verts.new(centre * (major + minor * math.cos(b)) + Vector((0, 0, minor * math.sin(b)))))
        rings.append(ring)
    for i in range(u):
        a, b = rings[i], rings[(i + 1) % u]
        for j in range(v):
            bm.faces.new((a[j], b[j], b[(j + 1) % v], a[(j + 1) % v]))
    return bm


def lathe(profile, segments=20):
    """A closed solid of revolution about Z from (radius, z) pairs, axis to axis."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-4:
            rings.append([bm.verts.new((0, 0, z))])
            continue
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * s / segments), r * math.sin(2 * math.pi * s / segments), z)) for s in range(segments)])
    for a, b in zip(rings, rings[1:]):
        if len(a) == 1 and len(b) == 1:
            continue
        for s in range(segments):
            if len(a) == 1:
                bm.faces.new((a[0], b[(s + 1) % segments], b[s]))
            elif len(b) == 1:
                bm.faces.new((a[s], a[(s + 1) % segments], b[0]))
            else:
                bm.faces.new((a[s], a[(s + 1) % segments], b[(s + 1) % segments], b[s]))
    return bm


def curl(stem, radius, thickness, turns=1.15, sides=5, n=12):
    """build_kit's Curl at prop density (fewer spiral points: props are seen small)."""
    pts = K.curl_points(stem, radius, turns, n)
    radii = [thickness * (1 - 0.55 * i / (len(pts) - 1)) for i in range(len(pts))]
    return K.tube(pts, radii, sides)


def beam(a, b, w, d=None, bevel=0.03):
    """A square timber or bar from point a to point b (Vectors), w by d in section."""
    a, b = Vector(a), Vector(b)
    length = (b - a).length
    bm = K.box(w, d or w, length, bevel=bevel)
    quat = (b - a).normalized().to_track_quat("Z", "Y")
    m = Matrix.Translation((a + b) / 2) @ quat.to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def wobble(bm, amount=0.04, seed=0, axis_scale=(1.0, 1.0, 1.0)):
    """Hand-made unevenness: a low-frequency warp, never noise."""
    k = seed * 1.7 + 0.3
    for vtx in bm.verts:
        c = vtx.co
        d = amount * Vector((
            math.sin(c.z * 0.9 + k) * axis_scale[0],
            math.sin(c.x * 1.3 + c.z * 0.4 + k * 2) * axis_scale[1],
            math.sin(c.x * 0.7 + k * 3) * axis_scale[2],
        ))
        vtx.co = c + d
    return bm


# ------------------------------------------------------------------------------------------------
# Models: named parts, attachments, export, manifest
# ------------------------------------------------------------------------------------------------


def roblox(v):
    return [round(-v[0], 3), round(v[2], 3), round(v[1], 3)]


def roblox_size(v):
    return [round(abs(v[0]), 2), round(abs(v[2]), 2), round(abs(v[1]), 2)]


def tris_of(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


class Model:
    """A prop: parts (name -> (Asset, offset from the pivot)), attachments (name -> (part,
    offset from the pivot)), placed in the review scene at `at`."""

    def __init__(self, name, contract):
        self.name = name
        self.contract = contract  # one line for the manifest: what the code expects
        self.parts = []  # (part name, Asset, offset, texture note)
        self.attachments = {}
        self.objects = {}
        self.at = Vector((0, 0, 0))

    def part(self, part_name, asset, offset=(0, 0, 0), texture="atlas"):
        self.parts.append((part_name, asset, Vector(offset), texture))

    def attach(self, name, part_name, offset):
        self.attachments[name] = (part_name, Vector(offset))

    def build(self, mat, at):
        self.at = Vector(at)
        for part_name, asset, offset, _texture in self.parts:
            obj = K.finalize(asset, mat)
            obj.location = self.at + offset
            self.objects[part_name] = obj
        return self

    def all(self):
        return list(self.objects.values())

    def triangles(self):
        return sum(tris_of(o) for o in self.all())

    def check(self):
        """Budget, single material, UVs in 0..1 and closed-ish meshes, per part."""
        problems = []
        for part_name, obj in self.objects.items():
            mesh = obj.data
            if len(mesh.materials) != 1:
                problems.append(f"{part_name}: {len(mesh.materials)} materials")
            if not all(0 <= d.uv.x <= 1 and 0 <= d.uv.y <= 1 for d in mesh.uv_layers[0].data):
                problems.append(f"{part_name}: UVs outside 0..1")
        budget = BUDGETS.get(self.name, PROP_BUDGET)
        if self.triangles() > budget:
            problems.append(f"{self.triangles()} tris over the {budget} budget")
        return problems

    def manifest(self, export_rel):
        bpy.context.view_layer.update()
        parts = {}
        for part_name, asset, offset, texture in self.parts:
            obj = self.objects[part_name]
            corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
            lo = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
            hi = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
            parts[part_name] = {
                "mesh": obj.name,
                "triangles": tris_of(obj),
                "sizeStuds": roblox_size(hi - lo),
                "boundsCentreFromPivot": roblox((lo + hi) / 2 - self.at),
                "originFromPivot": roblox(offset),
                "origin": asset.pivot,
                "texture": texture,
            }
        return {
            "contract": self.contract,
            "parts": parts,
            "attachments": {
                name: {"part": part_name, "fromPivot": roblox(offset)}
                for name, (part_name, offset) in self.attachments.items()
            },
            "triangles": self.triangles(),
            "budget": BUDGETS.get(self.name, PROP_BUDGET),
            "export": export_rel,
        }


def export(model, export_dir):
    """The model alone, its pivot at the origin (move, export, move back)."""
    os.makedirs(export_dir, exist_ok=True)
    objs = model.all()
    for o in objs:
        o.location -= model.at
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(export_dir, model.name + ".fbx"),
        use_selection=True,
        object_types={"MESH"},
        global_scale=0.01,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        axis_forward="-Z",
        axis_up="Y",
        use_mesh_modifiers=False,
        mesh_smooth_type="FACE",
        bake_anim=False,
        path_mode="COPY",
        embed_textures=False,
    )
    for o in objs:
        o.location += model.at


def silhouette_sheet(models, name, reference_dir, cam_at, look_at, lens=40):
    """The lineup as pure silhouettes against a moonlit sky (the design sheet)."""
    sil = bpy.data.materials.get("M_Silhouette") or bpy.data.materials.new("M_Silhouette")
    sil.use_nodes = True
    bsdf = next(n for n in sil.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.01, 0.008, 0.015, 1)
    bsdf.inputs["Roughness"].default_value = 1
    saved = {}
    for m in models:
        for o in m.all():
            saved[o.name] = o.data.materials[0]
            o.data.materials[0] = sil
    bg = bpy.context.scene.world.node_tree.nodes.get("Background")
    before = tuple(bg.inputs["Color"].default_value)
    bg.inputs["Color"].default_value = (0.32, 0.27, 0.42, 1)
    K.RENDER_DIR = reference_dir
    K.render(name, cam_at, look_at, lens=lens)
    bg.inputs["Color"].default_value = before
    for m in models:
        for o in m.all():
            o.data.materials[0] = saved[o.name]


def render_far(name, cam_at, look_at, lens=35, clip_end=4000.0):
    """build_kit's render with a far clip for landscape pieces (the default camera stops at 100)."""
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("Cam_" + name)
    cam_data.lens = lens
    cam_data.clip_end = clip_end
    cam = bpy.data.objects.new("Cam_" + name, cam_data)
    cam.location = cam_at
    cam.rotation_euler = (Vector(look_at) - Vector(cam_at)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam
    os.makedirs(K.RENDER_DIR, exist_ok=True)
    scene.render.filepath = os.path.join(K.RENDER_DIR, name + ".png")
    bpy.ops.render.render(write_still=True)


def set_hidden(objects, hidden):
    for o in objects:
        o.hide_render = hidden
        o.hide_viewport = hidden


def review_scene(review_dir):
    K.RENDER_DIR = review_dir
    K.setup_render_scene()
    ground = bpy.data.materials.get("M_RenderGround")
    if ground:
        next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = 1.0


def save_blend(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "RenderGround":
            bpy.data.objects.remove(o)
    bpy.ops.wm.save_as_mainfile(filepath=path)
