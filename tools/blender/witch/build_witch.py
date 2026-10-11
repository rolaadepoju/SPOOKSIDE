"""Witch default skin builder (production track). Background Blender only:

  blender -b --factory-startup --python tools/blender/witch/build_witch.py

Starts from the rig-fit blockout (witch_rigfit.py: C6 geometry, R15 weights, X_Hat_01..03) and
adds the face and casting-hand rig:

- X_Eye_L/R on UpperTorso at each carved eye: rotation in the face plane tilts the eye (menace /
  worry); X_Lid_L/R (children) carry the eye's upper edge, so the glow crescent itself narrows
  (squint) or widens (casting). Roblox bones carry no scale, so expression is edge motion.
- X_Grin on UpperTorso carries the grin's lower edge: the glowing slit opens.
- X_Finger_1..3 and X_Thumb on RightHand: fist, claw and open hand for Hex Gust.

Renders expression, hand and Hex Gust sheets to the scratch tile dir (SS_TILES), validates nothing
itself (run validate_skin.py on OUT), saves art/blender/monsters/witch/default/SS_Witch_Default.blend.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import witch_rigfit as rf  # noqa: E402  (also puts werewolf/ and blender/ on sys.path)
import poses  # noqa: E402
import witch_round3 as w3  # noqa: E402

OUT = os.path.join(rf.REPO, "art", "blender", "monsters", "witch", "default", "SS_Witch_Default.blend")
TILES = rf.TILES
FACE_BONES = ["X_Eye_L", "X_Lid_L", "X_Eye_R", "X_Lid_R", "X_Grin"]
FINGER_BONES = {11: "X_Finger_1", 12: "X_Finger_2", 13: "X_Finger_3", 14: "X_Thumb"}


def attr(obj, name):
    a = obj.data.attributes.get(name)
    return [d.value for d in a.data] if a else None


def centers(obj, ids):
    piece = attr(obj, "piece")
    out = {}
    for pid in ids:
        pts = [obj.data.vertices[i].co for i, p in enumerate(piece) if p == pid]
        out[pid] = sum(pts, Vector()) / len(pts)
    return out


def add_rig_bones(arm, eye_l, eye_r, grin, fingers):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones

    def bone(name, parent, head, tail):
        b = eb.new(name)
        b.head, b.tail = head, tail
        b.parent = eb[parent]
        b.use_connect = False
        b.use_deform = True

    fwd = Vector((0, -0.2, 0))
    for side, c in (("L", eye_l), ("R", eye_r)):
        bone(f"X_Eye_{side}", "UpperTorso", c, c + fwd)
        bone(f"X_Lid_{side}", f"X_Eye_{side}", c + Vector((0, 0, 0.06)), c + Vector((0, 0, 0.06)) + fwd)
    bone("X_Grin", "UpperTorso", grin, grin + fwd)
    for pid, path in fingers:
        bone(FINGER_BONES[pid], "RightHand", path[0], path[-1])
    bpy.ops.object.mode_set(mode="OBJECT")


def reweight(obj, fn):
    """Replace weights for the vertices fn returns a dict for (None keeps the rig-fit weights)."""
    for v in obj.data.vertices:
        w = fn(v.index)
        if w is None:
            continue
        for g in list(v.groups):
            obj.vertex_groups[g.group].remove([v.index])
        s = sum(w.values())
        for b, x in w.items():
            if x > 1e-3:
                g = obj.vertex_groups.get(b) or obj.vertex_groups.new(name=b)
                g.add([v.index], x / s, "REPLACE")


def keep_contract_bones(robe):
    """The 3D Importer prunes leaf bones that carry no weight, which dropped Head and both lower
    legs and feet from the first import (23 of 28 bones, contract FAIL). Small real influences keep
    them: the hem near each foot follows the lower leg and foot a little (a stride kick), and the
    robe ring hidden under the brim takes a touch of Head (presentation keeps Head at rest)."""
    for v in robe.data.vertices:
        add = {}
        if v.co.z > rf.BZ - 0.2:
            add["Head"] = 0.06
        elif v.co.z < 1.0:
            side = "Left" if v.co.x > 0 else "Right"
            add[f"{side}LowerLeg"] = 0.1 * w3.smoothstep(1.0, 0.4, v.co.z)
            add[f"{side}Foot"] = 0.1 * w3.smoothstep(0.45, 0.1, v.co.z)
        add = {b: x for b, x in add.items() if x > 1e-3}
        if not add:
            continue
        w = {robe.vertex_groups[g.group].name: g.weight for g in v.groups}
        scale = 1 - sum(add.values())
        w = {b: x * scale for b, x in w.items()}
        w.update(add)
        top = dict(sorted(w.items(), key=lambda kv: -kv[1])[:4])
        s = sum(top.values())
        for g in list(v.groups):
            robe.vertex_groups[g.group].remove([v.index])
        for b, x in top.items():
            (robe.vertex_groups.get(b) or robe.vertex_groups.new(name=b)).add([v.index], x / s, "REPLACE")

def face_weights(robe):
    piece, cs, cup = attr(robe, "piece"), attr(robe, "cs"), attr(robe, "cup")

    def fn(i):
        p = piece[i]
        if p in (1, 2):
            side = "L" if p == 1 else "R"
            if not cup[i]:
                return {f"X_Eye_{side}": 1.0}
            g = math.sqrt(max(0.0, 1 - cs[i] ** 2))  # the tips stay put, the middle travels
            return {f"X_Lid_{side}": g, f"X_Eye_{side}": 1 - g}
        if p == 3:
            if cup[i]:
                return {"UpperTorso": 1.0}
            g = math.sqrt(max(0.0, 1 - cs[i] ** 2))
            return {"X_Grin": g, "UpperTorso": 1 - g}
        if p == 4:
            return {"UpperTorso": 1.0}
        return None

    return fn


def finger_weights(cast, fingers):
    piece = attr(cast, "piece")
    paths = {pid: (path, rf.cumulative(path)) for pid, path in fingers}

    def fn(i):
        p = piece[i]
        if p == 10:
            return {"RightHand": 1.0}
        if p in paths:
            path, cum = paths[p]
            t = rf.path_param(cast.data.vertices[i].co, path, cum)
            g = w3.smoothstep(0.0, 0.25, t)
            return {FINGER_BONES[p]: g, "RightHand": 1 - g}
        return None

    return fn


# ---- acting -------------------------------------------------------------------------------------
# lid: + widens, - squints (studs). tilt: degrees, + lifts the inner end (worry), - drops it (menace).
# grin: studs the lower edge drops (opens). lift: eyes up/down (studs).
EXPR = {
    "idle": dict(),
    "focus": dict(lid=(-0.045, -0.05), tilt=(-8, -8)),
    "casting": dict(lid=(0.035, 0.04), tilt=(4, 4), grin=0.09),
    "menace": dict(lid=(-0.06, -0.07), tilt=(-14, -14)),
    "hit": dict(lid=(-0.09, -0.03), tilt=(14, 10), grin=0.05, lift=0.02),
    "victory": dict(lid=(-0.065, -0.065), tilt=(8, 8), grin=0.12),
}

# Finger curl (degrees toward the palm) and spread (degrees, fan) per hand shape.
HANDS = {
    "open": dict(curl=(0, 0, 0, 0), spread=0),
    "fist": dict(curl=(125, 130, 125, 70), spread=-8),
    "claw": dict(curl=(45, 40, 50, 20), spread=16),
    "splay": dict(curl=(-22, -25, -22, -15), spread=18),
}


def move(pb, m):
    pb.matrix = m @ pb.matrix
    bpy.context.view_layer.update()


def apply_face(arm, name):
    e = EXPR[name]
    pose = arm.pose.bones
    for k, side in enumerate(("L", "R")):
        eye, lid = pose[f"X_Eye_{side}"], pose[f"X_Lid_{side}"]
        tilt = e.get("tilt", (0, 0))[k]
        sign = -1 if side == "L" else 1  # + lifts the inner end on both eyes
        if tilt:
            poses.rotate_about(eye, Quaternion(Vector((0, 1, 0)), math.radians(tilt * sign)), eye.head.copy())
            bpy.context.view_layer.update()
        if e.get("lift"):
            move(eye, Matrix.Translation((0, 0, e["lift"])))
        lid_d = e.get("lid", (0, 0))[k]
        if lid_d:
            move(lid, Matrix.Translation((0, 0, lid_d)))
    if e.get("grin"):
        move(pose["X_Grin"], Matrix.Translation(Vector((0, -0.35, -1)).normalized() * e["grin"]))  # along the hollow wall


def apply_hand(arm, name, fingers):
    h = HANDS[name]
    hand = arm.pose.bones["RightHand"]
    rot = (hand.matrix @ hand.bone.matrix_local.inverted()).to_3x3()
    f = Vector(rf.CAST_HAND_FWD).normalized()
    side = f.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(f)
    for k, (pid, _path) in enumerate(fingers):
        pb = arm.pose.bones[FINGER_BONES[pid]]
        axis = (rot @ side).normalized()
        q = Quaternion(axis, math.radians(-h["curl"][k]))
        fan = (k - 1) * h["spread"] if pid != 14 else -h["spread"]
        if fan:
            q = Quaternion((rot @ up).normalized(), math.radians(fan)) @ q
        poses.rotate_about(pb, q, pb.head.copy())
        bpy.context.view_layer.update()


# Paint regions for bake_witch.py (face attribute "region"; the bake removes it).
REGION = {w3.ROBE: 0, w3.HAT: 1, w3.LINING: 3, w3.VOID: 4, w3.GLOW: 5, w3.HAND: 6, w3.ACCENT: 0}
R_BRIM, R_HEM_LINING, R_NAIL = 2, 8, 7


def finalize(skin, fingers):
    """Region ids, then one skinned body mesh plus a separate glow mesh (2 materials, 2 objects)."""
    tips = [(path[-1], (path[-1] - path[-2]).normalized()) for pid, path in fingers if pid != 14]
    for o in skin:
        mesh = o.data
        reg = mesh.attributes.new("region", "INT", "FACE")
        piece = attr(o, "piece")
        for p in mesh.polygons:
            r = REGION[o["src_mats"][p.index]]
            c = p.center
            if r == 0 and o.name == "SS_Witch_Robe" and p.normal.z < -0.6 and c.z < 0.6:
                r = R_HEM_LINING
            elif r == 1 and c.z < rf.BZ + 0.2 and math.hypot(c.x, c.y - 0.08) > rf.R_BASE * 0.72:
                r = R_BRIM
            elif r == 6 and piece and piece[p.vertices[0]] in (11, 12, 13):
                if any((c - tip).dot(d) > 0.07 for tip, d in tips):
                    r = R_NAIL
            reg.data[p.index].value = r
        del o["src_mats"]
    for o in skin[:1]:  # the robe top cap is never visible (sealed by the brim). The crown base cap
        # stays: the crown leans back, so its base ring tilts and the cap seals the crown interior.
        mesh = o.data
        hidden = [p.index for p in mesh.polygons if len(p.vertices) > 8 and abs(p.center.z - rf.BZ) < 0.12]
        if hidden:
            bm = bmesh.new()
            bm.from_mesh(mesh)
            bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.faces[i] for i in hidden], context="FACES_ONLY")
            bm.to_mesh(mesh)
            bm.free()
            print("CAPS removed", o.name, len(hidden))
    bpy.ops.object.select_all(action="DESELECT")
    for o in skin:
        o.select_set(True)
    body = skin[0]
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = body.data.name = "SS_Witch_Default_Body"
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    body.active_material_index = 1
    bpy.ops.object.material_slot_select()
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    glow = next(o for o in bpy.context.selected_objects if o != body)
    glow.name = glow.data.name = "SS_Witch_Default_Glow"
    return [body, glow]

def pose_all(arm, body, face="idle", hand="open", fingers=()):
    rf.apply_pose(arm, body)
    apply_face(arm, face)
    apply_hand(arm, hand, fingers)


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    w3.DETAIL = 0.56
    poses.ORDER.extend(["X_Hat_01", "X_Hat_02", "X_Hat_03"])
    os.makedirs(TILES, exist_ok=True)
    arm = rf.open_rig()
    robe = rf.part("SS_Witch_Robe", rf.build_robe)
    hat = rf.part("SS_Witch_Hat", rf.build_hat)
    cast = rf.part("SS_Witch_CastArm", rf.build_cast)
    fingers = list(w3.FINGERS)
    off = rf.part("SS_Witch_OffArm", rf.build_off)
    rf.assign(robe, arm, rf.robe_weights)
    rf.assign(hat, arm, rf.hat_weights())
    rf.assign(cast, arm, rf.arm_weights(rf.CAST, "Right"))
    rf.assign(off, arm, rf.arm_weights(rf.OFF, "Left"))
    c = centers(robe, (1, 2, 3))
    add_rig_bones(arm, c[1], c[2], c[3] + Vector((0, 0, 0.05)), fingers)
    reweight(robe, face_weights(robe))
    keep_contract_bones(robe)
    reweight(cast, finger_weights(cast, fingers))
    rf.sockets(arm)
    skin = [robe, hat, cast, off]
    skin = finalize(skin, fingers)
    for o in skin:
        o.data.calc_loop_triangles()
    print("TRIS", sum(len(o.data.loop_triangles) for o in skin))

    if not os.environ.get("SS_NO_RENDER"):
        rf.setup_render(520, 360)
        for name in EXPR:  # face close-ups, front
            pose_all(arm, "rest", face=name, fingers=fingers)
            rf.ortho_cam("Cam_Face", (0, -12, 3.0), (0, 0, 3.0), 2.3)
            render(os.path.join(TILES, f"fx_{name}.png"))
            rf.ortho_cam("Cam_FaceGame", (0, -14, 3.12 + 14 * math.tan(math.radians(20))), (0, 0, 3.0), 3.4)
            render(os.path.join(TILES, f"fxg_{name}.png"))
        rf.setup_render(420, 420)
        for name in HANDS:  # hand close-ups on the mild-cast arm
            pose_all(arm, "mild_cast", hand=name, fingers=fingers)
            hand = arm.pose.bones["RightHand"]
            tip = (hand.head + hand.tail) / 2
            rf.ortho_cam("Cam_Hand", tip + Vector((-3.5, -4.5, 2.0)), tip, 1.7)
            render(os.path.join(TILES, f"hand_{name}.png"))
        rf.setup_render(560, 720)
        for body, face, hand in (("hex_anticipation", "focus", "fist"), ("hex_release", "casting", "splay"),
                                 ("hex_follow", "casting", "open"), ("idle", "menace", "open"),
                                 ("hit", "hit", "claw"), ("carry", "victory", "open")):
            pose_all(arm, body, face=face, hand=hand, fingers=fingers)
            rf.ortho_cam("Cam_Q", (-6, -15, 7.0), (0, 0, 4.0), 9.5)
            render(os.path.join(TILES, f"key_{body}.png"))

    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.scene.display.shading.show_xray = False
    ref = bpy.data.collections["SS_Reference_DoNotExport"]
    for obj in list(ref.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(ref)
    for cam in [o for o in bpy.data.objects if o.type == "CAMERA"]:
        bpy.data.objects.remove(cam, do_unlink=True)
    arm.name = "SS_Witch_Default_Rig"
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("SAVED", OUT, "TILES", TILES)


if __name__ == "__main__":
    main()
