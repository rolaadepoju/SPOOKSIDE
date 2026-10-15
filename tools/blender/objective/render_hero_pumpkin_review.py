"""Review renders and the carry-clearance check for the v2 hero pumpkin against the four launch
monsters. Background Blender only; it APPENDS from the monster animation files into a fresh
factory scene and never saves anything (the monster sources are read-only here):

  blender -b --factory-startup --python tools/blender/objective/render_hero_pumpkin_review.py -- <mode>

  <mode> = werewolf | witch | ghost | skeleton   carried render + clearance over the carry loop
         = scale                                 the four monsters and the pumpkin at gameplay scale

The carry point is the gameplay one: Config.CARRY_OFFSET (0, 4.5, 0) from HumanoidRootPart
(src/shared/Gameplay/Config.luau); the carried pumpkin keeps the root's orientation (the Carry
RigidConstraint). Writes docs/art/review/hero-pumpkin/HeroPumpkin_Carried_<Monster>.png (front
three-quarter and the gameplay camera's view from behind, side by side) or
HeroPumpkin_GameplayScale.png, and carry_clearance_<monster>.json.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb"))
import build_kit as K  # noqa: E402
import spooky_rig  # noqa: E402

PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
REVIEW_DIR = os.path.join(REPO, "docs", "art", "review", "hero-pumpkin")
CARRY_OFFSET = (0.0, 4.5, 0.0)  # Roblox root space (Config.CARRY_OFFSET)
MONSTERS = {
    "werewolf": "Werewolf",
    "witch": "Witch",
    "ghost": "Ghost",
    "skeleton": "Skeleton",
}


def monster_file(key):
    title = MONSTERS[key]
    return os.path.join(REPO, "art", "blender", "monsters", key, "default", f"SS_{title}_Default_Anim.blend")


def append(path, offset=Vector()):
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.actions = list(src.actions)
    objs = [o for o in dst.objects if o is not None]
    for o in objs:
        bpy.context.scene.collection.objects.link(o)
        if o.parent is None:
            o.location = o.location + offset
    return objs, [a for a in dst.actions if a is not None]


def set_action(rig, actions, suffix, frame):
    action = next(a for a in actions if a.name.endswith(suffix))
    rig.animation_data_create()
    rig.animation_data.action = action
    slots = getattr(action, "slots", None)
    if slots and getattr(rig.animation_data, "action_slot", None) is None:
        rig.animation_data.action_slot = slots[0]
    bpy.context.scene.frame_set(frame)
    return action


def pumpkin(at):
    objs, _ = append(PUMPKIN)
    body = next(o for o in objs if "_Body" in o.name)
    stem = next(o for o in objs if "_Stem" in o.name)
    base = stem.location.copy()
    stem.parent = body
    stem.matrix_parent_inverse.identity()
    stem.location = base
    body.location = at
    return body, stem


def world_tris(objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    verts, polys = [], []
    for o in objs:
        ev = o.evaluated_get(depsgraph)
        mesh = ev.to_mesh()
        base = len(verts)
        verts += [ev.matrix_world @ v.co for v in mesh.vertices]
        polys += [[base + i for i in p.vertices] for p in mesh.polygons]
        ev.to_mesh_clear()
    return verts, polys


def touching_bones(monster_meshes, pumpkin_objs, margin=0.05):
    """The bones (dominant vertex group) of the monster vertices inside or within `margin` of the
    pumpkin: hands gripping it is the carry pose; a head, ear or hat there is clipping."""
    pv, pp = world_tris(pumpkin_objs)
    ptree = BVHTree.FromPolygons(pv, pp)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    bones = {}
    for o in monster_meshes:
        ev = o.evaluated_get(depsgraph)
        mesh = ev.to_mesh()
        names = {g.index: g.name for g in o.vertex_groups}
        for v in mesh.vertices:
            p = ev.matrix_world @ v.co
            hit = ptree.find_nearest(p)
            if hit[0] is None:
                continue
            inside = (p - hit[0]).dot(hit[1]) < 0
            if inside or hit[3] < margin:
                src = o.data.vertices[v.index] if v.index < len(o.data.vertices) else None
                groups = src.groups if src is not None else []
                best = max(groups, key=lambda g: g.weight, default=None)
                name = names.get(best.group, "?") if best is not None else "?"
                bones[name] = bones.get(name, 0) + 1
        ev.to_mesh_clear()
    return bones


def clearance(monster_meshes, pumpkin_objs):
    mv, mp = world_tris(monster_meshes)
    pv, pp = world_tris(pumpkin_objs)
    mtree = BVHTree.FromPolygons(mv, mp)
    ptree = BVHTree.FromPolygons(pv, pp)
    overlaps = len(mtree.overlap(ptree))
    nearest = min((mtree.find_nearest(v)[3] for v in pv), default=math.inf)
    return overlaps, nearest


def setup_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    K.RENDER_DIR = os.path.join(REVIEW_DIR, "_parts")
    K.setup_render_scene()
    ground = bpy.data.materials.get("M_RenderGround")
    if ground:
        next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = 1.0
    fill = K.warm_light((4.0, -7.0, 6.5), energy=520, radius=1.0)  # a street lamp's warm pool
    fill.data.color = (1.0, 0.84, 0.6)


def carried(key):
    setup_scene()
    rig_info = spooky_rig.load_rig()
    carry = spooky_rig.to_blender(rig_info, CARRY_OFFSET)
    objs, actions = append(monster_file(key))
    rig = next(o for o in objs if o.type == "ARMATURE")
    meshes = [o for o in objs if o.type == "MESH"]
    body, stem = pumpkin(carry)
    # Clearance over the whole carry loop (frames 0..72), the worst frame reported.
    action = set_action(rig, actions, "_Carry", 0)
    start, end = (int(f) for f in action.frame_range)
    worst = None
    touching = {}
    for frame in range(start, end + 1, 3):
        bpy.context.scene.frame_set(frame)
        overlaps, nearest = clearance(meshes, [body, stem])
        if worst is None or (overlaps, -nearest) > (worst["overlaps"], -worst["nearest"]):
            worst = {"frame": frame, "overlaps": overlaps, "nearest": round(nearest, 3)}
        for bone, count in touching_bones(meshes, [body, stem]).items():
            touching[bone] = max(touching.get(bone, 0), count)
    gripping = {"LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm"}
    clipping = {b: n for b, n in touching.items() if b not in gripping}
    # The monster's top in the carry pose (the pumpkin bottom must clear it).
    bpy.context.scene.frame_set(36)
    mv, _ = world_tris(meshes)
    top = max(v.z for v in mv)
    pv, _ = world_tris([body, stem])
    report = {
        "monster": MONSTERS[key],
        "carryPointBlender": [round(c, 3) for c in carry],
        "pumpkinBottomZ": round(min(v.z for v in pv), 3),
        "pumpkinTopZ": round(max(v.z for v in pv), 3),
        "monsterTopZ_frame36": round(top, 3),
        "worstFrame": worst,
        # Monster vertices inside or within 0.05 of the pumpkin over the loop, by bone.
        "touchingBones": touching,
        "result": "CLEAR"
        if not touching
        else ("HANDS GRIP ONLY" if not clipping else "CLIPS: " + ", ".join(sorted(clipping))),
    }
    with open(os.path.join(REVIEW_DIR, f"carry_clearance_{key}.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(report, fh, indent=2)
        fh.write("\n")
    print("CLEARANCE", json.dumps(report))
    centre = Vector((0, 0, 5.0))
    title = MONSTERS[key]
    K.render(f"Carried_{title}_front", (8.0, -14.0, 6.8), centre, lens=35)
    # The follow camera: behind and above the carrier (characters face -Y in Blender).
    K.render(f"Carried_{title}_back", (-3.0, 14.0, 9.5), centre + Vector((0, 0, 0.4)), lens=35)


def scale():
    setup_scene()
    rig_info = spooky_rig.load_rig()
    for i, key in enumerate(("werewolf", "witch", "ghost", "skeleton")):
        x = 9.0 - i * 6.0
        objs, actions = append(monster_file(key), Vector((x, 0, 0)))
        rig = next(o for o in objs if o.type == "ARMATURE")
        set_action(rig, actions, "_Idle", 0)
        if key == "witch":
            # One of the four carries it, so the carried size reads next to the resting one.
            set_action(rig, actions, "_Carry", 36)
            carry = spooky_rig.to_blender(rig_info, CARRY_OFFSET) + Vector((x, 0, 0))
            pumpkin(carry)
    pumpkin(Vector((0.2, -4.2, 1.25)))  # resting on the ground like the ball
    K.RENDER_DIR = REVIEW_DIR
    K.render("HeroPumpkin_GameplayScale", (6.0, -26.0, 13.0), (0.0, 0.0, 3.0), lens=35)


def main():
    if not bpy.app.background:
        raise SystemExit("render_hero_pumpkin_review.py: run in background Blender only")
    mode = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "scale"
    if mode == "scale":
        scale()
    else:
        carried(mode)
    print("REVIEW DONE", mode)


if __name__ == "__main__":
    main()
