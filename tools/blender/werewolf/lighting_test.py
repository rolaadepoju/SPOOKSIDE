"""Pass D fur-language lighting test (background Blender, EEVEE, never saves the .blend).

  blender -b --factory-startup <skin.blend> --python tools/blender/werewolf/lighting_test.py -- <prefix>

Renders the preview palette as a rough Principled material (fur roughness ~0.85, faint sheen) under
three rigs: neutral studio, cool moonlight + rim, and warm candle/side light; plus a gameplay-distance
moonlight shot. Judges whether the carved clumps (60/30/10 big/medium/small) read through value and
shadow shapes, not texture noise.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_review as rr  # noqa: E402


def material():
    if rr.textured():
        return  # Pass E: light the real baked materials
    mat = bpy.data.materials.new("SS_Preview_Fur")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "preview"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.82
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.25
    eye = bpy.data.materials.new("SS_Preview_EyeGlow")
    eye.use_nodes = True
    e = eye.node_tree.nodes["Principled BSDF"]
    a2 = eye.node_tree.nodes.new("ShaderNodeVertexColor")
    a2.layer_name = "preview"
    eye.node_tree.links.new(a2.outputs["Color"], e.inputs["Base Color"])
    eye.node_tree.links.new(a2.outputs["Color"], e.inputs["Emission Color"])
    e.inputs["Emission Strength"].default_value = 3.0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.data.materials.clear()
            obj.data.materials.append(eye if obj.name.endswith("_Eyes") else mat)


def light(name, kind, location, target, energy, color, size=1.0):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = color
    if kind == "AREA":
        data.size = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(location)
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    return obj


RIGS = {
    "neutral": ((0.5, 0.5, 0.52), [("key", "AREA", (6, -9, 9), 1500, (1, 1, 1), 6), ("fill", "AREA", (-8, -6, 5), 500, (1, 1, 1), 6)]),
    "moon": ((0.02, 0.03, 0.06), [("moon", "SUN", (-6, 4, 12), 2.2, (0.62, 0.72, 1.0), 0), ("rim", "AREA", (0, 9, 7), 900, (0.55, 0.65, 1.0), 4)]),
    "moonkey": ((0.03, 0.04, 0.08), [("moon", "SUN", (-7, -8, 12), 2.5, (0.62, 0.72, 1.0), 0), ("rim", "AREA", (3, 9, 7), 900, (0.55, 0.65, 1.0), 4)]),
    "warm": ((0.03, 0.02, 0.03), [("candle", "POINT", (5, -4, 3.2), 2600, (1.0, 0.58, 0.25), 0), ("moonfill", "SUN", (-6, 4, 12), 0.5, (0.6, 0.7, 1.0), 0)]),
}


def setup(width, height, world):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.view_settings.view_transform = "AgX"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (*world, 1)
    bg.inputs["Strength"].default_value = 1.0


def main():
    prefix = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "d1"
    rr.preview_colors()
    material()
    for rig, (world, lights) in RIGS.items():
        made = [light(n, k, loc, (0, 0, 3.2), e, c, s) for n, k, loc, e, c, s in lights]
        setup(900, 1100, world)
        rr.camera(*rr.orbit(35), lens=50)
        rr.render(os.path.join(rr.RENDERS, f"{prefix}_{rig}_34.png"))
        setup(900, 900, world)
        rr.camera((1.6, -5.2, 4.6), (0, -1.0, 4.15), lens=60)
        rr.render(os.path.join(rr.RENDERS, f"{prefix}_{rig}_face.png"))
        if rig == "moon":
            g = rr.ground()
            setup(1280, 720, world)
            rr.camera((9, -20, 9.5), (0, 0, 2.6), lens=22)
            rr.render(os.path.join(rr.RENDERS, f"{prefix}_{rig}_gameplay.png"))
            bpy.data.objects.remove(g, do_unlink=True)
        for o in made:
            bpy.data.objects.remove(o, do_unlink=True)


main()
