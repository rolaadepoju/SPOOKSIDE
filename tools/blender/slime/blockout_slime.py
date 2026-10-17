"""Slime blockout: "The Drippy Menace" (background Blender only).

  blender -b --factory-startup --python tools/blender/slime/blockout_slime.py

Builds three silhouette options from unioned ellipsoids and bead chains, voxel-remeshed into one goo
mass each (puddle base + torso mass + head mass + drips + stubby arms + the top Curl), with separate
eye / socket / mouth / inclusion objects, flat palette colours, and saves
art/blender/monsters/slime/explore/SS_Slime_Blockout.blend. review_slime.py renders from that file.

Blender units: 1 BU = 1 stud, Z up, the character faces -Y, origin on the ground under the root.
Contract: front reach y >= -1.76, width <= 6.31 (>= 1.79), height <= 8.19, nearest vertex to the carry
point (0, -1.5, 8.69) >= 1.75 (pumpkin radius 1.25 + 0.5 gap).

Variants:
  A_MeltScoop     taller, narrower scoop; heavy overhanging lip with drips on one side, small puddle
  B_BreakingWave  low and wide; a crest sweeping up one side like a wave, curl at the crest tip
  C_SlumpedStack  the lead brief: a big head mass leaning one way, the belly bulging the other, a wide
                  puddle skirt, drips under the overhang, two nub arms (one raised), one top Curl
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND_OUT = os.path.join(REPO, "art", "blender", "monsters", "slime", "explore", "SS_Slime_Blockout.blend")

CARRY = Vector((0, -1.5, 8.69))
CLEAR_R = 1.75
FRONT_LIMIT = -1.76

# Flat blockout palette (sRGB hex). Teal-dominant goo that sits with plum moonlight; amber eyes.
PALETTE = {
    "head": "#3FAFA4",  # upper mass, lightest teal (rim-lit goo)
    "torso": "#339A94",  # mid mass
    "puddle": "#277C7C",  # deeper, denser goo at the base
    "socket": "#1B2A3A",  # carved eye opening (ink teal-plum)
    "eyes": "#FFB347",  # carved-light amber
    "mouth": "#241733",  # ink plum
    "button": "#4A2F5E",  # a lost plum button inside the goo
    "coin": "#F2C14E",  # candle-gold coin in the puddle
}
GOO = ("head", "torso", "puddle")
# target triangle count of the blockout goo after decimation (the final retopo target is 4,500-6,500)
GOO_TRIS = 14000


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


# ---- shape vocabulary ---------------------------------------------------------------------------


def ellipsoid(bm, center, radii, rot=(0, 0, 0), segs=24, rings=14):
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    m = Matrix.Translation(Vector(center)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    for v in geom["verts"]:
        v.co = m @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))


def chain(bm, points, r_start, r_end, step=0.08):
    """Tube of beads along a polyline, radius tapering r_start -> r_end."""
    pts = [Vector(p) for p in points]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    walked = 0.0
    for a, b in zip(pts, pts[1:]):
        seg = (b - a).length
        steps = max(2, int(seg / step))
        for i in range(steps + 1):
            t = min(1.0, (walked + seg * i / steps) / total)
            r = r_start + (r_end - r_start) * t
            ellipsoid(bm, a + (b - a) * (i / steps), (r, r, r), segs=12, rings=8)
        walked += seg


def drip(bm, top, bottom, r_top, r_neck, r_bulb):
    """A hanging goo drip: a tapered neck ending in a round bulb. Chunky: never thinner than r_neck."""
    top, bottom = Vector(top), Vector(bottom)
    chain(bm, [top, bottom], r_top, r_neck)
    ellipsoid(bm, bottom + Vector((0, 0, -r_bulb * 0.35)), (r_bulb, r_bulb, r_bulb * 1.15), segs=16, rings=10)


def curl(bm, base, side=1.0, size=1.0, forward=-0.3):
    """The top Curl: one plump goo swoosh rising from the crest and rolling over into a round spiral."""
    bx, by, bz = base
    s = size
    pts = [
        (0.0, 0.0, -0.15),
        (0.08 * side, forward * 0.15, 0.3),
        (0.35 * side, forward * 0.5, 0.6),
        (0.85 * side, forward * 0.8, 0.72),
        (1.25 * side, forward * 0.75, 0.5),
        (1.3 * side, forward * 0.55, 0.1),
        (1.0 * side, forward * 0.4, -0.1),
        (0.72 * side, forward * 0.35, 0.08),
        (0.7 * side, forward * 0.35, 0.3),
    ]
    chain(bm, [(bx + p[0] * s, by + p[1] * s, bz + p[2] * s) for p in pts], 0.4 * s, 0.13 * s)


def arm(bm, root, tip, r_root, r_tip):
    """A stubby nub arm formed from the goo: short cone of beads with a round mitt at the end."""
    chain(bm, [root, tip], r_root, r_tip)
    t = Vector(tip)
    ellipsoid(bm, t, (r_tip * 1.25, r_tip * 1.15, r_tip * 1.1), segs=14, rings=8)


def puddle(bm, center, radii, lobes=(), satellites=()):
    """The flat puddle base: a squashed ellipsoid plus side lobes and detached satellite blobs."""
    ellipsoid(bm, center, radii, segs=36, rings=10)
    for c, r in lobes:
        ellipsoid(bm, c, r, segs=20, rings=8)
    for c, r in satellites:
        ellipsoid(bm, c, (r, r * 0.95, r * 0.55), segs=14, rings=8)


def disc(bm, center, normal, radius, thick, segs=20):
    n = Vector(normal).normalized()
    rot = Vector((0, 0, 1)).rotation_difference(n).to_matrix().to_4x4()
    m = Matrix.Translation(Vector(center)) @ rot
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=radius, radius2=radius, depth=thick, matrix=m)


class Parts:
    def __init__(self):
        self.bms = {p: bmesh.new() for p in PALETTE}

    def __getattr__(self, name):
        if name == "bms":
            raise AttributeError(name)
        return self.bms[name]


def face(P, big, small, mouth_pts, big_rot=(0, 0, 0), small_rot=(0, 0, 0)):
    """Two embedded carved-light eyes (one bigger, one wandering) and a crooked ink mouth.
    big / small: (center, radii). The socket is a slightly larger ink ellipsoid set behind the amber."""
    for (c, r), rot in ((big, big_rot), (small, small_rot)):
        c = Vector(c)
        ellipsoid(P.socket, c + Vector((0, 0.12, 0)), (r[0] * 1.22, r[1] * 1.1, r[2] * 1.24), rot=rot, segs=20, rings=12)
        ellipsoid(P.eyes, c, r, rot=rot, segs=20, rings=12)
    chain(P.mouth, mouth_pts, 0.1, 0.085, step=0.09)


# ---- the three variants ---------------------------------------------------------------------------
# Each returns the masses for region colouring and rig readability: dict name -> (center, radii).


def variant_a(P):
    """A "Melt Scoop": a tall scoop of goo, head over torso almost in line, a heavy overhanging lip on the
    left with three drips, a small puddle, a big curl. The tallest and narrowest option."""
    g = P.head
    masses = {
        "puddle": ((0.0, 0.2, 0.4), (2.05, 1.75, 0.42)),
        "torso": ((0.1, 0.1, 1.75), (1.55, 1.4, 1.35)),
        "head": ((-0.15, 0.0, 4.2), (1.85, 1.6, 1.95)),
    }
    puddle(g, *masses["puddle"], lobes=[((-1.7, 0.9, 0.3), (0.9, 0.7, 0.3)), ((1.9, -0.2, 0.27), (0.7, 0.6, 0.26))])
    ellipsoid(g, *masses["torso"])
    ellipsoid(g, *masses["head"], rot=(0, 8, 0))
    ellipsoid(g, (-0.9, 0.2, 5.2), (1.25, 1.1, 1.15))  # the taller left side
    ellipsoid(g, (-1.3, -0.1, 3.0), (1.1, 1.2, 0.55))  # the overhanging lip
    drip(g, (-2.0, -0.2, 2.8), (-2.1, -0.25, 1.75), 0.26, 0.19, 0.32)
    drip(g, (-1.3, 0.9, 2.7), (-1.4, 1.0, 2.0), 0.22, 0.16, 0.26)
    drip(g, (-1.5, -1.0, 2.75), (-1.55, -1.05, 2.2), 0.2, 0.15, 0.24)
    arm(g, (1.45, -0.6, 2.9), (2.05, -0.9, 3.3), 0.3, 0.26)
    arm(g, (-1.0, -1.1, 2.3), (-1.35, -1.3, 1.85), 0.28, 0.24)
    curl(g, (-0.8, 0.1, 5.95), side=1.0, size=0.92)
    face(
        P,
        ((0.5, -1.4, 4.35), (0.5, 0.25, 0.42)),
        ((-0.75, -1.35, 4.7), (0.34, 0.2, 0.3)),
        [(-0.85, -1.3, 3.55), (-0.3, -1.5, 3.4), (0.4, -1.52, 3.5), (0.95, -1.4, 3.75)],
        big_rot=(0, 0, -6),
        small_rot=(0, 0, 18),
    )
    disc(P.button, (1.1, -1.05, 2.0), (0.55, -0.8, 0.15), 0.26, 0.08)
    disc(P.coin, (-1.7, 0.4, 0.6), (0.1, -0.2, 1.0), 0.25, 0.06)
    return masses


def variant_b(P):
    """B "Breaking Wave": low and wide, one crest sweeping up the left side and tipping over like a wave,
    the curl rolling off the crest tip, drips under the crest, a wide puddle with satellites."""
    g = P.head
    masses = {
        "puddle": ((0.1, 0.15, 0.42), (2.65, 1.85, 0.44)),
        "torso": ((0.4, 0.15, 1.6), (2.1, 1.65, 1.35)),
        "head": ((-0.2, -0.05, 3.3), (2.35, 1.65, 1.55)),
    }
    puddle(
        g,
        *masses["puddle"],
        lobes=[((-2.25, 0.6, 0.3), (0.85, 0.8, 0.3)), ((2.3, -0.3, 0.28), (0.75, 0.7, 0.28))],
        satellites=[((-2.75, -0.7, 0.18), 0.3), ((2.5, 1.3, 0.16), 0.26)],
    )
    ellipsoid(g, *masses["torso"])
    ellipsoid(g, *masses["head"], rot=(0, 6, 0))
    # the crest: a lobe that rises on the left and leans inward at the top (the breaking wave)
    chain(g, [(-1.5, 0.1, 3.4), (-1.6, 0.1, 4.4), (-1.3, 0.0, 5.2), (-0.7, -0.1, 5.6)], 1.15, 0.7, step=0.15)
    drip(g, (-2.3, -0.1, 2.6), (-2.45, -0.15, 1.6), 0.26, 0.19, 0.33)
    drip(g, (-1.9, 0.9, 2.5), (-2.0, 1.0, 1.9), 0.22, 0.16, 0.26)
    drip(g, (1.6, -1.1, 2.3), (1.7, -1.15, 1.75), 0.2, 0.15, 0.24)
    arm(g, (2.1, -0.6, 2.4), (2.7, -0.85, 2.9), 0.3, 0.26)
    arm(g, (-1.6, -1.1, 2.0), (-2.0, -1.3, 1.6), 0.28, 0.24)
    curl(g, (-0.55, -0.15, 5.75), side=1.0, size=0.95)
    face(
        P,
        ((0.6, -1.4, 3.5), (0.52, 0.25, 0.44)),
        ((-0.9, -1.3, 3.9), (0.34, 0.2, 0.3)),
        [(-0.9, -1.3, 2.75), (-0.3, -1.5, 2.6), (0.45, -1.52, 2.7), (1.05, -1.4, 2.95)],
        big_rot=(0, 0, -6),
        small_rot=(0, 0, 20),
    )
    disc(P.button, (1.5, -1.1, 1.7), (0.55, -0.8, 0.15), 0.26, 0.08)
    disc(P.coin, (-2.2, 0.3, 0.6), (0.1, -0.2, 1.0), 0.25, 0.06)
    return masses


def variant_c(P):
    """C "Slumped Stack" (the lead brief): the big head mass leans left with a taller crest, the belly
    bulges right under it, the puddle spreads wide as a skirt, drips hang under the left overhang, two
    nub arms (right one raised), one plump Curl on the crest. Head / torso / puddle read as three masses."""
    g = P.head
    masses = {
        "puddle": ((0.1, 0.15, 0.42), (2.6, 1.85, 0.45)),
        "torso": ((0.4, 0.1, 1.5), (2.1, 1.6, 1.4)),
        "head": ((-0.45, -0.1, 4.15), (1.95, 1.6, 1.7)),
    }
    # the puddle: a wide skirt with a wavy, rising rim and one spreading satellite drip on the ground
    puddle(
        g,
        *masses["puddle"],
        lobes=[
            ((-2.3, 0.3, 0.55), (0.65, 0.6, 0.5)),
            ((2.25, -0.5, 0.5), (0.6, 0.55, 0.42)),
            ((0.5, 1.75, 0.45), (0.9, 0.55, 0.4)),
            ((-1.4, 1.4, 0.45), (0.6, 0.5, 0.4)),
            ((1.6, 1.3, 0.4), (0.55, 0.5, 0.35)),
            ((-0.8, -1.5, 0.38), (0.55, 0.3, 0.3)),
        ],
        satellites=[((-2.8, -0.6, 0.17), 0.3)],
    )
    # one slumped mass, no neck pinch: a wide squat belly, a mid bridge and the big head lobe leaning left
    ellipsoid(g, *masses["torso"], rot=(0, -4, 0))
    ellipsoid(g, (0.0, 0.0, 2.8), (1.85, 1.5, 1.3))
    ellipsoid(g, *masses["head"], rot=(0, 14, 0))
    ellipsoid(g, (-1.1, 0.15, 4.72), (1.2, 1.05, 1.08))  # the taller left crest
    ellipsoid(g, (-1.7, -0.15, 3.15), (0.95, 1.1, 0.5))  # the sagging lip overhanging the left
    # drips: chunky bulbs hanging clear of the body, biggest under the lip
    drip(g, (-2.25, -0.2, 3.0), (-2.4, -0.25, 2.0), 0.3, 0.22, 0.42)
    drip(g, (-1.7, 0.95, 3.0), (-1.85, 1.1, 2.2), 0.24, 0.18, 0.3)
    drip(g, (0.7, 1.45, 3.2), (0.8, 1.55, 2.5), 0.22, 0.16, 0.28)
    # nub arms formed from the goo: right one raised, left one hanging like a drip
    arm(g, (1.75, -0.6, 3.0), (2.45, -0.95, 3.55), 0.32, 0.28)
    arm(g, (-1.45, -1.05, 2.4), (-1.85, -1.25, 1.95), 0.3, 0.25)
    curl(g, (-1.0, 0.1, 5.62), side=1.0, size=1.2)
    face(
        P,
        ((0.5, -1.42, 4.25), (0.5, 0.25, 0.42)),
        ((-0.85, -1.4, 4.65), (0.34, 0.2, 0.3)),
        [(-0.95, -1.3, 3.5), (-0.3, -1.5, 3.35), (0.4, -1.53, 3.45), (0.95, -1.42, 3.7)],
        big_rot=(0, 0, -6),
        small_rot=(0, 0, 18),
    )
    disc(P.button, (1.6, -1.15, 1.9), (0.55, -0.8, 0.15), 0.27, 0.08)
    disc(P.coin, (-2.0, 0.5, 0.75), (0.1, -0.2, 1.0), 0.25, 0.06)
    return masses


VARIANTS = [
    ("A_MeltScoop", variant_a),
    ("B_BreakingWave", variant_b),
    ("C_SlumpedStack", variant_c),
]


# ---- building -------------------------------------------------------------------------------------


def make_materials():
    mats = {}
    for part, hx in PALETTE.items():
        m = bpy.data.materials.new("M_Slime_Blockout_" + part)
        m.diffuse_color = hex_to_linear(hx)
        m.roughness = 0.35 if part in GOO else 0.6
        mats[part] = m
    return mats


def remesh_goo(obj, voxel, smooth_iters, target_tris):
    """Union the ellipsoid shells into one goo mass: voxel remesh, smooth, then decimate to the target."""
    mod = obj.modifiers.new("remesh", "REMESH")
    mod.mode = "VOXEL"
    mod.voxel_size = voxel
    mod.use_smooth_shade = True
    sm = obj.modifiers.new("smooth", "SMOOTH")
    sm.factor = 0.6
    sm.iterations = smooth_iters
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    obj.modifiers.clear()
    old = obj.data
    obj.data = me
    bpy.data.meshes.remove(old)
    me.materials.clear()
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    if tris > target_tris:
        dm = obj.modifiers.new("decimate", "DECIMATE")
        dm.ratio = target_tris / tris
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        me2 = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
        obj.modifiers.clear()
        obj.data = me2
        bpy.data.meshes.remove(me)
        me = me2
    for poly in me.polygons:
        poly.use_smooth = True
    return me


def colour_regions(me, masses, mats):
    """One slot per goo mass; every face goes to the mass whose normalised ellipsoid distance is smallest."""
    for name in GOO:
        me.materials.append(mats[name])
    keys = list(masses)
    for poly in me.polygons:
        p = poly.center
        best, bi = 1e9, 0
        for i, name in enumerate(keys):
            c, r = masses[name]
            d = Vector(((p.x - c[0]) / r[0], (p.y - c[1]) / r[1], (p.z - c[2]) / r[2])).length
            if name == "puddle":
                d *= 1.15  # the puddle only claims what is clearly down in the skirt
            if d < best:
                best, bi = d, i
        poly.material_index = GOO.index(keys[bi])


def build_variants():
    mats = make_materials()
    roots = []
    for name, fn in VARIANTS:
        P = Parts()
        masses = fn(P)
        root = bpy.data.objects.new("SS_Slime_" + name, None)
        bpy.context.scene.collection.objects.link(root)
        for name_m, (c, r) in masses.items():
            root[f"mass_{name_m}"] = list(c) + list(r)
        for part in PALETTE:
            bm = P.bms[part]
            if not bm.verts:
                bm.free()
                continue
            if part in GOO[1:]:
                bm.free()
                continue  # the torso/puddle colours are slots on the remeshed head bmesh
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            mesh = bpy.data.meshes.new(f"SS_Slime_{name}_{'goo' if part == 'head' else part}")
            bm.to_mesh(mesh)
            bm.free()
            obj = bpy.data.objects.new(mesh.name, mesh)
            bpy.context.scene.collection.objects.link(obj)
            obj.parent = root
            if part == "head":
                mesh = remesh_goo(obj, 0.11, 5, GOO_TRIS)
                colour_regions(mesh, masses, mats)
            else:
                mesh.materials.append(mats[part])
                for poly in mesh.polygons:
                    poly.use_smooth = True
        roots.append(root)
    return roots


def contract_report(roots):
    for root in roots:
        vs = []
        tri = 0
        per = []
        for obj in root.children:
            vs += [obj.matrix_world @ v.co for v in obj.data.vertices]
            t = sum(len(p.vertices) - 2 for p in obj.data.polygons)
            per.append(f"{obj.name.split('_')[-1]} {t}")
            tri += t
        print(f"TRIS {root.name}: " + ", ".join(per))
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        near = min((v - CARRY).length for v in vs)
        width = hi.x - lo.x
        ok = lo.y >= FRONT_LIMIT and 1.79 <= width <= 6.31 and hi.z <= 8.19 and near >= CLEAR_R and lo.z <= 1.0
        print(
            f"CONTRACT {root.name}: front {lo.y:.2f} back {hi.y:.2f} width {width:.2f} top {hi.z:.2f} "
            f"bottom {lo.z:.2f} carryDist {near:.2f} gap {near - 1.25:.2f} tris {tri} -> {'OK' if ok else 'VIOLATION'}"
        )
        root["height"] = hi.z - lo.z
        root["carry_gap"] = near - 1.25
        root["tris"] = tri


def main():
    require_background()
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    reset_scene()
    roots = build_variants()
    contract_report(roots)
    for i, root in enumerate(roots):
        root.location = ((i - 1) * 8.0, 0, 0)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


if __name__ == "__main__":
    main()
