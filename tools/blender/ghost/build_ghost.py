"""Ghost default skin builder (production track). Background Blender only:

  blender -b --factory-startup --python tools/blender/ghost/build_ghost.py

Builds R2H "Pull Hook" at production density on the gameplay rig (weights from ghost_rigfit.py)
and adds the face rig. Two meshes so Phase can fade the body while the face stays opaque:
  SS_Ghost_Default_Body  (taffy body + thief arm + nub; M_Ghost_Default_Body)
  SS_Ghost_Default_Face  (carved sockets, luminous irises, mouth; M_Ghost_Default_Face, emissive irises)
Face rig (Roblox bones carry no scale, so expression is edge and plate motion):
  X_Eye_L/R (UpperTorso): tilt the whole eye;  X_Lid_L/R (children): pull the socket's and the iris's
  upper edge down (squint) or up (wide);  X_Iris_L/R (children): the glance;  X_Mouth (UpperTorso):
  the mouth's lower edge opens.
Renders expression and key-pose tiles to SS_TILES; saves art/blender/monsters/ghost/default/SS_Ghost_Default.blend.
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
import build_witch as bw  # noqa: E402
import ghost_rigfit as gr  # noqa: E402
import ghost_round2 as g2  # noqa: E402
import poses  # noqa: E402
import witch_rigfit as rf  # noqa: E402
import witch_round3 as w3  # noqa: E402

OUT = os.path.join(rf.REPO, "art", "blender", "monsters", "ghost", "default", "SS_Ghost_Default.blend")
TILES = rf.TILES
FACE_Z = 4.6 - 0.035
SAMPLES = 6  # spline samples per span: the triangle budget


def build_body(bm):
    ctrl, radii, n_head = gr.body_ctrl()
    g2.taffy(bm, ctrl, radii, (n_head + 1) / (len(ctrl) - 1), twist=0.24, pleats=4, samples=SAMPLES)


def build_face(bm, expr="sly"):
    tmp = bmesh.new()
    build_body(tmp)
    tree = g2.BVHTree.FromBMesh(tmp)
    w3.snap(bm)  # create the custom layers before any piece
    g2.face(bm, tree, FACE_Z, 0.5, big=1.1, expr=expr)
    tmp.free()


def centers(obj):
    piece = bw.attr(obj, "piece")
    out = {}
    for pid in (1, 2, 5):
        pts = [obj.data.vertices[i].co for i, p in enumerate(piece) if p == pid]
        out[pid] = sum(pts, Vector()) / len(pts)
    return out


def add_face_bones(arm, c):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones

    def bone(name, parent, head):
        b = eb.new(name)
        b.head, b.tail = head, head + Vector((0, -0.2, 0))
        b.parent = eb[parent]
        b.use_deform = True

    for side, pid in (("L", 1), ("R", 2)):
        bone(f"X_Eye_{side}", "UpperTorso", c[pid])
        bone(f"X_Lid_{side}", f"X_Eye_{side}", c[pid] + Vector((0, 0, 0.2)))
        bone(f"X_Iris_{side}", f"X_Eye_{side}", c[pid] - Vector((0, 0.05, 0)))
    bone("X_Mouth", "UpperTorso", c[5])
    bpy.ops.object.mode_set(mode="OBJECT")


def face_weights(face):
    piece, cs, cup = bw.attr(face, "piece"), bw.attr(face, "cs"), bw.attr(face, "cup")

    def fn(i):
        p = piece[i]
        if p in (1, 2, 3, 4):
            side = "L" if p in (1, 3) else "R"
            lid = ((cs[i] + 1) / 2) ** 1.5  # proportional to height: a squash, edges never cross
            base = f"X_Eye_{side}" if p in (1, 2) else f"X_Iris_{side}"
            return {f"X_Lid_{side}": lid, base: 1 - lid}
        if p == 5:
            if cup[i]:
                return {"UpperTorso": 1.0}
            g = math.sqrt(max(0.0, 1 - cs[i] ** 2))
            return {"X_Mouth": g, "UpperTorso": 1 - g}
        return {"UpperTorso": 1.0}

    return fn


# ---- acting ---------------------------------------------------------------------------------------
# lid: studs (+ opens, - squints); glance: studs along x (both irises the same way); tilt: degrees
# (+ lifts the inner end); mouth: studs the lower edge drops.
EXPR = {
    "sly": dict(),
    "thief": dict(lid=(-0.1, -0.12), glance=0.07, tilt=(-6, -6)),
    "phase": dict(lid=(0.08, 0.1), glance=0.0, tilt=(4, 4), mouth=0.14),
    "grab": dict(lid=(-0.03, -0.02), glance=-0.08, tilt=(-3, -3), mouth=0.06),
    "hit": dict(lid=(-0.16, -0.06), glance=0.0, tilt=(8, 6), mouth=0.1),
    "victory": dict(lid=(-0.07, -0.07), glance=0.0, tilt=(5, 5), mouth=0.12),
}


def move(pb, m):
    pb.matrix = m @ pb.matrix
    bpy.context.view_layer.update()


def apply_face(arm, name):
    e = EXPR[name]
    pose = arm.pose.bones
    for k, side in enumerate(("L", "R")):
        eye = pose[f"X_Eye_{side}"]
        tilt = e.get("tilt", (0, 0))[k]
        if tilt:
            poses.rotate_about(eye, Quaternion(Vector((0, 1, 0)), math.radians(tilt * (-1 if side == "L" else 1))), eye.head.copy())
            bpy.context.view_layer.update()
        if e.get("lid"):
            move(pose[f"X_Lid_{side}"], Matrix.Translation((0, 0, e["lid"][k])))
        if e.get("glance"):
            move(pose[f"X_Iris_{side}"], Matrix.Translation((e["glance"], 0, 0)))
    if e.get("mouth"):
        move(pose["X_Mouth"], Matrix.Translation(Vector((0, -0.3, -1)).normalized() * e["mouth"]))


def finalize(arm, body, tarm, nub, face):
    for o in (body, tarm, nub, face):
        if "src_mats" in o:
            del o["src_mats"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in (body, tarm, nub):
        o.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = body.data.name = "SS_Ghost_Default_Body"
    face.name = face.data.name = "SS_Ghost_Default_Face"
    for o, mat in ((body, "M_Ghost_Default_Body"), (face, "M_Ghost_Default_Face")):
        m = bpy.data.materials.get(mat) or bpy.data.materials.new(mat)
        mats = [p.material_index for p in o.data.polygons]
        o.data.materials.clear()
        o.data.materials.append(m)
        reg = o.data.attributes.new("region", "INT", "FACE")
        for p, r in zip(o.data.polygons, mats):
            reg.data[p.index].value = r
            p.material_index = 0
    return body, face


SOCKETS = [  # name, bone, offset from the bone head
    ("HatAttachment", "Head", (0, 0.0, 1.75)),  # the crown top
    ("FaceFrontAttachment", "UpperTorso", (0, -1.4, 1.95)),
    ("BodyBackAttachment", "UpperTorso", (0, 1.45, 1.4)),
    ("SS_TrailTop", "UpperTorso", (0, 1.3, 2.6)),
    ("SS_TrailBottom", "X_Tail_03", (0, 0, 0)),  # the curl: Phase echoes trail from the tail
    ("SS_VFX_Cast", "RightHand", (0.2, -1.0, -0.75)),  # the thief mitt
    ("SS_VFX_Core", "UpperTorso", (0, 0.0, 1.4)),  # the body's centre: the inner glow lives here
]


def main():
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    w3.DETAIL = 0.55
    poses.ORDER.extend(["X_Tail_01", "X_Tail_02", "X_Tail_03"])
    os.makedirs(TILES, exist_ok=True)
    arm = gr.open_rig()
    body = gr.part("SS_Ghost_Body", build_body)
    face = gr.part("SS_Ghost_Face", build_face)
    tarm = gr.part("SS_Ghost_ThiefArm", gr.build_arm)
    nub = gr.part("SS_Ghost_Nub", gr.build_nub)
    rf.assign(body, arm, gr.body_weights())
    st = tarm.data.attributes["st"].data
    for i, p in enumerate(tarm.data.attributes["piece"].data):
        if p.value == 21:
            st[i].value = -1.0
    keys = gr.arm_weights()
    rf.assign(tarm, arm, lambda co, mat, t: {"RightHand": 1.0} if t < 0 else rf.keyed(t, keys))
    rf.assign(nub, arm, gr.nub_weights)
    rf.assign(face, arm, lambda co, mat, t: {"UpperTorso": 1.0})
    add_face_bones(arm, centers(face))
    bw.reweight(face, face_weights(face))
    rf.SOCKETS[:] = SOCKETS
    rf.sockets(arm)
    body, face = finalize(arm, body, tarm, nub, face)
    for o in (body, face):
        o.data.calc_loop_triangles()
    print("TRIS", sum(len(o.data.loop_triangles) for o in (body, face)))

    if not os.environ.get("SS_NO_RENDER"):
        rf.setup_render(520, 380)
        for name in EXPR:
            gr.apply_pose(arm, "rest")
            apply_face(arm, name)
            rf.ortho_cam("Cam_Face", (0, -12, FACE_Z - 0.2), (0, 0, FACE_Z - 0.2), 2.8)
            bw.render(os.path.join(TILES, f"gfx_{name}.png"))
        rf.setup_render(560, 720)
        for body_pose, face_pose in (("idle", "sly"), ("locomotion", "thief"), ("carry", "victory"), ("phase_anticipation", "grab"),
                                     ("phase_glide", "phase"), ("hit", "hit")):
            gr.apply_pose(arm, body_pose)
            apply_face(arm, face_pose)
            rf.ortho_cam("Cam_K", (9, -12, 7.0), (0, 0, 3.6), 10.5)  # front-left: the tail side
            bw.render(os.path.join(TILES, f"gkey_{body_pose}.png"))

    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    ref = bpy.data.collections["SS_Reference_DoNotExport"]
    for obj in list(ref.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(ref)
    for cam in [o for o in bpy.data.objects if o.type == "CAMERA"]:
        bpy.data.objects.remove(cam, do_unlink=True)
    arm.name = "SS_Ghost_Default_Rig"
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("SAVED", OUT)


if __name__ == "__main__":
    main()
