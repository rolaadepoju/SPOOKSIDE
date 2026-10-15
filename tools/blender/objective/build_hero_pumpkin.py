"""SUPERSEDED by build_hero_pumpkin_v2.py (kept for history). The Keep the Pumpkin objective, v1:

  blender -b --factory-startup --python tools/blender/objective/build_hero_pumpkin.py

The one object every player chases, so it carries the strongest identity in the match (art-bible
§1, §5, §17): a squat, crooked, ribbed pumpkin in the saturated glowing orange that only the
objective may use, a carved-light face (eyes and a toothy grin glowing from inside), and a Curl
stem with a leaf and a tendril. Painted-vinyl material: one texture set (colour, roughness,
emissive; 1024²) with painted gradients and baked large-form shading, one material, so one
SurfaceAppearance in Roblox.

It is the VISUAL only. The gameplay body stays the invisible 2.5-stud physics ball made by
src/server/Objective/PumpkinSpawner.luau; the mesh is welded to it with no collision. The body
is sized so it rests on the ground with the ball (body half-height ~1.15 against the ball's 1.25
radius) and stays inside the carry clearance (horizontal radius ≤ 1.5).

Units: 1 Blender unit = 1 stud, Z up, front (the face) = -Y, origin at the BODY centre (the ball
centre). Roblox puts a MeshPart's position at its bounding-box centre, so the manifest records the
body centre's offset from the bounding-box centre for the weld.

Writes:
  art/blender/objective/SPK_HeroPumpkin.blend           (source, LFS)
  art/textures/objective/SPK_HeroPumpkin_*.png          (colour, roughness, emissive; LFS)
  art/export/objective/SPK_HeroPumpkin.fbx              (gitignored, regenerated)
  art/renders/objective/*.png                           (review renders, LFS)
  assets/objective/hero_pumpkin.json                    (validation + import manifest)
"""

import json
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb"))
import validate_skin  # noqa: E402  (inward_islands)
import build_kit as K  # noqa: E402  (tube, curl_points, blob, render scene; nothing is built on import)

NAME = "SPK_HeroPumpkin"
BLEND = os.path.join(REPO, "art", "blender", "objective", NAME + ".blend")
TEX_DIR = os.path.join(REPO, "art", "textures", "objective")
EXPORT_DIR = os.path.join(REPO, "art", "export", "objective")
RENDER_DIR = os.path.join(REPO, "art", "renders", "objective")
MANIFEST = os.path.join(REPO, "assets", "objective", "hero_pumpkin_v1.json")

TEX = 1024
BUDGET = 5000  # one hero object, always on screen; a default monster skin is 8,000

# Body shape (studs)
R = 1.42  # horizontal radius at the lobe centres
RZ = 1.13  # vertical half-height (squat)
LOBES = 10
GROOVE = 0.085  # groove depth as a fraction of the radius
TWIST = math.radians(14)  # ribs twist over the height: crooked, never machine-straight
LEAN = 0.11  # the top leans towards +X
COLUMNS = 64
RINGS = 28  # latitude bands, poles excluded
# The carve is painted. Geometric carving on this grid stair-steps along the diagonal edges of the
# eyes and the grin (a hard carve, then a 0.06 dent, both rejected in review), so it is off.
CARVE_DEPTH = 0.0
REST_Z = -1.22  # the ball's bottom is -1.25

# UV layout: the body owns u in [0, BODY_U]; the stem and leaf have their own swatch strip.
BODY_U = 0.75
STEM_BOX = (0.79, 0.05, 0.97, 0.45)  # u0, v0, u1, v1
LEAF_BOX = (0.79, 0.55, 0.97, 0.95)


def srgb_to_linear(c):
    c = np.asarray(c, float) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


# ------------------------------------------------------------------------------------------------
# The carved face, as a signed distance in (theta, phi) surface coordinates: theta = 0 is the
# front (-Y), phi = 0 the equator. Negative inside an opening. Works on numpy arrays and floats.
# ------------------------------------------------------------------------------------------------


def sd_box(x, y, cx, cy, hx, hy):
    dx = np.abs(x - cx) - hx
    dy = np.abs(y - cy) - hy
    outside = np.hypot(np.maximum(dx, 0), np.maximum(dy, 0))
    inside = np.minimum(np.maximum(dx, dy), 0)
    return outside + inside


def sd_triangle(x, y, cx, cy, r, tilt):
    """Equilateral triangle, apex up (i. quilez), rotated by `tilt` radians."""
    px, py = x - cx, y - cy
    c, s = math.cos(tilt), math.sin(tilt)
    px, py = c * px + s * py, -s * px + c * py
    k = math.sqrt(3.0)
    px = np.abs(px) - r
    py = py + r / k
    swap = px + k * py > 0
    nx = np.where(swap, (px - k * py) / 2, px)
    ny = np.where(swap, (-k * px - py) / 2, py)
    nx = nx - np.clip(nx, -2 * r, 0)
    return -np.hypot(nx, ny) * np.sign(ny)


def sd_circle(x, y, cx, cy, r):
    return np.hypot(x - cx, y - cy) - r


def face_sdf(theta, phi):
    # Crooked eyes: the left one bigger and tilted out, the right one smaller and tilted in.
    eye_l = sd_triangle(theta, phi, -0.36, 0.31, 0.168, math.radians(-10)) - 0.05
    eye_r = sd_triangle(theta, phi, 0.35, 0.34, 0.146, math.radians(14)) - 0.045
    # A crescent grin: inside the lower circle, outside the upper one, clipped at the cheeks.
    grin = np.maximum(sd_circle(theta, phi, 0.0, 0.22, 0.56), -sd_circle(theta, phi, 0.04, 0.43, 0.60))
    grin = np.maximum(grin, np.abs(theta) - 0.60)
    # Two chunky, rounded teeth hanging from the upper lip (rind left uncarved). Small notches read
    # as missing pixels at gameplay distance (first pass, rejected).
    # Each tooth is anchored 0.04 above the lip arc so it reads as hanging from it.
    for cx, w, drop in ((-0.17, 0.09, 0.13), (0.21, 0.08, 0.12)):
        lip = 0.43 - math.sqrt(0.60**2 - (cx - 0.04) ** 2)
        top, bottom = lip + 0.04, lip - drop
        tooth = sd_box(theta, phi, cx, (top + bottom) / 2, w - 0.02, (top - bottom) / 2 - 0.02) - 0.02
        grin = np.maximum(grin, -tooth)
    return np.minimum(np.minimum(eye_l, eye_r), grin)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------------------------------------
# Body shape: one function used by the mesh and the texture so ribs and face line up exactly.
# ------------------------------------------------------------------------------------------------


def lobe(theta, t):
    """1 at a lobe centre, 0 in a groove. `t` is the height (0 bottom, 1 top) for the twist."""
    th = theta + TWIST * (t - 0.5)
    return np.abs(np.cos(LOBES * th / 2.0)) ** 0.55


def body_point(theta, phi):
    t = (phi + math.pi / 2) / math.pi
    c, s = math.cos(phi), math.sin(phi)
    horiz = R * math.copysign(abs(c) ** 0.78, c)
    vert = RZ * math.copysign(abs(s) ** 0.95, s)
    # Ribs (deeper toward the equator where the lobes swell) and a slight crooked bulge.
    radius = horiz * (1 - GROOVE * (1 - float(lobe(theta, t))))
    radius *= 1 + 0.04 * math.cos(theta - 2.2) * c
    # Dimples where the stem and the base sit.
    top = math.exp(-(((math.pi / 2) - phi) / 0.32) ** 2)
    bottom = math.exp(-(((math.pi / 2) + phi) / 0.30) ** 2)
    vert -= 0.22 * top - 0.12 * bottom
    x = math.sin(theta) * radius + LEAN * t * t
    y = -math.cos(theta) * radius
    p = Vector((x, y, vert))
    # The carved face: push openings inward along the radial direction.
    if CARVE_DEPTH > 0 and abs(theta) < 1.1 and -0.7 < phi < 0.9:
        d = float(face_sdf(theta, phi))
        k = float(smoothstep(0.07, -0.09, d))
        if k > 0:
            radial = Vector((p.x, p.y, p.z * 0.35)).normalized()
            p -= radial * CARVE_DEPTH * k
    return p


def build_body(bm):
    """A latitude/longitude grid with shared seam vertices (manifold); UVs are per loop."""
    rows = []
    params = {}
    for j in range(1, RINGS):
        phi = -math.pi / 2 + math.pi * j / RINGS
        ring = []
        for i in range(COLUMNS):
            theta = -math.pi + 2 * math.pi * i / COLUMNS
            v = bm.verts.new(body_point(theta, phi))
            params[v] = (theta, phi)
            ring.append(v)
        rows.append(ring)
    south = bm.verts.new(Vector((0.0, 0.0, body_point(0.0, -math.pi / 2).z)))
    north = bm.verts.new(Vector((LEAN, 0.0, body_point(0.0, math.pi / 2).z)))
    params[south] = (None, -math.pi / 2)
    params[north] = (None, math.pi / 2)
    faces = []
    for a, b in zip(rows, rows[1:]):
        for i in range(COLUMNS):
            n = (i + 1) % COLUMNS
            faces.append(bm.faces.new((a[i], a[n], b[n], b[i])))
    for i in range(COLUMNS):
        n = (i + 1) % COLUMNS
        faces.append(bm.faces.new((south, rows[0][n], rows[0][i])))
        faces.append(bm.faces.new((north, rows[-1][i], rows[-1][n])))
    return faces, params


# The body strip is padded by one column so the seam column keeps its own texels: body u runs
# over [0, 1 + 1/COLUMNS] of a turn and the painter uses the same mapping.
U_SPAN = 1.0 + 1.0 / COLUMNS
# Texel warps: the front (the face) gets ~1.6x the horizontal texels and the equator band ~1.5x
# the vertical ones; the back and the tiny polar caps get fewer. Both are monotonic and keep the
# ends fixed (u(-pi) = 0, u(pi) = 1; v(-pi/2) = 0, v(pi/2) = 1).
U_WARP = 0.6
V_WARP = 0.5


def u_of(theta):
    return ((theta + math.pi) + U_WARP * math.sin(theta)) / (2 * math.pi)


def v_of(phi):
    return ((phi + math.pi / 2) + V_WARP * math.sin(2 * phi) / 2) / math.pi


def theta_of_u(u):
    """Inverse of u_of over [-pi, pi + one column] (the padded seam), for the painter."""
    table = np.linspace(-math.pi, math.pi + 2 * math.pi / COLUMNS, 8192)
    return np.interp(u, (table + math.pi + U_WARP * np.sin(table)) / (2 * math.pi), table)


def phi_of_v(v):
    table = np.linspace(-math.pi / 2, math.pi / 2, 4096)
    return np.interp(v, ((table + math.pi / 2) + V_WARP * np.sin(2 * table) / 2) / math.pi, table)


def body_uv(face, params):
    thetas = [params[l.vert][0] for l in face.loops]
    known = [t for t in thetas if t is not None]
    if max(known) - min(known) > math.pi:  # straddles the back seam: continue past +pi
        thetas = [None if t is None else (t + 2 * math.pi if t < 0 else t) for t in thetas]
        known = [t for t in thetas if t is not None]
    centre = sum(known) / len(known)
    out = []
    for l, theta in zip(face.loops, thetas):
        phi = params[l.vert][1]
        theta = centre if theta is None else theta
        u = u_of(theta) / U_SPAN
        v = v_of(phi)
        out.append((u * BODY_U, v))
    return out


def add_part(bm, part, box, smooth=True):
    """Merges a temporary bmesh, UV'd into a swatch `box` by height (painted gradient)."""
    mesh = bpy.data.meshes.new("_tmp")
    part.to_mesh(mesh)
    part.free()
    zs = [v.co.z for v in mesh.vertices]
    z0, z1 = min(zs), max(zs)
    h = max(z1 - z0, 1e-6)
    before = set(bm.faces)
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    new = [f for f in bm.faces if f not in before]
    return new, (box, z0, h, smooth)


def stem_parts(bm):
    top_z = body_point(0.0, math.pi / 2).z
    base = Vector((LEAN, 0.0, top_z - 0.08))
    # The Curl: a stout stem that rises, leans back and rolls over into a spiral.
    pts = K.curl_points(stem=0.62, radius=0.26, turns=1.05, n=20)
    rot = Matrix.Rotation(math.radians(-18), 4, "Y") @ Matrix.Rotation(math.radians(25), 4, "Z")
    pts = [base + (rot @ p) for p in pts]
    radii = [0.18 * (1 - 0.6 * i / (len(pts) - 1)) for i in range(len(pts))]
    stem = K.tube(pts, radii, sides=8)
    faces_stem, stem_map = add_part(bm, stem, STEM_BOX)
    # A leaf lying on the top, and a thin tendril curling off it.
    leaf = K.blob(0.34, subdivisions=2, squash=(1.35, 0.85, 0.16), wobble=0.1, seed=3)
    bmesh.ops.transform(
        leaf,
        matrix=Matrix.Translation(base + Vector((0.30, -0.22, -0.03)))
        @ Matrix.Rotation(math.radians(-35), 4, "Z")
        @ Matrix.Rotation(math.radians(12), 4, "X"),
        verts=leaf.verts,
    )
    faces_leaf, leaf_map = add_part(bm, leaf, LEAF_BOX)
    t_pts = K.curl_points(stem=0.22, radius=0.2, turns=1.4, n=18)
    t_rot = Matrix.Rotation(math.radians(70), 4, "Y") @ Matrix.Rotation(math.radians(-60), 4, "Z")
    t_pts = [base + Vector((-0.12, 0.05, 0.05)) + (t_rot @ p) for p in t_pts]
    tendril = K.tube(t_pts, [0.035 * (1 - 0.5 * i / (len(t_pts) - 1)) for i in range(len(t_pts))], sides=5)
    faces_tendril, tendril_map = add_part(bm, tendril, LEAF_BOX)
    return [(faces_stem, stem_map), (faces_leaf, leaf_map), (faces_tendril, tendril_map)]


# ------------------------------------------------------------------------------------------------
# Texture: painted gradients, baked rib shading, the carved face glowing from inside.
# ------------------------------------------------------------------------------------------------


def paint():
    color = np.zeros((TEX, TEX, 3), np.float32)
    rough = np.full((TEX, TEX), 0.5, np.float32)
    emit = np.zeros((TEX, TEX, 3), np.float32)
    vs = (np.arange(TEX) + 0.5) / TEX  # rows: v (Blender images start at the bottom)
    us = (np.arange(TEX) + 0.5) / TEX
    U, V = np.meshgrid(us, vs)
    rng = np.random.default_rng(11)

    # Body strip.
    body = U < BODY_U + 0.004
    theta = theta_of_u(np.clip(U / BODY_U, 0, 1) * U_SPAN)
    phi = phi_of_v(V)
    height = (phi + np.pi / 2) / np.pi  # the mesh's height parameter (V is warped)
    lob = lobe(theta, height)
    low, mid, high = srgb_to_linear((190, 64, 10)), srgb_to_linear((255, 132, 18)), srgb_to_linear((255, 184, 64))
    t = np.clip(height, 0, 1)
    shade = np.where(t < 0.5, t / 0.5, 1.0)
    base = low * (1 - shade[..., None]) + mid * shade[..., None]
    top = np.clip((t - 0.55) / 0.45, 0, 1) ** 1.4
    base = base * (1 - top[..., None]) + high * top[..., None]
    # Baked shading: grooves dark, lobe crowns lighter; dimples (poles) darker.
    groove_ao = (1 - lob) ** 2.2
    crown = lob ** 6
    pole_ao = np.clip((np.abs(phi) - 1.05) / 0.5, 0, 1) ** 1.5
    k = 1 - 0.55 * groove_ao - 0.35 * pole_ao + 0.12 * crown
    # Brush drags along the ribs (vertical), never pixel noise.
    phase = rng.uniform(0, 6.28, 3)
    streak = 0.04 * np.sin(theta * 31 + phase[0]) * np.sin(height * 5 + phase[1]) + 0.025 * np.sin(theta * 57 + height * 3 + phase[2])
    body_col = np.clip(base * (k + streak)[..., None], 0, 1)
    # The face: carved openings glow; a band of pale flesh rims each cut.
    d = face_sdf(theta, phi)
    front = np.abs(theta) < 1.2
    opening = np.where(front, smoothstep(0.004, -0.004, d), 0.0)
    flesh = np.where(front, smoothstep(0.03, 0.006, d) * (1 - opening), 0.0)
    glow_col = srgb_to_linear((255, 214, 120))
    deep_col = srgb_to_linear((255, 150, 40))
    inner = np.clip(-d / 0.06, 0, 1)[..., None]
    open_col = glow_col * (1 - inner) + deep_col * inner
    flesh_col = srgb_to_linear((242, 186, 96))
    body_col = body_col * (1 - flesh[..., None]) + flesh_col * flesh[..., None]
    body_col = body_col * (1 - opening[..., None]) + open_col * opening[..., None]
    color = np.where(body[..., None], body_col, color)
    rough = np.where(body, 0.5 + 0.05 * groove_ao - 0.04 * crown + 0.2 * opening, rough)
    # Emissive: the whole objective glows a little (it owns glowing pumpkin orange); the carved
    # openings glow fully and the flesh rims catch the candle.
    glow = srgb_to_linear((255, 150, 50))
    e = 0.16 * glow * (0.6 + 0.4 * lob)[..., None] + opening[..., None] * open_col * 1.0 + flesh[..., None] * flesh_col * 0.35
    emit = np.where(body[..., None], e, emit)

    def strip(box, low_rgb, high_rgb, r):
        u0, v0, u1, v1 = box
        mask = (U >= u0 - 0.01) & (U <= u1 + 0.01) & (V >= v0 - 0.01) & (V <= v1 + 0.01)
        tt = np.clip((V - v0) / (v1 - v0), 0, 1) ** 0.85
        lo, hi = srgb_to_linear(low_rgb), srgb_to_linear(high_rgb)
        col = lo * (1 - tt[..., None]) + hi * tt[..., None]
        col = col * (1 + 0.05 * np.sin(U * 90 + V * 7))[..., None]
        return mask, np.clip(col, 0, 1), r

    for box, lo, hi, r in ((STEM_BOX, (64, 58, 30), (140, 120, 62), 0.62), (LEAF_BOX, (30, 78, 62), (92, 142, 96), 0.55)):
        mask, col, rr = strip(box, lo, hi, r)
        color = np.where(mask[..., None], col, color)
        rough = np.where(mask, rr, rough)
    return color, rough, emit


def save_image(name, rgb, srgb):
    os.makedirs(TEX_DIR, exist_ok=True)
    img = bpy.data.images.new(name, TEX, TEX, alpha=False)
    px = np.ones((TEX, TEX, 4), np.float32)
    data = rgb if rgb.ndim == 3 else np.repeat(rgb[..., None], 3, axis=2)
    if srgb:
        data = np.where(data <= 0.0031308, data * 12.92, 1.055 * np.power(np.clip(data, 0, None), 1 / 2.4) - 0.055)
    px[..., :3] = np.clip(data, 0, 1)
    img.pixels = px.ravel()
    path = os.path.join(TEX_DIR, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.filepath = path
    img.source = "FILE"
    img.reload()
    if not srgb:
        img.colorspace_settings.name = "Non-Color"
    return img


def material(color_img, rough_img, emit_img):
    mat = bpy.data.materials.new("M_" + NAME)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    for img, socket in ((color_img, "Base Color"), (rough_img, "Roughness"), (emit_img, "Emission Color")):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        nt.links.new(node.outputs["Color"], bsdf.inputs[socket])
    bsdf.inputs["Emission Strength"].default_value = 1.4
    return mat


# ------------------------------------------------------------------------------------------------
# Build, validate, export, render
# ------------------------------------------------------------------------------------------------


def build(mat):
    bm = bmesh.new()
    body_faces, params = build_body(bm)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in body_faces:
        for loop, (u, v) in zip(f.loops, body_uv(f, params)):
            loop[uv].uv = (min(max(u, 0.0), BODY_U), min(max(v, 0.0), 1.0))
        f.smooth = True
    for faces, (box, z0, h, smooth) in stem_parts(bm):
        u0, v0, u1, v1 = box
        for f in faces:
            f.smooth = smooth
            for loop in f.loops:
                co = loop.vert.co
                vv = min(max((co.z - z0) / h, 0.0), 1.0)
                uu = 0.5 + 0.4 * math.sin(co.x * 3.1 + co.y * 2.3)
                loop[uv].uv = (u0 + uu * (u1 - u0), v0 + vv * (v1 - v0))
    # Rest on the ground with the ball: the lowest point sits just above the ball's bottom (-1.25).
    lowest = min(v.co.z for v in bm.verts)
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, REST_Z - lowest))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(NAME)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(NAME, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def validate(obj):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    nonmanifold = sum(1 for e in bm.edges if not e.is_manifold)
    bm.free()
    islands, open_count = validate_skin.inward_islands(mesh)
    exposed = [i for i in islands if i["kind"] != "enclosed"]
    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    uv_ok = all(0 <= d.uv.x <= 1 and 0 <= d.uv.y <= 1 for d in mesh.uv_layers[0].data)
    horizontal = max(math.hypot(v.co.x, v.co.y) for v in mesh.vertices)
    problems = []
    if tris > BUDGET:
        problems.append(f"{tris} tris over the {BUDGET} budget")
    if exposed:
        problems.append(f"{len(exposed)} exposed inward-facing islands")
    if not uv_ok:
        problems.append("UVs outside 0..1")
    if len(mesh.materials) != 1:
        problems.append(f"{len(mesh.materials)} materials")
    if horizontal > 1.5:
        problems.append(f"body radius {horizontal:.2f} over the 1.5 carry clearance")
    if min(zs) < -1.25:
        problems.append(f"bottom {min(zs):.2f} below the ball (-1.25): it would sink into the ground")
    bbox_centre = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (min(zs) + max(zs)) / 2)
    return {
        "name": NAME,
        "status": "modeled",
        "triangles": tris,
        "budget": BUDGET,
        "materials": len(mesh.materials),
        "nonManifoldEdges": nonmanifold,
        "inwardIslands": len(islands),
        "exposedInwardIslands": len(exposed),
        "openIslands": open_count,
        # Roblox axes: X, Y = height, Z (front = -Z after export)
        "sizeStuds": [round(max(xs) - min(xs), 2), round(max(zs) - min(zs), 2), round(max(ys) - min(ys), 2)],
        "bodyRadius": round(horizontal, 3),
        "bottomBelowCentre": round(-min(zs), 3),
        # The body centre (= the gameplay ball centre) relative to the MeshPart's bounding-box
        # centre, in Roblox axes: the importer maps Blender (x, y, z) to Roblox (-x, z, y)
        # (kit2_common.roblox_local). Weld: mesh.CFrame = ball.CFrame * CFrame.new(-offset).
        "bodyCentreFromBoundsCentre": [
            round(bbox_centre[0], 3),
            round(-bbox_centre[2], 3),
            round(-bbox_centre[1], 3),
        ],
        "collision": "none: CanCollide, CanQuery and CanTouch off; the invisible physics ball is the gameplay body",
        "export": os.path.relpath(os.path.join(EXPORT_DIR, NAME + ".fbx"), REPO).replace("\\", "/"),
        "problems": problems,
        "result": "PASS" if not problems else "FAIL",
    }


def export_fbx(obj):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(EXPORT_DIR, NAME + ".fbx"),
        use_selection=True,
        object_types={"MESH"},
        global_scale=0.01,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        axis_forward="-Z",
        axis_up="Y",
        use_mesh_modifiers=False,
        mesh_smooth_type="FACE",
        bake_anim=False,
        path_mode="COPY",
        embed_textures=True,
    )


def render_set(obj):
    K.RENDER_DIR = RENDER_DIR
    K.setup_render_scene()
    obj.location = (0, 0, 1.25)  # resting on the ground like the ball
    inner = K.warm_light((0, 0, 1.25), energy=60, radius=0.4)
    inner.data.color = (1.0, 0.7, 0.35)
    K.render("hero_pumpkin_front", (1.6, -6.5, 2.4), (0, 0, 1.3), lens=50)
    K.render("hero_pumpkin_three_quarter", (4.8, -4.6, 3.4), (0, 0, 1.2), lens=50)
    K.render("hero_pumpkin_gameplay", (0, -26, 13), (0, 0, 1.2), lens=35)
    K.render("hero_pumpkin_top", (0.8, -3.4, 4.6), (0.1, 0, 2.3), lens=50)
    obj.location = (0, 0, 0)


def main():
    if not bpy.app.background:
        raise SystemExit("build_hero_pumpkin.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    color, rough, emit = paint()
    mat = material(
        save_image(NAME + "_Color", color, True),
        save_image(NAME + "_Roughness", rough, False),
        save_image(NAME + "_Emissive", emit, True),
    )
    obj = build(mat)
    entry = validate(obj)
    export_fbx(obj)
    print(f"HERO {entry['result']} {NAME}: {entry['triangles']} tris, {entry['sizeStuds']} studs {entry['problems']}")
    render_set(obj)
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(
            {
                "asset": NAME,
                "role": "Keep the Pumpkin objective visual (welded to the invisible physics ball)",
                "source": os.path.relpath(BLEND, REPO).replace("\\", "/"),
                "builder": "tools/blender/objective/build_hero_pumpkin.py",
                "material": {
                    "name": "M_" + NAME,
                    "size": TEX,
                    "color": f"art/textures/objective/{NAME}_Color.png",
                    "roughness": f"art/textures/objective/{NAME}_Roughness.png",
                    "emissive": f"art/textures/objective/{NAME}_Emissive.png",
                },
                "imported": False,
                "validation": entry,
            },
            fh,
            indent=2,
        )
        fh.write("\n")
    print(f"HERO DONE {entry['result']}")


if __name__ == "__main__":
    main()
