"""Gargoyle hero_34.png (background Blender only; never saves), staged per docs/art/launch-monsters/REFERENCE_PRESENTATION.md.

  blender -b --factory-startup --python tools/blender/gargoyle/hero_gargoyle.py

Opens art/blender/monsters/gargoyle/default/SS_Gargoyle_Mesh.blend (textured) and renders the textured monster in
EEVEE: a crooked wooden stump plinth with an amber candle rim, a dark plum floor and backdrop, one slanted wooden
slat fan behind the head, an amber key from low front, a teal moon rim from behind and a plum fill, a handful of
embers, the camera at 3/4 a little below eye height with the monster filling about 55% of the frame height.
"""

import math
import os

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND = os.path.join(REPO, "art", "blender", "monsters", "gargoyle", "default", "SS_Gargoyle_Mesh.blend")
OUT = os.path.join(REPO, "docs", "art", "gargoyle", "review", "final", "hero_34.png")


def hexc(h, a=1.0):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, a)


def principled(name, color, rough=0.7, emission=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(color)
    b.inputs["Roughness"].default_value = rough
    if emission:
        b.inputs["Emission Color"].default_value = hexc(emission)
        b.inputs["Emission Strength"].default_value = strength
    return m


def add_obj(name, mesh_op, mat, loc=(0, 0, 0), rot=(0, 0, 0), **kw):
    mesh_op(**kw)
    ob = bpy.context.active_object
    ob.name = name
    ob.location = loc
    ob.rotation_euler = tuple(math.radians(a) for a in rot)
    ob.data.materials.append(mat)
    return ob


def light(name, kind, loc, target, color, energy, size=3.0):
    data = bpy.data.lights.new(name, kind)
    data.color = color[:3]
    data.energy = energy
    if kind == "AREA":
        data.size = size
    ob = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return ob


def main():
    if not bpy.app.background:
        raise SystemExit("run in background Blender only")
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    scene = bpy.context.scene
    body = bpy.data.objects["SS_Gargoyle_Default_Body"]
    eyes = bpy.data.objects["SS_Gargoyle_Default_Eyes"]
    root = bpy.data.objects.new("GARG_ROOT", None)
    scene.collection.objects.link(root)
    for o in (body, eyes):
        o.parent = root
    root.rotation_euler = (0, 0, math.radians(-32))
    root.location = (0, 0, 0.05)

    for m in eyes.data.materials:
        m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.55
    wood = principled("M_Hero_Wood", "#3A2631", 0.8)
    wood_light = principled("M_Hero_WoodLight", "#6B4A44", 0.7)
    floor_m = principled("M_Hero_Floor", "#1E1430", 0.9)
    candle = principled("M_Hero_Candle", "#FFB347", 0.4, "#FF9A2E", 6.0)
    ember = principled("M_Hero_Ember", "#FFB347", 0.4, "#FF8A1E", 12.0)

    # crooked stump plinth: two stacked steps, the top one tilted a hair, an amber candle rim on the step edge
    add_obj("Floor", bpy.ops.mesh.primitive_plane_add, floor_m, (0, 0, -1.3), size=80)
    add_obj("StumpLow", bpy.ops.mesh.primitive_cylinder_add, wood, (0, 0, -0.9), (0, 0, 10), vertices=9, radius=5.3, depth=0.8)
    add_obj("StumpTop", bpy.ops.mesh.primitive_cylinder_add, wood_light, (0, 0, -0.35), (1.6, -1.2, 25), vertices=8, radius=4.3, depth=0.7)
    add_obj("CandleRim", bpy.ops.mesh.primitive_torus_add, candle, (0, 0, -0.05), (1.6, -1.2, 0), major_radius=4.0, minor_radius=0.06, major_segments=48, minor_segments=8)

    # a slanted wooden slat fan behind the head (five boards, one pivot)
    pivot = Vector((0.0, 3.4, 1.5))
    for i, a in enumerate((-48, -24, 0, 24, 48)):
        h = 9.0 - abs(a) * 0.04
        add_obj(
            f"Slat{i}", bpy.ops.mesh.primitive_cube_add, wood if i % 2 == 0 else wood_light,
            (pivot.x - math.sin(math.radians(a)) * h * 0.5, pivot.y, pivot.z + math.cos(math.radians(a)) * h * 0.5),
            (0, a, 0), size=1.0,
        )
        bpy.context.active_object.scale = (1.1, 0.16, h * 0.5)

    # embers: a handful, never a cloud
    for i, (x, y, z, r) in enumerate([(-3.6, -1.2, 5.2, 0.07), (3.9, -0.5, 6.4, 0.06), (-4.6, 1.5, 3.4, 0.05), (2.3, -2.6, 7.4, 0.05), (4.8, 1.8, 4.6, 0.07)]):
        add_obj(f"Ember{i}", bpy.ops.mesh.primitive_uv_sphere_add, ember, (x, y, z), radius=r, segments=12, ring_count=8)

    # light: amber key from low front, teal moon rim from behind, plum fill
    light("Key", "AREA", (-4.0, -9.0, 1.2), (0, 0, 3.2), (1.0, 0.62, 0.26), 420, 4.0)
    light("Rim", "AREA", (5.0, 8.0, 6.5), (0, 0, 3.5), (0.3, 0.85, 0.8), 1700, 5.0)
    light("RimB", "AREA", (-6.0, 7.0, 5.0), (0, 0, 3.5), (0.35, 0.8, 0.85), 600, 4.0)
    light("Fill", "AREA", (7.0, -6.0, 5.0), (0, 0, 3.0), (0.55, 0.38, 0.95), 330, 6.0)
    light("FanLight", "AREA", (0.0, 1.0, 9.0), (0, 3.4, 6.0), (0.9, 0.6, 0.5), 500, 4.0)
    light("Candle", "POINT", (0, -3.5, 0.6), (0, 0, 2), (1.0, 0.6, 0.2), 50)

    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = hexc("#150C24")
    bg.inputs["Strength"].default_value = 0.45

    cam_data = bpy.data.cameras.new("HeroCam")
    cam_data.lens = 62
    cam = bpy.data.objects.new("HeroCam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (0.4, -20.0, 1.9)
    cam.rotation_euler = (Vector((0, 0, 3.2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    print("ENGINE", scene.render.engine)
    scene.render.resolution_x = 1000
    scene.render.resolution_y = 1250
    scene.render.film_transparent = False
    try:
        scene.eevee.taa_render_samples = 64
    except AttributeError:
        pass
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.render.filepath = OUT
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print("rendered", OUT)


if __name__ == "__main__":
    main()
