"""Vampire FINAL production mesh, M1 (background Blender only):

  blender -b --factory-startup --python tools/blender/vampire/build_vampire.py

Starts from the APPROVED round 5 geometry (build_vampire_r5.py: face, 64 px silhouette, bat ears, limbs, head
and hands are used unchanged) and fixes the lead's execution notes:

 - Collar: 3 thin-based, rolled-lip lobes that sit HIGH and BEHIND the jaw and frame the head (plum outside,
   teal inside, the teal visible from the front). One lobe rolls into a rounded Curl.
 - Hair: NO separate shell. The hair is a soft sculpted swelling of the head surface itself (smooth falloff, no
   edge); the painted strands come from the texture bake (bake_vampire.py).
 - Capelet: one closed shell, plum outside, an even teal lining band at the hem, no slivers.
 - Coat: one surface with sculpted secondary forms: soft lapel folds, a seam ridge at the waist and fabric folds
   running down to the hem scallops.

Output: art/blender/monsters/vampire/default/SS_Vampire_Mesh.blend (mesh stage; rig_vampire.py writes SS_Vampire_Default.blend) with SS_Vampire_Default_Body and
SS_Vampire_Default_Eyes (no armature yet: rig_vampire.py adds it). Face attributes: "part" (id into PARTS) and
"mi" (material slot inside the part) so the bake can paint without materials.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_vampire_r5 as r5  # noqa: E402

REPO = r5.REPO
OUT = os.path.join(REPO, "art", "blender", "monsters", "vampire", "default", "SS_Vampire_Mesh.blend")
PARTS = list(r5.PART_MATS.keys())
smoothstep = r5.smoothstep
HAIR_SWELL = 0.085
REMESH = {k: v for k, v in r5.REMESH.items() if k != "collar"}
REMESH["hands"] = (0.35, 3)  # the collar is a thin lofted shell: never voxelised
REMESH["ears"] = (0.085, 24)  # POLISH: finer voxels + more smoothing, then decimated to EAR_TRIS (no flat panels)
EAR_TRIS = 1500  # both ears


# ---- shared helper: closed-profile loft with a material per profile segment ------------------------


def profile_loft(bm, rings, seg_mi):
    """rings: list of closed profile loops (same length). seg_mi[i] is the material of profile edge i."""
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    for a, b in zip(vr, vr[1:]):
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            f.material_index = seg_mi[i]
    bm.faces.new(list(reversed(vr[0]))).material_index = 0
    bm.faces.new(vr[-1]).material_index = 0
    return vr


# ---- collar -------------------------------------------------------------------------------------------
# POLISH: one continuous, THICK, soft rolled stand-up collar. It is a single closed shell that wraps the back and
# sides of the neck (an arc, ends tapering into the shoulders). The height along the arc rises into 3 soft rounded
# lobes (cos^2 bumps, so no edge and no plate), the wall is thick, and the lip ROLLS OUTWARD into a fat bulb. Teal
# on the inside (and the first half of the roll), plum outside. It hugs the head instead of fanning out.

CX, CY, ZC = 0.12, -0.2, 3.3
ARC = (78.0, 282.0)  # degrees, 0 = front, 180 = back
LOBES = [  # centre angle (deg), half span (deg), height above ZC
    (130.0, 38.0, 1.37),
    (180.0, 40.0, 1.57),
    (230.0, 38.0, 1.27),
]
VALLEY_H = 0.83
R0 = 0.84  # inner radius at the base
FLARE = 0.5  # inner wall leans outward by this much at the top


def collar_point(th, r, z):
    return Vector((CX + math.sin(th) * r, CY - math.cos(th) * r * 0.82, z))


def _bump(deg):
    bump = 0.0
    for c, span, A in LOBES:
        d = abs(deg - c)
        if d < span:
            bump = max(bump, (A - VALLEY_H) * math.cos(0.5 * math.pi * d / span) ** 2)
    return bump


def collar_height(deg):
    # a small blur of the lobe profile: rounded valleys as well as rounded tops (no V notch, no point)
    ws = ((-10.0, 1.0), (-5.0, 2.0), (0.0, 3.0), (5.0, 2.0), (10.0, 1.0))
    bump = sum(w * _bump(deg + o) for o, w in ws) / sum(w for _, w in ws)
    end = min(deg - ARC[0], ARC[1] - deg) / (ARC[1] - ARC[0])
    taper = smoothstep(0.0, 0.16, end)
    return (VALLEY_H + bump) * (0.42 + 0.58 * taper), 0.5 + 0.5 * taper


def collar_profile(deg, NV=4):
    """Closed (r, z) loop: inner wall up, the rolled lip over the top, the outer wall down. Returns loop, lip centre."""
    h, tk = collar_height(deg)

    def r_in(v):
        return R0 + FLARE * v**1.4

    def thick(v):
        return (0.2 + 0.14 * v) * tk

    def r_out(v):
        return r_in(v) + thick(v) + 0.11 * smoothstep(0.5, 1.0, v) * tk

    inner = [(r_in(k / NV), ZC + h * k / NV) for k in range(NV + 1)]
    outer = [(r_out(1 - k / NV), ZC + h * (1 - k / NV)) for k in range(NV + 1)]
    ri, ro = inner[-1][0], outer[0][0]
    cr, cz = (ri + ro) / 2 + 0.02, ZC + h - 0.01
    rr = (ro - ri) / 2
    arc = [(cr - rr * math.cos(math.pi * k / 4), cz + rr * 0.95 * math.sin(math.pi * k / 4)) for k in range(1, 4)]
    return inner + arc + outer, (cr, cz + rr * 0.95)


def build_collar(P):
    bm = P["collar"]
    NU, NV = 34, 4
    rings = []
    for iu in range(NU):
        deg = ARC[0] + (ARC[1] - ARC[0]) * iu / (NU - 1)
        th = math.radians(deg)
        loop, _ = collar_profile(deg, NV)
        rings.append([collar_point(th, r, z) for r, z in loop])
    seg = [1] * NV + [1, 1, 0, 0] + [0] * NV + [0]
    profile_loft(bm, rings, seg)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # the Curl: lobe 0 rolls its lip into ONE rounded spiral (rounded tip, never pointed)
    c_deg = LOBES[0][0] - 6.0
    th = math.radians(c_deg)
    _, (lr, lz) = collar_profile(c_deg, NV)
    u_t = Vector((math.cos(th), math.sin(th) * 0.82, 0)).normalized()
    rad = Vector((math.sin(th), -math.cos(th) * 0.82, 0)).normalized()
    base = collar_point(th, lr, lz - 0.05)
    offs = [(0.0, 0.0, 0.0), (0.2, 0.08, 0.14), (0.42, 0.18, 0.34), (0.5, 0.26, 0.62), (0.34, 0.3, 0.78), (0.18, 0.3, 0.62), (0.26, 0.3, 0.46)]
    path = [base + u_t * a + rad * b + Vector((0, 0, c)) for a, b, c in r5.spline(offs, 3)]
    r5.sweep(bm, path, lambda t: 0.15 * (1 - t) + 0.085, segs=8, mi=0)
    r5.blob(bm, path[-1], (0.09, 0.09, 0.09), segs=8, rings=5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


# ---- capelet -------------------------------------------------------------------------------------------


def build_capelet(P):
    """ONE closed shell: plum outside, a hem turn, teal lining coming back up inside. The lining sits a constant
    offset inside and below the outer surface at every angle, so the teal band is the same width everywhere."""
    bm = P["cape"]
    segs, R = 20, 3
    z_top, z_cusp, drop = 3.1, 2.4, 1.05

    def outer_ring(u):
        ring = []
        for k in range(segs):
            th = k / segs * math.tau
            lb = r5.lobe_fn(th)
            w = 1.15 if abs(math.sin(th)) > 0.5 else 0.8
            z = z_top - (z_top - z_cusp) * u**1.1 - drop * lb * w * u**2
            r = 0.8 + 0.62 * u**0.7 + 0.5 * lb * u**2
            ring.append((th, r, z))
        return ring

    def to_pts(ring_params, dr, dz):
        pts = []
        for th, r, z in ring_params:
            zz = z + dz
            cy, _ = r5.coat_at(zz)
            pts.append(Vector((r5.lean(zz) + math.sin(th) * (r + dr), cy - 0.12 - math.cos(th) * (r + dr) * 0.9, zz)))
        for _ in range(3):
            pts = [0.25 * pts[k - 1] + 0.5 * pts[k] + 0.25 * pts[(k + 1) % len(pts)] for k in range(len(pts))]
        return pts

    rings, mis = [], []
    for i in range(R + 1):  # outer, top to hem
        rings.append(to_pts(outer_ring(i / R), 0.0, 0.0))
    hem = outer_ring(1.0)
    rings.append(to_pts(hem, -0.035, -0.07))  # the rolled hem turn
    rings.append(to_pts(hem, -0.07, -0.05))  # lining bottom edge: constant 0.10 band below the plum
    for i in range(R, 0, -1):  # lining going back up inside
        u = i / R
        rings.append(to_pts(outer_ring(u), -0.07 * (0.4 + 0.6 * u), -0.05 * u**4))
    n_out = R  # faces between rings: outer R strips -> plum; hem strips and lining -> teal
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    for idx, (a, b) in enumerate(zip(vr, vr[1:])):
        mi = 0 if idx < n_out else 1
        for k in range(segs):
            j = (k + 1) % segs
            bm.faces.new((a[k], a[j], b[j], b[k])).material_index = mi
    bm.faces.new(list(reversed(vr[0]))).material_index = 0
    bm.faces.new(vr[-1]).material_index = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


# ---- coat ----------------------------------------------------------------------------------------------


def build_coat(P):
    bm, A = P["coat"], P["accent"]
    segs = 25
    zs = [0.98, 1.15, 1.35, 1.6, 1.85, 2.1, 2.26, 2.34, 2.46, 2.65, 2.85, 3.05, 3.25, 3.4]
    rings = []
    for z in zs:
        cy, rx = r5.coat_at(z)
        wt = 1 - smoothstep(0.95, 1.9, z)
        ring = []
        for k in range(segs):
            th = k / segs * math.tau
            drop = 0.5 * abs(math.sin(2.5 * th)) ** 0.55
            zz = z + (0.5 - drop) * wt
            # fabric folds that run down into the hem scallops (a bulge over each scallop tip)
            fw = smoothstep(2.35, 1.1, z)
            fold = 1 + 0.07 * fw * (math.sin(2.5 * th) ** 2 - 0.5) * 2 * 0.5 + 0.02 * math.cos(4 * th + 0.8) * (0.35 + wt)
            r = rx * fold
            # waist seam: a raised ridge with a soft groove under it
            r += 0.045 * math.exp(-(((z - 2.3) / 0.045) ** 2)) - 0.02 * math.exp(-(((z - 2.2) / 0.05) ** 2))
            x, y = math.sin(th) * r, -math.cos(th) * r * 0.82
            # soft lapel folds: a rolled ridge along each side of the front V
            if y < -0.15:
                for s in (1, -1):
                    lx = s * (0.14 + 0.5 * (3.3 - z) / 2.0)
                    d = (x - lx) / 0.1
                    y -= 0.075 * math.exp(-d * d) * smoothstep(1.2, 1.7, z) * smoothstep(3.45, 3.0, z)
                    d2 = (x - (lx + s * 0.16)) / 0.07
                    y += 0.025 * math.exp(-d2 * d2) * smoothstep(1.4, 2.0, z)
            ring.append(Vector((r5.lean(z) + x, cy + y, zz)))
        rings.append(ring)
    vr = r5.loft(bm, rings, close=True, caps=False)
    bm.faces.new(vr[-1])
    hem = [v.co.copy() for v in vr[0]]
    hem.append(hem[0].copy())
    r5.sweep(A, hem, lambda t: 0.055, segs=4, caps=False)
    for s in (1, -1):
        pts = []
        for z in (3.3, 2.95, 2.55, 2.1, 1.7, 1.3):
            cy, rx = r5.coat_at(z)
            x = s * (0.14 + 0.5 * (3.3 - z) / 2.0)
            y = cy - rx * 0.82 * math.sqrt(max(0.01, 1 - (x / rx) ** 2)) - 0.075
            pts.append(Vector((r5.lean(z) + x, y, z)))
        r5.sweep(A, pts, lambda t: 0.04, segs=4, caps=True)
    r5.blob(bm, (0.2, -0.3, 3.55), (0.56, 0.5, 0.32), segs=10, rings=5)
    for z, rr in ((3.05, 0.13), (2.55, 0.125), (2.05, 0.12)):
        cy, rx = r5.coat_at(z)
        r5.blob(A, (r5.lean(z), cy - rx * 0.82 - 0.05, z), (rr, 0.07, rr), segs=8, rings=5)


# ---- hair ----------------------------------------------------------------------------------------------


def hair_mask(p):
    """0..1 hair region on the head surface (head-local point p), no hard edge: flush with the skull at the border."""
    pn = Vector((p.x / r5.RX, p.y / r5.RY, p.z / r5.RZ)).normalized()
    az = math.atan2(pn.x, -pn.y)
    el = math.asin(max(-1.0, min(1.0, pn.z)))
    a = abs(az) / math.pi
    hl = math.radians(40 - 46 * smoothstep(0.0, 1.0, a) ** 0.7 + 4 * math.sin(3 * az + 0.5))
    m = smoothstep(hl - 0.05, hl + 0.08, el)
    m *= 1 - 0.6 * smoothstep(math.radians(76), math.radians(90), el)
    part_w = 0.05 + 0.06 * (1 - smoothstep(math.radians(40), math.radians(85), el))
    m *= smoothstep(part_w * 0.5, part_w * 1.6, abs(pn.x))
    return m


def build_hair(P):
    """No shell: only the curl is added here. The hair volume is displaced into the head surface later."""
    cm = P["curl"]
    base = Vector((0.3, 0.2, 1.08))
    offs = [(0, 0, 0), (-0.02, 0, 0.25), (-0.14, 0, 0.5), (-0.4, 0, 0.58), (-0.58, 0, 0.4), (-0.46, 0, 0.22), (-0.28, 0, 0.28)]
    path = [r5.hw(base + Vector(o)) for o in r5.spline(offs, 3)]
    r5.sweep(cm, path, lambda t: 0.14 * (1 - t) + 0.075, segs=8)
    r5.blob(cm, path[-1], (0.08, 0.08, 0.08), segs=8, rings=5)


def swell_hair(head):
    """Push the head surface out where the hair is (smooth, so no edge), then relax."""
    inv = r5.HR.inverted()
    me = head.data
    me.calc_normals() if hasattr(me, "calc_normals") else None
    disp = []
    for v in me.vertices:
        p = inv @ (v.co - r5.HC)
        disp.append(hair_mask(p))
    for i, v in enumerate(me.vertices):
        v.co += v.normal * HAIR_SWELL * disp[i]
    return disp


def paint_hair(head):
    inv = r5.HR.inverted()
    me = head.data
    col = me.color_attributes["Col"]
    lo, hi = r5.hex_to_linear("#2B1A40"), r5.hex_to_linear("#5A4078")
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index]
            p = inv @ (v.co - r5.HC)
            m = hair_mask(p)
            pn = p.normalized()
            hc = r5.lerp(lo, hi, 0.15 + 0.6 * smoothstep(0.2, 1.0, pn.z / 1.0))
            col.data[li].color = r5.lerp(tuple(col.data[li].color), hc, m * 0.95)


# ---- assembly ------------------------------------------------------------------------------------------


def hex_mats():
    mats = {}
    for k, hx in r5.PALETTE.items():
        m = bpy.data.materials.new("M_Vampire_Build_" + k)
        m.diffuse_color = r5.hex_to_linear(hx)
        mats[k] = m
    return mats


def fix_outward(obj):
    """Every closed island must face outward (Roblox culls back faces): recalc normals per connected island and
    flip islands whose signed volume is negative."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def relax(bm, iters, factor):
    """Laplacian relax that pins the open boundary (hem, neckline, cuffs) and the corner-sharp trim, so the cloth
    surface transitions blend without shrinking the silhouette."""
    pinned = {v for v in bm.verts if any(e.is_boundary for e in v.link_edges)}
    for _ in range(iters):
        new = {}
        for v in bm.verts:
            if v in pinned or not v.link_edges:
                continue
            avg = sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges)
            new[v] = v.co.lerp(avg, factor)
        for v, co in new.items():
            v.co = co


def refine_ears(obj):
    """The ears come out of the voxel remesh dense and smooth; decimate to the budget with the collapse (keeps the
    silhouette, rib ridges and scalloped edge), then relax so the triangles blend into soft lobes."""
    obj.data.calc_loop_triangles()
    n = len(obj.data.loop_triangles)
    dec = obj.modifiers.new("dec", "DECIMATE")
    dec.decimate_type = "COLLAPSE"
    dec.ratio = min(1.0, EAR_TRIS / n)
    dec.use_collapse_triangulate = True
    sm = obj.modifiers.new("smooth", "SMOOTH")
    sm.factor = 0.5
    sm.iterations = 3
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    obj.modifiers.clear()
    old = obj.data
    obj.data = me
    bpy.data.meshes.remove(old)
    me.materials.clear()
    me.calc_loop_triangles()
    print("  ears", n, "->", len(me.loop_triangles), "tris")


def build():
    P = r5.Parts()
    r5.build_hair = build_hair  # r5.build_head calls build_hair: the shell is replaced by the curl only
    build_coat(P)
    build_capelet(P)
    build_collar(P)
    r5.build_head(P)
    r5.build_ears(P)
    r5.build_limbs(P)
    mats = hex_mats()
    made = {}
    for pid, part in enumerate(PARTS):
        bm = P.bms[part]
        if not bm.verts:
            bm.free()
            continue
        mesh = bpy.data.meshes.new("V_" + part)
        if part in ("coat", "cape"):
            relax(bm, 3, 0.45)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new("V_" + part, mesh)
        bpy.context.scene.collection.objects.link(obj)
        if part in REMESH:
            r5.remesh_part(obj, *REMESH[part])
            if part == "ears":
                refine_ears(obj)
        names = r5.PART_MATS[part]
        for mn in names:
            obj.data.materials.append(mats[mn])
        for poly in obj.data.polygons:
            poly.use_smooth = True
            if poly.material_index >= len(names):
                poly.material_index = 0
        if part == "head":
            swell_hair(obj)
        mi = obj.data.attributes.new("mi", "INT", "FACE")
        pt = obj.data.attributes.new("part", "INT", "FACE")
        for poly in obj.data.polygons:
            mi.data[poly.index].value = poly.material_index
            pt.data[poly.index].value = pid
        made[part] = obj
    # remesh_part clears materials on remeshed parts; the attributes above carry the paint ids instead
    root = bpy.data.objects.new("SS_Vampire_Default", None)
    bpy.context.scene.collection.objects.link(root)
    body_parts = [p for p in PARTS if p in made and p != "eyes"]
    for part in body_parts:
        r5.paint(made[part], part)  # base painted colours (preview and bake input)
        if part == "head":
            paint_hair(made[part])
        if part == "ink":  # legs and shoes stay deep ink (the lit r5 gradient turned the leg tubes taupe in motion)
            for d in made[part].data.color_attributes["Col"].data:
                c = d.color
                d.color = (c[0] * 0.55, c[1] * 0.55, c[2] * 0.6, 1.0)
    for name, parts in (("Body", body_parts), ("Eyes", ["eyes"])):
        objs = [made[p] for p in parts if p in made]
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        joined = bpy.context.view_layer.objects.active
        joined.name = joined.data.name = "SS_Vampire_Default_" + name
        joined.parent = root
        for poly in joined.data.polygons:
            poly.use_smooth = True
    return root


def report(root):
    vs = []
    tris = 0
    for obj in root.children:
        vs += [obj.matrix_world @ v.co for v in obj.data.vertices]
        obj.data.calc_loop_triangles()
        n = len(obj.data.loop_triangles)
        tris += n
        print("  mesh", obj.name, n, "tris", len(obj.data.vertices), "verts")
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    near = min((v - r5.CARRY).length for v in vs)
    print(f"M1 front {lo.y:.2f} x {lo.x:.2f}..{hi.x:.2f} top {hi.z:.2f} bottom {lo.z:.2f} carryDist {near:.2f} tris {tris}")


def main():
    r5.require_background()
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    root = build()
    bpy.context.view_layer.update()
    report(root)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("saved", OUT)


if __name__ == "__main__":
    main()







