"""Witch Round 3: Squat Tower refinements ("The Hat That Walks").

Background Blender only:
  blender -b --factory-startup --python tools/blender/witch/witch_round3.py

Builds four Squat Tower variants with lofted (not primitive-stack) geometry and fixes the three
Round 2 weaknesses:
  1. the face lives in a dark cavity under the brim (the brim is the brow),
  2. the body is a lumpy, folded, uneven-hemmed cloth bell (not a traffic cone),
  3. the crown leans sideways and curls so it reads crooked from the front too.

Proportions follow the measured R15 joints (docs/art/rig-contract.md): shoulders z 4.04, neck z 4.29,
hips z 2.19. The brim sits near shoulder height so the shoulders and head are buried in the crown
base, the face cavity covers the UpperTorso front, and the robe covers the hips and legs.

Renders art/renders/witch/passC_* and saves
art/blender/monsters/witch/explore/SS_Witch_PassC_Round3.blend. Contract limits as Pass A.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "werewolf"))
import blockout_variants as bv  # noqa: E402

REPO = bv.REPO
RENDERS = os.path.join(REPO, "art", "renders", "witch")
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "witch", "explore", "SS_Witch_PassC_Round3.blend")

# Review palette (lifted from the final teal-black so the workbench renders stay readable).
MATS = [
    ("SS_W_Robe", (0.13, 0.24, 0.25)),
    ("SS_W_Hat", (0.09, 0.17, 0.19)),
    ("SS_W_Lining", (0.26, 0.09, 0.22)),
    ("SS_W_Void", (0.008, 0.008, 0.012)),
    ("SS_W_Glow", (1.0, 0.8, 0.32)),
    ("SS_W_Hand", (0.86, 0.8, 0.66)),
    ("SS_W_Accent", (0.85, 0.12, 0.5)),
]
ROBE, HAT, LINING, VOID, GLOW, HAND, ACCENT = range(len(MATS))
DETAIL = 1.0  # segment-count scale; the rig-fit blockout lowers it to fit the triangle budget


def lod(n, low=6):
    return max(low, int(round(n * DETAIL)))


# ---- geometry vocabulary ----------------------------------------------------------------------

def snap(bm):
    """Snapshot of the existing elements; new ones are found by identity, never by index range
    (create_uvsphere frees pole slots that later pieces reuse)."""
    # Create every custom layer first: adding a layer later invalidates held BMVert references.
    for name, kind in (("piece", "int"), ("cup", "int"), ("cs", "float"), ("shade", "float"), ("ru", "float"), ("st", "float")):
        layers = getattr(bm.verts.layers, kind)
        if layers.get(name) is None:
            layers.new(name)
    return set(bm.faces), set(bm.verts)


def mark(bm, start, mat):
    for f in bm.faces:
        if f not in start[0]:
            f.material_index = mat


def tag(bm, start, pid):
    """Int vertex layer "piece" on the elements created since `start` (face and hand rig)."""
    layer = bm.verts.layers.int.get("piece") or bm.verts.layers.int.new("piece")
    for v in bm.verts:
        if v not in start[1]:
            v[layer] = pid


FINGERS = []  # (piece id, path) per casting finger and thumb, filled by casting_hand()


def spline(ctrl, n=8):
    """Catmull-Rom through the control points, n samples per span."""
    p = [Vector(c) for c in ctrl]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(len(ctrl) - 1):
        p0, p1, p2, p3 = p[i], p[i + 1], p[i + 2], p[i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    out.append(p[-2].copy())
    return out


def loft(bm, rings, close=False, caps=True):
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    pairs = list(zip(vr, vr[1:])) + ([(vr[-1], vr[0])] if close else [])
    for a, b in pairs:
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if caps and not close:
        bm.faces.new(list(reversed(vr[0])))
        bm.faces.new(vr[-1])
    return vr


def sweep(bm, path, radius, segs=20, shape=None, front=(0, -1, 0)):
    """Tube along a polyline with parallel-transported frames; theta 0 faces `front`."""
    segs = lod(segs)
    m = len(path)
    tans = [(path[min(i + 1, m - 1)] - path[max(i - 1, 0)]).normalized() for i in range(m)]
    ref = Vector(front)
    n = (ref - tans[0] * ref.dot(tans[0])).normalized()
    rings = []
    for i, (p, t) in enumerate(zip(path, tans)):
        if i:
            n = tans[i - 1].rotation_difference(t) @ n
            n = (n - t * n.dot(t)).normalized()
        b = t.cross(n)
        u = i / (m - 1)
        r = radius(u)
        ring = []
        for k in range(segs):
            th = k / segs * math.tau
            mul = shape(th, u) if shape else 1.0
            ring.append(p + (n * math.cos(th) + b * math.sin(th)) * r * mul)
        rings.append(ring)
    vr = loft(bm, rings)
    st = bm.verts.layers.float.get("st") or bm.verts.layers.float.new("st")
    for i, ring in enumerate(vr):  # exact sweep parameter per ring (weights use it, never a projection)
        for v in ring:
            v[st] = i / (m - 1)


def blob(bm, center, radii, fwd, up=(0, 0, 1), segs=16, rings=10):
    """Ellipsoid with local y along `fwd` and z toward `up`."""
    segs, rings = lod(segs), lod(rings, 4)
    f = Vector(fwd).normalized()
    r = f.cross(Vector(up)).normalized()
    u = r.cross(f)
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    for v in geom["verts"]:
        x, y, z = v.co
        v.co = Vector(center) + r * x * radii[0] + f * y * radii[1] + u * z * radii[2]


def angdiff(a, b):
    return (a - b + math.pi) % math.tau - math.pi


def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def robe(bm, h, r_hem, r_top, lean=(0.0, 0.0), folds=6, fold_amp=0.09, lumps=(), hem_wave=0.14, seed=0.0,
         face_z=None, face_w=1.0, face_h=0.5, dent=0.38, segs=72, rings=40, carved=False, notches=()):
    """Lumpy cloth bell rising straight into the brim (no neck), with a hood-like face hollow carved
    into its front under the brim. The "shade" vertex layer paints the hollow toward VOID.
    Angles: theta 0 faces front (-Y), pi/2 is the character's left (+X)."""
    segs, rings = lod(segs), lod(rings)

    def hollow(th, z):
        if face_z is None:
            return 0.0
        return math.exp(-(angdiff(th, 0.0) / face_w) ** 2 - ((z - face_z) / face_h) ** 2)

    start = snap(bm)
    pts = []
    for i in range(rings + 1):
        u = i / rings
        base = r_top + (r_hem - r_top) * (1 - u) ** 1.7
        c = Vector((lean[0] * u * u, 0.05 + lean[1] * u * u, 0))
        ring = []
        for k in range(segs):
            th = k / segs * math.tau
            d = Vector((math.sin(th), -math.cos(th), 0))
            if carved:  # round ridges between sharp V creases (carved, like the Werewolf clumps)
                fall = (1 - u) ** 0.8
                fold = fold_amp * fall * ((2 * abs(math.sin(folds * th / 2 + seed)) - 1)
                                          + 0.45 * (2 * abs(math.sin((folds + 3) * th / 2 + 2 * seed + u * 2.5)) - 1))
            else:
                fall = (1 - u) ** 1.1
                fold = fold_amp * fall * (math.sin(folds * th + seed) + 0.45 * math.sin((folds + 3) * th + 2 * seed + u * 2.5))
            lump = sum(a * math.exp(-(angdiff(th, ta) / w) ** 2 - ((u - ua) / wu) ** 2) for ta, ua, a, w, wu in lumps)
            hem = hem_wave * (1 + 0.6 * math.sin(3 * th + seed) + 0.4 * math.sin(5 * th + 1.3 * seed))
            hem += sum(d * max(0.0, 1 - abs(angdiff(th, tn)) / w) for tn, d, w in notches)  # tattered V cuts
            z = u * h + hem * (1 - u) ** 3 + (0.02 if i == 0 else 0.0)
            g = hollow(th, z)
            carve = 1 - dent * smoothstep(0.25, 0.75, g)
            r = base * (1 + fold + lump) * (1.05 if i == 0 else 1.0) * carve
            ring.append(c + d * r + Vector((0, 0, z)))
        pts.append(ring)
    vstart = len(bm.verts)
    loft(bm, pts)
    mark(bm, start, ROBE)
    # "shade" darkens the hollow to VOID and the band under the brim all round (painted shadow).
    ru = bm.verts.layers.float.get("ru") or bm.verts.layers.float.new("ru")
    layer = bm.verts.layers.float.get("shade") or bm.verts.layers.float.new("shade")
    bm.verts.ensure_lookup_table()
    for idx, v in enumerate(bm.verts[vstart:]):
        v[ru] = (idx // segs) / rings  # ring parameter: 0 at the hem, 1 at the top
        p = v.co
        g = hollow(math.atan2(p.x, -(p.y - 0.05)), p.z)
        v[layer] = max(smoothstep(0.1, 0.5, g), 0.85 * smoothstep(h - 0.7, h - 0.05, p.z))


def brim(bm, z, r_in, r_side, r_front, center=(0.0, 0.1), thick=0.18, droop=0.3, droop_dir=0.0,
         tilt=(0.0, 0.0), wave=0.05, waves=5, seed=0.0, flip=0.12, segs=64, rings=9):
    """Oval felt brim (wide at the sides, held inside the front-reach limit at the front), wavy edge,
    a front droop that works as the brow, a sideways tilt and a slight upturn at the back."""
    segs, rings = lod(segs), lod(rings, 4)
    top, bot = [], []
    for i in range(rings + 1):
        f = i / rings
        rt, rb = [], []
        for k in range(segs):
            th = k / segs * math.tau
            ro = math.hypot(r_side * math.sin(th), r_front * math.cos(th))
            ro *= 1 + wave * math.sin(waves * th + seed) + 0.5 * wave * math.sin((waves + 2) * th + 1.7)
            r = r_in + (ro - r_in) * f
            x = center[0] + math.sin(th) * r
            y = center[1] - math.cos(th) * r
            dz = -droop * f * f * max(0.0, math.cos(angdiff(th, droop_dir))) ** 1.5
            dz += flip * f * f * max(0.0, -math.cos(th)) + tilt[0] * x + tilt[1] * y
            t = thick * (1 - 0.6 * f)
            rt.append(Vector((x, y, z + dz + t / 2)))
            rb.append(Vector((x, y, z + dz - t / 2)))
        top.append(rt)
        bot.append(rb)
    loft(bm, top + bot[::-1], close=True)


def crown(bm, ctrl, r_base, pinches=((0.42, 0.1), (0.7, 0.08)), dents=0.06):
    """Heavy felt crown along a crooked path; creases where it buckles, a crisp curled tip."""
    path = spline(ctrl, 12)

    def radius(t):
        r = r_base * (1 - t) ** 1.1 + 0.025
        for at, amount in pinches:
            r *= 1 - amount * math.exp(-((t - at) / 0.08) ** 2)
        return r

    start = snap(bm)
    sweep(bm, path, radius, segs=32, shape=lambda th, t: 1 + dents * math.sin(3 * th + 7 * t) * (1 - t))
    mark(bm, start, HAT)
    start = snap(bm)
    sweep(bm, path[1:5], lambda t: r_base * 1.03 * (1 - 0.05 * t) * (1 + dents * math.sin(0)), segs=32)
    mark(bm, start, LINING)
    return path


def crescent(bm, center, w, bend, thick, tilt=0.0, wrap=0.5, depth=0.06, n=16):
    """Carved-light sliver on the face hollow: bend > 0 arches up, < 0 smiles."""
    cs, sn = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
    upper, lower = [], []
    for i in range(n + 1):
        s = -1 + 2 * i / n
        px, pz = w * s, bend * (1 - s * s)
        nx, nz = 2 * bend * s, w
        ln = math.hypot(nx, nz)
        nx, nz = nx / ln, nz / ln
        t = thick * max(0.0, 1 - s * s) ** 0.6 + 0.004
        for sgn, lst in ((1, upper), (-1, lower)):
            x, zz = px + nx * t / 2 * sgn, pz + nz * t / 2 * sgn
            lst.append((x * cs - zz * sn, x * sn + zz * cs))
    outline = upper + lower[::-1]
    cx, cy, cz = center
    fr = [bm.verts.new((cx + x, cy + wrap * (cx + x) ** 2, cz + z)) for x, z in outline]
    bk = [bm.verts.new((cx + x, cy + depth + wrap * (cx + x) ** 2, cz + z)) for x, z in outline]
    cs = bm.verts.layers.float.get("cs") or bm.verts.layers.float.new("cs")
    cup = bm.verts.layers.int.get("cup") or bm.verts.layers.int.new("cup")
    for row in (fr, bk):
        for idx, v in enumerate(row):
            upper = idx <= n
            v[cs] = -1 + 2 * (idx if upper else 2 * n + 1 - idx) / n
            v[cup] = int(upper)
    m = len(outline)  # quad strips upper i <-> lower partner m - 1 - i: stays clean when the lid or grin bone stretches it
    for i in range(n):
        bm.faces.new((fr[i], fr[i + 1], fr[m - 2 - i], fr[m - 1 - i]))
        bm.faces.new((bk[m - 1 - i], bk[m - 2 - i], bk[i + 1], bk[i]))
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new((fr[i], fr[j], bk[j], bk[i]))


EXPRESSIONS = {
    # eye bend, eye thickness, eye tilt (inner end down = menace), grin bend, grin width, grin thickness
    "idle": dict(eb=0.05, et=0.12, tilt=12, gb=-0.1, gw=0.36, gt=0.09),
    "casting": dict(eb=0.08, et=0.17, tilt=4, gb=-0.17, gw=0.42, gt=0.15),
    "menace": dict(eb=-0.035, et=0.075, tilt=24, gb=-0.14, gw=0.42, gt=0.06),
}


def face(bm, z, expr="idle", spread=0.28):
    """Carved crescent eyes and a grin with one snaggle tooth, projected onto the hollow's surface
    (call right after robe(), while the robe is the only geometry in the bmesh)."""
    e = EXPRESSIONS[expr]
    tree = BVHTree.FromBMesh(bm)
    vstart = len(bm.verts)
    start = snap(bm)
    for pid, s, scale in ((1, 1, 1.0), (2, -1, 1.18)):  # the casting side (-X) eye is bigger: a lopsided glare
        piece = snap(bm)
        crescent(bm, (spread * s, 0, z + 0.1), 0.18 * scale, e["eb"] * scale, e["et"] * scale, tilt=e["tilt"] * s, wrap=0)
        tag(bm, piece, pid)
    piece = snap(bm)
    crescent(bm, (0.03, 0, z - 0.17), e["gw"], e["gb"], e["gt"], tilt=-5, wrap=0)
    tag(bm, piece, 3)
    mark(bm, start, GLOW)
    start = snap(bm)
    top = Vector((0.15, -0.03, z - 0.17 + e["gb"] * 0.75 + e["gt"] * 0.45))
    bv.cone(bm, top, top + Vector((0.02, 0, -e["gt"] * 0.95 - 0.04)), 0.05, 0.005, segs=6)
    mark(bm, start, VOID)
    tag(bm, start, 4)
    bm.verts.ensure_lookup_table()
    for v in bm.verts[vstart:]:
        hit = tree.ray_cast(Vector((v.co.x, -6.0, v.co.z)), Vector((0, 1, 0)))[0]
        if hit is not None:
            v.co.y += hit.y - 0.04


def casting_hand(bm, root, elbow, wrist, palm_r, fwd=(0, -1, -0.2), spread=26, curl=0.35, sleeve=(0.34, 0.66)):
    """Big bell sleeve and a chunky three-finger mitten hand with pointed tips (character's right, -X)."""
    start = snap(bm)
    path = spline([root, elbow, wrist], 8)
    sweep(bm, path, lambda t: sleeve[0] + (sleeve[1] - sleeve[0]) * t ** 1.6,
          segs=20, shape=lambda th, t: 1 + 0.08 * math.sin(5 * th + 3 * t) * t)
    mark(bm, start, ROBE)
    start = snap(bm)
    d = (path[-1] - path[-3]).normalized()
    blob(bm, path[-1] + d * 0.02, (sleeve[1] * 0.9, 0.05, sleeve[1] * 0.9), d)  # plum cuff lining
    mark(bm, start, LINING)
    f = Vector(fwd).normalized()
    side = f.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(f)
    palm = Vector(wrist) + f * palm_r * 0.7
    start = snap(bm)
    blob(bm, palm, (palm_r, palm_r * 0.95, palm_r * 0.6), f, up)
    tag(bm, start, 10)
    FINGERS.clear()
    r0 = palm_r * 0.36
    for k in range(3):
        a = math.radians((k - 1) * spread)
        piece = snap(bm)
        fdir = (f * math.cos(a) + side * math.sin(a)).normalized()
        base = palm + fdir * palm_r * 0.6 + side * (k - 1) * palm_r * 0.12
        ln = palm_r * (1.05 if k == 1 else 0.88)
        fp = spline([base, base + fdir * ln * 0.5 - up * ln * curl * 0.3, base + fdir * ln * 0.85 - up * ln * curl], 5)
        sweep(bm, fp, lambda t: r0 * (1 - 0.25 * t), segs=12)
        tipd = (fp[-1] - fp[-2]).normalized()
        blob(bm, fp[-1], (r0 * 0.75, r0 * 0.8, r0 * 0.75), tipd, up, segs=10, rings=6)
        bv.cone(bm, fp[-1] + tipd * r0 * 0.3, fp[-1] + tipd * r0 * 1.25, r0 * 0.5, 0.02, segs=8)
        tag(bm, piece, 11 + k)
        FINGERS.append((11 + k, fp))
    piece = snap(bm)
    tb = palm + side * palm_r * 0.8 - f * palm_r * 0.1  # thumb toward the body
    tp = spline([tb, tb + side * palm_r * 0.4 + up * palm_r * 0.2, tb + side * palm_r * 0.5 + f * palm_r * 0.45], 4)
    sweep(bm, tp, lambda t: palm_r * 0.32 * (1 - 0.3 * t), segs=12)
    tag(bm, piece, 14)
    FINGERS.append((14, tp))
    mark(bm, start, HAND)


def tucked_hand(bm, root, mid, end, r=(0.3, 0.36)):
    """The off hand stays small and tucked: a short sleeve hugging the body, knuckles on the belly."""
    start = snap(bm)
    sweep(bm, spline([root, mid, end], 5), lambda t: r[0] + (r[1] - r[0]) * t, segs=16)
    mark(bm, start, ROBE)
    start = snap(bm)
    d = (Vector(end) - Vector(mid)).normalized()
    blob(bm, Vector(end) + d * 0.1, (0.22, 0.2, 0.17), d, segs=12, rings=8)
    mark(bm, start, HAND)


# ---- variants (all Squat Tower descendants) ---------------------------------------------------

def witch(bm, bz, robe_kw, brim_kw, crown_ctrl, r_base, hand, tucked, expr, face_drop=0.7):
    """Shared assembly: robe up into the brim, the face deep in the hollow, the hat, the hands."""
    r_top = robe_kw.pop("r_top")
    fz = bz - face_drop
    robe(bm, bz - 0.05, robe_kw.pop("r_hem"), r_top, face_z=fz, **robe_kw)
    face(bm, fz, expr=expr)
    start = snap(bm)
    brim(bm, bz, r_base * 0.75, **brim_kw)
    mark(bm, start, HAT)
    crown(bm, [(0, 0.08, bz)] + [(x, y, bz + z) for x, y, z in crown_ctrl], r_base)
    casting_hand(bm, *hand[:4], **hand[4])
    tucked_hand(bm, *tucked)


def c1_leaning_tower(bm, expr="idle"):
    """Squat Tower kept: wide lumpy bell, crown leaning hard to the character's left and curling back."""
    witch(bm, 3.8,
          dict(r_hem=1.5, r_top=1.0, lean=(-0.06, -0.03), folds=6, seed=0.7,
               lumps=((-1.2, 0.35, 0.09, 0.6, 0.18), (2.2, 0.55, 0.07, 0.5, 0.2), (0.5, 0.2, 0.06, 0.5, 0.15))),
          dict(r_side=1.95, r_front=1.68, droop=0.34, tilt=(-0.04, 0.0), seed=0.4),
          [(0.12, 0.1, 1.0), (0.42, 0.3, 2.0), (0.92, 0.72, 2.75), (1.32, 1.3, 3.05), (1.42, 1.8, 2.7), (1.16, 1.86, 2.42)],
          1.25,
          ((-0.85, -0.05, 3.15), (-1.45, -0.3, 2.6), (-1.7, -0.7, 2.15), 0.58, dict(fwd=(-0.25, -0.65, -0.72))),
          ((0.9, -0.05, 2.95), (1.05, -0.45, 2.45), (0.6, -0.95, 2.2)),
          expr)


def c3_corkscrew(bm, expr="idle"):
    """Narrower bell; the crown corkscrews left, back and right into a tight curl."""
    witch(bm, 3.9,
          dict(r_hem=1.32, r_top=0.95, lean=(0.0, 0.05), folds=7, seed=4.0,
               lumps=((-1.6, 0.4, 0.1, 0.6, 0.2), (1.0, 0.6, 0.08, 0.5, 0.2))),
          dict(r_side=1.8, r_front=1.65, droop=0.3, tilt=(0.0, 0.03), seed=2.7),
          [(0.25, 0.12, 1.0), (0.72, 0.42, 1.9), (0.66, 1.0, 2.65), (-0.05, 1.42, 3.0), (-0.55, 1.3, 2.78), (-0.48, 0.98, 2.55)],
          1.18,
          ((-0.8, -0.05, 3.2), (-1.4, -0.3, 2.65), (-1.65, -0.7, 2.2), 0.58, dict(fwd=(-0.25, -0.65, -0.72))),
          ((0.85, -0.05, 3.0), (1.0, -0.45, 2.5), (0.55, -0.9, 2.25)),
          expr)


def c4_top_heavy(bm, expr="idle"):
    """Slimmer lumpy body under a huge oval tilted brim and a fat crown: maximum hat."""
    witch(bm, 3.75,
          dict(r_hem=1.25, r_top=0.95, lean=(0.05, 0.0), folds=6, seed=5.5, hem_wave=0.16,
               lumps=((-1.3, 0.3, 0.1, 0.6, 0.2), (2.4, 0.5, 0.09, 0.5, 0.2))),
          dict(r_side=2.2, r_front=1.7, droop=0.38, tilt=(-0.06, 0.0), seed=3.3),
          [(0.18, 0.12, 1.15), (0.56, 0.36, 2.15), (1.06, 0.82, 2.9), (1.46, 1.45, 3.15), (1.6, 2.0, 2.8), (1.3, 2.08, 2.45)],
          1.42,
          ((-0.8, -0.05, 3.1), (-1.4, -0.3, 2.55), (-1.65, -0.7, 2.1), 0.66, dict(fwd=(-0.25, -0.65, -0.72))),
          ((0.85, -0.05, 2.95), (1.0, -0.45, 2.45), (0.55, -0.9, 2.2)),
          expr)


def c5_squat_top_heavy(bm, expr="idle"):
    """C1's squat, wide sack under C4's huge oval brim and fat leaning crown."""
    witch(bm, 3.75,
          dict(r_hem=1.55, r_top=1.0, lean=(-0.05, -0.03), folds=5, fold_amp=0.1, seed=2.1, hem_wave=0.17,
               lumps=((-1.1, 0.32, 0.1, 0.6, 0.2), (1.9, 0.5, 0.09, 0.55, 0.2), (3.0, 0.25, 0.07, 0.5, 0.2))),
          dict(r_side=2.15, r_front=1.7, droop=0.38, tilt=(-0.05, 0.0), seed=1.3),
          [(0.16, 0.12, 1.1), (0.52, 0.34, 2.1), (1.02, 0.8, 2.85), (1.42, 1.42, 3.12), (1.56, 1.98, 2.78), (1.27, 2.05, 2.44)],
          1.38,
          ((-0.85, -0.05, 3.1), (-1.45, -0.3, 2.55), (-1.72, -0.7, 2.1), 0.64, dict(fwd=(-0.25, -0.65, -0.72))),
          ((0.9, -0.05, 2.95), (1.05, -0.45, 2.45), (0.6, -0.95, 2.2)),
          expr)



def c6_corkscrew_sack(bm, expr="idle"):
    """WINNER candidate: C5's squat sack and huge oval brim under C3's corkscrew crown, scaled up so
    the hooked tip reads sideways from the front."""
    witch(bm, 3.75,
          dict(r_hem=1.55, r_top=1.0, lean=(-0.05, -0.03), folds=5, fold_amp=0.1, seed=2.1, hem_wave=0.17,
               lumps=((-1.1, 0.32, 0.1, 0.6, 0.2), (1.9, 0.5, 0.09, 0.55, 0.2), (3.0, 0.25, 0.07, 0.5, 0.2))),
          dict(r_side=2.15, r_front=1.7, droop=0.38, tilt=(-0.05, 0.0), seed=1.3),
          [(0.28, 0.12, 1.05), (0.8, 0.42, 2.0), (0.76, 1.02, 2.8), (0.0, 1.48, 3.15), (-0.6, 1.36, 2.92), (-0.52, 1.0, 2.68)],
          1.36,
          ((-0.85, -0.05, 3.1), (-1.45, -0.3, 2.55), (-1.72, -0.7, 2.1), 0.64, dict(fwd=(-0.25, -0.65, -0.72))),
          ((0.9, -0.05, 2.95), (1.05, -0.45, 2.45), (0.6, -0.95, 2.2)),
          expr)

VARIANTS = [
    ("C1_LeaningTower", c1_leaning_tower),
    ("C3_Corkscrew", c3_corkscrew),
    ("C4_TopHeavy", c4_top_heavy),
    ("C5_SquatTopHeavy", c5_squat_top_heavy),
    ("C6_CorkscrewSack", c6_corkscrew_sack),
]



def materials():
    mats = []
    for name, rgb in MATS:
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        m.diffuse_color = (*rgb, 1.0)
        mats.append(m)
    return mats


def paint(mesh):
    """Review colours as a corner colour attribute: material colour, with the robe darkened
    toward VOID by the painted "shade" (the face hollow and the band under the brim)."""
    shade = mesh.attributes.get("shade")
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    void = Vector(MATS[VOID][1])
    for p in mesh.polygons:
        base = Vector(MATS[p.material_index][1])
        for li in p.loop_indices:
            s = shade.data[mesh.loops[li].vertex_index].value if (shade and p.material_index == ROBE) else 0.0
            c = base.lerp(void, s)
            col.data[li].color = (c.x, c.y, c.z, 1.0)
    mesh.color_attributes.active_color = col


def build_obj(name, fn, **kw):
    bm = bmesh.new()
    fn(bm, **kw)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in materials():
        mesh.materials.append(m)
    for p in mesh.polygons:
        p.use_smooth = True
    paint(mesh)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def setup_material_render(width, height, night=False):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    sh = scene.display.shading
    sh.light = "STUDIO"
    sh.color_type = "VERTEX"
    sh.show_cavity = True
    sh.cavity_type = "WORLD"
    sh.show_specular_highlight = False  # studio specular streaks the dark face hollow grey
    sh.show_shadows = False  # the brim's shadow would dim the carved-light eyes; the hollow is VOID
    scene.display.light_direction = (0.35, -0.45, 0.82)
    scene.world.color = (0.07, 0.07, 0.11) if night else (0.62, 0.62, 0.66)
    scene.view_settings.view_transform = "Standard"


def render_row(objs, prefix, center_z=3.95):
    row = max(bv.SPACING * len(objs), 30.0)  # short rows still frame the full height
    front = bv.camera("Cam_Front", (0, -60, center_z), (90, 0, 0), ortho_scale=row)
    views = [("front", 0), ("34", -40), ("side", -90), ("back", 180)]
    bv.setup_render(2400, 660, "silhouette")
    for tag, yaw in views:
        bv.place(objs, yaw)
        bpy.context.scene.camera = front
        bv.render(os.path.join(RENDERS, f"{prefix}_silhouette_{tag}.png"))
    setup_material_render(2400, 660)
    for tag, yaw in (("front", 0), ("34", -35)):
        bv.place(objs, yaw)
        bv.render(os.path.join(RENDERS, f"{prefix}_shaded_{tag}.png"))
    bv.place(objs, -25)
    g = bv.ground()
    bv.camera("Cam_Gameplay", (0, -34, 11), (74, 0, 0), lens=18)
    setup_material_render(1280, 720, night=True)
    bv.render(os.path.join(RENDERS, f"{prefix}_gameplay.png"))
    bpy.data.objects.remove(g, do_unlink=True)
    bv.place(objs, -40)
    bpy.context.scene.camera = front
    bv.setup_render(360, 100, "silhouette")
    bv.render(os.path.join(RENDERS, f"{prefix}_thumb.png"))
    bv.place(objs, 0)


def face_sheet(objs, fn=None, prefix="passC"):
    """Idle, casting and menace on the winner: front close-up, then an elevated gameplay-style view."""
    fn = fn or c6_corkscrew_sack
    for o in objs:
        o.hide_render = True
    faces = [build_obj(f"SS_Witch_Face_{e}", fn, expr=e) for e in ("idle", "casting", "menace")]
    for i, o in enumerate(faces):
        o.location = ((i - 1) * 5.0, 0, 0)
    setup_material_render(1800, 700)
    bv.camera("Cam_Face", (0, -40, 3.4), (90, 0, 0), ortho_scale=14)
    bv.render(os.path.join(RENDERS, f"{prefix}_face_expressions.png"))
    bv.camera("Cam_FaceGame", (0, -16, 9), (69.4, 0, 0), lens=24)
    bv.render(os.path.join(RENDERS, f"{prefix}_face_gameplay.png"))
    for o in faces:
        bpy.data.objects.remove(o, do_unlink=True)
    for o in objs:
        o.hide_render = False


def main():
    bv.require_background()
    os.makedirs(RENDERS, exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bv.reset_scene()
    objs = [build_obj("SS_Witch_" + name, fn) for name, fn in VARIANTS]
    bv.contract_report(objs)
    for o in objs:
        print(f"TRIS {o.name}: {sum(len(p.vertices) - 2 for p in o.data.polygons)}")
    render_row(objs, "passC")
    face_sheet(objs)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
