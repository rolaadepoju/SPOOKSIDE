"""Vampire M2: UV + baked painted textures (background Blender only), the Werewolf bake_textures.py method.

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default.blend \
      --python tools/blender/vampire/bake_vampire.py

Run after build_vampire.py (and before rig_vampire.py). Outputs (the same set as the shipped monsters):
  art/textures/vampire/default/SS_Vampire_Default_Color.png      1024^2 sRGB, material M_Vampire_Default_Body
  art/textures/vampire/default/SS_Vampire_Default_Roughness.png   512^2 linear, same material
  art/textures/vampire/default/SS_Vampire_Default_Eyes.png        256^2, material M_Vampire_Default_Eyes (emissive)
  = 2 materials, within the <= 2 SurfaceAppearance rule.

Method: the 6.5k triangle body is UV unwrapped (smart project), then a 2x Catmull-Clark copy (about 100k triangles) is
painted by a shader (the M1 "Col" colours, the hair region with painted strands and a sleek sheen, ambient
occlusion, convex-edge light and cavity from pointiness, a warm top-plane light, value and hue breakup,
teal/amber separation) and baked selected-to-active onto the low mesh's UVs. So the paint carries detail the
vertex colours of round 5 could not. Saves the .blend (this pipeline's own output).
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_vampire as bv  # noqa: E402

r5 = bv.r5
TEX_DIR = os.path.join(r5.REPO, "art", "textures", "vampire", "default")
BODY, EYES = "SS_Vampire_Default_Body", "SS_Vampire_Default_Eyes"
EYE_GLOW = (1.0, 0.62, 0.08)  # saturated ember amber (a pale colour blows to white at emissive strength)
SUBDIV = 2

# painted-vinyl roughness per (part, material slot); satin 0.45-0.65 per the art bible, trim and fangs glossier
ROUGH = {"coat": 0.7, "cape": 0.68, "collar": 0.66, "head": 0.55, "lid": 0.55, "hands": 0.55, "ears": 0.6, "hair": 0.42, "curl": 0.45, "ink": 0.5, "dark": 0.4, "cream": 0.38, "accent": 0.32}
ROUGH_LINING = 0.5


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

def lin(h):
    return r5.hex_to_linear(h)[:3]


HAIR_STRAND = (0.62, 0.5, 0.78)  # painted strand highlight (linear); skin variants override
HAIR_SHEEN = (0.60, 0.48, 0.78)  # sleek sheen band (linear)


def hi_material(hair_lo, hair_hi, strand=HAIR_STRAND, sheen_col=HAIR_SHEEN, extra=None):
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
    # head-local frame (undo the head's cock and centre) for the hair strands and sheen
    inv = r5.HR.inverted()
    mp = g.node("ShaderNodeMapping", vector_type="POINT")
    mp.inputs["Rotation"].default_value = Euler(inv.to_euler("XYZ")[:], "XYZ")
    mp.inputs["Location"].default_value = inv @ (-r5.HC)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    hsep = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(mp.outputs["Vector"], hsep.inputs[0])
    hx, hy, hz = hsep.outputs
    x, y, z = sep.outputs

    col = g.node("ShaderNodeAttribute", attribute_name="Col").outputs["Color"]
    hairf = g.node("ShaderNodeAttribute", attribute_name="hair").outputs["Fac"]
    # ---- hair: gradient up the skull, strands radiating from the crown, a sleek sheen band, soft value breakup
    az = g.math("ARCTAN2", hx, g.math("MULTIPLY", hy, -1.0))
    noise = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    noise.inputs["Scale"].default_value = 2.3
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    wob = g.math("MULTIPLY", noise.outputs["Fac"], 1.4)
    strand = g.math("SINE", g.math("ADD", g.math("MULTIPLY", az, 64.0), wob))
    strand01 = g.smooth(strand, -0.2, 0.9)
    gradz = g.smooth(hz, 0.2, 1.2)
    hair_base = g.mix(hair_lo, hair_hi, gradz)
    hair_col = g.mix(hair_base, g.mix(hair_base, strand, 0.35), strand01)  # strand highlights
    sheen = g.math("MULTIPLY", g.smooth(hz, 0.5, 0.72), g.smooth(hz, 0.98, 0.78))
    sheen = g.math("MULTIPLY", sheen, 0.3)
    hair_col = g.mix(hair_col, sheen_col, sheen)
    hs = g.node("ShaderNodeHueSaturation")
    hs.inputs["Saturation"].default_value = 1.3
    g.feed(hs.inputs["Color"], col)
    base = g.mix(hs.outputs["Color"], hair_col, g.math("MULTIPLY", hairf, 0.96))
    vert = g.math("ADD", 0.5, g.math("MULTIPLY", g.smooth(z, 0.1, 4.2), 0.5))  # darker low, lighter high (carved light)
    base = g.mix(base, (0.0, 0.0, 0.0), g.math("SUBTRACT", 1.0, vert), "MIX")
    # ---- light (AO is baked separately on the low mesh with many samples and multiplied in main(): the
    # per-sample AO node of the first version left dark ray specks and noisy patches)
    shade = base
    pt = geo.outputs["Pointiness"]
    cavity = g.smooth(pt, 0.5, 0.33)
    shade = g.mix(shade, g.mix(shade, (0.0, 0.0, 0.0), 0.28), cavity)  # painted cavity
    ridge = g.smooth(pt, 0.54, 0.72)
    warm_edge = g.mix(shade, (1.45, 1.18, 0.95), g.math("MULTIPLY", ridge, 0.32), "MULTIPLY")  # edge catches warm light; dark inks stay dark
    nz = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nz.inputs[0])
    top = g.math("MULTIPLY", g.smooth(nz.outputs[2], 0.3, 0.95), 0.6)
    under = g.math("MULTIPLY", g.smooth(nz.outputs[2], -0.1, -0.9), 0.35)  # cool, darker undersides
    lit = g.mix(warm_edge, (1.55, 1.25, 1.0), top, "MULTIPLY")
    lit = g.mix(lit, (0.62, 0.62, 0.85), under, "MULTIPLY")
    # value and hue breakup: a broad drift plus soft vertical brush strokes on the cloth (hand-painted, not grain)
    n1 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n1.inputs["Scale"].default_value = 1.6
    n1.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])
    tint = g.mix((0.88, 0.95, 1.12), (1.12, 1.0, 0.88), n1.outputs["Fac"])
    lit = g.mix(lit, tint, 0.38, "MULTIPLY")
    comb = g.node("ShaderNodeCombineXYZ")
    nt.links.new(g.math("MULTIPLY", x, 4.0), comb.inputs[0])
    nt.links.new(g.math("MULTIPLY", y, 4.0), comb.inputs[1])
    nt.links.new(g.math("MULTIPLY", z, 0.9), comb.inputs[2])
    n2 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n2.inputs["Scale"].default_value = 2.2
    n2.inputs["Detail"].default_value = 0.0
    nt.links.new(comb.outputs[0], n2.inputs["Vector"])
    stroke = g.mix((0.9, 0.9, 0.93), (1.1, 1.08, 1.04), n2.outputs["Fac"])
    lit = g.mix(lit, stroke, g.math("MULTIPLY", g.math("SUBTRACT", 1.0, hairf), 0.5), "MULTIPLY")
    # warm eye emphasis: the skin around each eye flushes amber-rose, the socket just under it sinks into plum
    for sx in (1.0, -1.0):
        dx = g.math("SUBTRACT", hx, 0.45 * sx)
        dz = g.math("SUBTRACT", hz, 0.13)
        d = g.math("POWER", g.math("ADD", g.math("MULTIPLY", dx, dx), g.math("MULTIPLY", dz, dz)), 0.5)
        front = g.smooth(hy, -0.1, -0.7)
        ring = g.math("MULTIPLY", g.math("SUBTRACT", 1.0, g.smooth(d, 0.4, 1.0)), front)
        lit = g.mix(lit, (1.35, 0.92, 0.78), g.math("MULTIPLY", ring, 0.42), "MULTIPLY")
        sock = g.math("MULTIPLY", g.math("SUBTRACT", 1.0, g.smooth(g.math("POWER", g.math("ADD", g.math("MULTIPLY", dx, dx), g.math("MULTIPLY", g.math("SUBTRACT", hz, -0.2), g.math("SUBTRACT", hz, -0.2))), 0.5), 0.2, 0.55)), front)
        lit = g.mix(lit, (0.7, 0.58, 0.82), g.math("MULTIPLY", sock, 0.35), "MULTIPLY")
    if extra is not None:  # skin variants: 3D-space painted details (stripes, trim) baked with the rest
        lit = extra(g, lit, {"x": x, "y": y, "z": z, "hx": hx, "hy": hy, "hz": hz, "col": col, "hairf": hairf})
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


def subdivided_copy(body):
    tmp = body.copy()
    tmp.data = body.data.copy()
    bpy.context.scene.collection.objects.link(tmp)
    sub = tmp.modifiers.new("sub", "SUBSURF")
    sub.levels = sub.render_levels = SUBDIV
    sub.subdivision_type = "CATMULL_CLARK"
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    tmp.modifiers.clear()
    old = tmp.data
    tmp.data = me
    bpy.data.meshes.remove(old)
    tmp.name = "SS_Vampire_HiRes"
    # smooth point attribute "hair": exact mask on the hi-res head vertices
    part = me.attributes["part"].data if "part" in me.attributes else None
    head_id = bv.PARTS.index("head")
    is_head = np.zeros(len(me.vertices), dtype=bool)
    if part is not None:
        for poly in me.polygons:
            if part[poly.index].value == head_id:
                for vi in poly.vertices:
                    is_head[vi] = True
    attr = me.attributes.new("hair", "FLOAT", "POINT")
    inv = r5.HR.inverted()
    for v in me.vertices:
        attr.data[v.index].value = bv.hair_mask(inv @ (v.co - r5.HC)) if is_head[v.index] else 0.0
    print("HI-RES", len(me.polygons), "polys")
    return tmp


def new_image(name, size, alpha=False, float_buffer=True):
    return bpy.data.images.new(name, size, size, alpha=alpha, float_buffer=float_buffer)


def bake_to(low, image, kind="EMIT", samples=1, selected=None):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    bk = scene.render.bake
    bk.margin = 8
    bk.use_selected_to_active = selected is not None
    if selected is not None:
        bk.cage_extrusion = 0.1
        bk.max_ray_distance = 0.16  # short rays: no hits on the coat the legs sit inside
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
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.nodes.active = tex
    return mat


def bake_ao(low, distance, samples, size=1024):
    """Ambient occlusion baked on the low mesh (Cycles AO bake, world distance = the occlusion radius)."""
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
    mi = me.attributes["mi"].data
    col = me.color_attributes.new("rough_col", "FLOAT_COLOR", "CORNER")
    for poly in me.polygons:
        name = bv.PARTS[part[poly.index].value]
        r = ROUGH.get(name, 0.6)
        if name in ("cape", "collar") and mi[poly.index].value == 1:
            r = ROUGH_LINING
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
    return save_png("SS_Vampire_Default_Roughness", np.clip(px, 0, 1), size, linear=True)


def final_material(name, color_img, rough_img=None, emissive=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = color_img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.6
    if rough_img is not None:
        rt = nt.nodes.new("ShaderNodeTexImage")
        rt.image = rough_img
        nt.links.new(rt.outputs["Color"], bsdf.inputs["Roughness"])
    if emissive:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.5
    return mat


def main():
    if not bpy.app.background:
        raise SystemExit("bake_vampire.py: run in background Blender only")
    os.makedirs(TEX_DIR, exist_ok=True)
    body, eyes = bpy.data.objects[BODY], bpy.data.objects[EYES]
    for o in (body, eyes):
        o.data.materials.clear()
        for m in list(o.modifiers):
            o.modifiers.remove(m)
    unwrap(body, 0.003)
    unwrap(eyes, 0.02)
    hi = subdivided_copy(body)
    hi.data.materials.append(hi_material(lin("#2B1A40"), lin("#5A4078")))
    body.data.materials.clear()
    target = new_image("color_raw", 1024)
    body.data.materials.append(low_target_material(target))
    color = bake_to(body, target, "EMIT", samples=8, selected=hi)
    body.data.materials.clear()
    bpy.data.objects.remove(hi, do_unlink=True)
    # large-form AO (the shipped-family method: baked on the low mesh with many samples) and a tight crevice AO
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    ao_big = bake_ao(body, 0.75, 96)
    ao_tight = bake_ao(body, 0.16, 96)
    shade = (0.42 + 0.58 * ao_big[..., :1]) * (0.74 + 0.26 * ao_tight[..., :1])
    color[..., :3] *= shade
    rgb = to_srgb(color[..., :3])
    color = np.concatenate([np.clip(rgb, 0, 1), np.ones_like(color[..., :1])], axis=-1)
    color_img = save_png("SS_Vampire_Default_Color", color, 1024)
    rough_img = bake_roughness(body, 512)
    # eyes: saturated ember amber plates with a lighter centre (carved-light), baked flat from the low mesh
    eyes.data.materials.clear()
    et = new_image("eyes_raw", 256)
    mat = bpy.data.materials.new("SS_BakeEyes")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = Graph(nt)
    out = g.node("ShaderNodeOutputMaterial")
    em = g.node("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    tc = g.node("ShaderNodeTexCoord")
    sep = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    # a lighter amber toward each plate's upper rim (the lid casts the shade below)
    glow = g.mix(EYE_GLOW, (1.0, 0.82, 0.3), g.smooth(sep.outputs[2], 5.0, 5.4))
    nt.links.new(glow, em.inputs["Color"])
    tex = g.node("ShaderNodeTexImage")
    tex.image = et
    nt.nodes.active = tex
    eyes.data.materials.append(mat)
    ec = bake_to(eyes, et)
    erg = to_srgb(ec[..., :3])
    ec = np.concatenate([np.clip(erg, 0, 1), np.ones_like(ec[..., :1])], axis=-1)
    eye_img = save_png("SS_Vampire_Default_Eyes", ec, 256)
    eyes.data.materials.clear()
    body.data.materials.append(final_material("M_Vampire_Default_Body", color_img, rough_img))
    eyes.data.materials.append(final_material("M_Vampire_Default_Eyes", eye_img, emissive=True))
    for m in [m for m in bpy.data.materials if m.name.startswith("SS_Bake")]:
        bpy.data.materials.remove(m)
    for i in [i for i in bpy.data.images if i.name.endswith("_raw")]:
        bpy.data.images.remove(i)
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, eye_img.filepath)


if __name__ == "__main__":
    main()




