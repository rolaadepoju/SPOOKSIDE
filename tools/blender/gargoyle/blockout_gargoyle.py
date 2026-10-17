"""Gargoyle blockout, round 2 ("the rooftop grump", Grumble Perch): primitives, groups and the contract report.

Background Blender only:
  blender -b --factory-startup --python tools/blender/gargoyle/blockout_gargoyle.py

Lead correction (Checkpoint A): the wings fold like a closed bat-wing cloak (a thick slab per side with a knuckle
peak hooking up and out, three chunky finger folds and a scalloped trailing edge, one wing higher and more open),
the head is a heavy rounded dome (brow shelf, jowls wider than the brow, crooked downturned mouth, flat top with the
moss cap, stubby horns), the torso is a pear with a big low belly, the arms thicken toward spade hands and the tail
is a short thick curl. build_gargoyle.py imports this module and unions the groups into the production mesh.

Blender coordinates: 1 BU = 1 stud, Z up, the character faces -Y, origin on the ground under the root.
Contract limits: front reach y >= -1.76, width <= 6.31, height <= 8.19, carry gap >= 0.5.
Every primitive belongs to a GROUP (head, torso, arm+, arm-, leg+, leg-, wing+, wing-, tail) and a PART (a material
colour: stone, wing, chip, moss, crack, ink, eyes). Cracks and the mouth are painted by the bake (see CRACKS and
MOUTH); the blockout shows them as thin slivers.
"""

import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND_OUT = os.path.join(
    REPO, "art", "blender", "monsters", "gargoyle", "explore", "SS_Gargoyle_Blockout.blend"
)

CARRY = Vector((0, -1.5, 8.69))
PUMPKIN_R = 1.25

PALETTE = {
    "stone": "#746B80",
    "wing": "#5F5771",
    "chip": "#A39BAD",
    "moss": "#3D7B6B",
    "crack": "#E9A23B",
    "ink": "#2A2236",
    "eyes": "#FFB347",
}
PARTS = list(PALETTE)
GROUPS = ["head", "torso", "arm+", "arm-", "leg+", "leg-", "wing+", "wing-", "tail"]

HEAD_C = (0.0, -0.3, 4.3)
HEAD_TOP, HEAD_BOTTOM = 5.55, 2.9  # moss cap top, chin bottom (head share of height)

# Painted details, in 2D on a surface facing `normal`: (normal, [(u, v) ...]) with (u, v) = (x, z) for the front
# and back, (y, z) for the sides.
CRACKS = [
    ((0, -1, 0), [(0.45, 2.95), (0.3, 2.55), (0.5, 2.15), (0.4, 1.8)]),
    ((0, 1, 0), [(2.0, 5.0), (1.9, 4.4), (2.1, 3.8)]),
    ((-1, 0, 0), [(-0.2, 4.9), (0.1, 4.4), (-0.1, 4.0)]),
    ((0, -1, 0), [(-1.5, 4.05), (-1.3, 3.8), (-1.5, 3.5), (-1.35, 3.3)]),
]
# Painted chip notches (approximate surface points x, y, z and radius): snapped to the nearest hi-res vertex.
NOTCHES = [
    (-1.3, -1.6, 4.95, 0.16), (1.1, -1.6, 4.95, 0.15), (-1.7, -1.2, 3.85, 0.17), (1.75, -1.0, 3.7, 0.15),
    (2.7, -1.2, 1.1, 0.14), (2.1, -1.35, 1.05, 0.12), (-2.6, -1.3, 1.1, 0.14), (-2.95, -0.9, 0.9, 0.13),
    (2.55, 0.8, 6.0, 0.15), (2.05, 1.9, 1.8, 0.13), (-2.3, 0.85, 5.7, 0.14), (-1.35, 1.95, 1.8, 0.13),
]
MOUTH = ((0, -1, 0), [(-0.55, 3.6), (-0.2, 3.46), (0.15, 3.48), (0.5, 3.66)])


def hex_to_linear(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def require_background():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b --factory-startup, never in a live Blender session")


def reset_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


# ---- shape vocabulary -------------------------------------------------------------------------


def xform(center, rot):
    return Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()


def ellipsoid(bm, center, radii, rot=(0, 0, 0), segs=16, rings=10, clamp_z=None):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    m = xform(center, rot)
    for v in geom["verts"]:
        p = Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
        if clamp_z is not None:
            p.z = min(p.z, clamp_z - center[2])
        v.co = m @ p


def cone(bm, base, tip, r_base, r_tip=0.0, segs=12):
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation((base + tip) / 2) @ rot
    bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segs, radius1=r_base, radius2=max(r_tip, 0.001),
        depth=axis.length, matrix=m,
    )


def rbox(bm, center, size, bevel=0.1, rot=(0, 0, 0), segments=2):
    """A bevelled box: the chiselled-slab vocabulary (brow shelf, knuckle blocks)."""
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    for v in tmp.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=segments, profile=0.5, affect="EDGES")
    tmp.transform(xform(center, rot))
    vmap = {v: bm.verts.new(v.co) for v in tmp.verts}
    for f in tmp.faces:
        try:
            bm.faces.new([vmap[v] for v in f.verts])
        except ValueError:
            pass
    tmp.free()


def limb(bm, a, b, r_a, r_b, segs=10):
    cone(bm, a, b, r_a, r_b, segs=segs)
    ellipsoid(bm, a, (r_a,) * 3, segs=12, rings=8)
    ellipsoid(bm, b, (r_b,) * 3, segs=12, rings=8)


def tube(bm, points, r_start, r_end, segs=12):
    pts = [Vector(p) for p in points]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    walked = 0.0
    radii = []
    for a, b in zip(pts, pts[1:]):
        radii.append(r_start + (r_end - r_start) * (walked / total))
        walked += (b - a).length
    radii.append(r_end)
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        cone(bm, a, b, radii[i], radii[i + 1], segs=segs)
    for p, r in zip(pts, radii):
        ellipsoid(bm, p, (r,) * 3, segs=12, rings=8)


class Parts:
    """bmeshes keyed (group, part); P.g selects the group, P.<part> returns that bmesh."""

    def __init__(self):
        self.bms = {}
        self.g = "torso"

    def __getattr__(self, name):
        if name in ("bms", "g") or name not in PALETTE:
            raise AttributeError(name)
        return self.bms.setdefault((self.g, name), bmesh.new())


# ---- the design --------------------------------------------------------------------------------


def head(P):
    P.g = "head"
    # a heavy dome, flat-topped, sunk forward between the shoulders (no neck)
    ellipsoid(P.stone, HEAD_C, (1.65, 1.25, 1.15), clamp_z=5.22, segs=28, rings=16)
    ellipsoid(P.stone, (0.0, -0.55, 3.5), (1.35, 0.95, 0.6))  # heavy jaw
    for s in (1, -1):
        # brow shelf overhanging the eyes, inner ends down (grumpy)
        rbox(P.stone, (0.62 * s, -1.28, 4.82), (1.5, 0.72, 0.4), bevel=0.13, rot=(0, -13 * s, 0))
        # broad jowly cheeks, wider than the brow
        ellipsoid(P.stone, (1.12 * s, -0.85, 3.72), (0.7, 0.66, 0.56))
        ellipsoid(  # squinted: the top of each eye is cut flat under the brow
            P.eyes, (0.62 * s, -1.47, 4.45), (0.3, 0.12, 0.2), rot=(0, -12 * s, 0), segs=12, rings=8, clamp_z=4.5
        )
    ellipsoid(P.stone, (0.0, -1.2, 4.8), (0.5, 0.4, 0.2))  # brow bridge
    ellipsoid(P.stone, (0.0, -1.45, 4.15), (0.26, 0.25, 0.2))  # worn stub nose
    ellipsoid(P.ink, (0.08, -1.5, 3.55), (0.45, 0.08, 0.08), rot=(0, 8, 0))  # blockout-only mouth slot
    cone(P.chip, (0.95, -0.1, 5.0), (1.2, -0.15, 5.62), 0.22, 0.07, segs=10)  # tiny stubby horns
    cone(P.chip, (-0.9, -0.1, 5.0), (-1.05, -0.15, 5.45), 0.18, 0.07, segs=10)
    for c, r in (  # restrained moss cap: a soft clump of four lumps
        ((-0.55, -0.1, 5.28), (0.55, 0.5, 0.26)),
        ((0.05, 0.0, 5.3), (0.5, 0.45, 0.24)),
        ((-0.25, -0.55, 5.22), (0.42, 0.33, 0.2)),
        ((-0.95, 0.1, 5.15), (0.3, 0.28, 0.17)),
    ):
        ellipsoid(P.moss, c, r, segs=14, rings=8)


def torso(P):
    P.g = "torso"
    ellipsoid(P.stone, (0.0, 0.3, 2.7), (1.25, 1.1, 1.4), rot=(14, 0, 0))  # pear: narrow chest
    ellipsoid(P.stone, (0.0, -0.3, 1.8), (1.4, 1.15, 1.1))  # big low belly
    ellipsoid(P.crack, (0.4, -1.12, 2.4), (0.06, 0.06, 0.5), rot=(0, 14, 0))  # blockout-only sliver


def arm(P, s):
    P.g = "arm+" if s > 0 else "arm-"
    ellipsoid(P.stone, (1.6 * s, 0.1, 3.35), (0.75, 0.7, 0.65))  # shoulder ball
    limb(P.stone, (1.7 * s, 0.05, 3.2), (2.3 * s, -0.5, 2.2), 0.6, 0.68)  # thicker toward the hand
    limb(P.stone, (2.3 * s, -0.5, 2.2), (2.4 * s, -0.75, 1.15), 0.68, 0.72)
    ellipsoid(P.stone, (2.4 * s, -0.8, 0.62), (0.7, 0.7, 0.56))  # spade hand
    for dx in (-0.45, 0.0, 0.45):
        rbox(P.stone, (2.4 * s + dx, -0.98, 1.0), (0.42, 0.38, 0.34), bevel=0.07)  # knuckle blocks
    for dx in (-0.55, -0.18, 0.18, 0.55):
        ellipsoid(P.stone, (2.4 * s + dx, -1.25, 0.3), (0.2, 0.3, 0.22))  # stubby fingers on the ground
    ellipsoid(P.stone, (1.85 * s, -1.0, 0.55), (0.24, 0.3, 0.24))  # thumb nub
    ellipsoid(P.chip, (2.75 * s, -0.85, 1.05), (0.16, 0.14, 0.12))  # a knuckle chip
    if s < 0:
        ellipsoid(P.moss, (-1.75, 0.2, 3.95), (0.4, 0.35, 0.12))


def leg(P, s):
    P.g = "leg+" if s > 0 else "leg-"
    limb(P.stone, (0.85 * s, 0.4, 1.5), (0.9 * s, 0.05, 0.75), 0.62, 0.56)  # short thick legs
    ellipsoid(P.stone, (0.9 * s, -0.2, 0.46), (0.62, 0.92, 0.46))  # big round feet
    for dx in (-0.25, 0.25):
        ellipsoid(P.chip, (0.9 * s + dx, -1.0, 0.32), (0.2, 0.24, 0.18))


def tail(P):
    P.g = "tail"
    tube(P.stone, [(0.0, 1.3, 1.15), (0.15, 2.0, 0.85), (0.6, 2.3, 1.1), (0.6, 2.1, 1.55)], 0.5, 0.28)


def wing(P, s, tip, elbow):
    """A folded bat-wing cloak: root, bone to a rounded knuckle peak, a thick slab, three finger folds."""
    P.g = "wing+" if s > 0 else "wing-"
    ellipsoid(P.wing, (1.2 * s, 0.95, 3.8), (0.75, 0.6, 0.65))  # wing root at the shoulder blade
    limb(P.wing, (1.2 * s, 0.95, 3.9), elbow, 0.55, 0.48)
    cone(P.wing, elbow, tip, 0.5, 0.2, segs=14)
    ellipsoid(P.wing, tip, (0.24, 0.24, 0.24), segs=14, rings=8)
    for cx, cz, rz in ((2.0, 3.5, 1.5), (1.4, 3.6, 1.35), (0.8, 3.8, 1.15)):  # scalloped trailing edge
        ellipsoid(P.wing, (cx * s, 1.4, cz), (0.58, 0.38, rz), rot=(0, 8 * s, 0))
    ellipsoid(P.wing, (1.7 * s, 1.1, 4.7), (0.75, 0.35, 0.9), rot=(0, 10 * s, 0))
    tube(P.wing, [(1.95 * s, 1.2, 5.0), (2.1 * s, 1.6, 3.6), (2.05 * s, 1.85, 1.9)], 0.36, 0.26)
    tube(P.wing, [(1.8 * s, 1.2, 4.8), (1.45 * s, 1.75, 3.3), (1.35 * s, 1.95, 1.7)], 0.36, 0.26)
    tube(P.wing, [(1.6 * s, 1.15, 4.6), (0.85 * s, 1.6, 3.2), (0.75 * s, 1.95, 2.0)], 0.34, 0.25)
    if s > 0:
        ellipsoid(P.crack, (2.0, 1.75, 4.4), (0.06, 0.06, 0.45), rot=(0, 8, 0))


def arm_pose_point(p, s, alpha=-130.0, beta=8.0, k=1.2):
    """Carry-check pose (no rig): swing an arm up and forward about its shoulder, scaled a little to reach."""
    piv = Vector((1.6 * s, 0.1, 3.35))
    rel = Vector(p) - piv
    rel = Matrix.Rotation(math.radians(alpha), 3, "X") @ rel
    rel = Matrix.Rotation(math.radians(beta * s), 3, "Z") @ rel
    return piv + rel * k


def build_groups(carry=False):
    """All primitives as {(group, part): bmesh} (normals recalculated)."""
    P = Parts()
    head(P)
    torso(P)
    for s in (1, -1):
        arm(P, s)
        leg(P, s)
    tail(P)
    wing(P, 1, tip=(2.55, 0.8, 6.15), elbow=(1.8, 0.9, 5.1))  # the right wing: higher and more open
    wing(P, -1, tip=(-2.3, 0.85, 5.8), elbow=(-1.7, 0.9, 4.9))
    for (g, _part), bm in P.bms.items():
        if carry and g.startswith("arm"):
            s = 1 if g.endswith("+") else -1
            for v in bm.verts:
                v.co = arm_pose_point(v.co, s)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return P.bms


def make_materials():
    mats = {}
    for part, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Gargoyle_Blockout_" + part)
        m.diffuse_color = hex_to_linear(hx)
        m.roughness = 0.55
        mats[part] = m
    return mats


def build_blockout(carry=False, name="SS_Gargoyle_A_Perch"):
    mats = make_materials()
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    merged = {p: bmesh.new() for p in PARTS}
    for (_g, part), bm in build_groups(carry).items():
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        bm.free()
        merged[part].from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    for part, bm in merged.items():
        mesh = bpy.data.meshes.new(f"{name}_{part}")
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(mats[part])
        obj = bpy.data.objects.new(f"{name}_{part}", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = root
        for poly in mesh.polygons:
            poly.use_smooth = True
    return root


def contract_report(root):
    bpy.context.view_layer.update()
    vs = [o.matrix_world @ v.co for o in root.children for v in o.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    gap = min((v - CARRY).length for v in vs) - PUMPKIN_R
    total = hi.z - lo.z
    ok = lo.y >= -1.76 and (hi.x - lo.x) <= 6.31 and hi.z <= 8.19 and gap >= 0.5
    print(
        f"CONTRACT {root.name}: front {lo.y:.2f} width {hi.x - lo.x:.2f} top {hi.z:.2f} total {total:.2f} "
        f"head {(HEAD_TOP - HEAD_BOTTOM) / total * 100:.0f}% carryGap {gap:.2f} -> {'OK' if ok else 'VIOLATION'}"
    )


def main():
    require_background()
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    reset_scene()
    root = build_blockout()
    contract_report(root)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
