"""Ghost textured review (background Blender, EEVEE, never saves the .blend).

  blender -b --factory-startup art/blender/monsters/ghost/default/SS_Ghost_Default.blend \
      --python tools/blender/ghost/review_ghost.py -- <out_dir>

Neutral and moonlit 3/4 (from the tail side) and a face close-up, then the Phase look: the body
fades to partial opacity with a cyan rim (the Phase gameplay signal) while the face stays opaque and
lit, and a night lineup beside the production Werewolf and Witch at gameplay distance.
Phase opacity here is a review value, not a locked number.
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
import build_ghost as bg  # noqa: E402
import ghost_rigfit as gr  # noqa: E402
import poses  # noqa: E402
import review_witch as rv  # noqa: E402

WITCH = os.path.join(rv.rf.REPO, "art", "blender", "monsters", "witch", "default", "SS_Witch_Default.blend")
PHASE_ALPHA = 0.45  # review value only


def append(path, offset):
    with bpy.data.libraries.load(path) as (src, dst):
        dst.objects = list(src.objects)
    rig = None
    for o in dst.objects:
        if o is None or o.type not in ("ARMATURE", "MESH"):
            continue
        bpy.context.scene.collection.objects.link(o)
        if o.type == "ARMATURE":
            rig = o
    rig.location = offset


def phase_material(body):
    """Partial opacity plus a cyan Fresnel rim on the body's real baked material (review only)."""
    mat = body.data.materials[0]
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Alpha"].default_value = PHASE_ALPHA
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.35
    ramp = nt.nodes.new("ShaderNodeMath")
    ramp.operation = "POWER"
    nt.links.new(lw.outputs["Facing"], ramp.inputs[0])
    ramp.inputs[1].default_value = 2.0
    nt.links.new(ramp.outputs[0], bsdf.inputs["Emission Strength"])
    bsdf.inputs["Emission Color"].default_value = (0.25, 0.95, 1.0, 1)
    if hasattr(mat, "surface_render_method"):
        mat.surface_render_method = "BLENDED"
    elif hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    os.makedirs(out, exist_ok=True)
    poses.ORDER.extend(["X_Tail_01", "X_Tail_02", "X_Tail_03"])
    arm = bpy.data.objects["SS_Ghost_Default_Rig"]
    body = bpy.data.objects["SS_Ghost_Default_Body"]
    gr.apply_pose(arm, "idle")
    for name, (world, lights) in rv.RIGS.items():
        made = [rv.light(n, k, loc, (0, 0, 3.4), e, c, s) for n, k, loc, e, c, s in lights]
        rv.setup(900, 1100, world)
        rv.camera((9.5, -12.5, 6.4), (0, 0.3, 3.3), lens=45)
        rv.render(os.path.join(out, f"tx_{name}_34.png"))
        if name == "moonkey":
            rv.camera((0, -15, 4.6), (0, 0.3, 3.3), lens=45)
            rv.render(os.path.join(out, "tx_moonkey_front.png"))
            rv.camera((-14, 4, 5.0), (0, 0.5, 3.3), lens=45)
            rv.render(os.path.join(out, "tx_moonkey_side.png"))
            rv.setup(900, 700, world)
            rv.camera((1.0, -6.8, 4.7), (0, -0.6, 4.3), lens=55)
            rv.render(os.path.join(out, "tx_moonkey_face.png"))
            bg.apply_face(arm, "phase")
            gr.apply_pose(arm, "phase_glide")
            bg.apply_face(arm, "phase")
            phase_material(body)
            rv.setup(900, 1100, world)
            rv.camera((9.5, -12.5, 6.4), (0, 0.3, 3.6), lens=45)
            rv.render(os.path.join(out, "tx_phase_glide.png"))
            g = rv.ground()
            append(rv.WEREWOLF, (5.0, 1.5, 0))
            append(WITCH, (-5.0, 1.5, 0))
            rv.setup(1280, 720, world)
            rv.camera((1.0, -26, 11), (0, 1, 2.8), lens=30)
            rv.render(os.path.join(out, "tx_lineup_phase.png"))
            bsdf = next(n for n in body.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            bsdf.inputs["Alpha"].default_value = 1.0
            bsdf.inputs["Emission Color"].default_value = (0, 0, 0, 1)
            gr.apply_pose(arm, "idle")
            bg.apply_face(arm, "sly")
            rv.render(os.path.join(out, "tx_lineup_gameplay.png"))
            rv.camera((0.5, -14, 4.6), (0.3, 1, 3.3), lens=35)
            rv.render(os.path.join(out, "tx_lineup_close.png"))
            bpy.data.objects.remove(g, do_unlink=True)
        for o in made:
            bpy.data.objects.remove(o, do_unlink=True)
    print("REVIEW", out)


if __name__ == "__main__":
    main()
