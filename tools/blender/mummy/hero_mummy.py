"""Mummy hero_34.png (background Blender only, never saves), staged per docs/art/launch-monsters/REFERENCE_PRESENTATION.md:

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend \
      --python tools/blender/mummy/hero_mummy.py -- <out.png>

EEVEE, textured: a crooked wooden stump plinth with an amber rim, a dark plum backdrop, one slanted fan of paper/wood
slats behind the head, amber key from low front (candle), teal moon rim from behind, plum fill, a 3/4 camera a little
below eye height, the monster filling about 55% of the frame height.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Vector

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
scene = bpy.context.scene


def lin(h):
    h = h.lstrip("#")
    return tuple(((int(h[i : i + 2], 16) / 255.0) ** 2.2) for i in (0, 2, 4)) + (1.0,)


def mat(name, hexc, rough=0.7, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(hexc)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = lin(hexc)
        b.inputs["Emission Strength"].default_value = emit
    return m


def add(me_fn, name, m, loc=(0, 0, 0), rot=(0, 0, 0)):
    bm = bmesh.new()
    me_fn(bm)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = Euler([math.radians(a) for a in rot])
    me.materials.append(m)
    return ob


def cyl(r1, r2, h, seg=14):
    def f(bm):
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=h)

    return f


def box(x, y, z):
    def f(bm):
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co.x *= x
            v.co.y *= y
            v.co.z *= z

    return f


def light(kind, loc, target, color, power, size=2.0):
    d = bpy.data.lights.new("L", kind)
    d.color = color[:3]
    d.energy = power
    if kind == "AREA":
        d.size = size
    ob = bpy.data.objects.new("L", d)
    scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return ob


def main():
    if not bpy.app.background:
        raise SystemExit("hero_mummy.py: background Blender only")
    objs = [bpy.data.objects[n] for n in ("SS_Mummy_Default_Body", "SS_Mummy_Default_Eyes")]
    root = bpy.data.objects.new("MUM", None)
    scene.collection.objects.link(root)
    for o in objs:
        o.parent = root
    root.location = (0, 0, 0.9)
    root.rotation_euler = (0, 0, math.radians(-32))
    wood = mat("Wood", "#4A3340", 0.8)
    wood_hi = mat("WoodHi", "#7A5560", 0.8)
    amber = mat("Amber", "#FFB347", 0.4, emit=0.5)
    paper = mat("Paper", "#9C7C78", 0.9)
    # crooked stump plinth with an amber candle rim
    add(cyl(2.7, 2.45, 0.9), "Stump", wood, (0, 0, 0.45), (1.5, -1.0, 0))
    add(cyl(2.8, 2.75, 0.12), "Rim", amber, (0, 0, 0.93), (1.5, -1.0, 0))
    add(cyl(3.6, 3.7, 0.3), "Step", wood_hi, (0, 0, 0.1), (0, 0, 0))
    # slanted fan of paper and wood slats behind the head
    for i in range(7):
        a = -36 + i * 12
        m = paper if i % 2 else wood_hi
        add(box(0.9, 0.12, 5.2), f"Slat{i}", m, (math.sin(math.radians(a)) * 3.0, 3.0 - abs(a) * 0.01, 5.2 + 0.3 * math.cos(math.radians(a))), (0, 0, 0))
        bpy.data.objects[f"Slat{i}"].rotation_euler = Euler((math.radians(-4), math.radians(-a * 0.3), math.radians(a * 0.55)))
    # dark plum backdrop
    add(box(60, 0.3, 40), "Backdrop", mat("Back", "#241830", 1.0), (0, 8.0, 10))
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = lin("#1A1224")
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.25
    # lights: amber key low front, teal rim behind, plum fill
    light("AREA", (-3.5, -9.0, 3.0), (0, 0, 4.2), (1.0, 0.7, 0.35), 700, 4.0)
    light("AREA", (4.0, 6.5, 8.0), (0, 0, 4.5), (0.25, 0.8, 0.75), 1400, 3.0)
    light("AREA", (7.0, -4.0, 6.0), (0, 0, 4.0), (0.55, 0.35, 0.8), 350, 5.0)
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 62
    cam = bpy.data.objects.new("Cam", cam_d)
    scene.collection.objects.link(cam)
    target = Vector((0, 0, 4.4))
    cam.location = (3.2, -17.0, 3.2)
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    for ob in objs[1:]:
        for m in ob.data.materials:
            m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.7
    for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = e
            break
        except TypeError:
            continue
    scene.render.resolution_x = 1000
    scene.render.resolution_y = 1100
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = OUT
    bpy.ops.render.render(write_still=True)
    print("HERO", OUT, scene.render.engine)


main()
