"""SPOOKSIDE skin validator, Blender pre-export stage.

Run in a separate background Blender:
  blender -b --factory-startup <skin.blend> --python tools/blender/validate_skin.py [-- --json <out.json>]

Prints one line per finding: "FAIL <code> <detail>" or "WARN <code> <detail>", then a summary
line "RESULT PASS" or "RESULT FAIL". Exit code 1 on FAIL (so CI or batch scripts can gate on it).

Numeric limits below marked HYPOTHESIS are spike starting values (docs/art/rig-contract.md,
section 10). They are not locked budgets.
"""

import json
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spooky_rig  # noqa: E402

JOINT_TOLERANCE = 0.02  # studs: contract bone heads must match the measured joints
HEIGHT_TOLERANCE = 0.01  # fraction: armature height vs the reference rig
MAX_INFLUENCES = 4  # Roblox skinning (spike assumption, confirm with the importer)
WEIGHT_SUM_TOLERANCE = 0.01
MAX_X_DEPTH = 3

# HYPOTHESIS budgets (provisional, Studio/Blender evidence only, not device-proven).
MAX_TRIANGLES = 8000  # base skin plus its own accessories
MAX_MATERIALS = 3
MAX_TEXTURE_SIZE = 1024
ENVELOPE_HEIGHT_FACTOR = 1.5  # soft envelope, x H, above the ground
ENVELOPE_WIDTH_FACTOR = 1.6  # soft envelope, x W
FORWARD_REACH_FACTOR = 0.3  # x W past the front of the hull
# Minimum silhouette width, x the body's collision width (LowerTorso). Spike finding: measuring
# this against W (the arm span) would wrongly fail armless silhouettes such as a Ghost sheet.
MIN_BODY_WIDTH_FACTOR = 0.9
GROUND_TOLERANCE = 0.25  # studs below the ground

# Carry clearance: no skin geometry may come within (pumpkin radius + margin) of the universal
# carry point. CANDIDATE transform measured in the spike (docs/spikes/character-framework.md).
CARRY_POINT_ROOT = (0.0, 5.5, -1.5)  # Roblox root space: up 5.5, forward 1.5
PUMPKIN_RADIUS = 1.25
CARRY_MARGIN = 0.5

REQUIRED_SOCKETS = [
    "HatAttachment",
    "FaceFrontAttachment",
    "BodyBackAttachment",
    "SS_TrailTop",
    "SS_TrailBottom",
    "SS_VFX_Cast",
    "SS_VFX_Core",
]
GAMEPLAY_SOCKETS = {"SS_Carry", "SS_Nameplate", "SS_Telegraph", "SS_Beacon"}


class Report:
    def __init__(self):
        self.items = []

    def fail(self, code, detail):
        self.items.append(("FAIL", code, detail))

    def warn(self, code, detail):
        self.items.append(("WARN", code, detail))

    @property
    def passed(self):
        return not any(level == "FAIL" for level, _, _ in self.items)


def socket_base(name):
    # Importer handling of socket names is unproven; accept "<Socket>" and "<Socket>_Att".
    return name[:-4] if name.endswith("_Att") else name


def check_armature(rig, report):
    armatures = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if len(armatures) != 1:
        report.fail("ARMATURE_COUNT", f"expected 1 armature, found {len(armatures)}")
        return None
    armature = armatures[0]
    if any(abs(s - 1) > 1e-4 for s in armature.scale) or any(abs(r) > 1e-4 for r in armature.rotation_euler):
        report.fail("ARMATURE_TRANSFORM", f"armature transforms not applied (scale {tuple(armature.scale)})")
    bones = armature.data.bones
    expected = spooky_rig.joint_points(rig)
    parents = spooky_rig.parent_of(rig)
    for name in spooky_rig.CONTRACT_BONES:
        bone = bones.get(name)
        if bone is None:
            report.fail("BONE_MISSING", name)
            continue
        want_parent = parents.get(name)
        got_parent = bone.parent.name if bone.parent else None
        if want_parent != got_parent:
            report.fail("BONE_PARENT", f"{name}: parent {got_parent}, expected {want_parent}")
        head = armature.matrix_world @ bone.head_local
        goal = spooky_rig.to_blender(rig, expected[name])
        if (head - goal).length > JOINT_TOLERANCE:
            report.fail("BONE_POSITION", f"{name}: head off by {(head - goal).length:.3f} studs")
    for bone in bones:
        if bone.name in spooky_rig.CONTRACT_BONES:
            continue
        if not bone.name.startswith("X_"):
            report.fail("BONE_UNKNOWN", f"{bone.name} is neither a contract bone nor an X_ cosmetic bone")
            continue
        depth, cursor = 0, bone
        while cursor and cursor.name.startswith("X_"):
            depth += 1
            cursor = cursor.parent
        if cursor is None or cursor.name not in spooky_rig.CONTRACT_BONES:
            report.fail("XBONE_PARENT", f"{bone.name} must hang under a contract bone")
        if depth > MAX_X_DEPTH:
            report.fail("XBONE_DEPTH", f"{bone.name} chain depth {depth} > {MAX_X_DEPTH}")
    head_bone = bones.get("Head")
    if head_bone:
        height = (armature.matrix_world @ head_bone.tail_local).z
        want = rig["hull"]["heightH"]
        if abs(height - want) / want > HEIGHT_TOLERANCE:
            report.fail("SCALE", f"rig height {height:.3f}, expected {want:.3f} (1 Blender unit = 1 stud)")
    return armature


def inside_out_islands(mesh):
    """Counts closed islands of `mesh` whose faces point inward, and open islands skipped.

    A closed (manifold) island with outward normals encloses a positive signed volume (sum of
    v0 . (v1 x v2) over its triangles); an inside-out island encloses a negative one. Open islands
    (cards, slits without backs) have no inside, so they are counted but not judged. Added after
    the Skeleton import exposed 17 inside-out body islands that the validator passed.
    """
    bm = bmesh.new()
    bm.from_mesh(mesh)
    seen = set()
    inside_out = 0
    open_islands = 0
    for start in bm.faces:
        if start.index in seen:
            continue
        seen.add(start.index)
        stack = [start]
        island = []
        while stack:
            face = stack.pop()
            island.append(face)
            for edge in face.edges:
                for other in edge.link_faces:
                    if other.index not in seen:
                        seen.add(other.index)
                        stack.append(other)
        if not all(edge.is_manifold for face in island for edge in face.edges):
            open_islands += 1
            continue
        volume = 0.0
        for face in island:
            corners = [vert.co for vert in face.verts]
            for i in range(1, len(corners) - 1):
                volume += corners[0].dot(corners[i].cross(corners[i + 1]))
        if volume < 0:
            inside_out += 1
    bm.free()
    return inside_out, open_islands


def check_meshes(rig, armature, report):
    bone_names = {b.name for b in armature.data.bones} if armature else set()
    triangles = 0
    materials = set()
    low = Vector((1e9, 1e9, 1e9))
    high = Vector((-1e9, -1e9, -1e9))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        report.fail("NO_MESH", "skin has no mesh objects")
    for obj in meshes:
        if not obj.name.startswith("SS_"):
            report.warn("NAMING", f"mesh object {obj.name} should be SS_<Monster>_<Skin>_<Region>")
        if any(abs(s - 1) > 1e-4 for s in obj.scale) or any(abs(r) > 1e-4 for r in obj.rotation_euler):
            report.fail("MESH_TRANSFORM", f"{obj.name}: transforms not applied")
        modifier = next((m for m in obj.modifiers if m.type == "ARMATURE"), None)
        if modifier is None or modifier.object is not armature:
            report.fail("MESH_UNSKINNED", f"{obj.name}: no Armature modifier bound to the skin armature")
        groups = {g.index: g.name for g in obj.vertex_groups}
        for name in groups.values():
            if name not in bone_names:
                report.fail("WEIGHT_UNKNOWN_BONE", f"{obj.name}: vertex group {name} has no bone")
        unweighted = over = unnormalized = 0
        for vert in obj.data.vertices:
            weights = [g.weight for g in vert.groups if groups.get(g.group) in bone_names and g.weight > 1e-4]
            if not weights:
                unweighted += 1
            if len(weights) > MAX_INFLUENCES:
                over += 1
            if weights and abs(sum(weights) - 1) > WEIGHT_SUM_TOLERANCE:
                unnormalized += 1
            world = obj.matrix_world @ vert.co
            low = Vector((min(low.x, world.x), min(low.y, world.y), min(low.z, world.z)))
            high = Vector((max(high.x, world.x), max(high.y, world.y), max(high.z, world.z)))
        if unweighted:
            report.fail("WEIGHTS_MISSING", f"{obj.name}: {unweighted} unweighted vertices")
        if over:
            report.fail("WEIGHTS_INFLUENCES", f"{obj.name}: {over} vertices with > {MAX_INFLUENCES} influences")
        if unnormalized:
            report.fail("WEIGHTS_NORMALIZED", f"{obj.name}: {unnormalized} vertices whose weights don't sum to 1")
        inside_out, _open = inside_out_islands(obj.data)
        if inside_out:
            report.fail("NORMALS_INSIDE_OUT", f"{obj.name}: {inside_out} closed island(s) face inward")
        obj.data.calc_loop_triangles()
        triangles += len(obj.data.loop_triangles)
        for slot in obj.material_slots:
            if slot.material:
                materials.add(slot.material.name)
                if not slot.material.name.startswith("M_"):
                    report.warn("NAMING", f"material {slot.material.name} should be M_<Monster>_<Skin>_<Use>")
    if triangles > MAX_TRIANGLES:
        report.fail("BUDGET_TRIANGLES", f"{triangles} triangles > {MAX_TRIANGLES} (hypothesis)")
    if len(materials) > MAX_MATERIALS:
        report.fail("BUDGET_MATERIALS", f"{len(materials)} materials > {MAX_MATERIALS} (hypothesis)")
    for image in bpy.data.images:
        if image.size[0] > MAX_TEXTURE_SIZE or image.size[1] > MAX_TEXTURE_SIZE:
            report.fail("BUDGET_TEXTURE", f"{image.name}: {image.size[0]}x{image.size[1]} > {MAX_TEXTURE_SIZE}")
    if meshes:
        hull = rig["hull"]
        height_limit = ENVELOPE_HEIGHT_FACTOR * hull["heightH"]
        width_limit = ENVELOPE_WIDTH_FACTOR * hull["widthW_acrossArms"]
        front = -hull["bodyBoundsInRoot"]["max"][2]  # Roblox -Z front -> Blender -Y
        reach_limit = front - FORWARD_REACH_FACTOR * hull["widthW_acrossArms"]
        if high.z > height_limit:
            report.fail("BOUNDS_HEIGHT", f"top {high.z:.2f} > {height_limit:.2f} (1.5 x H)")
        if high.x - low.x > width_limit:
            report.fail("BOUNDS_WIDTH", f"width {high.x - low.x:.2f} > {width_limit:.2f} (1.6 x W)")
        body_width = rig["parts"]["LowerTorso"]["size"][0]
        if high.x - low.x < MIN_BODY_WIDTH_FACTOR * body_width:
            report.fail(
                "BOUNDS_TOO_THIN",
                f"width {high.x - low.x:.2f} < {MIN_BODY_WIDTH_FACTOR} x body width {body_width:.2f}",
            )
        if low.y < reach_limit:
            report.fail("BOUNDS_REACH", f"front {low.y:.2f} past {reach_limit:.2f} (0.3 x W beyond the hull)")
        if low.z < -GROUND_TOLERANCE:
            report.fail("BOUNDS_GROUND", f"lowest point {low.z:.2f} is below the ground")
    return triangles, len(materials), low, high


def check_carry_clearance(rig, report):
    from mathutils.bvhtree import BVHTree

    point = spooky_rig.to_blender(rig, CARRY_POINT_ROOT)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    closest = 1e9
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        tree = BVHTree.FromObject(obj, depsgraph)
        local = obj.matrix_world.inverted() @ point
        hit = tree.find_nearest(local)
        if hit and hit[0] is not None:
            closest = min(closest, ((obj.matrix_world @ hit[0]) - point).length)
    gap = closest - PUMPKIN_RADIUS
    if gap < CARRY_MARGIN:
        report.fail("CARRY_CLEARANCE", f"gap {gap:.2f} < {CARRY_MARGIN} at carry point {CARRY_POINT_ROOT}")
    return gap


def check_sockets(report):
    empties = {socket_base(o.name): o for o in bpy.data.objects if o.type == "EMPTY"}
    for name in REQUIRED_SOCKETS:
        if name not in empties:
            report.fail("SOCKET_MISSING", name)
    for name in empties:
        if name in GAMEPLAY_SOCKETS:
            report.fail("SOCKET_GAMEPLAY", f"{name} is a gameplay socket; skins can't define it")


def check_forbidden(report):
    for text in bpy.data.texts:
        report.warn("EMBEDDED_TEXT", f"text block {text.name} (scripts never ship in a skin)")


def main():
    rig = spooky_rig.load_rig()
    report = Report()
    armature = check_armature(rig, report)
    triangles, materials, low, high = check_meshes(rig, armature, report)
    carry_gap = check_carry_clearance(rig, report)
    check_sockets(report)
    check_forbidden(report)
    name = os.path.basename(bpy.data.filepath)
    for level, code, detail in report.items:
        print(f"{level} {code} {detail}")
    print(
        f"STATS {name} triangles={triangles} materials={materials} carryGap={carry_gap:.2f} "
        f"bounds=({low.x:.2f},{low.y:.2f},{low.z:.2f})..({high.x:.2f},{high.y:.2f},{high.z:.2f})"
    )
    print("RESULT " + ("PASS" if report.passed else "FAIL") + f" {name}")
    if "--json" in sys.argv:
        out = sys.argv[sys.argv.index("--json") + 1]
        with open(out, "w", encoding="utf-8") as handle:
            json.dump({"file": name, "passed": report.passed, "items": report.items, "triangles": triangles}, handle, indent=2)
    if not report.passed:
        sys.exit(1)


if __name__ == "__main__":
    main()
