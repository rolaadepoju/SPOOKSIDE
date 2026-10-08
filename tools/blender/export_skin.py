"""Exports a skin .blend as FBX (production format) or glTF (comparison only) for Roblox.

Run in a separate background Blender, never in an artist's live session:
  blender -b --factory-startup <file.blend> --python tools/blender/export_skin.py -- <out_dir> [fbx|gltf|both]

Exports every mesh, armature and socket that isn't in a *_DoNotExport collection, in rest pose,
with no baked animation. The .blend itself is never saved by this script.

Settings below were chosen by the character-framework spike against Studio's 3D Importer
(docs/spikes/character-framework.md). Don't change them without re-running the importer test.
"""

import os
import sys

import bmesh
import bpy

SOCKET_MARKER_SIZE = 0.05  # studs; the importer turns a mesh named "<Socket>_Att" into an Attachment


def args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    out_dir = argv[0] if argv else os.path.join(os.getcwd(), "art", "export")
    which = argv[1] if len(argv) > 1 else "fbx"
    return out_dir, which


def sockets_to_markers():
    """Spike finding: the 3D Importer drops empties (FBX and glTF). For FBX it converts a MESH
    named "<Socket>_Att" into an Attachment named "<Socket>" (placed in the imported RootPart at
    the right position). So each socket empty becomes a tiny unskinned marker mesh on export."""
    for empty in [o for o in bpy.data.objects if o.type == "EMPTY"]:
        name = empty.name[:-4] if empty.name.endswith("_Att") else empty.name
        mesh = bpy.data.meshes.new(name + "_AttMesh")
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=SOCKET_MARKER_SIZE)
        bm.to_mesh(mesh)
        bm.free()
        marker = bpy.data.objects.new(name + "_Att", mesh)
        bpy.context.scene.collection.objects.link(marker)
        marker.matrix_world = empty.matrix_world.copy()
        bpy.data.objects.remove(empty, do_unlink=True)


def select_exportable():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.data.objects:
        hidden = any(c.name.endswith("_DoNotExport") for c in obj.users_collection)
        if not hidden and obj.type in {"MESH", "ARMATURE", "EMPTY"}:
            obj.select_set(True)
    for obj in bpy.data.objects:
        if obj.type == "ARMATURE":
            for bone in obj.pose.bones:
                bone.location = (0, 0, 0)
                bone.rotation_quaternion = (1, 0, 0, 0)
                bone.rotation_euler = (0, 0, 0)
                bone.scale = (1, 1, 1)


def export_fbx(path):
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        object_types={"ARMATURE", "MESH", "EMPTY"},
        # Spike finding: Blender writes FBX in centimetres and the importer (Scale Unit "Stud",
        # factor 1) reads the raw numbers, so 1 BU arrived as 100 studs. Scaling by 0.01 with unit
        # scale applied gave File Dimensions 4.10 x 7.72 x 3.38 = the Blender size. Turning
        # apply_unit_scale off did NOT fix it.
        global_scale=0.01,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        axis_forward="-Z",
        axis_up="Y",
        use_mesh_modifiers=False,
        mesh_smooth_type="FACE",
        use_armature_deform_only=False,
        add_leaf_bones=False,
        primary_bone_axis="Y",
        secondary_bone_axis="X",
        armature_nodetype="NULL",
        bake_anim=False,
        path_mode="AUTO",
    )


def export_gltf(path):
    # Comparison only. Correct scale with these defaults, but sockets are lost and meshes are
    # split per material on import.
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_animations=False,
        export_morph=False,
    )


def main():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b, never in a live Blender session")
    out_dir, which = args()
    os.makedirs(out_dir, exist_ok=True)
    stem = os.path.splitext(os.path.basename(bpy.data.filepath))[0]
    sockets_to_markers()
    select_exportable()
    if which in ("fbx", "both"):
        path = os.path.join(out_dir, stem + ".fbx")
        export_fbx(path)
        print("exported", path)
    if which in ("gltf", "both"):
        path = os.path.join(out_dir, stem + ".glb")
        export_gltf(path)
        print("exported", path)


if __name__ == "__main__":
    main()
