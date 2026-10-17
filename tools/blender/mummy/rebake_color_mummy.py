"""Mummy colour-map texture side pass (background Blender only).

  blender -b --factory-startup --python tools/blender/mummy/rebake_color_mummy.py

Re-bakes ONLY art/textures/mummy/default/SS_Mummy_Default_Color.png on the existing UVs of SS_Mummy_Mesh.blend (geometry,
UVs, roughness and eyes are untouched; SS_Mummy_Default.blend shares the same image file). Goals: less wood-grain and less
monochrome tan. The dense bake source (the same parametric surface at res 3) is repainted before baking:
  - the long continuous plum groove stripes become warm umber and broken into short stretches (no continuous dark stripes)
  - a gentle hue shift between neighbouring bandage bands (smooth, from the band phase)
  - a lit lip along the upper edge of every band, a soft cast shadow under the overlap
  - warm cream on top planes, cooler grey-ochre undersides (instead of plum)
  - the frayed prongs of the loose ends painted as cream threads with darker thread tips
Reuses the UV unwrap, AO bake, sRGB conversion and PNG saving of bake_mummy.py.
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bake_mummy as bk  # noqa: E402
import build_mummy as bm  # noqa: E402

PRONGS = [(-1.12, -1.48, 1.84), (-0.92, -1.48, 1.84), (2.47, -0.92, 1.12), (2.47, -0.92, 1.31), (-1.62, -0.60, 0.54), (-1.62, -0.40, 0.54)]
lerp = bm.lerp
mixc = bm.mixc
sstep = bm.sstep


def lum(c):
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def repaint(hi):
    me = hi.data
    col = me.attributes["Col"].data
    pa = me.attributes["part"].data
    vpart = {}
    for poly in me.polygons:
        for vi in poly.vertices:
            vpart[vi] = bm.PARTS[pa[poly.index].value]
    ochre = mixc(bm.C["linen"], bm.C["shade"], 0.4)
    umber = bm.lin("#8A6440")
    warm_a, warm_b = (1.06, 1.0, 0.88), (0.95, 1.0, 1.07)
    for v in me.vertices:
        part = vpart.get(v.index)
        if part not in ("body", "limb", "tail"):
            continue
        c = tuple(col[v.index].color)[:3]
        g = sstep(0.26, 0.06, lum(c))
        p = v.co
        n = noise.noise(p * 3.1 + Vector((2.0, 5.0, 1.0))) * 0.5 + 0.5
        stretch = sstep(0.4, 0.62, n)
        c = mixc(c, ochre, g)
        c = mixc(c, umber, g * stretch * 0.55)
        # band phase (exact for the belly wrap, approximate elsewhere) -> smooth hue shift between neighbours
        if part == "body" and ((p.x / 1.75) ** 2 + ((p.y - 0.1) / 1.65) ** 2 + ((p.z - 2.72) / 1.6) ** 2) < 1.15:
            th = math.atan2(p.y - 0.1, p.x)
            wob = 0.28 * math.sin(2 * th + 1.7 * p.z) + 0.12 * math.sin(3 * th - 0.5)
            ph = (4.2 - p.z) / 0.75 + 3.0 * th / math.tau + wob
        elif part == "tail":
            ph = (p.y + p.z) * 1.4
        else:
            ph = p.z * 1.5 + math.atan2(p.y, p.x - (2.3 if p.x > 0 else -2.3 if p.x < -1.3 else 0.0)) * 0.6
        t = 0.5 + 0.5 * math.sin(math.pi * ph)
        tint = mixc(warm_a, warm_b, t)
        c = tuple(c[i] * lerp(1.0, tint[i], 0.8) for i in range(3))
        col[v.index].color = (*c, 1.0)
    # frayed prongs: cream threads with darker thread tips
    parent = list(range(len(me.vertices)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for e in me.edges:
        ra, rb = find(e.vertices[0]), find(e.vertices[1])
        if ra != rb:
            parent[ra] = rb
    groups = {}
    for v in me.vertices:
        groups.setdefault(find(v.index), []).append(v.index)
    painted = 0
    for vs in groups.values():
        ctr = sum((me.vertices[i].co for i in vs), Vector()) / len(vs)
        if min((ctr - Vector(q)).length for q in PRONGS) > 0.2 or len(vs) > 4000:
            continue
        lo = Vector((min(me.vertices[i].co[k] for i in vs) for k in range(3)))
        hi_ = Vector((max(me.vertices[i].co[k] for i in vs) for k in range(3)))
        ext = hi_ - lo
        ax = max(range(3), key=lambda k: ext[k])
        cross = [k for k in range(3) if k != ax]
        cream = bm.lin("#FBEBC6")
        thread = bm.lin("#A57A4C")
        for i in vs:
            q = me.vertices[i].co
            u = (q[ax] - lo[ax]) / max(ext[ax], 1e-4)
            ends = max(sstep(0.7, 1.0, u), sstep(0.3, 0.0, u))
            streak = 0.5 + 0.5 * math.sin((q[cross[0]] * 55.0 + q[cross[1]] * 31.0))
            cc = mixc(cream, thread, 0.5 * streak * (0.3 + 0.7 * ends) + 0.3 * ends)
            col[i].color = (*cc, 1.0)
        painted += 1
    print("REPAINT prongs painted", painted)


def hi_material():
    mat = bpy.data.materials.new("SS_BakeHi")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = bk.Graph(nt)
    out = g.node("ShaderNodeOutputMaterial")
    emit = g.node("ShaderNodeEmission")
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    geo = g.node("ShaderNodeNewGeometry")
    tc = g.node("ShaderNodeTexCoord")
    sep = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    z = sep.outputs[2]
    col = g.node("ShaderNodeAttribute", attribute_name="Col").outputs["Color"]
    hs = g.node("ShaderNodeHueSaturation")
    hs.inputs["Saturation"].default_value = 1.08
    g.feed(hs.inputs["Color"], col)
    base = hs.outputs["Color"]
    vert = g.math("ADD", 0.8, g.math("MULTIPLY", g.smooth(z, 0.2, 6.2), 0.2))
    base = g.mix(base, (0.0, 0.0, 0.0), g.math("SUBTRACT", 1.0, vert), "MIX")
    pt = geo.outputs["Pointiness"]
    # soft cast shadow under the overlap: wide, warm grey-ochre, not black
    cavity = g.smooth(pt, 0.5, 0.38)
    shade = g.mix(base, (0.6, 0.52, 0.46), g.math("MULTIPLY", cavity, 0.55), "MULTIPLY")
    # lit lip along the upper edge of every band
    ridge = g.smooth(pt, 0.53, 0.7)
    shade = g.mix(shade, (1.55, 1.3, 1.0), g.math("MULTIPLY", ridge, 0.55), "MULTIPLY")
    nz = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nz.inputs[0])
    top = g.math("MULTIPLY", g.smooth(nz.outputs[2], 0.25, 0.9), 0.7)
    under = g.math("MULTIPLY", g.smooth(nz.outputs[2], -0.05, -0.85), 0.5)
    lit = g.mix(shade, (1.5, 1.24, 0.92), top, "MULTIPLY")  # warm cream on the top planes
    lit = g.mix(lit, (0.74, 0.72, 0.72), under, "MULTIPLY")  # cooler grey-ochre undersides
    n1 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n1.inputs["Scale"].default_value = 1.5
    n1.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])
    tint = g.mix((0.93, 0.96, 1.06), (1.08, 1.01, 0.9), n1.outputs["Fac"])
    lit = g.mix(lit, tint, 0.3, "MULTIPLY")
    nt.links.new(lit, emit.inputs["Color"])
    return mat


def main():
    if not bpy.app.background:
        raise SystemExit("rebake_color_mummy.py: background Blender only")
    bpy.ops.wm.open_mainfile(filepath=bm.OUT_FINAL)
    body = bpy.data.objects[bm.BODY]
    old_mats = list(body.data.materials)
    hi_body, hi_eyes = bm.build(bk.HI_RES, clear=False, suffix="_Hi")
    bpy.data.objects.remove(hi_eyes, do_unlink=True)
    repaint(hi_body)
    hi_body.data.materials.append(hi_material())
    target = bk.new_image("color_raw", 1024)
    body.data.materials.clear()
    body.data.materials.append(bk.low_target_material(target))
    color = bk.bake_to(body, target, "EMIT", samples=4, selected=hi_body)
    body.data.materials.clear()
    bpy.data.objects.remove(hi_body, do_unlink=True)
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    ao_big = bk.bake_ao(body, 0.8, 96)
    ao_tight = bk.bake_ao(body, 0.16, 96)
    shade = (0.55 + 0.45 * ao_big[..., :1]) * (0.8 + 0.2 * ao_tight[..., :1])
    color[..., :3] *= shade
    rgb = bk.to_srgb(color[..., :3])
    color = np.concatenate([np.clip(rgb, 0, 1), np.ones_like(color[..., :1])], axis=-1)
    bk.save_png("SS_Mummy_Default_Color", color, 1024)
    print("REBAKED", os.path.join(bk.TEX_DIR, "SS_Mummy_Default_Color.png"))
    # nothing else is saved: the .blend files reference the shared image by relative path


if __name__ == "__main__":
    main()
