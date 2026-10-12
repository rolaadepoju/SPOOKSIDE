"""Ghost material pass: bake the milk-glass taffy atlas, roughness and the carved-light face.

Background Blender only, on the builder's output (re-run after every build_ghost.py):
  blender -b --factory-startup art/blender/monsters/ghost/default/SS_Ghost_Default.blend \
      --python tools/blender/ghost/bake_ghost.py

Body (object-space paint at rest): pale lavender-white milk glass that deepens to violet toward the
underside and tail, a soft inner glow behind the face, a brighter crown, carved paint on the wrapper
pleats (ridges catch light, creases sink) and large-form AO. Glossy satin roughness (milk glass, not
Plastic). Face: violet-black carved sockets and mouth, luminous moon-mint irises with a white-hot core,
baked as the colour map AND the emissive map so only the irises glow. Cyan stays out of the textures:
it is the Phase gameplay signal (runtime rim/Highlight).
  M_Ghost_Default_Body -> SS_Ghost_Default_Color.png (1024^2) + SS_Ghost_Default_Roughness.png (512^2)
  M_Ghost_Default_Face -> SS_Ghost_Default_Face.png (256^2), emissive
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.dirname(HERE))
import bake_witch as bk  # noqa: E402  (shared bake helpers)
import spooky_rig  # noqa: E402

bk.TEX_DIR = os.path.join(spooky_rig.REPO, "art", "textures", "ghost", "default")

GLASS = (0.66, 0.63, 0.8)
UNDER = (0.2, 0.14, 0.32)
CROWN = (0.82, 0.8, 0.92)
INNER = (0.85, 0.9, 0.98)
FACE = {2: (0.03, 0.015, 0.05), 3: (0.3, 0.92, 0.55), 4: (0.92, 1.0, 0.9), 5: (0.08, 0.02, 0.09)}  # by g2 palette index
# Iris mint is saturated on purpose: at the importer's emissive strength 1.5 a pale mint blew out to
# white in Studio. It stays green of cyan (cyan is the Phase signal).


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
    xyz = g.node("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Position"], xyz.inputs[0])
    x, y, z = xyz.outputs
    color = g.mix(UNDER, GLASS, g.smooth(z, 1.2, 3.0))
    color = g.mix(color, CROWN, g.math("MULTIPLY", g.smooth(z, 4.8, 6.1), 0.55))
    # soft inner glow behind the face: the milk glass lit from inside
    r = g.math("SQRT", g.math("ADD", g.math("MULTIPLY", x, x), g.math("MULTIPLY", g.math("SUBTRACT", z, 4.1), g.math("SUBTRACT", z, 4.1))))
    glow = g.math("MULTIPLY", g.math("MULTIPLY", g.smooth(r, 1.5, 0.2), g.smooth(y, 0.2, -1.0)), 0.3)
    color = g.mix(color, INNER, glow)
    point = geo.outputs["Pointiness"]
    color = g.mix(color, (0.92, 0.9, 1.0), g.math("MULTIPLY", g.smooth(point, 0.5, 0.57), 0.45))
    color = g.mix(color, (0.08, 0.05, 0.14), g.math("MULTIPLY", g.smooth(point, 0.5, 0.43), 0.5))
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
        raise SystemExit("bake_ghost.py: run in background Blender only")
    os.makedirs(bk.TEX_DIR, exist_ok=True)
    body = bpy.data.objects["SS_Ghost_Default_Body"]
    face = bpy.data.objects["SS_Ghost_Default_Face"]
    for o in (body, face):
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.show_render = m.show_viewport = False
    bpy.context.scene.world.light_settings.distance = 0.8

    body.data.materials.clear()
    raw = bpy.data.images.new("SS_Ghost_Default_Color_raw", 1024, 1024, alpha=False, float_buffer=True)
    body.data.materials.append(body_material(raw))
    bk.unwrap(body, 0.004)
    color = bk.bake(body, raw, "EMIT", 1)
    ao_img = bpy.data.images.new("SS_Ghost_Default_ao", 1024, 1024, alpha=False, float_buffer=True)
    body.active_material.node_tree.nodes.active.image = ao_img
    ao = bk.bake(body, ao_img, "AO", 48)
    color[..., :3] *= 0.5 + 0.5 * ao[..., :1]
    color_img = bk.save_png("SS_Ghost_Default_Color", color, 1024)

    corner_colors(body, "rough_col", lambda r: (0.3, 0.3, 0.3))  # glossy milk-glass satin
    rraw = bpy.data.images.new("SS_Ghost_Default_Roughness_raw", 512, 512, alpha=False, float_buffer=True)
    body.data.materials.clear()
    body.data.materials.append(bk.flat_material("rough_col", rraw))
    rough_img = bk.save_png("SS_Ghost_Default_Roughness", bk.bake(body, rraw, "EMIT", 1), 512, srgb=False)

    corner_colors(face, "base_col", lambda r: FACE.get(r, FACE[2]))
    face.data.materials.clear()
    fraw = bpy.data.images.new("SS_Ghost_Default_Face_raw", 256, 256, alpha=False, float_buffer=True)
    face.data.materials.append(bk.flat_material("base_col", fraw))
    bk.unwrap(face, 0.02)
    face_img = bk.save_png("SS_Ghost_Default_Face", bk.bake(face, fraw, "EMIT", 1), 256)

    for o in (body, face):
        o.data.materials.clear()
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.show_render = m.show_viewport = True
        for name in ("region", "piece", "cs", "cup", "shade", "ru", "st"):
            a = o.data.attributes.get(name)
            if a:
                o.data.attributes.remove(a)
        for name in ("Col", "base_col", "rough_col"):
            a = o.data.color_attributes.get(name)
            if a:
                o.data.color_attributes.remove(a)
    body.data.materials.append(bk.final_material("M_Ghost_Default_Body", color_img, roughness=rough_img))
    face.data.materials.append(bk.final_material("M_Ghost_Default_Face", face_img, emissive=True))
    for mat in [m for m in bpy.data.materials if m.users == 0]:
        bpy.data.materials.remove(mat)
    for img in [i for i in bpy.data.images if i.name.endswith(("_raw", "_ao"))]:
        bpy.data.images.remove(img)
    bpy.ops.wm.save_mainfile()
    print("BAKED", color_img.filepath, rough_img.filepath, face_img.filepath)


if __name__ == "__main__":
    main()
