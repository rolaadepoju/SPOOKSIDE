"""Vampire M3: rig on the frozen gameplay rig (background Blender only).

  blender -b --factory-startup --python tools/blender/vampire/rig_vampire.py

Opens art/blender/rig/SS_Rig_Reference.blend (the contract skeleton, unchanged), appends the baked Body and Eyes from
art/blender/monsters/vampire/default/SS_Vampire_Mesh.blend, adds the cosmetic X_ bones, authors region weights,
adds the 7 required sockets and saves SS_Vampire_Default.blend (the skin source of truth). Run order: build_vampire.py ->
bake_vampire.py -> rig_vampire.py.

X_ bones (all rest-pose safe; depth 1 under Head or UpperTorso): X_Ear_L/R and X_Curl on Head; X_Cape_L/R/B on
UpperTorso (the three capelet lobes: they flare in Bat Burst). Every X_ bone carries geometry, and every contract leaf
bone (Head, hands, feet) is weighted, because the 3D Importer prunes unweighted leaf bones (the Witch lesson).

Skin-vs-bone note: the Vampire is a squat 6.8-stud character on the 5.5-stud R15 skeleton, so the mesh joints (shoulder
z 2.85, elbow 2.2, wrist 1.5/2.35, hip 1.4) sit below the bone joints. The weights follow the MESH segments (below) and
vampire_poses.py rotates about the mesh joints, so the clips carry the translation that moves the pivot.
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
import build_vampire as bv  # noqa: E402
import spooky_rig  # noqa: E402

r5 = bv.r5
smoothstep = r5.smoothstep
REPO = spooky_rig.REPO
TEMPLATE = os.path.join(REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
SKIN = bv.OUT  # the mesh stage (read)
OUT = os.path.join(os.path.dirname(bv.OUT), "SS_Vampire_Default.blend")

V = Vector
# mesh joints (rest pose): (joint, far end) per bone; the far end gives the segment direction
MESH_SEG = {
    "LeftUpperArm": (V((1.06, -0.15, 2.85)), V((1.5, -0.3, 2.15))),
    "LeftLowerArm": (V((1.5, -0.3, 2.15)), V((1.7, -0.62, 1.5))),
    "LeftHand": (V((1.7, -0.62, 1.5)), V((1.78, -0.78, 0.85))),
    "RightUpperArm": (V((-0.9, -0.15, 2.85)), V((-1.4, -0.45, 2.2))),
    "RightLowerArm": (V((-1.4, -0.45, 2.2)), V((-0.72, -0.92, 2.35))),
    "RightHand": (V((-0.72, -0.92, 2.35)), V((-0.3, -1.05, 3.05))),
    "LeftUpperLeg": (V((0.62, 0.8, 1.4)), V((0.64, 0.6, 0.9))),
    "LeftLowerLeg": (V((0.64, 0.6, 0.9)), V((0.64, 0.45, 0.5))),
    "LeftFoot": (V((0.64, 0.45, 0.5)), V((0.64, -0.5, 0.36))),
    "RightUpperLeg": (V((-0.62, 0.8, 1.4)), V((-0.64, 0.6, 0.9))),
    "RightLowerLeg": (V((-0.64, 0.6, 0.9)), V((-0.64, 0.45, 0.5))),
    "RightFoot": (V((-0.64, 0.45, 0.5)), V((-0.64, -0.5, 0.36))),
}
CAPE_TH = {"X_Cape_L": math.radians(60), "X_Cape_R": math.radians(300), "X_Cape_B": math.radians(180)}


def cape_point(th, u, ztop=3.1):
    """Capelet surface point of the lobe at angle th (matches build_vampire.build_capelet)."""
    lb = r5.lobe_fn(th)
    w = 1.15 if abs(math.sin(th)) > 0.5 else 0.8
    z = ztop - (ztop - 2.4) * u**1.1 - 1.05 * lb * w * u**2
    r = 0.8 + 0.62 * u**0.7 + 0.5 * lb * u**2
    cy, _ = r5.coat_at(z)
    return V((r5.lean(z) + math.sin(th) * r, cy - 0.12 - math.cos(th) * r * 0.9, z))


def x_bone_specs():
    ears = {}
    for side, name, L, droop in ((1, "X_Ear_L", 1.0, 27.0), (-1, "X_Ear_R", 0.86, 22.0)):
        root = r5.hw(r5.ell(side * math.radians(88), math.radians(30), -0.1))
        d = math.radians(droop)
        du = V((side * math.cos(d), 0.0, -math.sin(d)))
        ears[name] = (root, root + du * 1.7 * L)
    base = V((0.3, 0.2, 1.08))
    curl = (r5.hw(base), r5.hw(base + V((-0.1, 0, 0.5))))
    specs = [(n, "Head", h, t) for n, (h, t) in ears.items()] + [("X_Curl", "Head", curl[0], curl[1])]
    for name, th in CAPE_TH.items():
        specs.append((name, "UpperTorso", cape_point(th, 0.05, 3.0), cape_point(th, 1.0)))
    return specs


def open_template():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Vampire_Default_Rig"
    return arm


def append_meshes():
    with bpy.data.libraries.load(SKIN, link=False) as (src, dst):
        dst.objects = [bv.__dict__.get("BODY_NAME", "SS_Vampire_Default_Body"), "SS_Vampire_Default_Eyes"]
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


def seg_t(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return t, (p - (a + ab * t)).length


def torso_weights(p):
    u = smoothstep(2.3, 2.9, p.z)
    w = {"UpperTorso": u, "LowerTorso": 1 - u}
    if p.z < 1.5:
        # POLISH: the hem follows the legs only a little (it was 0.6 from z 1.7: the hem dragged when a thigh swung)
        lw = 0.28 * smoothstep(1.5, 1.0, p.z) * min(1.0, abs(p.x) / 0.6)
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
    return {"UpperTorso": tor, s_ + "UpperArm": (1 - tor) * up, s_ + "LowerArm": (1 - tor) * (1 - up)}


def leg_weights(p):
    """POLISH: weights by position along the hip-knee-ankle polyline with WIDE overlaps (the old z ramps 0.95-1.2 and
    0.75-0.5 were so short that a bent knee sheared the tube: edges stretched to 1.6x), the hidden thigh top shares
    with the LowerTorso, and everything in front of the ankle (the shoe) is the Foot."""
    s_ = "Left" if p.x > 0 else "Right"
    hip, knee = MESH_SEG[s_ + "UpperLeg"]
    knee2, ank = MESH_SEG[s_ + "LowerLeg"]
    t1, d1 = seg_t(p, hip, knee)
    t2, d2 = seg_t(p, knee2, ank)
    s = t1 * 0.5 if d1 <= d2 else 0.5 + t2 * 0.5
    up = 1 - smoothstep(0.1, 0.9, s)
    f = max(smoothstep(0.9, 0.4, p.z), smoothstep(0.1, -0.4, p.y))
    top = 0.55 * smoothstep(1.25, 1.6, p.z)
    w = {s_ + "UpperLeg": up * (1 - f) * (1 - top), s_ + "LowerLeg": (1 - up) * (1 - f), s_ + "Foot": f, "LowerTorso": up * (1 - f) * top}
    return w


def part_weights(name, mi, p, cls, side):
    if name in ("head", "lid", "cream", "dark"):
        return {"Head": 1.0}
    if name == "ears":
        s_ = "L" if p.x > r5.HC.x else "R"
        root, tip = dict((n, (h, t)) for n, _, h, t in x_bone_specs())["X_Ear_" + s_]
        t, _ = seg_t(p, root, tip)
        w = smoothstep(0.1, 0.65, t)
        return {"Head": 1 - w, "X_Ear_" + s_: w}
    if name == "curl":
        w = smoothstep(0.0, 0.6, p.z - 6.1)
        return {"Head": 1 - w, "X_Curl": w}
    if name == "hands":
        return {("Left" if side > 0 else "Right") + "Hand": 1.0}
    if name == "collar":
        t = smoothstep(3.7, 4.5, p.z)
        return {"UpperTorso": 1 - t, "Head": t}
    if name == "cape":
        if cls == "cuff":
            s_ = "Left" if side > 0 else "Right"
            return {s_ + "LowerArm": 0.6, s_ + "Hand": 0.4}
        w = {"UpperTorso": 1.0}
        v = p - V((r5.lean(p.z), 0, 0))
        th = math.atan2(v.x, -(v.y - r5.coat_at(p.z)[0] + 0.12) / 0.9) % math.tau
        f = smoothstep(2.9, 1.7, p.z)
        best = max(CAPE_TH, key=lambda k: r5.lobe_fn(th - CAPE_TH[k] + math.pi))
        # POLISH: a broad plateau with soft falloff (was lobe*1.4: a narrow ridge that tore into teal spikes when the
        # lobes flared like wings)
        lw = f * smoothstep(0.05, 0.75, r5.lobe_fn(th - CAPE_TH[best] + math.pi))
        w = {"UpperTorso": 1 - lw, best: lw}
        return w
    if name == "ink":
        return leg_weights(p)
    if name == "coat":
        if cls == "arm":
            return arm_weights(p, side)
        if cls == "neck":
            return {"UpperTorso": 0.55, "Head": 0.45}
        return torso_weights(p)
    if name == "accent":
        if cls == "foot":
            return leg_weights(p)
        return torso_weights(p)
    return torso_weights(p)


def weight_body(body):
    me = body.data
    pa, ma = me.attributes["part"].data, me.attributes["mi"].data
    isl = islands(me)
    vpart = {}
    for poly in me.polygons:
        for vi in poly.vertices:
            vpart[vi] = (bv.PARTS[pa[poly.index].value], ma[poly.index].value)
    info = {}
    for vi, root in enumerate(isl):
        info.setdefault(root, []).append(vi)
    sizes = {r: len(v) for r, v in info.items()}
    cls = {}
    for root, vs in info.items():
        name = vpart[vs[0]][0]
        c = sum((me.vertices[i].co for i in vs), V()) / len(vs)
        side = 1 if c.x > 0.05 else -1
        k = "torso"
        if name in ("coat", "cape"):
            biggest = max((r for r in info if vpart[info[r][0]][0] == name), key=lambda r: sizes[r])
            if root != biggest:
                if abs(c.x) > 0.7:
                    k = "arm" if name == "coat" else "cuff"
                elif c.z > 3.3:
                    k = "neck"
        if name == "accent" and c.z < 1.0 and abs(c.x) > 0.3:
            k = "foot"
        cls[root] = (k, side)
    weights = []
    for v in me.vertices:
        root = isl[v.index]
        name, mi = vpart[v.index]
        k, side = cls[root]
        w = part_weights(name, mi, v.co, k, side)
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
        ("HatAttachment", "Head", r5.hw(V((0.0, -0.3, 1.1)))),
        ("FaceFrontAttachment", "Head", r5.hw(V((0.0, -1.0 * 0.76 * 1.25 - 0.02, -0.2)))),
        ("BodyBackAttachment", "UpperTorso", V((0.1, 1.0, 2.9))),
        ("SS_TrailTop", "UpperTorso", V((0.15, 0.95, 3.2))),
        ("SS_TrailBottom", "LowerTorso", V((0.0, 1.7, 1.2))),
        ("SS_VFX_Cast", "RightHand", V((-0.38, -1.15, 2.43))),
        ("SS_VFX_Core", "UpperTorso", V((0.1, -0.8, 3.1))),
    ]:
        socket(name, arm, bone, pos)


def main():
    if not bpy.app.background:
        raise SystemExit("rig_vampire.py: run in background Blender only")
    arm = open_template()
    body, eyes = append_meshes()
    body.name = body.data.name = "SS_Vampire_Default_Body"
    add_x_bones(arm)
    weight_body(body)
    for part in ("part", "mi"):
        pass
    bind(body, arm)
    eyes_g = eyes.vertex_groups.new(name="Head")
    eyes_g.add(list(range(len(eyes.data.vertices))), 1.0, "REPLACE")
    bind(eyes, arm)
    sockets(arm)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("RIGGED", OUT, "bones", len(arm.data.bones))


if __name__ == "__main__":
    main()

