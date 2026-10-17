"""Mummy UV + painted bake (background Blender only), the Vampire bake method:

  blender -b --factory-startup --python tools/blender/mummy/bake_mummy.py

Builds the low mesh (build_mummy.build(1.0), 4.5-6.5k tris), UV unwraps it, builds a dense copy of the SAME
parametric surface (res 3: finer carved wraps, crisp painted face and stripes in the "Col" vertex paint), paints it
with an emission shader (large-form value gradient, painted cavity and warm edge light from pointiness, a warm top
plane, cool plum undersides, low-frequency hue/value drift) and bakes it selected-to-active onto the low UVs. AO is
baked SEPARATELY on the low mesh (large and tight radius) and multiplied in. Roughness by part. Eyes are baked from
a dense eye copy. Outputs (like the shipped monsters):
  art/textures/mummy/default/SS_Mummy_Default_Color.png     1024 sRGB   (material M_Mummy_Default_Body)
  art/textures/mummy/default/SS_Mummy_Default_Roughness.png  512 linear (same material)
  art/textures/mummy/default/SS_Mummy_Default_Eyes.png       256        (material M_Mummy_Default_Eyes, emissive)
Saves art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend (mesh + UVs + materials, relative texture paths).
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_mummy as bm  # noqa: E402

REPO = bm.REPO
TEX_DIR = os.path.join(REPO, "art", "textures", "mummy", "default")
HI_RES = 3.0
ROUGH = {"body": 0.78, "head": 0.62, "cloth": 0.82, "limb": 0.78, "tail": 0.76, "accent": 0.34, "lid": 0.7}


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
    col = g.node("ShaderNodeAttribute", attribute_name="Col").outputs["Color"]
    hs = g.node("ShaderNodeHueSaturation")
    hs.inputs["Saturation"].default_value = 1.08
    g.feed(hs.inputs["Color"], col)
    base = hs.outputs["Color"]
    # large-form value gradient: darker at the feet, lighter toward the headcloth (carved candle light)
    vert = g.math("ADD", 0.78, g.math("MULTIPLY", g.smooth(z, 0.2, 6.2), 0.22))
    base = g.mix(base, (0.0, 0.0, 0.0), g.math("SUBTRACT", 1.0, vert), "MIX")
    shade = base
    pt = geo.outputs["Pointiness"]
    cavity = g.smooth(pt, 0.5, 0.34)
    shade = g.mix(shade, g.mix(shade, (0.0, 0.0, 0.0), 0.32), cavity)  # painted cavity: the carved wraps deepen
    ridge = g.smooth(pt, 0.54, 0.72)
    shade = g.mix(shade, (1.5, 1.2, 0.9), g.math("MULTIPLY", ridge, 0.3), "MULTIPLY")  # raised edges catch warm light
    nz = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nz.inputs[0])
    top = g.math("MULTIPLY", g.smooth(nz.outputs[2], 0.3, 0.95), 0.55)
    under = g.math("MULTIPLY", g.smooth(nz.outputs[2], -0.1, -0.9), 0.4)  # cool plum undersides
    lit = g.mix(shade, (1.5, 1.22, 0.95), top, "MULTIPLY")
    lit = g.mix(lit, (0.66, 0.58, 0.8), under, "MULTIPLY")
    # low-frequency hue/value drift (tea-dyed linen: patches of amber and cream), not grain
    n1 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n1.inputs["Scale"].default_value = 1.5
    n1.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])
    tint = g.mix((0.9, 0.93, 1.08), (1.1, 1.02, 0.88), n1.outputs["Fac"])
    lit = g.mix(lit, tint, 0.4, "MULTIPLY")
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


def low_target_material(image):
    mat = bpy.data.materials.new("SS_BakeLow")
    mat.use_nodes = True
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    mat.node_tree.nodes.active = tex
    return mat


def bake_to(low, image, kind="EMIT", samples=1, selected=None):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    b = scene.render.bake
    b.margin = 8
    b.use_selected_to_active = selected is not None
    if selected is not None:
        b.cage_extrusion = 0.08
        b.max_ray_distance = 0.18
    bpy.ops.object.select_all(action="DESELECT")
    if selected is not None:
        selected.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type=kind)
    return np.array(image.pixels[:], dtype=np.float32).reshape(image.size[1], image.size[0], 4)


def to_srgb(rgb):
    return np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055)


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


def bake_ao(low, distance, samples, size=1024):
    bpy.context.scene.world.light_settings.distance = distance
    target = new_image("ao_raw", size)
    low.data.materials.clear()
    low.data.materials.append(low_target_material(target))
    px = bake_to(low, target, "AO", samples=samples)
    low.data.materials.clear()
    bpy.data.images.remove(target)
    return px


def bake_roughness(low, size):
    me = low.data
    part = me.attributes["part"].data
    col = me.color_attributes.new("rough_col", "FLOAT_COLOR", "CORNER")
    for poly in me.polygons:
        r = ROUGH.get(bm.PARTS[part[poly.index].value], 0.75)
        for li in poly.loop_indices:
            col.data[li].color = (r, r, r, 1.0)
    target = new_image("rough_raw", size)
    mat = bpy.data.materials.new("SS_BakeRough")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "rough_col"
    nt.links.new(attr.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = target
    nt.nodes.active = tex
    me.materials.clear()
    me.materials.append(mat)
    px = bake_to(low, target)
    px[..., 3] = 1.0
    me.materials.clear()
    me.color_attributes.remove(me.color_attributes["rough_col"])
    return save_png("SS_Mummy_Default_Roughness", np.clip(px, 0, 1), size, linear=True)


def final_material(name, color_img, rough_img=None, emissive=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = color_img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.7
    if rough_img is not None:
        rt = nt.nodes.new("ShaderNodeTexImage")
        rt.image = rough_img
        nt.links.new(rt.outputs["Color"], bsdf.inputs["Roughness"])
    if emissive:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.5
    nt.nodes.active = tex
    return mat


def emit_from_col_material():
    mat = bpy.data.materials.new("SS_BakeEyesHi")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_name = "Col"
    nt.links.new(at.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def main():
    if not bpy.app.background:
        raise SystemExit("bake_mummy.py: background Blender only")
    os.makedirs(TEX_DIR, exist_ok=True)
    body, eyes = bm.build(1.0)
    hi_body, hi_eyes = bm.build(HI_RES, clear=False, suffix="_Hi")
    bm.report(body, eyes)
    unwrap(body, 0.004)
    unwrap(eyes, 0.02)
    # ---- colour: painted dense copy -> low UVs ----
    hi_body.data.materials.append(hi_material())
    target = new_image("color_raw", 1024)
    body.data.materials.append(low_target_material(target))
    color = bake_to(body, target, "EMIT", samples=4, selected=hi_body)
    body.data.materials.clear()
    bpy.data.objects.remove(hi_body, do_unlink=True)
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    ao_big = bake_ao(body, 0.8, 96)
    ao_tight = bake_ao(body, 0.16, 96)
    shade = (0.55 + 0.45 * ao_big[..., :1]) * (0.78 + 0.22 * ao_tight[..., :1])
    color[..., :3] *= shade
    rgb = to_srgb(color[..., :3])
    color = np.concatenate([np.clip(rgb, 0, 1), np.ones_like(color[..., :1])], axis=-1)
    color_img = save_png("SS_Mummy_Default_Color", color, 1024)
    rough_img = bake_roughness(body, 512)
    # ---- eyes ----
    hi_eyes.data.materials.append(emit_from_col_material())
    et = new_image("eyes_raw", 256)
    eyes.data.materials.append(low_target_material(et))
    ec = bake_to(eyes, et, "EMIT", samples=4, selected=hi_eyes)
    bpy.data.objects.remove(hi_eyes, do_unlink=True)
    erg = to_srgb(ec[..., :3])
    ec = np.concatenate([np.clip(erg, 0, 1), np.ones_like(ec[..., :1])], axis=-1)
    eye_img = save_png("SS_Mummy_Default_Eyes", ec, 256)
    eyes.data.materials.clear()
    body.data.materials.append(final_material("M_Mummy_Default_Body", color_img, rough_img))
    eyes.data.materials.append(final_material("M_Mummy_Default_Eyes", eye_img, emissive=True))
    for m in [m for m in bpy.data.materials if m.name.startswith("SS_Bake")]:
        bpy.data.materials.remove(m)
    for i in [i for i in bpy.data.images if i.name.endswith("_raw")]:
        bpy.data.images.remove(i)
    out = bm.OUT_FINAL
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=out)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, eye_img.filepath)


if __name__ == "__main__":
    main()
