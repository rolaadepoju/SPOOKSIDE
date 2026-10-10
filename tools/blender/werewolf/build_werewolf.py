"""Builds the production Werewolf default skin ("The Hunchback Hunter") on the frozen gameplay rig.

Background Blender only:
  blender -b --factory-startup --python tools/blender/werewolf/build_werewolf.py

Output: art/blender/monsters/werewolf/default/SS_Werewolf_Default.blend (source of truth).
Validate after: blender -b --factory-startup <that.blend> --python tools/blender/validate_skin.py

Construction (art bible + rig contract):
- Contract skeleton unchanged (opened from art/blender/rig/SS_Rig_Reference.blend). The hunch is
  mesh mass: the head sits forward/low of the upright Head bone, the crescent hump rides UpperTorso.
- Presentation-only X_ bones, all rest-pose safe: X_Tail_01..03 (curl tail), X_Ear_L/R, X_Jaw,
  X_Brow_L/R (facial acting). Gameplay never depends on them.
- Body: one sculpted mass (primitives -> voxel remesh -> smooth -> decimate), heat-weighted.
- Carved fur: curved teardrop tufts concentrated on hump, shoulders, cheeks, forearms, hips and
  tail (60/30/10); only a few tips curl. Rigid-weighted to the bone they belong to.
- Face: wedge snout, nose, brow tufts, separate jaw with oversized upper fangs, slanted carved-light
  eyes (separate SS_Werewolf_Default_Eyes object, glow material) with dark slit pupils.
- Paint regions are stored as a face attribute "paint" for the material pass (Pass E).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import spooky_rig  # noqa: E402

REPO = spooky_rig.REPO
TEMPLATE = os.path.join(REPO, "art", "blender", "rig", "SS_Rig_Reference.blend")
OUT = os.path.join(REPO, "art", "blender", "monsters", "werewolf", "default", "SS_Werewolf_Default.blend")

BODY_TRIS = 3500
ARM_SHARE = 0.16  # share of the body triangle budget per arm shell  # decimate target for the sculpted body (budget hypothesis 8k total)
HEAD_DROP = -0.15  # V7 lower head

# Paint region ids (face attribute "paint"), consumed by the material pass.
P_FUR, P_FUR_DARK, P_CREAM, P_BONE, P_NOSE, P_INNER_EAR, P_PUPIL, P_MOUTH = range(8)


def require_background():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b --factory-startup, never in a live Blender session")


# ---- primitives ------------------------------------------------------------------------------

# Authored weight regions: while REGION is set, every body primitive records itself with the bones
# (and biases) its surface may follow. Heat weights leaked badly across this rig (webbing from the
# thighs to the wrists, chest dragged by the arms), so the body uses region weights instead.
PRIMS = []
REGION = None
SHELL = "core"  # which separately-remeshed shell the next primitives belong to


class region:
    def __init__(self, **bones):
        self.bones = bones

    def __enter__(self):
        global REGION
        REGION = self.bones

    def __exit__(self, *exc):
        global REGION
        REGION = None


def ellipsoid(bm, center, radii, rot=(0, 0, 0), segs=20, rings=12):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    rmat = Euler([math.radians(a) for a in rot]).to_matrix()
    m = Matrix.Translation(Vector(center)) @ rmat.to_4x4()
    for v in geom["verts"]:
        v.co = m @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    if REGION is not None:
        PRIMS.append((Vector(center), Vector(radii), rmat.inverted(), dict(REGION), SHELL))
    return geom["verts"]


def bezier(p0, p1, p2, t):
    return p0 * (1 - t) ** 2 + p1 * 2 * (1 - t) * t + p2 * t * t


def tuft(bm, base, ctrl, tip, r0, flat=0.55, segs=5, steps=5, curl=0.0, up=(0, 0, 1)):
    """Carved fur clump: a curved, flattened teardrop that tapers to a point.
    curl > 0 bends the last third back on itself (the SPOOKSIDE curl motif, use sparingly)."""
    p0, p1, p2 = Vector(base), Vector(ctrl), Vector(tip)
    pts = [bezier(p0, p1, p2, i / steps) for i in range(steps + 1)]
    if curl > 0:
        last = pts[-1]
        direction = (pts[-1] - pts[-2]).normalized()
        side = direction.cross(Vector(up)).normalized()
        bend = side.cross(direction).normalized()
        for k in range(1, 4):
            a = k * curl * 0.9
            pts.append(last + direction * (math.sin(a) * r0 * 0.9) + bend * ((1 - math.cos(a)) * r0 * 0.9))
    count = len(pts)
    rings = []
    flat_axis = Vector(up)
    tip_layer = bm.verts.layers.float.get("tip")  # 0 at the clump base -> 1 at its point (texture gradient)
    for i, p in enumerate(pts):
        t = i / (count - 1)
        forward = (pts[min(i + 1, count - 1)] - pts[max(i - 1, 0)]).normalized()
        side = forward.cross(flat_axis)
        if side.length < 1e-4:
            side = forward.orthogonal()
        side.normalize()
        normal = side.cross(forward).normalized()
        radius = r0 * (1.0 - t) ** 0.9 * (1.0 + 0.35 * math.sin(math.pi * min(t * 1.6, 1.0)))
        radius = max(radius, 0.004)
        ring = []
        for j in range(segs):
            a = 2 * math.pi * j / segs
            v = bm.verts.new(p + side * math.cos(a) * radius + normal * math.sin(a) * radius * flat)
            if tip_layer is not None:
                v[tip_layer] = t
            ring.append(v)
        rings.append(ring)
    faces = []
    for a, b in zip(rings, rings[1:]):
        for j in range(segs):
            k = (j + 1) % segs
            faces.append(bm.faces.new((a[j], a[k], b[k], b[j])))
    faces.append(bm.faces.new(list(reversed(rings[0]))))
    tip_vert = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.02)
    if tip_layer is not None:
        tip_vert[tip_layer] = 1.0
    for j in range(segs):
        k = (j + 1) % segs
        faces.append(bm.faces.new((rings[-1][j], rings[-1][k], tip_vert)))
    return faces


def horn(bm, base, ctrl, tip, r0, segs=7, steps=6):
    """Round, curved, tapered spike: claws and fangs."""
    return tuft(bm, base, ctrl, tip, r0, flat=1.0, segs=segs, steps=steps)


# ---- rig -------------------------------------------------------------------------------------

def open_template():
    bpy.ops.wm.open_mainfile(filepath=TEMPLATE)
    ref = bpy.data.collections.get("SS_Reference_DoNotExport")
    if ref:
        for obj in list(ref.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(ref)
    armature = bpy.data.objects["SS_Rig"]
    armature.name = "SS_Werewolf_Default_Rig"
    return armature


X_BONES = [
    # name, parent, head, tail
    ("X_Tail_01", "LowerTorso", (0, 0.72, 2.3), (0, 1.3, 2.02)),
    ("X_Tail_02", "X_Tail_01", (0, 1.3, 2.02), (0, 1.9, 1.82)),
    ("X_Tail_03", "X_Tail_02", (0, 1.9, 1.82), (0, 2.45, 2.25)),
    ("X_Ear_L", "Head", (0.36, -0.55, 4.66 + HEAD_DROP), (0.78, -0.45, 5.45 + HEAD_DROP)),
    ("X_Ear_R", "Head", (-0.36, -0.55, 4.66 + HEAD_DROP), (-0.78, -0.45, 5.45 + HEAD_DROP)),
    ("X_Jaw", "Head", (0, -0.62, 4.08 + HEAD_DROP), (0, -1.5, 3.92 + HEAD_DROP)),
    ("X_Brow_L", "Head", (0.12, -1.18, 4.56 + HEAD_DROP), (0.5, -1.14, 4.6 + HEAD_DROP)),
    ("X_Brow_R", "Head", (-0.12, -1.18, 4.56 + HEAD_DROP), (-0.5, -1.14, 4.6 + HEAD_DROP)),
]


def add_x_bones(armature):
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in X_BONES:
        bone = armature.data.edit_bones.new(name)
        bone.head = head
        bone.tail = tail
        bone.parent = armature.data.edit_bones[parent]
        bone.use_connect = False
        bone.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")


# ---- body ------------------------------------------------------------------------------------

H = HEAD_DROP


def beads(bm, points, radii, step=0.09):
    """Continuous tapered tube: spheres along a polyline with per-point radii (smoothly lerped).
    Remesh + smooth turns it into one flowing form (no sausage segments)."""
    pts = [Vector(p) for p in points]
    for (a, ra), (b, rb) in zip(zip(pts, radii), zip(pts[1:], radii[1:])):
        seg = (b - a).length
        n = max(2, int(seg / step))
        for i in range(n):
            t = i / n
            r = ra + (rb - ra) * (t * t * (3 - 2 * t))
            ellipsoid(bm, a + (b - a) * t, (r, r, r), segs=12, rings=8)
    ellipsoid(bm, pts[-1], (radii[-1],) * 3, segs=12, rings=8)


# Head layout (Blender space, incl. HEAD_DROP): skull pulled back so a long wedge snout fits inside
# the forward-reach limit (front >= -1.76).
EYE_Z = 4.4 + HEAD_DROP
EYE_X = 0.27


def body_forms(bm, arm_bms):
    global SHELL
    with region(UpperTorso=1.0):
        ellipsoid(bm, (0, 0.4, 4.55), (1.3, 0.95, 0.85), rot=(30, 0, 0))  # crescent hump
        ellipsoid(bm, (0, -0.42, 3.55), (1.18, 0.8, 0.95))  # chest
    with region(UpperTorso=1.0, LowerTorso=1.0):
        ellipsoid(bm, (0, -0.1, 2.72), (0.78, 0.6, 0.55))  # belly
    with region(LowerTorso=1.0):
        ellipsoid(bm, (0, 0.15, 2.2), (0.86, 0.66, 0.46))  # pelvis
    with region(UpperTorso=1.0, Head=1.5):
        ellipsoid(bm, (0, -0.52, 4.08 + H * 0.5), (0.52, 0.5, 0.48))  # neck bridge
    with region(Head=1.0):
        ellipsoid(bm, (0, -0.72, 4.36 + H), (0.6, 0.55, 0.54))  # skull (front ~ -1.27)
        ellipsoid(bm, (0, -1.02, 4.52 + H), (0.52, 0.24, 0.17), rot=(-8, 0, 0))  # brow ridge
        ellipsoid(bm, (0, -1.3, 4.2 + H), (0.27, 0.44, 0.22), rot=(-6, 0, 0))  # snout wedge (tip ~ -1.74)
        ellipsoid(bm, (0, -1.16, 4.34 + H), (0.24, 0.42, 0.15), rot=(-10, 0, 0))  # flat nose bridge
        for s in (1, -1):
            ellipsoid(bm, (0.44 * s, -0.86, 4.12 + H), (0.29, 0.34, 0.27))  # cheeks
    for s in (1, -1):
        side = "Left" if s > 0 else "Right"
        ua, la, hand = side + "UpperArm", side + "LowerArm", side + "Hand"
        ul, ll, foot = side + "UpperLeg", side + "LowerLeg", side + "Foot"
        # Shoulder mass: shared by torso and arm (torso-biased so a raised arm doesn't tear the hump).
        with region(UpperTorso=2.2, **{ua: 1.0}):
            ellipsoid(bm, (1.2 * s, -0.15, 4.1), (0.76, 0.7, 0.66))
        SHELL, core, bm = side, bm, arm_bms[s]
        # Arm: upper arm -> Popeye forearm -> narrower wrist (only arm bones).
        with region(**{ua: 1.0, la: 1.0, hand: 0.6}):
            beads(bm, [(1.28 * s, -0.12, 3.9), (1.47 * s, -0.18, 3.05), (1.56 * s, -0.36, 2.45), (1.6 * s, -0.46, 1.92)], [0.58, 0.5, 0.64, 0.42])
        with region(**{hand: 1.0}):
            ellipsoid(bm, (1.6 * s, -0.55, 1.55), (0.6, 0.6, 0.38))  # paw palm
            for k in range(4):  # knuckles
                ellipsoid(bm, ((1.6 + (k - 1.5) * 0.24) * s, -0.96, 1.4), (0.15, 0.17, 0.17), segs=10, rings=6)
            ellipsoid(bm, (1.27 * s, -0.8, 1.6), (0.15, 0.18, 0.15), segs=10, rings=6)  # thumb
        SHELL, bm = "core", core
        # Leg: haunch (pelvis + thigh) -> shin -> paw.
        with region(LowerTorso=0.8, **{ul: 1.0}):
            ellipsoid(bm, (0.62 * s, 0.25, 1.78), (0.6, 0.66, 0.62), rot=(15, 0, 0))
        with region(**{ul: 1.0, ll: 1.0, foot: 0.5}):
            beads(bm, [(0.58 * s, 0.25, 1.3), (0.52 * s, 0.2, 0.8), (0.52 * s, 0.0, 0.32)], [0.46, 0.38, 0.33])
        with region(**{foot: 1.0}):
            ellipsoid(bm, (0.52 * s, -0.2, 0.2), (0.44, 0.6, 0.2))  # paw foot
            for k in range(3):  # toes
                ellipsoid(bm, ((0.52 + (k - 1) * 0.24) * s, -0.7, 0.14), (0.13, 0.16, 0.13), segs=10, rings=6)
    # Tail: thick root tapering into the curl (cosmetic X_ chain; root blends into the pelvis).
    with region(LowerTorso=0.7, X_Tail_01=1.0, X_Tail_02=1.0, X_Tail_03=1.0):
        beads(bm, [(0, 0.72, 2.3), (0, 1.3, 2.02), (0, 1.9, 1.82), (0, 2.38, 1.98), (0, 2.55, 2.32), (0, 2.38, 2.62), (0, 2.12, 2.55)],
              [0.52, 0.47, 0.4, 0.33, 0.27, 0.21, 0.16], step=0.1)


def remesh_shell(name, bm, tris):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    remesh = obj.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = 0.045
    smooth = obj.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = 0.8
    smooth.iterations = 14
    for step in ("remesh", "decimate"):
        depsgraph = bpy.context.evaluated_depsgraph_get()
        baked = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
        obj.modifiers.clear()
        obj.data = baked
        if step == "remesh":
            current = sum(len(p.vertices) - 2 for p in obj.data.polygons)
            decimate = obj.modifiers.new("Decimate", "DECIMATE")
            decimate.ratio = min(1.0, tris / max(current, 1))
    return obj


def sculpt_body(armature):
    """Core (torso, head, legs, tail) and each arm are remeshed as separate shells (the arm root
    sinks into the shoulder mass), weighted per shell, then joined into one body object."""
    core = bmesh.new()
    arm_bms = {1: bmesh.new(), -1: bmesh.new()}
    body_forms(core, arm_bms)
    body = remesh_shell("SS_Werewolf_Default_Body", core, BODY_TRIS * (1 - 2 * ARM_SHARE))
    region_weights(body, armature, "core")
    for s, side in ((1, "Left"), (-1, "Right")):
        arm = remesh_shell(f"SS_Werewolf_{side}Arm", arm_bms[s], BODY_TRIS * ARM_SHARE)
        region_weights(arm, armature, side)
        join(body, arm)
    body.data.name = "SS_Werewolf_Default_Body"
    for poly in body.data.polygons:
        poly.use_smooth = True
    body.parent = armature
    mod = body.modifiers.new("Armature", "ARMATURE")
    mod.object = armature
    return body


def segment_distance(point, head, tail):
    axis = tail - head
    length_sq = axis.length_squared
    t = 0.0 if length_sq == 0 else max(0.0, min(1.0, (point - head).dot(axis) / length_sq))
    return (point - (head + axis * t)).length


def region_weights(body, armature, shell, falloff=2.4, smooth_iterations=5):
    """Each vertex takes the region of the primitive it is most inside (normalized ellipsoid
    distance), blends by inverse distance across that region's bones only (with biases), then the
    weights are smoothed over mesh adjacency so region seams blend into joints."""
    segments = {b.name: (armature.matrix_world @ b.head_local, armature.matrix_world @ b.tail_local) for b in armature.data.bones}
    mesh = body.data
    weights = []
    for vert in mesh.vertices:
        p = body.matrix_world @ vert.co
        best, best_d = None, 1e9
        for center, radii, inv_rot, bones, prim_shell in PRIMS:
            if prim_shell != shell:
                continue
            local = inv_rot @ (p - center)
            d = Vector((local.x / radii.x, local.y / radii.y, local.z / radii.z)).length
            if d < best_d:
                best, best_d = bones, d
        raw = {}
        for bone, bias in best.items():
            head, tail = segments[bone]
            raw[bone] = bias / max(segment_distance(p, head, tail), 0.05) ** falloff
        total = sum(raw.values())
        weights.append({b: w / total for b, w in raw.items()})
    # adjacency smoothing
    neighbours = [[] for _ in mesh.vertices]
    for edge in mesh.edges:
        a, b = edge.vertices
        neighbours[a].append(b)
        neighbours[b].append(a)
    for _ in range(smooth_iterations):
        smoothed = []
        for i, own in enumerate(weights):
            acc = dict((k, v * 0.5) for k, v in own.items())
            n = neighbours[i]
            for j in n:
                for k, v in weights[j].items():
                    acc[k] = acc.get(k, 0.0) + 0.5 * v / len(n)
            smoothed.append(acc)
        weights = smoothed
    groups = {}
    for i, w in enumerate(weights):
        top = sorted(w.items(), key=lambda kv: kv[1], reverse=True)[:4]
        top = [(k, v) for k, v in top if v > 0.01]
        total = sum(v for _, v in top)
        for bone, value in top:
            if bone not in groups:
                groups[bone] = body.vertex_groups.new(name=bone)
            groups[bone].add([i], value / total, "REPLACE")


SHOULDER_ARM_DAMP = 0.35


def surface_follow(fur, body, pieces):
    """Accent pieces added under "@surface" take, as a whole, the weights of the body vertex
    nearest to the piece's sunk base, so shoulder/hip clumps ride the deforming surface instead
    of floating (and a single clump never tears across two regions)."""
    from mathutils.kdtree import KDTree
    tree = KDTree(len(body.data.vertices))
    for v in body.data.vertices:
        tree.insert(body.matrix_world @ v.co, v.index)
    tree.balance()
    body_groups = {g.index: g.name for g in body.vertex_groups}
    for piece in pieces:
        best = min((tree.find(fur.matrix_world @ fur.data.vertices[i].co) for i in piece), key=lambda hit: hit[2])
        # Shoulder clumps keep only part of the arm's share (UpperArm), so a forward reach
        # slides the arm under them instead of levering whole clumps upright (Pass G bunching).
        weights = {body_groups[gw.group]: gw.weight * (SHOULDER_ARM_DAMP if body_groups[gw.group].endswith("UpperArm") else 1.0)
                   for gw in body.data.vertices[best[1]].groups}
        total = sum(weights.values()) or 1.0
        for name, w in weights.items():
            target = fur.vertex_groups.get(name) or fur.vertex_groups.new(name=name)
            target.add(piece, w / total, "REPLACE")


# ---- accents ---------------------------------------------------------------------------------

class Accents:
    """Collects accent geometry per bone and paint region, then becomes one mesh object.

    Pieces are tracked with int "piece" layers on verts and faces, never by index ranges:
    bmesh.ops.create_uvsphere frees pole verts internally and later pieces reuse those slots,
    so a new piece's verts can appear inside an earlier piece's index range."""

    def __init__(self):
        self.bm = bmesh.new()
        self.vpiece = self.bm.verts.layers.int.new("piece")
        self.fpiece = self.bm.faces.layers.int.new("piece")
        self.bm.verts.layers.float.new("tip")
        self.pieces = []  # (bone, paint) per piece id - 1

    def add(self, bone, paint, builder):
        builder(self.bm)
        pid = len(self.pieces) + 1
        self.pieces.append((bone, paint))
        for v in self.bm.verts:
            if v[self.vpiece] == 0:
                v[self.vpiece] = pid
        for f in self.bm.faces:
            if f[self.fpiece] == 0:
                f[self.fpiece] = pid

    def to_object(self, name):
        paint = self.bm.faces.layers.int.new("paint")
        for f in self.bm.faces:
            f[paint] = self.pieces[f[self.fpiece] - 1][1]
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        groups = {}
        self.surface_pieces = {}
        vp = mesh.attributes["piece"]
        for v in mesh.vertices:
            pid = vp.data[v.index].value
            bone = self.pieces[pid - 1][0]
            if bone == "@surface":
                self.surface_pieces.setdefault(pid, []).append(v.index)
                continue
            if bone == "@jaw":
                # graded Head -> X_Jaw by height: the piece stretches open with the jaw
                t = min(1.0, max(0.0, (JAW_BLEND_TOP - v.co.z) / (JAW_BLEND_TOP - JAW_BLEND_BOTTOM)))
                t = t * t * (3 - 2 * t)
                for name, w in (("Head", 1.0 - t), ("X_Jaw", t)):
                    if w > 0.001:
                        if name not in groups:
                            groups[name] = obj.vertex_groups.new(name=name)
                        groups[name].add([v.index], w, "REPLACE")
                continue
            if bone not in groups:
                groups[bone] = obj.vertex_groups.new(name=bone)
            groups[bone].add([v.index], 1.0, "REPLACE")
        self.surface_pieces = list(self.surface_pieces.values())
        for attr_name in ("piece",):
            for attr in [a for a in mesh.attributes if a.name == attr_name]:
                mesh.attributes.remove(attr)
        for poly in obj.data.polygons:
            poly.use_smooth = True
        return obj


# Jaw-blend band (Blender space): above TOP follows Head, below BOTTOM follows X_Jaw.
JAW_BLEND_TOP = 3.84 + HEAD_DROP
JAW_BLEND_BOTTOM = 3.68 + HEAD_DROP


def surface_point(body, x, z, default_y):
    """First hit of a ray from the front (-Y) onto the sculpted body at (x, z)."""
    from mathutils.bvhtree import BVHTree
    depsgraph = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(body, depsgraph)
    hit = tree.ray_cast(Vector((x, -4.0, z)), Vector((0, 1, 0)))
    return hit[0] if hit and hit[0] is not None else Vector((x, default_y, z))


def build_accents(body):
    acc = Accents()
    h = H
    for s in (1, -1):
        side = "L" if s > 0 else "R"
        limb = "Left" if s > 0 else "Right"
        # Ears: broad leaf tufts, swept up and out, flat to the front, with a rust inner-ear plate.
        acc.add(f"X_Ear_{side}", P_FUR_DARK, lambda bm, s=s: tuft(bm, (0.33 * s, -0.56, 4.5 + h), (0.62 * s, -0.6, 4.92 + h), (0.82 * s, -0.46, 5.42 + h), 0.42, flat=0.3, segs=8, steps=8, up=(0, -1, 0)))
        acc.add(f"X_Ear_{side}", P_INNER_EAR, lambda bm, s=s: tuft(bm, (0.38 * s, -0.72, 4.6 + h), (0.6 * s, -0.75, 4.92 + h), (0.75 * s, -0.62, 5.26 + h), 0.25, flat=0.2, segs=6, steps=6, up=(0, -1, 0)))
        # Brows: chunky carved tufts, inner end low -> V-shaped predator brow (acting via X_Brow).
        acc.add(f"X_Brow_{side}", P_FUR_DARK, lambda bm, s=s: tuft(bm, (0.06 * s, -1.22, 4.42 + h), (0.32 * s, -1.3, 4.55 + h), (0.62 * s, -1.12, 4.64 + h), 0.15, flat=0.55, segs=6, steps=6))
        # Cheek ruff: cream tufts sweeping back; the lower one curls on one side only.
        acc.add("Head", P_CREAM, lambda bm, s=s: tuft(bm, (0.6 * s, -0.92, 4.12 + h), (0.95 * s, -0.86, 4.02 + h), (1.12 * s, -0.56, 3.9 + h), 0.22))
        acc.add("Head", P_CREAM, lambda bm, s=s: tuft(bm, (0.52 * s, -0.86, 3.9 + h), (0.84 * s, -0.76, 3.66 + h), (0.95 * s, -0.46, 3.5 + h), 0.2, curl=0.9 if s > 0 else 0.0))
        # Shoulder clumps (bases sunk into the mass): sweep back and out over the hump.
        acc.add("@surface", P_FUR, lambda bm, s=s: tuft(bm, (1.12 * s, -0.22, 4.48), (1.68 * s, -0.06, 4.78), (2.0 * s, 0.4, 4.6), 0.34))
        acc.add("@surface", P_FUR_DARK, lambda bm, s=s: tuft(bm, (0.82 * s, 0.18, 4.92), (1.2 * s, 0.6, 5.22), (1.38 * s, 1.15, 4.98), 0.32))
        acc.add("@surface", P_FUR, lambda bm, s=s: tuft(bm, (1.48 * s, -0.02, 3.8), (1.95 * s, 0.15, 3.86), (2.02 * s, 0.55, 3.55), 0.26, curl=0.9 if s > 0 else 0.0))
        # Shoulder fur shingles: overlapping carved clumps lying flat on the shoulder mass,
        # pointing down/back, so the big forms read as fur rather than balloon muscle.
        acc.add("@surface", P_FUR_DARK, lambda bm, s=s: tuft(bm, (1.55 * s, -0.35, 4.45), (1.86 * s, -0.36, 4.1), (1.95 * s, -0.26, 3.7), 0.3, flat=0.35, up=(1, 0, 0)))
        acc.add("@surface", P_FUR, lambda bm, s=s: tuft(bm, (1.5 * s, 0.15, 4.5), (1.82 * s, 0.26, 4.15), (1.9 * s, 0.38, 3.75), 0.28, flat=0.35, up=(1, 0, 0)))
        acc.add("@surface", P_FUR, lambda bm, s=s: tuft(bm, (1.25 * s, -0.6, 4.35), (1.5 * s, -0.8, 4.0), (1.6 * s, -0.74, 3.6), 0.26, flat=0.35, up=(1, 0, 0)))
        acc.add("@surface", P_FUR_DARK, lambda bm, s=s: tuft(bm, (0.7 * s, 0.6, 5.0), (1.0 * s, 0.95, 4.72), (1.06 * s, 1.2, 4.3), 0.3, flat=0.35, up=(1, 0, 0)))
        # Forearm tuft swept back from the elbow.
        acc.add(f"{limb}LowerArm", P_FUR_DARK, lambda bm, s=s: tuft(bm, (1.72 * s, -0.22, 2.86), (2.1 * s, 0.14, 2.84), (2.12 * s, 0.5, 2.5), 0.22))
        # Hip skirt: tufts hanging down/back over the R15 hip joint.
        acc.add("@surface", P_FUR_DARK, lambda bm, s=s: tuft(bm, (0.72 * s, 0.08, 2.38), (0.98 * s, 0.25, 2.1), (0.98 * s, 0.42, 1.7), 0.26))
        # Claws: big curved bone claws, 4 per paw, 3 per foot.
        for k in range(4):
            x = (1.6 + (k - 1.5) * 0.24) * s
            acc.add(f"{limb}Hand", P_BONE, lambda bm, x=x: horn(bm, (x, -1.04, 1.34), (x, -1.36, 1.26), (x, -1.46, 0.96), 0.08, segs=5, steps=4))
        for k in range(3):
            x = (0.52 + (k - 1) * 0.24) * s
            acc.add(f"{limb}Foot", P_BONE, lambda bm, x=x: horn(bm, (x, -0.8, 0.14), (x, -0.96, 0.12), (x, -1.02, 0.02), 0.06, segs=5, steps=3))
        # Featured fangs: oversized upper canines over the jaw; small lower fangs on X_Jaw.
        acc.add("Head", P_BONE, lambda bm, s=s: horn(bm, (0.16 * s, -1.5, 3.84 + h + 0.15), (0.18 * s, -1.57, 3.7 + h + 0.15), (0.15 * s, -1.54, 3.5 + h + 0.15), 0.07))
        acc.add("X_Jaw", P_BONE, lambda bm, s=s: horn(bm, (0.13 * s, -1.38, 3.8 + h + 0.15), (0.13 * s, -1.43, 3.9 + h + 0.15), (0.12 * s, -1.42, 3.98 + h + 0.15), 0.045, segs=6, steps=4))
        # Carved eye sockets: near-black almond recesses the glow plates sit in.
        hit = surface_point(body, EYE_X * s, EYE_Z, -1.25)
        acc.add("Head", P_NOSE, lambda bm, s=s, hit=hit: ellipsoid(bm, hit + Vector((0, 0.005, 0)), (0.2, 0.05, 0.11), rot=(0, -18 * s, 14 * s), segs=10, rings=6))
    # Collar ruff (cream, pointing down, flat to the front): breaks the chest without noise.
    acc.add("@surface", P_CREAM, lambda bm: tuft(bm, (0, -1.0, 3.98), (0, -1.2, 3.62), (0, -1.1, 3.2), 0.3, flat=0.45, up=(0, -1, 0)))
    for s in (1, -1):
        acc.add("@surface", P_CREAM, lambda bm, s=s: tuft(bm, (0.36 * s, -0.95, 3.98), (0.5 * s, -1.12, 3.64), (0.44 * s, -1.02, 3.3), 0.24, flat=0.45, up=(0, -1, 0)))
    # Hump crest hackles (flat side-to-side, read as fins in profile): detail concentrated here.
    acc.add("@surface", P_FUR_DARK, lambda bm: tuft(bm, (0, 0.48, 5.08), (0, 0.98, 5.3), (0, 1.45, 5.05), 0.34, up=(1, 0, 0)))
    acc.add("@surface", P_FUR_DARK, lambda bm: tuft(bm, (0, 0.98, 4.7), (0, 1.48, 4.7), (0, 1.75, 4.35), 0.3, up=(1, 0, 0)))
    acc.add("@surface", P_FUR, lambda bm: tuft(bm, (0, 1.18, 4.05), (0, 1.58, 3.92), (0, 1.7, 3.55), 0.26, up=(1, 0, 0)))
    # Tail: a mid tuft, and the tip ends in the signature curl.
    acc.add("X_Tail_02", P_FUR_DARK, lambda bm: tuft(bm, (0, 1.6, 2.28), (0, 2.0, 2.45), (0, 2.25, 2.3), 0.24, up=(1, 0, 0)))
    acc.add("X_Tail_03", P_CREAM, lambda bm: tuft(bm, (0, 2.28, 2.5), (0, 2.42, 2.82), (0, 2.18, 2.95), 0.2, curl=1.1, up=(1, 0, 0)))
    # Nose at the snout tip (front stays inside the reach limit).
    acc.add("Head", P_NOSE, lambda bm: ellipsoid(bm, (0, -1.63, 4.28 + h), (0.16, 0.1, 0.11), segs=10, rings=6))
    # Mouth cavity: one dark-red sack from palate to jaw, graded Head -> X_Jaw by height, so an
    # open jaw stretches a continuous cavity instead of revealing the chin/chest through a gap.
    acc.add("@jaw", P_MOUTH, lambda bm: ellipsoid(bm, (0, -1.04, 3.79 + h), (0.24, 0.36, 0.13), rot=(-6, 0, 0), segs=10, rings=6))
    # Lip corners: fur cheek webs graded the same way; they close the mouth sides when open.
    for s in (1, -1):
        acc.add("@jaw", P_FUR, lambda bm, s=s: ellipsoid(bm, (0.25 * s, -0.98, 3.8 + h), (0.07, 0.3, 0.14), rot=(-6, 0, 0), segs=8, rings=5))
    # Lower jaw on X_Jaw (opens for attack/hit/victory acting).
    acc.add("X_Jaw", P_FUR, lambda bm: ellipsoid(bm, (0, -1.16, 3.88 + h), (0.27, 0.38, 0.15), segs=12, rings=6))
    fur = acc.to_object("SS_Werewolf_Default_Fur")
    surface_follow(fur, body, acc.surface_pieces)
    return fur


def build_eyes(body):
    """Carved-light eyes: slanted almond glow plates sitting in the carved sockets, with dark
    vertical-slit pupils nudged toward the nose (focused). Separate object for the glow material."""
    acc = Accents()
    for s in (1, -1):
        hit = surface_point(body, EYE_X * s, EYE_Z, -1.25)
        acc.add("Head", P_FUR, lambda bm, s=s, hit=hit: ellipsoid(bm, hit + Vector((0, -0.03, 0)), (0.165, 0.04, 0.085), rot=(0, -18 * s, 14 * s), segs=12, rings=6))
        acc.add("Head", P_PUPIL, lambda bm, s=s, hit=hit: ellipsoid(bm, hit + Vector((-0.025 * s, -0.075, 0.0)), (0.05, 0.02, 0.095), rot=(0, -10 * s, 14 * s), segs=10, rings=6))
    return acc.to_object("SS_Werewolf_Default_Eyes")


# ---- assembly --------------------------------------------------------------------------------

def bind(obj, armature):
    obj.parent = armature
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = armature


def join(target, other):
    bpy.ops.object.select_all(action="DESELECT")
    other.select_set(True)
    target.select_set(True)
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.join()


def limit_and_normalize(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.01)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)


def socket(name, armature, bone, offset):
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_type = "ARROWS"
    empty.empty_display_size = 0.3
    bpy.context.scene.collection.objects.link(empty)
    head = armature.matrix_world @ armature.data.bones[bone].head_local
    empty.parent = armature
    empty.parent_type = "BONE"
    empty.parent_bone = bone
    empty.matrix_world = Matrix.Translation(head + Vector(offset))


def sockets(armature):
    h = H
    for name, bone, offset in [
        ("HatAttachment", "Head", (0, -0.85, 0.42 + h)),  # on the skull between the ears
        ("FaceFrontAttachment", "Head", (0, -1.62, -0.05 + h)),
        ("BodyBackAttachment", "UpperTorso", (0, 0.95, 1.65)),
        ("SS_TrailTop", "UpperTorso", (0, 1.2, 2.2)),
        ("SS_TrailBottom", "LowerTorso", (0, 0.75, 0.15)),
        ("SS_VFX_Cast", "RightHand", (-0.13, -1.0, -1.05)),
        ("SS_VFX_Core", "UpperTorso", (0, -0.3, 0.95)),
    ]:
        socket(name, armature, bone, offset)


def paint_body(body):
    """Body faces get a paint region from position: cream belly/chest panel and inner forearm,
    dark fur on the back/hump/lower legs, base fur elsewhere. Accent objects already carry ids."""
    mesh = body.data
    attr = mesh.attributes.new("paint", "INT", "FACE")
    is_body = mesh.attributes.new("is_body", "INT", "FACE")  # bake: body uses smooth position masks
    for poly in mesh.polygons:
        is_body.data[poly.index].value = 1
    for poly in mesh.polygons:
        c = poly.center
        region = P_FUR
        if c.y < -0.55 and 2.5 < c.z < 4.0 and abs(c.x) < 0.75:
            region = P_CREAM  # chest / belly panel
        elif c.y < -1.05 and abs(c.x) < 0.38 and 3.85 + H < c.z < 4.35 + H:
            region = P_CREAM  # muzzle
        elif c.y > 0.55 and c.z > 3.6:
            region = P_FUR_DARK  # back of the hump
        elif c.z < 0.75 or (abs(c.x) > 1.2 and c.z < 1.85 and c.y < -0.6):
            region = P_FUR_DARK  # lower legs, paw fronts
        attr.data[poly.index].value = region


def main():
    require_background()
    armature = open_template()
    add_x_bones(armature)
    body = sculpt_body(armature)
    paint_body(body)
    fur = build_accents(body)
    eyes = build_eyes(body)
    # Join rigid accents into the body (vertex groups merge by name; paint attribute carried).
    for mod in list(body.modifiers):
        if mod.type == "ARMATURE":
            body.modifiers.remove(mod)
    join(body, fur)
    bind(body, armature)
    bind(eyes, armature)
    limit_and_normalize(body)
    limit_and_normalize(eyes)
    sockets(armature)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    tris = sum(len(p.vertices) - 2 for o in (body, eyes) for p in o.data.polygons)
    print(f"BUILT {OUT} body_tris={sum(len(p.vertices) - 2 for p in body.data.polygons)} total_tris={tris}")


if __name__ == "__main__":
    main()
