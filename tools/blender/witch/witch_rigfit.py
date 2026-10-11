"""Witch rig-fit blockout: the Round 3 winner (C6 Corkscrew Sack) on the production gameplay rig.

Background Blender only:
  blender -b --factory-startup --python tools/blender/witch/witch_rigfit.py

- Opens the frozen rig template, keeps the R15 reference parts (bone-parented, never exported) for
  the X-ray coverage renders, and adds the hat chain X_Hat_01..03 (depth 3) under UpperTorso. The
  gameplay Head carries no skin: the hat is the head, driven only by presentation through X_Hat_*.
- Builds C6 in the R15 rest pose (both arms hanging) at blockout density, 4 mesh parts, 2 materials.
- Weights: robe UpperTorso -> LowerTorso -> a share of the upper legs at the hem; sleeves follow
  their path from UpperTorso through the arm bones; hands rigid; brim and crown along the X_Hat chain.
- Poses the rig through the rig-fit and Hex Gust suite, measures the carry gap in every pose and
  renders pose tiles plus R15 X-ray coverage tiles.

Outputs: CLEAR/POSE lines, scratch tiles (tile dir printed), saved
art/blender/monsters/witch/explore/SS_Witch_RigFit_Blockout.blend (rest pose).
"""

import math
import os
import sys
import tempfile

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
sys.path.insert(0, os.path.dirname(HERE))
import poses  # noqa: E402
import spooky_rig  # noqa: E402
import witch_round3 as w3  # noqa: E402

REPO = spooky_rig.REPO
TEMPLATE = os.path.join(REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
OUT = os.path.join(REPO, "art", "blender", "monsters", "witch", "explore", "SS_Witch_RigFit_Blockout.blend")
TILES = os.environ.get("SS_TILES", os.path.join(tempfile.gettempdir(), "ss_witch_tiles"))
CARRY = Vector((0, -1.5, 8.69))
CLEAR_R = 1.75

BZ = 3.75  # brim height
R_BASE = 1.36  # crown base radius
CROWN = [(0, 0.08, BZ)] + [(x, y, BZ + z) for x, y, z in
                           [(0.28, 0.18, 1.0), (0.8, 0.62, 1.84), (0.82, 1.38, 2.52), (0.12, 2.05, 2.8), (-0.48, 1.98, 2.55), (-0.43, 1.6, 2.33)]]
CAST = [(-0.86, -0.02, 3.42), (-1.4, -0.03, 3.12), (-1.5, -0.05, 2.45)]  # sleeve path, R15 rest (arm hanging)
CAST_HAND_FWD = (-0.05, -0.3, -1.0)
OFF = [(0.88, -0.02, 3.35), (1.32, -0.03, 2.98), (1.44, -0.05, 2.55)]


# ---- rig ----------------------------------------------------------------------------------------

def open_rig():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Witch_RigFit_Rig"
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    knots = [Vector(CROWN[0]), Vector(CROWN[2]), Vector(CROWN[4]), Vector(CROWN[6])]
    parent = eb["UpperTorso"]
    for i in range(3):
        b = eb.new(f"X_Hat_0{i + 1}")
        b.head, b.tail = knots[i], knots[i + 1]
        b.parent = parent
        b.use_connect = i > 0
        b.use_deform = True
        parent = b
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    for obj in bpy.data.collections["SS_Reference_DoNotExport"].objects:  # R15 parts ride their bones
        mw = obj.matrix_world.copy()
        bone = obj.name.replace("SS_Ref_", "")
        obj.parent = arm
        obj.parent_type = "BONE"
        obj.parent_bone = bone if bone in arm.data.bones else "HumanoidRootPart"
        bpy.context.view_layer.update()
        obj.matrix_world = mw
        obj.hide_render = True
        col = obj.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for d in col.data:
            d.color = (0.9, 0.12, 0.1, 1)
    return arm


# ---- geometry (C6 in rest pose) -----------------------------------------------------------------

def part(name, build):
    bm = bmesh.new()
    build(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    w3.paint(mesh)
    body = bpy.data.materials.get("M_Witch_Default_Body") or bpy.data.materials.new("M_Witch_Default_Body")
    glow = bpy.data.materials.get("M_Witch_Default_Glow") or bpy.data.materials.new("M_Witch_Default_Glow")
    glow.diffuse_color = (*w3.MATS[w3.GLOW][1], 1)
    mats = [p.material_index for p in mesh.polygons]
    mesh.materials.clear()
    mesh.materials.append(body)
    mesh.materials.append(glow)
    for p, m in zip(mesh.polygons, mats):
        p.material_index = 1 if m == w3.GLOW else 0
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["src_mats"] = mats
    return obj


SOCKETS = [  # cosmetic sockets (rig contract): name, bone, offset from the bone head
    ("HatAttachment", "X_Hat_01", (0, -1.0, 0.35)),  # front of the hat band
    ("FaceFrontAttachment", "UpperTorso", (0, -0.75, 0.46)),  # in the face hollow
    ("BodyBackAttachment", "UpperTorso", (0, 1.05, 0.3)),
    ("SS_TrailTop", "UpperTorso", (0, 1.3, 1.1)),
    ("SS_TrailBottom", "LowerTorso", (0, 1.2, -1.8)),
    ("SS_VFX_Cast", "RightHand", (-0.08, -0.35, -1.0)),  # fingertips (rest pose: hand hanging)
    ("SS_VFX_Core", "UpperTorso", (0, -0.5, 0.5)),  # inside the hollow: the candle light lives here
]


def sockets(arm):
    for name, bone, offset in SOCKETS:
        empty = bpy.data.objects.new(name, None)
        empty.empty_display_type = "ARROWS"
        empty.empty_display_size = 0.3
        bpy.context.scene.collection.objects.link(empty)
        empty.parent = arm
        empty.parent_type = "BONE"
        empty.parent_bone = bone
        bpy.context.view_layer.update()
        empty.matrix_world = Matrix.Translation(arm.data.bones[bone].head_local + Vector(offset))

def build_robe(bm, expr="idle"):
    fz = BZ - 0.85  # low enough that the eyes clear the brim from an elevated gameplay camera
    w3.robe(bm, BZ - 0.05, 1.5, 1.0, face_z=fz, lean=(-0.05, -0.03), folds=6, fold_amp=0.13, seed=2.1, hem_wave=0.15,
            lumps=((-1.1, 0.32, 0.1, 0.6, 0.2), (1.9, 0.5, 0.09, 0.55, 0.2), (3.0, 0.25, 0.07, 0.5, 0.2)),
            carved=True, notches=((0.55, 0.36, 0.2), (2.75, 0.3, 0.17), (-2.05, 0.34, 0.19)), segs=88)
    w3.face(bm, fz, expr=expr)


def build_hat(bm):
    start = w3.snap(bm)
    w3.brim(bm, BZ, R_BASE * 0.75, 2.15, 1.55, droop=0.24, tilt=(-0.05, 0.0), seed=1.3)
    w3.mark(bm, start, w3.HAT)
    w3.crown(bm, CROWN, R_BASE)


def build_cast(bm):
    w3.casting_hand(bm, *CAST, 0.64, fwd=CAST_HAND_FWD, curl=0.3)


def build_off(bm):
    w3.tucked_hand(bm, *OFF)


# ---- weights ------------------------------------------------------------------------------------

def cumulative(path):
    cum = [0.0]
    for a, b in zip(path, path[1:]):
        cum.append(cum[-1] + (b - a).length)
    return cum


def path_param(p, path, cum):
    best_d, best_t = 1e9, 0.0
    for i in range(len(path) - 1):
        a, ab = path[i], path[i + 1] - path[i]
        u = 0.0 if ab.length_squared == 0 else max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
        d = (p - (a + ab * u)).length
        if d < best_d:
            best_d, best_t = d, (cum[i] + u * (cum[i + 1] - cum[i])) / cum[-1]
    return best_t


def keyed(t, keys):
    if t <= keys[0][0]:
        return dict(keys[0][1])
    for (t0, w0), (t1, w1) in zip(keys, keys[1:]):
        if t <= t1:
            f = (t - t0) / (t1 - t0) if t1 > t0 else 1.0
            return {b: w0.get(b, 0) * (1 - f) + w1.get(b, 0) * f for b in set(w0) | set(w1)}
    return dict(keys[-1][1])


def assign(obj, arm, fn):
    vmat = {}
    for p in obj.data.polygons:
        for vi in p.vertices:
            vmat[vi] = obj["src_mats"][p.index]
    st = obj.data.attributes.get("st")
    for v in obj.data.vertices:
        t = st.data[v.index].value if st else 0.0
        w = {b: x for b, x in fn(v.co, vmat.get(v.index), t).items() if x > 1e-3}
        top = sorted(w.items(), key=lambda kv: -kv[1])[:4]
        s = sum(x for _, x in top)
        for b, x in top:
            g = obj.vertex_groups.get(b) or obj.vertex_groups.new(name=b)
            g.add([v.index], x / s, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("Armature", "ARMATURE").object = arm


def robe_weights(co, mat, t=0.0):
    z = co.z
    if z >= 2.9:
        return {"UpperTorso": 1.0}
    if z >= 2.3:
        f = (z - 2.3) / 0.6
        return {"UpperTorso": f, "LowerTorso": 1 - f}
    leg = 0.5 * w3.smoothstep(2.1, 0.2, z)
    s = w3.smoothstep(-0.7, 0.7, co.x)
    return {"LowerTorso": 1 - leg, "LeftUpperLeg": leg * s, "RightUpperLeg": leg * (1 - s)}


def arm_weights(path, side):
    up, low, hand = f"{side}UpperArm", f"{side}LowerArm", f"{side}Hand"
    keys = [(0.0, {"UpperTorso": 1.0}), (0.12, {"UpperTorso": 1.0}), (0.3, {up: 1.0}), (0.5, {up: 1.0}),
            (0.7, {low: 1.0}), (1.0, {low: 1.0})]

    def fn(co, mat, t):
        if mat == w3.HAND:
            return {hand: 1.0}
        if mat == w3.LINING:
            return {low: 0.7, hand: 0.3}
        return keyed(t, keys)  # t: the sleeve sweep's own ring parameter

    return fn


def hat_weights():
    last = len(w3.spline(CROWN, 12)) - 1
    t1, t2 = 24 / last, 48 / last  # ring parameter of the X_Hat_02 and X_Hat_03 knots
    keys = [(0.0, {"X_Hat_01": 1.0}), (t1 - 0.13, {"X_Hat_01": 1.0}), (t1 + 0.12, {"X_Hat_02": 1.0}),
            (t2 - 0.1, {"X_Hat_02": 1.0}), (t2 + 0.09, {"X_Hat_03": 1.0})]
    base = Vector(CROWN[0])

    def fn(co, mat, t):
        radial = Vector((co.x - base.x, co.y - base.y, 0)).length
        if mat == w3.LINING or (co.z < BZ + 0.12 and radial > R_BASE * 0.7):
            return {"X_Hat_01": 1.0}  # the brim and the band ride the hat root
        return keyed(t, keys)

    return fn


# ---- poses --------------------------------------------------------------------------------------
# World directions per bone (poses.py convention: X = character left, -Y forward, Z up). The
# casting arm is the character's right (-X). "__hat__" adds (forward, side) degrees per X_Hat bone on
# top (+forward tips toward the pumpkin side, +side leans toward +X).

TUCK = {"LeftUpperArm": (0.3, -0.25, -0.92), "LeftLowerArm": (-0.45, -0.85, -0.25), "LeftHand": (-0.6, -0.75, -0.1)}
READY = {"RightUpperArm": (-0.45, -0.35, -0.82), "RightLowerArm": (-0.3, -0.8, -0.5), "RightHand": (-0.15, -0.85, -0.5)}

W_POSES = {
    "rest": {},
    "idle": poses.merge(TUCK, READY, {"__hat__": [(0, 0), (-2, 0), (-3, 0)]}),
    "walk": poses.merge(TUCK, READY, poses.legs((0, -0.42, -0.91), (0, 0.15, -0.99), (0, 0.38, -0.92), (0, 0.55, -0.83)),
                        {"UpperTorso": ((0, -0.08, 1), -6), "__hat__": [(0, 0), (-5, 2), (-7, 3)]}),
    "run": poses.merge(TUCK, poses.legs((0, -0.65, -0.76), (0, 0.3, -0.95), (0, 0.55, -0.83), (0, 0.85, -0.5)),
                       {"UpperTorso": ((0, -0.28, 0.96), -8), "RightUpperArm": (-0.4, 0.45, -0.8), "RightLowerArm": (-0.2, -0.3, -0.93),
                        "RightHand": (-0.1, -0.5, -0.86), "__hat__": [(-3, 0), (-9, 3), (-12, 5)]}),
    "carry": poses.merge(TUCK, {"UpperTorso": (0, 0.08, 0.997), "RightUpperArm": (-0.55, -0.45, -0.7),
                                "RightLowerArm": (-0.4, -0.9, 0.12), "RightHand": ((-0.3, -0.85, 0.42), -70)}),
    "throw": poses.merge(TUCK, {"UpperTorso": (0, -0.3, 0.95), "RightUpperArm": (-0.25, -0.75, -0.6),
                                "RightLowerArm": (-0.1, -0.95, -0.3), "RightHand": (-0.05, -0.9, -0.4)}),
    "hex_anticipation": poses.merge(TUCK, {"UpperTorso": ((0, 0.05, 1), -28), "RightUpperArm": (-0.55, 0.5, -0.67),
                                           "RightLowerArm": (0.15, -0.55, -0.35), "RightHand": (0.4, -0.6, -0.4),
                                           "__hat__": [(9, 0), (-4, -3), (-10, -6)]}),
    "hex_release": poses.merge(TUCK, {"UpperTorso": ((0, -0.12, 0.99), 30), "RightUpperArm": (-0.4, -0.78, -0.48),
                                      "RightLowerArm": (-0.4, -0.92, 0.0), "RightHand": ((-0.35, -0.94, 0.05), 20),
                                      "__hat__": [(4, 0), (-8, 6), (-16, 10)]}),
    "hex_follow": poses.merge(TUCK, {"UpperTorso": ((0, -0.1, 0.99), 38), "RightUpperArm": (0.1, -0.85, -0.52),
                                     "RightLowerArm": (0.5, -0.85, -0.1), "RightHand": (0.6, -0.75, -0.2),
                                     "__hat__": [(0, 0), (-10, 9), (-20, 14)]}),
    "hit": poses.merge({"UpperTorso": (0, 0.38, 0.92), "RightUpperArm": (-0.72, 0.38, -0.58), "RightLowerArm": (-0.62, 0.3, -0.2),
                        "LeftUpperArm": (0.72, 0.38, -0.58), "LeftLowerArm": (0.62, 0.3, -0.2), "__hat__": [(-12, 0), (-8, -4), (-8, -6)]}),
    "ragdoll": poses.merge({"__root__": ((0.3, 0.9, -2.2), 0, (-78, 0, 25)), "UpperTorso": ((0.25, 0.55, 0.8), 20),
                            "RightUpperArm": (-0.9, -0.3, 0.3), "RightLowerArm": (-0.6, -0.7, 0.4),
                            "LeftUpperArm": (0.95, 0.3, -0.1), "LeftLowerArm": (0.9, -0.2, 0.4)},
                           poses.legs((0.55, -0.7, -0.45), (0.4, 0.2, -0.9), (-0.3, -0.3, -0.9), (-0.2, 0.5, -0.85)),
                           {"__hat__": [(-15, 8), (10, 6), (14, 4)]}),
    "getup": poses.merge({"__root__": ((0, 0, -0.85), 0), "UpperTorso": (0, -0.55, 0.84), "RightUpperArm": (-0.35, -0.55, -0.76),
                          "RightLowerArm": (-0.1, -0.35, -0.93), "LeftUpperArm": (0.35, -0.55, -0.76), "LeftLowerArm": (0.1, -0.35, -0.93)},
                         poses.legs((0.2, -0.75, -0.62), (0.1, 0.55, -0.83)), {"__hat__": [(6, 0), (-6, 0), (-8, 0)]}),
    "mild_cast": poses.merge(TUCK, {"RightUpperArm": (-0.35, -0.7, -0.62), "RightLowerArm": (-0.2, -0.97, 0.1),
                                    "RightHand": ((-0.15, -0.95, 0.2), 15)}),
}
# carry-clearance worst cases: hat wobble on top of the throw (forward head/torso pitch)
W_POSES["throw_wobble_fwd"] = dict(W_POSES["throw"], __hat__=[(10, 0), (10, 0), (10, 0)])
W_POSES["throw_wobble_side_l"] = dict(W_POSES["throw"], __hat__=[(0, 10), (0, 10), (0, 10)])
W_POSES["throw_wobble_side_r"] = dict(W_POSES["throw"], __hat__=[(0, -10), (0, -10), (0, -10)])
W_POSES["throw_wobble_fwd5"] = dict(W_POSES["throw"], __hat__=[(5, 0), (5, 0), (5, 0)])
W_POSES["throw_wobble_fwd7"] = dict(W_POSES["throw"], __hat__=[(7, 0), (7, 0), (7, 0)])
W_POSES["throw_recover_wobble10"] = dict(W_POSES["throw"], UpperTorso=(0, -0.15, 0.99), __hat__=[(10, 0), (10, 0), (10, 0)])
W_POSES["carry_wobble_fwd"] = dict(W_POSES["carry"], __hat__=[(10, 0), (10, 0), (10, 0)])


def apply_pose(arm, name):
    spec = {k: v for k, v in W_POSES[name].items() if k != "__hat__"}
    poses.POSES["witch_" + name] = spec
    poses.apply("witch_" + name, arm)
    for i, (fwd, side) in enumerate(W_POSES[name].get("__hat__", [])):
        pb = arm.pose.bones[f"X_Hat_0{i + 1}"]
        q = Quaternion(Vector((0, 1, 0)), math.radians(side)) @ Quaternion(Vector((1, 0, 0)), math.radians(fwd))
        poses.rotate_about(pb, q, pb.head.copy())
        bpy.context.view_layer.update()


def carry_gap(objs, arm):
    root = arm.pose.bones["HumanoidRootPart"]
    carry = CARRY + (root.head - root.bone.head_local)
    dg = bpy.context.evaluated_depsgraph_get()
    best, who = 1e9, None
    for o in objs:
        ev = o.evaluated_get(dg)
        m = ev.to_mesh()
        for v in m.vertices:
            d = (ev.matrix_world @ v.co - carry).length
            if d < best:
                best, who = d, o.name
        ev.to_mesh_clear()
    return best - CLEAR_R, who, carry


# ---- review renders -----------------------------------------------------------------------------

def setup_render(w, h, xray=False):
    w3.setup_material_render(w, h)
    sh = bpy.context.scene.display.shading
    sh.show_xray = xray
    if xray:
        sh.xray_alpha = 0.35


def ortho_cam(name, loc, target, scale):
    cam = bpy.data.objects.get(name)
    if cam is None:
        cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
        bpy.context.scene.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = scale
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam


def sphere(name, center, r, color):
    bm = bmesh.new()
    w3.blob(bm, center, (r, r, r * 0.86), (0, -1, 0), segs=24, rings=14)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for d in col.data:
        d.color = (*color, 1)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    w3.DETAIL = 0.56
    poses.ORDER.extend(["X_Hat_01", "X_Hat_02", "X_Hat_03"])
    os.makedirs(TILES, exist_ok=True)
    arm = open_rig()
    robe = part("SS_Witch_Robe", build_robe)
    hat = part("SS_Witch_Hat", build_hat)
    cast = part("SS_Witch_CastArm", build_cast)
    off = part("SS_Witch_OffArm", build_off)
    assign(robe, arm, robe_weights)
    assign(hat, arm, hat_weights())
    assign(cast, arm, arm_weights(CAST, "Right"))
    assign(off, arm, arm_weights(OFF, "Left"))
    skin = [robe, hat, cast, off]
    sockets(arm)
    tris = 0
    for o in skin:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
    print(f"TRIS {tris}")
    refs = list(bpy.data.collections["SS_Reference_DoNotExport"].objects)

    for name in W_POSES:
        apply_pose(arm, name)
        g, who, carry = carry_gap(skin, arm)
        print(f"CLEAR pose={name:20s} gap={g:5.2f} {'OK' if g >= 0 else 'COLLIDE'} nearest={who}")
        if os.environ.get("SS_NO_RENDER"):
            continue
        pumpkin = sphere("Pumpkin", carry, 1.25, (0.95, 0.42, 0.05))
        setup_render(560, 720)
        ortho_cam("Cam_Q", (-11, -12, 7.5), (0, 0, 4.6), 11.5)
        bv_render(os.path.join(TILES, f"rf_{name}_q.png"))
        if name in ("rest", "walk", "carry", "hex_release", "hit", "getup"):
            pumpkin.hide_render = True
            for r in refs:
                r.hide_render = r.name == "SS_Ref_Hull"
            setup_render(560, 720, xray=True)
            ortho_cam("Cam_X", (0, -14, 4.0), (0, 0, 4.0), 9.0)
            bv_render(os.path.join(TILES, f"rx_{name}_front.png"))
            ortho_cam("Cam_XS", (-14, 0, 4.0), (0, 0, 4.0), 9.0)
            bv_render(os.path.join(TILES, f"rx_{name}_side.png"))
            for r in refs:
                r.hide_render = True
        bpy.data.objects.remove(pumpkin, do_unlink=True)

    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.scene.display.shading.show_xray = False
    ref = bpy.data.collections["SS_Reference_DoNotExport"]
    for obj in list(ref.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(ref)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("SAVED", OUT, "TILES", TILES)


def bv_render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
