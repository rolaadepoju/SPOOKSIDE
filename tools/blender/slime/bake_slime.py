"""Slime final mesh + painted bake (background Blender only).

  blender -b --factory-startup --python tools/blender/slime/bake_slime.py

Builds the D_MeltLean goo (slime_shape.py) at 0.06 stud voxels (the hi-res paint source), quad-remeshes a clean low mesh
(even quad loops, about 2,700 quads), UV unwraps it, paints the hi-res with an emission shader (deep teal core, lighter
rim, cavity, moonlit plum undersides, painted highlight shapes, internal value blobs, the carved face: sockets, a big
crooked grin with an amber glint, one embedded plum button) and bakes selected-to-active, with AO baked separately on
the low mesh. Writes the three textures and art/blender/monsters/slime/default/SS_Slime_Mesh.blend with
SS_Slime_Default_Body (M_Slime_Default_Body) and SS_Slime_Default_Eyes (M_Slime_Default_Eyes).
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import slime_shape as ss  # noqa: E402

REPO = ss.REPO
TEX_DIR = os.path.join(REPO, "art", "textures", "slime", "default")
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "slime", "default", "SS_Slime_Mesh.blend")
BODY, EYES = "SS_Slime_Default_Body", "SS_Slime_Default_Eyes"
EYE_GLOW = (1.0, 0.36, 0.03)
TARGET_QUADS = 2700


def lin(h):
    return ss.bo.hex_to_linear(h)[:3]


class Graph:
    def __init__(self, nt):
        self.nt = nt

    def node(self, kind, **props):
        n = self.nt.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def feed(self, socket, value):
        if isinstance(value, (int, float)):
            socket.default_value = value
        elif isinstance(value, tuple):
            socket.default_value = (*value, 1.0) if len(value) == 3 else value
        else:
            self.nt.links.new(value, socket)

    def math(self, op, a, b=0.0, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        self.feed(n.inputs[0], a)
        self.feed(n.inputs[1], b)
        return n.outputs[0]

    def smooth(self, value, lo, hi):
        n = self.node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.feed(n.inputs["Value"], value)
        n.inputs["From Min"].default_value = lo
        n.inputs["From Max"].default_value = hi
        return n.outputs["Result"]

    def mix(self, a, b, fac, blend="MIX"):
        n = self.node("ShaderNodeMix", data_type="RGBA", blend_type=blend)
        self.feed(n.inputs["Factor"], fac)
        self.feed(n.inputs[6], a)
        self.feed(n.inputs[7], b)
        return n.outputs[2]


def set_color_attr(me, name, rgba):
    a = me.color_attributes.new(name, "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.ascontiguousarray(rgba, dtype=np.float32).ravel())


def paint_attributes(me):
    co, nr = ss.mesh_arrays(me)
    f = ss.feature_masks(co, nr)
    n = len(co)
    set_color_attr(me, "mask", np.stack([f["mouth"], f["socket"], f["button"], f["glint"]], axis=1))
    thin = ss.thinness(co)
    set_color_attr(me, "mask2", np.stack([f["holes"], f["rim"], thin, f["streak"]], axis=1))
    set_color_attr(me, "mask3", np.stack([f["haze"], f["bounce"], np.zeros(n), np.ones(n)], axis=1))


def hi_material():
    mat = bpy.data.materials.new("SS_BakeHi")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = Graph(nt)
    out = g.node("ShaderNodeOutputMaterial")
    emit = g.node("ShaderNodeEmission")
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    geo = g.node("ShaderNodeNewGeometry")
    tc = g.node("ShaderNodeTexCoord")
    sep = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    x, y, z = sep.outputs
    nsep = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nsep.inputs[0])
    nx, ny, nz = nsep.outputs
    pt = geo.outputs["Pointiness"]
    m1 = g.node("ShaderNodeAttribute", attribute_name="mask")
    m2 = g.node("ShaderNodeAttribute", attribute_name="mask2")
    m3 = g.node("ShaderNodeAttribute", attribute_name="mask3")
    s1, s2, s3 = (g.node("ShaderNodeSeparateColor") for _ in range(3))
    nt.links.new(m1.outputs["Color"], s1.inputs[0])
    nt.links.new(m2.outputs["Color"], s2.inputs[0])
    nt.links.new(m3.outputs["Color"], s3.inputs[0])
    mouth, socket, button = s1.outputs[0], s1.outputs[1], s1.outputs[2]
    glint = m1.outputs["Alpha"]
    holes, rim, thin = s2.outputs[0], s2.outputs[1], s2.outputs[2]
    streak = m2.outputs["Alpha"]
    haze, bounce = s3.outputs[0], s3.outputs[1]
    # goo: deep dark teal core where thick, lighter saturated aqua where thin (drips, curl tip, nubs, puddle edge)
    core = g.mix(lin("#0A3640"), lin("#16706F"), g.smooth(z, 0.3, 5.0))
    base = g.mix(core, lin("#2FD6C0"), g.math("MULTIPLY", g.smooth(thin, 0.0, 0.85), 0.9))
    # internal value shapes: broad darker blobs sitting inside the thick goo
    n1 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n1.inputs["Scale"].default_value = 1.1
    n1.inputs["Detail"].default_value = 0.0
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])
    blob = g.smooth(n1.outputs["Fac"], 0.46, 0.62)
    base = g.mix(base, (0.7, 0.85, 0.9), g.math("MULTIPLY", blob, g.math("SUBTRACT", 1.0, thin)), "MULTIPLY")
    # cavity, then a lighter painted rim band on the surfaces that face away from the front camera (sides and top)
    cavity = g.smooth(pt, 0.5, 0.33)
    shade = g.mix(base, lin("#06242E"), g.math("MULTIPLY", cavity, 0.55))
    side = g.smooth(g.math("SUBTRACT", 1.0, g.math("ABSOLUTE", ny)), 0.72, 0.96)
    rimband = g.math("MULTIPLY", side, 0.6)
    shade = g.mix(shade, lin("#6BEAD2"), rimband)
    top = g.math("MULTIPLY", g.smooth(nz, 0.4, 0.95), 0.25)
    lit = g.mix(shade, (1.3, 1.25, 1.1), top, "MULTIPLY")
    under = g.math("MULTIPLY", g.smooth(nz, -0.1, -0.9), 0.5)
    lit = g.mix(lit, (0.6, 0.48, 0.85), under, "MULTIPLY")  # plum moonlight on the undersides
    back = g.math("MULTIPLY", g.smooth(ny, 0.2, 0.9), 0.4)
    lit = g.mix(lit, (0.7, 0.58, 0.92), back, "MULTIPLY")
    # the carved face, a faint warm amber bounce under the eyes, the button under a soft haze, painted streaks
    lit = g.mix(lit, lin("#FF9A3C"), g.math("MULTIPLY", bounce, 0.2))
    lit = g.mix(lit, lin("#16243A"), g.math("MULTIPLY", socket, 0.95))
    lit = g.mix(lit, lin("#1D0B28"), mouth)
    lit = g.mix(lit, lin("#FFB347"), glint)
    lit = g.mix(lit, lin("#4A2A63"), g.math("MULTIPLY", button, 1.0))
    lit = g.mix(lit, lin("#C98A3E"), g.math("MULTIPLY", rim, 0.6))
    lit = g.mix(lit, lin("#241032"), g.math("MULTIPLY", holes, 0.8))
    lit = g.mix(lit, lin("#58D3BF"), g.math("MULTIPLY", haze, 0.22))  # the button looks submerged under lighter goo
    lit = g.mix(lit, lin("#E4FFF6"), g.math("MULTIPLY", streak, 0.92))  # crisp vinyl-toy streaks
    nt.links.new(lit, emit.inputs["Color"])
    return mat


def unwrap(obj, margin):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=margin, area_weight=0.6)
    bpy.ops.object.mode_set(mode="OBJECT")


def new_image(name, size):
    return bpy.data.images.new(name, size, size, alpha=False, float_buffer=True)


def bake_to(low, image, kind="EMIT", samples=1, selected=None):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    bk = scene.render.bake
    bk.margin = 8
    bk.use_selected_to_active = selected is not None
    if selected is not None:
        bk.cage_extrusion = 0.15
        bk.max_ray_distance = 0.3
    bpy.ops.object.select_all(action="DESELECT")
    if selected is not None:
        selected.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type=kind)
    return np.array(image.pixels[:], dtype=np.float32).reshape(image.size[1], image.size[0], 4)


def save_png(name, pixels, size, linear=False):
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.pixels = pixels.ravel()
    path = os.path.join(TEX_DIR, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.filepath = path
    img.source = "FILE"
    img.reload()
    if linear:
        img.colorspace_settings.name = "Non-Color"
    return img


def to_srgb(rgb):
    return np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055)


def low_target_material(image):
    mat = bpy.data.materials.new("SS_BakeLow")
    mat.use_nodes = True
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    mat.node_tree.nodes.active = tex
    return mat


def bake_ao(low, distance, samples, size=1024):
    bpy.context.scene.world.light_settings.distance = distance
    target = new_image("ao_raw", size)
    low.data.materials.clear()
    low.data.materials.append(low_target_material(target))
    px = bake_to(low, target, "AO", samples=samples)
    low.data.materials.clear()
    bpy.data.images.remove(target)
    return px


def final_material(name, color_img, rough_img=None, emissive=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = color_img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.4
    if rough_img is not None:
        rt = nt.nodes.new("ShaderNodeTexImage")
        rt.image = rough_img
        nt.links.new(rt.outputs["Color"], bsdf.inputs["Roughness"])
    if emissive:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.5
    return mat


def shift_to_ground(obj):
    zs = [v.co.z for v in obj.data.vertices]
    dz = -min(zs)
    for v in obj.data.vertices:
        v.co.z += dz
    return dz


def make_low(hi):
    low = hi.copy()
    low.data = hi.data.copy()
    low.name = BODY
    bpy.context.scene.collection.objects.link(low)
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    # strip the paint attributes: the low mesh is rebuilt
    for a in list(low.data.color_attributes):
        low.data.color_attributes.remove(a)
    bpy.ops.object.quadriflow_remesh(mode="FACES", target_faces=TARGET_QUADS, use_mesh_symmetry=False, use_preserve_sharp=False, use_preserve_boundary=False, smooth_normals=True, seed=3)
    for p in low.data.polygons:
        p.use_smooth = True
    return low


def main():
    if not bpy.app.background:
        raise SystemExit("bake_slime.py: run in background Blender only")
    os.makedirs(TEX_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    hi = ss.make_goo(voxel=0.06, smooth_iters=12, name="SS_Slime_HiRes")
    print("HI tris", sum(len(p.vertices) - 2 for p in hi.data.polygons))
    eyes = ss.eye_object(hi, name=EYES)
    paint_attributes(hi.data)
    low = make_low(hi)
    low.data.materials.clear()
    tris = sum(len(p.vertices) - 2 for p in low.data.polygons)
    print("LOW tris", tris, "polys", len(low.data.polygons))
    # rig-readiness: per-face region id (0 puddle, 1 torso, 2 head)
    co, _ = ss.mesh_arrays(low.data, faces=True)
    pa = low.data.attributes.new("part", "INT", "FACE")
    pa.data.foreach_set("value", ss.mass_index(co).astype(np.int32))
    unwrap(low, 0.003)
    unwrap(eyes, 0.02)
    hi.data.materials.append(hi_material())
    target = new_image("color_raw", 1024)
    low.data.materials.append(low_target_material(target))
    color = bake_to(low, target, "EMIT", samples=8, selected=hi)
    low.data.materials.clear()
    bpy.data.objects.remove(hi, do_unlink=True)
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    ao_big = bake_ao(low, 0.8, 96)
    ao_tight = bake_ao(low, 0.16, 96)
    shade = (0.5 + 0.5 * ao_big[..., :1]) * (0.8 + 0.2 * ao_tight[..., :1])
    color[..., :3] *= shade
    rgb = to_srgb(color[..., :3])
    color = np.concatenate([np.clip(rgb, 0, 1), np.ones_like(color[..., :1])], axis=-1)
    color_img = save_png("SS_Slime_Default_Color", color, 1024)
    # wet-vinyl roughness: glossy goo, a touch rougher in the dark painted face
    rough = np.full((512, 512, 4), 0.2, dtype=np.float32)
    rough[..., 3] = 1.0
    rough_img = save_png("SS_Slime_Default_Roughness", rough, 512, linear=True)
    # eyes: ember amber plates, lighter toward the front-top (carved light), baked flat from the low mesh
    et = new_image("eyes_raw", 256)
    mat = bpy.data.materials.new("SS_BakeEyes")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = Graph(nt)
    out = g.node("ShaderNodeOutputMaterial")
    em = g.node("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    geo = g.node("ShaderNodeNewGeometry")
    ns = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], ns.inputs[0])
    glow = g.mix(EYE_GLOW, (1.0, 0.6, 0.12), g.smooth(g.math("ADD", g.math("MULTIPLY", ns.outputs[1], -0.6), ns.outputs[2]), 0.2, 1.0))
    nt.links.new(glow, em.inputs["Color"])
    tex = g.node("ShaderNodeTexImage")
    tex.image = et
    nt.nodes.active = tex
    eyes.data.materials.append(mat)
    ec = bake_to(eyes, et)
    ec = np.concatenate([np.clip(to_srgb(ec[..., :3]), 0, 1), np.ones_like(ec[..., :1])], axis=-1)
    eye_img = save_png("SS_Slime_Default_Eyes", ec, 256)
    eyes.data.materials.clear()
    low.data.materials.append(final_material("M_Slime_Default_Body", color_img, rough_img))
    eyes.data.materials.append(final_material("M_Slime_Default_Eyes", eye_img, emissive=True))
    for m in [m for m in bpy.data.materials if m.name.startswith("SS_Bake")]:
        bpy.data.materials.remove(m)
    for i in [i for i in bpy.data.images if i.name.endswith("_raw")]:
        bpy.data.images.remove(i)
    dz = shift_to_ground(low)
    for v in eyes.data.vertices:
        v.co.z += dz
    print("SHIFT", dz)
    all_tris = tris + sum(len(p.vertices) - 2 for p in eyes.data.polygons)
    print("FINAL tris body", tris, "eyes", all_tris - tris, "total", all_tris)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("BAKED", color_img.filepath, eye_img.filepath)


main()
