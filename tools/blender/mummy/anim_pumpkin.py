"""True-size Hero Pumpkin loader and mesh helpers for the Mummy animation tools (background Blender only)."""

import os

import bpy
import numpy as np
from mathutils import Vector

from anim_lib import CARRY

PUMPKIN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")


def load_pumpkin(place=CARRY):
    """The Hero Pumpkin v2 at TRUE size (never scaled), origin = ball centre, identity orientation, at the carry point."""
    scene = bpy.context.scene
    with bpy.data.libraries.load(os.path.abspath(PUMPKIN), link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
    scene.collection.objects.link(root)
    meshes = []
    for o in dst.objects:
        if o is not None and o.type == "MESH":
            scene.collection.objects.link(o)
            o.name = "PREVIEW_" + o.name
            o.parent = root
            meshes.append(o)
    root.location = Vector(place)
    bpy.context.view_layer.update()
    return root, meshes


def show_pumpkin(root, meshes, shown):
    for o in [root] + meshes:
        o.hide_render = o.hide_viewport = not shown


def coords(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    ev.to_mesh_clear()
    m = np.array(obj.matrix_world)
    return a.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
