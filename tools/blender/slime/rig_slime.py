"""Slime rig: weights, X_ bones, sockets on the frozen gameplay rig (background Blender only).

  blender -b --factory-startup --python tools/blender/slime/rig_slime.py [-- <mesh.blend>]

Opens art/blender/rig/SS_Rig_Reference.blend (the contract skeleton, unchanged), appends the Body and Eyes from the mesh
blend (default: SS_Slime_Mesh.blend, or SS_Slime_Mesh_Rigready.blend when it exists and is passed), adds the cosmetic X_
bones, authors region weights (never automatic weights), adds the 7 required sockets and saves SS_Slime_Default.blend.

Arm solution (see docs/art/slime/slime-production.md, RIG): the nub arms are real skinned chains (UpperArm / LowerArm /
Hand weighted along the nub axis). A wide "goo shoulder" falloff blends the body surface into the arm, so a raised arm
pulls the surrounding goo with it (no gap, no tear). Poses carry the extension as bone translation along the arm
(Roblox keyframes are full CFrames), which stretches the nub into a pulled-goo arm; at rest nothing moves.
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import slime_rig_data as D  # noqa: E402
import spooky_rig  # noqa: E402

REPO = spooky_rig.REPO
TEMPLATE = os.path.join(REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
DEFAULT_DIR = os.path.join(REPO, "art", "blender", "monsters", "slime", "default")
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
SKIN = argv[0] if argv else os.path.join(DEFAULT_DIR, "SS_Slime_Mesh_Rigready.blend")
OUT = os.path.join(DEFAULT_DIR, "SS_Slime_Default.blend")
V = Vector
SMOOTH_ITERS = 2


def smoothstep(a, b, x):
    if a == b:
        return 1.0 if x >= b else 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def seg_t(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return t, (p - (a + ab * t)).length


def poly_param(p, pts):
    """Closest point on a polyline: (global param 0..n-1, distance)."""
    best = (0.0, 1e9)
    for i in range(len(pts) - 1):
        t, d = seg_t(p, pts[i], pts[i + 1])
        if d < best[1]:
            best = (i + t, d)
    return best


def radius_at(s, side):
    R = D.ARM_R[side]
    i = min(int(s), len(R) - 2)
    t = s - i
    return R[i] + (R[i + 1] - R[i]) * t


def scale(w, k):
    return {a: b * k for a, b in w.items()}


def add(w, extra, k=1.0):
    for a, b in extra.items():
        w[a] = w.get(a, 0.0) + b * k
    return w


# ---- region weights -----------------------------------------------------------------------------------------------


def spine_weights(p):
    """The leaning mass: LowerTorso (puddle + lower mass) -> UpperTorso -> Head, broad overlaps; the face stays in Head."""
    tU = smoothstep(0.9, 2.3, p.z)
    tH = smoothstep(2.4, 4.3, p.z)
    w = {"LowerTorso": 1 - tU, "UpperTorso": tU * (1 - tH), "Head": tH}
    # the lower mass and puddle follow the legs (they drive the slide); left/right split with a soft centre
    lw = smoothstep(1.7, 0.45, p.z) * 0.8
    if lw > 1e-3:
        side = smoothstep(-0.9, 0.9, p.x)  # 1 = left (+X)
        f = smoothstep(0.55, 0.2, p.z) * smoothstep(1.2, 2.2, math.hypot(p.x - 0.1, (p.y - 0.1) * 1.3))
        lo = smoothstep(1.2, 0.55, p.z) * (1 - f)
        up = max(0.0, 1.0 - f - lo)
        leg = {"UpperLeg": up, "LowerLeg": lo, "Foot": f}
        lowshare = w["LowerTorso"] * lw
        w["LowerTorso"] -= lowshare
        # a vertex in the puddle also leans on the upper torso slightly through w (already), legs take lowshare
        for k, x in leg.items():
            add(w, {"Left" + k: x * side, "Right" + k: x * (1 - side)}, lowshare)
    return w


def arm_membership(p, side):
    """Nub membership: a tight radial falloff (the goo shoulder is narrow so a pulled arm stays a tube, not a drape) and an
    axial ramp from the nub root, so the stretch is spread along the nub's own loops."""
    pts = D.ARM_PTS[side]
    s, d = poly_param(p, pts)
    s = min(s, 3.0)
    r = radius_at(s, side)
    fall = D.SHOULDER_FALL[side] * (1.0 - 0.75 * smoothstep(0.9, 1.8, s))  # wide rounded shoulder, tight at the mitt
    rad = 1.0 - smoothstep(r, r + fall, d)
    a = rad * smoothstep(0.0, 0.75, s)
    if s >= 2.0:
        a = max(a, 1.0 - smoothstep(r, r + 0.2, d))  # the mitt is one rigid ball on the Hand bone
    if side == "Right":  # the hanging nub rests on the puddle: the arm peels off it and leaves a goo stump, not a drape
        a *= smoothstep(0.7, 1.15, p.z)
    u = 1 - smoothstep(0.3, 1.3, s)
    h = smoothstep(1.4, 2.1, s)
    lo = max(0.0, 1.0 - u - h)
    return a, {side + "UpperArm": u, side + "LowerArm": lo, side + "Hand": h}


def drip_share(p, spec):
    (top, bot, r_top, r_bulb), _parent = spec
    t, d = seg_t(p, top, bot)
    neck = 0.22
    r = neck + (r_top - neck) * (1 - t) ** 3
    if t > 0.85:
        r = max(r, r_bulb * (1.0 - ((t - 0.85) / 0.15) * 0.15))
    m = 1.0 - smoothstep(r + 0.02, r + 0.2, d)
    return m * smoothstep(0.1, 0.7, t)


def curl_share(p):
    pts = D.CURL_PTS
    s, d = poly_param(p, pts)
    t = s / (len(pts) - 1)
    r = 0.62 - (0.62 - 0.2) * t
    m = 1.0 - smoothstep(r + 0.02, r + 0.22, d)
    return m * smoothstep(0.08, 0.5, t)


def vertex_weights(p):
    w = spine_weights(p)
    # goo arms: the nub plus the shoulder falloff over the body
    for side in ("Left",):  # the right arm is the hidden reserve arm island (see reserve_weights)
        a, parts = arm_membership(p, side)
        if a > 1e-3:
            w = scale(w, 1 - a)
            add(w, parts, a)
    for name, spec in D.DRIPS.items():
        m = drip_share(p, spec)
        if m > 1e-3:
            w = scale(w, 1 - m)
            w[name] = w.get(name, 0.0) + m
    c = curl_share(p)
    if c > 1e-3:
        w = scale(w, 1 - c)
        w["X_Curl"] = c
    # squash helpers: front belly / back bulge bumps on the lower mass
    belly = math.exp(-(((p.x - 0.1) / 0.9) ** 2 + ((p.z - 1.9) / 0.8) ** 2)) * smoothstep(-0.2, -1.2, p.y) * 0.5
    back = math.exp(-(((p.x - 0.1) / 0.9) ** 2 + ((p.z - 1.9) / 0.8) ** 2)) * smoothstep(0.4, 1.3, p.y) * 0.5
    if belly > 1e-3:
        w = scale(w, 1 - belly)
        w["X_Goo_Belly"] = belly
    if back > 1e-3:
        w = scale(w, 1 - back)
        w["X_Goo_Back"] = back
    return w


def reserve_weights(p):
    """The reserve (right) arm: a closed skin island inside the torso, weighted purely along its own chain."""
    s, _d = poly_param(p, D.ARM_PTS["Right"])
    s = min(s, 3.0)
    u = 1 - smoothstep(0.3, 1.3, s)
    h = smoothstep(1.4, 2.1, s)
    return {"RightUpperArm": u, "RightLowerArm": max(0.0, 1.0 - u - h), "RightHand": h}


def island_ids(me):
    parent = list(range(len(me.vertices)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for e in me.edges:
        ra, rb = find(e.vertices[0]), find(e.vertices[1])
        if ra != rb:
            parent[ra] = rb
    return [find(i) for i in range(len(me.vertices))]


def weight_body(body, arm_bones):
    me = body.data
    isl = island_ids(me)
    sizes = {}
    for r in isl:
        sizes[r] = sizes.get(r, 0) + 1
    main = max(sizes, key=sizes.get)
    print("ISLANDS", sorted(sizes.values(), reverse=True))
    weights = []
    for v in me.vertices:
        if isl[v.index] == main:
            w = vertex_weights(v.co.copy())
        else:
            w = reserve_weights(v.co.copy())
        weights.append({b: x for b, x in w.items() if x > 1e-4})
    nb = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        nb[a].append(b)
        nb[b].append(a)
    for _ in range(SMOOTH_ITERS):
        new = []
        for i, own in enumerate(weights):
            acc = {k: x * 0.6 for k, x in own.items()}
            for j in nb[i]:
                for k, x in weights[j].items():
                    acc[k] = acc.get(k, 0.0) + 0.4 * x / len(nb[i])
            new.append(acc)
        weights = new
    for _ in range(2):  # the puddle and lower mass get two extra smoothing passes (leg bends must not shear slivers)
        new = []
        for i, own in enumerate(weights):
            if me.vertices[i].co.z > 1.3:
                new.append(own)
                continue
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
    return groups


# ---- armature, sockets --------------------------------------------------------------------------------------------


def open_template():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Slime_Default_Rig"
    return arm


def append_meshes():
    with bpy.data.libraries.load(SKIN, link=False) as (src, dst):
        dst.objects = ["SS_Slime_Default_Body", "SS_Slime_Default_Eyes"]
    out = []
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
        out.append(o)
    return out


def add_x_bones(arm):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in D.x_bone_specs():
        b = arm.data.edit_bones.new(name)
        b.head, b.tail = head, tail
        b.parent = arm.data.edit_bones[parent]
        b.use_connect = False
        b.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")


def bind(obj, arm):
    obj.parent = arm
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm


def surface(body, x, z, front=True):
    d = Vector((0, -1 if front else 1, 0))
    o = Vector((x, 10 if not front else -10, z)) if True else None
    o = Vector((x, -10, z)) if front else Vector((x, 10, z))
    hit, loc, _n, _ = body.ray_cast(o, d)
    return loc if hit else Vector((x, 0, z))


def socket(name, arm, bone, pos):
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = "ARROWS"
    e.empty_display_size = 0.3
    bpy.context.scene.collection.objects.link(e)
    e.parent = arm
    e.parent_type = "BONE"
    e.parent_bone = bone
    e.matrix_world = Matrix.Translation(pos)


def sockets(arm, body):
    face = surface(body, -0.2, 4.2, True)
    back = surface(body, -0.2, 3.0, False)
    low_back = surface(body, 0.2, 1.0, False)
    belly = surface(body, 0.5, 2.4, True)
    for name, bone, pos in [
        ("HatAttachment", "Head", V((-1.0, 0.1, 5.35))),
        ("FaceFrontAttachment", "Head", face + V((0, -0.08, 0))),
        ("BodyBackAttachment", "UpperTorso", back + V((0, 0.05, 0))),
        ("SS_TrailTop", "UpperTorso", back + V((0, 0.05, -0.4))),
        ("SS_TrailBottom", "LowerTorso", low_back + V((0, 0.05, 0))),
        ("SS_VFX_Cast", "LeftHand", V((2.45, -1.25, 4.45))),
        ("SS_VFX_Core", "UpperTorso", belly + V((0, -0.1, 0))),
    ]:
        socket(name, arm, bone, pos)


def main():
    if not bpy.app.background:
        raise SystemExit("rig_slime.py: run in background Blender only")
    arm = open_template()
    body, eyes = append_meshes()
    add_x_bones(arm)
    weight_body(body, arm)
    bind(body, arm)
    g = eyes.vertex_groups.new(name="Head")
    g.add(list(range(len(eyes.data.vertices))), 1.0, "REPLACE")
    bind(eyes, arm)
    sockets(arm, body)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("RIGGED", OUT, "bones", len(arm.data.bones))


if __name__ == "__main__":
    main()
