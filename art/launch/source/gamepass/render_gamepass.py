"""SPOOKSIDE Game Pass icon art: the four hero props, modelled procedurally and rendered
transparent at 1024 (Cycles CPU). Run ONLY in a background Blender:

  "C:\\Program Files\\Blender Foundation\\Blender 5.2\\blender.exe" -b --factory-startup \\
      --python art/launch/source/gamepass/render_gamepass.py -- [night_patron wardrobe_plus emote_wheel_plus showcase_plus] [--preview]

Nothing is read from or saved to any .blend; each prop is built in an empty scene. The geometry is
simple, chunky and slightly crooked (bevels, leans), lit by the same candle / moon / teal rig as the
monetization lane. Materials are a small local palette in the plum / teal / brass / cream / candle
family (these are 2D marketing renders, not game assets). Output: renders/<key>.png.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "renders")
ARGS = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
PREVIEW = "--preview" in ARGS
KEYS = [a for a in ARGS if not a.startswith("--")] or ["night_patron", "wardrobe_plus", "emote_wheel_plus", "showcase_plus"]

CANDLE = (1.0, 0.72, 0.40)
MOON = (0.62, 0.72, 1.0)
TEAL = (0.45, 0.85, 0.85)

# local palette (sRGB-ish, converted on use)
P = {
    "brass": (0.86, 0.62, 0.24),
    "brass_dark": (0.62, 0.40, 0.14),
    "iron": (0.40, 0.46, 0.60),
    "cream": (0.93, 0.87, 0.74),
    "paper": (0.92, 0.84, 0.66),
    "plum_wax": (0.56, 0.17, 0.46),
    "teal": (0.18, 0.66, 0.62),
    "teal_dark": (0.08, 0.30, 0.34),
    "wood_a": (0.50, 0.30, 0.28),
    "wood_b": (0.42, 0.24, 0.25),
    "plum_back": (0.20, 0.12, 0.30),
    "pumpkin": (0.95, 0.46, 0.10),
    "ink": (0.08, 0.06, 0.12),
    "flame": (1.0, 0.78, 0.30),
}


def lin(c):
    return tuple(max(0.0, x) ** 2.2 for x in c)


# --------------------------------------------------------------------------- scene / materials


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24 if PREVIEW else 96
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.render.resolution_x = 1024
    sc.render.resolution_y = 1024
    sc.render.resolution_percentage = 40 if PREVIEW else 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = -0.1
    w = bpy.data.worlds.new("GP_World")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (*lin((0.22, 0.17, 0.32)), 1.0)
    bg.inputs[1].default_value = 0.6


_mats = {}


def _principled(m):
    return next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def mat(name, rgb, metal=0.0, rough=0.5, emit=0.0, alpha=1.0):
    key = (name, rgb, metal, rough, emit, alpha)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = _principled(m)
    b.inputs["Base Color"].default_value = (*lin(rgb), 1.0)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Alpha"].default_value = alpha
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*lin(rgb), 1.0)
        b.inputs["Emission Strength"].default_value = emit
    _mats[key] = m
    return m


def wood(name, a, b, scale=3.0, rough=0.62):
    """Painted-looking wood: soft wave bands between two browns."""
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = _principled(m)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (scale, scale * 0.12, scale * 0.12)
    wv = nt.nodes.new("ShaderNodeTexWave")
    wv.wave_type = "BANDS"
    wv.inputs["Scale"].default_value = 1.0
    wv.inputs["Distortion"].default_value = 3.0
    wv.inputs["Detail"].default_value = 3.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.30
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[0].color = (*lin(a), 1)
    ramp.color_ramp.elements[1].color = (*lin(b), 1)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], wv.inputs["Vector"])
    nt.links.new(wv.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    _mats[name] = m
    return m


def M_brass():
    return mat("brass", P["brass"], metal=0.9, rough=0.32)


def M_iron():
    return mat("iron", P["iron"], metal=0.7, rough=0.34)


def M_cream():
    return mat("cream", P["cream"], rough=0.7)


def M_paper():
    return mat("paper", P["paper"], rough=0.85)


def M_wood():
    return wood("wood", P["wood_a"], P["wood_b"])


# --------------------------------------------------------------------------- mesh helpers


def link(o):
    bpy.context.scene.collection.objects.link(o)
    return o


def finish(name, bm, m, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, smooth=True, scale=(1, 1, 1)):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    link(o)
    o.data.materials.append(m)
    o.location = loc
    o.rotation_euler = rot
    o.scale = scale
    if parent is not None:
        o.parent = parent
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    if bevel > 0:
        md = o.modifiers.new("bev", "BEVEL")
        md.width = bevel
        md.segments = 2
        md.limit_method = "ANGLE"
        md.angle_limit = math.radians(35)
    return o


def empty(name, parent=None, loc=(0, 0, 0), rot=(0, 0, 0)):
    e = bpy.data.objects.new(name, None)
    link(e)
    e.location = loc
    e.rotation_euler = rot
    if parent is not None:
        e.parent = parent
    return e


def box(name, size, m, parent, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.02):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    # flat shading + bevel normals read as crisp painted edges
    return finish(name, bm, m, parent, loc, rot, bevel, smooth=False)


def cyl(name, r, h, m, parent, loc=(0, 0, 0), rot=(0, 0, 0), seg=28, r2=None, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
    return finish(name, bm, m, parent, loc, rot, bevel, smooth=bevel == 0.0)


def sphere(name, r, m, parent, loc=(0, 0, 0), scale=(1, 1, 1), seg=24):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r)
    return finish(name, bm, m, parent, loc, (0, 0, 0), 0.0, smooth=True, scale=scale)


def torus(name, R, r, m, parent, loc=(0, 0, 0), rot=(0, 0, 0), seg=40, rseg=12, scale=(1, 1, 1)):
    """Ring in the XY plane (rotate by 90 deg about X to stand it up facing the camera)."""
    bm = bmesh.new()
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        ring = []
        for j in range(rseg):
            b = 2 * math.pi * j / rseg
            rr = R + r * math.cos(b)
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), r * math.sin(b))))
        rings.append(ring)
    for i in range(seg):
        for j in range(rseg):
            a, b = rings[i], rings[(i + 1) % seg]
            bm.faces.new((a[j], a[(j + 1) % rseg], b[(j + 1) % rseg], b[j]))
    return finish(name, bm, m, parent, loc, rot, 0.0, smooth=True, scale=scale)


def poly(name, pts, depth, m, parent, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.02, smooth=False):
    """Extrude a 2D outline given in (x, z) along Y (thickness `depth`, centred on y = 0)."""
    bm = bmesh.new()
    y0, y1 = -depth / 2, depth / 2
    front = [bm.verts.new((x, y0, z)) for x, z in pts]
    back = [bm.verts.new((x, y1, z)) for x, z in pts]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return finish(name, bm, m, parent, loc, rot, bevel, smooth=smooth)


def crescent_pts(R, r, d, n=40):
    """Crescent outline: circle R minus circle r centred d to the +x side (bite faces +x)."""
    x0 = (d * d + R * R - r * r) / (2 * d)
    th0 = math.acos(x0 / R)
    y = R * math.sin(th0)
    pu = math.atan2(y, x0 - d)
    pts = []
    for i in range(n + 1):
        t = th0 + (2 * math.pi - 2 * th0) * i / n
        pts.append((R * math.cos(t), R * math.sin(t)))
    for i in range(1, n):
        t = (2 * math.pi - pu) - (2 * math.pi - 2 * pu) * i / n
        pts.append((d + r * math.cos(t), r * math.sin(t)))
    return pts


def star_pts(R, r, k=4, rot=0.0):
    pts = []
    for i in range(2 * k):
        a = math.pi * i / k + rot
        rr = R if i % 2 == 0 else r
        pts.append((rr * math.cos(a), rr * math.sin(a)))
    return pts


def mirror_x(pts):
    return [(-x, z) for x, z in reversed(pts)]


# --------------------------------------------------------------------------- the key (shared)


def key(name, parent, length, bow, shaft_mat, bow_mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """A key in the XZ plane, bow at the top (z >= 0), shaft hanging down -Z, bit toward +X."""
    g = empty(name, parent, loc, rot)
    s = scale
    if bow == "crescent":
        # crescent moon bow: the bite faces up and out, the belly meets the shaft
        pts = [(-z * s, x * s) for x, z in crescent_pts(0.56, 0.47, 0.30)]  # bite turned to face up
        poly(name + "_bow", [(x, z + 0.50 * s) for x, z in pts], 0.16 * s, bow_mat, g, bevel=0.03 * s)
        # a small brass star riding in the hollow of the moon
        poly(name + "_star", [(x * s, z * s + 0.78 * s) for x, z in star_pts(0.15, 0.055, 4, 0.0)], 0.07 * s, mat("star", P["flame"], metal=0.5, rough=0.4, emit=2.2), g, bevel=0.012 * s)
        bow_bottom = 0.0
    elif bow == "ring":
        torus(name + "_bow", 0.26 * s, 0.075 * s, bow_mat, g, loc=(0, 0, 0.30 * s), rot=(math.pi / 2, 0, 0))
        poly(name + "_cross", [(-0.04 * s, 0.30 * s - 0.2 * s), (0.04 * s, 0.30 * s - 0.2 * s), (0.04 * s, 0.30 * s + 0.2 * s), (-0.04 * s, 0.30 * s + 0.2 * s)], 0.07 * s, bow_mat, g, bevel=0.01 * s)
        poly(name + "_cross2", [(-0.2 * s, 0.30 * s - 0.04 * s), (0.2 * s, 0.30 * s - 0.04 * s), (0.2 * s, 0.30 * s + 0.04 * s), (-0.2 * s, 0.30 * s + 0.04 * s)], 0.07 * s, bow_mat, g, bevel=0.01 * s)
    elif bow == "clover":
        for i, a in enumerate((90, 210, 330)):
            ax = math.radians(a)
            cyl(name + f"_lobe{i}", 0.16 * s, 0.09 * s, bow_mat, g, loc=(0.17 * s * math.cos(ax), 0, 0.30 * s + 0.17 * s * math.sin(ax)), rot=(math.pi / 2, 0, 0), bevel=0.02 * s, seg=24)
        cyl(name + "_hub", 0.13 * s, 0.09 * s, bow_mat, g, loc=(0, 0, 0.30 * s), rot=(math.pi / 2, 0, 0), bevel=0.02 * s)
        cyl(name + "_gem", 0.055 * s, 0.12 * s, mat("gem", P["teal"], rough=0.2, emit=0.4), g, loc=(0, 0, 0.30 * s), rot=(math.pi / 2, 0, 0))
    elif bow == "diamond":
        poly(name + "_bow", [(0, 0.04 * s), (0.27 * s, 0.30 * s), (0, 0.58 * s), (-0.27 * s, 0.30 * s)], 0.10 * s, bow_mat, g, bevel=0.02 * s)
        poly(name + "_inner", [(0, 0.17 * s), (0.12 * s, 0.30 * s), (0, 0.43 * s), (-0.12 * s, 0.30 * s)], 0.14 * s, mat("diamond_in", P["plum_back"], rough=0.5), g, bevel=0.01 * s)
    # shaft with brass collars
    L = length * s
    cyl(name + "_shaft", 0.075 * s, L, shaft_mat, g, loc=(0, 0, -L / 2 + 0.02 * s), seg=20)
    for k, f in enumerate((0.06, 0.34)):
        cyl(name + f"_collar{k}", 0.105 * s, 0.075 * s, bow_mat, g, loc=(0, 0, -L * f), bevel=0.012 * s, seg=20)
    # bit: crenellated, to the +x side near the tip
    bz = -L + 0.02 * s
    teeth = [
        (0.0, bz + 0.0),
        (0.38 * s, bz + 0.0),
        (0.38 * s, bz + 0.12 * s),
        (0.28 * s, bz + 0.12 * s),
        (0.28 * s, bz + 0.20 * s),
        (0.38 * s, bz + 0.20 * s),
        (0.38 * s, bz + 0.34 * s),
        (0.0, bz + 0.34 * s),
    ]
    poly(name + "_bit", teeth, 0.12 * s, shaft_mat, g, bevel=0.015 * s)
    cyl(name + "_tip", 0.06 * s, 0.05 * s, bow_mat, g, loc=(0, 0, bz), seg=20)
    return g


# --------------------------------------------------------------------------- the four props


def night_patron():
    root = empty("root")
    g = key("patron", root, 2.0, "crescent", M_iron(), M_brass(), scale=1.0)
    g.rotation_euler = (0, math.radians(-38), 0)
    # ribbon tied around the shaft, two swallow tails, and a wax seal hanging on it
    rib = empty("ribbon", g, loc=(0, 0.0, -0.62), rot=(0, math.radians(6), 0))
    teal = mat("ribbon", P["teal"], rough=0.6)
    poly("tail_a", [(-0.12, 0.0), (0.12, 0.0), (0.16, -0.78), (0.0, -0.64), (-0.14, -0.84)], 0.04, teal, rib, loc=(-0.20, -0.10, 0.02), rot=(0, math.radians(20), 0), bevel=0.01)
    poly("tail_b", [(-0.12, 0.0), (0.12, 0.0), (0.14, -0.66), (0.0, -0.52), (-0.16, -0.70)], 0.04, mat("ribbon2", P["teal_dark"], rough=0.6), rib, loc=(0.22, -0.12, 0.02), rot=(0, math.radians(-22), 0), bevel=0.01)
    cyl("knot", 0.16, 0.2, teal, rib, loc=(0, 0.0, 0.0), rot=(math.pi / 2, 0, 0), bevel=0.03)
    seal = empty("seal", rib, loc=(0.02, -0.22, -0.40), rot=(0, math.radians(8), 0))
    seal.scale = (1.0, 1.0, 1.0)
    wax = mat("wax", P["plum_wax"], rough=0.35)
    bm = bmesh.new()
    # lumpy wax puddle: a disc with a wobbly rim
    n = 22
    top, bot = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        rr = 0.30 * (1 + 0.07 * math.sin(3 * a + 1.0) + 0.045 * math.sin(7 * a))
        top.append(bm.verts.new((rr * math.cos(a), -0.05, rr * math.sin(a) * 1.0)))
        bot.append(bm.verts.new((rr * 0.92 * math.cos(a), 0.05, rr * 0.92 * math.sin(a))))
    bm.faces.new(list(reversed(top)))
    bm.faces.new(bot)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((top[i], top[j], bot[j], bot[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    finish("wax", bm, wax, seal, bevel=0.035, smooth=True)
    torus("wax_ring", 0.19, 0.022, mat("wax_ring", (0.78, 0.30, 0.62), rough=0.4), seal, loc=(0, -0.075, 0), rot=(math.pi / 2, 0, 0))
    poly("wax_moon", [(x, z) for x, z in crescent_pts(0.12, 0.095, 0.06)], 0.03, mat("wax_moon", (0.82, 0.36, 0.66), rough=0.4), seal, loc=(-0.01, -0.09, 0), bevel=0.006)
    return root, (0.5, -1.0, 0.35)


def wardrobe_plus():
    root = empty("root")
    brass = M_brass()
    iron = M_iron()
    # the big ring of keys: an iron-and-brass split ring
    ring = torus("ring", 0.64, 0.075, brass, root, loc=(0, 0, 0.95), rot=(math.pi / 2, 0, 0), seg=56)
    torus("ring_in", 0.64, 0.045, iron, root, loc=(0.0, -0.05, 0.95), rot=(math.pi / 2, 0, 0), seg=56, rseg=8)
    specs = [(-40, "clover", iron, brass, 1.05, -0.12), (2, "ring", brass, iron, 1.20, 0.0), (40, "diamond", iron, brass, 1.0, 0.12)]
    for i, (ang, bow, sm, bm_, ln, dy) in enumerate(specs):
        a = math.radians(ang)
        # bow centre sits on the ring's lower arc, key hangs along the fan direction
        px = math.sin(a) * 0.64
        pz = 0.95 - math.cos(a) * 0.64
        g = key(f"wk{i}", root, 1.7 * ln, bow, sm, bm_, loc=(px + 0.30 * 0.98 * math.sin(a), dy, pz - 0.30 * 0.98 * math.cos(a)), rot=(0, -a, 0), scale=0.98)
    # paper coat-check ticket on a string from the ring
    tag = empty("ticket", root, loc=(0.82, -0.30, -0.78), rot=(0, math.radians(-14), math.radians(10)))
    pts = []
    W, H = 0.50, 0.66
    pts += [(-W, -H), (-0.10, -H), (0.0, -H + 0.09), (0.10, -H), (W, -H)]
    pts += [(W, -0.12), (W - 0.1, -0.05), (W, 0.02)]  # right notch
    pts += [(W, H - 0.1), (0.0, H), (-W, H - 0.1)]
    pts += [(-W, 0.02), (-W + 0.1, -0.05), (-W, -0.12)]
    poly("ticket", pts, 0.05, M_paper(), tag, bevel=0.012)
    poly("band", [(-W, 0.30), (W, 0.30), (W, 0.46), (-W, 0.46)], 0.06, mat("tband", P["teal"], rough=0.6), tag, loc=(0, -0.003, 0), bevel=0.004)
    for k, z in enumerate((0.04, -0.12, -0.28)):
        poly(f"bar{k}", [(-0.30, z), (0.30 - 0.1 * k, z), (0.30 - 0.1 * k, z + 0.07), (-0.30, z + 0.07)], 0.065, mat("tbar", P["ink"], rough=0.8), tag, loc=(0, -0.004, 0), bevel=0.004)
    torus("eyelet", 0.08, 0.025, brass, tag, loc=(0, -0.035, H - 0.17), rot=(math.pi / 2, 0, 0))
    # string loop from ticket to ring
    torus("loop", 0.13, 0.018, mat("string", (0.84, 0.76, 0.58), rough=0.9), tag, loc=(0, 0.0, H - 0.05), rot=(math.pi / 2, 0, 0), scale=(1, 1, 1.5))
    # string from the loop up to the ring
    ex = 0.78 + 0.0
    cyl("string", 0.016, 0.8, mat("string2", (0.84, 0.76, 0.58), rough=0.9), root, loc=(0.78, -0.2, 0.15), rot=(0, math.radians(-12), 0), seg=8)
    return root, (0.15, -1.0, 0.2)


def emote_wheel_plus():
    root = empty("root")
    wd = M_wood()
    brass = M_brass()
    body = empty("body", root, rot=(0, 0, math.radians(-5)))
    BW, BD, BH = 1.7, 1.05, 0.75
    box("case", (BW, BD, BH), wd, body, loc=(0, 0, BH / 2 + 0.12), bevel=0.05)
    # recessed mechanism plate showing in the open top
    box("plate", (BW - 0.18, BD - 0.18, 0.04), mat("plate", P["plum_back"], rough=0.6), body, loc=(0, 0, BH + 0.13), bevel=0.01)
    # brass drum with pins + comb
    cyl("drum", 0.2, 1.2, brass, body, loc=(0, 0.02, BH + 0.30), rot=(0, math.pi / 2, 0), seg=28)
    for i in range(14):
        a = i * 2.4
        x = -0.5 + (i / 13) * 1.0
        cyl(f"pin{i}", 0.018, 0.09, mat("pin", P["cream"], metal=0.3, rough=0.4), body, loc=(x, 0.02 + 0.2 * math.cos(a) * 0.6 + 0.0, BH + 0.30 + 0.2 * math.sin(a) * 0.6 + 0.06), rot=(a, 0, 0), seg=8)
    box("comb", (1.2, 0.22, 0.05), brass, body, loc=(0, -0.28, BH + 0.20), bevel=0.01)
    for i in range(12):
        box(f"tooth{i}", (0.04, 0.12, 0.03), mat("tooth", P["brass_dark"], metal=0.8, rough=0.4), body, loc=(-0.55 + i * 0.1, -0.40, BH + 0.20), bevel=0.004)
    # warm light spilling out of the opened lid
    # front: inlaid teal panel with a brass moon and band
    box("inlay", (1.25, 0.04, 0.38), mat("inlay", P["teal_dark"], rough=0.5), body, loc=(0, -BD / 2 - 0.005, BH / 2 + 0.12), bevel=0.008)
    poly("inlay_moon", crescent_pts(0.14, 0.115, 0.07), 0.05, brass, body, loc=(0, -BD / 2 - 0.03, BH / 2 + 0.12), bevel=0.008)
    box("band", (BW + 0.03, 0.05, 0.07), brass, body, loc=(0, -BD / 2 - 0.01, 0.20), bevel=0.012)
    box("band2", (BW + 0.03, 0.05, 0.07), brass, body, loc=(0, -BD / 2 - 0.01, BH + 0.02), bevel=0.012)
    for sx in (-1, 1):
        for sy in (-1, 1):
            sphere("foot", 0.1, brass, body, loc=(sx * (BW / 2 - 0.12), sy * (BD / 2 - 0.12), 0.08), scale=(1, 1, 0.8))
    # open lid, hinged along the back top edge
    hinge = empty("hinge", body, loc=(0, BD / 2, BH + 0.13), rot=(math.radians(-62), 0, 0))
    box("lid", (BW + 0.06, BD + 0.04, 0.14), wd, hinge, loc=(0, -(BD + 0.04) / 2, 0.07), bevel=0.04)
    box("lid_in", (BW - 0.12, BD - 0.12, 0.03), mat("lidin", P["teal_dark"], rough=0.7), hinge, loc=(0, -(BD) / 2, 0.15), bevel=0.01)
    poly("lid_moon", crescent_pts(0.2, 0.165, 0.1), 0.04, brass, hinge, loc=(0, -BD / 2, 0.18), rot=(math.pi / 2, 0, 0), bevel=0.01)
    # crank on the right end: spindle, arm, knob
    cr = empty("crank", body, loc=(BW / 2 + 0.02, -0.05, 0.50), rot=(0, 0, 0))
    cyl("spindle", 0.055, 0.30, brass, cr, loc=(0.14, 0, 0), rot=(0, math.pi / 2, 0), seg=16)
    cyl("boss", 0.1, 0.07, brass, cr, loc=(0.02, 0, 0), rot=(0, math.pi / 2, 0), seg=20, bevel=0.01)
    arm = empty("arm", cr, loc=(0.29, 0, 0), rot=(math.radians(-48), 0, 0))
    box("armbar", (0.07, 0.12, 0.48), brass, arm, loc=(0, 0, -0.20), bevel=0.02)
    cyl("handle", 0.045, 0.30, mat("handle", P["plum_wax"], rough=0.4), arm, loc=(0.15, 0, -0.42), rot=(0, math.pi / 2, 0), seg=16)
    sphere("knob", 0.085, mat("knob", P["plum_wax"], rough=0.35), arm, loc=(0.30, 0, -0.42))
    # a rising note, warm
    nm = mat("note", P["flame"], metal=0.0, rough=0.5, emit=1.6)
    note = empty("note", root, loc=(-0.20, 0.0, 1.62), rot=(0, math.radians(-8), 0))
    sphere("nhead", 0.13, nm, note, loc=(0, 0, 0), scale=(1.25, 0.6, 0.9))
    box("nstem", (0.035, 0.05, 0.50), nm, note, loc=(0.145, 0, 0.26), bevel=0.008)
    poly("nflag", [(0.16, 0.50), (0.34, 0.34), (0.38, 0.18), (0.30, 0.28), (0.16, 0.33)], 0.05, nm, note, bevel=0.008)
    return root, (-0.45, -1.0, 0.55)


def showcase_plus():
    root = empty("root")
    wd = M_wood()
    brass = M_brass()
    W, D, H = 1.25, 0.58, 2.05
    z0 = 0.22
    cab = empty("cab", root, rot=(0, 0, math.radians(-2.5)))
    post = 0.09
    # back panel, sides, floor, top
    box("back", (W, 0.05, H), mat("back", P["plum_back"], rough=0.7), cab, loc=(0, D / 2 - 0.03, z0 + H / 2), bevel=0.01)
    for sx in (-1, 1):
        box("side", (post, D, H), wd, cab, loc=(sx * (W / 2 - post / 2), 0, z0 + H / 2), bevel=0.02)
    # shelves (floor + two + top)
    sh_z = [0.0, 0.66, 1.34, H - 0.07]
    for i, z in enumerate(sh_z):
        box(f"shelf{i}", (W, D - 0.04, 0.07), wd, cab, loc=(0, -0.01, z0 + z + 0.035), bevel=0.015)
    # plinth, feet
    box("plinth", (W + 0.16, D + 0.12, 0.2), wd, cab, loc=(0, 0, 0.12), bevel=0.04)
    for sx in (-1, 1):
        sphere("foot", 0.09, brass, cab, loc=(sx * (W / 2 + 0.0), -D / 2, 0.06), scale=(1, 1, 0.8))
    # crooked pediment (apex left of centre) + a brass crescent finial
    top = z0 + H
    box("cornice", (W + 0.14, D + 0.10, 0.1), wd, cab, loc=(0, 0, top + 0.05), bevel=0.03)
    poly("pediment", [(-W / 2 - 0.04, top + 0.10), (-0.14, top + 0.50), (W / 2 + 0.04, top + 0.10)], D + 0.04, wd, cab, bevel=0.025)
    poly("crest", crescent_pts(0.12, 0.095, 0.06), 0.06, brass, cab, loc=(-0.14, -D / 2 - 0.02, top + 0.22), rot=(0, 0, math.radians(110)), bevel=0.008)
    poly("finial", star_pts(0.1, 0.04, 4, 0.0), 0.05, mat("star2", P["flame"], metal=0.4, rough=0.4, emit=1.6), cab, loc=(-0.14, 0, top + 0.62), bevel=0.008)
    # glass door: left leaf closed, right leaf swung open
    glass = mat("glass", (0.60, 0.88, 0.90), rough=0.05, alpha=0.20)
    fz0, fz1 = z0 + 0.20, z0 + H - 0.10
    fh = fz1 - fz0
    lw = W / 2 - 0.02
    # left leaf (closed): frame + mullion + glass
    lx = -W / 4
    for nm_, sz, loc in [
        ("lt", (lw, 0.05, 0.07), (lx, -D / 2 - 0.02, fz1 - 0.035)),
        ("lb", (lw, 0.05, 0.07), (lx, -D / 2 - 0.02, fz0 + 0.035)),
        ("ll", (0.07, 0.05, fh), (lx - lw / 2 + 0.035, -D / 2 - 0.02, (fz0 + fz1) / 2)),
        ("lr", (0.07, 0.05, fh), (lx + lw / 2 - 0.035, -D / 2 - 0.02, (fz0 + fz1) / 2)),
        ("lm", (lw, 0.04, 0.045), (lx, -D / 2 - 0.02, (fz0 + fz1) / 2)),
    ]:
        box(nm_, sz, wd, cab, loc=loc, bevel=0.012)
    box("lglass", (lw - 0.04, 0.012, fh - 0.04), glass, cab, loc=(lx, -D / 2 - 0.02, (fz0 + fz1) / 2), bevel=0.0)
    sphere("knob", 0.045, brass, cab, loc=(-0.05, -D / 2 - 0.07, (fz0 + fz1) / 2))
    # right leaf, hinged at the right post, opened ~62 deg toward the viewer
    hg = empty("rhinge", cab, loc=(W / 2 - 0.03, -D / 2 - 0.02, 0), rot=(0, 0, math.radians(58)))
    rx = -lw / 2 - 0.0
    for nm_, sz, loc in [
        ("rt", (lw, 0.05, 0.07), (rx, 0, fz1 - 0.035)),
        ("rb", (lw, 0.05, 0.07), (rx, 0, fz0 + 0.035)),
        ("rl", (0.07, 0.05, fh), (rx - lw / 2 + 0.035, 0, (fz0 + fz1) / 2)),
        ("rr", (0.07, 0.05, fh), (rx + lw / 2 - 0.035, 0, (fz0 + fz1) / 2)),
        ("rm", (lw, 0.04, 0.045), (rx, 0, (fz0 + fz1) / 2)),
    ]:
        box(nm_, sz, wd, hg, loc=loc, bevel=0.012)
    box("rglass", (lw - 0.04, 0.012, fh - 0.04), glass, hg, loc=(rx, 0, (fz0 + fz1) / 2))
    for zz in (fz0 + 0.18, fz1 - 0.18):
        box("hinge", (0.05, 0.07, 0.12), brass, cab, loc=(W / 2 - 0.02, -D / 2 - 0.03, zz), bevel=0.01)
    # three tiny objects on the shelves, lined up in the open half
    ox = 0.24
    pumpkin = mat("pumpkin", P["pumpkin"], rough=0.45)
    sphere("pumpkin", 0.15, pumpkin, cab, loc=(ox, -0.04, z0 + 0.07 + 0.12), scale=(1.1, 1.0, 0.85))
    cyl("pstem", 0.035, 0.1, mat("stem", (0.30, 0.45, 0.20), rough=0.7), cab, loc=(ox + 0.01, -0.04, z0 + 0.07 + 0.285), rot=(0, math.radians(14), 0), seg=10)
    sh1 = z0 + sh_z[1] + 0.07
    bot = mat("bottle", P["teal"], rough=0.15, emit=0.5)
    sphere("bottle", 0.13, bot, cab, loc=(ox, -0.03, sh1 + 0.13), scale=(1, 1, 1))
    cyl("bneck", 0.05, 0.17, bot, cab, loc=(ox, -0.03, sh1 + 0.30), seg=14)
    cyl("bcork", 0.058, 0.06, mat("cork", (0.75, 0.55, 0.35), rough=0.8), cab, loc=(ox, -0.03, sh1 + 0.42), seg=14)
    sh2 = z0 + sh_z[2] + 0.07
    cyl("candle", 0.07, 0.30, M_cream(), cab, loc=(ox, -0.03, sh2 + 0.15), seg=18, bevel=0.0)
    cyl("cdish", 0.14, 0.04, brass, cab, loc=(ox, -0.03, sh2 + 0.02), seg=24)
    flame = mat("flame", P["flame"], rough=0.5, emit=6.0)
    sphere("flame", 0.06, flame, cab, loc=(ox, -0.03, sh2 + 0.38), scale=(0.8, 0.8, 1.7))
    # warm interior glow
    pl = bpy.data.lights.new("inner", "POINT")
    pl.energy = 25
    pl.color = CANDLE
    pl.shadow_soft_size = 0.2
    po = bpy.data.objects.new("inner", pl)
    link(po)
    po.location = (0.0, -0.05, z0 + 1.0)
    return root, (-0.55, -1.0, 0.18)


PROPS = {
    "night_patron": night_patron,
    "wardrobe_plus": wardrobe_plus,
    "emote_wheel_plus": emote_wheel_plus,
    "showcase_plus": showcase_plus,
}


# --------------------------------------------------------------------------- camera, light, render


def descendants(root):
    out = []
    for o in bpy.data.objects:
        p = o.parent
        while p is not None:
            if p == root:
                out.append(o)
                break
            p = p.parent
    return out


def bbox_points(objs):
    pts = []
    for o in objs:
        if o.type != "MESH":
            continue
        pts += [o.matrix_world @ Vector(c) for c in o.bound_box]
    return pts


def aim(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def light(kind, loc, energy, rgb, target, size=1.0, name="L"):
    d = bpy.data.lights.new(name, kind)
    d.energy = energy
    d.color = rgb
    if kind == "AREA":
        d.size = size
    o = bpy.data.objects.new(name, d)
    o.location = loc
    link(o)
    aim(o, target)
    return o


def render(key, root, view):
    bpy.context.view_layer.update()
    pts = bbox_points(descendants(root))
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    centre = (lo + hi) / 2
    r = max((hi - lo).length / 2, 0.8)
    cam_data = bpy.data.cameras.new("cam")
    cam_data.lens = 85
    cam = bpy.data.objects.new("cam", cam_data)
    link(cam)
    bpy.context.scene.camera = cam
    d = Vector(view).normalized()
    cam.location = centre + d * 40
    aim(cam, centre)
    bpy.context.view_layer.update()
    loc, _ = cam.camera_fit_coords(bpy.context.evaluated_depsgraph_get(), [c for p in pts for c in p])
    cam.location = centre + (Vector(loc) - centre) * 1.04
    k = r * r
    light("AREA", centre + Vector((-1.6 * r, -2.0 * r, 1.1 * r)), 150 * k, CANDLE, centre, size=r * 1.4, name="Key")
    light("AREA", centre + Vector((1.8 * r, -1.4 * r, 0.6 * r)), 40 * k, (0.85, 0.78, 1.0), centre, size=r * 2.0, name="Fill")
    light("AREA", centre + Vector((-1.4 * r, 2.2 * r, 1.8 * r)), 160 * k, MOON, centre, size=r * 1.2, name="RimL")
    light("AREA", centre + Vector((2.0 * r, 1.8 * r, 1.0 * r)), 110 * k, TEAL, centre, size=r * 1.2, name="RimR")
    light("AREA", centre + Vector((0, -0.4 * r, 3.0 * r)), 60 * k, (0.8, 0.7, 1.0), centre, size=r * 2.5, name="Top")
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, f"{key}{'_preview' if PREVIEW else ''}.png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("RENDERED", path)


def main():
    for key_ in KEYS:
        reset()
        _mats.clear()
        root, view = PROPS[key_]()
        render(key_, root, view)


main()
