"""The Curiosity Shop v2 room kit (design sheet only; see shop_props.py for the conventions).

The crooked shop interior: planked wall and floor, rafters, a moon window, the counter, the monster
stage with its velvet rope, the wardrobe, the wardrobe-trunk crate, shelves and dressing, the
category sign rail. Every piece is a concept model built from code; none is a production asset.
"""

import math
import random

import bmesh
import bpy
from mathutils import Vector

import shop_props as S
from shop_props import B, K, box, cyl, curl, empty, lathe, mat, tube, wob

PC = S.PC

WALL_Y = 4.4
FLOOR_Z = 0.0


def brass():
    return mat("Brass", "brass", rough=0.35, metal=0.7, grad=None, mottle=0)


def ink_iron():
    return mat("InkIron", "ink", rough=0.5, metal=0.4, grad=None, mottle=0)


# ------------------------------------------------------------------------------------------------
# Shell: floor, wall, ceiling, rafters
# ------------------------------------------------------------------------------------------------


def floor(x0, x1, y0=-9.0, y1=WALL_Y):
    bm = bmesh.new()
    vs = [bm.verts.new((x0, y0, 0)), bm.verts.new((x1, y0, 0)), bm.verts.new((x1, y1, 0)), bm.verts.new((x0, y1, 0))]
    bm.faces.new(vs)
    m = bpy.data.materials.new("Floor_Planks")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.16, 1.15, 1.0)
    br = nt.nodes.new("ShaderNodeTexBrick")
    br.offset = 0.4
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Mortar Size"].default_value = 0.012
    br.inputs["Mortar Smooth"].default_value = 0.1
    br.inputs["Bias"].default_value = 0.0
    br.inputs["Brick Width"].default_value = 0.5
    br.inputs["Row Height"].default_value = 0.25
    br.inputs["Color1"].default_value = S.lin("4A3228")
    br.inputs["Color2"].default_value = S.lin("33231E")
    br.inputs["Mortar"].default_value = S.lin("120C0E")
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], br.inputs["Vector"])
    nt.links.new(br.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.55
    mesh = bpy.data.meshes.new("Floor")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(m)
    o = bpy.data.objects.new("Floor", mesh)
    bpy.context.scene.collection.objects.link(o)
    return o


def wall(x0, x1):
    rnd = random.Random(7)
    mats = [mat("Wall_A", "wallPlum", rough=0.85, grad=(0.45, 1.2), mottle=0.1),
            mat("Wall_B", "wallPlum2", rough=0.85, grad=(0.45, 1.2), mottle=0.1),
            mat("Wall_C", "wallTeal", rough=0.85, grad=(0.45, 1.2), mottle=0.1),
            mat("Wall_Trim", "woodDark", rough=0.8, grad=(0.5, 1.1), mottle=0.06)]
    b = B()
    x = x0
    i = 0
    while x < x1:
        w = rnd.uniform(0.40, 0.52)
        h = rnd.uniform(5.3, 5.9)
        m = rnd.choice([0, 0, 1, 1, 2]) if i % 5 else 2
        b.add(K.deform(box(w - 0.015, 0.16, h, 0.012), lean=(rnd.uniform(-0.02, 0.02), 0)), m,
              (x + w / 2, WALL_Y + rnd.uniform(-0.03, 0.03), h / 2), (0, 0, 0))
        x += w
        i += 1
    # a crooked chair-rail and a skirting board
    b.add(box(x1 - x0, 0.12, 0.16, 0.02), 3, ((x0 + x1) / 2, WALL_Y - 0.12, 1.55), (0, 0.15, 0.25))
    b.add(box(x1 - x0, 0.18, 0.34, 0.03), 3, ((x0 + x1) / 2, WALL_Y - 0.1, 0.17), (0, 0, 0))
    return b.build("Wall", mats)


def rafters(x0, x1):
    wood = mat("Beam", "woodDark", rough=0.75, grad=(0.5, 1.1), mottle=0.06)
    b = B()
    b.add(K.deform(box(x1 - x0, 0.3, 0.28, 0.03), lean=(0, 0.0), sag=0.1), 0, ((x0 + x1) / 2, 3.2, 5.45), (0, 0.2, 0))
    b.add(box(x1 - x0, 0.3, 0.3, 0.03), 0, ((x0 + x1) / 2, WALL_Y - 0.3, 5.45), (0, -0.2, 0))
    x = x0 + 1.0
    while x < x1:
        b.add(box(0.28, 7.6, 0.3, 0.03), 0, (x, -1.0, 5.5 + 0.3 * math.sin(x)), (math.degrees(0.04), 0, 1.2 * math.sin(x * 3)))
        x += 2.4
    for x in range(int(x0) + 2, int(x1), 6):
        b.add(curl(0.35, 0.24, 0.05, 1.1, 5), 0, (x + 0.4, 2.45, 4.95), (180, 0, 0))
    ceiling = box(x1 - x0, 12, 0.2, 0)
    b.add(ceiling, 0, ((x0 + x1) / 2, -1, 5.75))
    return b.build("Rafters", [wood])


# ------------------------------------------------------------------------------------------------
# The moon window
# ------------------------------------------------------------------------------------------------


def _sky_glass(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    e = ramp.color_ramp.elements
    e[0].position = 0.1
    e[0].color = S.lin("3B2A58")
    mid = e.new(0.55)
    mid.color = S.lin("245A66")
    e[1].position = 1.0
    e[1].color = S.lin("0E1A2E")
    nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
    em.inputs["Strength"].default_value = 1.6
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m


def moon_window(parent, loc, w=3.2, h=4.6):
    """A tall arched window: crooked frame and muntins, a night-teal sky, the moon, a bare tree."""
    root = empty("MoonWindow", parent, loc)
    wood = mat("WindowWood", "woodWarm", rough=0.7, grad=(0.5, 1.1), mottle=0.06)
    r = w / 2
    straight = h - r
    pts = [Vector((-r, 0, 0)), Vector((-r, 0, straight))]
    for i in range(1, 19):
        a = math.pi * i / 18
        pts.append(Vector((-r * math.cos(a), 0, straight + r * math.sin(a))))
    pts += [Vector((r, 0, straight)), Vector((r, 0, 0))]
    frame = tube(pts, 0.11, 6)
    b = B().add(frame, 0)
    b.add(box(0.1, 0.1, h, 0.01), 0, (0, 0, h / 2 - r * 0.15))
    for zz in (h * 0.3, h * 0.58):
        b.add(box(w, 0.09, 0.09, 0.01), 0, (0, 0, zz), (0, 0.8, 0))
    b.add(box(w + 0.6, 0.5, 0.14, 0.03), 0, (0, -0.2, -0.05), (0, 0, 0))  # sill
    b.add(curl(0.5, 0.3, 0.06, 1.15, 5), 0, (0, 0, h + 0.05), (0, 0, 0))  # the Curl crown
    b.build("WindowFrame", [wood], parent=root)
    # the sky
    bm = bmesh.new()
    sk = [(-r, 0)] + [(-r * math.cos(math.pi * i / 18), straight + r * math.sin(math.pi * i / 18)) for i in range(0, 19)] + [(r, 0)]
    vs = [bm.verts.new((x, 0.03, z)) for x, z in sk]
    bm.faces.new(vs)
    sky = B().add(bm, 0).build("WindowSky", [_sky_glass("SkyGlass")], parent=root, shadow=False)
    # the moon (a flat emissive disc) and a bare tree against it
    moon = B().add(K.cyl(0.8, 0.8, 0.02, 40), 0, (0, 0, 0), (90, 0, 0))
    moon.build("WindowMoon", [S.glow_mat("MoonGlow", "bone", 2.6)], parent=root, loc=(0.35, 0.0, straight + 0.25), shadow=False)
    tree = B()
    trunk = [Vector((-0.7, -0.01, 0.0)), Vector((-0.62, -0.01, 1.0)), Vector((-0.78, -0.01, 2.0)), Vector((-0.5, -0.01, 3.1))]
    tree.add(tube(trunk, 0.1, 5), 0)
    for k, (zz, dx, ln) in enumerate(((1.2, 0.8, 0.9), (1.9, -0.6, 0.8), (2.5, 0.7, 0.7), (3.1, -0.4, 0.55))):
        br = [Vector((trunk[1].x, -0.01, zz)), Vector((trunk[1].x + dx * 0.5, -0.01, zz + 0.25)), Vector((trunk[1].x + dx, -0.01, zz + 0.2 + ln * 0.3))]
        tree.add(tube(br, 0.04, 4), 0)
        tree.add(curl(0.15, 0.1, 0.025, 1.0, 4), 0, (br[2].x, -0.01, br[2].z), (0, 0, 0))
    tree.build("WindowTree", [mat("TreeInk", "deepMoon", rough=1, grad=None, mottle=0)], parent=root, shadow=False)
    return root


# ------------------------------------------------------------------------------------------------
# Counter, bell, ledger, spike
# ------------------------------------------------------------------------------------------------


def counter(parent, loc, length=7.6, depth=1.5, h=1.05):
    root = empty("Counter", parent, loc)
    top = mat("CounterTop", "woodWarm", rough=0.7, grad=(0.6, 1.05), mottle=0.08)
    body = mat("CounterBody", "plumHaze", rough=0.75, grad=(0.35, 1.0), mottle=0.07)
    panel = mat("CounterPanel", "wallTeal", rough=0.7, grad=(0.4, 1.1), mottle=0.07)
    wood = mat("CounterWood", "woodDark", rough=0.7, grad=(0.5, 1.1), mottle=0.05)
    velvet = mat("CounterVelvet", "velvet", rough=0.9, grad=(0.6, 1.0), mottle=0.04, sheen=0.5)
    gold = mat("CounterCurl", "candleDeep", rough=0.45, metal=0.5, grad=None, mottle=0)
    b = B()
    b.add(K.deform(box(length, depth, 0.13, 0.03), sag=0.01), 0, (0, 0, h - 0.065), (0.15, 0, 0))
    b.add(box(length - 0.16, depth - 0.2, h - 0.15, 0.02), 1, (0, 0.04, (h - 0.15) / 2))
    b.add(box(length + 0.05, 0.05, 0.06, 0.012), 4, (0, -depth / 2 - 0.005, h + 0.01))  # edge trim (brass)
    n = 5
    pw = (length - 0.5) / n
    for i in range(n):
        x = -length / 2 + 0.25 + pw * (i + 0.5)
        b.add(K.deform(box(pw - 0.12, 0.05, h - 0.42, 0.02), lean=(0.015 * (i - 2), 0)), 2,
              (x, -depth / 2 + 0.12, h * 0.46), (0, 0, 0.8 * (i - 2) * 0.3))
        b.add(box(pw - 0.2, 0.025, h - 0.5, 0.01), 3, (x, -depth / 2 + 0.085, h * 0.46), (0, 0, 0.8 * (i - 2) * 0.3))
        b.add(curl(0.2, 0.12, 0.022, 1.15, 5), 5, (x - 0.06, -depth / 2 + 0.07, h * 0.38), (90, 0, 180 if i % 2 else 0))
    b.add(box(length + 0.1, 0.2, 0.1, 0.02), 3, (0, -depth / 2 + 0.05, 0.05))
    for sx in (-1, 1):
        b.add(K.deform(box(0.2, 0.2, h + 0.35, 0.03), lean=(0.02 * sx, 0)), 3, (sx * (length / 2 - 0.05), -depth / 2 + 0.1, (h + 0.35) / 2))
        b.add(curl(0.28, 0.17, 0.045, 1.15, 5), 5, (sx * (length / 2 - 0.05), -depth / 2 + 0.1, h + 0.33), (0, 0, 0 if sx > 0 else 180))
    b.build("CounterBody", [top, body, panel, wood, brass(), gold], parent=root)
    return root


def counter_pad(parent, loc, w=3.0, d=1.1, rot=0.6):
    """The velvet display pad with a brass edge, on the counter top."""
    pad = B().add(K.deform(box(w, d, 0.03, 0.012), lean=(0, 0)), 0, (0, 0, 0.015))
    pad.add(box(w + 0.1, d + 0.1, 0.012, 0.0), 1, (0, 0, 0.006))
    return pad.build("DisplayPad", [mat("PadVelvet", "velvet", rough=0.95, grad=(0.45, 0.85), mottle=0.06, sheen=0.1), brass()],
                     parent=parent, loc=loc, rot=(0, 0, rot))


def bell(parent, loc, scale=1.0, name="CounterBell"):
    """The counter bell: a wooden foot, a brass dome, a push knob and a curl handle."""
    root = empty(name, parent, loc, scale=scale)
    b = B().add(cyl(0.2, 0.06, 18, r2=0.18), 0, (0, 0, 0.03))
    b.build(name + "_Foot", [mat("BellWood", "woodWarm", rough=0.6, grad=(0.6, 1.1), mottle=0.05)], parent=root)
    dome = lathe([(0, 0.06), (0.16, 0.06), (0.16, 0.085), (0.14, 0.12), (0.1, 0.19), (0.06, 0.25), (0.025, 0.285), (0, 0.29)], 20)
    d = B().add(dome, 0)
    d.add(K.sphere(0.035, 8, 6), 0, (0, 0, 0.31))
    d.add(curl(0.07, 0.06, 0.012, 1.0, 4), 0, (0.19, 0, 0.1), (0, 0, 0))
    d.build(name + "_Dome", [mat("BellBrass", "gold", rough=0.22, metal=0.85, grad=(0.6, 1.2), mottle=0.02)], parent=root, smooth=True)
    return root


def ledger(parent, loc, rot=0.0, scale=1.0):
    root = empty("Ledger", parent, loc, (0, 0, rot), scale)
    cover = mat("LedgerCover", "leather", rough=0.7, grad=(0.6, 1.0), mottle=0.05)
    page = mat("LedgerPage", "paper", rough=0.9, grad=(0.8, 1.04), mottle=0.03)
    b = B().add(box(0.5, 0.36, 0.03, 0.008), 0, (0, 0, 0.015))
    for sx in (-1, 1):
        b.add(box(0.235, 0.34, 0.035, 0.006), 1, (sx * 0.125, 0, 0.05), (0, sx * 3, 0))
    b.add(box(0.012, 0.36, 0.05, 0.004), 0, (0, 0, 0.045))
    b.build("Ledger", [cover, page], parent=root)
    return root


def spike(parent, loc, scale=1.0):
    """A receipt spike: an iron nail on a wooden foot, a stack of paper slips (the paper receipt)."""
    root = empty("ReceiptSpike", parent, loc, scale=scale)
    b = B().add(cyl(0.1, 0.04, 14), 0, (0, 0, 0.02))
    b.build("SpikeFoot", [mat("SpikeWood", "woodDark", rough=0.7, grad=None, mottle=0.05)], parent=root)
    n = B().add(K.cyl(0.012, 0.0, 0.34, 6), 0, (0, 0, 0.21))
    n.build("SpikeNail", [ink_iron()], parent=root)
    p = B()
    for i in range(5):
        p.add(box(0.14, 0.2, 0.004, 0.0), 0, (0.0, 0.0, 0.05 + 0.005 * i), (0, 0, 17 * i - 30))
    p.build("SpikePaper", [mat("SlipPaper", "paper", rough=0.9, grad=None, mottle=0.02)], parent=root)
    return root


# ------------------------------------------------------------------------------------------------
# Stage (monster display), plinth stand, velvet rope
# ------------------------------------------------------------------------------------------------


def stage(parent, loc, r=1.9, rope_front=True, name="Stage"):
    root = empty(name, parent, loc)
    velvet = mat("StageVelvet", "velvet", rough=0.95, grad=(0.4, 0.8), mottle=0.06, sheen=0.1)
    wood = mat("StageWood", "woodDark", rough=0.65, grad=(0.5, 1.1), mottle=0.05)
    gold = brass()
    b = B().add(wob(cyl(r * 1.12, 0.22, 26, r2=r * 1.06), 0.02, 1, (1, 1, 0)), 1, (0, 0, 0.11))
    b.add(wob(cyl(r * 0.98, 0.16, 26, r2=r * 0.95), 0.015, 2, (1, 1, 0)), 0, (0, 0, 0.30))
    b.add(PC.torus(r * 0.97, 0.025, 30, 6), 2, (0, 0, 0.385))
    b.add(PC.torus(r * 1.1, 0.02, 30, 6), 2, (0, 0, 0.2))
    for i in range(6):
        a = math.radians(30 + i * 60)
        b.add(curl(0.2, 0.12, 0.03, 1.0, 5), 2, (math.cos(a) * r * 1.08, math.sin(a) * r * 1.08, 0.2), (0, 0, math.degrees(a) + 90))
    b.build(name + "_Dais", [velvet, wood, gold], parent=root, smooth=False)
    if rope_front:
        posts = []
        for k, ang in enumerate((-58, -20, 20, 58)):
            a = math.radians(ang - 90)
            posts.append((math.cos(a) * (r + 0.55), math.sin(a) * (r + 0.55)))
        for k, (x, y) in enumerate(posts):
            S.stanchion(root, (x, y, 0), 0.95, name + "_Post%d" % k)
        for k in range(len(posts) - 1):
            a = (posts[k][0], posts[k][1], 0.88)
            c = (posts[k + 1][0], posts[k + 1][1], 0.88)
            S.rope(root, a, c, sag=0.16 + 0.04 * k, key="velvetRed", name=name + "_Rope%d" % k)
    return root


def plinth(parent, loc, r=1.25, name="Plinth"):
    root = empty(name, parent, loc)
    wood = mat("PlinthWood", "woodDark", rough=0.65, grad=(0.5, 1.1), mottle=0.05)
    velvet = mat("PlinthVelvet", "plumHaze", rough=0.95, grad=(0.4, 0.85), mottle=0.06, sheen=0.1)
    b = B().add(wob(cyl(r * 1.1, 0.2, 22, r2=r * 1.05), 0.02, 3, (1, 1, 0)), 0, (0, 0, 0.1))
    b.add(wob(cyl(r, 0.14, 22, r2=r * 0.97), 0.015, 4, (1, 1, 0)), 1, (0, 0, 0.27))
    b.add(PC.torus(r * 0.99, 0.022, 26, 6), 2, (0, 0, 0.345))
    b.build(name + "_Body", [wood, velvet, brass()], parent=root)
    return root


# ------------------------------------------------------------------------------------------------
# Shelves, dressing, lanterns, chandelier
# ------------------------------------------------------------------------------------------------


def shelf(parent, loc, length=3.2, seed=0, dress=True, lit=True, name="Shelf"):
    root = empty(name, parent, loc)
    wood = mat("ShelfWood", "woodWarm", rough=0.7, grad=(0.5, 1.1), mottle=0.07)
    b = B().add(K.deform(box(length, 0.55, 0.09, 0.02), sag=0.02), 0, (0, 0, 0), (0, 0.6 * math.sin(seed), 0))
    for sx in (-1, 1):
        b.add(curl(0.25, 0.16, 0.035, 1.1, 5), 0, (sx * (length / 2 - 0.25), 0.2, -0.04), (180, 0, 90 * sx))
    b.build(name + "_Board", [wood], parent=root)
    if not dress:
        return root
    rnd = random.Random(seed)
    glass = mat("JarGlass", "candle", rough=0.2, grad=None, mottle=0, emit=0.55, emit_key="candleDeep", alpha=0.72, blended=True)
    clothes = ["clothTeal", "clothPlum", "clothRust", "velvet"]
    x = -length / 2 + 0.3
    while x < length / 2 - 0.3:
        kind = rnd.choice(["jar", "books", "pumpkin", "bottle", "candles", "scroll"])
        if kind == "jar":
            jr = B().add(lathe([(0, 0.0), (0.1, 0.0), (0.13, 0.05), (0.13, 0.22), (0.09, 0.28), (0.07, 0.3), (0.07, 0.33), (0, 0.33)], 14), 0, (0, 0, 0.045))
            jr.build(name + "_Jar", [glass], parent=root, loc=(x, 0.0, 0.0), smooth=True, shadow=False)
            lid = B().add(cyl(0.08, 0.04, 12), 0, (0, 0, 0.4))
            lid.build(name + "_JarLid", [mat("JarLid", "woodDark", rough=0.6, grad=None, mottle=0)], parent=root, loc=(x, 0.0, 0.0))
            x += 0.38
        elif kind == "books":
            bk = B()
            zz = 0.045
            for i in range(rnd.randint(2, 4)):
                hh = rnd.uniform(0.05, 0.09)
                bk.add(box(rnd.uniform(0.3, 0.38), 0.24, hh, 0.01), i % 3, (0, 0, zz + hh / 2), (0, 0, rnd.uniform(-9, 9)))
                zz += hh
            bk.build(name + "_Books", [mat("BookA", "clothTeal", rough=0.8, grad=None, mottle=0.04), mat("BookB", "velvetRed", rough=0.8, grad=None, mottle=0.04),
                                       mat("BookC", "leather", rough=0.8, grad=None, mottle=0.04)], parent=root, loc=(x + 0.1, 0.0, 0.0))
            x += 0.5
        elif kind == "pumpkin":
            pm = B().add(K.pumpkin(0.13, 8, int(x * 10)), 0, (0, 0, 0.1))
            pm.add(curl(0.07, 0.05, 0.018, 0.9, 4), 1, (0, 0, 0.2), (0, 0, 40))
            pm.build(name + "_Pumpkin", [mat("PumpkinMuted", "clothRust", rough=0.7, grad=(0.5, 1.1), mottle=0.06), mat("PumpkinStem", "woodDark", rough=0.8, grad=None, mottle=0)],
                     parent=root, loc=(x, 0.0, 0.045), smooth=True)
            x += 0.36
        elif kind == "bottle":
            bt = B().add(lathe([(0, 0), (0.07, 0), (0.08, 0.2), (0.04, 0.3), (0.035, 0.42), (0.04, 0.44), (0, 0.44)], 12), 0)
            bt.build(name + "_Bottle", [mat("BottleTeal", "enamel", rough=0.25, grad=(0.5, 1.1), mottle=0.02, emit=0.15)], parent=root, loc=(x, 0.0, 0.045), smooth=True)
            x += 0.26
        elif kind == "candles":
            S.candle_holder(root, (x, 0.0, 0.045), n=rnd.choice([2, 3]), seed=int(x * 9), lit=lit, name=name + "_Cand")
            x += 0.4
        else:
            sc = B().add(cyl(0.05, 0.4, 10), 0, (0, 0, 0), (0, 90, rnd.uniform(-20, 20)))
            sc.build(name + "_Scroll", [mat("ScrollPaper", "paper", rough=0.9, grad=None, mottle=0.03)], parent=root, loc=(x + 0.1, 0.0, 0.1))
            x += 0.5
    return root


def lantern(parent, loc, scale=1.0, drop=0.7, name="Lantern"):
    root = empty(name, parent, loc, scale=scale)
    cord = B().add(cyl(0.012, drop, 5), 0, (0, 0, -drop / 2))
    cord.build(name + "_Cord", [ink_iron()], parent=root, shadow=False)
    cap = B().add(cyl(0.12, 0.08, 8, r2=0.07), 0, (0, 0, -drop - 0.03))
    cap.build(name + "_Cap", [ink_iron()], parent=root)
    body = B().add(K.deform(K.blob(0.26, 2, (0.9, 0.9, 1.1), 0.06, seed=3), taper=(1, 1)), 0, (0, 0, 0))
    body.build(name + "_Paper", [mat("LanternPaper", "candle", rough=0.6, grad=None, mottle=0, emit=2.4, emit_key="candleDeep")],
               parent=root, loc=(0, 0, -drop - 0.32), smooth=True, shadow=False)
    return root


def chandelier(parent, loc, r=0.7, n=6, name="Chandelier"):
    root = empty(name, parent, loc)
    ring = B().add(PC.torus(r, 0.03, 26, 6), 0)
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.4
        ring.add(tube([Vector((math.cos(a) * r, math.sin(a) * r, 0)), Vector((math.cos(a) * r * 0.3, math.sin(a) * r * 0.3, 0.9)),
                       Vector((0, 0, 1.4))], 0.012, 4), 0)
    ring.add(curl(0.2, 0.14, 0.025, 1.1, 4), 0, (0, 0, -0.04), (180, 0, 0))
    ring.build(name + "_Ring", [ink_iron()], parent=root)
    for k in range(n):
        a = 2 * math.pi * k / n
        S.candle(root, (math.cos(a) * r, math.sin(a) * r, 0.03), h=0.22 + 0.05 * (k % 3), r=0.035, seed=k, name=name + "_c%d" % k)
    return root


# ------------------------------------------------------------------------------------------------
# The wardrobe (monster wardrobe) and its hanging costumes
# ------------------------------------------------------------------------------------------------


def wardrobe(parent, loc, w=3.0, d=1.2, h=4.3, open_left=62, open_right=0, name="Wardrobe"):
    root = empty(name, parent, loc)
    wood = mat("WardrobeWood", "woodWarm", rough=0.6, grad=(0.45, 1.1), mottle=0.08)
    dark = mat("WardrobeDark", "woodDark", rough=0.65, grad=(0.5, 1.1), mottle=0.06)
    teal = mat("WardrobeTeal", "wallTeal", rough=0.6, grad=(0.45, 1.1), mottle=0.06)
    glow = S.glow_mat("WardrobeInner", "candleDeep", 1.1)
    b = B()
    wall_t = 0.12
    b.add(K.deform(box(wall_t, d, h, 0.02), taper=(1, 1)), 0, (-w / 2 + wall_t / 2, 0, h / 2 + 0.25))
    b.add(K.deform(box(wall_t, d, h, 0.02), taper=(1, 1)), 0, (w / 2 - wall_t / 2, 0, h / 2 + 0.25))
    b.add(box(w, d, 0.14, 0.02), 0, (0, 0, 0.32))
    b.add(box(w, d, 0.16, 0.02), 0, (0, 0, h + 0.2))
    b.add(box(w - 0.2, 0.06, h - 0.1, 0), 1, (0, d / 2 - 0.1, h / 2 + 0.25))  # back (dark inside)
    b.add(box(w - 0.2, d * 0.9, 0.06, 0.01), 0, (0, 0, h * 0.62))  # shelf
    # arched cornice with curls
    b.add(half_cyl_x(w + 0.1, 0.5), 0, (0, 0, h + 0.28))
    for sx in (-1, 1):
        b.add(curl(0.5, 0.3, 0.07, 1.15, 5), 0, (sx * (w / 2 - 0.15), 0, h + 0.28), (0, 0, 0 if sx > 0 else 180))
    b.add(curl(0.7, 0.4, 0.08, 1.15, 5), 0, (0, -0.02, h + 0.72), (0, 0, 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.add(K.deform(K.cyl(0.14, 0.1, 0.28, 8), taper=(1, 1)), 0, (sx * (w / 2 - 0.12), sy * (d / 2 - 0.12), 0.14))
    # rod with hanging costumes
    b.add(cyl(0.025, w - 0.3, 8), 2, (0, 0, h * 0.62 - 0.35), (0, 90, 0))
    b.build(name + "_Body", [wood, dark, brass()], parent=root)
    inner = B().add(box(w - 0.3, 0.02, h - 0.3, 0), 0, (0, 0, 0))
    inner.build(name + "_InnerGlow", [glow], parent=root, loc=(0, d / 2 - 0.16, h / 2 + 0.25), shadow=False)
    cos = B()
    cols = [("clothPlum", -0.9), ("clothTeal", -0.35), ("clothRust", 0.2), ("velvetRed", 0.75)]
    rnd = random.Random(5)
    mats_c = [mat("Cost_" + k, k, rough=0.9, grad=(0.45, 1.1), mottle=0.07, sheen=0.4) for k, _ in cols]
    for i, (k, x) in enumerate(cols):
        hh = rnd.uniform(1.0, 1.4)
        cos.add(K.deform(K.cyl(0.14, 0.34, hh, 9), lean=(0.02, 0)), i, (x, 0.05, h * 0.62 - 0.45 - hh / 2 + 0.06), (0, 0, rnd.uniform(-5, 5)))
        cos.add(K.cyl(0.0, 0.2, 0.34, 8), i, (x, 0.05, h * 0.62 - 0.3 + 0.14))  # a pointed hood
    cos.build(name + "_Costumes", mats_c, parent=root)
    # doors: panelled, with curl carvings, brass curl handles
    def door(side, angle):
        hinge = empty(name + "_Door" + ("L" if side < 0 else "R"), root, (side * (w / 2 - 0.04), -d / 2 - 0.02, 0.4),
                      (0, 0, -side * angle))
        dw = (w - 0.1) / 2
        db = B().add(K.deform(box(dw, 0.1, h - 0.1, 0.02), lean=(0.01 * side, 0)), 0, (-side * dw / 2, 0, (h - 0.1) / 2 + 0.05))
        db.add(box(dw - 0.3, 0.04, h * 0.42, 0.015), 2, (-side * dw / 2, -0.06, h * 0.7), (0, 0, 0.4 * side))
        db.add(box(dw - 0.3, 0.04, h * 0.3, 0.015), 2, (-side * dw / 2, -0.06, h * 0.26), (0, 0, -0.5 * side))
        db.add(curl(0.4, 0.22, 0.04, 1.15, 5), 2, (-side * dw / 2, -0.09, h * 0.62), (90, 0, 0 if side > 0 else 180))
        db.add(curl(0.18, 0.1, 0.03, 1.15, 5), 2, (-side * (dw - 0.12), -0.07, h * 0.5), (90, 0, 0 if side < 0 else 180))
        db.build(name + "_DoorPanel" + ("L" if side < 0 else "R"), [wood, dark, brass()], parent=hinge)
        return hinge
    door(-1, open_left)
    door(1, open_right)
    return root


def half_cyl_x(length, radius, seg=12):
    """A barrel top for a cornice: arch in the XZ plane swept along Y... (axis along Y, depth 1.2)."""
    bm = bmesh.new()
    rings = []
    for y in (-0.6, 0.6):
        ring = [bm.verts.new((radius * 3.0 * math.cos(math.pi * i / seg), y, radius * math.sin(math.pi * i / seg))) for i in range(seg + 1)]
        rings.append(ring)
    a, b = rings
    for i in range(seg):
        bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
    bm.faces.new((a[0], a[seg], b[seg], b[0]))
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    bmesh.ops.scale(bm, vec=(length / (radius * 6.0), 1.0, 1.0), verts=bm.verts)
    return bm


# ------------------------------------------------------------------------------------------------
# The wardrobe trunk (the crate): crooked, strapped, wax-sealed, Curl hardware
# ------------------------------------------------------------------------------------------------


def trunk(parent, loc, scale=1.0, name="Trunk"):
    """The wardrobe trunk (the crate): a tall crooked travelling trunk with a barrel lid, leather
    straps, brass corners, a big wax seal pressed with the Curl, Curl ironwork and feet, a cloth
    tail of costume escaping the seam, and amber light leaking from the lid."""
    root = empty(name, parent, loc, scale=scale)
    wood = mat("TrunkWood", "woodWarm", rough=0.65, grad=(0.4, 1.1), mottle=0.08)
    plum = mat("TrunkPlum", "plumHaze", rough=0.7, grad=(0.4, 1.05), mottle=0.07)
    strap = mat("TrunkStrap", "leather", rough=0.6, grad=(0.5, 1.1), mottle=0.05)
    br = brass()
    wax = mat("WaxSeal", "waxSeal", rough=0.32, grad=(0.7, 1.15), mottle=0.04)
    w, d, h = 1.7, 1.05, 1.25
    b = B().add(K.deform(box(w, d, h, 0.05), taper=(0.96, 0.96), lean=(0.05, 0)), 0, (0, 0, h / 2 + 0.22), (0, 0, -2.0))
    for i, dz in enumerate((0.34, 0.6, 0.86, 1.12, 1.38)):
        b.add(box(w - 0.04, 0.03, 0.22, 0.01), 1 if i % 2 else 0, (0.012 * (i - 2), -d / 2 - 0.012, dz + 0.0), (0, 0, 0.5 * (i - 2)))
    for dx in (-0.6, 0.0, 0.6):
        b.add(box(0.15, d + 0.07, h + 0.07, 0.015), 2, (dx, 0, h / 2 + 0.22), (0, 0, -2.0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.add(box(0.2, 0.2, 0.22, 0.02), 3, (sx * w / 2, sy * d / 2, 0.34))
            b.add(box(0.22, 0.22, 0.16, 0.02), 3, (sx * w / 2, sy * d / 2, h + 0.16))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.add(curl(0.16, 0.1, 0.05, 1.0, 5), 3, (sx * (w / 2 - 0.1), sy * (d / 2 - 0.1), 0.22), (180, 0, 90 * sx))
    # Curl ironwork across the front: a pair of big curls and a hasp plate with a keyhole
    for sx in (-1, 1):
        b.add(curl(0.42, 0.25, 0.034, 1.2, 5), 3, (sx * 0.36, -d / 2 - 0.08, 0.5), (90, 0, 0 if sx > 0 else 180))
        b.add(curl(0.2, 0.12, 0.026, 1.2, 5), 3, (sx * 0.24, -d / 2 - 0.08, 1.02), (90, 0, 180 if sx > 0 else 0))
    b.add(box(0.2, 0.03, 0.28, 0.01), 3, (0, -d / 2 - 0.05, 1.0))
    b.build(name + "_Body", [wood, plum, strap, br], parent=root)
    lid = B().add(S.half_cyl(w, d / 2 + 0.02, 14), 0, (0, 0, 0))
    for dx in (-0.6, 0.0, 0.6):
        lid.add(S.half_cyl(0.16, d / 2 + 0.06, 14), 2, (dx, 0, 0))
    lid.add(PC.torus(0.22, 0.032, 22, 6, arc=0.5), 3, (0, 0, d / 2 + 0.12), (90, 0, 0))
    lid.add(curl(0.34, 0.22, 0.05, 1.15, 5), 3, (0.0, 0, d / 2 + 0.38), (0, 0, 0))
    lo = lid.build(name + "_Lid", [wood, plum, strap, br], parent=root, loc=(0, 0, h + 0.22), rot=(90, 0, 0))
    lo.rotation_euler = (math.radians(90), 0, math.radians(-2.0))
    seam = B().add(box(w - 0.1, 0.02, 0.03, 0), 0)
    seam.build(name + "_Seam", [S.glow_mat("SeamGlow", "candle", 11)], parent=root, loc=(0, -d / 2 - 0.02, h + 0.225), shadow=False)
    # the wax seal, big, on the centre strap across the seam; the Curl pressed into it
    seal = B().add(K.blob(0.17, 2, (1.0, 0.4, 1.0), 0.06, seed=4), 0, (0, 0, 0))
    seal.add(curl(0.1, 0.07, 0.02, 1.15, 4), 1, (0.0, -0.06, -0.09), (90, 0, 0))
    seal.add(S.PC.torus(0.13, 0.014, 20, 5), 1, (0, -0.055, 0.0), (90, 0, 0))
    seal.build(name + "_Seal", [wax, mat("WaxSealInk", "plumDeep", rough=0.4, grad=None, mottle=0)], parent=root,
               loc=(0, -d / 2 - 0.1, h + 0.17), smooth=True)
    S.candle_holder(root, (-0.45, 0.0, h + 0.22 + d / 2 + 0.0), n=3, seed=6, lit=True, scale=0.9, name=name + "_LidCandles")
    return root


# ------------------------------------------------------------------------------------------------
# The category rail: a crooked sign rail with hanging paper tags (camera-anchored by the caller)
# ------------------------------------------------------------------------------------------------

CATS = [("tag_featured", "FEATURED"), ("tag_monsters", "MONSTERS"), ("tag_skins", "SKINS"), ("tag_animations", "ANIMATIONS"),
        ("tag_emotes", "EMOTES"), ("tag_profile", "PROFILE"), ("tag_crates", "CRATES"), ("tag_coins", "COINS")]


def category_rail(parent, loc, active, width=4.6, tag_h=0.5):
    """Eight tags on a crooked wooden sign rail, each as wide as its word needs. The active tag
    hangs level, lifted, with a wax seal and a candle-yellow face; the others lean at hand-cut
    angles. Tags are self-lit (UI paper) so the rail reads in any shot."""
    root = empty("CategoryRail", parent, loc)
    wood = mat("RailWood", "woodDark", rough=0.65, grad=(0.5, 1.1), mottle=0.06, emit=0.25, emit_key="woodWarm")
    b = B().add(K.deform(box(width + 0.3, 0.07, 0.09, 0.02), sag=0.0), 0, (0, 0, 0), (0, 0.5, 0.0))
    for sx in (-1, 1):
        b.add(curl(0.17, 0.11, 0.03, 1.1, 5), 0, (sx * (width / 2 + 0.15), 0, 0.04), (0, 0, 0 if sx > 0 else 180))
    b.build("RailBeam", [wood], parent=root)
    weights = [len(label) + 2.6 for _, label in CATS]
    scale = width / sum(weights)
    rnd = random.Random(9)
    x = -width / 2
    for i, (png, label) in enumerate(CATS):
        tw = weights[i] * scale
        cx = x + tw / 2
        x += tw
        is_active = (label == active)
        cord = 0.1 + (0.0 if is_active else rnd.uniform(0.03, 0.12))
        rot = 0.0 if is_active else rnd.choice([-1, 1]) * rnd.uniform(2.0, 5.0)
        th = tag_h * (1.14 if is_active else 1.0)
        tag = S.paper_tag("Tag_" + label, root, tw * 0.94, th, (cx, -0.05, -cord - th / 2 - 0.02), rot,
                          paper="candleTag" if is_active else "paper", string=cord + 0.02, emit=1.2 if is_active else 1.1)
        S.lettering(tag, png, tw * 0.74, (0, -0.012, -th * 0.04), tint="ink")
        if is_active:
            seal = B().add(K.blob(0.04, 1, (1, 0.5, 1), 0.05, seed=i), 0, (0, 0, 0))
            seal.build("Seal_" + label, [mat("WaxSeal", "waxSeal", rough=0.35, grad=None, mottle=0)], parent=tag,
                       loc=(tw * 0.34, -0.03, th * 0.3), smooth=True)
    return root
