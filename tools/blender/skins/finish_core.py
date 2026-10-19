"""Blender-side helpers for the Coin finish skins (background Blender only)."""

import os

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))


def need_background():
    if not bpy.app.background:
        raise SystemExit("run in background Blender only (blender -b --factory-startup ...)")


def read_png_raw(path):
    """(h, w, 4) float array of the PNG's encoded 8-bit values (0..1), top row first."""
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "CHANNEL_PACKED"
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(img)
    return a


def write_png_raw(path, arr):
    """arr (h, w, 4) encoded values, top row first -> 8-bit RGBA PNG."""
    h, w = arr.shape[:2]
    img = bpy.data.images.new("tmp_out", w, h, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels = np.clip(arr[::-1], 0, 1).astype(np.float32).ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def body_object(monster):
    return bpy.data.objects[f"SS_{monster}_Default_Body"]


def mesh_hash(obj):
    """SHA-256 over the body mesh's positions, polygon loops, UVs and vertex-group weights (rounded to 1e-6)."""
    import hashlib

    me = obj.data
    h = hashlib.sha256()
    co = np.zeros(len(me.vertices) * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    h.update(np.round(co, 6).tobytes())
    li = np.zeros(len(me.loops), dtype=np.int32)
    me.loops.foreach_get("vertex_index", li)
    h.update(li.tobytes())
    uv = me.uv_layers[0]
    uvv = np.zeros(len(me.loops) * 2, dtype=np.float32)
    uv.data.foreach_get("uv", uvv)
    h.update(np.round(uvv, 6).tobytes())
    names = [g.name for g in obj.vertex_groups]
    h.update("|".join(names).encode())
    for v in me.vertices:
        for g in sorted(v.groups, key=lambda g: g.group):
            h.update(np.array([g.group, round(g.weight, 5)], dtype=np.float64).tobytes())
    return h.hexdigest()[:16], len(me.vertices), len(me.polygons)


def bake_geometry_maps(obj, size=1024):
    """Bake the body's world position (normalised into its bbox) and world normal onto its existing UVs.
    Returns dict(pos (h,w,3) 0..1, nrm (h,w,3) -1..1, cov (h,w) bool, bbmin (3,), bbsize (3,)), top row first.
    The mesh is posed at rest; nothing in the scene is modified besides a temporary material."""
    scene = bpy.context.scene
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    bpy.context.view_layer.update()
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False
    scene.render.bake.use_clear = True
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    pts = np.array([obj.matrix_world @ v.co for v in ev.to_mesh().vertices], dtype=np.float64)
    ev.to_mesh_clear()
    bbmin, bbmax = pts.min(0), pts.max(0)
    bbsize = np.maximum(bbmax - bbmin, 1e-6)

    old_mats = list(obj.data.materials)
    obj.data.materials.clear()
    mat = bpy.data.materials.new("SS_FinishBake")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    img_node = nt.nodes.new("ShaderNodeTexImage")
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    def bake(kind, margin):
        im = bpy.data.images.new("bake_" + kind, size, size, alpha=False, float_buffer=True)
        im.colorspace_settings.name = "Non-Color"
        img_node.image = im
        nt.nodes.active = img_node
        if kind == "pos":
            sub = nt.nodes.new("ShaderNodeVectorMath")
            sub.operation = "SUBTRACT"
            sub.inputs[1].default_value = tuple(bbmin)
            div = nt.nodes.new("ShaderNodeVectorMath")
            div.operation = "DIVIDE"
            div.inputs[1].default_value = tuple(bbsize)
            nt.links.new(geo.outputs["Position"], sub.inputs[0])
            nt.links.new(sub.outputs[0], div.inputs[0])
            nt.links.new(div.outputs[0], em.inputs["Color"])
        elif kind == "nrm":
            mul = nt.nodes.new("ShaderNodeVectorMath")
            mul.operation = "MULTIPLY_ADD"
            mul.inputs[1].default_value = (0.5, 0.5, 0.5)
            mul.inputs[2].default_value = (0.5, 0.5, 0.5)
            nt.links.new(geo.outputs["Normal"], mul.inputs[0])
            nt.links.new(mul.outputs[0], em.inputs["Color"])
        else:
            for l in list(em.inputs["Color"].links):
                nt.links.remove(l)
            em.inputs["Color"].default_value = (1, 1, 1, 1)
        bpy.ops.object.bake(type="EMIT", margin=margin, margin_type="EXTEND", use_clear=True)
        a = np.array(im.pixels[:], dtype=np.float32).reshape(size, size, 4)[::-1].copy()
        bpy.data.images.remove(im)
        return a

    pos = bake("pos", 24)[..., :3]
    nrm = (bake("nrm", 24)[..., :3] - 0.5) * 2.0
    cov = bake("cov", 0)[..., 0] > 0.5
    obj.data.materials.clear()
    for m in old_mats:
        obj.data.materials.append(m)
    bpy.data.materials.remove(mat)
    n = np.linalg.norm(nrm, axis=-1, keepdims=True)
    nrm = nrm / np.maximum(n, 1e-6)
    return dict(pos=pos, nrm=nrm, cov=cov, bbmin=bbmin, bbsize=bbsize)
