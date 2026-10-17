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
EYE_GLOW = (1.0, 0.62, 0.08)  # the Vampire eye values: saturated ember amber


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


def convexity(me, co, nrm):
    """Per-vertex convexity in -1..1 (positive on convex edges), from the mesh Laplacian, smoothed a little."""
    n = len(co)
    ed = np.empty(len(me.edges) * 2, dtype=np.int64)
    me.edges.foreach_get("vertices", ed)
    a, b = ed[0::2], ed[1::2]
    cnt = np.bincount(a, minlength=n) + np.bincount(b, minlength=n)
    cnt = np.maximum(cnt, 1).astype(np.float32)

    def nb_mean(v):
        acc = np.zeros_like(v)
        np.add.at(acc, a, v[b])
        np.add.at(acc, b, v[a])
        return acc / cnt.reshape((-1,) + (1,) * (v.ndim - 1))

    lap = nb_mean(co) - co
    curv = -(lap * nrm).sum(axis=1)
    for _ in range(14):
        curv = 0.5 * curv + 0.5 * nb_mean(curv)
    s = np.percentile(np.abs(curv), 97)
    return np.clip(curv / s, -1.0, 1.0).astype(np.float32)


def paint_masks(hi, groups):
    """Write the point attributes the hi-res shader reads: wingm, mossm, convex, notch*, crack*, mouthm, chipm."""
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

    import bmesh
    from mathutils.bvhtree import BVHTree

    def part_dist(part):
        pb = bgl.join_groups(groups, lambda g, p: p == part)
        bmesh.ops.triangulate(pb, faces=pb.faces)
        tree = BVHTree.FromBMesh(pb)
        pb.free()
        out = np.full(n, 9.0, dtype=np.float32)
        for i in range(n):
            h = tree.find_nearest(Vector(co[i]))
            if h[0] is not None:
                out[i] = h[3]
        return out

    wingm = np.zeros(n, dtype=np.float32)
    for i in range(n):
        wingm[i] = 1.0 if bgl.nearest_group(trees, Vector(co[i])).startswith("wing") else 0.0
    chip = 1.0 - ss(0.02, 0.1, part_dist("chip"))
    moss = 1.0 - ss(0.03, 0.09, part_dist("moss"))
    convex = convexity(me, co, nrm)
    # chip notches: a dark pit with a pale rim, snapped to the nearest surface vertex
    notch = np.zeros(n, dtype=np.float32)
    rim = np.zeros(n, dtype=np.float32)
    for x, y, z, r in bg.NOTCHES:
        c = co[np.argmin(((co - np.array([x, y, z], dtype=np.float32)) ** 2).sum(axis=1))]
        d = np.linalg.norm(co - c, axis=1)
        notch = np.maximum(notch, 1.0 - ss(r * 0.55, r * 0.8, d))
        rim = np.maximum(rim, ss(r * 0.4, r * 0.8, d) * (1.0 - ss(r * 1.0, r * 1.5, d)))
    core = np.zeros(n, dtype=np.float32)
    dark = np.zeros(n, dtype=np.float32)
    halo = np.zeros(n, dtype=np.float32)
    for spec in bg.CRACKS:
        core = np.maximum(core, surface_mask(co, nrm, spec, 0.014, 0.03))
        dark = np.maximum(dark, surface_mask(co, nrm, spec, 0.03, 0.058))
        halo = np.maximum(halo, surface_mask(co, nrm, spec, 0.06, 0.2))
    mouth = surface_mask(co, nrm, bg.MOUTH, 0.035, 0.075)
    for name, arr in (
        ("wingm", wingm), ("mossm", moss), ("chipm", chip), ("convex", convex), ("notchm", notch),
        ("notchr", rim), ("crackc", core), ("crackd", dark), ("crackh", halo), ("mouthm", mouth),
    ):
        at = me.attributes.new(name, "FLOAT", "POINT")
        at.data.foreach_set("value", arr.astype(np.float32))
    print("MASKS wing", float(wingm.mean()), "moss", float(moss.mean()), "crack", float(core.mean()), "notch", float(notch.mean()))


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

    wingm, mossm, chipm, convex, notchm, notchr, crackc, crackd, crackh, mouthm = (
        attr(a)
        for a in ("wingm", "mossm", "chipm", "convex", "notchm", "notchr", "crackc", "crackd", "crackh", "mouthm")
    )
    ridge = g.smooth(convex, 0.3, 0.62)  # convex edges
    crevice = g.smooth(convex, -0.3, -0.7)  # carved crevices

    if mode == "rough":
        r = g.mix((0.82, 0.82, 0.82), (0.86, 0.86, 0.86), wingm)
        r = g.mix(r, (0.92, 0.92, 0.92), mossm)
        r = g.mix(r, (0.7, 0.7, 0.7), g.math("MAXIMUM", chipm, g.math("MULTIPLY", ridge, 0.8)))
        r = g.mix(r, (0.62, 0.62, 0.62), g.math("MAXIMUM", crackc, notchr))
        r = g.mix(r, (0.55, 0.55, 0.55), mouthm)
        nt.links.new(r, emit.inputs["Color"])
        return mat

    # ---- base colour: plum-grey / blue-grey stone, value gradient up the body, darker bluer wings
    stone = g.mix(lin("#5B5769"), lin("#948F9C"), g.smooth(z, 0.1, 5.8))
    wingc = g.mix(lin("#494B63"), lin("#7A7E96"), g.smooth(z, 1.4, 6.3))
    base = g.mix(stone, wingc, wingm)
    nz = g.node("ShaderNodeTexNoise", noise_dimensions="3D")  # broad hue/value drift
    nz.inputs["Scale"].default_value = 1.4
    nz.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    base = g.mix(base, g.mix((0.88, 0.95, 1.08), (1.1, 1.0, 0.9), nz.outputs["Fac"]), 0.5, "MULTIPLY")
    # carved value blocks: the normal quantised into planes, hard edged (chiselled, not airbrushed)
    nsep = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nsep.inputs[0])
    q = g.math("ADD", g.math("MULTIPLY", nsep.outputs[2], 2.5), g.math("MULTIPLY", nsep.outputs[0], 1.5))
    blk = g.math("ADD", 1.0, g.math("MULTIPLY", g.math("FLOOR", q), 0.03))
    base = g.mix(base, blk, 1.0, "MULTIPLY")
    # a few LOW frequency speckles
    sp = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    sp.inputs["Scale"].default_value = 5.0
    sp.inputs["Detail"].default_value = 0.0
    nt.links.new(tc.outputs["Object"], sp.inputs["Vector"])
    base = g.mix(base, (0.72, 0.7, 0.78), g.smooth(sp.outputs["Fac"], 0.62, 0.68), "MULTIPLY")
    # moss: deep plum-teal clump, lighter teal-plum on the top edges
    n3 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n3.inputs["Scale"].default_value = 7.0
    nt.links.new(tc.outputs["Object"], n3.inputs["Vector"])
    moss = g.mix(lin("#1B4545"), lin("#37796B"), n3.outputs["Fac"])
    moss = g.mix(moss, lin("#6FAF98"), g.math("MULTIPLY", g.smooth(convex, 0.05, 0.5), 0.55))
    base = g.mix(base, moss, g.smooth(mossm, 0.3, 0.7))
    # ---- light: warm ochre on the top planes, cool blue-grey undersides, painted crevices
    top = g.smooth(nsep.outputs[2], 0.25, 0.95)
    under = g.smooth(nsep.outputs[2], -0.05, -0.85)
    lit = g.mix(base, (1.4, 1.2, 0.86), g.math("MULTIPLY", top, 0.75), "MULTIPLY")
    lit = g.mix(lit, (0.62, 0.74, 1.0), g.math("MULTIPLY", under, 0.55), "MULTIPLY")
    lit = g.mix(lit, g.mix(lit, (0.0, 0.0, 0.0), 0.45), crevice)
    # ---- crisp warm chipped paint on convex edges (broken up by noise) and on the chip pieces
    n4 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n4.inputs["Scale"].default_value = 9.0
    n4.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], n4.inputs["Vector"])
    chip_edge = g.math("MULTIPLY", g.smooth(convex, 0.5, 0.65), g.smooth(n4.outputs["Fac"], 0.4, 0.5))
    chip_all = g.math(
        "MAXIMUM", g.math("MULTIPLY", chip_edge, g.math("SUBTRACT", 1.0, mossm)), g.math("MULTIPLY", chipm, 0.9)
    )
    lit = g.mix(lit, lin("#D4C8B6"), g.math("MULTIPLY", chip_all, 0.8))
    lit = g.mix(lit, g.mix(lit, (1.4, 1.2, 0.95), 0.6, "MULTIPLY"), g.math("MULTIPLY", ridge, 0.5))
    # ---- chip notches: a dark pit with a crisp pale rim
    lit = g.mix(lit, lin("#D9CDBB"), g.math("MULTIPLY", notchr, 0.55))
    lit = g.mix(lit, lin("#241C2C"), g.math("MULTIPLY", notchm, 0.92))
    # ---- cracks: a soft warm halo on the stone, a dark rim, an amber core; then the ink mouth
    lit = g.mix(lit, (1.7, 1.05, 0.55), g.math("MULTIPLY", crackh, 0.55), "MULTIPLY")
    lit = g.mix(lit, lin("#2A1308"), g.smooth(crackd, 0.2, 0.7))
    lit = g.mix(lit, g.mix(lin("#E8871F"), lin("#FFD58A"), g.smooth(crackc, 0.6, 1.0)), g.smooth(crackc, 0.2, 0.6))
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
    body_mat = bk.final_material("M_Gargoyle_Default_Body", color_img, rough_img)
    for nm in ("Specular IOR Level", "Specular"):
        if nm in body_mat.node_tree.nodes["Principled BSDF"].inputs:
            body_mat.node_tree.nodes["Principled BSDF"].inputs[nm].default_value = 0.2
            break
    body.data.materials.append(body_mat)
    eyes.data.materials.append(bk.final_material("M_Gargoyle_Default_Eyes", eye_img, emissive=True))
    for m in [m for m in bpy.data.materials if m.name.startswith("SS_Bake")]:
        bpy.data.materials.remove(m)
    for i in [i for i in bpy.data.images if i.name.endswith("_raw")]:
        bpy.data.images.remove(i)
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, eye_img.filepath)


if __name__ == "__main__":
    main()
