"""Patchwork ("Old Stitch", the stitched heavy) silhouette options and blockout. Background Blender only:

  blender -b --factory-startup --python tools/blender/patchwork/blockout_patchwork.py

Builds three flat silhouette options (A Tilted Tower, B Low Loaf, C Quilt Barrel) as roots SS_Patchwork_Sil_<X>
and the chosen blockout SS_Patchwork_Blockout (one mesh object per material part, flat palette colours), prints
a contract report (bounds, width, carry gap, polygons) and saves
art/blender/monsters/patchwork/explore/SS_Patchwork_Blockout.blend. Renders: review_patchwork.py.

Coordinates: 1 BU = 1 stud, Z up, the monster faces -Y, origin on the ground under the root. Limits (rig contract
section 10): front y >= -1.76, width <= 6.31, height <= 8.19, carry point (0, -1.5, 8.69) with the pumpkin radius
1.25 and a rest gap >= 0.5.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
import blockout_vampire as bv  # noqa: E402  (shape vocabulary: ellipsoid, cone, chain; read only)

BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "patchwork", "explore", "SS_Patchwork_Blockout.blend")
CARRY = Vector((0, -1.5, 8.69))
PUMPKIN_R = 1.25

# Palette (sRGB hex): a coherent rag-quilt set that sits with plum/teal moonlight, warm amber accents.
PALETTE = {
    "cloth_a": "#5C3846",  # faded raisin quilt (torso, soft arm, fist mitt)
    "cloth_b": "#B58A3C",  # muted ochre patches
    "cloth_c": "#3B6766",  # dusty teal (collar, legs, cheek patch)
    "cloth_d": "#D8C7A4",  # warm linen cream (head sack)
    "wood": "#7B4B32",  # painted wood (constructed arm, clogs, big button)
    "metal": "#8A8782",  # pewter fasteners (elbow ring, buckle, small button)
    "thread": "#241A28",  # ink thread: seams, stitches, eye sockets, grin
    "eyes": "#FFB347",  # carved-light amber
}
PARTS = list(PALETTE)


# ---- shape vocabulary ------------------------------------------------------------------------------------------


def xform(center, rot):
    return Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()


def merge(bm, tmp):
    me = bpy.data.meshes.new("_tmp_merge")
    tmp.to_mesh(me)
    tmp.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def rbox(bm, center, size, rot=(0, 0, 0), bevel=0.3, segs=3):
    """A rounded box (pillow when the bevel is large): the quilt-panel primitive."""
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    for v in tmp.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    off = min(bevel, min(size) * 0.45)
    bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=off, segments=segs, profile=0.5, affect="EDGES")
    m = xform(center, rot)
    for v in tmp.verts:
        v.co = m @ v.co
    merge(bm, tmp)


def capsule(bm, a, b, ra, rb, segs=12):
    bv.cone(bm, a, b, ra, rb, segs=segs)
    bv.ellipsoid(bm, a, (ra,) * 3, segs=12, rings=8)
    bv.ellipsoid(bm, b, (rb,) * 3, segs=12, rings=8)


def tube(bm, pts, r, segs=8):
    pts = [Vector(p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        bv.cone(bm, a, b, r, r, segs=segs)
    for p in pts:
        bv.ellipsoid(bm, p, (r,) * 3, segs=8, rings=6)


def torus(bm, center, big_r, small_r, rot=(0, 0, 0), segs=20, rings=8):
    tmp = bmesh.new()
    grid = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        ring = []
        for j in range(rings):
            b = 2 * math.pi * j / rings
            ring.append(
                tmp.verts.new(
                    ((big_r + small_r * math.cos(b)) * math.cos(a), (big_r + small_r * math.cos(b)) * math.sin(a), small_r * math.sin(b))
                )
            )
        grid.append(ring)
    for i in range(segs):
        for j in range(rings):
            tmp.faces.new((grid[i][j], grid[(i + 1) % segs][j], grid[(i + 1) % segs][(j + 1) % rings], grid[i][(j + 1) % rings]))
    m = xform(center, rot)
    for v in tmp.verts:
        v.co = m @ v.co
    merge(bm, tmp)


def stitches(bm, pts, count, length=0.3, r=0.045, normal=(0, -1, 0)):
    """Crossbar stitches spaced along a seam polyline, lying in the surface plane (normal), across the seam."""
    pts = [Vector(p) for p in pts]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    marks = [total * (i + 0.5) / count for i in range(count)]
    walked = 0.0
    n = Vector(normal).normalized()
    for a, b in zip(pts, pts[1:]):
        seg = (b - a).length
        for m in marks:
            if walked <= m < walked + seg:
                t = (m - walked) / seg
                p = a + (b - a) * t
                d = (b - a).normalized()
                across = d.cross(n).normalized()
                bv.cone(bm, p - across * length / 2, p + across * length / 2, r, r, segs=6)
        walked += seg


class Parts:
    def __init__(self):
        self.bms = {p: bmesh.new() for p in PARTS}

    def __getattr__(self, name):
        if name == "bms":
            raise AttributeError(name)
        return self.bms[name]


# ---- the chosen design: A "Tilted Tower" -------------------------------------------------------------------------
# Wide asymmetric torso of two offset quilt blocks, left (+X) shoulder high and round, right (-X) shoulder low and
# square, a big cream pillow head set above the shoulder line and tilted off-centre, a fat stuffed left arm and a
# heavier constructed wooden right arm, short planted legs on wooden clogs. One Curl: a loose thread off the crown seam.


def build_patchwork(P, detail=True):
    # legs and clogs (right -X turned out more than left +X)
    rbox(P.wood, (-0.74, -0.2, 0.3), (0.98, 1.55, 0.6), rot=(0, 0, -18), bevel=0.22)
    rbox(P.wood, (0.82, -0.12, 0.3), (1.02, 1.6, 0.6), rot=(0, 0, 6), bevel=0.22)
    capsule(P.cloth_c, (-0.7, 0.05, 0.45), (-0.62, 0.1, 2.1), 0.45, 0.47)
    capsule(P.cloth_c, (0.8, 0.1, 0.45), (0.74, 0.1, 2.1), 0.45, 0.47)
    # torso: belly block and chest block, offset and tilted so the join reads as assembled sections
    rbox(P.cloth_a, (0.08, 0.14, 2.75), (3.05, 2.3, 1.8), rot=(0, 2, 3), bevel=0.5)
    rbox(P.cloth_a, (-0.1, -0.02, 4.22), (3.45, 2.35, 1.95), rot=(0, -5, 4), bevel=0.55)
    # shoulders: +X soft round pad set high, -X square pad set low
    bv.ellipsoid(P.cloth_a, (1.72, 0.0, 5.1), (0.78, 0.74, 0.68))
    rbox(P.cloth_a, (-1.78, 0.0, 4.55), (1.2, 1.2, 1.0), rot=(0, 0, -8), bevel=0.3)
    # soft stuffed left arm (+X): fat capsules, mitten hand with three fat fingers and a thumb
    capsule(P.cloth_a, (2.25, 0.0, 5.0), (2.45, -0.25, 3.5), 0.6, 0.55)
    capsule(P.cloth_a, (2.45, -0.25, 3.5), (2.32, -0.6, 2.1), 0.55, 0.5)
    bv.ellipsoid(P.cloth_d, (2.28, -0.75, 1.55), (0.58, 0.5, 0.7))
    capsule(P.cloth_d, (2.02, -0.95, 1.15), (1.98, -1.05, 0.85), 0.19, 0.17)
    capsule(P.cloth_d, (2.3, -1.0, 1.05), (2.3, -1.1, 0.72), 0.2, 0.18)
    capsule(P.cloth_d, (2.56, -0.95, 1.15), (2.6, -1.05, 0.88), 0.18, 0.16)
    capsule(P.cloth_d, (1.9, -0.6, 1.6), (1.7, -0.75, 1.35), 0.17, 0.15)
    # heavy constructed right arm (-X): wooden upper arm, metal elbow ring, plank forearm with a strap, big fist
    rbox(P.wood, (-2.32, -0.05, 3.9), (1.0, 1.08, 1.5), rot=(0, 0, -6), bevel=0.22)
    torus(P.metal, (-2.36, -0.1, 3.1), 0.58, 0.12)
    rbox(P.wood, (-2.42, -0.2, 2.3), (1.28, 1.3, 1.55), rot=(0, 0, -4), bevel=0.2)
    rbox(P.cloth_a, (-2.46, -0.45, 1.1), (1.3, 1.25, 1.1), rot=(0, 0, -10), bevel=0.36)
    for dx in (-0.36, 0.0, 0.36):
        rbox(P.wood, (-2.46 + dx, -1.02, 1.42), (0.3, 0.26, 0.3), rot=(0, 0, -10), bevel=0.08, segs=2)
    # collar band hides the head/torso join
    torus(P.cloth_c, (0.1, -0.1, 5.05), 0.92, 0.24)
    # head: a cream pillow, off-centre and tilted, set above the shoulder line
    rbox(P.cloth_d, (0.22, -0.25, 5.72), (2.1, 1.9, 1.85), rot=(-3, 7, 0), bevel=0.62, segs=4)
    # eyes: big +X eye set high, small -X eye set low, each in an ink carved socket
    bv.ellipsoid(P.thread, (0.66, -1.1, 6.2), (0.48, 0.12, 0.52))
    bv.ellipsoid(P.eyes, (0.66, -1.16, 6.2), (0.38, 0.14, 0.42))
    bv.ellipsoid(P.thread, (-0.4, -1.12, 5.86), (0.3, 0.12, 0.32))
    bv.ellipsoid(P.eyes, (-0.4, -1.18, 5.86), (0.22, 0.14, 0.24))
    # lopsided grin, rising to +X
    grin = [(-0.6, -1.17, 5.28), (-0.2, -1.2, 5.15), (0.25, -1.2, 5.13), (0.65, -1.18, 5.24), (0.98, -1.12, 5.46)]
    tube(P.thread, grin, 0.07)
    if not detail:
        return
    stitches(P.thread, grin[3:], 2, length=0.26)
    # cheek patch (-X, low) with three stitches, forehead stitch on the -X top corner, crown seam with a loose curl
    bv.ellipsoid(P.cloth_c, (-0.74, -1.15, 5.58), (0.4, 0.07, 0.36))
    stitches(P.thread, [(-1.1, -1.17, 5.78), (-0.38, -1.17, 5.84)], 3, length=0.2, r=0.035)
    tube(P.thread, [(-0.95, -1.12, 6.52), (-0.35, -1.17, 6.72)], 0.05)
    stitches(P.thread, [(-0.95, -1.12, 6.52), (-0.35, -1.17, 6.72)], 3, length=0.24, r=0.04)
    crown = [(0.5, -1.0, 6.45), (0.55, -0.4, 6.75), (0.55, 0.3, 6.72), (0.5, 0.7, 6.5)]
    tube(P.thread, crown, 0.055)
    stitches(P.thread, crown[1:3], 3, length=0.22, r=0.035, normal=(0, 0, 1))
    bv.chain(P.thread, [(0.5, 0.7, 6.5), (0.8, 0.85, 6.68), (1.1, 0.8, 6.84), (1.32, 0.55, 6.78), (1.25, 0.35, 6.58)], 0.09, 0.05)
    # the crooked torso seam along the chest/belly join, with crossbar stitches
    seam = [(-1.75, -1.18, 3.38), (-1.0, -1.22, 3.28), (-0.2, -1.22, 3.5), (0.7, -1.2, 3.34), (1.62, -1.12, 3.56)]
    tube(P.thread, seam, 0.06)
    stitches(P.thread, seam, 5, length=0.32)
    # quilt patches (three, restrained) and the proudly sewn-on buttons
    rbox(P.cloth_b, (-0.95, -1.18, 4.35), (1.0, 0.12, 0.9), rot=(0, 0, -6), bevel=0.1, segs=2)
    stitches(P.thread, [(-1.42, -1.25, 4.8), (-0.45, -1.25, 4.8)], 3, length=0.18, r=0.035)
    rbox(P.cloth_c, (0.95, -1.02, 2.5), (0.9, 0.12, 0.8), rot=(0, 0, 8), bevel=0.1, segs=2)
    bv.ellipsoid(P.cloth_b, (2.44, -0.68, 3.0), (0.36, 0.3, 0.4))
    bv.ellipsoid(P.wood, (0.8, -1.22, 4.45), (0.3, 0.09, 0.3))
    bv.ellipsoid(P.thread, (0.8, -1.32, 4.45), (0.08, 0.04, 0.08))
    bv.ellipsoid(P.metal, (-0.55, -1.06, 2.72), (0.22, 0.08, 0.22))
    # strap and buckle on the plank forearm
    torus(P.metal, (-2.42, -0.2, 1.95), 0.72, 0.08)
    rbox(P.metal, (-2.42, -0.9, 1.95), (0.3, 0.12, 0.34), bevel=0.04, segs=1)


# ---- the other two silhouette options (flat shapes only) ---------------------------------------------------------


def sil_b(P):
    """B "Low Loaf": a wider, lower quilt loaf with the head sunk between the shoulders, both arms out and down."""
    rbox(P.wood, (-0.9, -0.15, 0.3), (1.0, 1.5, 0.6), rot=(0, 0, -14), bevel=0.22)
    rbox(P.wood, (0.95, -0.1, 0.3), (1.0, 1.5, 0.6), rot=(0, 0, 6), bevel=0.22)
    capsule(P.cloth_c, (-0.85, 0.05, 0.45), (-0.8, 0.1, 1.8), 0.45, 0.47)
    capsule(P.cloth_c, (0.9, 0.1, 0.45), (0.85, 0.1, 1.8), 0.45, 0.47)
    rbox(P.cloth_a, (0.0, 0.2, 2.5), (4.4, 2.6, 2.2), rot=(0, 2, 0), bevel=0.7)
    rbox(P.cloth_a, (0.1, 0.1, 4.0), (4.2, 2.5, 1.5), rot=(0, -5, 3), bevel=0.6)
    bv.ellipsoid(P.cloth_a, (2.1, 0.0, 4.6), (0.8, 0.75, 0.7))
    rbox(P.cloth_a, (-2.15, 0.0, 4.2), (1.2, 1.2, 1.0), bevel=0.3)
    capsule(P.cloth_a, (2.6, -0.1, 4.4), (3.0, -0.5, 2.6), 0.6, 0.55)
    bv.ellipsoid(P.cloth_d, (3.0, -0.7, 2.0), (0.6, 0.5, 0.7))
    rbox(P.wood, (-2.7, -0.2, 3.1), (1.1, 1.1, 1.6), bevel=0.22)
    rbox(P.cloth_a, (-2.85, -0.4, 1.9), (1.3, 1.25, 1.1), bevel=0.36)
    rbox(P.cloth_d, (0.25, -0.3, 5.0), (2.0, 1.8, 1.7), rot=(-3, 7, 0), bevel=0.62, segs=4)
    bv.ellipsoid(P.eyes, (0.66, -1.15, 5.4), (0.38, 0.14, 0.42))
    bv.ellipsoid(P.eyes, (-0.4, -1.17, 5.1), (0.22, 0.14, 0.24))


def sil_c(P):
    """C "Quilt Barrel": a tall barrel body with the head perched off-centre on one shoulder, one arm to the ground."""
    rbox(P.wood, (-0.6, -0.15, 0.3), (0.95, 1.5, 0.6), rot=(0, 0, -14), bevel=0.22)
    rbox(P.wood, (0.7, -0.1, 0.3), (0.95, 1.5, 0.6), rot=(0, 0, 6), bevel=0.22)
    capsule(P.cloth_c, (-0.58, 0.05, 0.45), (-0.55, 0.1, 1.6), 0.42, 0.44)
    capsule(P.cloth_c, (0.68, 0.1, 0.45), (0.65, 0.1, 1.6), 0.42, 0.44)
    bv.ellipsoid(P.cloth_a, (0.0, 0.1, 3.4), (1.7, 1.3, 2.1), rot=(0, 4, 0))
    bv.ellipsoid(P.cloth_a, (0.0, 0.1, 4.4), (1.9, 1.35, 1.2), rot=(0, -6, 0))
    bv.ellipsoid(P.cloth_a, (-1.9, 0.0, 4.5), (0.7, 0.7, 0.65))
    capsule(P.cloth_a, (1.6, 0.0, 5.0), (2.3, -0.3, 3.4), 0.55, 0.5)
    capsule(P.cloth_a, (2.3, -0.3, 3.4), (2.2, -0.6, 1.6), 0.5, 0.48)
    bv.ellipsoid(P.cloth_d, (2.15, -0.75, 1.1), (0.58, 0.5, 0.7))
    rbox(P.wood, (-2.3, -0.1, 3.5), (1.0, 1.05, 1.5), bevel=0.22)
    rbox(P.cloth_a, (-2.4, -0.4, 2.5), (1.25, 1.2, 1.0), bevel=0.36)
    rbox(P.cloth_d, (0.9, -0.3, 6.0), (2.0, 1.8, 1.75), rot=(-3, 12, 0), bevel=0.62, segs=4)
    bv.ellipsoid(P.eyes, (1.3, -1.15, 6.4), (0.38, 0.14, 0.42))
    bv.ellipsoid(P.eyes, (0.3, -1.17, 6.1), (0.22, 0.14, 0.24))


# ---- assembly ------------------------------------------------------------------------------------------------------


def make_materials():
    mats = {}
    for part, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Patchwork_Blockout_" + part)
        m.diffuse_color = bv.hex_to_linear(hx)
        m.roughness = 0.75 if part.startswith("cloth") else 0.5
        mats[part] = m
    return mats


def realise(name, P, mats):
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    for part in PARTS:
        bm = P.bms[part]
        if not bm.verts:
            bm.free()
            continue
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"{name}_{part}")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mats[part])
        for poly in me.polygons:
            poly.use_smooth = True
        ob = bpy.data.objects.new(f"{name}_{part}", me)
        bpy.context.scene.collection.objects.link(ob)
        ob.parent = root
    return root


def report(root):
    vs = [ob.matrix_world @ v.co for ob in root.children for v in ob.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    near = min(vs, key=lambda v: (v - CARRY).length)
    gap = (near - CARRY).length - PUMPKIN_R
    tris = 0
    for ob in root.children:
        ob.data.calc_loop_triangles()
        tris += len(ob.data.loop_triangles)
    ok = lo.y >= -1.76 and 1.79 <= hi.x - lo.x <= 6.31 and hi.z <= 8.19 and gap >= 0.5
    print(
        f"CONTRACT {root.name}: front {lo.y:.2f} width {hi.x - lo.x:.2f} (x {lo.x:.2f}..{hi.x:.2f}) top {hi.z:.2f} "
        f"bottom {lo.z:.2f} carryGap {gap:.2f} nearest ({near.x:.2f},{near.y:.2f},{near.z:.2f}) tris {tris} "
        f"-> {'OK' if ok else 'VIOLATION'}"
    )
    root["carry_gap"] = gap
    root["height"] = hi.z - lo.z
    root["tris"] = tris


def main():
    bv.require_background()
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bv.reset_scene()
    mats = make_materials()
    roots = []
    for name, fn in (("Sil_A", lambda P: build_patchwork(P, detail=False)), ("Sil_B", sil_b), ("Sil_C", sil_c)):
        P = Parts()
        fn(P)
        roots.append(realise("SS_Patchwork_" + name, P, mats))
    P = Parts()
    build_patchwork(P, detail=True)
    roots.append(realise("SS_Patchwork_Blockout", P, mats))
    for r in roots:
        report(r)
    for i, r in enumerate(roots):
        r.location = ((i - 1.5) * 8.0, 0, 0)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
