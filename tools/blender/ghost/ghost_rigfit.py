"""Ghost rig-fit blockout: Round 2 winner R2H "Pull Hook" on the production gameplay rig.

Background Blender only:
  blender -b --factory-startup --python tools/blender/ghost/ghost_rigfit.py

- Frozen R15 template plus the tail chain X_Tail_01..03 (depth 3) on LowerTorso, laid along the curl.
- Legless: the body never follows the legs. Head mass: UpperTorso with Head toward the crown (the face
  can track); the wrapper waist blends UpperTorso -> LowerTorso; the tail rides LowerTorso then the
  X_Tail chain (it reacts late, by presentation). The legs, Head and the left forearm get small
  keep-alive influences so the 3D Importer keeps every contract bone (the Witch lesson: it prunes
  unweighted leaf bones).
- The long thief arm follows the right arm by its sweep parameter; the left nub rides the upper arm.
- Poses: idle, locomotion, carry, throw, Phase anticipation, Phase glide, hit, ragdoll, get-up; carry
  gap per pose; R15 X-ray coverage. Tiles to SS_TILES (scratch), sheets assembled by the caller.
Saves art/blender/monsters/ghost/explore/SS_Ghost_RigFit_Blockout.blend (rest pose).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import ghost_round2 as g2  # noqa: E402
import poses  # noqa: E402
import witch_rigfit as rf  # noqa: E402
import witch_round3 as w3  # noqa: E402

OUT = os.path.join(rf.REPO, "art", "blender", "monsters", "ghost", "explore", "SS_Ghost_RigFit_Blockout.blend")
TILES = rf.TILES

TAIL = [(0.2, 0.5, 1.5), (0.55, 1.0, 0.8), (1.1, 1.5, 0.5), (1.6, 1.75, 0.95), (1.55, 1.6, 1.8), (1.1, 1.2, 2.0), (0.95, 1.05, 1.55)]
TAIL_R = [0.5, 0.42, 0.36, 0.3, 0.24, 0.15, 0.05]
# Rest pose = the R15 arm hanging: the thief arm runs along it and hooks inward below the hand.
ARM = ((-1.02, -0.1, 3.9), [(-1.4, -0.2, 3.45), (-1.55, -0.3, 2.75), (-1.55, -0.55, 2.05), (-1.3, -0.95, 1.65), (-1.0, -1.1, 1.8)])
NUB = ((1.05, -0.12, 3.75), (1.42, -0.35, 3.4))


def body_ctrl():
    ctrl, radii = g2.head_ctrl(0.35)
    n_head = len(ctrl)
    ctrl += [(0.05, 0.15, 2.85), (0.08, 0.18, 2.42), (0.1, 0.2, 2.05)] + TAIL
    radii += [0.95, 0.4, 0.66] + TAIL_R
    return ctrl, radii, n_head


def open_rig():
    bpy.ops.wm.open_mainfile(filepath=rf.TEMPLATE)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Ghost_RigFit_Rig"
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    knots = [Vector(TAIL[0]), Vector(TAIL[2]), Vector(TAIL[4]), Vector(TAIL[6])]
    parent = eb["LowerTorso"]
    for i in range(3):
        b = eb.new(f"X_Tail_0{i + 1}")
        b.head, b.tail = knots[i], knots[i + 1]
        b.parent = parent
        b.use_connect = i > 0
        b.use_deform = True
        parent = b
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    for obj in bpy.data.collections["SS_Reference_DoNotExport"].objects:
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


def part(name, build):
    bm = bmesh.new()
    build(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    mats = []
    for p in mesh.polygons:
        p.use_smooth = True
        mats.append(p.material_index)
        c = Vector(g2.PAL[p.material_index][1])
        for li in p.loop_indices:
            rgb = c
            if p.material_index == g2.BODY:
                z = mesh.vertices[mesh.loops[li].vertex_index].co.z
                rgb = c.lerp(Vector(g2.PAL[g2.UNDER][1]), w3.smoothstep(2.9, 1.5, z))
            col.data[li].color = (*rgb, 1.0)
    mesh.color_attributes.active_color = col
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["src_mats"] = mats
    return obj


def build_body(bm, expr="sly"):
    ctrl, radii, n_head = body_ctrl()
    g2.taffy(bm, ctrl, radii, (n_head + 1) / (len(ctrl) - 1), twist=0.24, pleats=4)
    tree = g2.BVHTree.FromBMesh(bm)
    g2.face(bm, tree, 4.6 - 0.035, 0.5, big=1.1, expr=expr)


def build_arm(bm):
    g2.thief_arm(bm, *ARM)


def build_nub(bm):
    g2.nub(bm, *NUB)


def body_weights():
    ctrl, _radii, n_head = body_ctrl()
    last = len(ctrl) - 1
    t_belly, t_pinch, t_flare = (n_head - 1) / last, (n_head + 1) / last, (n_head + 2) / last
    t_tail = (n_head + 3) / last
    k = [t_tail, (n_head + 5) / last, (n_head + 7) / last, 1.0]  # tail knots: X_Tail_01..03 heads + tip
    keys = [(t_belly, {"UpperTorso": 1.0}), (t_pinch, {"UpperTorso": 0.5, "LowerTorso": 0.5}), (t_flare, {"LowerTorso": 1.0}),
            (k[0], {"LowerTorso": 0.7, "X_Tail_01": 0.3}), (k[0] + 0.04, {"X_Tail_01": 1.0}), (k[1] - 0.03, {"X_Tail_01": 1.0}),
            (k[1] + 0.03, {"X_Tail_02": 1.0}), (k[2] - 0.03, {"X_Tail_02": 1.0}), (k[2] + 0.03, {"X_Tail_03": 1.0})]

    def upper(co):
        h = 0.65 * w3.smoothstep(4.5, 5.5, co.z)  # the crown follows Head a little: the face can track
        return {"Head": h, "UpperTorso": 1 - h}

    def fn(co, mat, t):
        if mat != g2.BODY or t <= t_belly:
            w = upper(co)
        else:
            w = rf.keyed(t, keys)
        if t_flare - 0.02 < t < k[0] + 0.06 and mat == g2.BODY:  # keep-alive: the legs barely touch the tail root
            side = "Left" if co.x > 0.1 else "Right"
            for bone, x in ((f"{side}UpperLeg", 0.04), (f"{side}LowerLeg", 0.02), (f"{side}Foot", 0.02)):
                w[bone] = w.get(bone, 0) + x
        return w

    return fn


def arm_weights():
    keys = [(0.0, {"UpperTorso": 1.0}), (0.1, {"UpperTorso": 0.5, "RightUpperArm": 0.5}), (0.25, {"RightUpperArm": 1.0}),
            (0.42, {"RightUpperArm": 0.5, "RightLowerArm": 0.5}), (0.6, {"RightLowerArm": 1.0}), (0.75, {"RightLowerArm": 0.4, "RightHand": 0.6}),
            (0.85, {"RightHand": 1.0})]

    return keys



def nub_weights(co, mat, t):
    a = 0.6 * w3.smoothstep(0.25, 1.0, t)  # the nub mostly rides the torso: the hidden arm swings far
    w = {"UpperTorso": 1 - a, "LeftUpperArm": a}
    if t > 0.8 or t == 0.0:
        w.update({"LeftLowerArm": 0.06, "LeftHand": 0.04})  # keep-alive for the hidden forearm
    return w


# Poses (poses.py world directions). "__tail__": (forward, side) degrees per X_Tail bone on top;
# + forward tips the curl toward the front, + side toward +X.
THIEF_IDLE = {"RightUpperArm": (-0.45, -0.25, -0.86), "RightLowerArm": (-0.15, -0.6, -0.79), "RightHand": (0.2, -0.75, -0.6)}
NUB_IDLE = {"LeftUpperArm": (0.55, -0.35, -0.75), "LeftLowerArm": (0.2, -0.7, -0.68)}
G_POSES = {
    "rest": {},
    "idle": poses.merge(THIEF_IDLE, NUB_IDLE, {"__tail__": [(0, 0), (-4, 3), (-6, 6)]}),
    "locomotion": poses.merge(NUB_IDLE, {"UpperTorso": ((0, -0.35, 0.94), 0), "LowerTorso": ((0, -0.18, 0.98), 0),
                                         "RightUpperArm": (-0.4, 0.35, -0.85), "RightLowerArm": (-0.2, 0.2, -0.96),
                                         "__tail__": [(-12, 0), (-14, -4), (-16, -8)]}),
    "carry": poses.merge(NUB_IDLE, {"UpperTorso": (0, 0.06, 0.998), "RightUpperArm": (-0.85, -0.2, 0.48),
                                    "RightLowerArm": (-0.35, -0.35, 0.87), "RightHand": ((0.15, -0.3, 0.94), -60),
                                    "__tail__": [(0, 0), (-3, 4), (-5, 6)]}),
    "throw": poses.merge(NUB_IDLE, {"UpperTorso": (0, -0.3, 0.95), "RightUpperArm": (-0.3, -0.75, -0.6),
                                    "RightLowerArm": (-0.1, -0.95, -0.3), "__tail__": [(-6, 0), (-8, 3), (-10, 5)]}),
    "phase_anticipation": poses.merge({"UpperTorso": (0, 0.25, 0.97), "LowerTorso": ((0, 0.12, 0.99), 0),
                                       "RightUpperArm": (-0.3, 0.2, -0.93), "RightLowerArm": (0.3, -0.4, -0.87),
                                       "LeftUpperArm": (0.3, 0.2, -0.93), "__tail__": [(18, 0), (22, 6), (26, 10)]}),
    "phase_glide": poses.merge({"__root__": ((0, 0, 0.25), 0), "UpperTorso": ((0, -0.33, 0.94), 0), "LowerTorso": ((0, -0.3, 0.95), 0),
                                "RightUpperArm": (-0.25, 0.55, -0.8), "RightLowerArm": (-0.1, 0.75, -0.65),
                                "LeftUpperArm": (0.25, 0.55, -0.8), "__tail__": [(-25, 0), (-28, -4), (-30, -8)]}),
    "hit": poses.merge({"UpperTorso": (0, 0.38, 0.92), "RightUpperArm": (-0.72, 0.38, -0.58), "RightLowerArm": (-0.62, 0.3, -0.2),
                        "LeftUpperArm": (0.72, 0.38, -0.58), "__tail__": [(15, -6), (12, -10), (10, -12)]}),
    "ragdoll": poses.merge({"__root__": ((0.3, 0.9, -2.2), 0, (-78, 0, 25)), "UpperTorso": ((0.25, 0.55, 0.8), 20),
                            "RightUpperArm": (-0.9, -0.3, 0.3), "RightLowerArm": (-0.6, -0.7, 0.4),
                            "LeftUpperArm": (0.95, 0.3, -0.1), "LeftLowerArm": (0.9, -0.2, 0.4)},
                           poses.legs((0.55, -0.7, -0.45), (0.4, 0.2, -0.9), (-0.3, -0.3, -0.9), (-0.2, 0.5, -0.85)),
                           {"__tail__": [(-10, 8), (14, 6), (18, 4)]}),
    "getup": poses.merge({"__root__": ((0, 0, -0.85), 0), "UpperTorso": (0, -0.55, 0.84), "RightUpperArm": (-0.35, -0.55, -0.76),
                          "RightLowerArm": (-0.1, -0.35, -0.93), "LeftUpperArm": (0.35, -0.55, -0.76)},
                         poses.legs((0.2, -0.75, -0.62), (0.1, 0.55, -0.83)), {"__tail__": [(8, 0), (10, 0), (12, 0)]}),
}
G_POSES["throw_tail_fwd"] = dict(G_POSES["throw"], __tail__=[(15, 0), (15, 0), (15, 0)])  # worst case for the carry zone


def apply_pose(arm, name):
    spec = {k: v for k, v in G_POSES[name].items() if k != "__tail__"}
    poses.POSES["ghost_" + name] = spec
    poses.apply("ghost_" + name, arm)
    for i, (fwd, side) in enumerate(G_POSES[name].get("__tail__", [])):
        pb = arm.pose.bones[f"X_Tail_0{i + 1}"]
        q = Quaternion(Vector((0, 1, 0)), math.radians(side)) @ Quaternion(Vector((1, 0, 0)), math.radians(fwd))
        poses.rotate_about(pb, q, pb.head.copy())
        bpy.context.view_layer.update()


def main():
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    w3.DETAIL = 0.6
    poses.ORDER.extend(["X_Tail_01", "X_Tail_02", "X_Tail_03"])
    os.makedirs(TILES, exist_ok=True)
    arm = open_rig()
    body = part("SS_Ghost_Body", build_body)
    tarm = part("SS_Ghost_ThiefArm", build_arm)
    nub = part("SS_Ghost_Nub", build_nub)
    rf.assign(body, arm, body_weights())
    st = tarm.data.attributes["st"].data
    for i, p in enumerate(tarm.data.attributes["piece"].data):
        if p.value == 21:
            st[i].value = -1.0  # the mitt and fingers: rigid on RightHand
    keys = arm_weights()
    rf.assign(tarm, arm, lambda co, mat, t: {"RightHand": 1.0} if t < 0 else rf.keyed(t, keys))
    rf.assign(nub, arm, nub_weights)
    skin = [body, tarm, nub]
    for o in skin:
        o.data.calc_loop_triangles()
    print("TRIS", sum(len(o.data.loop_triangles) for o in skin))
    refs = list(bpy.data.collections["SS_Reference_DoNotExport"].objects)
    for name in G_POSES:
        apply_pose(arm, name)
        g, who, carry = rf.carry_gap(skin, arm)
        print(f"CLEAR pose={name:20s} gap={g:5.2f} {'OK' if g >= 0 else 'COLLIDE'} nearest={who}")
        if os.environ.get("SS_NO_RENDER"):
            continue
        pumpkin = rf.sphere("Pumpkin", carry, 1.25, (0.95, 0.42, 0.05))
        rf.setup_render(560, 720)
        rf.ortho_cam("Cam_Q", (-11, -12, 7.5), (0, 0, 4.0), 11.5)
        rf.bv_render(os.path.join(TILES, f"gf_{name}_q.png"))
        if name in ("rest", "locomotion", "carry", "phase_glide", "hit", "getup"):
            pumpkin.hide_render = True
            for r in refs:
                r.hide_render = r.name == "SS_Ref_Hull"
            rf.setup_render(560, 720, xray=True)
            rf.ortho_cam("Cam_X", (0, -14, 3.6), (0, 0, 3.6), 9.0)
            rf.bv_render(os.path.join(TILES, f"gx_{name}_front.png"))
            rf.ortho_cam("Cam_XS", (-14, 0, 3.6), (0, 0, 3.6), 9.0)
            rf.bv_render(os.path.join(TILES, f"gx_{name}_side.png"))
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
    print("SAVED", OUT)


if __name__ == "__main__":
    main()
