"""Vampire silhouette blockout: three variants (A/B/C) of "a crooked aristocrat".

Background Blender only:
  blender -b --factory-startup --python tools/blender/vampire/blockout_vampire.py

Builds the variants from simple primitives (ellipsoids, cones, tapered chains and scalloped cape
panels) at the rig-contract scale, prints a contract report and saves
art/blender/monsters/vampire/explore/SS_Vampire_Blockout.blend (the same folder convention as the
other monsters). Renders are made by review_vampire.py from that .blend.

Blender coordinates: 1 BU = 1 stud, Z up, the character faces -Y, origin on the ground under the
root. Contract limits (rig contract section 10 and the validator): front reach y >= -1.76, width <=
6.31, height <= 8.19, minimum width 1.79, nothing within 1.75 of the carry point (0, -1.5, 8.69).
Each variant is split into material parts (body, cape, face, hair, eyes, accent) so the shaded
renders read the palette; the silhouette renders flatten them all to black.
"""

import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND_OUT = os.path.join(
    REPO, "art", "blender", "monsters", "vampire", "explore", "SS_Vampire_Blockout.blend"
)

CARRY = Vector((0, -1.5, 8.69))
CLEAR_R = 1.75

# Palette (sRGB hex). Vampire is plum + teal with candle amber; no red anywhere (Pounce signal).
PALETTE = {
    "body": "#4A2F5E",  # moonlit plum coat
    "cape": "#2E6A75",  # teal cape / lining
    "face": "#CDBFE0",  # pale moon-lilac skin
    "hair": "#241733",  # ink plum hair, gloves, shoe toes
    "eyes": "#FFB347",  # carved-light amber
    "accent": "#F2C14E",  # candle-yellow clasp and buttons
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


def ellipsoid(bm, center, radii, rot=(0, 0, 0), segs=20, rings=12):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    m = (
        Matrix.Translation(Vector(center))
        @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    )
    for v in geom["verts"]:
        v.co = m @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))


def cone(bm, base, tip, r_base, r_tip=0.0, segs=10):
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    m = Matrix.Translation((base + tip) / 2) @ rot
    bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segs, radius1=r_base, radius2=max(r_tip, 0.001),
        depth=axis.length, matrix=m,
    )


def chain(bm, points, r_start, r_end, flat=1.0):
    """Tapered tube from ellipsoid beads along a polyline. flat < 1 squashes the beads in Y so a
    cape ribbon reads as a ribbon, not a pipe."""
    pts = [Vector(p) for p in points]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    walked = 0.0
    for a, b in zip(pts, pts[1:]):
        seg = (b - a).length
        steps = max(2, int(seg / 0.1))
        for i in range(steps):
            t = (walked + seg * i / steps) / total
            r = r_start + (r_end - r_start) * t
            ellipsoid(bm, a + (b - a) * (i / steps), (r, r * flat, r * 1.1), segs=10, rings=6)
        walked += seg


def limb(bm, a, b, r_a, r_b, segs=10):
    """A capsule-ish limb piece between two points (cone plus end balls)."""
    r_a, r_b = r_a * 1.35, r_b * 1.35
    cone(bm, a, b, r_a, r_b, segs=segs)
    ellipsoid(bm, a, (r_a,) * 3, segs=10, rings=6)
    ellipsoid(bm, b, (r_b,) * 3, segs=10, rings=6)


def claws(bm, hand, count=3, length=0.5, spread=0.2, forward=-0.25, r=0.07):
    for i in range(count):
        dx = (i - (count - 1) / 2) * spread
        base = Vector(hand) + Vector((dx, -0.05, -0.15))
        tip = base + Vector((dx * 0.5, forward, -length))
        cone(bm, base, tip, r, 0.0, segs=6)


def scallop_outline(ang0, ang1, tips, r_tip, r_notch, per_gap=4):
    """Star-shaped (from the origin) scallop outline in (u, v): pointed tips with concave arcs
    between them, like a bat-wing membrane edge. Angles in degrees, 90 = straight up."""
    pts = []
    pts.append((0.0, 0.0))
    for i in range(tips):
        a = math.radians(ang0 + (ang1 - ang0) * i / (tips - 1))
        pts.append((math.cos(a) * r_tip, math.sin(a) * r_tip))
        if i < tips - 1:
            for k in range(1, per_gap + 1):
                t = k / (per_gap + 1)
                a2 = math.radians(ang0 + (ang1 - ang0) * (i + t) / (tips - 1))
                r = r_notch + (r_tip - r_notch) * abs(2 * t - 1) ** 3.0
                pts.append((math.cos(a2) * r, math.sin(a2) * r))
    return pts


def panel(bm, anchor, outline, thick=0.14, tilt=0.0, bend=0.0, roll=0.0, rings=3):
    """A thin cape panel. outline[0] must be the origin (0, 0); the rest is a star-shaped polygon
    in the local XZ plane. Built as a ring grid so a quadratic bend (cupping around the body)
    shades cleanly. tilt is a rotation about X (negative sweeps the top back), roll about Y."""
    rim = outline[1:]
    n = len(rim)
    xf = (
        Matrix.Translation(Vector(anchor))
        @ Euler((math.radians(tilt), math.radians(roll), 0)).to_matrix().to_4x4()
    )

    def vert(u, v, side):
        y = bend * u * u + side * thick
        return bm.verts.new(xf @ Vector((u, y, v)))

    grid = []  # grid[side][ring][i]
    for side in (0, 1):
        sides = []
        for r in range(1, rings + 1):
            s = r / rings
            sides.append([vert(p[0] * s, p[1] * s, side) for p in rim])
        grid.append(sides)
    centers = [vert(0.0, 0.0, 0), vert(0.0, 0.0, 1)]
    faces = []
    for side in (0, 1):
        ring0 = grid[side][0]
        for i in range(n):
            j = (i + 1) % n
            faces.append((centers[side], ring0[i], ring0[j]) if side == 0 else (centers[side], ring0[j], ring0[i]))
        for r in range(rings - 1):
            for i in range(n):
                j = (i + 1) % n
                a, b = grid[side][r][i], grid[side][r][j]
                c, d = grid[side][r + 1][j], grid[side][r + 1][i]
                faces.append((a, b, c, d) if side == 0 else (a, d, c, b))
    # outer wall
    for i in range(n):
        j = (i + 1) % n
        faces.append((grid[0][-1][i], grid[1][-1][i], grid[1][-1][j], grid[0][-1][j]))
    # closing seam of the fan (origin to first / last rim point)
    faces.append((centers[0], centers[1], grid[1][0][0], grid[0][0][0]))
    faces.append((centers[0], grid[0][0][n - 1], grid[1][0][n - 1], centers[1]))
    made = []
    for f in faces:
        try:
            made.append(bm.faces.new(f))
        except ValueError:
            pass
    bmesh.ops.recalc_face_normals(bm, faces=made)


class Parts:
    def __init__(self):
        self.bms = {p: bmesh.new() for p in PARTS}

    def __getattr__(self, name):
        if name in ("bms",):
            raise AttributeError(name)
        return self.bms[name]


# ---- the three variants -----------------------------------------------------------------------


def head_common(P, c, tilt=0.0, roll=0.0, scale=1.0, ear_l=(-1.05, 0.2, 1.5), ear_r=(1.05, 0.2, 1.2)):
    """Pale, slightly pointed head with bat ears, slanted carved-light eyes and a forehead curl.
    c is the head centre. Returns nothing; adds to the parts."""
    cx, cy, cz = c
    s = scale * 1.2
    ellipsoid(P.face, c, (0.62 * s, 0.58 * s, 0.68 * s), rot=(tilt, roll, 0))
    ellipsoid(P.face, (cx, cy - 0.28 * s, cz - 0.42 * s), (0.34 * s, 0.32 * s, 0.3 * s), rot=(tilt, roll, 0))
    ellipsoid(P.face, (cx, cy - 0.58 * s, cz - 0.14 * s), (0.1 * s, 0.12 * s, 0.1 * s))  # nose
    # hair cap, swept off the forehead
    ellipsoid(P.hair, (cx, cy + 0.1 * s, cz + 0.2 * s), (0.66 * s, 0.6 * s, 0.5 * s), rot=(tilt - 12, roll, 0))
    for sign, tip in ((1, ear_r), (-1, ear_l)):
        base = Vector((cx + 0.4 * s * sign, cy + 0.05, cz + 0.4 * s))
        tp = Vector((cx + tip[0], cy + tip[1], cz + tip[2]))
        cone(P.face, base, tp, 0.27 * s, 0.0, segs=8)
        cone(P.hair, base + Vector((0, -0.05, 0.1)), tp + Vector((0, -0.04, -0.06)), 0.17 * s, 0.0, segs=8)
    for sign in (1, -1):
        ellipsoid(
            P.eyes, (cx + 0.26 * s * sign, cy - 0.5 * s, cz + 0.06 * s),
            (0.17 * s, 0.07, 0.085 * s), rot=(0, 0, -16 * sign), segs=14, rings=8,
        )


def curl(P, c, side=1, scale=1.0):
    """The forehead curl: one ink-plum swoosh (the Curl motif), not a widow's peak."""
    cx, cy, cz = c
    pts = [
        (0.0, -0.58, 0.55), (0.12 * side, -0.76, 0.78), (0.4 * side, -0.82, 1.0),
        (0.68 * side, -0.72, 1.08), (0.78 * side, -0.55, 0.96),
    ]
    chain(P.hair, [(cx + p[0] * scale, cy + p[1] * scale, cz + p[2] * scale) for p in pts], 0.2 * scale, 0.07)


def variant_a(P):
    """A "Scallop Fan": narrow tall coat, a bat-wing scallop fan behind the head and shoulders
    (the collar IS the wing), a short scalloped cape tail, small and upright, crooked head."""
    ellipsoid(P.body, (0, 0.1, 3.75), (0.88, 0.62, 1.3), rot=(12, 0, 0))
    ellipsoid(P.body, (0, 0.15, 2.65), (0.72, 0.56, 0.52))
    ellipsoid(P.accent, (0, -0.58, 4.45), (0.15, 0.08, 0.15))
    ellipsoid(P.accent, (0, -0.6, 3.7), (0.1, 0.06, 0.1))
    ellipsoid(P.face, (0, -0.12, 4.85), (0.3, 0.3, 0.35))
    c = (0.04, -0.3, 5.35)
    head_common(P, c, tilt=0, roll=-8, ear_l=(-1.05, 0.2, 1.55), ear_r=(1.05, 0.2, 1.2))
    curl(P, c, side=1)
    for s in (1, -1):
        ellipsoid(P.body, (1.0 * s, 0.1, 4.3), (0.42, 0.4, 0.42))
        limb(P.body, (1.18 * s, 0.05, 4.0), (1.26 * s, -0.12, 3.0), 0.3, 0.26)
        limb(P.body, (1.26 * s, -0.12, 3.0), (1.28 * s, -0.3, 2.15), 0.26, 0.24)
        ellipsoid(P.hair, (1.3 * s, -0.32, 1.95), (0.32, 0.26, 0.4))
        claws(P.hair, (1.3 * s, -0.36, 1.85), count=3, length=0.55)
        limb(P.body, (0.42 * s, 0.12, 2.3), (0.42 * s, 0.05, 1.35), 0.32, 0.26)
        limb(P.body, (0.42 * s, 0.05, 1.35), (0.42 * s, 0.0, 0.5), 0.26, 0.24)
        ellipsoid(P.hair, (0.42 * s, -0.32, 0.2), (0.3, 0.78, 0.2))
        cone(P.hair, (0.42 * s, -0.95, 0.25), (0.42 * s, -1.4, 0.62), 0.16, 0.0, segs=8)
    panel(P.cape, (0, 0.7, 4.4), scallop_outline(14, 166, 5, 2.55, 1.55), thick=0.14, tilt=-10, bend=-0.07)
    panel(P.cape, (0, 0.72, 4.2), scallop_outline(238, 302, 3, 3.0, 2.1), thick=0.14, tilt=-6, bend=-0.05)


def variant_b(P):
    """B "Question Mark": a stooped, S-curved aristocrat. Hips back, long curved neck, head
    forward and cocked, ONE big drooping bat-wing cape off the right arm, a little tuft on the
    left, a long hanging left hand. Asymmetric on purpose."""
    ellipsoid(P.body, (0, -0.2, 3.75), (0.85, 0.62, 1.25), rot=(30, 0, 0))
    ellipsoid(P.body, (0, 0.55, 2.6), (0.72, 0.56, 0.52))
    ellipsoid(P.accent, (0.05, -0.85, 4.1), (0.14, 0.08, 0.14))
    chain(P.face, [(0, -0.55, 4.55), (0, -0.78, 5.0), (0, -0.82, 5.45)], 0.32, 0.26)
    c = (0.0, -0.8, 5.95)
    head_common(P, c, tilt=-6, roll=14, ear_l=(-1.1, 0.0, 0.8), ear_r=(0.95, 0.1, 1.0))
    curl(P, (c[0], c[1], c[2] - 0.1), side=-1, scale=0.8)
    # right arm and the big wing: a bat arm hanging open
    ellipsoid(P.body, (1.0, -0.15, 4.35), (0.42, 0.4, 0.42))
    limb(P.body, (1.1, -0.1, 4.15), (1.9, -0.25, 3.5), 0.28, 0.24)
    limb(P.body, (1.9, -0.25, 3.5), (2.5, -0.4, 2.7), 0.24, 0.22)
    ellipsoid(P.hair, (2.55, -0.45, 2.55), (0.3, 0.25, 0.35))
    claws(P.hair, (2.55, -0.5, 2.45), count=3, length=0.5)
    panel(P.cape, (1.0, 0.1, 4.25), scallop_outline(-112, 6, 4, 2.8, 1.7), thick=0.14, tilt=-4, bend=-0.02)
    # left arm: long, dangling, big hand forward
    ellipsoid(P.body, (-1.0, -0.15, 4.3), (0.42, 0.4, 0.42))
    limb(P.body, (-1.15, -0.15, 4.05), (-1.2, -0.45, 3.0), 0.28, 0.25)
    limb(P.body, (-1.2, -0.45, 3.0), (-1.2, -0.75, 2.0), 0.25, 0.24)
    ellipsoid(P.hair, (-1.2, -0.8, 1.8), (0.32, 0.26, 0.42))
    claws(P.hair, (-1.2, -0.84, 1.7), count=3, length=0.6)
    panel(P.cape, (-0.9, 0.2, 4.3), scallop_outline(150, 240, 3, 1.5, 0.9), thick=0.12, tilt=-4)
    panel(P.cape, (0, 0.68, 4.2), scallop_outline(244, 296, 3, 2.3, 1.5), thick=0.14, tilt=-8, bend=-0.04)
    for s in (1, -1):
        limb(P.body, (0.4 * s, 0.35, 2.3), (0.4 * s, 0.0, 1.35), 0.32, 0.26)
        limb(P.body, (0.4 * s, 0.0, 1.35), (0.4 * s, 0.1, 0.5), 0.26, 0.24)
        ellipsoid(P.hair, (0.4 * s, -0.28, 0.2), (0.3, 0.8, 0.2))
        cone(P.hair, (0.4 * s, -0.95, 0.25), (0.4 * s, -1.4, 0.65), 0.16, 0.0, segs=8)


def variant_c(P):
    """C "Stork Tailcoat": very long legs, a small egg torso, two long swallowtail coat-tails
    that curl up and out like bat-wing tips, little scallop collar flaps, tall ears. The legs
    and the curled shoes are the read."""
    ellipsoid(P.body, (0, 0.1, 4.4), (0.8, 0.58, 0.98), rot=(8, 0, 0))
    ellipsoid(P.body, (0, 0.15, 3.35), (0.62, 0.5, 0.42))
    ellipsoid(P.accent, (0, -0.55, 4.6), (0.13, 0.07, 0.13))
    ellipsoid(P.accent, (0, -0.55, 4.1), (0.1, 0.06, 0.1))
    ellipsoid(P.face, (0, -0.1, 5.18), (0.27, 0.27, 0.3))
    c = (0.0, -0.22, 5.78)
    head_common(P, c, tilt=0, roll=-6, scale=0.98, ear_l=(-0.9, 0.0, 1.32), ear_r=(1.0, 0.1, 1.52))
    curl(P, c, side=1, scale=0.95)
    # long legs, knobby knees, big curled shoes
    for s in (1, -1):
        limb(P.body, (0.36 * s, 0.12, 3.2), (0.36 * s, 0.02, 1.95), 0.27, 0.2)
        limb(P.body, (0.36 * s, 0.02, 1.95), (0.36 * s, 0.1, 0.55), 0.2, 0.19)
        ellipsoid(P.hair, (0.38 * s, -0.4, 0.2), (0.32, 0.9, 0.2))
        chain(P.hair, [(0.38 * s, -1.2, 0.3), (0.38 * s, -1.46, 0.5), (0.38 * s, -1.5, 0.85), (0.38 * s, -1.32, 1.05)], 0.16, 0.08)
        # arms: long, hands low
        ellipsoid(P.body, (0.82 * s, 0.1, 4.85), (0.34, 0.34, 0.34))
        limb(P.body, (0.98 * s, 0.05, 4.65), (1.08 * s, -0.2, 3.75), 0.23, 0.2)
        limb(P.body, (1.08 * s, -0.2, 3.75), (1.12 * s, -0.5, 2.85), 0.2, 0.19)
        ellipsoid(P.hair, (1.12 * s, -0.55, 2.65), (0.34, 0.27, 0.45))
        claws(P.hair, (1.12 * s, -0.6, 2.55), count=4, length=0.55, spread=0.17)
    # swallowtail coat-tails: flat ribbons that sweep out and curl up (right one longer)
    chain(P.cape, [(-0.35, 0.5, 3.6), (-0.8, 0.95, 2.9), (-1.3, 1.25, 2.3), (-1.85, 1.3, 2.0), (-2.2, 1.1, 2.15), (-2.3, 0.85, 2.5)], 0.42, 0.1, flat=0.3)
    chain(P.cape, [(0.35, 0.5, 3.6), (0.85, 0.95, 2.8), (1.4, 1.25, 2.1), (2.0, 1.3, 1.8), (2.45, 1.1, 2.0), (2.55, 0.8, 2.45), (2.4, 0.6, 2.7)], 0.42, 0.1, flat=0.3)
    for s in (1, -1):
        panel(P.cape, (0.3 * s, 0.2, 5.0), scallop_outline(8 if s == 1 else 110, 70 if s == 1 else 172, 3, 1.5, 0.9), thick=0.12, tilt=-4)
    panel(P.cape, (0, 0.65, 4.8), scallop_outline(246, 294, 3, 1.6, 1.1), thick=0.12, tilt=-6)


VARIANTS = [
    ("A_ScallopFan", variant_a),
    ("B_QuestionMark", variant_b),
    ("C_StorkTailcoat", variant_c),
]


def make_materials():
    mats = {}
    for part, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Vampire_Blockout_" + part)
        m.diffuse_color = hex_to_linear(hx)
        m.roughness = 0.6
        mats[part] = m
    return mats


def build_variants():
    mats = make_materials()
    roots = []
    for name, fn in VARIANTS:
        P = Parts()
        fn(P)
        root = bpy.data.objects.new("SS_Vampire_" + name, None)
        bpy.context.scene.collection.objects.link(root)
        for part in PARTS:
            bm = P.bms[part]
            if not bm.verts:
                bm.free()
                continue
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            mesh = bpy.data.meshes.new(f"SS_Vampire_{name}_{part}")
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(mats[part])
            obj = bpy.data.objects.new(f"SS_Vampire_{name}_{part}", mesh)
            bpy.context.scene.collection.objects.link(obj)
            obj.parent = root
            for poly in mesh.polygons:
                poly.use_smooth = part not in ("cape",)
        roots.append(root)
    return roots


def contract_report(roots):
    for root in roots:
        vs = []
        for obj in root.children:
            vs += [obj.matrix_world @ v.co for v in obj.data.vertices]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        near = min((v - CARRY).length for v in vs)
        width = hi.x - lo.x
        tri = sum(len(o.data.polygons) for o in root.children)
        ok = lo.y >= -1.76 and 1.79 <= width <= 6.31 and hi.z <= 8.19 and near >= CLEAR_R and lo.z <= 1.0
        print(
            f"CONTRACT {root.name}: front {lo.y:.2f} width {width:.2f} top {hi.z:.2f} "
            f"bottom {lo.z:.2f} carryDist {near:.2f} polys {tri} -> {'OK' if ok else 'VIOLATION'}"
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
