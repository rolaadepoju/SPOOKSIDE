"""Mummy rig + skin on the frozen gameplay rig (background Blender only).

  blender -b --factory-startup --python tools/blender/mummy/rig_mummy.py

Opens art/blender/rig/SS_Rig_Reference.blend (the contract skeleton, unchanged), appends the baked Body and Eyes from
art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend (read only), adds the cosmetic X_ bones, authors region/island
weights smoothed over mesh adjacency (max 4 influences), adds the 7 required sockets and saves SS_Mummy_Default.blend.

X_ bones (rest-pose safe, depth 1-2): X_Headcloth_L / X_Headcloth_R under Head (the two lappets lag and swing so they
never clip the shoulders), X_Tail under LowerTorso and X_Tail2 under X_Tail (the ribbon tail and its spiral). Every X_
bone carries geometry and every contract leaf bone is weighted (the 3D Importer prunes unweighted leaf bones).
Loose bandage ends ride rigidly (belly flap on the torso, hand strip on the hand, shin strip on the leg).

Skin-vs-bone note: the Mummy is a squat 6.4-stud character on the 5.5-stud R15 skeleton, so the mesh joints (MESH_SEG in
mummy_poses.py) sit away from the bone joints. The weights follow the MESH segments and mummy_poses.py rotates about the
mesh joints, so the clips carry the translation that moves the pivot.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import build_mummy as bmu  # noqa: E402
import mummy_poses as mp  # noqa: E402
import spooky_rig  # noqa: E402

V = Vector
REPO = spooky_rig.REPO
TEMPLATE = os.path.join(REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
SKIN = bmu.OUT_FINAL
OUT = os.path.join(os.path.dirname(SKIN), "SS_Mummy_Default.blend")
MESH_SEG = mp.MESH_SEG
PARTS = bmu.PARTS


def smoothstep(a, b, x):
    if a == b:
        return 1.0 if x >= a else 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def tail_path():
    """The ribbon tail's centre line (identical to build_mummy.build_tail)."""
    base = bmu.bez((0.25, 1.35, 1.95), (0.25, 2.5, 1.8), (0.2, 3.05, 2.38), 7)[:-1]
    pts = list(base)
    cy, cz = 3.05, 3.3
    steps = bmu.N(28, 1.0, 18)
    for i in range(1, steps + 1):
        u = i / steps
        a = math.radians(-90.0 + 490.0 * u)
        r = bmu.lerp(0.92, 0.3, u**0.9)
        pts.append(V((0.2 - 0.7 * u, cy + r * math.cos(a), cz + r * math.sin(a))))
    return pts, len(base)


TAIL_PTS, TAIL_SPIRAL_START = tail_path()


def x_bone_specs():
    return [
        ("X_Headcloth_L", "Head", V((1.45, -0.45, 5.0)), V((2.3, -0.6, 3.6))),
        ("X_Headcloth_R", "Head", V((-1.3, 0.2, 5.0)), V((-2.25, 0.25, 4.2))),
        ("X_Tail", "LowerTorso", TAIL_PTS[0].copy(), TAIL_PTS[TAIL_SPIRAL_START].copy()),
        ("X_Tail2", "X_Tail", TAIL_PTS[TAIL_SPIRAL_START].copy(), V((-0.1, 3.05, 3.3))),
    ]


def open_template():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Mummy_Default_Rig"
    return arm


def append_meshes():
    with bpy.data.libraries.load(SKIN, link=False) as (src, dst):
        dst.objects = [bmu.BODY, bmu.EYES]
    out = []
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
        out.append(o)
    return out


def add_x_bones(arm):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in x_bone_specs():
        b = arm.data.edit_bones.new(name)
        b.head, b.tail = head, tail
        b.parent = arm.data.edit_bones[parent]
        b.use_connect = False
        b.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")


# ---- weights ---------------------------------------------------------------------------------------------


def islands(mesh):
    parent = list(range(len(mesh.vertices)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for e in mesh.edges:
        ra, rb = find(e.vertices[0]), find(e.vertices[1])
        if ra != rb:
            parent[ra] = rb
    return [find(i) for i in range(len(mesh.vertices))]


def classify(part, c, big):
    """Island class from part + centroid: torso, head, cloth, tail, arm, hand, leg, foot, hand_strip, shin_strip."""
    if part in ("head", "lid"):
        return "head"
    if part == "cloth":
        return "cloth"
    if part == "tail":
        return "tail"
    if part == "accent":
        return "torso"
    if part == "limb":
        if abs(c.x) < 1.3:
            return "leg" if c.z > 0.8 else "foot"
        return "hand" if c.z < 2.5 else "arm"
    # part "body": the belly, the belly flap, and the loose strips that hang off a hand or a shin
    if big:
        return "torso"
    if c.x > 1.9:
        return "hand_strip"
    if c.x < -1.2 and c.y > -1.0:
        return "shin_strip"
    return "torso"


def seg_t(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return t, (p - (a + ab * t)).length


def torso_weights(p):
    u = smoothstep(2.0, 3.4, p.z)
    w = {"UpperTorso": u, "LowerTorso": 1 - u}
    if p.z < 1.8:
        lw = 0.3 * smoothstep(1.8, 1.3, p.z) * min(1.0, abs(p.x) / 0.6)
        leg = "LeftUpperLeg" if p.x > 0 else "RightUpperLeg"
        w = {k: v * (1 - lw) for k, v in w.items()}
        w[leg] = lw
    return w


def arm_weights(p, side):
    s_ = "Left" if side > 0 else "Right"
    sh, el = MESH_SEG[s_ + "UpperArm"]
    el2, wr = MESH_SEG[s_ + "LowerArm"]
    t1, d1 = seg_t(p, sh, el)
    t2, d2 = seg_t(p, el2, wr)
    s = t1 * 0.5 if d1 <= d2 else 0.5 + t2 * 0.5
    up = 1 - smoothstep(0.38, 0.62, s)
    tor = 0.6 * (1 - smoothstep(0.0, 0.3, s))
    hand = 0.5 * smoothstep(0.8, 1.0, s)
    rest = 1 - tor - hand
    return {"UpperTorso": tor, s_ + "UpperArm": rest * up, s_ + "LowerArm": rest * (1 - up), s_ + "Hand": hand}


def leg_weights(p):
    """Hip-knee-ankle polyline with wide overlaps; the hidden thigh top shares with the LowerTorso."""
    s_ = "Left" if p.x > 0 else "Right"
    hip, knee = MESH_SEG[s_ + "UpperLeg"]
    knee2, ank = MESH_SEG[s_ + "LowerLeg"]
    t1, d1 = seg_t(p, hip, knee)
    t2, d2 = seg_t(p, knee2, ank)
    s = t1 * 0.5 if d1 <= d2 else 0.5 + t2 * 0.5
    up = 1 - smoothstep(0.15, 0.85, s)
    f = 0.85 * smoothstep(0.85, 0.55, p.z)
    top = 0.55 * smoothstep(1.5, 2.0, p.z)
    return {
        s_ + "UpperLeg": up * (1 - f) * (1 - top),
        s_ + "LowerLeg": (1 - up) * (1 - f),
        s_ + "Foot": f,
        "LowerTorso": up * (1 - f) * top,
    }


def cloth_weights(p):
    """Head, with the two lappet falls blending to X_Headcloth_L / _R by distance along the lappet axis."""
    w = {"Head": 1.0}
    for name, side in (("X_Headcloth_L", 1), ("X_Headcloth_R", -1)):
        _, parent, head, tail = next(s for s in x_bone_specs() if s[0] == name)
        t, _ = seg_t(p, head, tail)
        k = smoothstep(0.12, 0.8, t) * smoothstep(0.55, 1.1, side * p.x) * smoothstep(5.4, 4.8, p.z)
        if k > 0:
            w = {a: v * (1 - k) for a, v in w.items()}
            w[name] = k
    return w


def tail_weights(p):
    best, bi = 1e9, 0
    for i, q in enumerate(TAIL_PTS):
        d = (p - q).length_squared
        if d < best:
            best, bi = d, i
    s = bi / (len(TAIL_PTS) - 1)
    a = smoothstep(0.0, 0.1, s)
    b = smoothstep(0.18, 0.32, s)
    return {"LowerTorso": 1 - a, "X_Tail": a * (1 - b), "X_Tail2": b}


def island_weights(klass, side, p):
    if klass == "head":
        return {"Head": 1.0}
    if klass == "cloth":
        return cloth_weights(p)
    if klass == "tail":
        return tail_weights(p)
    if klass == "arm":
        return arm_weights(p, side)
    if klass == "hand":
        return {("Left" if side > 0 else "Right") + "Hand": 1.0}
    if klass == "hand_strip":
        return {"LeftHand": 1.0}
    if klass == "foot":
        return {("Left" if p.x > 0 else "Right") + "Foot": 1.0}
    if klass in ("leg", "shin_strip"):
        return leg_weights(p)
    return torso_weights(p)


def weight_body(body):
    me = body.data
    pa = me.attributes["part"].data
    isl = islands(me)
    vpart = {}
    for poly in me.polygons:
        for vi in poly.vertices:
            vpart[vi] = PARTS[pa[poly.index].value]
    info = {}
    for vi, root in enumerate(isl):
        info.setdefault(root, []).append(vi)
    biggest = max(info, key=lambda r: len(info[r]))
    cls = {}
    for root, vs in info.items():
        c = sum((me.vertices[i].co for i in vs), V()) / len(vs)
        cls[root] = (classify(vpart[vs[0]], c, root == biggest), 1 if c.x > 0.05 else -1)
    weights = []
    for v in me.vertices:
        k, side = cls[isl[v.index]]
        w = island_weights(k, side, v.co)
        weights.append({b: x for b, x in w.items() if x > 1e-4})
    nb = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        nb[a].append(b)
        nb[b].append(a)
    for _ in range(3):
        new = []
        for i, own in enumerate(weights):
            acc = {k: x * 0.6 for k, x in own.items()}
            for j in nb[i]:
                for k, x in weights[j].items():
                    acc[k] = acc.get(k, 0.0) + 0.4 * x / len(nb[i])
            new.append(acc)
        weights = new
    groups = {}
    for i, w in enumerate(weights):
        top = sorted(w.items(), key=lambda kv: kv[1], reverse=True)[:4]
        top = [(k, x) for k, x in top if x > 0.01]
        tot = sum(x for _, x in top)
        for bone, x in top:
            if bone not in groups:
                groups[bone] = body.vertex_groups.new(name=bone)
            groups[bone].add([i], x / tot, "REPLACE")
    return {r: (cls[r][0], len(info[r])) for r in info}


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
        ("HatAttachment", "Head", V((0.0, -0.1, 6.4))),
        ("FaceFrontAttachment", "Head", V((0.0, -1.5, 4.8))),
        ("BodyBackAttachment", "UpperTorso", V((0.1, 1.6, 3.0))),
        ("SS_TrailTop", "UpperTorso", V((0.15, 1.5, 3.2))),
        ("SS_TrailBottom", "LowerTorso", V((0.0, 1.7, 1.5))),
        ("SS_VFX_Cast", "RightHand", V((-2.52, -1.0, 1.7))),
        ("SS_VFX_Core", "UpperTorso", V((0.0, -1.5, 3.0))),
    ]:
        socket(name, arm, bone, pos)


def main():
    if not bpy.app.background:
        raise SystemExit("rig_mummy.py: run in background Blender only")
    arm = open_template()
    body, eyes = append_meshes()
    add_x_bones(arm)
    cls = weight_body(body)
    from collections import Counter

    print("ISLAND CLASSES", dict(Counter(k for k, _ in cls.values())))
    bind(body, arm)
    g = eyes.vertex_groups.new(name="Head")
    g.add(list(range(len(eyes.data.vertices))), 1.0, "REPLACE")
    bind(eyes, arm)
    sockets(arm)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("RIGGED", OUT, "bones", len(arm.data.bones), [b.name for b in arm.data.bones if b.name.startswith("X_")])


if __name__ == "__main__":
    main()
