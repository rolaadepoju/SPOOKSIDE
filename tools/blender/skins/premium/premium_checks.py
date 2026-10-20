"""Accessory proofs for a premium skin (background Blender only; nothing is saved).

  blender -b --factory-startup art/blender/monsters/<m>/skins/SS_<M>_Skin_Premium.blend \
      --python tools/blender/skins/premium/premium_checks.py -- <Monster>

Prints ACC lines (triangles, materials, bones, max influences, weight sums), CROWN (accessory vs the HatAttachment
socket), EYES (accessory vs the eyes/face mesh) and CARRY lines: per pose, the gap between the carried pumpkin
(Blender (0,-1.5,8.69) + the root's translation, radius 1.25) and (a) the accessory alone and (b) every mesh. The pose set
is rest, a generic stress set (head turn/pitch, torso lean, arms up) and the monster's own pose module when it has one.
Rule: rest gap >= 0.5 (validator); the accessory must not be the nearest geometry in any pose.
"""

import importlib.util
import math
import os
import sys

import bpy
from mathutils import Euler, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
CARRY = Vector((0, -1.5, 8.69))
RADIUS = 1.25
POSEMODS = {
    "Werewolf": ("werewolf", "poses"),
    "Gargoyle": ("gargoyle", "gargoyle_poses"),
    "Mummy": ("mummy", "mummy_poses"),
    "Patchwork": ("patchwork", "patchwork_poses"),
    "Scarecrow": ("scarecrow", "scarecrow_poses"),
    "Slime": ("slime", "slime_poses"),
}
STRESS = {
    "stress_headturn": {"Head": (0, 0, 45)},
    "stress_headup": {"Head": (-35, 0, 0)},
    "stress_headdown": {"Head": (35, 0, 0)},
    "stress_lean_fwd": {"UpperTorso": (30, 0, 0), "Head": (-10, 0, 0)},
    "stress_lean_back": {"UpperTorso": (-25, 0, 0)},
    "stress_arms_up": {"LeftUpperArm": (0, 0, 150), "RightUpperArm": (0, 0, -150)},
    "stress_arms_fwd": {"LeftUpperArm": (-100, 0, 0), "RightUpperArm": (-100, 0, 0)},
}


def reset(arm):
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)


def apply_stress(arm, spec):
    reset(arm)
    for bone, (x, y, z) in spec.items():
        pb = arm.pose.bones.get(bone)
        if pb is None:
            continue
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = Euler((math.radians(x), math.radians(y), math.radians(z)), "XYZ")
    bpy.context.view_layer.update()


def min_gap(arm, meshes):
    root = arm.pose.bones["HumanoidRootPart"]
    carry = CARRY + (arm.matrix_world @ root.head - arm.matrix_world @ root.bone.head_local)
    best = 1e9
    dg = bpy.context.evaluated_depsgraph_get()
    for o in meshes:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        for v in me.vertices:
            d = (ev.matrix_world @ v.co - carry).length
            if d < best:
                best = d
        ev.to_mesh_clear()
    return best - RADIUS


def load_posemod(monster):
    if monster not in POSEMODS:
        return None
    folder, name = POSEMODS[monster]
    path = os.path.join(REPO, "tools", "blender", folder, name + ".py")
    sys.path.insert(0, os.path.dirname(path))
    spec = importlib.util.spec_from_file_location(f"pm_{name}", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def main():
    args = sys.argv[sys.argv.index("--") + 1 :]
    monster = args[0]
    acc = bpy.data.objects[args[1] if len(args) > 1 else f"SS_{monster}_Premium_Accessory"]  # pass skins name theirs
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm]
    body_meshes = [o for o in meshes if o is not acc]
    me = acc.data
    me.calc_loop_triangles()
    names = {g.index: g.name for g in acc.vertex_groups}
    max_inf, bad_sum = 0, 0
    used = set()
    for v in me.vertices:
        gs = [g for g in v.groups if g.weight > 1e-4]
        max_inf = max(max_inf, len(gs))
        used.update(names[g.group] for g in gs)
        if abs(sum(g.weight for g in gs) - 1.0) > 0.01:
            bad_sum += 1
    print(f"ACC triangles={len(me.loop_triangles)} verts={len(me.vertices)} materials={[m.name for m in me.materials]} "
          f"bones={sorted(used)} maxInfluences={max_inf} unnormalized={bad_sum}")
    tex = []
    for m in me.materials:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                tex.append(f"{n.image.name}:{n.image.size[0]}x{n.image.size[1]}")
    print("ACC textures", tex)
    # rest pose geometry checks
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            o.data.pose_position = "POSE"
    reset(arm)
    bpy.context.view_layer.update()
    pts = [acc.matrix_world @ v.co for v in me.vertices]
    hat = bpy.data.objects.get("HatAttachment")
    if hat is not None:
        hp = hat.matrix_world.translation
        dmin = min((p - hp).length for p in pts)
        print(f"CROWN HatAttachment=({hp.x:.2f},{hp.y:.2f},{hp.z:.2f}) accessory maxZ={max(p.z for p in pts):.2f} "
              f"minDistToSocket={dmin:.2f} {'OK' if dmin >= 0.6 else 'NEAR'}")
    eyes = [o for o in meshes if o is not acc and ("Eyes" in o.name or "Face" in o.name or "Glow" in o.name)]
    emin = 1e9
    for eo in eyes:
        ep = [eo.matrix_world @ v.co for v in eo.data.vertices]
        for p in pts:
            for q in ep:
                emin = min(emin, (p - q).length)
    print(f"EYES nearest accessory-to-eye-mesh distance={emin:.2f} ({', '.join(o.name for o in eyes)})")
    # carry
    rows = [("rest", None)]
    rows += [(k, ("stress", v)) for k, v in STRESS.items()]
    mod = None
    try:
        mod = load_posemod(monster)
    except Exception as exc:  # noqa: BLE001
        print("POSEMOD unavailable:", exc)
    if mod is not None:
        rows += [(f"own:{k}", ("own", k)) for k in mod.POSES.keys()]
    worst_acc, worst_all = 1e9, 1e9
    for label, kind in rows:
        try:
            if kind is None:
                reset(arm)
                bpy.context.view_layer.update()
            elif kind[0] == "stress":
                apply_stress(arm, kind[1])
            else:
                reset(arm)
                mod.apply(kind[1], arm)
                bpy.context.view_layer.update()
            ga = min_gap(arm, [acc])
            gb = min_gap(arm, body_meshes)
        except Exception as exc:  # noqa: BLE001
            print(f"CARRY {label:28s} ERROR {exc}")
            continue
        worst_acc, worst_all = min(worst_acc, ga), min(worst_all, min(ga, gb))
        tag = "OK" if ga >= 0.5 else "LOW" if ga > 0 else "OVERLAP"
        print(f"CARRY {label:28s} accessoryGap={ga:6.2f} bodyGap={gb:6.2f} {tag}")
    print(f"CARRYSUMMARY accessoryWorstGap={worst_acc:.2f} allMeshesWorstGap={worst_all:.2f}")


main()
