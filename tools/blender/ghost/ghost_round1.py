"""Ghost silhouette exploration, round 1: "The Taffy Phantom" (background Blender only).

  blender -b --factory-startup --python tools/blender/ghost/ghost_round1.py

Five deliberately different blockouts of the art bible's Ghost: a legless teardrop body (the
gameplay legs exist invisibly), huge carved eyes, a curling tail, stretchy taffy forms, a
milk-glass spectral body and a cute thief personality. Built from the Witch's lofted shape
vocabulary (tools/blender/witch/witch_round3.py). Blockout only: no rig, no production geometry.

Renders art/renders/ghost/g1_{silhouette_front,silhouette_34,silhouette_side,silhouette_back,
shaded_front,shaded_34,gameplay,thumb}.png and saves
art/blender/monsters/ghost/explore/SS_Ghost_Round1.blend. Contract limits as the Witch (front
y >= -1.76, width <= 6.31, height <= 8.19, carry distance >= 1.75, minimum width 1.79, the lowest
point within about 1 stud of the ground).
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
RENDERS = os.path.join(REPO, "art", "renders", "ghost")
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "ghost", "explore", "SS_Ghost_Round1.blend")

# Review palette: milk-glass body, cool lavender shade toward the tail, ink eyes, cyan only as a
# tiny hint (cyan is the Phase gameplay signal, so the body itself never goes saturated cyan).
PAL = [
    ("Body", (0.82, 0.85, 0.9)),
    ("Tail", (0.62, 0.64, 0.78)),
    ("Ink", (0.03, 0.025, 0.05)),
    ("Shine", (1.0, 1.0, 1.0)),
    ("Blush", (0.78, 0.55, 0.7)),
    ("Mask", (0.16, 0.14, 0.24)),
]
BODY, TAIL, INK, SHINE, BLUSH, MASK = range(len(PAL))


def body(bm, spine, radii, segs=40, lumps=None):
    """Teardrop/taffy body swept along a spine (head first), capped at both ends."""
    path = w3.spline(spine, 10)
    n = len(path) - 1

    def radius(t):
        i = t * (len(radii) - 1)
        a, f = int(min(i, len(radii) - 2)), i - int(min(i, len(radii) - 2))
        return radii[a] * (1 - f) + radii[a + 1] * f

    start = w3.snap(bm)
    w3.sweep(bm, path, radius, segs=segs, shape=lumps)
    w3.mark(bm, start, BODY)
    head = path[0] + (path[0] - path[1]).normalized() * 0.0
    start = w3.snap(bm)
    w3.blob(bm, head, (radii[0],) * 3, (0, -1, 0), segs=segs, rings=16)  # round the crown
    w3.mark(bm, start, BODY)
    return path


def tail_tint(bm, path, from_t=0.7):
    """Faces near the tail end get the cooler tail colour (review only)."""
    k = int(len(path) * from_t)
    for f in bm.faces:
        if f.material_index == BODY:
            c = f.calc_center_median()
            if min((c - p).length for p in path[k:]) < 0.45 and c.z < path[k].z + 0.2:
                f.material_index = TAIL


def eyes(bm, center_z, face_y, spread, w, h, tilt=0.0, pupil=True):
    """Huge carved eyes: dark ovals carved into the face with a light catch-light."""
    for s in (1, -1):
        start = w3.snap(bm)
        w3.blob(bm, (spread * s, face_y + 0.02, center_z), (w, 0.12, h), (0, -1, 0), (math.sin(math.radians(tilt * s)), 0, 1), segs=20, rings=12)
        w3.mark(bm, start, INK)
        if pupil:
            start = w3.snap(bm)
            w3.blob(bm, (spread * s + 0.08 * s, face_y - 0.08, center_z + h * 0.35), (w * 0.28, 0.05, h * 0.24), (0, -1, 0), segs=10, rings=6)
            w3.mark(bm, start, SHINE)


def mouth(bm, z, y, w=0.28, open_=0.07):
    start = w3.snap(bm)
    w3.crescent(bm, (0, y - 0.02, z), w, -0.09, open_, wrap=0.6)
    w3.mark(bm, start, INK)


def mitt(bm, root, tip, r0=0.22, r1=0.3, curl=0.0):
    """Short taffy arm ending in a soft mitten (the grabby thief hands)."""
    mid = (Vector(root) + Vector(tip)) / 2 + Vector((0, 0, 0.15 + curl))
    start = w3.snap(bm)
    w3.sweep(bm, w3.spline([root, mid, tip], 6), lambda t: r0 + (r1 - r0) * t, segs=14)
    w3.blob(bm, tip, (r1 * 1.25, r1 * 1.1, r1 * 1.0), Vector(tip) - Vector(root), segs=14, rings=8)
    w3.mark(bm, start, BODY)


def g1_classic_drop(bm):
    """Upright teardrop, big round head, the tail curls off to one side near the ground."""
    spine = [(0, 0, 5.1), (0, 0.02, 4.2), (0, 0.08, 3.0), (0.15, 0.2, 1.8), (0.55, 0.45, 0.95), (0.95, 0.55, 0.65), (1.05, 0.25, 0.75)]
    path = body(bm, spine, [1.32, 1.4, 1.2, 0.85, 0.45, 0.2, 0.06])
    tail_tint(bm, path)
    eyes(bm, 4.55, -1.33, 0.48, 0.34, 0.46)
    mouth(bm, 3.75, -1.36)
    mitt(bm, (-1.05, -0.2, 3.3), (-1.65, -0.55, 2.95))
    mitt(bm, (1.05, -0.2, 3.3), (1.6, -0.5, 3.05))


def g2_leaning_sneak(bm):
    """A tiptoeing thief: the head leans forward, an S-tail sweeps back, long grabby arms."""
    spine = [(0, -0.45, 4.95), (0, -0.3, 4.1), (0, 0.05, 3.0), (0, 0.45, 2.0), (0, 0.85, 1.25), (0.3, 1.25, 0.85), (0.15, 1.5, 1.2)]
    path = body(bm, spine, [1.25, 1.3, 1.1, 0.8, 0.5, 0.25, 0.07])
    tail_tint(bm, path)
    eyes(bm, 4.45, -1.65, 0.46, 0.32, 0.5, tilt=-12)
    mouth(bm, 3.7, -1.6, w=0.24)
    mitt(bm, (-1.0, -0.55, 3.4), (-1.35, -1.55, 3.2), curl=0.1)
    mitt(bm, (1.0, -0.55, 3.4), (1.45, -1.3, 3.55), curl=0.2)


def g3_taffy_twist(bm):
    """The body twists like a pulled taffy sweet, ending in a tight spiral curl."""
    spine = [(0, 0, 5.15), (0.05, 0.0, 4.2), (-0.1, 0.1, 3.0), (0.2, 0.15, 2.0), (-0.25, 0.3, 1.25), (0.35, 0.4, 0.7), (0.05, 0.15, 0.45), (-0.2, 0.35, 0.7)]
    path = body(bm, spine, [1.3, 1.38, 1.12, 0.82, 0.55, 0.32, 0.16, 0.05],
                lumps=lambda th, t: 1 + 0.12 * math.sin(4 * th + 14 * t) * min(1.0, t * 2.5))
    tail_tint(bm, path, 0.6)
    eyes(bm, 4.6, -1.31, 0.47, 0.33, 0.47)
    mouth(bm, 3.8, -1.34)
    mitt(bm, (-1.0, -0.15, 3.2), (-1.5, -0.4, 2.7), r0=0.2, r1=0.26)
    mitt(bm, (1.0, -0.15, 3.2), (1.55, -0.35, 3.3), r0=0.2, r1=0.26)


def g4_sheet_peak(bm):
    """A sheet-ghost peak flopping over the head; wavy taffy drips; the tail curls behind."""
    spine = [(0, 0, 4.9), (0, 0.02, 4.0), (0, 0.06, 2.9), (0, 0.15, 1.8), (-0.2, 0.55, 0.95), (-0.5, 0.95, 0.75), (-0.35, 1.1, 1.1)]
    path = body(bm, spine, [1.3, 1.42, 1.25, 0.95, 0.5, 0.22, 0.06],
                lumps=lambda th, t: 1 + 0.1 * max(0.0, t - 0.35) * math.sin(6 * th))
    tail_tint(bm, path)
    start = w3.snap(bm)  # the floppy peak
    w3.sweep(bm, w3.spline([(0, 0.0, 5.6), (0.25, 0.1, 6.3), (0.8, 0.25, 6.45), (1.05, 0.3, 6.1)], 8),
             lambda t: 0.75 * (1 - t) ** 0.9 + 0.04, segs=20)
    w3.mark(bm, start, BODY)
    eyes(bm, 4.45, -1.36, 0.5, 0.36, 0.44)
    mouth(bm, 3.65, -1.4)
    mitt(bm, (-1.1, -0.2, 3.1), (-1.7, -0.45, 2.75))
    mitt(bm, (1.1, -0.2, 3.1), (1.7, -0.45, 2.8))


def g5_bulb_bandit(bm):
    """Max cute: a pear-shaped bulb, a tiny tail curl, chunky mitts and a bandit eye-mask band."""
    spine = [(0, 0, 4.85), (0, 0.02, 3.9), (0, 0.06, 2.6), (0, 0.15, 1.5), (0.35, 0.35, 0.85), (0.6, 0.2, 0.6), (0.45, -0.05, 0.8)]
    path = body(bm, spine, [1.25, 1.38, 1.5, 1.15, 0.5, 0.2, 0.06])
    tail_tint(bm, path)
    start = w3.snap(bm)  # the thief's eye-mask band
    w3.sweep(bm, [Vector((math.sin(a) * 1.39, -math.cos(a) * 1.39 + 0.0, 4.25 + 0.02 * math.sin(3 * a))) for a in
                  [i / 40 * math.tau for i in range(41)]], lambda t: 0.2, segs=10)
    w3.mark(bm, start, MASK)
    eyes(bm, 4.3, -1.45, 0.45, 0.3, 0.38)
    mouth(bm, 3.45, -1.5, w=0.22)
    mitt(bm, (-1.25, -0.2, 2.9), (-1.75, -0.6, 2.6), r0=0.26, r1=0.38)
    mitt(bm, (1.25, -0.2, 2.9), (1.8, -0.4, 3.2), r0=0.26, r1=0.38)


VARIANTS = [
    ("G1_ClassicDrop", g1_classic_drop),
    ("G2_LeaningSneak", g2_leaning_sneak),
    ("G3_TaffyTwist", g3_taffy_twist),
    ("G4_SheetPeak", g4_sheet_peak),
    ("G5_BulbBandit", g5_bulb_bandit),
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
    obj = bpy.data.objects.new("SS_Ghost_" + name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def report(objs):
    carry = Vector((0, -1.5, 8.69))
    for o in objs:
        vs = [v.co for v in o.data.vertices]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        near = min((v - carry).length for v in vs)
        ok = lo.y >= -1.76 and hi.x - lo.x <= 6.31 and hi.z <= 8.19 and near >= 1.75 and lo.z <= 1.0
        print(f"CONTRACT {o.name}: front {lo.y:.2f} width {hi.x - lo.x:.2f} top {hi.z:.2f} low {lo.z:.2f} carryDist {near:.2f} -> {'OK' if ok else 'VIOLATION'}")


def main():
    bv.require_background()
    os.makedirs(RENDERS, exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bv.reset_scene()
    objs = [build(name, fn) for name, fn in VARIANTS]
    report(objs)
    w3.RENDERS = RENDERS  # render_row writes to its module's folder
    w3.render_row(objs, "g1", center_z=3.6)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
