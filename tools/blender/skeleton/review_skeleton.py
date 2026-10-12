"""Skeleton textured review (background Blender, EEVEE, never saves the .blend).

  blender -b --factory-startup art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend \
      --python tools/blender/skeleton/review_skeleton.py

Lights the baked materials with the Werewolf/Witch/Ghost review rigs (neutral studio, cool moonlight
key + rim): 3/4, front, side and back, a face close-up (the ember carved-light slits), then a night
lineup beside the production Werewolf, Witch and Ghost at gameplay distance and close up.

Outputs: art/renders/skeleton/mat_views.png (neutral 3/4, moon 3/4, front, side, back),
mat_moonkey_face.png, mat_lineup_gameplay.png and mat_lineup_close.png. Tiles go to SS_TILES.
"""

import os
import shutil
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "witch"))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "ghost"))
import review_ghost as rg  # noqa: E402
import review_witch as rv  # noqa: E402
import skeleton_face as sf  # noqa: E402
import skeleton_rigfit as fit  # noqa: E402

GHOST = os.path.join(rv.rf.REPO, "art", "blender", "monsters", "ghost", "default", "SS_Ghost_Default.blend")


def report_materials():
    for name in ("SS_Skeleton_Default_Body", "SS_Skeleton_Default_Face"):
        obj = bpy.data.objects[name]
        for mat in obj.data.materials:
            imgs = [n.image for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image]
            print("MAT", name, mat.name, " ".join(f"{i.name}:{i.size[0]}x{i.size[1]}:{bpy.path.abspath(i.filepath)}" for i in imgs))
            for i in imgs:
                if i.size[0] == 0:
                    raise SystemExit(f"review_skeleton.py: missing texture {i.filepath}")


def main():
    if not bpy.app.background:
        raise SystemExit("review_skeleton.py: run in background Blender only")
    for b in ("X_Jaw", "X_Brow", "X_Eye_L", "X_Eye_R"):
        if b not in fit.poses.ORDER:
            fit.poses.ORDER.append(b)
    report_materials()
    os.makedirs(fit.TILES, exist_ok=True)
    tile = lambda n: os.path.join(fit.TILES, f"skmat_{n}.png")  # noqa: E731
    arm = bpy.data.objects["SS_Skeleton_Default_Rig"]
    sf.apply_expr(arm, "stubborn")
    views = []
    for name, (world, lights) in rv.RIGS.items():
        made = [rv.light(n, k, loc, (0, 0, 3.4), e, c, s) for n, k, loc, e, c, s in lights]
        rv.setup(900, 1100, world)
        rv.camera((-9.5, -12.5, 6.4), (0, 0.3, 3.2), lens=45)
        rv.render(tile(f"{name}_34"))
        views.append(tile(f"{name}_34"))
        if name == "moonkey":
            for view, loc in (("front", (0, -15, 4.6)), ("side", (-15, 1, 5.0)), ("back", (6, 14, 6.0))):
                rv.camera(loc, (0, 0.2, 3.2), lens=45)
                rv.render(tile(f"moonkey_{view}"))
                views.append(tile(f"moonkey_{view}"))
            rv.setup(900, 700, world)
            rv.camera((-1.2, -7.4, 5.4), (0, -0.8, 4.6), lens=55)
            rv.render(os.path.join(fit.RENDERS, "mat_moonkey_face.png"))
            g = rv.ground()
            rg.append(rv.WEREWOLF, (6.0, 2.0, 0))
            rg.append(rg.WITCH, (-6.0, 2.0, 0))
            rg.append(GHOST, (12.0, 3.0, 0))
            rv.setup(1280, 720, world)
            rv.camera((3.0, -30, 12), (3.0, 1.5, 2.8), lens=30)
            rv.render(os.path.join(fit.RENDERS, "mat_lineup_gameplay.png"))
            rv.camera((2.0, -17, 4.8), (2.0, 1.5, 3.3), lens=35)
            rv.render(os.path.join(fit.RENDERS, "mat_lineup_close.png"))
            bpy.data.objects.remove(g, do_unlink=True)
        for o in made:
            bpy.data.objects.remove(o, do_unlink=True)
    fit.contact_sheet(views, len(views), os.path.join(fit.RENDERS, "mat_views.png"))
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    if not os.environ.get("SS_TILES"):
        shutil.rmtree(fit.TILES, ignore_errors=True)
    print("REVIEW", fit.RENDERS)


if __name__ == "__main__":
    main()
