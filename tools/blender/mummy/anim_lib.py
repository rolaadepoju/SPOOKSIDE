"""Shared review helpers for the Mummy animation tools (background Blender only; render, tile, label, cameras)."""

import math
import os

import bpy
import numpy as np
from mathutils import Vector

CARRY = Vector((0, -1.5, 8.69))
RADIUS = 1.25
W_PX, H_PX = 360, 440


def require_background():
    if not bpy.app.background:
        raise SystemExit("run in background Blender only (blender -b --factory-startup)")


def cam_pos(az_deg, elev_deg, dist=48.0, tgt=(0, 0, 3.6)):
    """az 0 = in front of the monster (-Y); +az swings to the monster's right (-X), 180 = behind."""
    a, e = math.radians(az_deg), math.radians(elev_deg)
    return (tgt[0] - dist * math.cos(e) * math.sin(a), tgt[1] - dist * math.cos(e) * math.cos(a), tgt[2] + dist * math.sin(e)), tgt


# the gameplay camera sees the monster from behind, high and to one side; the side view is the model's left
VIEWS = {"gameplay": cam_pos(150, 28), "front": cam_pos(20, 15), "side": cam_pos(-90, 8)}


def setup_scene(width, height):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = width, height, 100
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    sh = scene.display.shading
    scene.view_settings.view_transform = "Standard"
    sh.light, sh.color_type = "STUDIO", "TEXTURE"
    sh.show_cavity, sh.cavity_type = True, "BOTH"
    sh.cavity_ridge_factor, sh.cavity_valley_factor = 0.6, 1.0
    sh.show_specular_highlight = True
    scene.world.color = (0.24, 0.22, 0.3)


def set_camera(view, ortho=12.5):
    for c in [o for o in bpy.data.objects if o.name.startswith("ReviewCam")]:
        bpy.data.objects.remove(c, do_unlink=True)
    loc, tgt = VIEWS[view] if isinstance(view, str) else view
    data = bpy.data.cameras.new("ReviewCam")
    data.type, data.ortho_scale = "ORTHO", ortho
    cam = bpy.data.objects.new("ReviewCam", data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = Vector(loc)
    cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


def label(lines, size=0.5):
    """White text parented to the camera, bottom-left, one line per entry."""
    clear_labels()
    cam = bpy.context.scene.camera
    mat = bpy.data.materials.get("M_LblWhite") or bpy.data.materials.new("M_LblWhite")
    mat.diffuse_color = (1, 1, 1, 1)
    sc = bpy.context.scene
    ortho = cam.data.ortho_scale
    aspect = sc.render.resolution_x / sc.render.resolution_y
    for i, text in enumerate(lines):
        cu = bpy.data.curves.new("lbl", "FONT")
        cu.body, cu.size, cu.align_x = text, size, "LEFT"
        ob = bpy.data.objects.new("LBL_%d" % i, cu)
        sc.collection.objects.link(ob)
        ob.data.materials.append(mat)
        ob.parent = cam
        ob.location = (-ortho * aspect / 2 + 0.2, -ortho / 2 + 0.25 + size * 1.25 * (len(lines) - 1 - i), -6)


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def tile(paths, out, cols):
    imgs = []
    for p in paths:
        img = bpy.data.images.load(p)
        w, h = img.size
        imgs.append(np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4))
        bpy.data.images.remove(img)
    th = max(t.shape[0] for t in imgs)
    tw = max(t.shape[1] for t in imgs)
    rows = (len(imgs) + cols - 1) // cols
    sheet = np.ones((rows * th, cols * tw, 4), dtype=np.float32)
    for i, t in enumerate(imgs):
        r, c = divmod(i, cols)
        y0 = (rows - 1 - r) * th
        sheet[y0 : y0 + t.shape[0], c * tw : c * tw + t.shape[1]] = t
    img = bpy.data.images.new("sheet", cols * tw, rows * th, alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return out


def fcurves(action):
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out
