"""Review renders of a Coin finish next to its default (background Blender only; no .blend is saved).

  blender -b --factory-startup art/blender/monsters/<m>/skins/SS_<M>_Skin_Alt.blend \
      --python tools/blender/skins/render_finish.py -- <Monster> [views]

Renders <views> (default 34,back) of the DEFAULT and the FINISH (same camera, same light) in two looks and tiles them:
  night   Cycles, lavender ambient + cool moon key, then a numpy approximation of the Crooked Suburb grade
          (Saturation +0.06, Contrast +0.08, Tint 240/234/255). A Blender stand-in, NOT a Studio capture.
  studio  Workbench textured, grey studio light (the house review look).
Writes docs/art/<m>/skins/night_compare.png and studio_compare.png (columns: default | finish; rows: views) and
per-tile PNGs in the scratch dir given by env SS_RENDER_TMP (default: a temp folder next to the docs).
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import finish_core as fc  # noqa: E402

ANGLES = {"front": 0, "34": 35, "back": 180, "side": 90}
SIZE = (560, 760)


def lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def setup_scene(mode):
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = SIZE
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o, do_unlink=True)
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    if mode == "night":
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 40
        scene.cycles.use_denoising = False
        bg.inputs["Color"].default_value = (lin(118), lin(112), lin(150), 1.0)
        nt = world.node_tree
        lp = nt.nodes.new("ShaderNodeLightPath")
        dark = nt.nodes.new("ShaderNodeBackground")
        dark.inputs["Color"].default_value = (lin(30), lin(28), lin(44), 1.0)
        mixn = nt.nodes.new("ShaderNodeMixShader")
        outn = next(n for n in nt.nodes if n.type == "OUTPUT_WORLD")
        nt.links.new(lp.outputs["Is Camera Ray"], mixn.inputs[0])
        nt.links.new(bg.outputs[0], mixn.inputs[1])
        nt.links.new(dark.outputs[0], mixn.inputs[2])
        nt.links.new(mixn.outputs[0], outn.inputs["Surface"])
        bg.inputs["Strength"].default_value = 1.0
        moon = bpy.data.lights.new("Moon", "SUN")
        moon.energy = 2.4
        moon.color = (0.80, 0.86, 1.0)
        obj = bpy.data.objects.new("Moon", moon)
        scene.collection.objects.link(obj)
        obj.rotation_euler = (math.radians(55), 0, math.radians(-25))
    else:
        scene.render.engine = "BLENDER_WORKBENCH"
        sh = scene.display.shading
        sh.light = "STUDIO"
        sh.color_type = "TEXTURE"
        sh.show_cavity = False
        sh.show_shadows = False
        scene.view_settings.view_transform = "Standard"
        bg.inputs["Color"].default_value = (0.26, 0.26, 0.28, 1.0)
        bg.inputs["Strength"].default_value = 1.0
    scene.render.film_transparent = False


def camera(angle_deg, center, height):
    cam = bpy.data.objects.get("FinishCam")
    if cam is None:
        cam = bpy.data.objects.new("FinishCam", bpy.data.cameras.new("FinishCam"))
        bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    cam.data.lens = 50
    a = math.radians(angle_deg)
    dist = height * 1.95
    # the monsters face -Y in Blender (Roblox forward); angle 0 looks at the front
    pos = Vector((center.x + dist * math.sin(a), center.y - dist * math.cos(a), center.z + height * 0.10))
    cam.location = pos
    d = center - pos
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def grade(arr):
    srgb = arr
    luma = (srgb * np.array([0.299, 0.587, 0.114])).sum(-1, keepdims=True)
    srgb = luma + (srgb - luma) * 1.06
    srgb = (srgb - 0.5) * 1.08 + 0.5
    srgb = srgb * np.array([240, 234, 255]) / 255.0
    return np.clip(srgb, 0, 1)


def render_to_array(mode):
    path = os.path.join(os.environ.get("SS_RENDER_TMP", os.path.join(fc.REPO, "art", "renders")), "_tile.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float64).reshape(h, w, 4)[..., :3]
    bpy.data.images.remove(img)
    os.remove(path)
    if mode == "night":
        s = np.where(px <= 0.0031308, px * 12.92, 1.055 * np.power(np.clip(px, 0, None), 1 / 2.4) - 0.055)
        s = grade(s)
    else:
        s = np.where(px <= 0.0031308, px * 12.92, 1.055 * np.power(np.clip(px, 0, None), 1 / 2.4) - 0.055)
    return s  # sRGB-encoded, bottom row first


def default_images(monster):
    body = fc.body_object(monster)
    mat = body.data.materials[0]
    key = monster.lower()
    cn = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and "Color" in n.image.name)
    rn = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and "Roughness" in n.image.name)
    return mat, cn, rn


def write_srgb_png(path, rows):
    h, w = rows.shape[:2]
    img = bpy.data.images.new("sheet", w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    a = np.concatenate([np.clip(rows, 0, 1), np.ones((h, w, 1))], axis=-1)
    img.pixels = a.astype(np.float32).ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def main():
    fc.need_background()
    argv = sys.argv[sys.argv.index("--") + 1 :]
    monster = argv[0]
    views = argv[1].split(",") if len(argv) > 1 else ["34", "back"]
    key = monster.lower()
    body = fc.body_object(monster)
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    pts = np.array([body.matrix_world @ v.co for v in body.evaluated_get(dg).to_mesh().vertices])
    lo, hi = pts.min(0), pts.max(0)
    center = Vector(((lo + hi) / 2).tolist())
    height = float(max(hi[2] - lo[2], (hi[0] - lo[0]) * 1.1))
    mat, cn, rn = default_images(monster)
    skin_c, skin_r = cn.image, rn.image
    import json
    rep = json.load(open(os.path.join(fc.REPO, "docs", "art", key, "skins", "finish_report.json")))  # the default textures build_finish read
    dc = bpy.data.images.load(os.path.join(fc.REPO, rep["default_color"]))
    dr = bpy.data.images.load(os.path.join(fc.REPO, rep["default_roughness"]))
    dc.colorspace_settings.name = "sRGB"
    dr.colorspace_settings.name = "Non-Color"
    out_dir = os.path.join(fc.REPO, "docs", "art", key, "skins")
    os.makedirs(out_dir, exist_ok=True)
    for mode in ("night", "studio"):
        setup_scene(mode)
        rows = []
        for v in views:
            camera(ANGLES[v], center, height)
            tiles = []
            for which, (ci, ri) in (("default", (dc, dr)), ("finish", (skin_c, skin_r))):
                cn.image, rn.image = ci, ri
                tiles.append(render_to_array(mode))
            rows.append(np.concatenate(tiles, axis=1)[::-1])  # flip to top-first for stacking
        sheet = np.concatenate(rows, axis=0)[::-1]  # back to bottom-first for Blender
        write_srgb_png(os.path.join(out_dir, f"{mode}_compare.png"), sheet)
        print("WROTE", os.path.join(out_dir, f"{mode}_compare.png"))


main()
