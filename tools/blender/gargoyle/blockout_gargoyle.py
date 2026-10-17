"""Gargoyle silhouette blockout: three variants of "the rooftop grump" (Grumble Perch).

Background Blender only:
  blender -b --factory-startup --python tools/blender/gargoyle/blockout_gargoyle.py

Builds the variants from simple primitives (ellipsoids, rounded boxes, tapered tubes) at the rig-contract
scale, prints a contract report and saves art/blender/monsters/gargoyle/explore/SS_Gargoyle_Blockout.blend.
Renders are made by review_gargoyle.py from that .blend.

Blender coordinates: 1 BU = 1 stud, Z up, the character faces -Y, origin on the ground under the root.
Contract limits (rig contract section 10 and the validator): front reach y >= -1.76, width <= 6.31,
height <= 8.19, minimum width 1.79, carry gap (nearest vertex to (0, -1.5, 8.69) minus 1.25) >= 0.5.

The three variants share one body (squat boulder torso, huge planted hands, short legs, big round feet,
a wide flat-topped grumpy head with a heavy brow, broad cheeks, a small crooked mouth, tiny stubby horns,
a restrained moss cap and a short curled tail). They differ only in how the wings fold:
  A "Perch":    folded wings rise behind the shoulders, the rounded wrist knobs are the highest points
  B "Cowl":     folded wings lean inward and meet over the back of the head like a stone cowl
  C "Low fold": wings folded flat along the shoulders and flanks, the head is the top of the silhouette
Each variant is split into material parts (stone, wing, chip, moss, crack, ink, eyes) so the shaded renders
read the palette; the silhouette renders flatten them all to black.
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

# Palette (sRGB hex). Plum-teal painted stone, warm amber for the eyes and the inner cracks.
PALETTE = {
    "stone": "#746B80",  # moonlit plum-grey stone (body, head, limbs)
    "wing": "#5F5771",  # a shade darker and bluer: the folded wings
    "chip": "#A39BAD",  # pale worn stone: horns, toes, knuckle chips
    "moss": "#3D7B6B",  # the restrained teal moss cap
    "crack": "#E9A23B",  # warm amber inner cracks
    "ink": "#2A2236",  # the mouth slot
    "eyes": "#FFB347",  # carved-light amber
}
PARTS = list(PALETTE)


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


def ellipsoid(bm, center, radii, rot=(0, 0, 0), segs=20, rings=12):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    m = xform(center, rot)
    for v in geom["verts"]:
        v.co = m @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))


def merge(bm, tmp):
    vmap = {v: bm.verts.new(v.co) for v in tmp.verts}
    for f in tmp.faces:
        try:
            bm.faces.new([vmap[v] for v in f.verts])
        except ValueError:
            pass


def rbox(bm, center, size, bevel=0.3, rot=(0, 0, 0), segments=3):
    """A rounded box (bevelled cube): the stone-slab vocabulary for the head and jaw."""
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    for v in tmp.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bmesh.ops.bevel(
        tmp, geom=list(tmp.edges), offset=bevel, segments=segments, profile=0.5, affect="EDGES"
    )
    tmp.transform(xform(center, rot))
    merge(bm, tmp)
    tmp.free()


def cone(bm, base, tip, r_base, r_tip=0.0, segs=12):
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation((base + tip) / 2) @ rot
    bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segs, radius1=r_base, radius2=max(r_tip, 0.001),
        depth=axis.length, matrix=m,
    )


def limb(bm, a, b, r_a, r_b, segs=12):
    """A capsule-ish limb piece between two points (cone plus end balls)."""
    cone(bm, a, b, r_a, r_b, segs=segs)
    ellipsoid(bm, a, (r_a,) * 3, segs=12, rings=8)
    ellipsoid(bm, b, (r_b,) * 3, segs=12, rings=8)


def tube(bm, points, r_start, r_end, segs=10):
    """A tapered tube along a polyline: cones between the points, balls at the joints."""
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
        ellipsoid(bm, p, (r,) * 3, segs=10, rings=6)


class Parts:
    def __init__(self):
        self.bms = {p: bmesh.new() for p in PARTS}

    def __getattr__(self, name):
        if name in ("bms",):
            raise AttributeError(name)
        return self.bms[name]


# ---- the shared body ---------------------------------------------------------------------------

HEAD_C = (0.0, -0.4, 4.3)
HEAD_SIZE = (2.9, 2.1, 1.95)


def body_common(P):
    """Squat boulder torso, planted hands, short legs, round feet, the grumpy stone head, tail."""
    # torso: a boulder leaning forward, a heavy belly under the chin
    ellipsoid(P.stone, (0, 0.2, 2.5), (1.45, 1.2, 1.35), rot=(14, 0, 0))
    ellipsoid(P.stone, (0, -0.35, 2.1), (1.15, 0.9, 1.0))
    # head: a wide flat-topped slab sunk into the shoulders (no neck), a heavy jaw slab under it
    rbox(P.stone, HEAD_C, HEAD_SIZE, bevel=0.45)
    rbox(P.stone, (0.05, -0.7, 3.6), (2.3, 1.5, 0.75), bevel=0.3, rot=(0, 0, -3))
    # brow: two bars with the inner ends pushed down (grumpy V), overhanging the eyes
    for s in (1, -1):
        ellipsoid(P.stone, (0.6 * s, -1.25, 4.8), (0.72, 0.32, 0.22), rot=(0, -14 * s, 0))
        ellipsoid(P.stone, (0.95 * s, -1.0, 3.95), (0.52, 0.5, 0.42))  # broad cheeks
        ellipsoid(P.eyes, (0.55 * s, -1.42, 4.5), (0.3, 0.12, 0.17), rot=(0, -12 * s, 0))
    ellipsoid(P.stone, (0.0, -1.35, 4.3), (0.22, 0.2, 0.16))  # a worn stub nose
    ellipsoid(P.ink, (0.2, -1.42, 3.72), (0.36, 0.1, 0.09), rot=(0, 9, 0))  # small crooked mouth
    # tiny stubby horns, the right one a little bigger, the left one chipped
    cone(P.chip, (0.72, -0.15, 5.2), (0.95, -0.22, 5.68), 0.2, 0.06, segs=10)
    cone(P.chip, (-0.7, -0.15, 5.2), (-0.86, -0.2, 5.52), 0.17, 0.06, segs=10)
    # moss cap, off to one side, and a smaller patch on the right shoulder
    ellipsoid(P.moss, (-0.45, 0.05, 5.26), (0.95, 0.8, 0.13))
    ellipsoid(P.moss, (1.5, 0.2, 3.9), (0.4, 0.35, 0.1))
    # shoulders, arms and the huge planted hands (knuckles down, fingers forward)
    for s in (1, -1):
        ellipsoid(P.stone, (1.35 * s, 0.1, 3.45), (0.62, 0.6, 0.55))
        limb(P.stone, (1.55 * s, 0.0, 3.3), (2.15 * s, -0.5, 2.0), 0.46, 0.4)
        limb(P.stone, (2.15 * s, -0.5, 2.0), (2.05 * s, -0.8, 0.95), 0.4, 0.36)
        ellipsoid(P.stone, (2.0 * s, -0.85, 0.62), (0.66, 0.62, 0.55))
        for dx in (-0.4, 0.0, 0.4):
            ellipsoid(P.stone, (2.0 * s + dx, -1.3, 0.34), (0.2, 0.3, 0.22))
        ellipsoid(P.stone, (1.42 * s, -1.0, 0.5), (0.22, 0.28, 0.22))  # thumb nub
        ellipsoid(P.chip, (2.25 * s, -0.95, 1.05), (0.16, 0.14, 0.1))  # a knuckle chip
        # short legs and big round feet with two toe nubs
        limb(P.stone, (0.85 * s, 0.45, 1.55), (1.0 * s, 0.1, 0.7), 0.46, 0.4)
        ellipsoid(P.stone, (1.05 * s, -0.15, 0.42), (0.6, 0.78, 0.42))
        for dx in (-0.25, 0.25):
            ellipsoid(P.chip, (1.05 * s + dx, -0.85, 0.3), (0.16, 0.2, 0.15))
    # tail: short, thick, the tip rolls into one Curl
    tube(
        P.stone,
        [(0.35, 1.25, 1.35), (0.7, 1.95, 1.1), (1.05, 2.35, 1.35), (1.05, 2.3, 1.85), (0.85, 2.05, 1.95)],
        0.3, 0.09,
    )
    # two restrained amber cracks: the chest and (later, per variant) a wing
    ellipsoid(P.crack, (0.35, -1.12, 2.6), (0.07, 0.07, 0.5), rot=(0, 18, 0))


def wings_a(P):
    """A "Perch": folded wings rising behind the shoulders; rounded wrist knobs are the top of the figure."""
    for s in (1, -1):
        ellipsoid(P.wing, (1.5 * s, 0.65, 3.85), (0.45, 0.48, 0.45))  # the wing root knuckle
        ellipsoid(P.wing, (1.78 * s, 0.6, 4.8), (0.4, 0.62, 1.05), rot=(-8, 10 * s, 0))  # thumb lobe
        ellipsoid(P.wing, (1.95 * s, 0.55, 5.6), (0.36, 0.42, 0.4))  # rounded wrist knob
        # the folded fingers: three chunky ridges from the wrist down the back
        tube(P.wing, [(1.9 * s, 0.7, 5.5), (1.7 * s, 1.5, 4.3), (1.35 * s, 2.05, 2.6), (1.2 * s, 2.15, 2.0)], 0.3, 0.13)
        tube(P.wing, [(1.85 * s, 0.75, 5.4), (1.45 * s, 1.7, 3.8), (0.95 * s, 2.1, 2.3)], 0.28, 0.12)
        tube(P.wing, [(1.8 * s, 0.8, 5.3), (1.2 * s, 1.75, 3.5), (0.6 * s, 1.9, 2.4)], 0.26, 0.11)
        ellipsoid(P.wing, (1.3 * s, 1.4, 3.4), (0.42, 0.95, 1.3), rot=(30, 8 * s, 0))  # folded membrane
    ellipsoid(P.crack, (2.17, 0.5, 5.0), (0.06, 0.06, 0.42), rot=(0, -12, 0))


def wings_b(P):
    """B "Cowl": folded wings lean inward and nearly meet over the back of the head."""
    for s in (1, -1):
        ellipsoid(P.wing, (1.4 * s, 0.7, 3.85), (0.45, 0.48, 0.45))
        ellipsoid(P.wing, (1.15 * s, 0.7, 5.0), (0.4, 0.6, 1.1), rot=(-12, -14 * s, 0))
        ellipsoid(P.wing, (0.85 * s, 0.65, 5.95), (0.36, 0.42, 0.4))
        tube(P.wing, [(0.9 * s, 0.8, 5.8), (1.6 * s, 1.5, 4.2), (1.7 * s, 2.05, 2.4)], 0.3, 0.13)
        tube(P.wing, [(0.95 * s, 0.85, 5.7), (1.4 * s, 1.7, 3.8), (1.2 * s, 2.15, 2.2)], 0.28, 0.12)
        tube(P.wing, [(1.0 * s, 0.9, 5.6), (1.1 * s, 1.75, 3.5), (0.6 * s, 2.0, 2.4)], 0.26, 0.11)
        ellipsoid(P.wing, (1.35 * s, 1.4, 3.6), (0.42, 0.95, 1.35), rot=(30, -10 * s, 0))
    ellipsoid(P.crack, (1.45, 0.55, 5.1), (0.06, 0.06, 0.42), rot=(0, 12, 0))


def wings_c(P):
    """C "Low fold": wings folded flat along the shoulders and flanks; the head is the top."""
    for s in (1, -1):
        ellipsoid(P.wing, (1.5 * s, 0.65, 3.85), (0.45, 0.48, 0.45))
        ellipsoid(P.wing, (1.75 * s, 0.7, 4.3), (0.4, 1.0, 0.65), rot=(0, 6 * s, 0))
        ellipsoid(P.wing, (1.95 * s, 0.2, 4.55), (0.36, 0.42, 0.4))
        tube(P.wing, [(1.95 * s, 0.4, 4.5), (1.7 * s, 1.5, 3.6), (1.3 * s, 2.1, 2.2)], 0.3, 0.13)
        tube(P.wing, [(1.9 * s, 0.5, 4.4), (1.45 * s, 1.6, 3.3), (0.9 * s, 2.1, 2.2)], 0.28, 0.12)
        tube(P.wing, [(1.85 * s, 0.6, 4.3), (1.2 * s, 1.65, 3.1), (0.55 * s, 1.95, 2.3)], 0.26, 0.11)
        ellipsoid(P.wing, (1.4 * s, 1.35, 3.2), (0.45, 1.0, 1.1), rot=(35, 5 * s, 0))
    ellipsoid(P.crack, (2.1, 0.6, 4.4), (0.06, 0.06, 0.4), rot=(0, 25, 0))


VARIANTS = [
    ("A_Perch", wings_a),
    ("B_Cowl", wings_b),
    ("C_LowFold", wings_c),
]


def make_materials():
    mats = {}
    for part, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Gargoyle_Blockout_" + part)
        m.diffuse_color = hex_to_linear(hx)
        m.roughness = 0.55
        mats[part] = m
    return mats


def build_variants():
    mats = make_materials()
    roots = []
    for name, wings in VARIANTS:
        P = Parts()
        body_common(P)
        wings(P)
        root = bpy.data.objects.new("SS_Gargoyle_" + name, None)
        bpy.context.scene.collection.objects.link(root)
        for part in PARTS:
            bm = P.bms[part]
            if not bm.verts:
                bm.free()
                continue
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            mesh = bpy.data.meshes.new(f"SS_Gargoyle_{name}_{part}")
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(mats[part])
            obj = bpy.data.objects.new(f"SS_Gargoyle_{name}_{part}", mesh)
            bpy.context.scene.collection.objects.link(obj)
            obj.parent = root
            for poly in mesh.polygons:
                poly.use_smooth = True
        roots.append(root)
    return roots


def contract_report(roots):
    bpy.context.view_layer.update()
    for root in roots:
        vs = []
        for obj in root.children:
            vs += [obj.matrix_world @ v.co for v in obj.data.vertices]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        near = min((v - CARRY).length for v in vs)
        gap = near - PUMPKIN_R
        width = hi.x - lo.x
        total = hi.z - lo.z
        tri = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in root.children)
        ok = lo.y >= -1.76 and 1.79 <= width <= 6.31 and hi.z <= 8.19 and gap >= 0.5 and lo.z <= 1.0
        head_pct = HEAD_SIZE[2] / total * 100
        print(
            f"CONTRACT {root.name}: front {lo.y:.2f} width {width:.2f} top {hi.z:.2f} "
            f"bottom {lo.z:.2f} total {total:.2f} head {head_pct:.0f}% carryGap {gap:.2f} tris {tri} "
            f"-> {'OK' if ok else 'VIOLATION'}"
        )


def main():
    require_background()
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    reset_scene()
    roots = build_variants()
    contract_report(roots)
    for i, root in enumerate(roots):
        root.location = ((i - 1) * 7.0, 0, 0)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
