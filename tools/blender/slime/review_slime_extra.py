"""Slime extra final renders (background Blender only, never saves the blend).

  blender -b --factory-startup --python tools/blender/slime/review_slime_extra.py

Opens art/blender/monsters/slime/default/SS_Slime_Mesh.blend and writes to docs/art/slime/review/final/:
  head_compare.png   Slime head next to the Vampire head, one camera size (Workbench night, textured)
  hero_34.png        EEVEE hero: crooked stump plinth with an amber rim, slanted slat fan behind, amber key low front,
                     teal moon rim from behind, plum fill, 3/4 view slightly below eye height
(docs/art/launch-monsters/REFERENCE_PRESENTATION.md)
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

BLEND_IN = os.path.join(REPO, "art", "blender", "monsters", "slime", "default", "SS_Slime_Mesh.blend")
OUT = os.path.join(REPO, "docs", "art", "slime", "review", "final")


def principled(name, rgb, rough=0.6, emit=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    return m


def head_compare(slime, vamp):
    for o in (slime, vamp):
        for c in [o] + list(o.children_recursive):
            c.hide_render = c.hide_viewport = True
    tiles = []
    for name, obj, zc in (("Slime", slime, 4.1), ("Vampire", vamp, 5.1)):
        for c in [obj] + list(obj.children_recursive):
            c.hide_render = c.hide_viewport = False
        obj.location = (0, 0, 0)
        rv.camera((0, -60, zc), (0, 0, zc), ortho=4.6 if name == "Vampire" else 5.2)
        rv.setup(700, 700, "night")
        bpy.context.scene.display.shading.color_type = "TEXTURE"
        p = os.path.join(OUT, f"_h_{name}.png")
        rv.render(p)
        tiles.append(p)
        for c in [obj] + list(obj.children_recursive):
            c.hide_render = c.hide_viewport = True
    rv.tile(tiles, os.path.join(OUT, "head_compare.png"), 2)
    for p in tiles:
        os.remove(p)


def hero(slime):
    for o in bpy.data.objects:
        if o.name.startswith("REF_") or o.type == "CAMERA" or o.type == "LIGHT":
            pass
    for c in [slime] + list(slime.children_recursive):
        c.hide_render = c.hide_viewport = False
    slime.location = (0, 0, 0)
    slime.rotation_euler = (0, 0, math.radians(30))
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x, scene.render.resolution_y = 1600, 1200
    scene.view_settings.view_transform = "Standard"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.05, 0.03, 0.09, 1)
    bg.inputs["Strength"].default_value = 1.0
    # crooked stump plinth: a jittered 12-sided drum, top at z = 0, with an amber candle rim
    random.seed(7)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=3.9, radius2=3.5, depth=1.1)
    for v in bm.verts:
        v.co.x += random.uniform(-0.18, 0.18)
        v.co.y += random.uniform(-0.18, 0.18)
        v.co.z += random.uniform(-0.04, 0.04) + 0.12 * v.co.x / 3.5 * (1 if v.co.z > 0 else 0)
    me = bpy.data.meshes.new("PLINTH")
    bm.to_mesh(me)
    bm.free()
    plinth = bpy.data.objects.new("PLINTH", me)
    plinth.location = (0, 0, -0.55)
    scene.collection.objects.link(plinth)
    for p in me.polygons:
        p.use_smooth = False
    me.materials.append(principled("PL_wood", (0.16, 0.08, 0.05), 0.75))
    bpy.ops.mesh.primitive_torus_add(major_radius=3.55, minor_radius=0.07, location=(0, 0, 0.03))
    ring = bpy.context.active_object
    ring.name = "PL_ring"
    ring.data.materials.append(principled("PL_amber", (0.2, 0.1, 0.02), 0.4, (1.0, 0.5, 0.08), 2.5))
    # backdrop and the slanted slat fan behind the head
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 9, 8), rotation=(math.radians(90), 0, 0))
    bpy.context.active_object.data.materials.append(principled("BACK", (0.1, 0.05, 0.14), 1.0))
    for i, (x, rot, h) in enumerate(((-2.6, 22, 7.0), (-0.6, 8, 8.0), (1.6, -10, 7.2), (3.4, -26, 6.0))):
        bpy.ops.mesh.primitive_cube_add(location=(x, 3.2, h / 2 + 1.2), rotation=(0, math.radians(rot), 0), scale=(0.35, 0.06, h / 2))
        bpy.context.active_object.data.materials.append(principled(f"SLAT{i}", (0.30, 0.20, 0.13), 0.8))
    # lights: amber key low front (candle), teal moon rim from behind, plum fill
    for name, kind, loc, col, energy, size in (
        ("KEY", "POINT", (-3.5, -8.0, 1.6), (1.0, 0.58, 0.2), 2200, 1.5),
        ("RIM", "SPOT", (4.5, 7.0, 7.5), (0.25, 0.95, 0.85), 9000, 0.5),
        ("RIM2", "POINT", (-6.0, 4.0, 5.0), (0.25, 0.85, 0.9), 2500, 1.0),
        ("FILL", "POINT", (7.0, -6.0, 5.0), (0.55, 0.3, 0.8), 1800, 3.0),
    ):
        data = bpy.data.lights.new(name, kind)
        data.color = col
        data.energy = energy
        if kind == "POINT":
            data.shadow_soft_size = size
        else:
            data.spot_size = math.radians(70)
        ob = bpy.data.objects.new(name, data)
        ob.location = loc
        scene.collection.objects.link(ob)
        if kind == "SPOT":
            ob.rotation_euler = (Vector((0, 0, 3.5)) - ob.location).to_track_quat("-Z", "Y").to_euler()
    cam_data = bpy.data.cameras.new("HeroCam")
    cam_data.lens = 60
    cam = bpy.data.objects.new("HeroCam", cam_data)
    cam.location = (6.0, -24.0, 1.6)
    cam.rotation_euler = (Vector((0, 0, 3.6)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam
    for m in bpy.data.materials:
        if m.name == "M_Slime_Default_Eyes":
            m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.5
    scene.render.filepath = os.path.join(OUT, "hero_34.png")
    bpy.ops.render.render(write_still=True)
    print("rendered hero_34")


def main():
    rv.require_background()
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    root = bpy.data.objects.new("SS_Slime_Final", None)
    bpy.context.scene.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o is not root and o.parent is None:
            o.parent = root
    vamp = rr5.load_ref("Vampire")[0]
    head_compare(root, vamp)
    for c in [vamp] + list(vamp.children_recursive):
        c.hide_render = c.hide_viewport = True
    hero(root)


main()
