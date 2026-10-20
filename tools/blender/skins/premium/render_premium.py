"""Review renders of a premium skin (background Blender only; no .blend is saved).

  blender -b --factory-startup art/blender/monsters/<m>/skins/SS_<M>_Skin_Premium.blend \
      --python tools/blender/skins/premium/render_premium.py -- <Monster>

Writes docs/art/<m>/skins/premium_34.png, premium_front.png, premium_back.png, premium_closeup.png, premium_night.png
(3/4 and back, lavender night + Crooked Suburb grade approximation) and premium_vs_default.png (default | premium,
3/4 and back). Blender stand-ins, NOT Studio captures.
"""

import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import finish_core as fc  # noqa: E402

ANGLES = {"front": 0, "34": 35, "back": 180, "side": 90}
SIZE = (700, 900)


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
    nt = world.node_tree
    bg = next(n for n in nt.nodes if n.type == "BACKGROUND")
    for l in list(nt.links):
        if l.to_node.type == "OUTPUT_WORLD":
            nt.links.remove(l)
    outn = next(n for n in nt.nodes if n.type == "OUTPUT_WORLD")
    if mode == "night":
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 40
        scene.cycles.use_denoising = False
        bg.inputs["Color"].default_value = (lin(118), lin(112), lin(150), 1.0)
        lp = nt.nodes.new("ShaderNodeLightPath")
        dark = nt.nodes.new("ShaderNodeBackground")
        dark.inputs["Color"].default_value = (lin(30), lin(28), lin(44), 1.0)
        mixn = nt.nodes.new("ShaderNodeMixShader")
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
        nt.links.new(bg.outputs[0], outn.inputs["Surface"])
        scene.render.engine = "BLENDER_WORKBENCH"
        sh = scene.display.shading
        sh.light = "STUDIO"
        sh.color_type = "TEXTURE"
        sh.show_cavity = False
        sh.show_shadows = False
        bg.inputs["Color"].default_value = (0.26, 0.26, 0.28, 1.0)
        bg.inputs["Strength"].default_value = 1.0
    scene.render.film_transparent = False


def camera(angle_deg, center, height, dist_mul=1.95, lift=0.10, lens=50):
    cam = bpy.data.objects.get("PremCam")
    if cam is None:
        cam = bpy.data.objects.new("PremCam", bpy.data.cameras.new("PremCam"))
        bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    cam.data.lens = lens
    a = math.radians(angle_deg)
    dist = height * dist_mul
    pos = Vector((center.x + dist * math.sin(a), center.y - dist * math.cos(a), center.z + height * lift))
    cam.location = pos
    cam.rotation_euler = (center - pos).to_track_quat("-Z", "Y").to_euler()


def grade(srgb):
    luma = (srgb * np.array([0.299, 0.587, 0.114])).sum(-1, keepdims=True)
    srgb = luma + (srgb - luma) * 1.06
    srgb = (srgb - 0.5) * 1.08 + 0.5
    return np.clip(srgb * np.array([240, 234, 255]) / 255.0, 0, 1)


def render_to_array(mode):
    path = os.path.join(os.environ.get("SS_RENDER_TMP", os.path.join(fc.REPO, "art", "renders")), f"_ptile_{os.getpid()}.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float64).reshape(h, w, 4)[..., :3]
    bpy.data.images.remove(img)
    os.remove(path)
    s = np.where(px <= 0.0031308, px * 12.92, 1.055 * np.power(np.clip(px, 0, None), 1 / 2.4) - 0.055)
    return grade(s) if mode == "night" else s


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
    print("WROTE", path)


def main():
    fc.need_background()
    args = sys.argv[sys.argv.index("--") + 1 :]
    monster = args[0]
    # optional (Midnight Mail pass skins): <report json> <accessory object or "-"> <output prefix>
    report_name = args[1] if len(args) > 1 else "premium_report.json"
    acc_name = args[2] if len(args) > 2 else f"SS_{monster}_Premium_Accessory"
    prefix = args[3] if len(args) > 3 else "premium"
    key = monster.lower()
    body = fc.body_object(monster)
    acc = bpy.data.objects.get(acc_name)
    ab = None
    if acc is None:  # repaint-only skin: frame the whole body, hide nothing

        class _NoAcc:
            hide_render = False

        acc = _NoAcc()
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    pts = np.array([body.matrix_world @ v.co for v in body.evaluated_get(dg).to_mesh().vertices])
    lo, hi = pts.min(0), pts.max(0)
    center = Vector(((lo + hi) / 2).tolist())
    height = float(max(hi[2] - lo[2], (hi[0] - lo[0]) * 1.1))
    if not isinstance(acc, type) and hasattr(acc, "data"):
        ab = np.array([acc.matrix_world @ v.co for v in acc.data.vertices])
        acenter = Vector(((ab.min(0) + ab.max(0)) / 2).tolist())
        asize = float(max((ab.max(0) - ab.min(0)).max(), 0.6))
    else:
        acenter, asize = center, height

    mat = body.data.materials[0]
    cn = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and "Color" in n.image.name)
    rn = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and "Roughness" in n.image.name)
    skin_c, skin_r = cn.image, rn.image
    rep = json.load(open(os.path.join(fc.REPO, "docs", "art", key, "skins", report_name)))
    dc = bpy.data.images.load(os.path.join(fc.REPO, rep["default_color"]))
    dr = bpy.data.images.load(os.path.join(fc.REPO, rep["default_roughness"]))
    dc.colorspace_settings.name = "sRGB"
    dr.colorspace_settings.name = "Non-Color"
    out = os.environ.get("SS_RENDER_OUT") or os.path.join(fc.REPO, "docs", "art", key, "skins")
    os.makedirs(out, exist_ok=True)

    setup_scene("studio")
    camera(ANGLES["34"], center, height)
    write_srgb_png(os.path.join(out, f"{prefix}_34.png"), render_to_array("studio"))
    camera(ANGLES["back"], center, height)
    write_srgb_png(os.path.join(out, f"{prefix}_back.png"), render_to_array("studio"))
    camera(ANGLES["front"], center, height)
    write_srgb_png(os.path.join(out, f"{prefix}_front.png"), render_to_array("studio"))
    camera(rep.get("closeup_angle", 20), acenter, asize, dist_mul=rep.get("closeup_dist", 3.2), lift=0.0)
    write_srgb_png(os.path.join(out, f"{prefix}_closeup.png"), render_to_array("studio"))
    rows = []
    # front first for monsters whose premium reads from the front (Werewolf detective)
    for ang in (("front", "34", "back") if monster == "Werewolf" else ("34", "back")):
        camera(ANGLES[ang], center, height)
        acc.hide_render = True
        cn.image, rn.image = dc, dr
        d = render_to_array("studio")
        acc.hide_render = False
        cn.image, rn.image = skin_c, skin_r
        p = render_to_array("studio")
        rows.append(np.concatenate([d, p], axis=1))
    write_srgb_png(os.path.join(out, f"{prefix}_vs_default.png"), np.concatenate(rows[::-1], axis=0))
    setup_scene("night")
    tiles = []
    for ang in ("34", "back"):
        camera(ANGLES[ang], center, height)
        tiles.append(render_to_array("night"))
    write_srgb_png(os.path.join(out, f"{prefix}_night.png"), np.concatenate(tiles, axis=1))


main()
