"""FBX round trip check (fresh background Blender): blender -b --factory-startup --python roundtrip_patchwork.py -- <fbx>"""

import sys

import bpy

fbx = sys.argv[sys.argv.index("--") + 1]
bpy.ops.import_scene.fbx(filepath=fbx)
arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
bones = [b.name for a in arms for b in a.data.bones]
tris = sum(len(m.data.polygons) for m in meshes)
mats = sorted({s.material.name for m in meshes for s in m.material_slots if s.material})
imgs = sorted({n.image.filepath for mt in bpy.data.materials if mt.use_nodes for n in mt.node_tree.nodes if n.type == "TEX_IMAGE" and n.image})
empties = sorted(o.name for o in bpy.data.objects if o.type == "EMPTY")
print("RT bones", len(bones), "meshes", [m.name for m in meshes], "faces", tris, "uv", all(m.data.uv_layers for m in meshes))
print("RT materials", mats)
print("RT images", imgs)
print("RT empties", empties)
print("RT missing", [b for b in ("HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "LeftHand", "RightFoot", "X_Curl") if b not in bones])
