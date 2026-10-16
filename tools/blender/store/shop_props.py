"""The Curiosity Shop v2 prop kit (design sheet only; see build_shop_sheet.py).

Every prop here is a CONCEPT model for the Shop v2 design sheet (docs/design/SHOP_PRESENTATION_V2.md):
crooked painted wood, wax, paper, brass, canvas, amber candles, the Curl. They are built from
code with the house helpers (tools/blender/props_common.py and build_kit.py) so the sheet can be
re-rendered, but they are NOT final production assets: the final hero props are Blender-authored
meshes (art-bible section 17), listed in the doc's asset list.

Conventions: Z up, the camera looks toward +Y (front of a prop faces -Y), units are metres in a
stylised shop (a monster on the stage is about 2.6 m tall, a counter 1.05 m high), rotations given
to the helpers are in DEGREES. Nothing here saves a .blend or touches an interactive Blender.
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import props_common as PC  # noqa: E402

K = PC.K
LETTERS = os.path.join(REPO, "docs", "art", "reference", "store", "shop_v2_lettering")
UI_LETTERS = os.path.join(REPO, "assets", "ui", "lettering")

# Midnight Paper & Ink (src/client/UI/Theme.luau) plus the shop's material colours, sRGB hex.
HEX = {
    "deepMoon": "0E1018", "moonBase": "151827", "nightRaised": "2A3048",
    "paper": "EFE3CA", "paperShade": "D9C9A8", "paperLine": "BCA986",
    "ink": "1B1626", "inkMuted": "5E5669",
    "candle": "F6C55E", "candleDeep": "C98E2A", "candleTag": "E9A92E",
    "plumDeep": "24162F", "plumHaze": "3B2552", "tealDeep": "13283A",
    "moss": "7DCB7A", "mossInk": "276A31", "locked": "5C5568",
    "woodDark": "2B1D20", "wood": "4A3228", "woodWarm": "7A5238", "woodPale": "A27650",
    "wallPlum": "2E1B3B", "wallPlum2": "3A2349", "wallTeal": "1B3A47",
    "velvet": "5A2468", "velvetRed": "6E2142", "leather": "3A241C",
    "brass": "C98E2A", "bronze": "B8722E", "gold": "F0C060", "enamel": "3E9C94",
    "canvas": "B39A73", "clothTeal": "2F6E6E", "clothPlum": "5C3070", "clothRust": "A5553A",
    "wax": "EADBBB", "waxSeal": "8A2A45", "bone": "F3E9D6",
}


def lin(h):
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


# ------------------------------------------------------------------------------------------------
# Materials: painted, with a baked-style foot-to-top gradient and a very soft large-scale mottle
# (art bible 4: hand-painted gradients, no photo texture, no noisy detail).
# ------------------------------------------------------------------------------------------------

_mats = {}


def _mix_sockets(node):
    ins = {s.identifier: s for s in node.inputs}
    return ins["Factor_Float"], ins["A_Color"], ins["B_Color"], {s.identifier: s for s in node.outputs}["Result_Color"]


def mat(name, key, rough=0.8, metal=0.0, emit=0.0, emit_key=None, grad=(0.62, 1.05), mottle=0.05,
        alpha=1.0, blended=False, sheen=0.0, unlit=False):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    base = HEX.get(key, key)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    colour_out = None
    if grad is not None or mottle:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        colour = nt.nodes.new("ShaderNodeRGB")
        colour.outputs[0].default_value = lin(base)
        last = colour.outputs[0]
        if grad is not None:
            sep = nt.nodes.new("ShaderNodeSeparateXYZ")
            mr = nt.nodes.new("ShaderNodeMapRange")
            mr.inputs["To Min"].default_value = grad[0]
            mr.inputs["To Max"].default_value = grad[1]
            nt.links.new(tc.outputs["Generated"], sep.inputs[0])
            nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
            mx = nt.nodes.new("ShaderNodeMix")
            mx.data_type = "RGBA"
            mx.blend_type = "MULTIPLY"
            f, a, b, out = _mix_sockets(mx)
            f.default_value = 1.0
            nt.links.new(last, a)
            nt.links.new(mr.outputs["Result"], b)
            last = out
        if mottle:
            nz = nt.nodes.new("ShaderNodeTexNoise")
            nz.inputs["Scale"].default_value = 2.4
            nz.inputs["Detail"].default_value = 1.0
            nz.inputs["Roughness"].default_value = 0.5
            mr2 = nt.nodes.new("ShaderNodeMapRange")
            mr2.inputs["To Min"].default_value = 1 - mottle
            mr2.inputs["To Max"].default_value = 1 + mottle
            nt.links.new(tc.outputs["Generated"], nz.inputs["Vector"])
            nt.links.new(nz.outputs["Fac"], mr2.inputs["Value"])
            mx2 = nt.nodes.new("ShaderNodeMix")
            mx2.data_type = "RGBA"
            mx2.blend_type = "MULTIPLY"
            f, a, b, out = _mix_sockets(mx2)
            f.default_value = 1.0
            nt.links.new(last, a)
            nt.links.new(mr2.outputs["Result"], b)
            last = out
        colour_out = last
        if unlit:
            nt.links.new(colour_out, bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit
            bsdf.inputs["Base Color"].default_value = (0.0, 0.0, 0.0, 1.0)
            for k in ("Specular IOR Level", "Specular"):
                if k in bsdf.inputs:
                    bsdf.inputs[k].default_value = 0.0
                    break
        else:
            nt.links.new(colour_out, bsdf.inputs["Base Color"])
    elif unlit:
        bsdf.inputs["Base Color"].default_value = (0.0, 0.0, 0.0, 1.0)
        bsdf.inputs["Emission Color"].default_value = lin(base)
        bsdf.inputs["Emission Strength"].default_value = emit
        for k in ("Specular IOR Level", "Specular"):
            if k in bsdf.inputs:
                bsdf.inputs[k].default_value = 0.0
                break
    else:
        bsdf.inputs["Base Color"].default_value = lin(base)
    if emit > 0 and not unlit:
        bsdf.inputs["Emission Color"].default_value = lin(HEX.get(emit_key or key, emit_key or key))
        bsdf.inputs["Emission Strength"].default_value = emit
    if sheen and "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen
    if alpha < 1.0 or blended:
        bsdf.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    _mats[name] = m
    return m


def glow_mat(name, key, strength):
    return mat(name, key, rough=1.0, emit=strength, grad=None, mottle=0)


_images = {}


def load_image(path):
    if path not in _images:
        img = bpy.data.images.load(path, check_existing=True)
        _images[path] = img
    return _images[path]


def image_mat(name, path, tint=(1, 1, 1), rough=0.85, emit=0.0):
    """A lettering PNG (white face, ink outline and shadow, alpha) tinted in the render."""
    key = (name, path)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_image(path)
    tex.interpolation = "Smart"
    mx = nt.nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.blend_type = "MULTIPLY"
    f, a, b, out = _mix_sockets(mx)
    f.default_value = 1.0
    b.default_value = (*tint[:3], 1.0)
    nt.links.new(tex.outputs["Color"], a)
    if emit <= 0:
        nt.links.new(out, bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = rough
    for key in ("Specular IOR Level", "Specular"):
        if key in bsdf.inputs:
            bsdf.inputs[key].default_value = 0.0
            break
    if emit > 0:
        nt.links.new(out, bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit
    m.surface_render_method = "BLENDED"
    m.use_backface_culling = False
    _mats[key] = m
    return m


# ------------------------------------------------------------------------------------------------
# Objects and the part builder
# ------------------------------------------------------------------------------------------------


def _euler(rot):
    return Euler([math.radians(a) for a in rot], "XYZ")


def empty(name, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    o = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent
    o.location = loc
    o.rotation_euler = _euler(rot)
    o.scale = (scale, scale, scale) if not isinstance(scale, (tuple, list)) else scale
    return o


class B:
    """Joins several bmesh parts (each with a material slot) into one object."""

    def __init__(self):
        self.parts = []

    def add(self, bm, m=0, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        sc = scale if isinstance(scale, (tuple, list)) else (scale, scale, scale)
        mtx = Matrix.LocRotScale(Vector(loc), _euler(rot), Vector(sc))
        bmesh.ops.transform(bm, matrix=mtx, verts=bm.verts)
        self.parts.append((bm, m))
        return self

    def build(self, name, mats, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0, smooth=False,
              shadow=True):
        out = bmesh.new()
        for bm, m in self.parts:
            tmp = bpy.data.meshes.new("tmp")
            bm.to_mesh(tmp)
            n0 = len(out.faces)
            out.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
            out.faces.ensure_lookup_table()
            for f in out.faces[n0:]:
                f.material_index = m
            bm.free()
        bmesh.ops.recalc_face_normals(out, faces=out.faces)
        mesh = bpy.data.meshes.new(name)
        out.to_mesh(mesh)
        out.free()
        for mt in mats:
            mesh.materials.append(mt)
        if smooth:
            for p in mesh.polygons:
                p.use_smooth = True
        o = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(o)
        o.parent = parent
        o.location = loc
        o.rotation_euler = _euler(rot)
        o.scale = (scale, scale, scale) if not isinstance(scale, (tuple, list)) else scale
        if not shadow:
            o.visible_shadow = False
        return o


def box(sx, sy, sz, bevel=0.02):
    return K.box(sx, sy, sz, bevel)


def cyl(r, h, seg=18, r2=None, bevel=0.0):
    return K.cyl(r, r if r2 is None else r2, h, seg, bevel)


def lathe(profile, seg=22):
    return PC.lathe(profile, seg)


def wob(bm, amt=0.03, seed=0, ax=(1, 1, 1)):
    return PC.wobble(bm, amt, seed, ax)


def tube(points, r, sides=6):
    pts = [Vector(p) for p in points]
    return K.tube(pts, r, sides)


def curl(stem, radius, thick, turns=1.15, sides=5):
    return PC.curl(stem, radius, thick, turns, sides)


def half_cyl(length, radius, seg=14, bevel=False):
    """A barrel-vault lid: an arch in YZ swept along X, flat underneath (closed)."""
    bm = bmesh.new()
    rings = []
    for x in (-length / 2, length / 2):
        ring = [bm.verts.new((x, radius * math.cos(math.pi * i / seg), radius * math.sin(math.pi * i / seg)))
                for i in range(seg + 1)]
        rings.append(ring)
    a, b = rings
    for i in range(seg):
        bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bm.faces.new((a[0], b[0], b[seg], a[seg]))  # underside
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    return bm


def poly_extrude(points_xz, thick, y0=0.0):
    """A flat plate in the XZ plane (front faces -Y) from (x, z) points."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, y0, z)) for x, z in points_xz]
    face = bm.faces.new(vs)
    res = bmesh.ops.extrude_face_region(bm, geom=[face])
    verts = [e for e in res["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, thick, 0), verts=verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def catenary(a, b, sag, n=14):
    a, b = Vector(a), Vector(b)
    pts = []
    for i in range(n + 1):
        t = i / n
        p = a.lerp(b, t)
        p.z -= sag * 4 * t * (1 - t)
        pts.append(p)
    return pts


# ------------------------------------------------------------------------------------------------
# Lettering, body text, paper tags, the Robux mark
# ------------------------------------------------------------------------------------------------


def lettering(parent, png, width, loc=(0, 0, 0), rot=0.0, tint="paper", name=None, emit=1.0,
              folder=None):
    """A lettering plane (the in-house single-stroke crooked capitals) facing -Y, centred on loc."""
    path = os.path.join(folder or LETTERS, png + ".png")
    img = load_image(path)
    w, h = img.size
    hh = width * h / w
    bm = bmesh.new()
    vs = [bm.verts.new((-width / 2, 0, -hh / 2)), bm.verts.new((width / 2, 0, -hh / 2)),
          bm.verts.new((width / 2, 0, hh / 2)), bm.verts.new((-width / 2, 0, hh / 2))]
    bm.faces.new(vs)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for lp, (u, v) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            lp[uv].uv = (u, v)
    tintc = lin(HEX.get(tint, tint))[:3] if isinstance(tint, str) else tint
    tm = image_mat("L_" + png + "_" + str(tint), path, tintc, emit=emit)
    mesh = bpy.data.meshes.new(name or png)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(tm)
    o = bpy.data.objects.new(name or png, mesh)
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent
    o.location = loc
    o.rotation_euler = (0, math.radians(rot), 0)
    o.visible_shadow = False
    return o


def ui_letter(parent, png, width, loc=(0, 0, 0), rot=0.0, tint="paper", emit=1.0):
    """A lettering word from the runtime set (assets/ui/lettering), e.g. stamp_locked."""
    return lettering(parent, png, width, loc, rot, tint, emit=emit, folder=UI_LETTERS)


def body_text(parent, text, size, loc=(0, 0, 0), colour="ink", align="LEFT", rot=0.0, italic=True,
              emit=0.0, wrap=None):
    font_path = r"C:\Windows\Fonts\georgiai.ttf" if italic else r"C:\Windows\Fonts\georgia.ttf"
    curve = bpy.data.curves.new("T", "FONT")
    if os.path.exists(font_path):
        curve.font = bpy.data.fonts.load(font_path, check_existing=True)
    curve.body = text
    curve.size = size
    curve.align_x = align
    curve.extrude = 0.0
    curve.space_line = 1.12
    m = mat("T_" + str(colour), colour, rough=0.9, grad=None, mottle=0, emit=1.0, unlit=True)
    curve.materials.append(m)
    o = bpy.data.objects.new("Text", curve)
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent
    o.location = loc
    o.rotation_euler = (math.radians(90), math.radians(rot), 0)
    o.visible_shadow = False
    return o


def paper_tag(name, parent, w, h, loc, rot=0.0, paper="paper", eyelet=True, string=0.0, bend=0.0,
              notch=0.2, emit=0.0):
    """A hand-cut luggage tag hanging in the XZ plane. `string` > 0 adds a hanging cord to the
    point (0, 0, h/2 + string) in the tag's own space. Returns the tag's root empty (origin at the
    tag's centre) for children (lettering, stamps)."""
    root = empty(name, parent, loc, (0, 0, rot))
    c = min(w * notch, h * 0.28)
    pts = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2 - c), (w / 2 - c, h / 2),
           (-w / 2 + c, h / 2), (-w / 2, h / 2 - c)]
    plate = poly_extrude(pts, 0.014)
    for v in plate.verts:
        v.co.x += 0.012 * math.sin(v.co.z * 2.3) * w
        v.co.y += bend * (v.co.x / (w / 2)) ** 2
    b = B().add(plate, 0)
    pm = mat("Paper_%s_%s" % (paper, emit), paper, rough=0.92, grad=(0.8, 1.0), mottle=0.03, emit=emit, unlit=emit > 0)
    sm = mat("PaperEdge", "paperLine", rough=0.9, grad=None, mottle=0)
    b.add(box(w * 1.02, 0.006, h * 1.02, 0.0), 1, (0, 0.016, 0))  # darker backing edge
    b.build(name + "_Plate", [pm, sm], parent=root)
    if eyelet:
        er = min(0.045, h * 0.06)
        e = B().add(PC.torus(er, er * 0.28, 14, 6), 0, (0, -0.004, h / 2 - c * 0.55 - er * 0.4), (90, 0, 0))
        e.build(name + "_Eyelet", [mat("Brass", "brass", rough=0.35, metal=0.7, grad=None, mottle=0)], parent=root)
    if string > 0:
        zt = h / 2 - c * 0.55 - 0.02
        pts3 = [Vector((0, -0.01, zt)), Vector((0.012, -0.01, zt + string / 2)), Vector((0, -0.01, zt + string))]
        s = B().add(tube(pts3, 0.008, 4), 0)
        s.build(name + "_String", [mat("String", "paperLine", rough=1, grad=None, mottle=0)], parent=root, shadow=False)
    return root


def robux_mark(parent, size, loc=(0, 0, 0), rot=0.0, face="candle"):
    """The Robux mark: a hexagon with a square cut-out (the same read as Roblox's own mark),
    modelled as a chunky enamel token with an ink rim. Unmistakable next to the word ROBUX."""
    hexa = bmesh.new()
    bmesh.ops.create_circle(hexa, cap_ends=True, radius=0.5, segments=6)
    res = bmesh.ops.extrude_face_region(hexa, geom=list(hexa.faces))
    verts = [e for e in res["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(hexa, vec=(0, 0, 0.16), verts=verts)
    bmesh.ops.recalc_face_normals(hexa, faces=hexa.faces)
    cut = box(0.3, 0.3, 0.5, 0.0)
    for obj_bm, nm in ((hexa, "RobuxHex"), (cut, "RobuxCut")):
        pass
    mesh = bpy.data.meshes.new("RobuxHex")
    hexa.to_mesh(mesh)
    hexa.free()
    cmesh = bpy.data.meshes.new("RobuxCut")
    cut.to_mesh(cmesh)
    cut.free()
    ho = bpy.data.objects.new("RobuxHex", mesh)
    co = bpy.data.objects.new("RobuxCut", cmesh)
    bpy.context.scene.collection.objects.link(ho)
    bpy.context.scene.collection.objects.link(co)
    co.rotation_euler = (0, 0, math.radians(45))
    co.location = (0, 0, 0.08)
    mod = ho.modifiers.new("cut", "BOOLEAN")
    mod.object = co
    mod.operation = "DIFFERENCE"
    dg = bpy.context.evaluated_depsgraph_get()
    final = bpy.data.meshes.new_from_object(ho.evaluated_get(dg))
    bpy.data.objects.remove(ho)
    bpy.data.objects.remove(co)
    bpy.data.meshes.remove(mesh)
    bpy.data.meshes.remove(cmesh)
    final.materials.append(mat("RobuxFace", face, rough=0.4, metal=0.25, grad=None, mottle=0, emit=0.25))
    for p in final.polygons:
        p.use_smooth = False
    o = bpy.data.objects.new("RobuxMark", final)
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent
    o.location = loc
    o.rotation_euler = (math.radians(-90), 0, math.radians(rot))
    o.scale = (size, size, size)
    # An ink rim behind it, like the lettering outline.
    rim = bmesh.new()
    bmesh.ops.create_circle(rim, cap_ends=True, radius=0.58, segments=6)
    res = bmesh.ops.extrude_face_region(rim, geom=list(rim.faces))
    verts2 = [e for e in res["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(rim, vec=(0, 0, 0.1), verts=verts2)
    rb = B().add(rim, 0)
    ro = rb.build("RobuxRim", [mat("InkRim", "ink", rough=0.9, grad=None, mottle=0)], parent=parent,
                  loc=(loc[0], loc[1] + 0.012, loc[2]), rot=(-90, 0, rot), scale=size, shadow=False)
    return o


# ------------------------------------------------------------------------------------------------
# Candles, lanterns, rope, curtains
# ------------------------------------------------------------------------------------------------


def candle(parent, loc, h=0.3, r=0.04, lit=True, seed=0, drip=True, name="Candle"):
    root = empty(name, parent, loc)
    wax = mat("Wax", "wax", rough=0.5, grad=(0.7, 1.08), mottle=0.03)
    b = B().add(K.deform(K.cyl(r, r * 0.92, h, 10), lean=(r * 0.2, 0)), 0, (0, 0, h / 2))
    if drip:
        b.add(K.blob(r * 0.55, 1, (0.9, 0.9, 1.7), 0.1, seed=seed), 0, (r * 0.85, -r * 0.2, h * 0.8))
        b.add(cyl(r * 1.05, 0.01, 10), 0, (0, 0, 0.005))
    b.build(name + "_Wax", [wax], parent=root, smooth=True)
    if lit:
        flame = B().add(K.blob(r * 0.8, 1, (0.55, 0.55, 1.5), 0.04, seed=seed), 0, (0, 0, 0))
        fo = flame.build(name + "_Flame", [glow_mat("Flame", "candle", 14)], parent=root,
                         loc=(r * 0.2, 0, h + r * 1.2), smooth=True, shadow=False)
        core = B().add(K.blob(r * 0.4, 1, (0.5, 0.5, 1.5), 0.0, seed=seed), 0, (0, 0, 0))
        core.build(name + "_Core", [glow_mat("FlameCore", "bone", 30)], parent=root,
                   loc=(r * 0.2, -r * 0.05, h + r * 1.0), smooth=True, shadow=False)
    return root


def candle_holder(parent, loc, n=3, seed=0, lit=True, scale=1.0, name="Candles"):
    """A brass dish with a cluster of drip candles (the SPOOKSIDE amber light source)."""
    root = empty(name, parent, loc, scale=scale)
    b = B().add(cyl(0.16, 0.025, 14, r2=0.13), 0, (0, 0, 0.0125))
    b.add(PC.torus(0.15, 0.012, 14, 5), 0, (0, 0, 0.03))
    b.build(name + "_Dish", [mat("Brass", "brass", rough=0.35, metal=0.7, grad=None, mottle=0)], parent=root)
    rnd = random.Random(seed)
    for i in range(n):
        a = 2 * math.pi * i / n + 0.5
        d = 0.0 if n == 1 else 0.07
        candle(root, (d * math.cos(a), d * math.sin(a), 0.02), h=rnd.uniform(0.14, 0.34), r=0.035,
               lit=lit, seed=seed + i, name=name + "_c%d" % i)
    return root


def rope(parent, a, b, sag=0.2, r=0.025, key="velvetRed", name="Rope"):
    pts = catenary(a, b, sag)
    bm = tube(pts, r, 6)
    ob = B().add(bm, 0).build(name, [mat("Rope_" + key, key, rough=0.7, grad=None, mottle=0.04, sheen=0.4)],
                               parent=parent, smooth=True)
    return ob


def stanchion(parent, loc, height=0.9, name="Stanchion"):
    root = empty(name, parent, loc)
    br = mat("Brass", "brass", rough=0.35, metal=0.7, grad=None, mottle=0)
    b = B().add(lathe([(0, 0), (0.17, 0), (0.18, 0.03), (0.12, 0.07), (0.035, 0.12), (0.03, height - 0.08),
                       (0.07, height - 0.05), (0.075, height + 0.0), (0.05, height + 0.06), (0, height + 0.07)], 14), 0)
    b.build(name + "_Post", [br], parent=root, smooth=True)
    return root


def drape(parent, loc, width, height, folds=7, sag=0.0, seed=0, key="velvet", name="Drape", flip=1):
    """A velvet curtain: a gathered sheet with soft folds, pulled back to one side."""
    nx, nz = 26, 14
    bm = bmesh.new()
    grid = []
    for j in range(nz + 1):
        row = []
        t = j / nz
        for i in range(nx + 1):
            s = i / nx
            fold = math.sin(s * folds * math.pi * 2 + seed) * (0.05 + 0.1 * t)
            # Pulled back: the hem sweeps to one side.
            sweep = flip * (0.6 * width * t * t * (1 - s * 0.3))
            x = (s - 0.5) * width * (1 - 0.34 * t) + sweep
            z = -t * height + sag * math.sin(s * math.pi) * t
            row.append(bm.verts.new((x, fold, z)))
        grid.append(row)
    for j in range(nz):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    pm = mat("Velvet_" + key, key, rough=0.9, grad=(0.3, 1.0), mottle=0.05, sheen=0.2)
    return B().add(bm, 0).build(name, [pm], parent=parent, loc=loc, smooth=True)


# ------------------------------------------------------------------------------------------------
# COINS: the SPOOKSIDE coin (reward_coin_hero): a crooked bronze disc, raised rim, teal enamel
# centre, a crooked house with a smoke Curl.
# ------------------------------------------------------------------------------------------------

COIN_R = 0.085
COIN_T = 0.034
_coin_mesh = []


def coin_mesh():
    if _coin_mesh:
        return _coin_mesh[0]
    bm = bmesh.new()
    n = 24
    t = COIN_T
    R = COIN_R

    def rad(i, k):
        a = 2 * math.pi * i / n
        return R * k * (1 + 0.05 * math.sin(2 * a + 0.7) + 0.035 * math.sin(3 * a + 1.9))

    def ring(k, z):
        return [bm.verts.new((rad(i, k) * math.cos(2 * math.pi * i / n), rad(i, k) * math.sin(2 * math.pi * i / n), z))
                for i in range(n)]

    bot = ring(1.0, -t / 2)
    top = ring(1.0, t / 2)
    rim_in = ring(0.80, t / 2)
    dish = ring(0.77, t / 2 - 0.008)
    centre = bm.verts.new((0, 0, t / 2 - 0.008))
    mats = []
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i])).material_index = 0
        bm.faces.new((top[i], top[j], rim_in[j], rim_in[i])).material_index = 0
        bm.faces.new((rim_in[i], rim_in[j], dish[j], dish[i])).material_index = 0
        bm.faces.new((dish[i], dish[j], centre)).material_index = 1
    bm.faces.new(list(reversed(bot))).material_index = 0
    # the crooked house motif (gold) with a smoke curl, on the enamel
    z0 = t / 2 - 0.008
    house = [(-0.05, -0.035), (0.05, -0.035), (0.05, 0.015), (0.0, 0.065), (-0.05, 0.015)]
    hv = [bm.verts.new((x * R / 0.085 * 0.9, y * R / 0.085 * 0.9, z0 + 0.006)) for x, y in house]
    hv0 = [bm.verts.new((x * R / 0.085 * 0.9, y * R / 0.085 * 0.9, z0)) for x, y in house]
    bm.faces.new(hv).material_index = 2
    for i in range(5):
        j = (i + 1) % 5
        bm.faces.new((hv0[i], hv0[j], hv[j], hv[i])).material_index = 2
    mesh = bpy.data.meshes.new("SS_Coin")
    bm.to_mesh(mesh)
    bm.free()
    for key, kw in (("bronze", dict(rough=0.32, metal=0.75)), ("enamel", dict(rough=0.35, metal=0.0)),
                    ("gold", dict(rough=0.3, metal=0.8))):
        mesh.materials.append(mat("Coin_" + key, key, grad=(0.75, 1.1), mottle=0.03, emit=0.22, emit_key=key, **kw))
    for p in mesh.polygons:
        p.use_smooth = abs(p.normal.z) < 0.5
    _coin_mesh.append(mesh)
    return mesh


def coin(parent, loc, rot=(0, 0, 0), scale=1.0, name="Coin"):
    o = bpy.data.objects.new(name, coin_mesh())
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent
    o.location = loc
    o.rotation_euler = _euler(rot)
    o.scale = (scale, scale, scale)
    return o


def coin_stack(parent, loc, n, seed=0, scale=1.0, lean=0.0):
    rnd = random.Random(seed)
    for i in range(n):
        coin(parent, (loc[0] + rnd.uniform(-0.006, 0.006) * scale + lean * i * 0.004, loc[1] + rnd.uniform(-0.006, 0.006) * scale,
                      loc[2] + (i + 0.5) * COIN_T * 0.96 * scale),
             (rnd.uniform(-2, 2), rnd.uniform(-2, 2), rnd.uniform(0, 360)), scale, "StackCoin")


def coin_heap(parent, centre, rx, ry, height, n, seed=0, scale=1.0, base_z=0.0):
    """A heap of loose coins: a mound (taller at the middle), each coin tilted with the slope."""
    rnd = random.Random(seed)
    for _ in range(n):
        u = rnd.random() ** 0.62
        a = rnd.uniform(0, 2 * math.pi)
        x = u * rx * math.cos(a)
        y = u * ry * math.sin(a)
        h = height * (1 - u ** 1.7)
        z = base_z + max(0.0, h) + rnd.uniform(0, 0.02) * scale
        slope = math.degrees(math.atan2(height * 1.7 * u ** 0.7, max(rx, ry))) * 0.9
        rot = (-slope * math.sin(a) + rnd.uniform(-22, 22), slope * math.cos(a) + rnd.uniform(-22, 22), rnd.uniform(0, 360))
        coin(parent, (centre[0] + x, centre[1] + y, centre[2] + z), rot, scale, "HeapCoin")


def coin_scatter(parent, centre, n, spread, seed=0, scale=1.0, z=0.0, lean_some=True):
    rnd = random.Random(seed)
    for i in range(n):
        a = rnd.uniform(0, 2 * math.pi)
        d = spread * math.sqrt(rnd.random())
        tilt = (rnd.uniform(-12, 12), rnd.uniform(-12, 12), rnd.uniform(0, 360))
        zz = z + COIN_T * 0.5 * scale
        if lean_some and rnd.random() < 0.12:
            tilt = (rnd.uniform(60, 75), 0, rnd.uniform(0, 360))
            zz = z + COIN_R * 0.9 * scale
        coin(parent, (centre[0] + d * math.cos(a), centre[1] + d * math.sin(a), centre[2] + zz), tilt, scale, "LooseCoin")


# ------------------------------------------------------------------------------------------------
# THE FIVE COIN PACKS: each a distinct physical object, quantity readable from the object.
# Local origin: the middle of its footprint on the counter top; +Z up; front faces -Y.
# ------------------------------------------------------------------------------------------------


def _cloth(name, key):
    return mat(name, key, rough=0.95, grad=(0.5, 1.1), mottle=0.07, sheen=0.3)


def _soft(name, bm, mats, parent, loc=(0, 0, 0), rot=(0, 0, 0), levels=2):
    """A soft body (cloth, sacks): smooth-shaded and subdivided at render time."""
    o = B().add(bm, 0).build(name, mats, parent=parent, loc=loc, rot=rot, smooth=True)
    mod = o.modifiers.new("Soft", "SUBSURF")
    mod.levels = 1
    mod.render_levels = levels
    return o


def _pouch_body(scale, seed, ridges=0.02):
    prof = [(0, 0.0), (0.14, 0.0), (0.27, 0.04), (0.35, 0.16), (0.34, 0.32), (0.24, 0.44), (0.12, 0.51),
            (0.09, 0.56), (0.12, 0.62), (0.21, 0.7), (0.27, 0.8), (0.22, 0.83), (0.1, 0.74), (0, 0.68)]
    bm = lathe(prof, 16)
    wob(bm, ridges, seed, (1, 1, 0.5))
    K.deform(bm, lean=(0.05, -0.02))
    bmesh.ops.scale(bm, vec=(scale, scale, scale), verts=bm.verts)
    return bm


def pack_pocket(parent, name="PACK_POCKET"):
    """POCKET (300): a tiny drawstring pouch slumped on its side of the pad, a handful of coins."""
    root = empty(name, parent)
    s = 0.62
    cloth = _cloth("Cloth_Teal", "clothTeal")
    cord = mat("Cord", "leather", rough=0.8, grad=None, mottle=0.04)
    g = empty(name + "_Grp", root, (-0.12, 0.0, 0.0), (0, 0, 10))
    _soft(name + "_Pouch", _pouch_body(s, 1), [cloth], g)
    acc = B().add(PC.torus(0.095 * s / 0.62, 0.016, 12, 5), 0, (0.0, 0.0, 0.56 * s))
    acc.add(curl(0.07, 0.07, 0.012, 1.0, 4), 0, (0.09 * s / 0.62, 0, 0.55 * s), (0, 0, 20))
    acc.add(curl(0.05, 0.05, 0.012, 0.9, 4), 0, (-0.08, -0.03, 0.56 * s), (0, 0, 200))
    acc.add(K.blob(0.025, 1, (1, 1, 1.5), 0.05, seed=3), 0, (0.0, -0.1, 0.5 * s))  # a little tassel knot
    acc.build(name + "_Tie", [cord], parent=g, smooth=True)
    coin_scatter(root, (0.14, -0.08, 0), 6, 0.22, seed=3)
    coin_stack(root, (0.22, 0.1, 0), 3, seed=4)
    coin(root, (0.02, -0.17, 0.014), (24, 6, 30), name="SpillCoin")
    coin(root, (0.1, -0.2, 0.0), (82, 0, 20), name="LeanCoin")
    return root


def pack_pouch(parent, name="PACK_POUCH"):
    """POUCH (650): a fat velvet-plum pouch, tied with a curl of cord, coins spilling from the mouth."""
    root = empty(name, parent)
    s = 1.1
    cloth = _cloth("Cloth_Plum", "clothPlum")
    cord = mat("Cord", "leather", rough=0.8, grad=None, mottle=0.04)
    g = empty(name + "_Grp", root, (-0.1, 0.1, 0.0), (0, 0, 10))
    _soft(name + "_Pouch", _pouch_body(s, 2, 0.03), [cloth], g)
    acc = B().add(PC.torus(0.1 * s, 0.022, 14, 5), 0, (0.0, 0.0, 0.56 * s))
    acc.add(curl(0.14, 0.1, 0.018, 1.1, 4), 0, (0.1, -0.05, 0.55 * s), (0, 0, 15))
    acc.add(curl(0.1, 0.08, 0.018, 1.0, 4), 0, (-0.09, -0.06, 0.55 * s), (0, 0, 195))
    acc.add(K.blob(0.035, 1, (1, 1, 1.6), 0.05, seed=5), 0, (0.0, -0.11 * s, 0.5 * s))
    acc.build(name + "_Tie", [cord], parent=g, smooth=True)
    patch = B().add(box(0.22, 0.012, 0.22, 0.004), 0, (0, 0, 0))
    patch.build(name + "_Patch", [mat("Patch", "paperShade", rough=0.95, grad=None, mottle=0.03)], parent=g,
                loc=(0.0, -0.36 * s, 0.27 * s), rot=(0, 0, 4))
    for i, (x, y, z, rx, ry) in enumerate(((0.0, -0.02, 0.9, 20, 10), (0.08, -0.08, 0.86, -40, 30), (-0.06, -0.06, 0.84, 50, 0),
                                           (0.04, -0.22, 0.5, 70, 0), (0.1, -0.32, 0.3, 40, 20))):
        coin(root, (x - 0.1 + 0.02, y + 0.1, z), (rx, ry, i * 61), name="MouthCoin")
    coin_scatter(root, (0.15, -0.3, 0), 14, 0.4, seed=11)
    coin_stack(root, (0.52, 0.0, 0), 5, seed=5)
    coin_stack(root, (0.62, -0.12, 0), 3, seed=6)
    return root


def pack_stash(parent, name="PACK_STASH"):
    """STASH (1,750): a crooked wooden lockbox, lid ajar, coins heaped to the brim, two stacks."""
    root = empty(name, parent)
    wood = mat("Wood_Lockbox", "woodWarm", rough=0.75, grad=(0.5, 1.08), mottle=0.07)
    br = mat("Brass", "brass", rough=0.35, metal=0.7, grad=None, mottle=0)
    ink = mat("InkIron", "ink", rough=0.5, metal=0.4, grad=None, mottle=0)
    w, d, h = 1.0, 0.62, 0.42
    b = B().add(K.deform(box(w, d, h, 0.025), taper=(0.97, 0.97), lean=(0.02, 0)), 0, (0, 0, h / 2))
    for dx in (-0.36, 0.36):
        b.add(box(0.08, d + 0.03, h + 0.03, 0.01), 1, (dx, 0, h / 2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.add(box(0.1, 0.1, 0.1, 0.012), 1, (sx * w / 2, sy * d / 2, 0.05))
    # three front boards, a little offset like hand-fitted planks
    for i, dz in enumerate((0.07, 0.21, 0.35)):
        b.add(box(w - 0.05, 0.02, 0.13, 0.008), 0, (0.01 * (i - 1), -d / 2 - 0.006, dz), (0, 0, 0.6 * (i - 1)))
    b.build(name + "_Box", [wood, br], parent=root, loc=(0, 0.05, 0), rot=(0, 0, -3))
    # lid ajar, hinged along the back top edge
    hinge = empty(name + "_Hinge", root, (0, 0.05 + d / 2, h), (-24, 0, -3))
    lid = B().add(K.deform(half_cyl(w, d / 2, 10), lean=(0, 0)), 0, (0, -d / 2, 0))
    lid.add(box(0.08, d + 0.03, 0.05, 0.01), 1, (-0.36, -d / 2, 0.22))
    lid.add(box(0.08, d + 0.03, 0.05, 0.01), 1, (0.36, -d / 2, 0.22))
    lid.build(name + "_Lid", [wood, br], parent=hinge, smooth=False)
    # padlock hanging open on the hasp, with a curl shackle
    lk = B().add(box(0.12, 0.05, 0.12, 0.012), 0, (0, 0, 0))
    lk.add(curl(0.08, 0.05, 0.012, 1.0, 4), 0, (0.0, 0.0, 0.06), (0, 0, 0))
    lk.build(name + "_Lock", [br], parent=root, loc=(0.0, 0.05 - d / 2 - 0.05, 0.28), rot=(0, 14, 8))
    # the heaped coins inside (a dark bronze mass hides gaps) and a heap on top
    mass = B().add(K.blob(0.34, 2, (1.38, 0.78, 0.5), 0.05, seed=3), 0, (0, 0, 0))
    mass.build(name + "_Mass", [mat("CoinMass", "bronze", rough=0.4, metal=0.6, grad=(0.35, 0.8), mottle=0.1)],
               parent=root, loc=(0, 0.05, h - 0.04), smooth=True)
    coin_heap(root, (0, 0.05, h - 0.02), 0.4, 0.22, 0.12, 52, seed=21)
    coin_stack(root, (0.78, -0.12, 0), 6, seed=7, lean=1)
    coin_stack(root, (0.9, 0.08, 0), 8, seed=8, lean=-1)
    coin_scatter(root, (0.0, -0.5, 0), 10, 0.45, seed=22)
    return root


def _r_at(prof, z):
    for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
        if z1 > z0 and z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return 0.3


def pack_haul(parent, name="PACK_HAUL"):
    """HAUL (3,750): a big heavy burlap sack, slumped and lumpy, rope-tied, a pile at its foot."""
    root = empty(name, parent)
    prof = [(0, 0.0), (0.3, 0.0), (0.62, 0.1), (0.78, 0.34), (0.74, 0.7), (0.58, 1.05), (0.36, 1.32), (0.2, 1.5),
            (0.17, 1.58), (0.26, 1.74), (0.34, 1.95), (0.28, 2.02), (0.15, 1.88), (0, 1.78)]
    bm = lathe(prof, 20)
    wob(bm, 0.06, 4, (1, 1, 0.5))
    # coins pressing against the cloth from inside: soft lumps sunk into the surface
    for i, (ang, z, r) in enumerate(((-25, 0.45, 0.24), (40, 0.62, 0.22), (-70, 0.92, 0.2), (8, 0.26, 0.22),
                                     (85, 0.5, 0.2), (-120, 0.78, 0.19), (-50, 1.2, 0.16))):
        a = math.radians(ang - 90)
        R = _r_at(prof, z) * 0.84
        bm2 = K.blob(r, 2, (1.0, 0.75, 1.15), 0.06, seed=i)
        bmesh.ops.translate(bm2, vec=(R * math.cos(a), R * math.sin(a), z), verts=bm2.verts)
        tmp = bpy.data.meshes.new("t")
        bm2.to_mesh(tmp)
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        bm2.free()
    K.deform(bm, lean=(0.12, -0.04), twist=14)
    g = empty(name + "_Grp", root, (-0.15, 0.2, 0.0), (0, 0, 6))
    canvas = _cloth("Burlap", "canvas")
    _soft(name + "_Sack", bm, [canvas], g, levels=2)
    rope_m = mat("Rope_Tan", "woodPale", rough=0.9, grad=None, mottle=0.05)
    acc = B().add(PC.torus(0.2, 0.04, 14, 5), 0, (0.05, 0.0, 1.57))
    acc.add(curl(0.2, 0.14, 0.03, 1.15, 4), 0, (0.2, -0.1, 1.6), (0, 0, 20))
    acc.add(curl(0.16, 0.12, 0.03, 1.0, 4), 0, (-0.14, -0.1, 1.58), (0, 0, 200))
    acc.add(K.blob(0.07, 1, (1, 1, 1.5), 0.05, seed=2), 0, (0.04, -0.2, 1.5))
    acc.build(name + "_Rope", [rope_m], parent=g, smooth=True)
    coin_heap(root, (0.4, -0.38, 0), 0.62, 0.42, 0.2, 60, seed=31)
    coin_scatter(root, (0.2, -0.6, 0), 12, 0.7, seed=32)
    coin_stack(root, (0.95, -0.12, 0), 10, seed=9, lean=1)
    coin_stack(root, (1.08, 0.05, 0), 7, seed=10, lean=-1)
    coin_stack(root, (0.84, 0.12, 0), 12, seed=12)
    return root


def pack_vault(parent, name="PACK_VAULT", glow=True):
    """VAULT (8,000): a huge iron-banded chest, lid thrown open, coins overflowing onto the counter."""
    root = empty(name, parent)
    wood = mat("Wood_Vault", "wood", rough=0.7, grad=(0.55, 1.15), mottle=0.07)
    wood2 = mat("Wood_Vault2", "woodWarm", rough=0.7, grad=(0.55, 1.15), mottle=0.07)
    br = mat("Brass", "brass", rough=0.35, metal=0.7, grad=None, mottle=0)
    iron = mat("InkIron", "ink", rough=0.5, metal=0.4, grad=None, mottle=0)
    w, d, h = 2.2, 1.2, 0.95
    b = B().add(K.deform(box(w, d, h, 0.04), taper=(0.96, 0.96), lean=(0.03, 0)), 0, (0, 0, h / 2))
    for i, dz in enumerate((0.1, 0.3, 0.5, 0.7, 0.88)):
        b.add(box(w - 0.06, 0.03, 0.2, 0.01), 1 if i % 2 else 0, (0.012 * (i - 2), -d / 2 - 0.01, dz), (0, 0, 0.5 * (i - 2)))
    for dx in (-0.8, 0.0, 0.8):
        b.add(box(0.14, d + 0.05, h + 0.05, 0.015), 2, (dx, 0, h / 2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.add(box(0.2, 0.2, 0.2, 0.02), 2, (sx * w / 2, sy * d / 2, 0.1))
    # an iron lock plate with a curl keyhole, front centre
    b.add(box(0.34, 0.03, 0.4, 0.01), 3, (0, -d / 2 - 0.04, 0.58))
    b.add(curl(0.12, 0.08, 0.02, 1.15, 4), 3, (0, -d / 2 - 0.07, 0.5), (0, 0, 0))
    # carved curl feet
    for sx in (-1, 1):
        b.add(curl(0.12, 0.09, 0.04, 1.0, 5), 2, (sx * (w / 2 - 0.12), -d / 2 + 0.05, -0.02), (0, 90, 0))
    b.build(name + "_Chest", [wood, wood2, iron, br], parent=root, loc=(0, 0.2, 0), rot=(0, 0, -2.5))
    hinge = empty(name + "_Hinge", root, (0, 0.2 + d / 2, h), (-118, 0, -2.5))
    lid = B().add(K.deform(half_cyl(w, d / 2, 12), lean=(0, 0)), 0, (0, -d / 2, 0))
    for dx in (-0.8, 0.0, 0.8):
        lid.add(box(0.14, d + 0.05, 0.05, 0.015), 2, (dx, -d / 2, 0.25))
    lid.add(curl(0.18, 0.12, 0.035, 1.15, 5), 3, (0, -d / 2 - 0.1, 0.5), (90, 0, 0))
    lid.build(name + "_Lid", [wood, wood2, iron, br], parent=hinge)
    mass = B().add(K.blob(0.5, 2, (2.0, 1.05, 0.62), 0.05, seed=5), 0, (0, 0, 0))
    mass.build(name + "_Mass", [mat("CoinMass", "bronze", rough=0.4, metal=0.6, grad=(0.35, 0.8), mottle=0.1)],
               parent=root, loc=(0, 0.2, h - 0.02), smooth=True)
    coin_heap(root, (0, 0.2, h - 0.01), 0.95, 0.5, 0.42, 190, seed=41)
    # the overflow down the front, and loose coins across the counter
    rnd = random.Random(42)
    for i in range(22):
        t = i / 21
        x = rnd.uniform(-0.6, 0.7)
        y = -d / 2 - 0.05 - t * 0.55 + 0.2
        z = max(0.0, (h - 0.1) * (1 - t) ** 1.7) + 0.02
        coin(root, (x, y, z), (rnd.uniform(-70, -20) * (1 - t) + rnd.uniform(-8, 8), rnd.uniform(-20, 20), rnd.uniform(0, 360)), name="Overflow")
    coin_scatter(root, (0.1, -0.7, 0), 26, 0.95, seed=43)
    coin_stack(root, (1.5, -0.2, 0), 14, seed=13, lean=1)
    coin_stack(root, (1.66, 0.0, 0), 9, seed=14)
    coin_stack(root, (-1.55, -0.3, 0), 11, seed=15, lean=-1)
    # a few coins in mid-air over the heap
    for i, (x, y, z, rx) in enumerate(((0.3, 0.1, 1.95, 60), (-0.2, 0.3, 2.2, 30), (0.55, 0.25, 2.1, 80), (-0.5, 0.1, 2.35, 10))):
        coin(root, (x, y, z), (rx, 10 * i, 40 * i), 1.0, "AirCoin")
    return root


PACKS = {
    "POCKET": dict(fn=pack_pocket, coins=300, robux=49, name_png="pack_pocket", coins_png="num_300", robux_png="num_49", mini=1.0),
    "POUCH": dict(fn=pack_pouch, coins=650, robux=99, name_png="pack_pouch", coins_png="num_650", robux_png="num_99", mini=0.8),
    "STASH": dict(fn=pack_stash, coins=1750, robux=249, name_png="pack_stash", coins_png="num_1750", robux_png="num_249", mini=0.62),
    "HAUL": dict(fn=pack_haul, coins=3750, robux=499, name_png="pack_haul", coins_png="num_3750", robux_png="num_499", mini=0.36),
    "VAULT": dict(fn=pack_vault, coins=8000, robux=999, name_png="pack_vault", coins_png="num_8000", robux_png="num_999", mini=0.3),
}
