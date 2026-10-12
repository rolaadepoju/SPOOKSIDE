"""Ghost silhouette exploration, round 2: "The Taffy Phantom" with a signature tail (background only).

  blender -b --factory-startup --python tools/blender/ghost/ghost_round2.py

Round 1 read as generic beans. Every round 2 variant is one continuous swept taffy body:
  head mass -> a candy-wrapper twist at the waist (pleated, pinched) -> a big curling taffy tail whose
  loop leaves negative space and reads from the front, side and back (the loop plane is tilted).
Plus a carved face (uneven sockets cut into the milk glass, luminous inner eyes, slanted lids, a
pupil glance, a stretchy dark mouth) and one long stretchy thief arm against a tucked nub.

Proportions follow the R15 joints: the upper mass covers head, shoulders and torso (z 2.6-6.0), the
twist sits at hip height (2.2-2.6) and the tail fills the leg zone. Renders art/renders/ghost/g2_*
(plus a Phase pass of the face) and saves art/blender/monsters/ghost/explore/SS_Ghost_Round2.blend.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import ghost_round1 as g1  # noqa: E402
import witch_round3 as w3  # noqa: E402

bv = w3.bv
RENDERS = g1.RENDERS
BLEND_OUT = os.path.join(bv.REPO, "art", "blender", "monsters", "ghost", "explore", "SS_Ghost_Round2.blend")

# Review palette: lavender-white milk glass, deeper violet underside and tail, violet-black carved
# sockets, a moon-white luminous eye (never saturated cyan: cyan is the Phase signal).
PAL = [
    ("Body", (0.86, 0.84, 0.93)),
    ("Under", (0.55, 0.48, 0.72)),
    ("Socket", (0.07, 0.04, 0.11)),
    ("Glow", (0.74, 0.98, 0.84)),  # carved light: a luminous moon-mint fill (2c; 2a/2b used a white sclera)
    ("Pupil", (1.0, 1.0, 0.97)),  # the brightest point: the focus of the glance
    ("Mouth", (0.16, 0.05, 0.18)),
]
BODY, UNDER, SOCKET, GLOW, PUPIL, MOUTH = range(len(PAL))


def taffy(bm, ctrl, radii, twist_at, twist=0.16, pleats=5, segs=44, samples=10):
    """The whole body as one swept tube (crown first). `twist_at` is the waist's path parameter: the
    radius pinches there and spiral pleats run through it like a twisted candy wrapper."""
    path = w3.spline(ctrl, samples)

    def radius(t):
        i = t * (len(radii) - 1)
        a = int(min(i, len(radii) - 2))
        f = i - a
        return radii[a] * (1 - f) + radii[a + 1] * f

    def shape(th, t):
        window = math.exp(-((t - twist_at) / 0.07) ** 2)
        return 1 + twist * window * math.sin(pleats * th + 60 * (t - twist_at))

    start = w3.snap(bm)
    w3.sweep(bm, path, radius, segs=segs, shape=shape)
    w3.mark(bm, start, BODY)
    return path


def project(bm, verts, tree, lift):
    for v in verts:
        hit = tree.ray_cast(Vector((v.co.x, -8.0, v.co.z)), Vector((0, 1, 0)))[0]
        if hit is not None:
            v.co.y += hit.y - lift


def plate(bm, outline, mat, depth=0.05, rings=3):
    """A 2D outline (x, z pairs, star-shaped about its centroid) as a thin slab at y = 0, projected
    later. The front is concentric rings, not a fan, so per-vertex projection follows the body's
    curvature (a flat fan let the body poke through) and lid motion squashes it smoothly."""
    start = w3.snap(bm)
    c = Vector((sum(p[0] for p in outline) / len(outline), 0, sum(p[1] for p in outline) / len(outline)))
    n = len(outline)
    ringv = []
    for k in range(1, rings + 1):
        f = k / rings
        ringv.append([bm.verts.new((c.x + (x - c.x) * f, 0, c.z + (z - c.z) * f)) for x, z in outline])
    front = ringv[-1]
    back = [bm.verts.new((x, depth, z)) for x, z in outline]
    cf, cb = bm.verts.new(c), bm.verts.new(c + Vector((0, depth, 0)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((cf, ringv[0][j], ringv[0][i]))
        for a, b in zip(ringv, ringv[1:]):
            bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.faces.new((cb, back[i], back[j]))
        bm.faces.new((front[i], front[j], back[j], back[i]))
    w3.mark(bm, start, mat)
    return [v for v in bm.verts if v not in start[1]]


def almond(cx, cz, w, h, lid=0.0, slant=0.0, droop=0.0, n=28):
    """Uneven eye outline: an almond whose top is cut by a slanted lid line (lid 0 = open, 1 = shut)."""
    pts = []
    for i in range(n):
        a = i / n * math.tau
        x, z = math.cos(a) * w, math.sin(a) * h
        z -= droop * (x / w) ** 2 * h  # teardrop sag at the outer corner
        cap = h * (1 - 2 * lid) + slant * x  # the lid line
        z = min(z, cap)
        pts.append((cx + x, cz + z))
    return pts


EXPR = {  # lid (0 open .. 1 shut), lid slant (thief tilt), pupil offset x/z, mouth curve, mouth open
    "sly": dict(lid=0.42, slant=0.32, px=0.08, pz=-0.02, mc=-0.1, mo=0.07),
    "thief": dict(lid=0.3, slant=0.45, px=0.12, pz=0.0, mc=-0.14, mo=0.12),
    "phase": dict(lid=0.1, slant=0.15, px=0.0, pz=0.03, mc=0.06, mo=0.2),
}


def _tag_eye(bm, verts, pid, z, h):
    """Face rig tags: piece id (1/2 sockets, 3/4 irises, 5 mouth) and "cs" = height inside the eye
    (-1 bottom .. 1 top), so the lid bone can take the upper part."""
    piece, cs = bm.verts.layers.int["piece"], bm.verts.layers.float["cs"]
    for v in verts:
        v[piece] = pid
        v[cs] = max(-1.0, min(1.0, (v.co.z - z) / h))


def face(bm, tree, z, spread, big=1.0, expr="sly"):
    """Carved face: violet-black sockets cut into the glass, a luminous inner eye set back under the
    lid, a pupil glancing sideways, a stretchy dark mouth. Sizes and lids are uneven on purpose."""
    e = EXPR[expr]
    for s, scale in ((1, 1.0), (-1, 1.22 * big)):  # the thief-arm side eye is bigger
        cx = spread * s
        w, h = 0.36 * scale, 0.42 * scale
        sock = plate(bm, almond(cx, z, w, h, lid=e["lid"] * 0.55, slant=-e["slant"] * s * h, droop=0.25), SOCKET)
        project(bm, sock, tree, 0.06)
        # no sclera: a smaller luminous iris sits in the dark socket and does the glancing (both eyes
        # look the same way), with a hot core; the lid line cuts it too
        ix, iz = cx + e["px"] * scale * 1.6, z + e["pz"] - 0.05 * scale
        glow = plate(bm, almond(ix, iz, w * 0.52, h * 0.6, lid=e["lid"] * 0.7, slant=-e["slant"] * s * h, droop=0.1), GLOW)
        project(bm, glow, tree, 0.1)
        pupil = plate(bm, almond(ix, iz - 0.02 * scale, 0.07 * scale, 0.09 * scale, n=16), PUPIL)
        project(bm, pupil, tree, 0.13)
        _tag_eye(bm, sock, 1 if s > 0 else 2, z, h)
        _tag_eye(bm, glow + pupil, 3 if s > 0 else 4, z, h)
    start = w3.snap(bm)
    w3.crescent(bm, (0.06, 0, z - 0.74), 0.44, e["mc"] * 1.3, e["mo"] * 1.5, tilt=-7, wrap=0)
    w3.mark(bm, start, MOUTH)
    w3.tag(bm, start, 5)
    project(bm, [v for v in bm.verts if v not in start[1]], tree, 0.035)


def thief_arm(bm, root, ctrl, tip_r=0.32, r0=0.26):
    """The long stretchy grabbing arm: a taffy rope ending in a three-finger mitt that curls inward."""
    path = w3.spline([root] + ctrl, 8)
    start = w3.snap(bm)
    w3.sweep(bm, path, lambda t: r0 * (1 - 0.45 * t) + 0.04 * math.sin(t * math.pi), segs=14)
    w3.tag(bm, start, 20)  # the rope (weighted by its sweep parameter)
    mitt = w3.snap(bm)
    tip, d = path[-1], (path[-1] - path[-2]).normalized()
    w3.blob(bm, tip + d * 0.1, (tip_r, tip_r * 1.1, tip_r * 0.75), d, segs=14, rings=8)
    side = d.cross(Vector((0, 0, 1))).normalized()
    for k in (-1, 0, 1):  # stubby curled fingers
        base = tip + d * tip_r * 0.9 + side * k * tip_r * 0.45
        w3.sweep(bm, w3.spline([base, base + d * 0.2 - Vector((0, 0, 0.08)), base + d * 0.28 - Vector((0, 0, 0.26)) - side * k * 0.05], 4),
                 lambda t: 0.1 * (1 - 0.4 * t), segs=8)
    w3.tag(bm, mitt, 21)  # the mitt and fingers (rigid on the hand)
    w3.mark(bm, start, BODY)


def nub(bm, root, tip, r=0.26):
    start = w3.snap(bm)
    w3.sweep(bm, w3.spline([root, (Vector(root) + Vector(tip)) / 2 + Vector((0, 0, 0.08)), tip], 5), lambda t: r * (1 - 0.15 * t), segs=12)
    w3.blob(bm, tip, (r * 1.05, r * 1.05, r * 0.95), Vector(tip) - Vector(root), segs=12, rings=8)
    w3.mark(bm, start, BODY)


def ghost(bm, ctrl, radii, twist_at, face_z, arm, nub_pts, expr="sly", twist=0.16):
    taffy(bm, ctrl, radii, twist_at, twist=twist)
    tree = BVHTree.FromBMesh(bm)
    face(bm, tree, face_z, 0.46, expr=expr)
    thief_arm(bm, *arm)
    nub(bm, *nub_pts)


# The thief arm is the character's right (-X). It hangs long and curls inward at the bottom, never
# forward past the front-reach limit (y >= -1.76), so it reads as a snatcher, not as extra range.
ARM = ((-1.05, -0.15, 3.85), [(-1.6, -0.35, 3.2), (-1.75, -0.5, 2.3), (-1.45, -0.95, 1.65), (-1.0, -1.15, 1.8)])
NUB = ((1.1, -0.2, 3.6), (1.45, -0.55, 3.35))


def r2a_wrapper_loop(bm, expr="sly"):
    """Round drop head; a tight candy-wrapper twist; the tail swings to the left and loops in a big
    ring tilted 40 degrees, so the hole reads from the front and the side."""
    ctrl = [(0, 0.05, 6.05), (0, 0.06, 5.55), (0, 0.08, 4.4), (0.05, 0.12, 3.2), (0.1, 0.15, 2.4), (0.45, 0.1, 1.7),
            (1.15, -0.25, 1.15), (1.6, 0.15, 0.55), (1.35, 0.85, 0.3), (0.7, 1.05, 0.55), (0.55, 0.75, 1.15), (0.95, 0.35, 1.25)]
    radii = [0.2, 1.05, 1.42, 1.25, 0.55, 0.62, 0.55, 0.45, 0.36, 0.28, 0.18, 0.06]
    ghost(bm, ctrl, radii, 4 / 11, 4.55, ARM, NUB, expr)


def r2b_taffy_pull(bm, expr="sly"):
    """Sneak lean: the head pulls forward, the waist stretches long and thin like pulled taffy, the tail
    sweeps back and curls up behind into a big loop (the strongest side read)."""
    ctrl = [(0, -0.3, 6.0), (0, -0.28, 5.5), (0, -0.2, 4.35), (0, 0.0, 3.25), (0, 0.25, 2.55), (0.1, 0.55, 1.85),
            (0.2, 0.95, 1.1), (0.45, 1.6, 0.6), (0.6, 2.25, 0.95), (0.45, 2.3, 1.8), (0.25, 1.75, 2.05), (0.2, 1.45, 1.6)]
    radii = [0.2, 1.0, 1.38, 1.2, 0.5, 0.42, 0.5, 0.45, 0.36, 0.26, 0.15, 0.05]
    ghost(bm, ctrl, radii, 4 / 11, 4.5, ((-1.0, -0.4, 3.85), [(-1.55, -0.6, 3.2), (-1.7, -0.75, 2.3), (-1.4, -1.2, 1.7), (-0.95, -1.35, 1.85)]),
          NUB, expr, twist=0.2)


def r2c_peak_echo(bm, expr="sly"):
    """A floppy peak on the head curls one way, the tail curls the other: two curls, one rhythm."""
    ctrl = [(0.95, 0.1, 5.75), (0.75, 0.05, 6.35), (0.2, 0.05, 6.3), (0, 0.06, 5.5), (0, 0.08, 4.4), (0.05, 0.12, 3.2),
            (0.1, 0.15, 2.4), (-0.3, 0.1, 1.7), (-1.05, -0.2, 1.1), (-1.5, 0.25, 0.5), (-1.2, 0.95, 0.35), (-0.6, 1.05, 0.65),
            (-0.5, 0.7, 1.2), (-0.9, 0.35, 1.25)]
    radii = [0.05, 0.3, 0.75, 1.15, 1.42, 1.25, 0.55, 0.6, 0.55, 0.45, 0.35, 0.27, 0.16, 0.06]
    arm = ((1.05, -0.15, 3.85), [(1.6, -0.35, 3.2), (1.75, -0.5, 2.3), (1.45, -0.95, 1.65), (1.0, -1.15, 1.8)])
    nubp = ((-1.1, -0.2, 3.6), (-1.45, -0.55, 3.35))
    taffy(bm, ctrl, radii, 6 / 13)
    tree = BVHTree.FromBMesh(bm)
    face(bm, tree, 4.55, 0.46, expr=expr)
    thief_arm(bm, *arm)
    nub(bm, *nubp)


def r2d_spiral_snail(bm, expr="sly"):
    """The tail winds one and a half turns into a graphic snail spiral beside the body."""
    turns = []
    for i in range(9):
        a = i / 8 * math.pi * 3.0
        rr = 1.05 * (1 - i / 10)
        turns.append((0.95 + math.cos(a) * rr * 0.75, 0.25 + math.sin(a) * rr * 0.55, 0.95 + math.sin(a) * rr * 0.62))
    ctrl = [(0, 0.05, 6.05), (0, 0.06, 5.55), (0, 0.08, 4.4), (0.05, 0.12, 3.2), (0.1, 0.15, 2.4), (0.6, 0.0, 1.85)] + turns
    radii = [0.2, 1.05, 1.42, 1.25, 0.55, 0.6] + [0.55 * (1 - i / 9) + 0.05 for i in range(9)]
    ghost(bm, ctrl, radii, 4 / (len(ctrl) - 1), 4.55, ARM, NUB, expr)


VARIANTS = [
    ("R2A_WrapperLoop", r2a_wrapper_loop),
    ("R2B_TaffyPull", r2b_taffy_pull),
    ("R2C_PeakEcho", r2c_peak_echo),
    ("R2D_SpiralSnail", r2d_spiral_snail),
]

# ---- round 2b: refinements after the 2a review ----------------------------------------------------
# 2a: the crown was a flat facet, the twist barely showed, the tail was too thick (tiny loop holes,
# nothing read from the front) and the long arm bent like a human elbow. 2b: a round dome profile,
# a real candy-wrapper pinch with a flare below it, a thinner tail whose big loop is rotated toward
# the front, a snaking hook arm without an elbow, a bigger carved face.

DOME = [(0, 6.15, 0.04), (0, 6.1, 0.38), (0, 6.0, 0.66), (0, 5.85, 0.9), (0, 5.62, 1.1), (0, 5.3, 1.27), (0, 4.9, 1.38),
        (0, 4.2, 1.42), (0, 3.45, 1.28)]


def head_ctrl(lean=0.0):
    """Round dome down to the belly: (ctrl, radii); `lean` pushes the head forward (-y)."""
    ctrl = [(x, 0.08 - lean * (z - 3.0) / 3.1, z) for x, z, _r in DOME]
    return ctrl, [r for _x, _z, r in DOME]


SNAKE_ARM = ((-1.05, -0.15, 3.85), [(-1.5, -0.4, 3.55), (-1.62, -0.75, 2.85), (-1.35, -1.2, 2.3), (-0.95, -1.38, 2.5), (-0.85, -1.25, 2.85)])


def ghost_b(bm, tail_ctrl, tail_radii, lean=0.0, peak=False, expr="sly", arm=SNAKE_ARM, nub_pts=NUB):
    ctrl, radii = head_ctrl(lean)
    if peak:  # the floppy peak echoes the tail curl from the crown
        ctrl = [(0.95, 0.15, 5.75), (0.85, 0.1, 6.35), (0.35, 0.08, 6.45)] + ctrl[1:]
        radii = [0.05, 0.28, 0.6] + radii[1:]
    pinch_i = len(ctrl) + 1
    ctrl += [(0.05, 0.15, 2.85), (0.08, 0.18, 2.42), (0.1, 0.2, 2.05)] + tail_ctrl
    radii += [0.95, 0.4, 0.66] + tail_radii
    taffy(bm, ctrl, radii, pinch_i / (len(ctrl) - 1), twist=0.24, pleats=4)
    tree = BVHTree.FromBMesh(bm)
    face(bm, tree, 4.6 - lean * 0.1, 0.5, big=1.1, expr=expr)
    thief_arm(bm, *arm)
    nub(bm, *nub_pts)


def r2e_pull_hook(bm, expr="sly"):
    """The 2a side winner, refined: a sneak lean, the tail sweeps back and hooks up into a big loop."""
    ghost_b(bm, [(0.2, 0.55, 1.45), (0.35, 1.15, 0.75), (0.55, 1.85, 0.55), (0.85, 2.35, 1.05), (0.7, 2.3, 1.85),
                 (0.35, 1.8, 2.05), (0.3, 1.5, 1.6)], [0.5, 0.42, 0.36, 0.3, 0.24, 0.15, 0.05], lean=0.35, expr=expr)


def r2f_pull_hook_peak(bm, expr="sly"):
    """R2E plus the floppy peak: two curls, one rhythm (the crown curls forward-left, the tail back-right)."""
    ghost_b(bm, [(-0.2, 0.55, 1.45), (-0.35, 1.15, 0.75), (-0.55, 1.85, 0.55), (-0.85, 2.35, 1.05), (-0.7, 2.3, 1.85),
                 (-0.35, 1.8, 2.05), (-0.3, 1.5, 1.6)], [0.5, 0.42, 0.36, 0.3, 0.24, 0.15, 0.05], lean=0.35, peak=True, expr=expr)


def r2g_side_loop(bm, expr="sly"):
    """The tail swings out to the left and loops in a big ring turned toward the camera: the front read."""
    ghost_b(bm, [(0.55, 0.05, 1.5), (1.25, -0.2, 1.05), (1.85, 0.05, 0.6), (2.0, 0.45, 1.3), (1.55, 0.55, 1.85),
                 (1.05, 0.45, 1.55), (1.2, 0.2, 1.15)], [0.5, 0.42, 0.36, 0.3, 0.24, 0.15, 0.05], lean=0.15, expr=expr)



OPEN_ARM = ((-1.05, -0.15, 3.85), [(-1.55, -0.4, 3.45), (-1.72, -0.6, 2.6), (-1.6, -0.95, 1.95), (-1.3, -1.2, 1.75)])


def r2h_pull_hook_diagonal(bm, expr="sly"):
    """Round 2 consolidation (R2E base): the tail sweeps back AND to the left, so its loop sits in a
    diagonal plane and reads from the front, side, 3/4 and back; a cleaner 4-pleat wrapper; the thief
    arm hangs long and hooks open at the tip (no closed handle loop); carved-light eyes."""
    ghost_b(bm, [(0.2, 0.5, 1.5), (0.55, 1.0, 0.8), (1.1, 1.5, 0.5), (1.6, 1.75, 0.95), (1.55, 1.6, 1.8), (1.1, 1.2, 2.0),
                 (0.95, 1.05, 1.55)], [0.5, 0.42, 0.36, 0.3, 0.24, 0.15, 0.05], lean=0.35, expr=expr, arm=OPEN_ARM)
VARIANTS_B = [
    ("R2E_PullHook", r2e_pull_hook),
    ("R2F_PullHookPeak", r2f_pull_hook_peak),
    ("R2G_SideLoop", r2g_side_loop),
]


def build(name, fn, **kw):
    bm = bmesh.new()
    fn(bm, **kw)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p in mesh.polygons:
        p.use_smooth = True
        c = Vector(PAL[p.material_index][1])
        for li in p.loop_indices:
            rgb = c
            if p.material_index == BODY:  # milk glass fading to the violet underside and tail
                z = mesh.vertices[mesh.loops[li].vertex_index].co.z
                rgb = c.lerp(Vector(PAL[UNDER][1]), w3.smoothstep(2.9, 1.5, z))
            col.data[li].color = (*rgb, 1.0)
    mesh.color_attributes.active_color = col
    obj = bpy.data.objects.new("SS_Ghost_" + name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    bv.require_background()
    os.makedirs(RENDERS, exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bv.reset_scene()
    round_b = "--b" in sys.argv or "--consolidate" in sys.argv
    if "--consolidate" in sys.argv:
        objs = [build(f"R2H_{e}", r2h_pull_hook_diagonal, expr=e) for e in ("sly", "thief", "phase")]
    else:
        objs = [build(name, fn) for name, fn in (VARIANTS_B if round_b else VARIANTS)]
    g1.report(objs)
    w3.RENDERS = RENDERS
    w3.render_row(objs, "g2c" if "--consolidate" in sys.argv else ("g2b" if round_b else "g2"), center_z=3.4)
    for o in objs:  # face close-ups: sly / thief / phase on each variant row
        o.hide_render = True
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT.replace(".blend", "b.blend") if round_b else BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
