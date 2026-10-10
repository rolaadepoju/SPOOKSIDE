"""Werewolf Pass E: bake the painted-vinyl colour atlas and assign the export materials.

Background Blender only, on the builder's output (re-run after every build_werewolf.py):
  blender -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend \
      --python tools/blender/werewolf/bake_textures.py

Body colour comes from smooth object-space masks (cream chest panel with a carved notch edge, cream
muzzle, dark hump back and shins, rust undertone low), so region edges are clean curves instead of
the per-face paint stair-steps. Accent clumps keep their piece colour with a base->tip gradient
("carved light" on the tips: dark sunk base, lighter point) so clumps read in low moonlight.
Large-form AO is baked and multiplied in. Base colours don't survive FBX import, so the result is
two textured materials (rig contract: <= 2 SurfaceAppearances):
  M_Werewolf_Default_Fur  -> art/textures/werewolf/default/SS_Werewolf_Default_Color.png (1024^2)
  M_Werewolf_Default_Eyes -> art/textures/werewolf/default/SS_Werewolf_Default_Eyes.png (256^2)
Saves the .blend (it is this pipeline's own output).
"""

import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import spooky_rig  # noqa: E402

TEX_DIR = os.path.join(spooky_rig.REPO, "art", "textures", "werewolf", "default")
H = -0.15  # head drop used by the builder

# PROVISIONAL palette (linear). Pass D: more saturation than the first preview (AgX/filmic greyed it).
FUR = (0.12, 0.072, 0.048)
FUR_DARK = (0.055, 0.036, 0.03)
CREAM = (0.66, 0.53, 0.36)
BONE = (0.80, 0.72, 0.56)
BONE_BASE = (0.62, 0.53, 0.40)
NOSE = (0.015, 0.012, 0.012)
INNER_EAR = (0.34, 0.12, 0.09)
MOUTH = (0.20, 0.03, 0.03)
PUPIL = (0.01, 0.006, 0.004)
EYE_GLOW = (1.0, 0.62, 0.08)
TIP_LIGHT = (0.34, 0.22, 0.14)  # warm carved-light clump tips (base fur)
TIP_COOL = (0.16, 0.16, 0.22)  # cool moonlit tips on the dark back fur (crest, hump shingles)
RUST = (0.09, 0.03, 0.0)
SPINE = (0.19, 0.18, 0.22)  # cool moonlit spine/crest band: separates overlapping backs (Pass J)
PALETTE = {0: FUR, 1: FUR_DARK, 2: CREAM, 3: BONE, 4: NOSE, 5: INNER_EAR, 6: PUPIL, 7: MOUTH}
# Painted-vinyl roughness per paint id (art bible: satin 0.45-0.65; wet nose and mouth glossier,
# bone claws and fangs a little glossier than fur). Stored linear in a grayscale map so the Roblox
# 3D Importer builds a SurfaceAppearance (a colour map alone imports as a plain TextureID).
ROUGHNESS = {0: 0.62, 1: 0.62, 2: 0.58, 3: 0.45, 4: 0.32, 5: 0.55, 6: 0.4, 7: 0.38}


def lerp(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def accent_colors(obj):
    """Per-corner colour for accent faces: piece colour with a base->tip gradient."""
    mesh = obj.data
    paint = mesh.attributes["paint"]
    tip = mesh.attributes.get("tip")
    col = mesh.color_attributes.new("accent_col", "FLOAT_COLOR", "CORNER")
    is_eyes = obj.name.endswith("_Eyes")
    for poly in mesh.polygons:
        pid = paint.data[poly.index].value
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            t = tip.data[vi].value if tip else 0.0
            if is_eyes:
                rgb = PUPIL if pid == 6 else EYE_GLOW
            elif pid in (0, 1):
                # painted-vinyl value bands (Pass D round 2): sunk base / body / carved-light tip.
                # Warm fur tips catch candle light; dark back-fur tips go cool (moonlit) so
                # overlapping werewolves separate from behind.
                base = PALETTE[pid]
                tip_col = TIP_LIGHT if pid == 0 else TIP_COOL
                if t < 0.3:
                    rgb = tuple(c * 0.68 for c in base)
                elif t < 0.62:
                    rgb = base
                else:
                    rgb = lerp(base, tip_col, 0.85)
            elif pid == 2:
                rgb = lerp(tuple(c * 0.75 for c in CREAM), CREAM, min(1.0, t * 2.0))
            elif pid == 3:
                rgb = lerp(BONE_BASE, BONE, min(1.0, t * 1.6))
            else:
                rgb = PALETTE.get(pid, FUR)
            col.data[li].color = (*rgb, 1.0)
    return col


class Graph:
    """Tiny helper to build shader math graphs from Python."""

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
        """0 at lo -> 1 at hi (smoothstep; lo may be > hi to invert)."""
        n = self.node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.feed(n.inputs["Value"], value)
        n.inputs["From Min"].default_value = lo
        n.inputs["From Max"].default_value = hi
        return n.outputs["Result"]

    def mix(self, a, b, fac):
        n = self.node("ShaderNodeMix", data_type="RGBA")
        self.feed(n.inputs["Factor"], fac)
        self.feed(n.inputs[6], a)
        self.feed(n.inputs[7], b)
        return n.outputs[2]

    def ellipse(self, x, y, cx, cy, rx, ry):
        dx = self.math("DIVIDE", self.math("SUBTRACT", x, cx), rx)
        dy = self.math("DIVIDE", self.math("SUBTRACT", y, cy), ry)
        return self.math("ADD", self.math("MULTIPLY", dx, dx), self.math("MULTIPLY", dy, dy))


def bake_material(image):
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
    ax = g.math("ABSOLUTE", x)
    # base fur with rust undertone low and mid
    warm = g.smooth(z, 3.6, 1.2)
    fur = g.mix(FUR, tuple(a + b for a, b in zip(FUR, RUST)), warm)
    # dark: hump back + shins
    back = g.math("MULTIPLY", g.smooth(y, 0.55, 0.95), g.smooth(z, 3.6, 4.1))
    shin = g.smooth(z, 0.95, 0.6)
    dark = g.math("MAXIMUM", back, shin)
    color = g.mix(fur, FUR_DARK, dark)
    # cool, lighter spine band down the hump ridge (a carved-light value break from behind)
    spine = g.math("MULTIPLY", g.smooth(ax, 0.42, 0.14), g.smooth(y, 0.3, 0.6))
    spine = g.math("MULTIPLY", spine, g.smooth(z, 3.1, 3.6))
    color = g.mix(color, SPINE, spine)
    # cream chest panel: ellipse with a carved zig-zag lower edge (fur notches), front only
    notch = g.math("MULTIPLY", g.math("SINE", g.math("MULTIPLY", x, 17.0)), 0.07)
    chest_e = g.ellipse(x, g.math("ADD", z, notch), 0.0, 3.25, 0.72, 0.82)
    chest = g.math("MULTIPLY", g.smooth(chest_e, 1.0, 0.9), g.smooth(y, -0.3, -0.55))
    color = g.mix(color, CREAM, chest)
    # cream muzzle + lower jaw underside
    muzzle_e = g.ellipse(ax, z, 0.0, 3.98 + H, 0.36, 0.2)
    muzzle = g.math("MULTIPLY", g.smooth(muzzle_e, 1.0, 0.85), g.smooth(y, -0.95, -1.15))
    color = g.mix(color, CREAM, muzzle)
    # accents: their own corner colours
    acc = g.node("ShaderNodeAttribute", attribute_name="accent_col")
    is_body = g.node("ShaderNodeAttribute", attribute_name="is_body")
    final = g.mix(acc.outputs["Color"], color, is_body.outputs["Fac"])
    nt.links.new(final, emit.inputs["Color"])
    tex = g.node("ShaderNodeTexImage")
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


def save_png(name, pixels, size):
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.pixels = pixels.ravel()
    path = os.path.join(TEX_DIR, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.filepath = path
    img.source = "FILE"
    img.reload()
    return img


def bake_roughness(obj, name, size):
    """Bakes ROUGHNESS per paint id (body faces count as fur) into <name>.png, linear values."""
    mesh = obj.data
    paint = mesh.attributes["paint"]
    is_body = mesh.attributes.get("is_body")
    col = mesh.color_attributes.new("rough_col", "FLOAT_COLOR", "CORNER")
    for poly in mesh.polygons:
        body = is_body is not None and is_body.data[poly.index].value == 1
        r = ROUGHNESS[0] if body else ROUGHNESS.get(paint.data[poly.index].value, 0.6)
        for li in poly.loop_indices:
            col.data[li].color = (r, r, r, 1.0)
    target = bpy.data.images.new(name + "_raw", size, size, alpha=False, float_buffer=True)
    mat = bpy.data.materials.new("SS_Bake_Rough")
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
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    pixels = bake(obj, target, "EMIT", 1)
    pixels[..., 3] = 1.0
    image = save_png(name, np.clip(pixels, 0, 1), size)
    image.colorspace_settings.name = "Non-Color"
    obj.data.materials.clear()
    mesh.color_attributes.remove(mesh.color_attributes["rough_col"])
    return image


def final_material(name, image, emissive=False, roughness=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.6  # art bible: satin painted vinyl 0.45-0.65
    if roughness is not None:
        rtex = nt.nodes.new("ShaderNodeTexImage")
        rtex.image = roughness
        nt.links.new(rtex.outputs["Color"], bsdf.inputs["Roughness"])
    if emissive:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.5
    return mat


def bake_object(obj, name, size, ao_strength):
    obj.data.materials.clear()
    accent_colors(obj)
    target = bpy.data.images.new(name + "_raw", size, size, alpha=False, float_buffer=True)
    obj.data.materials.append(bake_material(target))
    unwrap(obj, 0.004 if size >= 1024 else 0.02)
    color = bake(obj, target, "EMIT", 1)
    if ao_strength > 0:
        ao_img = bpy.data.images.new(name + "_ao", size, size, alpha=False, float_buffer=True)
        obj.active_material.node_tree.nodes.active.image = ao_img
        ao = bake(obj, ao_img, "AO", 48)
        color[..., :3] *= (1.0 - ao_strength) + ao_strength * ao[..., :1]
    # stored PNG is sRGB: convert linear -> sRGB
    rgb = color[..., :3]
    color[..., :3] = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055)
    color[..., 3] = 1.0
    image = save_png(name, np.clip(color, 0, 1), size)
    obj.data.materials.clear()
    obj.data.color_attributes.remove(obj.data.color_attributes["accent_col"])
    return image


def main():
    if not bpy.app.background:
        raise SystemExit("bake_textures.py: run in background Blender only")
    os.makedirs(TEX_DIR, exist_ok=True)
    body = bpy.data.objects["SS_Werewolf_Default_Body"]
    eyes = bpy.data.objects["SS_Werewolf_Default_Eyes"]
    # bake at rest pose
    for o in (body, eyes):
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.show_render = m.show_viewport = False
    fur_img = bake_object(body, "SS_Werewolf_Default_Color", 1024, 0.6)
    rough_img = bake_roughness(body, "SS_Werewolf_Default_Roughness", 512)
    eye_img = bake_object(eyes, "SS_Werewolf_Default_Eyes", 256, 0.0)
    for o in (body, eyes):
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.show_render = m.show_viewport = True
    body.data.materials.append(final_material("M_Werewolf_Default_Fur", fur_img, roughness=rough_img))
    eyes.data.materials.append(final_material("M_Werewolf_Default_Eyes", eye_img, emissive=True))
    for mat in [m for m in bpy.data.materials if m.name.startswith("SS_Bake")]:
        bpy.data.materials.remove(mat)
    for img in [i for i in bpy.data.images if i.name.endswith(("_raw", "_ao"))]:
        bpy.data.images.remove(img)
    bpy.ops.wm.save_mainfile()
    print("BAKED", fur_img.filepath, eye_img.filepath)


main()
