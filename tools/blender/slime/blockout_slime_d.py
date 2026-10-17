"""Slime D "MeltLean" corrected blockout (background Blender only).

  blender -b --factory-startup art/blender/monsters/slime/explore/SS_Slime_Blockout.blend \
      --python tools/blender/slime/blockout_slime_d.py

Adds SS_Slime_D_MeltLean (goo decimated to a blockout density, flat-colour slots for the three masses plus the
painted mouth / socket / button features, separate amber eyes) to the blockout blend and saves it.
"""

import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import slime_shape as ss  # noqa: E402

bo = ss.bo
BLEND = os.path.join(ss.REPO, "art", "blender", "monsters", "slime", "explore", "SS_Slime_Blockout.blend")
GOO_TRIS = 12000


def main():
    if not bpy.app.background:
        raise SystemExit("run with blender -b --factory-startup")
    old = bpy.data.objects.get("SS_Slime_" + ss.NAME)
    if old:
        for c in list(old.children):
            bpy.data.objects.remove(c, do_unlink=True)
        bpy.data.objects.remove(old, do_unlink=True)
    mats = {m.name.replace("M_Slime_Blockout_", ""): m for m in bpy.data.materials if m.name.startswith("M_Slime_Blockout_")}
    if not mats:
        mats = bo.make_materials()
    goo = ss.make_goo(voxel=0.08, smooth_iters=6, name="SS_Slime_D_goo")
    eyes = ss.eye_object(goo)
    me = goo.data
    # decimate to the blockout density
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    if tris > GOO_TRIS:
        dm = goo.modifiers.new("dec", "DECIMATE")
        dm.ratio = GOO_TRIS / tris
        bpy.context.view_layer.update()
        me2 = bpy.data.meshes.new_from_object(goo.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        goo.modifiers.clear()
        goo.data = me2
        bpy.data.meshes.remove(me)
        me = me2
    for p in me.polygons:
        p.use_smooth = True
    order = ["head", "torso", "puddle", "socket", "mouth", "button", "coin"]
    me.materials.clear()
    for n in order:
        me.materials.append(mats[n])
    co, nr = ss.mesh_arrays(me, faces=True)
    mi = ss.mass_index(co)  # 0 puddle, 1 torso, 2 head
    idx = np.where(mi == 2, 0, np.where(mi == 1, 1, 2))
    f = ss.feature_masks(co, nr)
    idx = np.where(f["socket"] > 0.5, 3, idx)
    idx = np.where(f["button"] > 0.5, 5, idx)
    idx = np.where(f["rim"] > 0.5, 6, idx)
    idx = np.where(f["mouth"] > 0.5, 4, idx)
    me.polygons.foreach_set("material_index", idx.astype(np.int32))
    eyes.data.materials.append(mats["eyes"])
    root = bpy.data.objects.new("SS_Slime_" + ss.NAME, None)
    bpy.context.scene.collection.objects.link(root)
    goo.name = "SS_Slime_D_goo"
    for o in (goo, eyes):
        o.parent = root
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    print("BLOCKOUT D tris", tris)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("saved", BLEND)


main()
