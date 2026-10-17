"""Gargoyle final geometry (background Blender only): the blockout primitives unioned into one production mesh.

  blender -b --factory-startup --python tools/blender/gargoyle/build_gargoyle.py

Method: every blockout primitive (except eyes and the painted details) is joined, voxel-remeshed into one watertight
stone body and lightly smoothed. That is the HI mesh (the bake source, see bake_gargoyle.py: build_hi()). The LOW mesh
is a collapse decimation of it to the triangle budget (body about 4.9k + eyes about 0.3k = 4,500-6,500 tris).
Every low vertex carries one hard vertex group SS_grp_<group> (head, torso, arm+, arm-, leg+, leg-, wing+, wing-,
tail): the wing roots are separable at the shoulder blades and the shoulders, hips and neck-less head are cleanly
split for the later rig step. Saves art/blender/monsters/gargoyle/default/SS_Gargoyle_Mesh.blend (no textures yet:
run bake_gargoyle.py on it next).
Objects: SS_Gargoyle_Default_Body (material M_Gargoyle_Default_Body), SS_Gargoyle_Default_Eyes (M_Gargoyle_Default_Eyes).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import blockout_gargoyle as bg  # noqa: E402

BLEND_OUT = os.path.join(bg.REPO, "art", "blender", "monsters", "gargoyle", "default", "SS_Gargoyle_Mesh.blend")
BODY, EYES = "SS_Gargoyle_Default_Body", "SS_Gargoyle_Default_Eyes"
HI_VOXEL = 0.045
TARGET_BODY_TRIS = 5000
UNPAINTED = ("eyes", "crack", "ink")  # not part of the stone union


def join_groups(groups, pick):
    """One bmesh from all primitives for which pick(group, part) is true."""
    out = bmesh.new()
    for (g, part), bm in groups.items():
        if not pick(g, part):
            continue
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        out.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    return out


def to_object(bm, name):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def apply_modifiers(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    bpy.data.meshes.remove(old)


def hi_object():
    """The voxel-remeshed, smoothed stone union (bake source and decimation source)."""
    groups = bg.build_groups()
    ob = to_object(join_groups(groups, lambda g, p: p not in UNPAINTED), "SS_Gargoyle_Hi")
    rm = ob.modifiers.new("remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = HI_VOXEL
    rm.adaptivity = 0.0
    apply_modifiers(ob)
    sm = ob.modifiers.new("smooth", "SMOOTH")
    sm.factor = 0.5
    sm.iterations = 2
    apply_modifiers(ob)
    for poly in ob.data.polygons:
        poly.use_smooth = True
    return ob, groups


def group_bvhs(groups):
    """{group: BVHTree} of the stone primitives, to classify points by nearest group."""
    trees = {}
    for g in bg.GROUPS:
        bm = join_groups(groups, lambda gg, p, g=g: gg == g and p not in UNPAINTED)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        trees[g] = BVHTree.FromBMesh(bm)
        bm.free()
    return trees


def nearest_group(trees, co):
    best, name = 1e9, None
    for g, t in trees.items():
        hit = t.find_nearest(co)
        if hit[0] is not None and hit[3] < best:
            best, name = hit[3], g
    return name


def low_object(hi, groups):
    low = hi.copy()
    low.data = hi.data.copy()
    low.name = BODY
    bpy.context.scene.collection.objects.link(low)
    bm = bmesh.new()
    bm.from_mesh(low.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    tris = len(bm.faces)
    bm.to_mesh(low.data)
    bm.free()
    dm = low.modifiers.new("dec", "DECIMATE")
    dm.decimate_type = "COLLAPSE"
    dm.ratio = TARGET_BODY_TRIS / tris
    dm.use_collapse_triangulate = True
    apply_modifiers(low)
    for poly in low.data.polygons:
        poly.use_smooth = True
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    try:  # chiselled read: smooth shading only across shallow angles, crisp across the planar creases
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
    except (AttributeError, RuntimeError):
        pass
    trees = group_bvhs(groups)
    vgs = {g: low.vertex_groups.new(name="SS_grp_" + g) for g in bg.GROUPS}
    for v in low.data.vertices:
        vgs[nearest_group(trees, v.co)].add([v.index], 1.0, "REPLACE")
    return low


def eyes_object(groups):
    ob = to_object(join_groups(groups, lambda g, p: p == "eyes"), EYES)
    for poly in ob.data.polygons:
        poly.use_smooth = True
    return ob


def main():
    bg.require_background()
    bg.reset_scene()
    hi, groups = hi_object()
    print("HI", len(hi.data.polygons), "faces")
    low = low_object(hi, groups)
    bpy.data.objects.remove(hi, do_unlink=True)
    eyes = eyes_object(groups)
    for ob, name in ((low, "M_Gargoyle_Default_Body"), (eyes, "M_Gargoyle_Default_Eyes")):
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = bg.hex_to_linear("#746B80" if ob is low else "#FFB347")
        ob.data.materials.append(mat)
    tri_low = sum(len(p.vertices) - 2 for p in low.data.polygons)
    tri_eyes = sum(len(p.vertices) - 2 for p in eyes.data.polygons)
    print(f"TRIS body {tri_low} eyes {tri_eyes} total {tri_low + tri_eyes}")
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
