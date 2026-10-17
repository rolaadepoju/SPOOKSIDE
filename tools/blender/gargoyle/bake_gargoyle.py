"""Gargoyle UV + painted bake (background Blender only), the Vampire bake method.

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Mesh.blend \
      --python tools/blender/gargoyle/bake_gargoyle.py

Run after build_gargoyle.py. Outputs (2 materials, the same set as the shipped monsters):
  art/textures/gargoyle/default/SS_Gargoyle_Default_Color.png      1024^2 sRGB, material M_Gargoyle_Default_Body
  art/textures/gargoyle/default/SS_Gargoyle_Default_Roughness.png   512^2 linear, same material
  art/textures/gargoyle/default/SS_Gargoyle_Default_Eyes.png        256^2, material M_Gargoyle_Default_Eyes (emissive)

Method: the 5k triangle body is UV unwrapped (smart project); the voxel-remeshed hi mesh (build_gargoyle.hi_object,
about 96k faces, the very surface the low mesh was decimated from) is painted by a shader and baked selected-to-active
onto the low UVs. The paint: a large-form vertical value gradient, painted cavity and warm edge light from
pointiness, pale chipped paint on convex edges, cool undersides, low-frequency hue and value drift, soft strata, a
restrained teal moss cap and shoulder patch, painted amber cracks and the crooked mouth (3D masks written as
point attributes: see paint_masks). AO is baked SEPARATELY on the low mesh and multiplied in. Roughness by part.
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
import blockout_gargoyle as bg  # noqa: E402
import bake_vampire as bk  # noqa: E402
import build_gargoyle as bgl  # noqa: E402

TEX_DIR = os.path.join(bg.REPO, "art", "textures", "gargoyle", "default")
bk.TEX_DIR = TEX_DIR
BODY, EYES = bgl.BODY, bgl.EYES
EYE_GLOW = (1.0, 0.45, 0.04)


def lin(h):
    return bg.hex_to_linear(h)[:3]


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def seg_dist(pu, pv, pts):
    """Distance in 2D from (pu, pv) arrays to a polyline."""
    best = np.full(pu.shape, 1e9)
    for (au, av), (bu, bv) in zip(pts, pts[1:]):
        ex, ey = bu - au, bv - av
        t = np.clip(((pu - au) * ex + (pv - av) * ey) / (ex * ex + ey * ey), 0, 1)
        d = np.hypot(pu - (au + t * ex), pv - (av + t * ey))
        best = np.minimum(best, d)
    return best


def surface_mask(co, nrm, spec, w0, w1):
    n0, pts = spec
    n0 = np.array(n0, dtype=np.float32)
    if n0[1] != 0:
        pu, pv = co[:, 0], co[:, 2]
    else:
        pu, pv = co[:, 1], co[:, 2]
    # a hand-drawn wobble so the lines are not ruler straight
    wob = 0.018 * np.sin(pv * 11.0 + pu * 5.0)
    d = seg_dist(pu, pv, pts) + wob
    return (1.0 - ss(w0, w1, d)) * ss(0.35, 0.7, nrm @ n0)


def paint_masks(hi, groups):
    """Write the point attributes the hi-res shader reads: wingm, mossm, crackm, mouthm, chipm."""
    me = hi.data
    n = len(me.vertices)
    co = np.empty(n * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(n, 3)
    nrm = np.empty(n * 3, dtype=np.float32)
    me.vertex_normals.foreach_get("vector", nrm)
    nrm = nrm.reshape(n, 3)
    trees = bgl.group_bvhs(groups)
    from mathutils import Vector

    wingm = np.zeros(n, dtype=np.float32)
    for i in range(n):
        wingm[i] = 1.0 if bgl.nearest_group(trees, Vector(co[i])).startswith("wing") else 0.0
    # chip prims (horns, toes, knuckle chips): pale where the surface hugs them
    import bmesh
    from mathutils.bvhtree import BVHTree

    cb = bgl.join_groups(groups, lambda g, p: p == "chip")
    bmesh.ops.triangulate(cb, faces=cb.faces)
    ct = BVHTree.FromBMesh(cb)
    cb.free()
    chip = np.zeros(n, dtype=np.float32)
    for i in range(n):
        h = ct.find_nearest(Vector(co[i]))
        chip[i] = 1.0 - ss(0.02, 0.1, h[3]) if h[0] is not None else 0.0
    x, y, z = co[:, 0], co[:, 1], co[:, 2]
    q = ((x + 0.35) / 0.95) ** 2 + ((y + 0.1) / 0.85) ** 2
    moss = ss(1.35, 0.8, q) * ss(4.95, 5.12, z) * ss(0.2, 0.6, nrm[:, 2])
    q2 = ((x + 1.75) / 0.55) ** 2 + ((y - 0.2) / 0.5) ** 2
    moss = np.maximum(moss, ss(1.3, 0.75, q2) * ss(3.7, 3.85, z) * ss(0.4, 0.8, nrm[:, 2]))
    crack = np.zeros(n, dtype=np.float32)
    for spec in bg.CRACKS:
        crack = np.maximum(crack, surface_mask(co, nrm, spec, 0.03, 0.07))
    mouth = surface_mask(co, nrm, bg.MOUTH, 0.035, 0.075)
    for name, arr in (("wingm", wingm), ("mossm", moss), ("crackm", crack), ("mouthm", mouth), ("chipm", chip)):
        at = me.attributes.new(name, "FLOAT", "POINT")
        at.data.foreach_set("value", arr.astype(np.float32))
    print("MASKS wing", float(wingm.mean()), "moss", float(moss.mean()), "crack", float(crack.mean()))


def hi_material(mode):
    mat = bpy.data.materials.new("SS_BakeHi_" + mode)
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

    def attr(name):
        return g.node("ShaderNodeAttribute", attribute_name=name).outputs["Fac"]

    wingm, mossm, crackm, mouthm, chipm = (attr(a) for a in ("wingm", "mossm", "crackm", "mouthm", "chipm"))
    pt = geo.outputs["Pointiness"]

    if mode == "rough":
        r = g.mix((0.78, 0.78, 0.78), (0.82, 0.82, 0.82), wingm)
        r = g.mix(r, (0.93, 0.93, 0.93), mossm)
        chip_edge = g.math("MULTIPLY", g.smooth(pt, 0.56, 0.62), 0.8)
        r = g.mix(r, (0.6, 0.6, 0.6), g.math("MAXIMUM", chipm, chip_edge))
        r = g.mix(r, (0.5, 0.5, 0.5), crackm)
        r = g.mix(r, (0.45, 0.45, 0.45), mouthm)
        nt.links.new(r, emit.inputs["Color"])
        return mat

    # ---- base colour: plum-grey stone, a vertical value gradient (darker low, lighter high), darker bluer wings
    stone = g.mix(lin("#54496B"), lin("#A89DBA"), g.smooth(z, 0.1, 5.8))
    wingc = g.mix(lin("#453D5E"), lin("#7C7196"), g.smooth(z, 1.4, 6.3))
    base = g.mix(stone, wingc, wingm)
    # soft strata (horizontal layers, wobbled) and a broad hue/value drift: hand-painted, not grain
    nz = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    nz.inputs["Scale"].default_value = 1.5
    nz.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    tint = g.mix((0.86, 0.96, 1.1), (1.12, 1.0, 0.88), nz.outputs["Fac"])
    base = g.mix(base, tint, 0.5, "MULTIPLY")
    n2 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n2.inputs["Scale"].default_value = 3.5
    n2.inputs["Detail"].default_value = 2.0
    nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])
    strata = g.math("SINE", g.math("ADD", g.math("MULTIPLY", z, 9.0), g.math("MULTIPLY", n2.outputs["Fac"], 5.0)))
    base = g.mix(base, g.mix((0.9, 0.9, 0.94), (1.1, 1.08, 1.04), g.smooth(strata, -1.0, 1.0)), 0.55, "MULTIPLY")
    # moss: teal with a plum-teal depth, only where the mask says
    n3 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n3.inputs["Scale"].default_value = 6.0
    nt.links.new(tc.outputs["Object"], n3.inputs["Vector"])
    moss = g.mix(lin("#28604F"), lin("#58A68A"), n3.outputs["Fac"])
    base = g.mix(base, moss, g.smooth(mossm, 0.25, 0.75))
    # ---- light: painted cavity, warm edge light, top light, cool undersides
    shade = base
    cavity = g.smooth(pt, 0.5, 0.33)
    shade = g.mix(shade, g.mix(shade, (0.0, 0.0, 0.0), 0.32), cavity)
    ridge = g.smooth(pt, 0.54, 0.7)
    shade = g.mix(shade, (1.5, 1.2, 0.95), g.math("MULTIPLY", ridge, 0.3), "MULTIPLY")
    nzz = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nzz.inputs[0])
    top = g.math("MULTIPLY", g.smooth(nzz.outputs[2], 0.3, 0.95), 0.6)
    under = g.math("MULTIPLY", g.smooth(nzz.outputs[2], -0.1, -0.9), 0.38)
    lit = g.mix(shade, (1.5, 1.22, 1.0), top, "MULTIPLY")
    lit = g.mix(lit, (0.6, 0.62, 0.88), under, "MULTIPLY")
    # ---- pale chipped paint on convex edges and on the chip pieces (horns, toes, knuckle)
    n4 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n4.inputs["Scale"].default_value = 11.0
    n4.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], n4.inputs["Vector"])
    chip_edge = g.math(
        "MULTIPLY", g.smooth(pt, 0.57, 0.63), g.smooth(n4.outputs["Fac"], 0.5, 0.58)
    )
    chip_all = g.math("MAXIMUM", g.math("MULTIPLY", chip_edge, g.math("SUBTRACT", 1.0, mossm)), g.math("MULTIPLY", chipm, 0.85))
    pale = g.mix(lin("#BDB4C7"), (0.9, 0.82, 0.7), g.math("MULTIPLY", top, 0.5))
    lit = g.mix(lit, pale, g.math("MULTIPLY", chip_all, 0.85))
    # ---- painted details: amber cracks (lighter core) and the crooked ink mouth
    crack_col = g.mix(lin("#E58A22"), lin("#FFD98A"), g.smooth(crackm, 0.55, 1.0))
    lit = g.mix(lit, crack_col, g.smooth(crackm, 0.15, 0.55))
    lit = g.mix(lit, lin("#1A1224"), g.smooth(mouthm, 0.2, 0.6))
    nt.links.new(lit, emit.inputs["Color"])
    return mat


def bake_hi(low, hi, image, mode, samples=8):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    bk_ = scene.render.bake
    bk_.margin = 8
    bk_.use_selected_to_active = True
    bk_.cage_extrusion = 0.12
    bk_.max_ray_distance = 0.3
    hi.data.materials.clear()
    hi.data.materials.append(hi_material(mode))
    low.data.materials.clear()
    low.data.materials.append(bk.low_target_material(image))
    bpy.ops.object.select_all(action="DESELECT")
    hi.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type="EMIT")
    low.data.materials.clear()
    return np.array(image.pixels[:], dtype=np.float32).reshape(image.size[1], image.size[0], 4)


def main():
    if not bpy.app.background:
        raise SystemExit("bake_gargoyle.py: run in background Blender only")
    os.makedirs(TEX_DIR, exist_ok=True)
    body, eyes = bpy.data.objects[BODY], bpy.data.objects[EYES]
    for o in (body, eyes):
        o.data.materials.clear()
    bk.unwrap(body, 0.004)
    bk.unwrap(eyes, 0.02)
    hi, groups = bgl.hi_object()
    paint_masks(hi, groups)
    # colour
    target = bk.new_image("color_raw", 1024)
    color = bake_hi(body, hi, target, "color", samples=8)
    # roughness
    rt = bk.new_image("rough_raw", 512)
    rough = bake_hi(body, hi, rt, "rough", samples=1)
    bpy.data.objects.remove(hi, do_unlink=True)
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    ao_big = bk.bake_ao(body, 0.75, 64)
    ao_tight = bk.bake_ao(body, 0.16, 64)
    shade = (0.45 + 0.55 * ao_big[..., :1]) * (0.76 + 0.24 * ao_tight[..., :1])
    color[..., :3] *= shade
    rgb = bk.to_srgb(color[..., :3])
    color = np.concatenate([np.clip(rgb, 0, 1), np.ones_like(color[..., :1])], axis=-1)
    color_img = bk.save_png("SS_Gargoyle_Default_Color", color, 1024)
    rough[..., 3] = 1.0
    rough_img = bk.save_png("SS_Gargoyle_Default_Roughness", np.clip(rough, 0, 1), 512, linear=True)
    # eyes: saturated ember amber plates with a lighter centre (carved light)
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
    glow = g.mix(EYE_GLOW, (1.0, 0.82, 0.3), g.smooth(sep.outputs[2], 4.4, 4.62))
    nt.links.new(glow, em.inputs["Color"])
    tex = g.node("ShaderNodeTexImage")
    tex.image = et
    nt.nodes.active = tex
    eyes.data.materials.append(mat)
    ec = bk.bake_to(eyes, et)
    ec = np.concatenate([np.clip(bk.to_srgb(ec[..., :3]), 0, 1), np.ones_like(ec[..., :1])], axis=-1)
    eye_img = bk.save_png("SS_Gargoyle_Default_Eyes", ec, 256)
    eyes.data.materials.clear()
    body.data.materials.append(bk.final_material("M_Gargoyle_Default_Body", color_img, rough_img))
    eyes.data.materials.append(bk.final_material("M_Gargoyle_Default_Eyes", eye_img, emissive=True))
    for m in [m for m in bpy.data.materials if m.name.startswith("SS_Bake")]:
        bpy.data.materials.remove(m)
    for i in [i for i in bpy.data.images if i.name.endswith("_raw")]:
        bpy.data.images.remove(i)
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, eye_img.filepath)


if __name__ == "__main__":
    main()
