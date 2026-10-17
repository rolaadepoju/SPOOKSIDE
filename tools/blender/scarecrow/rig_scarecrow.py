"""Scarecrow rig pass: contract skeleton, X_Crow, region weights, sockets (background Blender only).

  blender -b --factory-startup --python tools/blender/scarecrow/rig_scarecrow.py

Opens art/blender/rig/SS_Rig_Reference.blend (the contract skeleton, unchanged), appends the Body and Eyes from
art/blender/monsters/scarecrow/default/SS_Scarecrow_Mesh.blend (read only), adds X_Crow, authors region weights, adds
the 7 required sockets and saves SS_Scarecrow_Default.blend.

Extra bone: X_Crow (depth 1 under UpperTorso). The crow is a separate rigid prop perched on the crossbar's high end; it
moves on its own (hop, flap, scatter) in later animation and stays rigid for now. The crossbar is NOT an extra bone:
it is one rigid wooden bar through the shoulders (100% UpperTorso, with its straw tuft); the crooked shoulders are
baked in the rest pose and the UpperArm bones already move the sleeves. The brim is 100% Head. Straw bundles ride
100% on the Hand bones.

Skin-vs-bone note: the Scarecrow is a lanky 6.96-stud pole figure on the 5.5-stud R15 skeleton, so the mesh joints
(MESH_SEG in scarecrow_poses.py) sit above and outside the contract bone heads. Weights follow the MESH segments and
the test poses rotate about the mesh joints, like the Vampire.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import scarecrow_poses as sp  # noqa: E402
import spooky_rig  # noqa: E402

REPO = spooky_rig.REPO
TEMPLATE = os.path.join(REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
SKIN = os.path.join(REPO, "art", "blender", "monsters", "scarecrow", "default", "SS_Scarecrow_Mesh.blend")
OUT = os.path.join(REPO, "art", "blender", "monsters", "scarecrow", "default", "SS_Scarecrow_Default.blend")
PARTS = [
    "coat", "trousers", "hat", "boots", "burlap", "facepatch", "straw", "wood", "rope", "patch_teal",
    "patch_mustard", "patch_plum", "stalk", "mouth", "eyes", "crow",
]
V = Vector
MESH_SEG = sp.MESH_SEG
NECK_Z = (4.5, 5.1)  # the sack gathers on the neck pole: the Head share ramps in over this height
HEM_TOP = (2.25, 2.35)


def smoothstep(a, b, x):
    if a == b:
        return 1.0 if x >= b else 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


# ---- skeleton ------------------------------------------------------------------------------------------


def open_template():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Scarecrow_Default_Rig"
    return arm


def append_meshes():
    with bpy.data.libraries.load(SKIN, link=False) as (src, dst):
        dst.objects = ["SS_Scarecrow_Default_Body", "SS_Scarecrow_Default_Eyes"]
    out = []
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
        out.append(o)
    return out


X_BONES = [
    # name, parent, head, tail: the crow sits on the crossbar's high end; the bone rises through its body
    ("X_Crow", "UpperTorso", V((2.0, 0.12, 4.62)), V((2.0, 0.1, 5.45))),
]


def add_x_bones(arm):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in X_BONES:
        b = arm.data.edit_bones.new(name)
        b.head, b.tail = head, tail
        b.parent = arm.data.edit_bones[parent]
        b.use_connect = False
        b.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")


# ---- weights -------------------------------------------------------------------------------------------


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


def poly_param(p, pts):
    """Arc length `a` of the closest point of polyline `pts` to p, and the distance to the polyline."""
    best, acc = (1e9, 0.0), 0.0
    for a, b in zip(pts, pts[1:]):
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
        d = (p - (a + ab * t)).length
        if d < best[0]:
            best = (d, acc + t * ab.length)
        acc += ab.length
    return best[1], best[0]


def chain(side, kind):
    names = (["UpperArm", "LowerArm", "Hand"] if kind == "arm" else ["UpperLeg", "LowerLeg", "Foot"])
    s = "Left" if side > 0 else "Right"
    segs = [MESH_SEG[s + n] for n in names]
    pts = [segs[0][0], segs[1][0], segs[2][0], segs[2][1]]
    return s, pts


def arm_weights(p, side):
    s, pts = chain(side, "arm")
    a, _ = poly_param(p, pts)
    a_el = (pts[1] - pts[0]).length
    a_wr = a_el + (pts[2] - pts[1]).length
    up = 1 - smoothstep(a_el - 0.55, a_el + 0.55, a)
    hand = smoothstep(a_wr - 0.2, a_wr + 0.15, a)
    low = max(0.0, 1 - up - hand)
    tor = 0.55 * (1 - smoothstep(0.0, 0.5, a))
    return {"UpperTorso": tor, s + "UpperArm": (1 - tor) * up, s + "LowerArm": (1 - tor) * low, s + "Hand": (1 - tor) * hand}


def leg_weights(p, side):
    s, pts = chain(side, "leg")
    a, _ = poly_param(p, pts)
    a_kn = (pts[1] - pts[0]).length
    a_an = a_kn + (pts[2] - pts[1]).length
    up = 1 - smoothstep(a_kn - 0.3, a_kn + 0.3, a)
    foot = smoothstep(a_an - 0.25, a_an + 0.05, a)
    low = max(0.0, 1 - up - foot)
    top = 0.6 * (1 - smoothstep(0.0, 0.55, a))
    return {"LowerTorso": up * top, s + "UpperLeg": up * (1 - top), s + "LowerLeg": low, s + "Foot": foot}


def torso_weights(p, hem=False):
    u = smoothstep(2.8, 3.5, p.z)
    w = {"UpperTorso": u, "LowerTorso": 1 - u}
    if p.z < 2.25 or hem:
        lw = 0.3 * smoothstep(2.25, 1.6, p.z) * min(1.0, abs(p.x) / 0.5)
        leg = "LeftUpperLeg" if p.x > 0 else "RightUpperLeg"
        w = {k: v * (1 - lw) for k, v in w.items()}
        w[leg] = lw
    return w


def neck_blend(p):
    h = smoothstep(NECK_Z[0], NECK_Z[1], p.z)
    return {"Head": h, "UpperTorso": 1 - h}


def classify(name, c, lo, hi):
    """Region of one island from its part and bounding box: head, neck, crow, torso, crossbar, hem, arm, hand, leg,
    foot. Returns (kind, side)."""
    side = 1 if c.x > 0 else -1
    if name in ("hat", "facepatch", "stalk", "mouth"):
        return "head", side
    if name == "burlap":
        return "neck", side
    if name == "crow":
        return ("head" if c.z > 6.1 else "crow"), side
    if name == "boots":
        return "foot", side
    wide = hi.x - lo.x
    if name == "wood" and wide > 2.0:
        return "crossbar", side
    if name == "wood" and abs(c.x) < 0.3 and c.z > 4.2 and (hi.z - lo.z) > 0.4:
        return "neck", side
    if name == "straw":
        if c.z >= 5.0:
            return "head", side
        if abs(c.x) > 2.0:
            return "crossbar", side
        if abs(c.x) < 0.7 and 4.3 < c.z < 5.0:
            return "torso", side
        if abs(c.x) > 1.0 and c.z < 2.5:
            return "hand", side
        if c.z < 0.8:
            return "foot", side
        return "torso", side
    if name == "rope":
        if c.z > 5.4:
            return "head", side
        if abs(c.x) < 0.7 and 4.1 < c.z < 4.7:
            return "neck", side
    if HEM_TOP[0] < hi.z < HEM_TOP[1] and c.z < 2.1 and name in ("coat", "patch_plum", "patch_mustard"):
        return "hem", side
    # limb shells: within a limb radius of a mesh polyline
    best = None
    for sd in (1, -1):
        for kind in ("arm", "leg"):
            pts = chain(sd, kind)[1]
            a, d = poly_param(c, pts)
            if d < 0.5 and (best is None or d < best[0]):
                best = (d, kind, sd)
    if best:
        return best[1], best[2]
    return "torso", side


def weights_for(kind, side, p):
    if kind == "head":
        return {"Head": 1.0}
    if kind == "neck":
        return neck_blend(p)
    if kind == "crow":
        return {"X_Crow": 1.0}
    if kind == "crossbar":
        return {"UpperTorso": 1.0}
    if kind == "arm":
        return arm_weights(p, side)
    if kind == "hand":
        return {("Left" if side > 0 else "Right") + "Hand": 1.0}
    if kind == "leg":
        return leg_weights(p, side)
    if kind == "foot":
        return {("Left" if side > 0 else "Right") + "Foot": 1.0}
    if kind == "hem":
        return torso_weights(p, hem=True)
    return torso_weights(p)


def island_info(me, part_of_vertex):
    isl = islands(me)
    info = {}
    for vi, root in enumerate(isl):
        info.setdefault(root, []).append(vi)
    out = {}
    for root, vs in info.items():
        cos = [me.vertices[i].co for i in vs]
        c = sum(cos, V()) / len(cos)
        lo = V((min(v.x for v in cos), min(v.y for v in cos), min(v.z for v in cos)))
        hi = V((max(v.x for v in cos), max(v.y for v in cos), max(v.z for v in cos)))
        out[root] = (part_of_vertex(vs[0]), c, lo, hi)
    return isl, out


def write_groups(obj, weights, smooth_passes=2):
    me = obj.data
    nb = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        nb[a].append(b)
        nb[b].append(a)
    for _ in range(smooth_passes):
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
                groups[bone] = obj.vertex_groups.new(name=bone)
            groups[bone].add([i], x / tot, "REPLACE")


def weight_body(body):
    me = body.data
    pa = me.attributes["part"].data
    vpart = {}
    for poly in me.polygons:
        for vi in poly.vertices:
            vpart[vi] = PARTS[pa[poly.index].value]
    isl, info = island_info(me, lambda vi: vpart[vi])
    cls = {root: classify(*vals) for root, vals in info.items()}
    counts = {}
    for root, (k, s) in cls.items():
        counts[k] = counts.get(k, 0) + 1
    print("CLASSES", counts)
    weights = []
    for v in me.vertices:
        k, s = cls[isl[v.index]]
        weights.append({b: x for b, x in weights_for(k, s, v.co).items() if x > 1e-4})
    write_groups(body, weights)


def weight_eyes(eyes):
    me = eyes.data
    isl, info = island_info(me, lambda vi: "eyes")
    weights = []
    for v in me.vertices:
        c = info[isl[v.index]][1]
        weights.append({"X_Crow": 1.0} if c.x > 1.0 else {"Head": 1.0})
    write_groups(eyes, weights, smooth_passes=0)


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
        ("HatAttachment", "Head", V((-0.1, 0.05, 6.75))),
        ("FaceFrontAttachment", "Head", V((0.05, -1.15, 5.45))),
        ("BodyBackAttachment", "UpperTorso", V((0.1, 0.8, 3.7))),
        ("SS_TrailTop", "UpperTorso", V((0.1, 0.75, 3.3))),
        ("SS_TrailBottom", "LowerTorso", V((0.0, 0.8, 2.0))),
        ("SS_VFX_Cast", "RightHand", V((-1.28, -0.65, 1.7))),
        ("SS_VFX_Core", "UpperTorso", V((0.1, -0.75, 3.8))),
    ]:
        socket(name, arm, bone, pos)


def main():
    if not bpy.app.background:
        raise SystemExit("rig_scarecrow.py: run in background Blender only")
    arm = open_template()
    body, eyes = append_meshes()
    add_x_bones(arm)
    weight_body(body)
    weight_eyes(eyes)
    bind(body, arm)
    bind(eyes, arm)
    sockets(arm)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("RIGGED", OUT, "bones", len(arm.data.bones))


if __name__ == "__main__":
    main()
