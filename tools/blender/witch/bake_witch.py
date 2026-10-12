"""Witch material pass: bake the painted felt-and-wool atlas, roughness and glow, assign export materials.

Background Blender only, on the builder's output (re-run after every build_witch.py):
  blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default.blend \
      --python tools/blender/witch/bake_witch.py

Colour is painted in object space at rest pose from the builder's paint regions plus a few smooth
per-vertex fields, so edges are clean curves:
- heavy felt hat (darkest teal-black) with a moonlit sheen up the crown and worn, lighter brim edge;
- thick wool robe a step lighter, lit from above, with a bone-thread hem stitch and a stitched patch;
- one felt patch on the crown sewn with the only magenta (the Hex Gust signal colour, kept tiny);
- plum lining (sleeve cuffs, hat band, inside the hem); bone-cream glove with darker nail tips;
- the face hollow painted to near-black (the builder's shade field);
- large-form AO multiplied in; a broad, low-contrast felt value drift (never fine cloth noise).
Base colours don't survive FBX import, so the result is two textured materials (<= 2 SurfaceAppearances):
  M_Witch_Default_Body -> SS_Witch_Default_Color.png (1024^2) + SS_Witch_Default_Roughness.png (512^2)
  M_Witch_Default_Glow -> SS_Witch_Default_Glow.png (256^2), emissive (importer: EmissiveMaskContent)
Saves the .blend (it is this pipeline's own output).
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import spooky_rig  # noqa: E402

TEX_DIR = os.path.join(spooky_rig.REPO, "art", "textures", "witch", "default")
BZ, CROWN_AXIS = 3.75, (0.0, 0.08)

# PROVISIONAL palette (linear). Deep teal-black family; plum lining; bone-cream glove.
ROBE = (0.034, 0.072, 0.076)
HAT = (0.022, 0.05, 0.058)
LINING = (0.12, 0.028, 0.085)
VOID = (0.004, 0.004, 0.006)
GLOVE = (0.62, 0.54, 0.4)
NAIL = (0.3, 0.25, 0.2)
THREAD = (0.42, 0.37, 0.28)  # bone thread
PATCH = (0.05, 0.095, 0.08)  # greener wool patch on the robe
HAT_PATCH = (0.07, 0.05, 0.075)  # faded plum-felt patch on the crown
MAGENTA = (0.55, 0.02, 0.22)  # the only magenta: the crown patch stitches
GLOW_HOT, GLOW_EDGE = (1.0, 0.78, 0.3), (1.0, 0.6, 0.12)  # candle-yellow, never pumpkin orange
REGION_COLOR = {0: ROBE, 1: HAT, 2: HAT, 3: LINING, 4: VOID, 5: GLOW_EDGE, 6: GLOVE, 7: NAIL, 8: LINING}
# Fabric reads matte with a soft sheen; the glove is the satin painted-collectible finish.
ROUGHNESS = {0: 0.8, 1: 0.86, 2: 0.86, 3: 0.72, 4: 0.92, 5: 0.5, 6: 0.5, 7: 0.4, 8: 0.72}


class Graph:
    """Tiny helper to build shader math graphs from Python (as in the Werewolf bake)."""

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

    def math(self, op, a, b=0.0):
        n = self.node("ShaderNodeMath", operation=op)
        self.feed(n.inputs[0], a)
        self.feed(n.inputs[1], b)
        return n.outputs[0]

    def smooth(self, value, lo, hi):
        """0 at lo -> 1 at hi (smoothstep; lo may be > hi to invert)."""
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

    def attr(self, name):
        return self.node("ShaderNodeAttribute", attribute_name=name).outputs["Fac"]


def fields(body):
    """Per-corner base colour plus smooth point fields the shader can't derive from position."""
    mesh = body.data
    reg = mesh.attributes["region"]
    col = mesh.color_attributes.new("base_col", "FLOAT_COLOR", "CORNER")
    regf = mesh.attributes.new("regionf", "FLOAT", "FACE")  # Cycles reads float attributes reliably
    for p in mesh.polygons:
        regf.data[p.index].value = reg.data[p.index].value
    shade = mesh.attributes.get("shade")
    for p in mesh.polygons:
        r = reg.data[p.index].value
        base = Vector(REGION_COLOR[r])
        for li in p.loop_indices:
            vi = mesh.loops[li].vertex_index
            s = shade.data[vi].value if (shade and r == 0) else 0.0
            c = base.lerp(Vector(VOID), s)
            col.data[li].color = (*c, 1.0)
    # crown parameter (0 at the brim -> 1 at the curl tip) and brim rim (0 inner -> 1 outer edge)
    hat_verts = {vi for p in mesh.polygons if reg.data[p.index].value in (1, 2) for vi in p.vertices}
    brim_verts = {vi for p in mesh.polygons if reg.data[p.index].value == 2 for vi in p.vertices}
    ct = mesh.attributes.new("ct", "FLOAT", "POINT")
    rim = mesh.attributes.new("rim", "FLOAT", "POINT")
    zs = [mesh.vertices[i].co.z for i in hat_verts]
    lo, hi = BZ, max(zs)
    for i in hat_verts:
        co = mesh.vertices[i].co
        ct.data[i].value = max(0.0, min(1.0, (co.z - lo) / (hi - lo)))
        if i in brim_verts:
            rim.data[i].value = math.hypot(co.x / 2.15, (co.y - 0.1) / 1.55)
    # crown patch centre: the front-left crown surface a third of the way up
    best = min((mesh.vertices[i].co for i in hat_verts if i not in brim_verts and 4.35 < mesh.vertices[i].co.z < 4.65
                and mesh.vertices[i].co.x > 0.15), key=lambda co: co.y + 0.4 * abs(co.x - 0.5))
    return best


def paint_material(image, patch_c):
    mat = bpy.data.materials.new("SS_Bake")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = Graph(nt)
    out = g.node("ShaderNodeOutputMaterial")
    emit = g.node("ShaderNodeEmission")
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    geo = g.node("ShaderNodeNewGeometry")
    xyz = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Position"], xyz.inputs[0])
    x, y, z = xyz.outputs
    region = g.attr("regionf")
    base = g.node("ShaderNodeAttribute", attribute_name="base_col").outputs["Color"]

    def region_mask(rid):
        d = g.math("ABSOLUTE", g.math("SUBTRACT", region, float(rid)))
        return g.math("LESS_THAN", d, 0.5)

    robe, hat, brim = region_mask(0), region_mask(1), region_mask(2)
    hatlike = g.math("MAXIMUM", hat, brim)
    color = base
    # moonlit top light on the cloth: hem darker, shoulders and hat lighter
    top = g.smooth(z, 0.1, 3.6)
    color = g.mix(color, g.mix(color, (0.0, 0.0, 0.0), 0.32), g.math("MULTIPLY", g.math("SUBTRACT", 1.0, top), robe))
    # felt sheen up the crown toward the curl, and a worn lighter brim edge
    ct, rim = g.attr("ct"), g.attr("rim")
    sheen = g.math("MULTIPLY", g.smooth(ct, 0.25, 0.95), hat)
    color = g.mix(color, (0.07, 0.13, 0.14), g.math("MULTIPLY", sheen, 0.55))
    edge = g.math("MULTIPLY", g.smooth(rim, 0.86, 1.0), brim)
    color = g.mix(color, (0.08, 0.14, 0.145), g.math("MULTIPLY", edge, 0.7))
    # broad felt/wool value drift (low contrast, large scale)
    noise = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    noise.inputs["Scale"].default_value = 1.3
    noise.inputs["Detail"].default_value = 1.0
    nt.links.new(geo.outputs["Position"], noise.inputs["Vector"])
    drift = g.math("MULTIPLY", g.math("SUBTRACT", noise.outputs["Fac"], 0.5), 0.35)
    cloth = g.math("MAXIMUM", robe, hatlike)
    color = g.mix(color, (1.0, 1.0, 1.0), g.math("MULTIPLY", g.math("MAXIMUM", drift, 0.0), cloth), blend="MULTIPLY")
    color = g.mix(color, g.mix(color, (0.0, 0.0, 0.0), 0.5), g.math("MULTIPLY", g.math("MAXIMUM", g.math("MULTIPLY", drift, -1.0), 0.0), cloth))
    # carved paint: convex fold ridges catch moonlight, V creases sink (mesh curvature, Cycles bake)
    point = geo.outputs["Pointiness"]
    ridge, crease = g.smooth(point, 0.5, 0.57), g.smooth(point, 0.5, 0.43)
    color = g.mix(color, (0.085, 0.15, 0.16), g.math("MULTIPLY", g.math("MULTIPLY", ridge, 0.6), cloth))
    color = g.mix(color, (0.0, 0.0, 0.0), g.math("MULTIPLY", g.math("MULTIPLY", crease, 0.6), cloth))
    glove = g.math("MAXIMUM", region_mask(6), region_mask(7))
    color = g.mix(color, (0.86, 0.8, 0.66), g.math("MULTIPLY", g.math("MULTIPLY", ridge, 0.5), glove))
    color = g.mix(color, (0.3, 0.24, 0.17), g.math("MULTIPLY", g.math("MULTIPLY", crease, 0.6), glove))
    theta = g.math("ARCTAN2", x, g.math("SUBTRACT", 0.05, y))
    # bone-thread hem stitch: a dashed line just above the uneven hem
    ru = g.attr("ru")
    line = g.smooth(g.math("ABSOLUTE", g.math("SUBTRACT", ru, 0.08)), 0.011, 0.004)
    dash = g.smooth(g.math("SINE", g.math("MULTIPLY", theta, 64.0)), 0.05, 0.45)
    color = g.mix(color, THREAD, g.math("MULTIPLY", g.math("MULTIPLY", line, dash), robe))
    # stitched wool patch, back-left of the robe
    dx = g.math("DIVIDE", g.math("MULTIPLY", g.math("SUBTRACT", theta, 2.25), 1.35), 0.4)
    dz = g.math("DIVIDE", g.math("SUBTRACT", z, 1.15), 0.34)
    box = g.math("MAXIMUM", g.math("ABSOLUTE", dx), g.math("ABSOLUTE", dz))
    patch = g.math("MULTIPLY", g.smooth(box, 1.0, 0.95), robe)
    color = g.mix(color, PATCH, patch)
    seam = g.smooth(g.math("ABSOLUTE", g.math("SUBTRACT", box, 0.92)), 0.035, 0.012)
    xdash = g.smooth(g.math("SINE", g.math("MULTIPLY", g.math("ADD", dx, dz), 26.0)), 0.1, 0.5)
    color = g.mix(color, THREAD, g.math("MULTIPLY", g.math("MULTIPLY", seam, xdash), robe))
    # felt patch on the crown, sewn with the only magenta
    px = g.math("DIVIDE", g.math("SUBTRACT", x, patch_c.x), 0.24)
    pz = g.math("DIVIDE", g.math("SUBTRACT", g.math("ADD", z, g.math("MULTIPLY", x, 0.2)), patch_c.z + 0.2 * patch_c.x), 0.2)
    pbox = g.math("MAXIMUM", g.math("ABSOLUTE", px), g.math("ABSOLUTE", pz))
    front = g.smooth(y, patch_c.y + 0.35, patch_c.y + 0.1)
    hpatch = g.math("MULTIPLY", g.math("MULTIPLY", g.smooth(pbox, 1.0, 0.94), hat), front)
    color = g.mix(color, HAT_PATCH, hpatch)
    hseam = g.smooth(g.math("ABSOLUTE", g.math("SUBTRACT", pbox, 0.9)), 0.05, 0.018)
    hdash = g.smooth(g.math("SINE", g.math("MULTIPLY", g.math("ADD", px, pz), 22.0)), 0.1, 0.5)
    color = g.mix(color, MAGENTA, g.math("MULTIPLY", g.math("MULTIPLY", hseam, hdash), g.math("MULTIPLY", hat, front)))
    nt.links.new(color, emit.inputs["Color"])
    tex = g.node("ShaderNodeTexImage")
    tex.image = image
    nt.nodes.active = tex
    return mat


def glow_colors(glow):
    mesh = glow.data
    cs = mesh.attributes["cs"]
    col = mesh.color_attributes.new("base_col", "FLOAT_COLOR", "CORNER")
    for p in mesh.polygons:
        for li in p.loop_indices:
            s = abs(cs.data[mesh.loops[li].vertex_index].value)
            c = Vector(GLOW_EDGE).lerp(Vector(GLOW_HOT), (1 - s) ** 0.8)
            col.data[li].color = (*c, 1.0)


def flat_material(attr_name, image):
    mat = bpy.data.materials.new("SS_Bake_Flat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    a = nt.nodes.new("ShaderNodeAttribute")
    a.attribute_name = attr_name
    nt.links.new(a.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.nodes.active = tex
    return mat


def unwrap(obj, margin):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=margin, area_weight=0.0)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake(obj, image, kind, samples):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.render.bake.margin = 6
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.bake(type=kind)
    return np.array(image.pixels[:], dtype=np.float32).reshape(image.size[1], image.size[0], 4)


def save_png(name, pixels, size, srgb=True):
    if srgb:
        rgb = pixels[..., :3]
        pixels[..., :3] = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055)
    pixels[..., 3] = 1.0
    img = bpy.data.images.new(name, size, size, alpha=False)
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


def final_material(name, image, emissive=False, roughness=None):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    if roughness is not None:
        rtex = nt.nodes.new("ShaderNodeTexImage")
        rtex.image = roughness
        nt.links.new(rtex.outputs["Color"], bsdf.inputs["Roughness"])
    if emissive:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.5
    return mat


def main():
    if not bpy.app.background:
        raise SystemExit("bake_witch.py: run in background Blender only")
    os.makedirs(TEX_DIR, exist_ok=True)
    body = bpy.data.objects["SS_Witch_Default_Body"]
    glow = bpy.data.objects["SS_Witch_Default_Glow"]
    for o in (body, glow):  # bake at rest pose
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.show_render = m.show_viewport = False
    bpy.context.scene.world.light_settings.distance = 0.7  # large-form AO only

    patch_c = fields(body)
    body.data.materials.clear()
    raw = bpy.data.images.new("SS_Witch_Default_Color_raw", 1024, 1024, alpha=False, float_buffer=True)
    body.data.materials.append(paint_material(raw, patch_c))
    unwrap(body, 0.004)
    color = bake(body, raw, "EMIT", 1)
    ao_img = bpy.data.images.new("SS_Witch_Default_ao", 1024, 1024, alpha=False, float_buffer=True)
    body.active_material.node_tree.nodes.active.image = ao_img
    ao = bake(body, ao_img, "AO", 48)
    color[..., :3] *= 0.45 + 0.55 * ao[..., :1]
    color_img = save_png("SS_Witch_Default_Color", color, 1024)

    rough_col = body.data.color_attributes.new("rough_col", "FLOAT_COLOR", "CORNER")
    reg = body.data.attributes["region"]
    for p in body.data.polygons:
        r = ROUGHNESS[reg.data[p.index].value]
        for li in p.loop_indices:
            rough_col.data[li].color = (r, r, r, 1.0)
    rraw = bpy.data.images.new("SS_Witch_Default_Roughness_raw", 512, 512, alpha=False, float_buffer=True)
    body.data.materials.clear()
    body.data.materials.append(flat_material("rough_col", rraw))
    rough_img = save_png("SS_Witch_Default_Roughness", bake(body, rraw, "EMIT", 1), 512, srgb=False)

    glow_colors(glow)
    glow.data.materials.clear()
    graw = bpy.data.images.new("SS_Witch_Default_Glow_raw", 256, 256, alpha=False, float_buffer=True)
    glow.data.materials.append(flat_material("base_col", graw))
    unwrap(glow, 0.02)
    glow_img = save_png("SS_Witch_Default_Glow", bake(glow, graw, "EMIT", 1), 256)

    for o in (body, glow):
        o.data.materials.clear()
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.show_render = m.show_viewport = True
        for name in ("region", "regionf", "piece", "cs", "cup", "shade", "ru", "st", "ct", "rim"):
            a = o.data.attributes.get(name)
            if a:
                o.data.attributes.remove(a)
        for name in ("Col", "base_col", "rough_col"):
            a = o.data.color_attributes.get(name)
            if a:
                o.data.color_attributes.remove(a)
    body.data.materials.append(final_material("M_Witch_Default_Body", color_img, roughness=rough_img))
    glow.data.materials.append(final_material("M_Witch_Default_Glow", glow_img, emissive=True))
    for mat in [m for m in bpy.data.materials if m.users == 0]:
        bpy.data.materials.remove(mat)
    for img in [i for i in bpy.data.images if i.name.endswith(("_raw", "_ao"))]:
        bpy.data.images.remove(img)
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, rough_img.filepath, glow_img.filepath)


if __name__ == "__main__":
    main()
