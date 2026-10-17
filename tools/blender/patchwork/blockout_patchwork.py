"""Patchwork ("Old Stitch", the stitched heavy) corrected blockout (Checkpoint A correction). Background Blender only:

  blender -b --factory-startup --python tools/blender/patchwork/blockout_patchwork.py

Builds SS_Patchwork_Blockout (one mesh object per palette part, flat colours) from patchwork_design.py, prints a
contract report measured with the monster AT THE ORIGIN (carry gap = nearest vertex to the carry point - 1.25),
and saves art/blender/monsters/patchwork/explore/SS_Patchwork_Blockout.blend. Renders: review_patchwork.py.
Round 1 (boxy crate robot) is superseded; the three silhouette options of round 1 live in git history.
"""

import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import patchwork_design as pd  # noqa: E402

bv = pd.bv
BLEND_OUT = os.path.join(pd.REPO, "art", "blender", "monsters", "patchwork", "explore", "SS_Patchwork_Blockout.blend")


def make_materials():
    mats = {}
    for part, hx in pd.PALETTE.items():
        m = bpy.data.materials.new("M_Patchwork_Blockout_" + part)
        m.diffuse_color = bv.hex_to_linear(hx)
        m.roughness = 0.75 if part.startswith("cloth") else 0.5
        mats[part] = m
    return mats


def realise(name, P, mats):
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    for part in pd.PARTS:
        bm = P.bms[part]
        if not bm.verts:
            bm.free()
            continue
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"{name}_{part}")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mats[part])
        for poly in me.polygons:
            poly.use_smooth = True
        ob = bpy.data.objects.new(f"{name}_{part}", me)
        bpy.context.scene.collection.objects.link(ob)
        ob.parent = root
    return root


def report(root):
    bpy.context.view_layer.update()
    vs, head = [], []
    tris = 0
    for ob in root.children:
        ob.data.calc_loop_triangles()
        tris += len(ob.data.loop_triangles)
        w = [ob.matrix_world @ v.co for v in ob.data.vertices]
        vs += w
        if ob.name.endswith("_head") or ob.name.endswith("_cloth_b") or ob.name.endswith("_thread"):
            pass
        if ob.name.endswith("_head"):
            head += w
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    near = min(vs, key=lambda v: (v - pd.CARRY).length)
    gap = (near - pd.CARRY).length - pd.PUMPKIN_R
    # head share: the cream head sack (without the top knot) over the total height
    hz = sorted(v.z for v in head)
    head_h = hz[-1] - hz[0]
    height = hi.z - lo.z
    ok = lo.y >= -1.76 and hi.x - lo.x <= 6.31 and hi.z <= 8.19 and gap >= 0.5
    print(
        f"CONTRACT {root.name}: front {lo.y:.2f} width {hi.x - lo.x:.2f} (x {lo.x:.2f}..{hi.x:.2f}) top {hi.z:.2f} "
        f"bottom {lo.z:.2f} carryGap {gap:.2f} nearest ({near.x:.2f},{near.y:.2f},{near.z:.2f}) tris {tris} "
        f"headH {head_h:.2f} ({100 * head_h / height:.0f}% of {height:.2f}) -> {'OK' if ok else 'VIOLATION'}"
    )


def main():
    bv.require_background()
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bv.reset_scene()
    mats = make_materials()
    P = pd.Parts()
    pd.build(P, lod=1.0, detail=True)
    root = realise("SS_Patchwork_Blockout", P, mats)
    report(root)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
