"""Exports a skin .blend as FBX and/or glTF for Roblox import.

Run in a separate background Blender:
  blender -b --factory-startup <file.blend> --python tools/blender/export_skin.py -- <out_dir> [fbx|gltf|both]

Exports every mesh, armature and empty that isn't in a *_DoNotExport collection. Rest pose only:
no animation is baked. The settings here are the candidates the spike measures; the chosen ones
are recorded in docs/art/rig-contract.md.
"""

import os
import sys

import bpy


def args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    out_dir = argv[0] if argv else os.path.join(os.getcwd(), "art", "export")
    which = argv[1] if len(argv) > 1 else "both"
    return out_dir, which


def select_exportable():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.data.objects:
        hidden = any(c.name.endswith("_DoNotExport") for c in obj.users_collection)
        if not hidden and obj.type in {"MESH", "ARMATURE", "EMPTY"}:
            obj.select_set(True)
    # Rest pose for export.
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
        global_scale=1.0,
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
    out_dir, which = args()
    os.makedirs(out_dir, exist_ok=True)
    stem = os.path.splitext(os.path.basename(bpy.data.filepath))[0]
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
