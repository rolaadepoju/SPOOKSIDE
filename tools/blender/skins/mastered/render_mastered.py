"""Review renders of the MASTERED finish next to the base and the Coin finish (background Blender only; nothing saved).

  blender -b --factory-startup art/blender/monsters/<m>/default/SS_<M>_Default.blend \
      --python tools/blender/skins/mastered/render_mastered.py -- <Monster> [views] [mastered_dir]

Opens the DEFAULT blend (read only, never saved) and renders three texture sets with one camera and one light:
  base | Coin finish (art/textures/<m>/skins/alt, skipped for the Vampire whose Velvet Moth is a different mesh) | MASTERED
in two looks and writes docs/art/reference/mastered/<m>_night_compare.jpg and <m>_studio_compare.jpg
(columns: base | coin | mastered; rows: the views, default front,34,closeup).
  night   Cycles, lavender ambient + cool moon key + a warm candle key, then a numpy stand-in for the Crooked Suburb grade
          (Saturation +0.06, Contrast +0.08, Tint 240/234/255). A Blender stand-in, NOT a Studio capture.
  studio  Workbench textured, grey studio light (the house review look).
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import finish_core as fc  # noqa: E402
import mastered_defs as md  # noqa: E402

ANGLES = {"front": 0, "34": 35, "back": 180, "side": 90, "closeup": 20, "closeback": 200}
SIZE = (480, 660)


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
        scene.cycles.samples = 48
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
        # a warm candle pool from the front-left, so the gilt has something to catch (a stand-in for a lantern)
        candle = bpy.data.lights.new("Candle", "AREA")
        candle.energy = 260.0
        candle.color = (1.0, 0.72, 0.42)
        candle.size = 1.2
        cobj = bpy.data.objects.new("Candle", candle)
        scene.collection.objects.link(cobj)
        cobj.name = "CandleKey"
    else:
        scene.render.engine = "BLENDER_WORKBENCH"
        sh = scene.display.shading
        sh.light = "STUDIO"
        sh.color_type = "TEXTURE"
        sh.show_cavity = False
        sh.show_shadows = False
        bg.inputs["Color"].default_value = (0.26, 0.26, 0.28, 1.0)
        bg.inputs["Strength"].default_value = 1.0
    scene.render.film_transparent = False


def camera(angle_deg, center, height, closeup=False):
    cam = bpy.data.objects.get("FinishCam")
    if cam is None:
        cam = bpy.data.objects.new("FinishCam", bpy.data.cameras.new("FinishCam"))
        bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    cam.data.lens = 50
    a = math.radians(angle_deg)
    dist = height * (1.15 if closeup else 1.95)
    tgt = Vector((center.x, center.y, center.z + (height * 0.12 if closeup else 0.0)))
    pos = Vector((tgt.x + dist * math.sin(a), tgt.y - dist * math.cos(a), tgt.z + height * 0.10))
    cam.location = pos
    cam.rotation_euler = (tgt - pos).to_track_quat("-Z", "Y").to_euler()
    cl = bpy.data.objects.get("CandleKey")
    if cl:
        # key light on the camera side, slightly left and above
        side = Vector((math.sin(a - 0.9), -math.cos(a - 0.9), 0.0))
        cl.location = Vector((center.x, center.y, center.z)) + side * height * 1.3 + Vector((0, 0, height * 0.55))
        cl.rotation_euler = (Vector((center.x, center.y, center.z)) - cl.location).to_track_quat("-Z", "Y").to_euler()


def grade(srgb):
    luma = (srgb * np.array([0.299, 0.587, 0.114])).sum(-1, keepdims=True)
    srgb = luma + (srgb - luma) * 1.06
    srgb = (srgb - 0.5) * 1.08 + 0.5
    srgb = srgb * np.array([240, 234, 255]) / 255.0
    return np.clip(srgb, 0, 1)


def render_to_array(mode):
    path = os.path.join(os.environ.get("SS_RENDER_TMP", os.path.join(fc.REPO, "art", "renders")), "_mtile.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float64).reshape(h, w, 4)[..., :3]
    bpy.data.images.remove(img)
    os.remove(path)
    s = np.where(px <= 0.0031308, px * 12.92, 1.055 * np.power(np.clip(px, 0, None), 1 / 2.4) - 0.055)
    if mode == "night":
        s = grade(s)
    return s


def write_srgb_jpg(path, rows):
    h, w = rows.shape[:2]
    img = bpy.data.images.new("sheet", w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    a = np.concatenate([np.clip(rows, 0, 1), np.ones((h, w, 1))], axis=-1)
    img.pixels = a.astype(np.float32).ravel()
    img.filepath_raw = path
    img.file_format = "JPEG"
    bpy.context.scene.render.image_settings.quality = 90
    img.save()
    bpy.data.images.remove(img)


def load_set(color_path, rough_path):
    c = bpy.data.images.load(color_path)
    c.colorspace_settings.name = "sRGB"
    r = bpy.data.images.load(rough_path)
    r.colorspace_settings.name = "Non-Color"
    return c, r


def main():
    fc.need_background()
    argv = sys.argv[sys.argv.index("--") + 1 :]
    monster = argv[0]
    views = argv[1].split(",") if len(argv) > 1 and argv[1] != "-" else ["front", "34", "closeup"]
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
    mat = body.data.materials[0]
    cn = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and "Color" in n.image.name)
    rn = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and "Roughness" in n.image.name)
    tex = os.path.join(fc.REPO, "art", "textures", key)
    bd = md.BASE_DIR.get(key, "default")
    # some default blends point at images that live in another worktree: re-point every other image (eyes, face) by name
    for im in bpy.data.images:
        if im.source == "FILE" and not os.path.exists(bpy.path.abspath(im.filepath)):
            cand = os.path.join(tex, bd, os.path.basename(im.filepath))
            if os.path.exists(cand):
                im.filepath = cand
                im.reload()
    sets = [("base", load_set(os.path.join(tex, bd, f"SS_{monster}_Default_Color.png"), os.path.join(tex, bd, f"SS_{monster}_Default_Roughness.png")))]
    alt_c = os.path.join(tex, "skins", "alt", f"SS_{monster}_Skin_Alt_Color.png")
    if os.path.exists(alt_c):
        sets.append(("coin", load_set(alt_c, alt_c.replace("_Color", "_Roughness"))))
    mdir = os.path.join(tex, "skins", "mastered")
    mc = os.path.join(mdir, f"SS_{monster}_Skin_Mastered_Color.png")
    if os.path.exists(mc):
        sets.append(("mastered", load_set(mc, mc.replace("_Color", "_Roughness"))))
        mm = bpy.data.images.load(mc.replace("_Color", "_Metalness"))
        mm.colorspace_settings.name = "Non-Color"
    else:
        mm = None
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    mnode = mat.node_tree.nodes.new("ShaderNodeTexImage")
    out_dir = os.path.join(fc.REPO, "docs", "art", "reference", "mastered")
    os.makedirs(out_dir, exist_ok=True)
    for mode in os.environ.get("SS_MODES", "night,studio").split(","):
        setup_scene(mode)
        rows = []
        for v in views:
            camera(ANGLES[v], center, height, closeup=v.startswith("close"))
            tiles = []
            for nm, (ci, ri) in sets:
                cn.image, rn.image = ci, ri
                for lk in list(bsdf.inputs["Metallic"].links):
                    mat.node_tree.links.remove(lk)
                bsdf.inputs["Metallic"].default_value = 0.0
                if nm == "mastered" and mm is not None:
                    mnode.image = mm
                    mat.node_tree.links.new(mnode.outputs["Color"], bsdf.inputs["Metallic"])
                tiles.append(render_to_array(mode))
            rows.append(np.concatenate(tiles, axis=1)[::-1])
        sheet = np.concatenate(rows, axis=0)[::-1]
        write_srgb_jpg(os.path.join(out_dir, f"{key}_{mode}_compare.jpg"), sheet)
        print("WROTE", os.path.join(out_dir, f"{key}_{mode}_compare.jpg"), [n for n, _ in sets])


main()
