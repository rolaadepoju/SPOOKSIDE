"""Skeleton material pass: carved bone / old ivory vinyl, plum cavities, ember carved-light slits.

Background Blender only, on the builder's output (re-run after every build_skeleton.py):
  blender -b --factory-startup art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend \
      --python tools/blender/skeleton/bake_skeleton.py

Body (object-space paint at rest, per region): warm toy ivory bone; a cooler, slightly duller bone on
the shade pieces (pelvis, sternum, spine); dark plum cavities (sockets, nose, mouth, the barrel core).
Cooler shadow planes on down-facing surfaces, a warm lift on top planes, carved edges catching light,
a subtle warm darkening in creases (not grunge), and large-form AO between the chunks. Satin
painted-vinyl roughness (bone 0.45, shade bone 0.5, cavities 0.85). Face: the ember slits, saturated amber (a pale
colour blows out to white at the importer's emissive strength; the Ghost lesson), as the colour map
AND the emissive map. Never cyan: that is the Ghost's Phase signal.
  M_Skeleton_Default_Body -> SS_Skeleton_Default_Color.png (1024^2) + SS_Skeleton_Default_Roughness.png (512^2)
  M_Skeleton_Default_Face -> SS_Skeleton_Default_Face.png (64^2), emissive
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bake_witch as bk  # noqa: E402  (shared bake helpers)
import spooky_rig  # noqa: E402

bk.TEX_DIR = os.path.join(spooky_rig.REPO, "art", "textures", "skeleton", "default")

# Linear colours (save_png converts to sRGB).
IVORY = (0.72, 0.53, 0.27)
SHADE_BONE = (0.52, 0.42, 0.3)
PLUM = (0.022, 0.006, 0.016)
COOL = (0.4, 0.33, 0.36)  # down-facing shadow planes: cooler mauve, never grey-dirty
WARM_TOP = (0.88, 0.7, 0.4)
EDGE = (0.94, 0.82, 0.58)
CREASE = (0.2, 0.1, 0.09)
EMBER = (1.0, 0.5, 0.08)
ROUGH = {0: 0.45, 1: 0.5, 2: 0.85}  # art bible: bone 0.35-0.5; cavities stay matte


def body_material(image):
    mat = bpy.data.materials.new("SS_Bake")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    g = bk.Graph(nt)
    out = g.node("ShaderNodeOutputMaterial")
    emit = g.node("ShaderNodeEmission")
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    geo = g.node("ShaderNodeNewGeometry")
    nrm = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Normal"], nrm.inputs[0])
    nz = nrm.outputs[2]
    r = g.attr("regionf")
    shade = g.math("MULTIPLY", g.smooth(r, 0.5, 0.6), g.smooth(r, 1.6, 1.5))
    plum = g.smooth(r, 1.5, 1.6)
    color = g.mix(IVORY, SHADE_BONE, shade)
    color = g.mix(color, COOL, g.math("MULTIPLY", g.smooth(nz, 0.1, -0.8), 0.45))
    color = g.mix(color, WARM_TOP, g.math("MULTIPLY", g.smooth(nz, 0.4, 0.95), 0.3))
    point = geo.outputs["Pointiness"]
    color = g.mix(color, EDGE, g.math("MULTIPLY", g.smooth(point, 0.5, 0.58), 0.5))
    color = g.mix(color, CREASE, g.math("MULTIPLY", g.smooth(point, 0.5, 0.42), 0.35))
    color = g.mix(color, PLUM, plum)
    nt.links.new(color, emit.inputs["Color"])
    tex = g.node("ShaderNodeTexImage")
    tex.image = image
    nt.nodes.active = tex
    return mat


def corner_colors(obj, name, fn):
    mesh = obj.data
    col = mesh.color_attributes.new(name, "FLOAT_COLOR", "CORNER")
    reg = mesh.attributes["region"].data
    for p in mesh.polygons:
        c = fn(reg[p.index].value)
        for li in p.loop_indices:
            col.data[li].color = (*c, 1.0)


def main():
    if not bpy.app.background:
        raise SystemExit("bake_skeleton.py: run in background Blender only")
    os.makedirs(bk.TEX_DIR, exist_ok=True)
    body = bpy.data.objects["SS_Skeleton_Default_Body"]
    face = bpy.data.objects["SS_Skeleton_Default_Face"]
    for o in (body, face):
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.show_render = m.show_viewport = False
    bpy.context.scene.world.light_settings.distance = 0.6
    regf = body.data.attributes.new("regionf", "FLOAT", "FACE")  # Cycles reads float attributes reliably
    for p in body.data.polygons:
        regf.data[p.index].value = body.data.attributes["region"].data[p.index].value

    body.data.materials.clear()
    raw = bpy.data.images.new("SS_Skeleton_Default_Color_raw", 1024, 1024, alpha=False, float_buffer=True)
    body.data.materials.append(body_material(raw))
    bk.unwrap(body, 0.004)
    color = bk.bake(body, raw, "EMIT", 1)
    ao_img = bpy.data.images.new("SS_Skeleton_Default_ao", 1024, 1024, alpha=False, float_buffer=True)
    body.active_material.node_tree.nodes.active.image = ao_img
    ao = bk.bake(body, ao_img, "AO", 48)
    color[..., :3] *= 0.55 + 0.45 * ao[..., :1]
    color_img = bk.save_png("SS_Skeleton_Default_Color", color, 1024)

    corner_colors(body, "rough_col", lambda r: (ROUGH.get(r, 0.55),) * 3)
    rraw = bpy.data.images.new("SS_Skeleton_Default_Roughness_raw", 512, 512, alpha=False, float_buffer=True)
    body.data.materials.clear()
    body.data.materials.append(bk.flat_material("rough_col", rraw))
    rough_img = bk.save_png("SS_Skeleton_Default_Roughness", bk.bake(body, rraw, "EMIT", 1), 512, srgb=False)

    corner_colors(face, "base_col", lambda r: EMBER)
    face.data.materials.clear()
    fraw = bpy.data.images.new("SS_Skeleton_Default_Face_raw", 64, 64, alpha=False, float_buffer=True)
    face.data.materials.append(bk.flat_material("base_col", fraw))
    bk.unwrap(face, 0.02)
    face_img = bk.save_png("SS_Skeleton_Default_Face", bk.bake(face, fraw, "EMIT", 1), 64)

    for o in (body, face):
        o.data.materials.clear()
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.show_render = m.show_viewport = True
        for name in ("region", "regionf", "st"):
            a = o.data.attributes.get(name)
            if a:
                o.data.attributes.remove(a)
        for name in ("Col", "base_col", "rough_col"):
            a = o.data.color_attributes.get(name)
            if a:
                o.data.color_attributes.remove(a)
    body.data.materials.append(bk.final_material("M_Skeleton_Default_Body", color_img, roughness=rough_img))
    face.data.materials.append(bk.final_material("M_Skeleton_Default_Face", face_img, emissive=True))
    for mat in [m for m in bpy.data.materials if m.users == 0]:
        bpy.data.materials.remove(mat)
    for img in [i for i in bpy.data.images if i.name.endswith(("_raw", "_ao"))]:
        bpy.data.images.remove(img)
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, rough_img.filepath, face_img.filepath)


if __name__ == "__main__":
    main()
