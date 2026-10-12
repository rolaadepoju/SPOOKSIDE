"""Skeleton rig-fit blockout: the Round 2b winner (D Maw Bruiser) on the production gameplay rig.

Background Blender only:
  blender -b --factory-startup --python tools/blender/skeleton/skeleton_rigfit.py

- Opens the frozen rig template, keeps the R15 reference parts (bone-parented, never exported) for
  the X-ray coverage renders, and adds X_Jaw (depth 2) under Head: the lantern jaw is the signature
  and the main expression and Rattle Apart piece.
- Rebuilds D around the R15 REST skeleton: every chunk is centred on its own bone and every joint
  gap sits on a bone joint, so each chunk rides exactly one bone (rigid weights: nothing stretches,
  the gaps open and close with the joints). The knuckle-walking stance is an idle POSE (torso
  pitched, knees bent, long arms forward), and the oversized fists hang below the hand bones near
  knee height even at rest.
- Poses the rig through the rig-fit suite plus Rattle Apart brace and an extreme ragdoll, measures
  the carry gap in every pose and writes pose and R15 X-ray contact sheets.

Outputs: CLEAR lines, art/renders/skeleton/rigfit_poses.png and rigfit_xray.png, saved
art/blender/monsters/skeleton/explore/SS_Skeleton_RigFit_Blockout.blend (rest pose).
"""

import math
import os
import sys
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
import poses  # noqa: E402
import skeleton_round2 as sk  # noqa: E402
import witch_rigfit as rf  # noqa: E402

w3 = sk.w3
REPO = sk.REPO
OUT = os.path.join(REPO, "art", "blender", "monsters", "skeleton", "explore", "SS_Skeleton_RigFit_Blockout.blend")
RENDERS = sk.RENDERS
TILES = os.environ.get("SS_TILES", os.path.join(tempfile.gettempdir(), "ss_skeleton_tiles"))

SKULL_C = Vector((0.0, -0.55, 5.05))  # forward of the barrel so the jaw can swing clear of the chest
DOME = (1.1, 1.0, 0.95)
JAW = (1.05, 0.56, 0.42, 0.14, 0.5, 0.08, 4)  # w, d, h, drop, jut, skew, roll


def jaw_center():
    jw, jd, jh, drop, jut, skew, _ = JAW
    return Vector((SKULL_C.x + skew, SKULL_C.y - jut, SKULL_C.z - DOME[2] - drop - jh))


def jaw_hinge():
    """At the jaw's top-back corner: opening drops the chin forward-down instead of swinging the
    jaw back into the chest."""
    return jaw_center() + Vector((0, JAW[1] * 0.85, JAW[2] * 0.9))


# ---- rig ----------------------------------------------------------------------------------------

def open_rig():
    bpy.ops.wm.open_mainfile(filepath=rf.TEMPLATE)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Skeleton_RigFit_Rig"
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    jaw = eb.new("X_Jaw")
    jaw.head = jaw_hinge()
    jaw.tail = jaw_center() + Vector((0, -0.4, 0))  # points forward-down along the jaw
    jaw.parent = eb["Head"]
    jaw.use_deform = True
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


# ---- geometry (rest pose) -----------------------------------------------------------------------

def skull_parts():
    head, jaw = bmesh.new(), bmesh.new()
    sk.rskull(head, SKULL_C, DOME, -6, (1.02, 0.3, 0.24, 5),
              [(0.42, -0.05, 0.26, 0.17, 12), (0.4, 0.02, 0.28, 0.25, -5)], (1.0, 0.78), JAW,
              look=(0.03, 0.0), missing=4, jaw_bm=jaw)
    return head, jaw


def torso(bm):
    sk.rbarrel(bm, (0, 0.24, 3.42), 1.15, 0.86, 1.55, [(0.5, 0.5, 0.42, 5.86), (-0.08, 0.5, 0.42, 5.86), (-0.6, 0.38, 0.6, 5.1)],
               lean=-0.1)
    sk.slab(bm, (1.2, 0.05, 4.16), (0.5, 0.46, 0.34), sk.BONE, p=0.75)  # shoulder caps: the left one higher
    sk.slab(bm, (-1.18, 0.05, 4.06), (0.52, 0.48, 0.34), sk.BONE, p=0.75)


def pelvis(bm):
    sk.slab(bm, (0, 0.1, 2.2), (0.8, 0.52, 0.3), sk.SHADE, p=0.75, taper=(0.25, 0))
    sk.slab(bm, (0, 0.38, 2.56), (0.24, 0.22, 0.14), sk.SHADE, p=0.75)  # the waist vertebra


def upper_arm(s):
    return lambda bm: sk.bone(bm, (1.08 * s, 0, 3.92), (1.42 * s, 0, 3.4), 0.3, flare=0.12, round_caps=True)


def lower_arm(s, r):
    return lambda bm: sk.bone(bm, (1.47 * s, -0.02, 3.1), (1.47 * s, -0.06, 2.52), r, flare=0.1, squash=0.8, round_caps=True)


def fist(s, size):
    return lambda bm: sk.fist(bm, (1.5 * s, -0.16, 1.98), size, fwd=(0, -1, -0.6), p=0.75)


def upper_leg(s):
    return lambda bm: sk.bone(bm, (0.5 * s, 0.05, 2.0), (0.5 * s, 0.02, 1.43), 0.32, flare=0.06, round_caps=True)


def lower_leg(s):
    return lambda bm: sk.bone(bm, (0.5 * s, 0.02, 1.12), (0.5 * s, 0.05, 0.48), 0.34, flare=0.06, round_caps=True)


def foot(s):
    return lambda bm: sk.slab(bm, (0.5 * s, -0.12, 0.24), (0.46, 0.64, 0.24), sk.BONE, p=0.72, taper=(0.0, -0.15))


def part(name, bm_or_fn, bone):
    bm = bm_or_fn if isinstance(bm_or_fn, bmesh.types.BMesh) else bmesh.new()
    if not isinstance(bm_or_fn, bmesh.types.BMesh):
        bm_or_fn(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p in mesh.polygons:
        p.use_smooth = True
        c = sk.PAL[p.material_index][1]
        for li in p.loop_indices:
            col.data[li].color = (*c, 1.0)
        p.material_index = 0
    mesh.color_attributes.active_color = col
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["bone"] = bone
    return obj


def rigid(obj, arm):
    g = obj.vertex_groups.new(name=obj["bone"])
    g.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    obj.parent = arm
    obj.modifiers.new("Armature", "ARMATURE").object = arm


SOCKETS = [  # cosmetic sockets (rig contract): name, bone, offset from the bone head (rest)
    ("HatAttachment", "Head", (0, SKULL_C.y, SKULL_C.z + DOME[2] - 4.29)),  # top of the skull dome
    ("FaceFrontAttachment", "Head", (0, SKULL_C.y - DOME[1], SKULL_C.z - 4.29 - 0.05)),
    ("BodyBackAttachment", "UpperTorso", (0, 1.15, 1.0)),
    ("SS_TrailTop", "UpperTorso", (0, 1.0, 1.61)),
    ("SS_TrailBottom", "LowerTorso", (0, 0.6, -0.24)),
    ("SS_VFX_Cast", "RightHand", (-0.03, -0.16, -0.48)),  # the big right fist
    ("SS_VFX_Core", "UpperTorso", (0, 0.15, 0.83)),  # inside the barrel
]


# ---- poses --------------------------------------------------------------------------------------
# World directions per bone (X = character left, -Y forward, Z up). "__face__" = (jaw open deg, 0, 0).

KNUCKLE = poses.merge(poses.arms((0.35, -0.38, -0.86), (0.05, -0.45, -0.89), hand_l=(0.0, -0.6, -0.8)),
                      poses.legs((0.06, -0.35, -0.94), (0.0, 0.3, -0.95)))
S_POSES = {
    "rest": {},
    "idle": poses.merge(KNUCKLE, {"__root__": ((0, 0, -0.1), 0), "UpperTorso": (0, -0.34, 0.94), "Head": (0, -0.05, 1)}),
    "run": poses.merge({"__root__": ((0, 0, -0.05), 0), "UpperTorso": ((0, -0.5, 0.87), -6), "Head": (0, -0.15, 0.99),
                        "LeftUpperArm": (0.3, 0.45, -0.84), "LeftLowerArm": (0.05, 0.1, -0.99),
                        "RightUpperArm": (-0.3, -0.75, -0.6), "RightLowerArm": (-0.05, -0.85, -0.52)},
                       poses.legs((0, -0.6, -0.8), (0, 0.15, -0.99), (0, 0.4, -0.92), (0, 0.75, -0.66))),
    "carry": poses.merge(KNUCKLE, {"UpperTorso": (0, -0.1, 0.99), "Head": (0, 0.05, 1),
                                   "RightUpperArm": (-0.5, -0.45, 0.74), "RightLowerArm": (-0.1, -0.2, 0.97),
                                   "RightHand": (0.05, -0.1, 0.99)}),
    "throw": poses.merge(KNUCKLE, {"UpperTorso": (0, -0.4, 0.92), "RightUpperArm": (-0.3, -0.8, -0.52),
                                   "RightLowerArm": (-0.1, -0.95, -0.3)}),
    "rattle_brace": poses.merge(poses.legs((0.15, -0.6, -0.78), (0, 0.6, -0.8)),
                                {"__root__": ((0, 0, -0.5), 0), "UpperTorso": (0, -0.5, 0.87), "Head": (0, -0.3, 0.95),
                                 "LeftUpperArm": (0.25, -0.75, -0.6), "LeftLowerArm": (-0.55, -0.6, 0.55),
                                 "RightUpperArm": (-0.25, -0.75, -0.6), "RightLowerArm": (0.55, -0.6, 0.55),
                                 "__face__": (8, 0, 0)}),
    "hit": poses.merge({"UpperTorso": (0, 0.38, 0.92), "Head": ((0.25, 0.3, 0.92), 15),
                        "RightUpperArm": (-0.72, 0.38, -0.58), "RightLowerArm": (-0.62, 0.3, -0.2),
                        "LeftUpperArm": (0.72, 0.38, -0.58), "LeftLowerArm": (0.62, 0.3, -0.2), "__face__": (22, 0, 0)}),
    "ragdoll": poses.merge({"__root__": ((0.3, 0.9, -2.2), 0, (-78, 0, 25)), "UpperTorso": ((0.25, 0.55, 0.8), 20),
                            "RightUpperArm": (-0.9, -0.3, 0.3), "RightLowerArm": (-0.6, -0.7, 0.4),
                            "LeftUpperArm": (0.95, 0.3, -0.1), "LeftLowerArm": (0.9, -0.2, 0.4), "__face__": (28, 0, 0)},
                           poses.legs((0.55, -0.7, -0.45), (0.4, 0.2, -0.9), (-0.3, -0.3, -0.9), (-0.2, 0.5, -0.85))),
    "ragdoll_extreme": poses.merge({"__root__": ((0.2, 0.6, -2.3), 0, (-88, 10, -30)), "UpperTorso": ((-0.3, 0.6, 0.74), 25),
                                    "Head": ((0.6, 0.3, 0.74), 40),
                                    "RightUpperArm": (-0.25, 0.0, 0.97), "RightLowerArm": (0.6, -0.4, 0.69),
                                    "LeftUpperArm": (0.2, 0.0, 0.98), "LeftLowerArm": (-0.7, 0.3, 0.65), "__face__": (35, 0, 0)},
                                   poses.legs((0, -0.75, -0.66), (0, 0.2, -0.98), (0, 0.7, -0.71), (0, 0.9, -0.43))),
    "getup": poses.merge({"__root__": ((0, 0, -0.85), 0), "UpperTorso": (0, -0.55, 0.84), "RightUpperArm": (-0.35, -0.55, -0.76),
                          "RightLowerArm": (-0.1, -0.35, -0.93), "LeftUpperArm": (0.35, -0.55, -0.76), "LeftLowerArm": (0.1, -0.35, -0.93)},
                         poses.legs((0.2, -0.75, -0.62), (0.1, 0.55, -0.83))),
}
S_POSES["carry_wobble"] = dict(S_POSES["carry"], Head=((0.15, -0.25, 0.96), 10))  # worst case for the carry zone


def apply_pose(arm, name):
    poses.POSES["skel_" + name] = S_POSES[name]
    poses.apply("skel_" + name, arm)


def contact_sheet(paths, cols, out):
    imgs = [bpy.data.images.load(p) for p in paths]
    w, h = imgs[0].size
    rows = math.ceil(len(imgs) / cols)
    sheet = np.ones((rows * h, cols * w, 4), dtype=np.float32)
    for i, img in enumerate(imgs):
        px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
        r, c = rows - 1 - i // cols, i % cols  # Blender images are bottom-up
        sheet[r * h:(r + 1) * h, c * w:(c + 1) * w] = px
    res = bpy.data.images.new(os.path.basename(out), cols * w, rows * h, alpha=True)
    res.pixels = sheet.ravel()
    res.filepath_raw = out
    res.file_format = "PNG"
    res.save()
    print("SHEET", out)


def main():
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    w3.DETAIL = 0.6
    poses.ORDER.append("X_Jaw") if "X_Jaw" not in poses.ORDER else None
    os.makedirs(TILES, exist_ok=True)
    arm = open_rig()
    head_bm, jaw_bm = skull_parts()
    skin = [part("SS_Skel_Skull", head_bm, "Head"), part("SS_Skel_Jaw", jaw_bm, "X_Jaw"),
            part("SS_Skel_Barrel", torso, "UpperTorso"), part("SS_Skel_Pelvis", pelvis, "LowerTorso")]
    for s, side in ((1, "Left"), (-1, "Right")):
        big = s < 0  # the character's right fist is the big one
        skin += [part(f"SS_Skel_{side}UpperArm", upper_arm(s), f"{side}UpperArm"),
                 part(f"SS_Skel_{side}LowerArm", lower_arm(s, 0.4 if big else 0.36), f"{side}LowerArm"),
                 part(f"SS_Skel_{side}Fist", fist(s, (0.72, 0.6, 0.64) if big else (0.62, 0.54, 0.56)), f"{side}Hand"),
                 part(f"SS_Skel_{side}UpperLeg", upper_leg(s), f"{side}UpperLeg"),
                 part(f"SS_Skel_{side}LowerLeg", lower_leg(s), f"{side}LowerLeg"),
                 part(f"SS_Skel_{side}Foot", foot(s), f"{side}Foot")]
    for o in skin:
        rigid(o, arm)
        o.data.calc_loop_triangles()
    print("TRIS", sum(len(o.data.loop_triangles) for o in skin), "PARTS", len(skin))
    rf.SOCKETS = SOCKETS
    rf.sockets(arm)
    refs = list(bpy.data.collections["SS_Reference_DoNotExport"].objects)
    q_tiles, x_tiles = [], []
    for name in S_POSES:
        apply_pose(arm, name)
        g, who, carry = rf.carry_gap(skin, arm)
        print(f"CLEAR pose={name:16s} gap={g:5.2f} {'OK' if g >= 0 else 'COLLIDE'} nearest={who}")
        if os.environ.get("SS_NO_RENDER"):
            continue
        pumpkin = rf.sphere("Pumpkin", carry, 1.25, (0.95, 0.42, 0.05))
        rf.setup_render(480, 640)
        rf.ortho_cam("Cam_Q", (-10, -11, 6.8), (0, 0, 3.6), 10.5)
        q_tiles.append(os.path.join(TILES, f"sk_{name}_q.png"))
        rf.bv_render(q_tiles[-1])
        if name in ("rest", "idle", "run", "carry", "hit", "getup"):
            pumpkin.hide_render = True
            for r in refs:
                r.hide_render = r.name == "SS_Ref_Hull"
            rf.setup_render(480, 640, xray=True)
            for tag, loc in (("front", (0, -14, 3.4)), ("side", (-14, 0, 3.4))):
                rf.ortho_cam("Cam_X" + tag, loc, (0, 0, 3.4), 8.5)
                x_tiles.append(os.path.join(TILES, f"skx_{name}_{tag}.png"))
                rf.bv_render(x_tiles[-1])
            for r in refs:
                r.hide_render = True
        bpy.data.objects.remove(pumpkin, do_unlink=True)
    if q_tiles:
        contact_sheet(q_tiles, 6, os.path.join(RENDERS, "rigfit_poses.png"))
        contact_sheet(x_tiles, 6, os.path.join(RENDERS, "rigfit_xray.png"))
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
