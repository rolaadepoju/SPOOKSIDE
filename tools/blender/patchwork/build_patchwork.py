"""Patchwork final mesh (background Blender only):

  blender -b --factory-startup --python tools/blender/patchwork/build_patchwork.py

Builds the production-LOD pillow design (patchwork_design.build) as ONE body mesh SS_Patchwork_Default_Body (face
attributes `part` = index in PARTS, `mi` = 0; corner colour attributes `Col` = flat palette, `Mask` = cloth/wood/
metal masks for the paint shader) and ONE eyes mesh SS_Patchwork_Default_Eyes, under SS_Patchwork_Default, and saves
art/blender/monsters/patchwork/default/SS_Patchwork_Mesh.blend. Then run bake_patchwork.py on that file.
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
LOD = float(os.environ.get("PW_LOD", "0.72"))
OUT = os.path.join(pd.REPO, "art", "blender", "monsters", "patchwork", "default", "SS_Patchwork_Mesh.blend")
MASK = {  # (cloth, wood, metal)
    "cloth_a": (1, 0, 0), "cloth_b": (1, 0, 0), "cloth_c": (1, 0, 0), "head": (1, 0, 0), "cream": (1, 0, 0),
    "wood": (0, 1, 0), "metal": (0, 0, 1), "thread": (0, 0, 0), "eyes": (0, 0, 0), "seam": (0, 0, 0), "mouth": (0, 0, 0),
}  # fmt: skip


def mesh_from(name, bms, parts):
    bm = bmesh.new()
    pid = bm.faces.layers.int.new("part")
    for part in parts:
        b = pd_parts.bms[part]
        if not b.verts:
            continue
        me = bpy.data.meshes.new("_t")
        b.to_mesh(me)
        for p in me.polygons:
            p.use_smooth = True
        me.attributes.new("part", "INT", "FACE")
        for p in me.polygons:
            me.attributes["part"].data[p.index].value = pd.PARTS.index(part)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return me


def main():
    global pd_parts
    bv.require_background()
    bv.reset_scene()
    pd_parts = pd.Parts()
    pd.build(pd_parts, lod=LOD, detail=True)
    for b in pd_parts.bms.values():
        if b.verts:
            bmesh.ops.recalc_face_normals(b, faces=b.faces)
    root = bpy.data.objects.new("SS_Patchwork_Default", None)
    bpy.context.scene.collection.objects.link(root)
    for name, parts in (("Body", [p for p in pd.PARTS if p != "eyes"]), ("Eyes", ["eyes"])):
        me = mesh_from("SS_Patchwork_Default_" + name, pd_parts.bms, parts)
        for poly in me.polygons:
            poly.use_smooth = True
        mi = me.attributes.new("mi", "INT", "FACE")
        for poly in me.polygons:
            mi.data[poly.index].value = 0
        part = me.attributes["part"].data
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        mask = me.color_attributes.new("Mask", "FLOAT_COLOR", "CORNER")
        for poly in me.polygons:
            pname = pd.PARTS[part[poly.index].value]
            c = bv.hex_to_linear(pd.PALETTE[pname])
            m = MASK[pname]
            for li in poly.loop_indices:
                col.data[li].color = c
                mask.data[li].color = (*m, 1.0)
        ob = bpy.data.objects.new("SS_Patchwork_Default_" + name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.parent = root
        if name == "Body":  # soft stuffed shading: weighted face-area normals (no hard facets)
            bpy.ops.object.select_all(action="DESELECT")
            ob.select_set(True)
            bpy.context.view_layer.objects.active = ob
            md = ob.modifiers.new("WN", "WEIGHTED_NORMAL")
            md.keep_sharp = False
            md.weight = 50
            bpy.ops.object.modifier_apply(modifier="WN")
        mat = bpy.data.materials.new("M_Patchwork_Default_" + name)
        mat.diffuse_color = (0.5, 0.5, 0.5, 1)
        me.materials.append(mat)
    bpy.context.view_layer.update()
    vs, hv, tris = [], [], 0
    for ob in root.children:
        ob.data.calc_loop_triangles()
        n = len(ob.data.loop_triangles)
        tris += n
        print("  mesh", ob.name, n, "tris", len(ob.data.vertices), "verts")
        vs += [v.co.copy() for v in ob.data.vertices]
        if ob.name.endswith("Body"):
            part = ob.data.attributes["part"].data
            hid = pd.PARTS.index("head")
            for poly in ob.data.polygons:
                if part[poly.index].value == hid:
                    hv += [ob.data.vertices[i].co.z for i in poly.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    near = min(vs, key=lambda v: (v - pd.CARRY).length)
    gap = (near - pd.CARRY).length - pd.PUMPKIN_R
    print(
        f"FINAL front {lo.y:.2f} x {lo.x:.2f}..{hi.x:.2f} (w {hi.x - lo.x:.2f}) top {hi.z:.2f} bottom {lo.z:.2f} "
        f"carryGap {gap:.2f} tris {tris} head {max(hv) - min(hv):.2f} = {100 * (max(hv) - min(hv)) / (hi.z - lo.z):.0f}%"
    )
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("saved", OUT)


if __name__ == "__main__":
    main()
