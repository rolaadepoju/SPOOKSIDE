"""Gargoyle rig-readiness retopo (background Blender only).

  blender -b --factory-startup --python tools/blender/gargoyle/retopo_gargoyle.py

The accepted mesh was a collapse decimation (triangle soup, no loops across joints). This rebuilds the stone body as a
quad-dominant mesh: the same hi mesh (build_gargoyle.hi_object, the voxel union) goes through Quadriflow to about 2,800
quads (even rings across limbs, so joints get 3+ loops), is shrinkwrapped back to the hi surface to keep the silhouette,
gets the SS_grp_* hard groups again and the eyes from the accepted Mesh blend. Saves SS_Gargoyle_Mesh_Rigready.blend
(the accepted SS_Gargoyle_Mesh.blend is only read). Next: bake_rigready.py re-bakes the painted look onto the new UVs.
"""
import os
import sys

import bmesh
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import blockout_gargoyle as bg  # noqa: E402
import build_gargoyle as bgl  # noqa: E402

OLD = bgl.BLEND_OUT
OUT = os.path.join(os.path.dirname(OLD), "SS_Gargoyle_Mesh_Rigready.blend")
TARGET_FACES = int(os.environ.get("GAR_QUADS", "2800"))


def main():
    bg.require_background()
    bg.reset_scene()
    hi, groups = bgl.hi_object()
    with bpy.data.libraries.load(OLD, link=False) as (src, dst):
        dst.objects = [bgl.EYES]
    eyes = dst.objects[0]
    bpy.context.scene.collection.objects.link(eyes)
    low = hi.copy()
    low.data = hi.data.copy()
    low.name = low.data.name = bgl.BODY
    bpy.context.scene.collection.objects.link(low)
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    r = bpy.ops.object.quadriflow_remesh(
        target_faces=TARGET_FACES, use_mesh_symmetry=False, use_preserve_sharp=False,
        use_preserve_boundary=False, smooth_normals=True, mode="FACES", seed=3,
    )
    print("QUADRIFLOW", r, len(low.data.polygons))
    sw = low.modifiers.new("sw", "SHRINKWRAP")
    sw.target = hi
    sw.wrap_method = "NEAREST_SURFACEPOINT"
    bpy.ops.object.modifier_apply(modifier="sw")
    for p in low.data.polygons:
        p.use_smooth = True
    bpy.ops.object.shade_smooth_by_angle(angle=0.75)
    trees = bgl.group_bvhs(groups)
    vgs = {g: low.vertex_groups.new(name="SS_grp_" + g) for g in bg.GROUPS}
    for v in low.data.vertices:
        vgs[bgl.nearest_group(trees, v.co)].add([v.index], 1.0, "REPLACE")
    # materials (unbaked placeholders; bake_rigready.py replaces them)
    for ob, name in ((low, "M_Gargoyle_Default_Body"),):
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = bg.hex_to_linear("#746B80")
        ob.data.materials.append(mat)
    bpy.data.objects.remove(hi, do_unlink=True)
    tri = sum(len(p.vertices) - 2 for p in low.data.polygons)
    print("TRIS body", tri, "quads", len(low.data.polygons))
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("saved", OUT)


if __name__ == "__main__":
    main()
