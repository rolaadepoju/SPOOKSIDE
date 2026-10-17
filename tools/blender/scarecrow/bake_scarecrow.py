"""Scarecrow: painted bake (background Blender only), the Vampire bake method.

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Mesh.blend \
      --python tools/blender/scarecrow/bake_scarecrow.py

Run after build_scarecrow.py. Outputs:
  art/textures/scarecrow/default/SS_Scarecrow_Default_Color.png      1024^2 sRGB, M_Scarecrow_Default_Body
  art/textures/scarecrow/default/SS_Scarecrow_Default_Roughness.png   512^2 linear, same material
  art/textures/scarecrow/default/SS_Scarecrow_Default_Eyes.png        256^2, M_Scarecrow_Default_Eyes (emissive)

A 2x Catmull-Clark copy of the body (flat patches and feather creased so they stay crisp) is painted by a shader:
a per-part base colour, a large-form vertical value gradient, painted weave breakup on the burlap and the cloth,
straw streaks with warm highlights, old-wood grain on the crossbar, twisted twine on the rope, felt and feather
sheen, painted cavity and warm edge light from pointiness, warm top light and cool undersides, low-frequency hue
drift, hem wear. It is baked selected-to-active onto the low UVs; AO is baked separately on the low mesh and
multiplied in. Roughness is baked by part.
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
import bake_vampire as bk  # noqa: E402
import blockout_scarecrow as bs  # noqa: E402

REPO = bs.REPO
bk.TEX_DIR = os.path.join(REPO, "art", "textures", "scarecrow", "default")
BODY, EYES = "SS_Scarecrow_Default_Body", "SS_Scarecrow_Default_Eyes"
EYE_GLOW = (1.0, 0.62, 0.08)
SUBDIV = 2
PARTS = bs.PARTS

# roughness per part (matte cloth and straw, satin felt, glossier boots and crow)
ROUGH = {
    "coat": 0.86, "trousers": 0.86, "hat": 0.74, "boots": 0.55, "burlap": 0.92, "facepatch": 0.88, "straw": 0.78,
    "wood": 0.72, "rope": 0.88, "patch_teal": 0.86, "patch_mustard": 0.86, "patch_plum": 0.86, "stalk": 0.62,
    "mouth": 0.7, "eyes": 0.35, "crow": 0.3,
}
FLAT = {"patch_teal", "patch_mustard", "patch_plum", "crow"}  # creased on the low mesh so subdivision keeps them crisp
# the painted palette (richer and lighter than the blockout flats; the baked gradient, AO and cavity darken it again)
PAINT = {
    "coat": "#7A4C8C", "trousers": "#4A7C80", "hat": "#41305A", "boots": "#43324F", "burlap": "#E1C48E",
    "facepatch": "#F0DFB6", "straw": "#E9AE3A", "wood": "#94704C", "rope": "#CDA062", "patch_teal": "#78B6B2",
    "patch_mustard": "#D9AE5C", "patch_plum": "#A98AB8", "stalk": "#86963F", "mouth": "#2B1F2E", "eyes": "#FFB347",
    "crow": "#33264A",
}
LIFT = {}


def lin(hx):
    return bs.hex_to_linear(hx)[:3]


def crease_flat_parts(body):
    me = body.data
    part = me.attributes["part"].data
    cr = me.attributes.new("crease_edge", "FLOAT", "EDGE")
    flat_ids = {PARTS.index(p) for p in FLAT}
    for poly in me.polygons:
        if part[poly.index].value in flat_ids:
            for li in poly.loop_indices:
                cr.data[me.loops[li].edge_index].value = 1.0


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def detail_corners(me, part, loop_face):
    """Per-corner painted detail from each primitive shell's own frame: R stitch dashes (patches, the face patch),
    G a darker rim (patches, the face patch), B the straw blade position (0 root, 1 tip)."""
    shell = np.zeros(len(me.polygons), dtype=np.int32)
    me.attributes["shell"].data.foreach_get("value", shell)
    nv = len(me.vertices)
    co = np.zeros(nv * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(nv, 3)
    lv = np.zeros(len(me.loops), dtype=np.int32)
    me.loops.foreach_get("vertex_index", lv)
    pos = co[lv]
    loop_shell = shell[loop_face]
    loop_part = part[loop_face]
    out = np.zeros((len(me.loops), 4), dtype=np.float32)
    out[:, 3] = 1.0
    patch_ids = {PARTS.index(p) for p in ("patch_teal", "patch_mustard", "patch_plum")}
    face_id, straw_id = PARTS.index("facepatch"), PARTS.index("straw")
    order = np.argsort(loop_shell, kind="stable")
    bounds = np.flatnonzero(np.diff(loop_shell[order])) + 1
    for idx in np.split(order, bounds):
        pid = int(loop_part[idx[0]])
        if pid not in patch_ids and pid != face_id and pid != straw_id:
            continue
        p = pos[idx]
        c = p.mean(axis=0)
        q = p - c
        w, vec = np.linalg.eigh(np.cov(q.T))  # ascending: the last axis is the longest
        e_long, e_mid, e_thin = vec[:, 2], vec[:, 1], vec[:, 0]
        if pid == straw_id:
            t = q @ e_long
            rad = np.linalg.norm(q - np.outer(t, e_long), axis=1)
            lo, hi = t.min(), t.max()
            span = max(hi - lo, 1e-6)
            near_lo = rad[t < lo + 0.3 * span].mean() if np.any(t < lo + 0.3 * span) else 0.0
            near_hi = rad[t > hi - 0.3 * span].mean() if np.any(t > hi - 0.3 * span) else 0.0
            frac = (t - lo) / span if near_hi < near_lo else (hi - t) / span  # the thinner end is the tip
            out[idx, 2] = np.clip(frac, 0, 1)
            continue
        u, v = q @ e_long, q @ e_mid
        hu, hv = max(np.abs(u).max(), 1e-6), max(np.abs(v).max(), 1e-6)
        nu, nvv = u / hu, v / hv
        if pid == face_id:
            r = np.sqrt(nu * nu + nvv * nvv)
            ang = np.arctan2(nvv, nu)
            out[idx, 1] = smoothstep(0.78, 1.0, r)  # the darker sewn rim
            ring = np.abs(r - 0.86) < 0.045
            out[idx, 0] = (ring & (np.sin(ang * 34.0) > -0.1)).astype(np.float32)
        else:
            d = np.maximum(np.abs(nu), np.abs(nvv))
            out[idx, 1] = smoothstep(0.82, 1.0, d) * 0.7
            along = np.where(np.abs(nu) > np.abs(nvv), v, u)
            line = np.abs(d - 0.8) < 0.055
            out[idx, 0] = (line & (np.sin(along * 52.0) > -0.2)).astype(np.float32)
    return out


def subdivided_copy(body):
    tmp = body.copy()
    tmp.data = body.data.copy()
    bpy.context.scene.collection.objects.link(tmp)
    sub = tmp.modifiers.new("sub", "SUBSURF")
    sub.levels = sub.render_levels = SUBDIV
    sub.subdivision_type = "CATMULL_CLARK"
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    tmp.modifiers.clear()
    old = tmp.data
    tmp.data = me
    bpy.data.meshes.remove(old)
    tmp.name = "SS_Scarecrow_HiRes"
    part = np.zeros(len(me.polygons), dtype=np.int32)
    me.attributes["part"].data.foreach_get("value", part)
    loop_face = np.repeat(np.arange(len(me.polygons)), [p.loop_total for p in me.polygons])
    n = len(me.loops)

    def corner_attr(name, table):
        arr = np.array(table, dtype=np.float32)[part][loop_face]
        attr = me.color_attributes.new(name, "FLOAT_COLOR", "CORNER")
        attr.data.foreach_set("color", arr.ravel())

    base = []
    mask1 = []  # R burlap weave, G straw, B wood, A fabric
    mask2 = []  # R crow, G hat felt, B rope
    for p in PARTS:
        c = np.array(lin(PAINT[p]), dtype=np.float32) * LIFT.get(p, 1.0)
        base.append((*c, 1.0))
        mask1.append(
            (
                {"burlap": 1.0, "facepatch": 0.55}.get(p, 0.0),
                1.0 if p == "straw" else 0.0,
                1.0 if p == "wood" else 0.0,
                1.0 if p in ("coat", "trousers", "patch_teal", "patch_mustard", "patch_plum") else 0.0,
            )
        )
        mask2.append((1.0 if p == "crow" else 0.0, 1.0 if p == "hat" else 0.0, 1.0 if p == "rope" else 0.0, 1.0))
    corner_attr("pcol", base)
    corner_attr("pmask", mask1)
    corner_attr("pmask2", mask2)
    det = me.color_attributes.new("pdet", "FLOAT_COLOR", "CORNER")
    det.data.foreach_set("color", detail_corners(me, part, loop_face).ravel())
    print("HI-RES", len(me.polygons), "polys", n, "loops")
    return tmp


def weave(g, x, y, z, freq):
    """A painted weave: crossed sine threads on whichever two axes the surface spans, 0..1."""
    s = [g.math("SINE", g.math("MULTIPLY", c, freq)) for c in (x, y, z)]
    w = g.math("ADD", g.math("ADD", g.math("MULTIPLY", s[0], s[2]), g.math("MULTIPLY", s[1], s[2])), g.math("MULTIPLY", s[0], s[1]))
    return g.math("ADD", 0.5, g.math("MULTIPLY", w, 0.5 / 1.5))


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
    base = g.node("ShaderNodeAttribute", attribute_name="pcol").outputs["Color"]
    m1 = g.node("ShaderNodeSeparateColor")
    nt.links.new(g.node("ShaderNodeAttribute", attribute_name="pmask").outputs["Color"], m1.inputs[0])
    burlap, straw, wood, fabric = m1.outputs[0], m1.outputs[1], m1.outputs[2], g.math("MULTIPLY", 1.0, 0.0)
    fabric = g.node("ShaderNodeAttribute", attribute_name="pmask").outputs["Alpha"]
    m2 = g.node("ShaderNodeSeparateColor")
    nt.links.new(g.node("ShaderNodeAttribute", attribute_name="pmask2").outputs["Color"], m2.inputs[0])
    crow, felt, rope = m2.outputs[0], m2.outputs[1], m2.outputs[2]

    # ---- large forms: a vertical value gradient (darker low, lighter high) and hem wear on the cloth
    vert = g.math("ADD", 0.8, g.math("MULTIPLY", g.smooth(z, 0.2, 6.6), 0.3))
    lit = g.mix(base, (0.0, 0.0, 0.0), g.math("SUBTRACT", 1.0, vert))
    cloth = g.mix((0.6, 0.58, 0.66), (1.32, 1.26, 1.24), g.smooth(z, 2.0, 4.7))  # lighter shoulders, darker hem
    lit = g.mix(lit, cloth, g.math("MULTIPLY", fabric, 0.95), "MULTIPLY")
    wear = g.math("MULTIPLY", g.smooth(z, 2.9, 1.9), fabric)  # below the belt the cloth is dirtier
    lit = g.mix(lit, (0.7, 0.64, 0.6), g.math("MULTIPLY", wear, 0.5), "MULTIPLY")
    # ---- painted weave: coarse on the burlap, fine twill on the coat
    wb = weave(g, x, y, z, 52.0)
    lit = g.mix(lit, g.mix((0.66, 0.62, 0.56), (1.2, 1.15, 1.05), wb), g.math("MULTIPLY", burlap, 0.95), "MULTIPLY")
    # sewn details from each shell's own frame: darker rim and dashed stitches (patches, the face patch)
    m3 = g.node("ShaderNodeSeparateColor")
    nt.links.new(g.node("ShaderNodeAttribute", attribute_name="pdet").outputs["Color"], m3.inputs[0])
    stitch, rim, tip = m3.outputs[0], m3.outputs[1], m3.outputs[2]
    lit = g.mix(lit, (0.6, 0.48, 0.42), g.math("MULTIPLY", rim, 0.75), "MULTIPLY")
    lit = g.mix(lit, (0.26, 0.17, 0.15), g.math("MULTIPLY", stitch, 0.9))
    wc = weave(g, x, y, z, 96.0)
    lit = g.mix(lit, g.mix((0.86, 0.85, 0.9), (1.1, 1.08, 1.1), wc), g.math("MULTIPLY", fabric, 0.8), "MULTIPLY")
    # ---- straw streaks with warm highlights (noise stretched along the blades)
    mp = g.node("ShaderNodeMapping", vector_type="POINT")
    mp.inputs["Scale"].default_value = (1.0, 1.0, 0.12)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    ns = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    ns.inputs["Scale"].default_value = 26.0
    ns.inputs["Detail"].default_value = 1.0
    nt.links.new(mp.outputs["Vector"], ns.inputs["Vector"])
    streak = g.mix((0.72, 0.62, 0.42), (1.45, 1.22, 0.78), g.smooth(ns.outputs["Fac"], 0.35, 0.65))
    lit = g.mix(lit, streak, g.math("MULTIPLY", straw, 0.8), "MULTIPLY")
    root_to_tip = g.mix((0.62, 0.48, 0.3), (1.5, 1.38, 0.92), g.smooth(tip, 0.05, 0.95))  # a lighter tip on every blade
    lit = g.mix(lit, root_to_tip, straw, "MULTIPLY")
    # ---- old painted wood grain (stretched along the bar)
    mw = g.node("ShaderNodeMapping", vector_type="POINT")
    mw.inputs["Scale"].default_value = (0.08, 1.0, 1.0)
    nt.links.new(tc.outputs["Object"], mw.inputs["Vector"])
    nw = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    nw.inputs["Scale"].default_value = 14.0
    nw.inputs["Detail"].default_value = 3.0
    nt.links.new(mw.outputs["Vector"], nw.inputs["Vector"])
    grain = g.mix((0.5, 0.45, 0.45), (1.32, 1.2, 1.08), g.smooth(nw.outputs["Fac"], 0.3, 0.7))
    lit = g.mix(lit, grain, g.math("MULTIPLY", wood, 0.9), "MULTIPLY")
    # ---- twisted twine
    twist = g.math("ADD", 0.5, g.math("MULTIPLY", g.math("SINE", g.math("MULTIPLY", g.math("ADD", g.math("ADD", x, y), z), 130.0)), 0.5))
    lit = g.mix(lit, g.mix((0.74, 0.68, 0.6), (1.18, 1.12, 1.0), twist), g.math("MULTIPLY", rope, 0.85), "MULTIPLY")
    # ---- light: painted cavity and warm edge from pointiness, warm top plane, cool undersides
    pt = geo.outputs["Pointiness"]
    cavity = g.smooth(pt, 0.5, 0.33)
    lit = g.mix(lit, g.mix(lit, (0.0, 0.0, 0.0), 0.42), cavity)  # painted fold shadows
    ridge = g.smooth(pt, 0.54, 0.72)
    lit = g.mix(lit, (1.45, 1.2, 0.95), g.math("MULTIPLY", ridge, 0.34), "MULTIPLY")
    nz = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nz.inputs[0])
    top = g.math("MULTIPLY", g.smooth(nz.outputs[2], 0.3, 0.95), 0.6)
    under = g.math("MULTIPLY", g.smooth(nz.outputs[2], -0.1, -0.9), 0.38)
    lit = g.mix(lit, (1.55, 1.25, 1.0), top, "MULTIPLY")
    lit = g.mix(lit, (0.6, 0.62, 0.86), under, "MULTIPLY")
    # felt and feather sheen: a cool teal moonlight on the upward planes of the hat, the crow and the quill
    sheen = g.math("MULTIPLY", g.smooth(nz.outputs[2], 0.45, 0.95), g.math("ADD", g.math("MULTIPLY", felt, 0.55), g.math("MULTIPLY", crow, 1.0)))
    lit = g.mix(lit, (0.72, 1.35, 1.6), g.math("MULTIPLY", sheen, 0.85), "MULTIPLY")
    # ---- low-frequency hue and value drift (hand-painted, not grain)
    n1 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n1.inputs["Scale"].default_value = 1.4
    n1.inputs["Detail"].default_value = 1.0
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])
    tint = g.mix((0.86, 0.94, 1.1), (1.12, 1.0, 0.88), n1.outputs["Fac"])
    lit = g.mix(lit, tint, 0.55, "MULTIPLY")
    # soft vertical brush strokes on the cloth (hand-painted, not grain), and a warm amber edge catch on the seams
    comb = g.node("ShaderNodeCombineXYZ")
    nt.links.new(g.math("MULTIPLY", x, 4.0), comb.inputs[0])
    nt.links.new(g.math("MULTIPLY", y, 4.0), comb.inputs[1])
    nt.links.new(g.math("MULTIPLY", z, 0.9), comb.inputs[2])
    n2 = g.node("ShaderNodeTexNoise", noise_dimensions="3D")
    n2.inputs["Scale"].default_value = 2.2
    n2.inputs["Detail"].default_value = 0.0
    nt.links.new(comb.outputs[0], n2.inputs["Vector"])
    stroke = g.mix((0.8, 0.8, 0.88), (1.2, 1.12, 1.04), n2.outputs["Fac"])
    lit = g.mix(lit, stroke, g.math("MULTIPLY", fabric, 0.75), "MULTIPLY")
    lit = g.mix(lit, (1.5, 1.15, 0.8), g.math("MULTIPLY", g.math("MULTIPLY", ridge, fabric), 0.3), "MULTIPLY")
    nt.links.new(lit, emit.inputs["Color"])
    return mat


def bake_roughness(low, size):
    me = low.data
    part = me.attributes["part"].data
    col = me.color_attributes.new("rough_col", "FLOAT_COLOR", "CORNER")
    for poly in me.polygons:
        r = ROUGH.get(PARTS[part[poly.index].value], 0.8)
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
    return bk.save_png("SS_Scarecrow_Default_Roughness", np.clip(px, 0, 1), size, linear=True)


CAGE, RAY = 0.12, 0.3  # reach past the subdivision shrink; the first hit from outside is the visible surface


def bake_color(low, image, hi):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 8
    bkc = scene.render.bake
    bkc.margin = 8
    bkc.use_selected_to_active = True
    bkc.cage_extrusion = CAGE
    bkc.max_ray_distance = RAY
    bpy.ops.object.select_all(action="DESELECT")
    hi.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type="EMIT")
    return np.array(image.pixels[:], dtype=np.float32).reshape(image.size[1], image.size[0], 4)


def main():
    if not bpy.app.background:
        raise SystemExit("bake_scarecrow.py: run in background Blender only")
    os.makedirs(bk.TEX_DIR, exist_ok=True)
    body, eyes = bpy.data.objects[BODY], bpy.data.objects[EYES]
    for o in (body, eyes):
        o.data.materials.clear()
        for m in list(o.modifiers):
            o.modifiers.remove(m)
    crease_flat_parts(body)
    hi = subdivided_copy(body)
    hi.data.materials.append(hi_material())
    body.data.materials.clear()
    target = bk.new_image("color_raw", 1024)
    body.data.materials.append(bk.low_target_material(target))
    bk.bake_to.__defaults__  # (ray distances are set in the vampire helper; tightened below)
    color = bake_color(body, target, hi)
    body.data.materials.clear()
    bpy.data.objects.remove(hi, do_unlink=True)
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    ao_big = bk.bake_ao(body, 0.75, 96)
    ao_tight = bk.bake_ao(body, 0.16, 96)
    dbg = os.environ.get("SCARECROW_DEBUG_DIR")
    if dbg:  # intermediate passes for diagnosing the bake
        for nm, arr in (("dbg_color", color), ("dbg_ao_big", ao_big), ("dbg_ao_tight", ao_tight)):
            a = arr.copy()
            a[..., 3] = 1.0
            if nm == "dbg_color":
                a[..., :3] = bk.to_srgb(np.clip(a[..., :3], 0, None)).clip(0, 1)
            im = bpy.data.images.new(nm, 1024, 1024, alpha=False)
            im.pixels = a.ravel()
            im.filepath_raw = os.path.join(dbg, nm + ".png")
            im.file_format = "PNG"
            im.save()
    shade = (0.45 + 0.55 * ao_big[..., :1]) * (0.76 + 0.24 * ao_tight[..., :1])
    color[..., :3] *= shade
    rgb = bk.to_srgb(color[..., :3])
    color = np.concatenate([np.clip(rgb, 0, 1), np.ones_like(color[..., :1])], axis=-1)
    color_img = bk.save_png("SS_Scarecrow_Default_Color", color, 1024)
    rough_img = bake_roughness(body, 512)
    # eyes: ember amber carved-light plates, a lighter amber on the upper plates, baked flat from the low mesh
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
    sp = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sp.inputs[0])
    glow = g.mix(EYE_GLOW, (1.0, 0.82, 0.3), g.smooth(sp.outputs[2], 5.4, 6.2))
    nt.links.new(glow, em.inputs["Color"])
    tex = g.node("ShaderNodeTexImage")
    tex.image = et
    nt.nodes.active = tex
    eyes.data.materials.append(mat)
    ec = bk.bake_to(eyes, et)
    ec = np.concatenate([np.clip(bk.to_srgb(ec[..., :3]), 0, 1), np.ones_like(ec[..., :1])], axis=-1)
    eye_img = bk.save_png("SS_Scarecrow_Default_Eyes", ec, 256)
    eyes.data.materials.clear()
    body.data.materials.append(bk.final_material("M_Scarecrow_Default_Body", color_img, rough_img))
    eyes.data.materials.append(bk.final_material("M_Scarecrow_Default_Eyes", eye_img, emissive=True))
    for m in [m for m in bpy.data.materials if m.name.startswith("SS_Bake")]:
        bpy.data.materials.remove(m)
    for i in [i for i in bpy.data.images if i.name.endswith("_raw")]:
        bpy.data.images.remove(i)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, eye_img.filepath)


main()
