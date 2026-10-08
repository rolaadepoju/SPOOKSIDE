"""Builds the character-framework spike's deliberately ugly placeholder assets.

Run in a separate background Blender only:
  blender -b --factory-startup --python tools/blender/build_spike_placeholders.py

Outputs (art/blender/spike/):
  SS_Placeholder_A.blend  opaque test skin: rigid SEG_ boxes for head, forearms, hands, legs and
                          feet; one skinned region (torso + shoulders + upper arms) blended across
                          LowerTorso, UpperTorso and both upper arms; a tall hat rigid on Head;
                          a tail on the optional X_Tail_01 cosmetic bone; socket empties.
  SS_Placeholder_B.blend  ghost-style test skin: one translucent skinned sheet from the head down
                          to just above the ground, no leg geometry, rigid face boxes.
  SS_ScaleProbe.blend     a 1-stud cube and a 5-stud pole for the scale round-trip.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spooky_rig  # noqa: E402

OUT_DIR = os.path.join(spooky_rig.REPO, "art", "blender", "spike")
TEMPLATE = os.path.join(spooky_rig.REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")


def require_background():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b, never in a live Blender session")


def open_template():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    # Reference boxes stay in the template only.
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    return bpy.data.objects["SS_Rig"]


def material(name, rgba, alpha=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else mat.blend_method
    return mat


def bone_world(armature, name):
    bone = armature.data.bones[name]
    return armature.matrix_world @ bone.head_local, armature.matrix_world @ bone.tail_local


def add_bone(armature, name, parent, head, tail):
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    bone = armature.data.edit_bones.new(name)
    bone.head = head
    bone.tail = tail
    bone.parent = armature.data.edit_bones[parent]
    bone.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")


def new_mesh_object(name, collection=None):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj


def box(bm, center, size):
    geom = bmesh.ops.create_cube(bm, size=1.0)
    for vert in geom["verts"]:
        vert.co = Vector(
            (center[0] + vert.co.x * size[0], center[1] + vert.co.y * size[1], center[2] + vert.co.z * size[2])
        )
    return geom["verts"]


def subdivided_box(bm, center, size, cuts):
    verts = box(bm, center, size)
    edges = list({e for v in verts for e in v.link_edges})
    bmesh.ops.subdivide_edges(bm, edges=edges, cuts=cuts, use_grid_fill=True)


def skin_to(obj, armature):
    obj.parent = armature
    modifier = obj.modifiers.new("Armature", "ARMATURE")
    modifier.object = armature


def rigid_weights(obj, bone):
    group = obj.vertex_groups.new(name=bone)
    group.add([v.index for v in obj.data.vertices], 1.0, "REPLACE")


def segment_distance(point, head, tail):
    axis = tail - head
    length_sq = axis.length_squared
    t = 0.0 if length_sq == 0 else max(0.0, min(1.0, (point - head).dot(axis) / length_sq))
    return (point - (head + axis * t)).length


def blended_weights(obj, armature, bones, falloff=2.5, max_influences=4):
    groups = {name: obj.vertex_groups.new(name=name) for name in bones}
    segments = {name: bone_world(armature, name) for name in bones}
    for vert in obj.data.vertices:
        world = obj.matrix_world @ vert.co
        raw = []
        for name, (head, tail) in segments.items():
            distance = segment_distance(world, head, tail)
            raw.append((1.0 / max(distance, 0.05) ** falloff, name))
        raw.sort(reverse=True)
        raw = raw[:max_influences]
        # Drop negligible influences FIRST, then normalize (the spike validator caught the
        # reverse order leaving weight sums below 1).
        total = sum(weight for weight, _ in raw)
        kept = [(weight, name) for weight, name in raw if weight / total > 0.01]
        kept_total = sum(weight for weight, _ in kept)
        for weight, name in kept:
            groups[name].add([vert.index], weight / kept_total, "REPLACE")


def socket(name, armature, bone, offset):
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_type = "ARROWS"
    empty.empty_display_size = 0.3
    bpy.context.scene.collection.objects.link(empty)
    empty.parent = armature
    empty.parent_type = "BONE"
    empty.parent_bone = bone
    head, tail = bone_world(armature, bone)
    # Bone-parented objects are placed relative to the bone tail.
    empty.matrix_world.translation = head + Vector(offset)
    return empty


def standard_sockets(armature, skip=()):
    """The cosmetic socket set every skin carries (empties named exactly like the socket)."""
    sockets = {
        "HatAttachment": ("Head", (0, 0, 0.6)),
        "FaceFrontAttachment": ("Head", (0, -0.6, 0)),
        "BodyBackAttachment": ("UpperTorso", (0, 0.55, 0.6)),
        "SS_TrailTop": ("UpperTorso", (0, 0.55, 1.2)),
        "SS_TrailBottom": ("LowerTorso", (0, 0.55, 0.0)),
        "SS_VFX_Cast": ("RightHand", (0, -0.25, -0.2)),
        "SS_VFX_Core": ("UpperTorso", (0, 0, 0.85)),
    }
    for name, (bone, offset) in sockets.items():
        if name not in skip:
            socket(name, armature, bone, offset)


def finish(path):
    bpy.ops.wm.save_as_mainfile(filepath=path)
    print("saved", path)


def build_a():
    armature = open_template()
    armature.name = "SS_Placeholder_A_Rig"
    # Optional cosmetic bone: tail hanging back (+Y is behind the character) from LowerTorso.
    lower_head, _ = bone_world(armature, "LowerTorso")
    tail_head = lower_head + Vector((0, 0.45, 0.05))
    add_bone(armature, "X_Tail_01", "LowerTorso", tail_head, tail_head + Vector((0, 1.6, -0.7)))

    purple = material("M_Placeholder_A_Body", (0.43, 0.27, 0.63, 1))
    yellow = material("M_Placeholder_A_Head", (0.78, 0.74, 0.47, 1))
    black = material("M_Placeholder_A_Hat", (0.05, 0.03, 0.08, 1))
    rig = spooky_rig.load_rig()

    # Skinned region: torso + shoulders + upper arms, blended across four bones.
    body = new_mesh_object("SS_Placeholder_A_Body")
    bm = bmesh.new()
    upper = spooky_rig.to_blender(rig, rig["parts"]["UpperTorso"]["posInRoot"])
    lower = spooky_rig.to_blender(rig, rig["parts"]["LowerTorso"]["posInRoot"])
    subdivided_box(bm, upper, (2.3, 1.3, 1.9), 4)
    subdivided_box(bm, lower, (2.2, 1.25, 0.6), 2)
    for side in ("Left", "Right"):
        arm = spooky_rig.to_blender(rig, rig["parts"][side + "UpperArm"]["posInRoot"])
        subdivided_box(bm, arm, (1.15, 1.15, 1.5), 3)
    bm.to_mesh(body.data)
    bm.free()
    body.data.materials.append(purple)
    skin_to(body, armature)
    blended_weights(body, armature, ["LowerTorso", "UpperTorso", "LeftUpperArm", "RightUpperArm"])

    # Rigid segments (100% one bone each).
    segments = new_mesh_object("SS_Placeholder_A_Segments")
    bm = bmesh.new()
    rigid_parts = [
        "Head",
        "LeftLowerArm",
        "LeftHand",
        "RightLowerArm",
        "RightHand",
        "LeftUpperLeg",
        "LeftLowerLeg",
        "LeftFoot",
        "RightUpperLeg",
        "RightLowerLeg",
        "RightFoot",
    ]
    owner = {}
    for name in rigid_parts:
        part = rig["parts"][name]
        center = spooky_rig.to_blender(rig, part["posInRoot"])
        size = part["size"]
        grow = 1.35 if name == "Head" else 1.15
        before = len(bm.verts)
        box(bm, center, (size[0] * grow, size[2] * grow, size[1] * (1.25 if name == "Head" else 1.05)))
        bm.verts.ensure_lookup_table()
        for index in range(before, len(bm.verts)):
            owner[index] = name
    bm.to_mesh(segments.data)
    bm.free()
    segments.data.materials.append(purple)
    segments.data.materials.append(yellow)
    for poly in segments.data.polygons:
        if owner[poly.vertices[0]] == "Head":
            poly.material_index = 1
    skin_to(segments, armature)
    groups = {name: segments.vertex_groups.new(name=name) for name in rigid_parts}
    for index, name in owner.items():
        groups[name].add([index], 1.0, "REPLACE")

    # Tall hat, rigid on Head: brim + crown. This is the carry-clearance probe.
    hat = new_mesh_object("SS_Placeholder_A_Hat")
    bm = bmesh.new()
    head_top = spooky_rig.to_blender(rig, [0, rig["hull"]["headTopAboveRoot"], 0])
    bmesh.ops.create_cone(
        bm, cap_ends=True, segments=16, radius1=1.3, radius2=1.3, depth=0.15,
        matrix=__import__("mathutils").Matrix.Translation(head_top + Vector((0, 0, 0.05))),
    )
    bmesh.ops.create_cone(
        bm, cap_ends=True, segments=12, radius1=0.5, radius2=0.05, depth=2.2,
        matrix=__import__("mathutils").Matrix.Translation(head_top + Vector((0, 0.1, 1.15))),
    )
    bm.to_mesh(hat.data)
    bm.free()
    hat.data.materials.append(black)
    skin_to(hat, armature)
    rigid_weights(hat, "Head")

    # Tail mesh on the optional cosmetic bone (base blended into LowerTorso).
    tail = new_mesh_object("SS_Placeholder_A_Tail")
    bm = bmesh.new()
    t_head, t_tail = bone_world(armature, "X_Tail_01")
    direction = (t_tail - t_head)
    rotation = Vector((0, 0, 1)).rotation_difference(direction.normalized()).to_matrix().to_4x4()
    matrix = __import__("mathutils").Matrix.Translation((t_head + t_tail) / 2) @ rotation
    bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.25, radius2=0.08, depth=direction.length, matrix=matrix)
    bm.to_mesh(tail.data)
    bm.free()
    tail.data.materials.append(purple)
    skin_to(tail, armature)
    rigid_weights(tail, "X_Tail_01")

    # Cosmetic sockets as named empties (how the importer treats them is still unproven).
    standard_sockets(armature)
    finish(os.path.join(OUT_DIR, "SS_Placeholder_A.blend"))


def build_b():
    armature = open_template()
    armature.name = "SS_Placeholder_B_Rig"
    rig = spooky_rig.load_rig()
    ghost = material("M_Placeholder_B_Sheet", (0.92, 0.96, 1.0, 1), alpha=0.6)
    face = material("M_Placeholder_B_Face", (0.02, 0.02, 0.03, 1))

    # Sheet: a lathed teardrop from the head top down to 0.4 studs above the ground. No legs.
    sheet = new_mesh_object("SS_Placeholder_B_Sheet")
    bm = bmesh.new()
    head_top = rig["hull"]["rootAboveGround"] + rig["hull"]["headTopAboveRoot"]
    profile = [  # (height above ground, radius)
        (head_top + 0.15, 0.05),
        (head_top - 0.2, 0.75),
        (head_top - 0.9, 0.95),
        (3.6, 1.05),
        (2.6, 1.15),
        (1.6, 1.25),
        (0.9, 1.3),
        (0.4, 1.2),
    ]
    rings = []
    segments = 20
    for height, radius in profile:
        ring = []
        for i in range(segments):
            angle = 2 * math.pi * i / segments
            ring.append(bm.verts.new((math.cos(angle) * radius, math.sin(angle) * radius * 0.7, height)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.to_mesh(sheet.data)
    bm.free()
    sheet.data.materials.append(ghost)
    skin_to(sheet, armature)
    blended_weights(
        sheet, armature, ["Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg"], falloff=3.0
    )

    eyes = new_mesh_object("SS_Placeholder_B_Face")
    bm = bmesh.new()
    face_center = spooky_rig.to_blender(rig, rig["parts"]["Head"]["posInRoot"])
    for side in (-1, 1):
        box(bm, face_center + Vector((0.28 * side, -0.72, 0.1)), (0.22, 0.08, 0.32))
    bm.to_mesh(eyes.data)
    bm.free()
    eyes.data.materials.append(face)
    skin_to(eyes, armature)
    rigid_weights(eyes, "Head")
    standard_sockets(armature)
    finish(os.path.join(OUT_DIR, "SS_Placeholder_B.blend"))


def build_scale_probe():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    cube = new_mesh_object("SS_Probe_Cube1")
    bm = bmesh.new()
    box(bm, (0, 0, 0.5), (1, 1, 1))
    bm.to_mesh(cube.data)
    bm.free()
    pole = new_mesh_object("SS_Probe_Pole5")
    bm = bmesh.new()
    # 5 studs tall (Z), 0.5 wide, with a 1-stud "nose" block on its -Y (front) side at the top.
    box(bm, (3, 0, 2.5), (0.5, 0.5, 5))
    box(bm, (3, -0.5, 4.75), (0.3, 0.6, 0.3))
    bm.to_mesh(pole.data)
    bm.free()
    finish(os.path.join(OUT_DIR, "SS_ScaleProbe.blend"))


def main():
    require_background()
    os.makedirs(OUT_DIR, exist_ok=True)
    build_a()
    build_b()
    build_scale_probe()


if __name__ == "__main__":
    main()
