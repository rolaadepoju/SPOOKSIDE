"""Gargoyle rig-pass render helpers (background Blender only): Workbench wireframe/solid renders and tiling."""

import math
import os

import bpy
import numpy as np
from mathutils import Vector

scene = bpy.context.scene


def setup(w, h, mode="solid", bg=(0.16, 0.15, 0.2)):
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    sh = scene.display.shading
    sh.light = "STUDIO"
    sh.color_type = "TEXTURE" if mode == "texture" else "SINGLE"
    sh.single_color = (0.72, 0.7, 0.78)
    sh.show_object_outline = False
    sh.show_cavity = False
    sh.background_type = "VIEWPORT"
    sh.background_color = bg
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "PNG"


def camera(loc, target, ortho=None, lens=50):
    cam = bpy.data.objects.get("RigCam")
    if cam is None:
        cam = bpy.data.objects.new("RigCam", bpy.data.cameras.new("RigCam"))
        scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = Vector(loc)
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    if ortho:
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = ortho
    else:
        cam.data.type = "PERSP"
        cam.data.lens = lens
    cam.data.clip_start, cam.data.clip_end = 0.1, 400
    return cam


def render(path):
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def wire_copies(objs, thick=0.012, color=(0.05, 0.04, 0.08)):
    """Add a wireframe-modifier twin for each mesh object; returns the twins."""
    mat = bpy.data.materials.get("RV_Wire") or bpy.data.materials.new("RV_Wire")
    mat.diffuse_color = (*color, 1.0)
    twins = []
    for o in objs:
        t = o.copy()
        t.name = o.name + "_wire"
        scene.collection.objects.link(t)
        t.parent = None
        t.matrix_world = o.matrix_world
        t.data = o.data
        wm = t.modifiers.new("wire", "WIREFRAME")
        wm.thickness = thick
        wm.use_replace = True
        wm.use_even_offset = True
        t.data.materials.clear() if False else None
        twins.append(t)
    return twins


def tile(paths, out, cols, labels=None):
    imgs = [bpy.data.images.load(p) for p in paths]
    w, h = imgs[0].size
    rows = (len(imgs) + cols - 1) // cols
    canvas = np.zeros((rows * h, cols * w, 4), dtype=np.float32)
    canvas[..., 3] = 1.0
    for i, im in enumerate(imgs):
        px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        r, c = divmod(i, cols)
        canvas[(rows - 1 - r) * h : (rows - r) * h, c * w : (c + 1) * w] = px
    res = bpy.data.images.new("tile", cols * w, rows * h)
    res.pixels = canvas.ravel().tolist()
    res.filepath_raw = out
    res.file_format = "PNG"
    res.save()
    for im in imgs:
        bpy.data.images.remove(im)
    bpy.data.images.remove(res)
