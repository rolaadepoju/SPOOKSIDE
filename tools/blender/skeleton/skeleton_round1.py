"""Skeleton silhouette exploration, round 1: "The Rattle Bruiser" (background Blender only).

  blender -b --factory-startup --python tools/blender/skeleton/skeleton_round1.py

Five deliberately different blockouts of the art bible's Skeleton: an oversized skull, a barrel
ribcage, chunky toy-like bones with VISIBLE GAPS between segments, an expressive jaw, a cartoony
brawler built for collapse-and-reassembly comedy (Rattle Apart). Every piece is a separate floating
chunk, so the gaps are real in the silhouette, not painted. Built from the Witch's lofted shape
vocabulary (tools/blender/witch/witch_round3.py). Blockout only: no rig, no production geometry.

Lesson carried from the Ghost's Round 1 (rejected as a generic bean): each variant leads with one
big signature shape that must survive the black thumbnail, with 60/30/10 mass and intended
asymmetry. No anatomy-textbook skeleton, no stock Halloween skeleton.

Renders art/renders/skeleton/s1_{silhouette_front,silhouette_34,silhouette_side,silhouette_back,
shaded_front,shaded_34,gameplay,thumb}.png and saves
art/blender/monsters/skeleton/explore/SS_Skeleton_Round1.blend. Contract limits as the other
monsters (front y >= -1.76, width <= 6.31, height <= 8.19, carry distance >= 1.75, minimum width
1.79, feet on the ground).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import witch_round3 as w3  # noqa: E402  (also loads the shared blockout helpers)

bv = w3.bv
REPO = bv.REPO
RENDERS = os.path.join(REPO, "art", "renders", "skeleton")
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "skeleton", "explore", "SS_Skeleton_Round1.blend")

# Review palette: warm toy ivory (not grey, not realistic), a darker bone shade for the jaw and the
# far pieces, ink sockets with small ember pupils (candlelit, never the Phase cyan).
PAL = [
    ("Bone", (0.9, 0.84, 0.68)),
    ("Shade", (0.7, 0.62, 0.48)),
    ("Ink", (0.03, 0.025, 0.04)),
    ("Ember", (1.0, 0.72, 0.28)),
]
BONE, SHADE, INK, EMBER = range(len(PAL))


def bone(bm, a, b, r, knob=1.35, mat=BONE):
    """A chunky toy bone: a thick shaft with knobbly ends."""
    a, b = Vector(a), Vector(b)
    start = w3.snap(bm)
    w3.sweep(bm, [a, (a + b) / 2, b], lambda t: r, segs=14)
    for p in (a, b):
        w3.blob(bm, p, (r * knob,) * 3, (0, -1, 0), segs=12, rings=8)
    w3.mark(bm, start, mat)


def chunk(bm, c, radii, mat=BONE, fwd=(0, -1, 0), up=(0, 0, 1)):
    start = w3.snap(bm)
    w3.blob(bm, c, radii, fwd, up, segs=18, rings=12)
    w3.mark(bm, start, mat)


def skull(bm, c, r, sockets, jaw, tilt=0.0, teeth=5):
    """Oversized cranium; carved ink sockets with ember pupils; a separate jaw under a visible gap.
    r = (rx, ry, rz); sockets = (spread, dz, w, h, size_l, size_r); jaw = (drop, jut, w, h, depth, skew)."""
    c = Vector(c)
    up = Vector((math.sin(math.radians(tilt)), 0, math.cos(math.radians(tilt))))
    chunk(bm, c, r, BONE, up=up)
    spread, dz, w, h, size_l, size_r = sockets
    face_y = c.y - r[1] * 0.86
    for s, k in ((1, size_l), (-1, size_r)):
        p = c + Vector((spread * s, 0, dz)) + up * 0 + Vector((math.sin(math.radians(tilt)) * dz, 0, 0))
        chunk(bm, (p.x, face_y, p.z), (w * k, 0.2, h * k), INK)
        chunk(bm, (p.x + 0.05 * s, face_y - 0.16, p.z - h * k * 0.1), (w * k * 0.28,) * 3, EMBER)
    chunk(bm, (c.x, face_y + 0.02, c.z + dz - h * 1.15), (0.13, 0.12, 0.16), INK)  # nose hole
    drop, jut, jw, jh, jd, skew = jaw
    jc = Vector((c.x + skew, c.y - jut, c.z - r[2] * 0.82 - drop))
    chunk(bm, jc, (jw, jd, jh), SHADE, up=(math.sin(math.radians(skew * 25)), 0, 1))
    for i in range(teeth):  # chunky toy teeth on the jaw's top front edge
        x = jc.x + (i - (teeth - 1) / 2) * (jw * 1.5 / teeth)
        chunk(bm, (x, jc.y - jd * 0.75, jc.z + jh * 0.8), (jw * 0.42 / teeth * 2, 0.1, 0.14), BONE)


def ribcage(bm, c, rx, ry, h, n=4, bulge=0.25, thick=0.17, lean=0.0):
    """Barrel ribcage: n separate hoops (gaps between them read in every view), a sternum, a spine."""
    c = Vector(c)
    start = w3.snap(bm)
    for i in range(n):
        f = i / (n - 1)
        z = c.z - h / 2 + f * h
        s = 1 - bulge + bulge * math.sin(math.pi * (0.15 + 0.7 * f))
        dy = lean * (f - 0.5)
        loop = [Vector((c.x + rx * s * math.cos(a), c.y + dy + ry * s * math.sin(a), z)) for a in
                [j / 28 * math.tau for j in range(29)]]
        w3.sweep(bm, loop, lambda t: thick, segs=8)
    w3.mark(bm, start, BONE)
    chunk(bm, (c.x, c.y - ry * 0.95, c.z), (0.16, 0.14, h * 0.45), SHADE)  # sternum
    chunk(bm, (c.x, c.y + ry * 0.95, c.z), (0.2, 0.18, h * 0.5), SHADE)  # spine


def vertebrae(bm, top, bottom, n=3, r=0.26):
    top, bottom = Vector(top), Vector(bottom)
    for i in range(n):
        p = top.lerp(bottom, (i + 0.5) / n)
        chunk(bm, p, (r, r, r * 0.7), SHADE)


def limb(bm, a, b, c, r, end, end_r, gap=0.16, mat=BONE):
    """Two bones with a visible joint gap, ending in a big fist or boot-like foot (`end` point)."""
    a, b, c = Vector(a), Vector(b), Vector(c)
    d1 = (b - a).normalized()
    d2 = (c - b).normalized()
    bone(bm, a, b - d1 * gap, r, mat=mat)
    bone(bm, b + d2 * gap, c - d2 * gap * 0.5, r * 0.9, mat=mat)
    chunk(bm, end, end_r, mat, fwd=tuple(d2) if abs(d2.z) < 0.9 else (0, -1, 0))


def s1_bulldog(bm):
    """Knuckle-walking bulldog brawler: skull low and forward on a huge barrel, massive underbite."""
    ribcage(bm, (0, 0.3, 3.4), 1.45, 1.1, 2.0, n=4, bulge=0.2, thick=0.2, lean=0.3)
    skull(bm, (0, -0.35, 4.95), (1.15, 1.0, 1.0), (0.42, 0.15, 0.27, 0.33, 1.15, 0.9),
          (0.1, 0.55, 0.95, 0.38, 0.7, 0.1), tilt=-6, teeth=4)
    vertebrae(bm, (0, 0.55, 2.25), (0, 0.5, 1.75), n=2)
    chunk(bm, (0, 0.4, 1.45), (1.0, 0.65, 0.42), SHADE)  # pelvis
    limb(bm, (1.55, 0.1, 4.0), (2.05, -0.2, 2.6), (2.0, -0.8, 1.2), 0.3, (1.95, -1.05, 0.65), (0.75, 0.7, 0.62))
    limb(bm, (-1.55, 0.1, 4.0), (-1.95, -0.1, 2.7), (-1.85, -0.6, 1.35), 0.28, (-1.8, -0.85, 0.8), (0.6, 0.55, 0.5))
    limb(bm, (0.6, 0.45, 1.2), (0.75, 0.3, 0.7), (0.8, 0.3, 0.3), 0.26, (0.8, 0.1, 0.22), (0.5, 0.62, 0.24))
    limb(bm, (-0.6, 0.45, 1.2), (-0.75, 0.35, 0.7), (-0.8, 0.35, 0.3), 0.26, (-0.8, 0.15, 0.22), (0.5, 0.62, 0.24))


def s2_bobblehead(bm):
    """Max skull: a giant cranium on a small rattly body; the jaw hangs open and off to one side."""
    skull(bm, (0.1, -0.05, 4.85), (1.6, 1.35, 1.45), (0.62, 0.3, 0.38, 0.48, 1.2, 0.85),
          (0.45, 0.25, 0.9, 0.32, 0.75, 0.35), tilt=8, teeth=5)
    vertebrae(bm, (0, 0.2, 3.2), (0, 0.2, 2.75), n=1, r=0.24)
    ribcage(bm, (0, 0.15, 2.25), 0.9, 0.7, 0.95, n=3, bulge=0.25, thick=0.15)
    chunk(bm, (0, 0.2, 1.35), (0.75, 0.5, 0.3), SHADE)
    limb(bm, (1.05, 0.1, 2.6), (1.55, -0.1, 1.95), (1.75, -0.5, 1.35), 0.22, (1.8, -0.65, 1.05), (0.48, 0.45, 0.42))
    limb(bm, (-1.05, 0.1, 2.6), (-1.5, 0.0, 2.1), (-1.85, -0.3, 2.55), 0.22, (-1.95, -0.35, 2.85), (0.45, 0.42, 0.4))
    limb(bm, (0.45, 0.25, 1.05), (0.55, 0.2, 0.6), (0.6, 0.2, 0.28), 0.22, (0.6, 0.0, 0.2), (0.42, 0.55, 0.2))
    limb(bm, (-0.45, 0.25, 1.05), (-0.55, 0.25, 0.6), (-0.6, 0.25, 0.28), 0.22, (-0.6, 0.05, 0.2), (0.42, 0.55, 0.2))


def s3_barrel_drum(bm):
    """The ribcage IS the character: a huge rib barrel, a small skull perched crooked on top, club arms."""
    ribcage(bm, (0, 0.1, 3.2), 1.85, 1.35, 2.7, n=5, bulge=0.28, thick=0.22)
    skull(bm, (0.35, -0.2, 5.45), (0.95, 0.85, 0.85), (0.36, 0.12, 0.24, 0.3, 1.1, 0.95),
          (0.12, 0.25, 0.7, 0.28, 0.55, -0.1), tilt=14, teeth=4)
    chunk(bm, (0, 0.2, 1.45), (1.15, 0.7, 0.35), SHADE)
    limb(bm, (1.95, 0.1, 4.0), (2.3, -0.1, 3.0), (2.25, -0.5, 2.05), 0.3, (2.2, -0.65, 1.55), (0.62, 0.6, 0.72))
    limb(bm, (-1.95, 0.1, 4.0), (-2.3, 0.1, 3.0), (-2.2, -0.2, 2.1), 0.3, (-2.15, -0.3, 1.6), (0.62, 0.6, 0.72))
    limb(bm, (0.65, 0.25, 1.15), (0.75, 0.15, 0.65), (0.8, 0.15, 0.3), 0.28, (0.8, -0.05, 0.22), (0.52, 0.65, 0.24))
    limb(bm, (-0.65, 0.25, 1.15), (-0.75, 0.2, 0.65), (-0.8, 0.2, 0.3), 0.28, (-0.8, 0.0, 0.22), (0.52, 0.65, 0.24))


def s4_leaning_stack(bm):
    """A crooked stack of floating chunks, all leaning forward: big gaps everywhere, skull cocked."""
    skull(bm, (-0.25, -0.55, 5.2), (1.25, 1.05, 1.1), (0.45, 0.2, 0.3, 0.38, 1.25, 0.8),
          (0.3, 0.45, 0.85, 0.34, 0.65, 0.2), tilt=-16, teeth=5)
    vertebrae(bm, (-0.1, -0.1, 3.85), (0.0, 0.2, 3.35), n=2, r=0.3)
    ribcage(bm, (0, 0.2, 2.65), 1.2, 0.95, 1.3, n=3, bulge=0.2, thick=0.2, lean=-0.4)
    vertebrae(bm, (0, 0.4, 1.8), (0, 0.4, 1.55), n=1, r=0.26)
    chunk(bm, (0, 0.35, 1.2), (0.9, 0.6, 0.33), SHADE)
    limb(bm, (1.3, 0.0, 3.1), (1.75, -0.5, 2.3), (1.6, -1.1, 2.9), 0.27, (1.5, -1.2, 3.35), (0.58, 0.52, 0.55))
    limb(bm, (-1.3, 0.1, 3.1), (-1.7, 0.2, 2.2), (-1.6, -0.2, 1.5), 0.27, (-1.55, -0.3, 1.15), (0.5, 0.48, 0.45))
    limb(bm, (0.55, 0.35, 0.95), (0.75, 0.0, 0.55), (0.8, 0.1, 0.25), 0.25, (0.8, -0.1, 0.2), (0.48, 0.6, 0.22))
    limb(bm, (-0.55, 0.35, 0.95), (-0.7, 0.6, 0.55), (-0.75, 0.55, 0.25), 0.25, (-0.75, 0.35, 0.2), (0.48, 0.6, 0.22))


def s5_lantern_jaw(bm):
    """Nutcracker brawler: the jaw is bigger than the cranium, a chin-first guard pose, one fist up."""
    skull(bm, (0, -0.2, 5.35), (1.05, 0.95, 0.85), (0.4, 0.05, 0.27, 0.28, 1.0, 1.15),
          (0.12, 0.35, 1.25, 0.62, 0.95, -0.05), tilt=0, teeth=6)
    vertebrae(bm, (0, 0.25, 3.75), (0, 0.25, 3.55), n=1, r=0.26)
    ribcage(bm, (0, 0.2, 2.75), 1.35, 1.0, 1.45, n=4, bulge=0.22, thick=0.18)
    chunk(bm, (0, 0.3, 1.45), (0.95, 0.6, 0.35), SHADE)
    limb(bm, (1.45, 0.1, 3.3), (1.95, -0.4, 2.45), (1.7, -1.0, 3.3), 0.3, (1.55, -1.1, 3.85), (0.62, 0.58, 0.6))
    limb(bm, (-1.45, 0.1, 3.3), (-1.85, -0.1, 2.35), (-1.55, -0.75, 1.9), 0.28, (-1.4, -0.95, 1.7), (0.55, 0.52, 0.5))
    limb(bm, (0.6, 0.35, 1.2), (0.85, 0.1, 0.65), (0.95, 0.15, 0.3), 0.27, (0.95, -0.05, 0.22), (0.5, 0.62, 0.24))
    limb(bm, (-0.6, 0.35, 1.2), (-0.8, 0.55, 0.65), (-0.9, 0.5, 0.3), 0.27, (-0.9, 0.3, 0.22), (0.5, 0.62, 0.24))


VARIANTS = [
    ("S1_Bulldog", s1_bulldog),
    ("S2_Bobblehead", s2_bobblehead),
    ("S3_BarrelDrum", s3_barrel_drum),
    ("S4_LeaningStack", s4_leaning_stack),
    ("S5_LanternJaw", s5_lantern_jaw),
]


def build(name, fn):
    bm = bmesh.new()
    fn(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p in mesh.polygons:
        p.use_smooth = True
        c = PAL[p.material_index][1]
        for li in p.loop_indices:
            col.data[li].color = (*c, 1.0)
    mesh.color_attributes.active_color = col
    obj = bpy.data.objects.new("SS_Skeleton_" + name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def report(objs):
    carry = Vector((0, -1.5, 8.69))
    for o in objs:
        vs = [v.co for v in o.data.vertices]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        near = min((v - carry).length for v in vs)
        ok = lo.y >= -1.76 and hi.x - lo.x <= 6.31 and hi.z <= 8.19 and near >= 1.75 and lo.z <= 0.15
        print(f"CONTRACT {o.name}: front {lo.y:.2f} width {hi.x - lo.x:.2f} top {hi.z:.2f} low {lo.z:.2f} "
              f"carryDist {near:.2f} tris~{sum(len(p.vertices) - 2 for p in o.data.polygons)} -> {'OK' if ok else 'VIOLATION'}")


def main():
    bv.require_background()
    os.makedirs(RENDERS, exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bv.reset_scene()
    objs = [build(name, fn) for name, fn in VARIANTS]
    report(objs)
    w3.RENDERS = RENDERS  # render_row writes to its module's folder
    w3.render_row(objs, "s1", center_z=3.4)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
