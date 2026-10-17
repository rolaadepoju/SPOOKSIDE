"""Patchwork UV + painted bake (background Blender only), the Vampire bake method.

  blender -b --factory-startup art/blender/monsters/patchwork/default/SS_Patchwork_Mesh.blend \
      --python tools/blender/patchwork/bake_patchwork.py

Outputs art/textures/patchwork/default/SS_Patchwork_Default_{Color 1024, Roughness 512, Eyes 256}.png and wires
M_Patchwork_Default_Body / M_Patchwork_Default_Eyes. Method: smart-project UVs on the low mesh, a 2x Catmull-Clark
copy painted by a shader (flat palette from `Col`, large-form value gradient, painted cavity and warm edge light from
pointiness, cool undersides, hue drift, a faint woven-cloth lattice on cloth, painted wood grain and chipped edges
on wood, bright worn metal), baked selected-to-active; AO baked SEPARATELY on the low mesh and multiplied in.
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import patchwork_design as pd  # noqa: E402

sys.path.insert(0, os.path.join(pd.REPO, "tools", "blender", "vampire"))
import bake_vampire as bk  # noqa: E402

TEX_DIR = os.path.join(pd.REPO, "art", "textures", "patchwork", "default")
bk.TEX_DIR = TEX_DIR
BODY, EYES = "SS_Patchwork_Default_Body", "SS_Patchwork_Default_Eyes"
ROUGH = {"cloth_a": 0.8, "cloth_b": 0.8, "cloth_c": 0.8, "head": 0.74, "cream": 0.76, "wood": 0.5, "metal": 0.36, "thread": 0.62, "eyes": 0.4, "seam": 0.55, "mouth": 0.6}
EYE_GLOW = (1.0, 0.36, 0.03)  # saturated ember amber (sRGB about #FFA230 in the Workbench shelf)


BLUSH = tuple(pd.xform(pd.HEAD_C, pd.HEAD_ROT) @ pd.Vector((1.05, -1.1, -0.05)))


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
    x, y, z = sep.outputs
    col = g.node("ShaderNodeAttribute", attribute_name="Col").outputs["Color"]
    mk = g.node("ShaderNodeAttribute", attribute_name="Mask")
    msep = g.node("ShaderNodeSeparateColor")
    nt.links.new(mk.outputs["Color"], msep.inputs[0])
    cloth, wood, metal = msep.outputs[0], msep.outputs[1], msep.outputs[2]

    base = col
    vert = g.math("ADD", 0.34, g.math("MULTIPLY", g.smooth(z, 0.2, 6.2), 0.66))  # darker low, lighter high
    base = g.mix(base, (0.0, 0.0, 0.0), g.math("SUBTRACT", 1.0, vert))
    # cloth: a faint woven lattice (three crossing sines, so every facing shows a weave) plus soft stuffing puckers
    w = g.math("ADD", g.math("ADD", g.math("SINE", g.math("MULTIPLY", x, 46.0)), g.math("SINE", g.math("MULTIPLY", y, 46.0))), g.math("SINE", g.math("MULTIPLY", z, 46.0)))
    weave = g.smooth(w, -1.8, 1.8)
    cloth_tone = g.mix((0.9, 0.9, 0.92), (1.08, 1.06, 1.03), weave)
    base = g.mix(base, cloth_tone, g.math("MULTIPLY", cloth, 0.55), "MULTIPLY")
    # wood: vertical grain (stretched noise) and a faint warm/cool plank drift
    comb = g.node("ShaderNodeCombineXYZ")
    nt.links.new(g.math("MULTIPLY", x, 7.0), comb.inputs[0])
    nt.links.new(g.math("MULTIPLY", y, 7.0), comb.inputs[1])
    nt.links.new(g.math("MULTIPLY", z, 0.9), comb.inputs[2])
    grain = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    grain.inputs["Scale"].default_value = 1.6
    grain.inputs["Detail"].default_value = 2.0
    nt.links.new(comb.outputs[0], grain.inputs["Vector"])
    wood_tone = g.mix((0.78, 0.74, 0.72), (1.2, 1.1, 1.0), grain.outputs["Fac"])
    base = g.mix(base, wood_tone, g.math("MULTIPLY", wood, 0.8), "MULTIPLY")
    shade = base
    pt = geo.outputs["Pointiness"]
    cavity = g.smooth(pt, 0.52, 0.3)
    shade = g.mix(shade, g.mix(shade, (0.1, 0.05, 0.12), 0.5), cavity)  # painted cavity: edges darken into the seams
    ridge = g.smooth(pt, 0.54, 0.72)
    shade = g.mix(shade, (1.45, 1.18, 0.95), g.math("MULTIPLY", ridge, 0.3), "MULTIPLY")  # warm edge light
    # chipped paint: wood edges and metal edges catch a light scuff
    scuff = g.math("MULTIPLY", ridge, g.math("ADD", g.math("MULTIPLY", wood, 0.45), g.math("MULTIPLY", metal, 0.7)))
    shade = g.mix(shade, (1.6, 1.45, 1.25), g.math("MULTIPLY", scuff, 0.5), "MULTIPLY")
    nz = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nz.inputs[0])
    top = g.math("MULTIPLY", g.smooth(nz.outputs[2], 0.3, 0.95), 0.6)
    under = g.math("MULTIPLY", g.smooth(nz.outputs[2], -0.1, -0.9), 0.35)  # cool, darker undersides
    lit = g.mix(shade, (1.55, 1.25, 1.0), top, "MULTIPLY")
    lit = g.mix(lit, (0.62, 0.62, 0.85), under, "MULTIPLY")
    n1 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n1.inputs["Scale"].default_value = 1.5
    n1.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])
    tint = g.mix((0.88, 0.95, 1.12), (1.12, 1.0, 0.88), n1.outputs["Fac"])
    lit = g.mix(lit, tint, 0.38, "MULTIPLY")
    # hue drift between cushions (belly cooler, chest/shoulders warmer) and a strong value ramp (light head/shoulders)
    drift = g.mix((0.9, 0.95, 1.1), (1.1, 1.0, 0.92), g.smooth(z, 1.4, 3.0))
    lit = g.mix(lit, drift, g.math("MULTIPLY", cloth, 0.5), "MULTIPLY")
    lift = g.mix((0.76, 0.74, 0.84), (1.24, 1.18, 1.08), g.smooth(z, 0.3, 6.2))
    lit = g.mix(lit, lift, 0.85, "MULTIPLY")
    # crooked rosy-plum cheek flush on the +X cheek
    vm = g.node("ShaderNodeVectorMath", operation="DISTANCE")
    nt.links.new(tc.outputs["Object"], vm.inputs[0])
    vm.inputs[1].default_value = BLUSH
    flush = g.math("MULTIPLY", g.math("SUBTRACT", 1.0, g.smooth(vm.outputs["Value"], 0.12, 0.62)), cloth)
    lit = g.mix(lit, (1.5, 0.66, 0.86), g.math("MULTIPLY", flush, 0.85), "MULTIPLY")
    # warm amber glow painted around the crooked seam and the stitches (the seams glow)
    glow = g.node("ShaderNodeAttribute", attribute_name="glow").outputs["Fac"]
    lit = g.mix(lit, (1.1, 0.5, 0.08), g.math("MULTIPLY", g.math("MULTIPLY", glow, glow), g.math("MULTIPLY", cloth, 0.7)), "ADD")
    nt.links.new(lit, emit.inputs["Color"])
    return mat


def subdivided_copy(body):
    tmp = body.copy()
    tmp.data = body.data.copy()
    bpy.context.scene.collection.objects.link(tmp)
    sub = tmp.modifiers.new("sub", "SUBSURF")
    sub.levels = sub.render_levels = bk.SUBDIV
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    tmp.modifiers.clear()
    old = tmp.data
    tmp.data = me
    bpy.data.meshes.remove(old)
    tmp.name = "SS_Patchwork_HiRes"
    # painted amber halo: smooth point attribute `glow` = falloff of the distance to the seam-thread part
    from mathutils import Vector, kdtree

    sid = pd.PARTS.index("seam")
    part = body.data.attributes["part"].data
    sv = {vi for poly in body.data.polygons if part[poly.index].value == sid for vi in poly.vertices}
    kd = kdtree.KDTree(len(sv))
    for i, vi in enumerate(sv):
        kd.insert(body.data.vertices[vi].co, i)
    kd.balance()
    gl = me.attributes.new("glow", "FLOAT", "POINT")
    for v in me.vertices:
        d = kd.find(v.co)[2]
        gl.data[v.index].value = max(0.0, 1.0 - d / 0.5) ** 1.5
    print("HI-RES", len(me.polygons), "polys")
    return tmp


def bake_roughness(low, size):
    me = low.data
    part = me.attributes["part"].data
    col = me.color_attributes.new("rough_col", "FLOAT_COLOR", "CORNER")
    for poly in me.polygons:
        r = ROUGH[pd.PARTS[part[poly.index].value]]
        for li in poly.loop_indices:
            col.data[li].color = (r, r, r, 1.0)
    target = bk.new_image("rough_raw", size)
    mat = bpy.data.materials.new("SS_BakeRough")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "rough_col"
    nt.links.new(attr.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = target
    nt.nodes.active = tex
    me.materials.clear()
    me.materials.append(mat)
    px = bk.bake_to(low, target)
    px[..., 3] = 1.0
    me.materials.clear()
    me.color_attributes.remove(me.color_attributes["rough_col"])
    return bk.save_png("SS_Patchwork_Default_Roughness", np.clip(px, 0, 1), size, linear=True)


def main():
    if not bpy.app.background:
        raise SystemExit("bake_patchwork.py: run in background Blender only")
    os.makedirs(TEX_DIR, exist_ok=True)
    body, eyes = bpy.data.objects[BODY], bpy.data.objects[EYES]
    for o in (body, eyes):
        o.data.materials.clear()
    bk.unwrap(body, 0.003)
    bk.unwrap(eyes, 0.02)
    hi = subdivided_copy(body)
    hi.data.materials.append(hi_material())
    body.data.materials.clear()
    target = bk.new_image("color_raw", 1024)
    body.data.materials.append(bk.low_target_material(target))
    color = bk.bake_to(body, target, "EMIT", samples=8, selected=hi)
    body.data.materials.clear()
    bpy.data.objects.remove(hi, do_unlink=True)
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    ao_big = bk.bake_ao(body, 0.75, 96)
    ao_tight = bk.bake_ao(body, 0.16, 96)
    shade = (0.42 + 0.58 * ao_big[..., :1]) * (0.74 + 0.26 * ao_tight[..., :1])
    color[..., :3] *= shade
    rgb = bk.to_srgb(color[..., :3])
    color = np.concatenate([np.clip(rgb, 0, 1), np.ones_like(color[..., :1])], axis=-1)
    color_img = bk.save_png("SS_Patchwork_Default_Color", color, 1024)
    rough_img = bake_roughness(body, 512)
    # eyes: saturated ember amber plates, a lighter amber toward the top rim
    eyes.data.materials.clear()
    et = bk.new_image("eyes_raw", 256)
    mat = bpy.data.materials.new("SS_BakeEyes")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = bk.Graph(nt)
    out = g.node("ShaderNodeOutputMaterial")
    em = g.node("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    tc = g.node("ShaderNodeTexCoord")
    sep = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    nt.links.new(g.mix(EYE_GLOW, (1.0, 0.5, 0.06), g.smooth(sep.outputs[2], 4.4, 5.9)), em.inputs["Color"])
    tex = g.node("ShaderNodeTexImage")
    tex.image = et
    nt.nodes.active = tex
    eyes.data.materials.append(mat)
    ec = bk.bake_to(eyes, et)
    ec = np.concatenate([np.clip(bk.to_srgb(ec[..., :3]), 0, 1), np.ones_like(ec[..., :1])], axis=-1)
    eye_img = bk.save_png("SS_Patchwork_Default_Eyes", ec, 256)
    eyes.data.materials.clear()
    body.data.materials.append(bk.final_material("M_Patchwork_Default_Body", color_img, rough_img))
    eyes.data.materials.append(bk.final_material("M_Patchwork_Default_Eyes", eye_img, emissive=True))
    for m in [m for m in bpy.data.materials if m.name.startswith("SS_Bake")]:
        bpy.data.materials.remove(m)
    for i in [i for i in bpy.data.images if i.name.endswith("_raw")]:
        bpy.data.images.remove(i)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, eye_img.filepath)


if __name__ == "__main__":
    main()
