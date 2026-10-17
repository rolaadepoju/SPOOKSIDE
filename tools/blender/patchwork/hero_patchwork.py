"""Patchwork hero_34.png (background Blender only, never saves), staged per docs/art/launch-monsters/REFERENCE_PRESENTATION.md:
EEVEE, textured, crooked stump plinth with an amber candle rim, amber key (low front) / teal rim / plum fill, dark plum
backdrop, one slanted wood-slat fan behind the head, 3/4 camera a little below eye height, monster about 55% of frame height.

  blender -b --factory-startup --python tools/blender/patchwork/hero_patchwork.py [-- <out.png>]
"""

import math
import os
import sys

import bpy
from mathutils import Euler, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
BLEND_IN = os.path.join(REPO, "art", "blender", "monsters", "patchwork", "default", "SS_Patchwork_Mesh.blend")
OUT = os.path.abspath(argv[0]) if argv else os.path.join(REPO, "docs", "art", "patchwork", "review", "final", "hero_34.png")


def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def mat(name, hx, rough=0.7, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(hx)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = lin(emit)
        b.inputs["Emission Strength"].default_value = 1.2
    return m


def light(kind, name, loc, target, color, energy, size):
    ld = bpy.data.lights.new(name, kind)
    ld.color = color[:3]
    ld.energy = energy
    if kind == "AREA":
        ld.size = size
    else:
        ld.shadow_soft_size = size
    ob = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return ob


def main():
    if not bpy.app.background:
        raise SystemExit("run in background Blender only")
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    sc = bpy.context.scene
    patch = bpy.data.objects["SS_Patchwork_Default"]
    plinth_h = 0.75
    patch.location = (0, 0, plinth_h)
    patch.rotation_euler = (0, 0, math.radians(-35))
    # crooked stump plinth: a slightly tilted wide log slice with a lighter top ring and an amber candle rim
    wood = mat("Plinth_Wood", "#4A2E24", 0.8)
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=2.9, depth=plinth_h, location=(0.1, 0, plinth_h / 2))
    st = bpy.context.object
    st.rotation_euler = (math.radians(1.5), math.radians(-2.5), 0)
    st.data.materials.append(wood)
    bpy.ops.mesh.primitive_torus_add(major_radius=2.78, minor_radius=0.06, location=(0.1, 0, plinth_h + 0.01), major_segments=48, minor_segments=8)
    rim = bpy.context.object
    rim.data.materials.append(mat("Candle_Rim", "#FFB347", 0.4, emit="#FF9A2E"))
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=3.9, depth=0.35, location=(0.4, 0, -0.1))
    bpy.context.object.data.materials.append(mat("Plinth_Base", "#2A1A2C", 0.9))
    # floor and dark plum backdrop
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 4, -0.3))
    bpy.context.object.data.materials.append(mat("Floor", "#1E1224", 0.9))
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 11, 12), rotation=(math.radians(90), 0, 0))
    bpy.context.object.data.materials.append(mat("Backdrop", "#2B1A35", 0.95))
    # slanted wood-slat fan behind the head
    slat = mat("Slat", "#5A3A2A", 0.75)
    for i, a in enumerate((-48, -24, 0, 24, 48)):
        L = 6.2 - 0.6 * abs(i - 2)
        d = Vector((math.sin(math.radians(a)), 0, math.cos(math.radians(a))))
        bpy.ops.mesh.primitive_cube_add(size=1)
        o = bpy.context.object
        o.scale = (0.7, 0.14, L)
        o.rotation_euler = (0, math.radians(a), 0)
        o.location = Vector((0.2, 3.0, plinth_h + 2.2)) + d * (L / 2)
        o.data.materials.append(slat)
        o.data.materials.append(slat)
    # world and lights: amber key from low front, teal moon rim from behind, plum fill
    w = bpy.data.worlds.new("HeroWorld")
    w.use_nodes = True
    bgn = w.node_tree.nodes["Background"]
    bgn.inputs["Color"].default_value = lin("#1A0F22")
    bgn.inputs["Strength"].default_value = 0.9
    sc.world = w
    ft = plinth_h + 4.6
    light("AREA", "Key_Amber", (-6, -10, plinth_h + 2.0), (0.3, 0, ft - 0.5), lin("#FFB060"), 1300, 6)
    light("AREA", "Rim_Teal", (7, 8, plinth_h + 7), (0, 0, plinth_h + 3.5), lin("#4FC0B8"), 5200, 5)
    light("AREA", "Fill_Plum", (9, -7, plinth_h + 4), (0, 0, ft), lin("#8A5AA0"), 1600, 8)
    light("POINT", "FaceWarm", (-1.5, -4.2, plinth_h + 4.6), (0, 0, ft), lin("#FFAA55"), 150, 0.6)
    # camera: 3/4, a little below eye height
    cd = bpy.data.cameras.new("HeroCam")
    cd.lens = 70
    cd.sensor_fit = "VERTICAL"
    cd.sensor_height = 36
    cam = bpy.data.objects.new("HeroCam", cd)
    sc.collection.objects.link(cam)
    cam.location = (0, -21.0, plinth_h + 3.0)
    cam.rotation_euler = (Vector((0, 0, plinth_h + 3.7)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    for name in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = name
            break
        except TypeError:
            continue
    sc.render.resolution_x, sc.render.resolution_y = 1200, 1500
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in bpy.types.ColorManagedViewSettings.bl_rna.properties["view_transform"].enum_items] else "Standard"
    try:
        sc.eevee.taa_render_samples = 64
        sc.eevee.use_gtao = True
    except Exception:
        pass
    sc.render.filepath = OUT
    sc.render.image_settings.file_format = "PNG"
    bpy.ops.render.render(write_still=True)
    print("hero", sc.render.engine, OUT)


if __name__ == "__main__":
    main()
