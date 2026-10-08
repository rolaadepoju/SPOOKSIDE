"""Builds deliberately broken copies of SS_Placeholder_A for validator rejection tests.

Run in a separate background Blender:
  blender -b --factory-startup --python tools/blender/build_validator_fixtures.py

Each fixture in art/blender/spike/fixtures/ is named F<NN>_<problem>.blend and must be
rejected by tools/blender/validate_skin.py with the code listed in EXPECTED below.
"""

import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spooky_rig  # noqa: E402

SOURCE = os.path.join(spooky_rig.REPO, "art", "blender", "spike", "SS_Placeholder_A.blend")
OUT = os.path.join(spooky_rig.REPO, "art", "blender", "spike", "fixtures")

EXPECTED = {
    "F01_bad_bone_name": "BONE_MISSING",
    "F02_missing_socket": "SOCKET_MISSING",
    "F03_gameplay_socket": "SOCKET_GAMEPLAY",
    "F04_oversized": "BOUNDS_HEIGHT",
    "F05_too_many_triangles": "BUDGET_TRIANGLES",
    "F06_too_many_materials": "BUDGET_MATERIALS",
    "F07_wrong_scale": "SCALE",
    "F08_unapplied_transforms": "ARMATURE_TRANSFORM",
    "F09_unweighted_vertices": "WEIGHTS_MISSING",
    "F10_too_many_influences": "WEIGHTS_INFLUENCES",
    "F11_too_thin": "BOUNDS_TOO_THIN",
    "F12_unprefixed_extra_bone": "BONE_UNKNOWN",
    "F13_oversized_texture": "BUDGET_TEXTURE",
    "F14_hat_in_carry_volume": "CARRY_CLEARANCE",
}


def load():
    bpy.ops.wm.open_mainfile(filepath=SOURCE)
    armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    return armature, meshes


def save(name):
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, name + ".blend"))
    print("fixture", name)


def scale_geometry(meshes, factors):
    for obj in meshes:
        for vert in obj.data.vertices:
            vert.co.x *= factors[0]
            vert.co.y *= factors[1]
            vert.co.z *= factors[2]


def main():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b")
    os.makedirs(OUT, exist_ok=True)

    armature, _ = load()
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    armature.data.edit_bones["LeftUpperArm"].name = "L_UpperArm"
    bpy.ops.object.mode_set(mode="OBJECT")
    save("F01_bad_bone_name")

    load()
    bpy.data.objects.remove(bpy.data.objects["HatAttachment"], do_unlink=True)
    save("F02_missing_socket")

    load()
    empty = bpy.data.objects.new("SS_Carry", None)
    bpy.context.scene.collection.objects.link(empty)
    save("F03_gameplay_socket")

    _, meshes = load()
    scale_geometry(meshes, (1.8, 1.8, 1.8))
    save("F04_oversized")

    _, meshes = load()
    body = bpy.data.objects["SS_Placeholder_A_Body"]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=4, use_grid_fill=True)
    bm.to_mesh(body.data)
    bm.free()
    save("F05_too_many_triangles")

    load()
    segments = bpy.data.objects["SS_Placeholder_A_Segments"]
    for i in range(4):
        segments.data.materials.append(bpy.data.materials.new(f"M_Extra_{i}"))
    save("F06_too_many_materials")

    armature, meshes = load()
    for obj in [armature] + meshes:
        obj.scale = (100, 100, 100)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    save("F07_wrong_scale")

    armature, _ = load()
    armature.scale = (1.01, 1.01, 1.01)
    save("F08_unapplied_transforms")

    load()
    body = bpy.data.objects["SS_Placeholder_A_Body"]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    for i in range(3):
        bm.verts.new((0.1 * i, 0, 3.0))
    bm.to_mesh(body.data)
    bm.free()
    save("F09_unweighted_vertices")

    load()
    body = bpy.data.objects["SS_Placeholder_A_Body"]
    extra = ["Head", "LeftLowerArm", "RightLowerArm"]
    for name in extra:
        group = body.vertex_groups.get(name) or body.vertex_groups.new(name=name)
        group.add([v.index for v in body.data.vertices][:20], 0.1, "ADD")
    save("F10_too_many_influences")

    _, meshes = load()
    scale_geometry(meshes, (0.3, 1, 1))
    save("F11_too_thin")

    armature, _ = load()
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    bone = armature.data.edit_bones.new("Tail")
    bone.head = (0, 0.5, 2.2)
    bone.tail = (0, 1.5, 2.0)
    bone.parent = armature.data.edit_bones["LowerTorso"]
    bpy.ops.object.mode_set(mode="OBJECT")
    save("F12_unprefixed_extra_bone")

    load()
    image = bpy.data.images.new("T_Oversized", 2048, 2048)
    image.pack()
    # An image needs a user or Blender drops it on save: wire it into the body material.
    material = bpy.data.materials["M_Placeholder_A_Body"]
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    save("F13_oversized_texture")

    load()
    hat = bpy.data.objects["SS_Placeholder_A_Hat"]
    for vert in hat.data.vertices:
        if vert.co.z > 6.0:
            vert.co.z += 1.2  # stretch the crown up into the reserved carry volume
            vert.co.y -= 0.6  # and lean it forward
    save("F14_hat_in_carry_volume")

    with open(os.path.join(OUT, "EXPECTED.txt"), "w", encoding="utf-8", newline="\n") as handle:
        for name, code in EXPECTED.items():
            handle.write(f"{name} {code}\n")


if __name__ == "__main__":
    main()
