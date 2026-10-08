"""Builds art/blender/rig/SS_Rig_Reference.blend from art/rig/rig_reference.json.

Run in a separate background Blender, never in an artist's live session:
  blender -b --factory-startup --python tools/blender/build_reference_template.py

The template holds:
  - SS_Rig: the contract armature. One bone per gameplay part, named exactly like the part,
    head at the joint that drives that part, hierarchy taken from the measured rig.
  - SS_Ref_<Part>: a box per gameplay part at its measured size (reference only, not exported).
  - SS_Ref_Hull: the measured body bounds, for envelope checks.
"""

import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spooky_rig  # noqa: E402

OUT = os.path.join(spooky_rig.REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")


def reset_scene():
    # Only safe in a background process: it clears the open file. It never resets preferences
    # or add-ons (read_factory_settings would, and in a live session that unloads the MCP).
    if not bpy.app.background:
        raise RuntimeError("run this script with blender -b, not in a live Blender session")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    for block in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
        for item in list(block):
            block.remove(item)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    return scene


def ref_collection(name):
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    return collection


def build_armature(rig):
    heads = spooky_rig.joint_points(rig)
    parents = spooky_rig.parent_of(rig)
    children = rig["hierarchy"]

    data = bpy.data.armatures.new("SS_Rig")
    armature = bpy.data.objects.new("SS_Rig", data)
    bpy.context.scene.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for name in spooky_rig.CONTRACT_BONES:
        bone = data.edit_bones.new(name)
        head = heads[name]
        kids = children.get(name, [])
        if len(kids) == 1:
            tail = heads[kids[0]]
        elif name == "LowerTorso":
            tail = heads["UpperTorso"]
        elif name == "UpperTorso":
            tail = heads["Head"]
        else:
            tail = spooky_rig.leaf_tail(rig, name, head)
        bone.head = spooky_rig.to_blender(rig, head)
        bone.tail = spooky_rig.to_blender(rig, tail)
        if (bone.tail - bone.head).length < 1e-3:
            bone.tail = bone.head + (bone.tail - bone.head).normalized() * 0.1
        bone.roll = 0.0
    for name in spooky_rig.CONTRACT_BONES:
        parent = parents.get(name)
        if parent:
            data.edit_bones[name].parent = data.edit_bones[parent]
            data.edit_bones[name].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    armature["spooky_contract"] = "SS_GameplayRig"
    armature["spooky_rig_json"] = "art/rig/rig_reference.json"
    data.display_type = "STICK"
    armature.show_in_front = True
    return armature


def build_reference_boxes(rig):
    collection = ref_collection("SS_Reference_DoNotExport")
    for name, part in rig["parts"].items():
        size = part["size"]
        center = spooky_rig.to_blender(rig, part["posInRoot"])
        mesh = bpy.data.meshes.new("SS_Ref_" + name)
        obj = bpy.data.objects.new("SS_Ref_" + name, mesh)
        collection.objects.link(obj)
        import bmesh

        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        # Roblox size (X, Y, Z) maps to Blender (X, Z, Y).
        for vert in bm.verts:
            vert.co.x *= size[0]
            vert.co.y *= size[2]
            vert.co.z *= size[1]
        bm.to_mesh(mesh)
        bm.free()
        obj.location = center
        obj.display_type = "WIRE"
        obj.hide_render = True
    bounds = rig["hull"]["bodyBoundsInRoot"]
    low = spooky_rig.to_blender(rig, bounds["min"])
    high = spooky_rig.to_blender(rig, bounds["max"])
    mesh = bpy.data.meshes.new("SS_Ref_Hull")
    obj = bpy.data.objects.new("SS_Ref_Hull", mesh)
    collection.objects.link(obj)
    import bmesh

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    extent = [abs(high[i] - low[i]) for i in range(3)]
    for vert in bm.verts:
        vert.co.x *= extent[0]
        vert.co.y *= extent[1]
        vert.co.z *= extent[2]
    bm.to_mesh(mesh)
    bm.free()
    obj.location = [(high[i] + low[i]) / 2 for i in range(3)]
    obj.display_type = "WIRE"
    obj.hide_render = True
    return collection


def main():
    rig = spooky_rig.load_rig()
    reset_scene()
    build_armature(rig)
    build_reference_boxes(rig)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("saved", OUT)


if __name__ == "__main__":
    main()
