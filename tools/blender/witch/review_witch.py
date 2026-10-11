"""Witch textured review (background Blender, EEVEE, never saves the .blend).

  blender -b --factory-startup art/blender/monsters/witch/default/SS_Witch_Default.blend \
      --python tools/blender/witch/review_witch.py -- <out_dir>

Lights the baked materials the way the Werewolf was judged (lighting_test.py rigs): neutral studio,
cool moonlight key + rim, plus the Witch's own candle: a small warm point light inside the face hollow
at SS_VFX_Core (CROOKED & CANDLELIT). Renders 3/4, front, side, back, a face close-up, a textured Hex
Gust release, and a night lineup beside the production Werewolf at gameplay distance.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_witch as bw  # noqa: E402
import poses  # noqa: E402
import witch_rigfit as rf  # noqa: E402

WEREWOLF = os.path.join(rf.REPO, "art", "blender", "monsters", "werewolf", "default", "SS_Werewolf_Default.blend")
FINGERS = [(11, None), (12, None), (13, None), (14, None)]
RIGS = {
    "neutral": ((0.5, 0.5, 0.52), [("key", "AREA", (6, -9, 9), 1500, (1, 1, 1), 6), ("fill", "AREA", (-8, -6, 5), 500, (1, 1, 1), 6)]),
    "moonkey": ((0.03, 0.04, 0.08), [("moon", "SUN", (-7, -8, 12), 2.5, (0.62, 0.72, 1.0), 0), ("rim", "AREA", (3, 9, 7), 900, (0.55, 0.65, 1.0), 4)]),
}


def light(name, kind, location, target, energy, color, size=1.0):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = color
    if kind == "AREA":
        data.size = size
    if kind == "POINT":
        data.shadow_soft_size = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(location)
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    return obj


def setup(width, height, world):
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (*world, 1)
    bg.inputs["Strength"].default_value = 1.0


def camera(location, target, lens=50):
    cam = bpy.data.objects.get("Review_Cam")
    if cam is None:
        cam = bpy.data.objects.new("Review_Cam", bpy.data.cameras.new("Review_Cam"))
        bpy.context.scene.collection.objects.link(cam)
    cam.data.lens = lens
    cam.location = Vector(location)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def candle(arm):
    """The Witch's own light: candle-yellow, small, inside the hollow, riding UpperTorso."""
    core = bpy.data.objects["SS_VFX_Core"]
    obj = light("Witch_Candle", "POINT", core.matrix_world.translation, (0, -5, 3), 18, (1.0, 0.78, 0.42), 0.15)
    obj.parent = core
    obj.matrix_parent_inverse = core.matrix_world.inverted()
    return obj


def ground():
    mesh = bpy.data.meshes.new("Ground")
    mesh.from_pydata([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [], [(0, 1, 2, 3)])
    obj = bpy.data.objects.new("Ground", mesh)
    mat = bpy.data.materials.new("Ground")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.03, 0.035, 0.04, 1)
    mesh.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def append_werewolf(offset):
    with bpy.data.libraries.load(WEREWOLF) as (src, dst):
        dst.objects = [n for n in src.objects]
    rig = None
    for o in dst.objects:
        if o is None or o.type not in ("ARMATURE", "MESH"):
            continue
        bpy.context.scene.collection.objects.link(o)
        if o.type == "ARMATURE":
            rig = o
    rig.location = offset
    return rig


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out, exist_ok=True)
    poses.ORDER.extend(["X_Hat_01", "X_Hat_02", "X_Hat_03"])
    arm = bpy.data.objects["SS_Witch_Default_Rig"]
    for name, (world, lights) in RIGS.items():
        made = [light(n, k, loc, (0, 0, 3.4), e, c, s) for n, k, loc, e, c, s in lights]
        if name == "moonkey":
            made.append(candle(arm))
        setup(900, 1100, world)
        views = [("34", (-9.5, -12.5, 6.2))] + ([("front", (0, -15, 5.0)), ("side", (-15, 0, 5.0)), ("back", (7, 13, 6.0))] if name == "moonkey" else [])
        for tag, loc in views:
            camera(loc, (0, 0, 3.6), lens=45)
            render(os.path.join(out, f"tx_{name}_{tag}.png"))
        if name == "moonkey":
            setup(900, 700, world)
            camera((-1.2, -6.5, 3.6), (0, -0.4, 3.1), lens=55)
            render(os.path.join(out, "tx_moonkey_face.png"))
            setup(900, 1100, world)
            rf.apply_pose(arm, "hex_release")
            bw.apply_face(arm, "casting")
            bw.apply_hand(arm, "splay", FINGERS)
            camera((-9.5, -12.5, 6.2), (0, -0.6, 3.6), lens=42)
            render(os.path.join(out, "tx_moonkey_hex_release.png"))
            rf.apply_pose(arm, "idle")
            bw.apply_face(arm, "menace")
            g = ground()
            append_werewolf((4.5, 0.5, 0))
            setup(1280, 720, world)
            camera((2.5, -24, 10.5), (2.2, 0, 2.8), lens=30)
            render(os.path.join(out, "tx_lineup_gameplay.png"))
            camera((2.3, -13, 4.5), (2.3, 0, 3.4), lens=35)
            render(os.path.join(out, "tx_lineup_close.png"))
            bpy.data.objects.remove(g, do_unlink=True)
        for o in made:
            bpy.data.objects.remove(o, do_unlink=True)
    print("REVIEW", out)


if __name__ == "__main__":
    main()
