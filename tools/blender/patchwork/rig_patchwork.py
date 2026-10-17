"""Patchwork rig pass (background Blender only):

  blender -b --factory-startup --python tools/blender/patchwork/rig_patchwork.py

Opens the contract skeleton art/blender/rig/SS_Rig_Reference.blend (unchanged), appends the baked Body and Eyes from
art/blender/monsters/patchwork/default/SS_Patchwork_Mesh.blend (read only, geometry untouched: readiness gate PASS),
adds the one cosmetic X_ bone (X_Curl, the yarn top-knot curl), authors the weights by island/region, adds the 7
required sockets and saves SS_Patchwork_Default.blend. Run order: build_patchwork.py -> bake_patchwork.py -> this.

Weighting model: the body is ONE mesh made of overlapping closed pillow islands (one island per stuffed sack, wood
barrel, band, patch or stitch), so weights are authored per island + region, not per bone distance:
  - the heavy WOODEN arm (-X, the character's Right) is rigid per island: upper barrel + its band = RightUpperArm,
    lower barrel + band + buckle = RightLowerArm, fist + thumb = RightHand. It bends only BETWEEN barrels.
  - the soft STUFFED arm (+X, the character's Left) blends softly: z ramps over the sack overlap at the elbow (rest z
    2.15) and at the wrist (z 1.2), plus a shoulder share, then 2 adjacency-smoothing passes.
  - torso: the chest/belly cushions split on the crooked seam (UpperTorso above z 2.45, LowerTorso below 1.85).
  - the scarf band blends UpperTorso -> Head; the head sack and every face part are Head; the curl ramps to X_Curl.
The mesh joints (MESH_SEG / MESH_PIV in patchwork_poses.py) sit below the 5.5-stud R15 bone joints because the
Patchwork is a squat 6.6-stud heavy; the poses rotate about the MESH joints.
"""

import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import spooky_rig  # noqa: E402

REPO = spooky_rig.REPO
TEMPLATE = os.path.join(REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
SKIN = os.path.join(REPO, "art", "blender", "monsters", "patchwork", "default", "SS_Patchwork_Mesh.blend")
OUT = os.path.join(REPO, "art", "blender", "monsters", "patchwork", "default", "SS_Patchwork_Default.blend")
PARTS = ["cloth_a", "cloth_b", "cloth_c", "head", "cream", "wood", "metal", "thread", "seam", "mouth", "eyes"]
V = Vector

# X_Curl: the yarn curl sweeps from the wooden top-knot button (0.38, -0.17, 5.9) up to its tip (~(0.6, -0.2, 6.6))
X_CURL = (V((0.34, -0.17, 5.92)), V((0.72, -0.19, 6.52)))


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def open_template():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    arm = bpy.data.objects["SS_Rig"]
    arm.name = "SS_Patchwork_Default_Rig"
    return arm


def append_meshes():
    with bpy.data.libraries.load(SKIN, link=False) as (src, dst):
        dst.objects = ["SS_Patchwork_Default_Body", "SS_Patchwork_Default_Eyes"]
    out = []
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        out.append(o)
    return out


def add_x_bones(arm):
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    b = arm.data.edit_bones.new("X_Curl")
    b.head, b.tail = X_CURL
    b.parent = arm.data.edit_bones["Head"]
    b.use_connect = False
    b.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")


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


def classify(part, c, nverts, zmin):
    """(kind, side) of one island from its part, bbox centre c, vertex count and lowest z."""
    side = 1 if c.x > 0 else -1
    if part in ("head", "mouth"):
        return "head", side
    if part == "thread" and zmin > 5.8:
        return "curl", side
    if part == "wood" and c.z > 5.5:
        return "head", side
    if part == "cloth_c" and abs(c.z - 3.62) < 0.2 and nverts == 57:
        return "scarf", side
    if part in ("cloth_b", "cloth_c", "thread", "seam") and c.z > 3.85:
        return "head", side
    if part == "wood" and c.z < 0.4 and abs(c.x) > 0.5 and c.x > -1.6:
        return "clog", side
    if part == "wood" and c.x < -1.5:
        if c.z > 2.2:
            return "hv_upper", -1
        if c.z > 1.1:
            return "hv_lower", -1
        return "hv_hand", -1
    if part == "metal" and c.x < -1.9:
        return ("hv_upper" if c.z > 1.6 else "hv_lower"), -1
    if part == "cloth_a" and nverts < 100 and abs(c.x) > 1.4:
        if c.x < 0 or c.z > 3.2:
            return "shoulder", side
        return "soft_arm", 1
    if part == "cream" or (part == "cloth_b" and c.x > 2.2):
        return "soft_arm", 1
    if part == "cloth_c" and nverts == 52 and c.z < 1.7 and c.y > -0.2:
        return "sack", side
    return "torso", side


def torso_w(p):
    u = smoothstep(1.85, 2.45, p.z)
    w = {"UpperTorso": u, "LowerTorso": 1 - u}
    if p.z < 1.2:
        lw = 0.2 * smoothstep(1.2, 0.8, p.z) * min(1.0, abs(p.x) / 0.5)
        leg = "LeftUpperLeg" if p.x > 0 else "RightUpperLeg"
        w = {k: v * (1 - lw) for k, v in w.items()}
        w[leg] = lw
    return w


def kind_weights(kind, side, p):
    s_ = "Left" if side > 0 else "Right"
    if kind == "head":
        return {"Head": 1.0}
    if kind == "curl":
        w = smoothstep(5.95, 6.4, p.z)
        return {"Head": 1 - w, "X_Curl": w}
    if kind == "scarf":
        h = smoothstep(3.3, 3.95, p.z)
        return {"UpperTorso": 1 - h, "Head": h}
    if kind == "shoulder":
        a = 0.8 * smoothstep(1.0, 2.4, abs(p.x))
        return {"UpperTorso": 1 - a, s_ + "UpperArm": a}
    if kind == "soft_arm":
        tor = 0.45 * smoothstep(3.0, 3.7, p.z)
        low = 1 - smoothstep(1.75, 2.55, p.z)
        hand = smoothstep(1.55, 0.95, p.z)
        return {
            "UpperTorso": tor,
            "LeftUpperArm": (1 - tor) * (1 - low),
            "LeftLowerArm": (1 - tor) * low * (1 - hand),
            "LeftHand": (1 - tor) * low * hand,
        }
    if kind == "hv_upper":
        return {"RightUpperArm": 1.0}
    if kind == "hv_lower":
        return {"RightLowerArm": 1.0}
    if kind == "hv_hand":
        return {"RightHand": 1.0}
    if kind == "clog":
        return {s_ + "Foot": 1.0}
    if kind == "sack":
        up = smoothstep(0.65, 1.2, p.z)
        foot = 0.7 * smoothstep(0.62, 0.35, p.z)
        top = 0.5 * smoothstep(1.1, 1.5, p.z)
        return {
            s_ + "UpperLeg": up * (1 - top) * (1 - foot),
            s_ + "LowerLeg": (1 - up) * (1 - foot),
            s_ + "Foot": foot,
            "LowerTorso": up * top,
        }
    return torso_w(p)


def weight_body(body):
    me = body.data
    pa = me.attributes["part"].data
    isl = islands(me)
    info = {}
    for vi, root in enumerate(isl):
        info.setdefault(root, []).append(vi)
    vpart = {}
    for poly in me.polygons:
        for vi in poly.vertices:
            vpart[vi] = PARTS[pa[poly.index].value]
    cls = {}
    for root, vs in info.items():
        cs = [me.vertices[i].co for i in vs]
        lo = V((min(q.x for q in cs), min(q.y for q in cs), min(q.z for q in cs)))
        hi = V((max(q.x for q in cs), max(q.y for q in cs), max(q.z for q in cs)))
        cls[root] = classify(vpart[vs[0]], (lo + hi) / 2, len(vs), lo.z)
    rigid_pt = {r: sum((me.vertices[i].co for i in vs), V()) / len(vs) for r, vs in info.items()}
    weights = []
    for v in me.vertices:
        kind, side = cls[isl[v.index]]
        pt = v.co
        if kind in ("torso", "scarf") and len(info[isl[v.index]]) < 100:
            pt = rigid_pt[isl[v.index]]  # patches, buttons, stitches, scarf: one weight per island (no stretch)
        if kind == "scarf":
            ww = {"UpperTorso": 0.5, "Head": 0.5}
        else:
            ww = kind_weights(kind, side, pt)
        weights.append({b: x for b, x in ww.items() if x > 1e-4})
    nb = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        nb[a].append(b)
        nb[b].append(a)
    soft = {"soft_arm", "shoulder", "sack", "torso"}
    for _ in range(2):
        new = []
        for i, own in enumerate(weights):
            if cls[isl[i]][0] not in soft:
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
    kinds = {}
    for k, _ in cls.values():
        kinds[k] = kinds.get(k, 0) + 1
    print("ISLAND KINDS", kinds)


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
        ("HatAttachment", "Head", V((0.2, -0.15, 5.85))),
        ("FaceFrontAttachment", "Head", V((0.3, -1.6, 4.6))),
        ("BodyBackAttachment", "UpperTorso", V((0.0, 1.3, 2.9))),
        ("SS_TrailTop", "UpperTorso", V((0.0, 1.25, 3.0))),
        ("SS_TrailBottom", "LowerTorso", V((0.0, 1.3, 1.4))),
        ("SS_VFX_Cast", "RightHand", V((-2.4, -1.1, 0.55))),
        ("SS_VFX_Core", "UpperTorso", V((0.1, -1.3, 2.7))),
    ]:
        socket(name, arm, bone, pos)


def main():
    if not bpy.app.background:
        raise SystemExit("rig_patchwork.py: run in background Blender only")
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
