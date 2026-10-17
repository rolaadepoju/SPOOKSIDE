"""Gargoyle rig: the frozen gameplay rig + X_Wing / X_WingFold bones (background Blender only).

  blender -b --factory-startup --python tools/blender/gargoyle/rig_gargoyle.py

Opens art/blender/rig/SS_Rig_Reference.blend (contract skeleton unchanged), appends the baked body and eyes from
art/blender/monsters/gargoyle/default/SS_Gargoyle_Mesh_Rigready.blend (the quad retopo, see retopo_gargoyle.py), adds
the cosmetic bones X_Wing_L/R (wing root -> knuckle elbow) and X_WingFold_L/R (elbow -> peak; depth 1 under UpperTorso,
the poses carry the wing rotation to the helper), authors region weights (the SS_grp_* hard groups x position along the
mesh joint polylines, smoothed over adjacency, max 4 influences), adds the 7 required sockets and saves
SS_Gargoyle_Default.blend. Mesh joints (MESH_SEG in gargoyle_poses.py) sit below the contract bone joints (squat body on
the 5.5-stud skeleton), so the weights follow the MESH segments and the poses rotate about the mesh joints.
Weights: head dome is the Head (no neck, so the jaw rim blends into UpperTorso); the belly/chest split at z 2.0-2.9;
arms: upper/lower/hand along the shoulder-elbow-wrist-fist polyline with wide overlaps and a shoulder blend into the
torso that only covers the inner side (so the outer cap follows the arm); legs: thigh/shin/foot; wings: X_Wing (rigid
stone slab + finger folds), a root blend into UpperTorso, X_WingFold on the knuckle peak; tail: LowerTorso.
"""

import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import gargoyle_poses as gp  # noqa: E402
import spooky_rig  # noqa: E402

REPO = spooky_rig.REPO
TEMPLATE = os.path.join(REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
DEF = os.path.join(REPO, "art", "blender", "monsters", "gargoyle", "default")
SRC = os.path.join(DEF, "SS_Gargoyle_Mesh_Rigready.blend")
OUT = os.path.join(DEF, "SS_Gargoyle_Default.blend")
V = Vector
MS = gp.MESH_SEG


def ss(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def polyline_s(p, names):
    """(s, dot): s = segment index + t on the nearest mesh segment, dot = signed stud distance along the first segment."""
    best = None
    for i, n in enumerate(names):
        a, b = MS[n]
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
        d = (p - (a + ab * t)).length
        if best is None or d < best[0]:
            best = (d, i + t)
    a, b = MS[names[0]]
    return best[1], (p - a).dot((b - a).normalized())


def x_specs():
    out = []
    for s in "LR":
        out.append(("X_Wing_" + s, "UpperTorso", gp.WING_ROOT[s], gp.WING_ELBOW[s]))
        out.append(("X_WingFold_" + s, "UpperTorso", gp.WING_ELBOW[s], gp.WING_TIP[s]))
    return out


def open_template():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Gargoyle_Default_Rig"
    return arm


def append_meshes():
    with bpy.data.libraries.load(SRC, link=False) as (src, dst):
        dst.objects = ["SS_Gargoyle_Default_Body", "SS_Gargoyle_Default_Eyes"]
    out = []
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
        out.append(o)
    return out


def add_x_bones(arm):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in x_specs():
        b = arm.data.edit_bones.new(name)
        b.head, b.tail = head, tail
        b.parent = arm.data.edit_bones[parent]
        b.use_connect = False
        b.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")


def torso_w(p):
    u = ss(2.0, 2.9, p.z)
    w = {"UpperTorso": u, "LowerTorso": 1 - u}
    if p.z < 1.45:
        lw = 0.25 * ss(1.45, 0.9, p.z) * min(1.0, abs(p.x) / 0.7)
        leg = "LeftUpperLeg" if p.x > 0 else "RightUpperLeg"
        w = {k: v * (1 - lw) for k, v in w.items()}
        w[leg] = lw
    return w


def arm_w(p, side):
    s_ = "Left" if side > 0 else "Right"
    names = [s_ + "UpperArm", s_ + "LowerArm", s_ + "Hand"]
    s, dot = polyline_s(p, names)
    hand = ss(1.7, 2.25, s)
    low = ss(0.62, 1.38, s) * (1 - hand)
    up = 1 - ss(0.62, 1.38, s)
    # shoulder: only the inner/back side of the ball follows the chest
    tor = 0.8 * (1 - ss(-0.5, 0.45, dot)) * (1 - ss(0.2, 0.7, s))
    return {"UpperTorso": tor, names[0]: up * (1 - tor), names[1]: low * (1 - tor), names[2]: hand * (1 - tor)}


def leg_w(p, side):
    s_ = "Left" if side > 0 else "Right"
    names = [s_ + "UpperLeg", s_ + "LowerLeg", s_ + "Foot"]
    s, _ = polyline_s(p, names)
    f = max(ss(0.95, 0.5, p.z), ss(0.1, -0.5, p.y))
    up = 1 - ss(0.4, 1.4, s)
    top = 0.6 * ss(1.3, 1.9, p.z)
    return {
        names[0]: up * (1 - f) * (1 - top),
        names[1]: (1 - up) * (1 - f),
        names[2]: f,
        "LowerTorso": up * (1 - f) * top,
    }


def wing_w(p, side):
    s_ = "L" if side > 0 else "R"
    R, E, T = gp.WING_ROOT[s_], gp.WING_ELBOW[s_], gp.WING_TIP[s_]
    tor = 0.65 * (1 - ss(0.1, 1.0, (p - R).length))
    ab = T - E
    t = max(0.0, min(1.0, (p - E).dot(ab) / ab.length_squared))
    d = (p - (E + ab * t)).length
    fold = ss(0.35, 0.85, t) * (1 - ss(0.4, 0.9, d)) * ss(4.9, 5.4, p.z)
    return {"UpperTorso": tor, "X_Wing_" + s_: (1 - tor) * (1 - fold), "X_WingFold_" + s_: (1 - tor) * fold}


def weight_body(body):
    me = body.data
    gname = {vg.index: vg.name for vg in body.vertex_groups}
    weights = []
    for v in me.vertices:
        g = gname[max(v.groups, key=lambda x: x.weight).group].replace("SS_grp_", "")
        p = v.co
        side = 1 if g.endswith("+") else -1
        if g == "head":
            tor = 0.5 * (1 - ss(2.9, 3.6, p.z))
            w = {"Head": 1 - tor, "UpperTorso": tor}
        elif g == "torso":
            w = torso_w(p)
        elif g.startswith("arm"):
            w = arm_w(p, side)
        elif g.startswith("leg"):
            w = leg_w(p, side)
        elif g.startswith("wing"):
            w = wing_w(p, side)
        else:
            w = {"LowerTorso": 1.0}
        weights.append({k: x for k, x in w.items() if x > 1e-4})
    nb = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        nb[a].append(b)
        nb[b].append(a)
    for _ in range(4):
        new = []
        for i, own in enumerate(weights):
            acc = {k: x * 0.6 for k, x in own.items()}
            for j in nb[i]:
                for k, x in weights[j].items():
                    acc[k] = acc.get(k, 0.0) + 0.4 * x / len(nb[i])
            new.append(acc)
        weights = new
    for vg in list(body.vertex_groups):
        body.vertex_groups.remove(vg)
    groups = {}
    for i, w in enumerate(weights):
        top = sorted(w.items(), key=lambda kv: kv[1], reverse=True)[:4]
        top = [(k, x) for k, x in top if x > 0.01]
        tot = sum(x for _, x in top)
        for bone, x in top:
            if bone not in groups:
                groups[bone] = body.vertex_groups.new(name=bone)
            groups[bone].add([i], x / tot, "REPLACE")


def bind(obj, arm):
    obj.parent = arm
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm


def socket(name, arm, bone, pos):
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = "ARROWS"
    e.empty_display_size = 0.3
    bpy.context.scene.collection.objects.link(e)
    e.parent = arm
    e.parent_type = "BONE"
    e.parent_bone = bone
    e.matrix_world = Matrix.Translation(pos)


def sockets(arm):
    for name, bone, pos in [
        ("HatAttachment", "Head", V((0.0, -0.2, 5.45))),
        ("FaceFrontAttachment", "Head", V((0.0, -1.55, 4.15))),
        ("BodyBackAttachment", "UpperTorso", V((0.0, 1.3, 3.0))),
        ("SS_TrailTop", "LowerTorso", V((0.0, 1.3, 1.15))),
        ("SS_TrailBottom", "LowerTorso", V((0.6, 2.1, 1.55))),
        ("SS_VFX_Cast", "RightHand", V((-2.4, -1.3, 0.5))),
        ("SS_VFX_Core", "UpperTorso", V((0.0, -1.2, 2.5))),
    ]:
        socket(name, arm, bone, pos)


def main():
    if not bpy.app.background:
        raise SystemExit("rig_gargoyle.py: run in background Blender only")
    arm = open_template()
    body, eyes = append_meshes()
    add_x_bones(arm)
    weight_body(body)
    bind(body, arm)
    g = eyes.vertex_groups.new(name="Head")
    g.add(list(range(len(eyes.data.vertices))), 1.0, "REPLACE")
    bind(eyes, arm)
    sockets(arm)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("RIGGED", OUT, "bones", len(arm.data.bones))


if __name__ == "__main__":
    main()
