"""Review renders of a Vampire skin blend (background Blender only; the .blend is never saved).

  blender -b --factory-startup <skin.blend> --python tools/blender/vampire/skins/render_skin.py -- <out_dir> <prefix> [mode] [views]

mode:  studio (Workbench textured, grey studio light, the house review look) or
       night  (Cycles: a lavender ambient and a cool moon key from the camera side, then a numpy approximation of
               the Crooked Suburb grade: Saturation +0.06, Contrast +0.08, Tint 240/234/255. A Blender stand-in for
               the Roblox lighting in src/shared/Maps/CrookedSuburb/Environment.luau, NOT a Studio capture.)
views: comma list of front,34,side,back,head (default front,34,side,back); writes <out_dir>/<prefix>_<view>.png
"""

import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, os.path.join(HERE, "..", "..", "werewolf"))
import render_review as rr  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT, PREFIX = argv[0], argv[1]
MODE = argv[2] if len(argv) > 2 else "studio"
VIEWS = argv[3].split(",") if len(argv) > 3 else ["front", "34", "side", "back"]
ANGLES = {"front": 0, "34": 35, "back": 180, "side": 90}
SIZE = (700, 900)


def lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def night_scene():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = False
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    world = scene.world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (lin(118), lin(112), lin(150), 1.0)  # OutdoorAmbient
    bg.inputs["Strength"].default_value = 1.0
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o, do_unlink=True)
    moon = bpy.data.lights.new("Moon", "SUN")
    moon.energy = 2.4
    moon.color = (0.80, 0.86, 1.0)
    obj = bpy.data.objects.new("Moon", moon)
    bpy.context.scene.collection.objects.link(obj)
    obj.rotation_euler = (math.radians(55), 0, math.radians(-25))  # from the camera side, above, slightly left
    # transparent film off: a flat dark ground colour so values read like the street at night
    scene.render.film_transparent = False
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (lin(118), lin(112), lin(150), 1.0)


def grade(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float64).reshape(h, w, 4)
    rgb = px[..., :3]
    # image pixels are linear in memory; do the grade in sRGB like Roblox's ColorCorrection
    srgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.clip(rgb, 0, None), 1 / 2.4) - 0.055)
    luma = (srgb * np.array([0.299, 0.587, 0.114])).sum(-1, keepdims=True)
    srgb = luma + (srgb - luma) * 1.06
    srgb = (srgb - 0.5) * 1.08 + 0.5
    srgb = srgb * np.array([240, 234, 255]) / 255.0
    srgb = np.clip(srgb, 0, 1)
    out = np.where(srgb <= 0.04045, srgb / 12.92, ((srgb + 0.055) / 1.055) ** 2.4)
    px[..., :3] = out
    img.pixels = px.ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def main():
    os.makedirs(OUT, exist_ok=True)
    for v in VIEWS:
        path = os.path.join(OUT, f"{PREFIX}_{v}.png")
        rr.setup(SIZE[0], SIZE[1], "studio")
        if v == "head":
            rr.camera((0.4, -9.0, 5.6), (0.0, -0.3, 5.2), lens=60)
        else:
            rr.camera(*rr.orbit(ANGLES[v], distance=15, height=3.6, target_z=3.4), lens=50)
        if MODE == "night":
            night_scene()
        rr.render(path)
        if MODE == "night":
            grade(path)


main()
