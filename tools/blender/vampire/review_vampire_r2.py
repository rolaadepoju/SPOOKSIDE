"""Vampire round 2 review renders (background Blender only).

  blender -b --factory-startup --python tools/blender/vampire/review_vampire_r2.py

Opens art/blender/monsters/vampire/explore/SS_Vampire_R2.blend, pulls the four shipped monsters in at rest
pose (read only), writes docs/art/vampire/review/r2/:
  r2_lineup_front.png, r2_lineup_front_64px.png (+ _x4)   silhouettes next to Ghost/Werewolf/Witch/Skeleton
  r2_shaded_front/34/side.png                            Workbench STUDIO review lighting (as render_review.py)
  r2_carry_front/side.png                                pumpkin at the carry anchor + clearance numbers
  r2_shelf.png                                           shipped four with their own materials beside the R2
  r2_contact_sheet.png
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import review_vampire as rv  # noqa: E402

OUT = os.path.join(rv.REPO, "docs", "art", "vampire", "review", "r2")
BLEND_IN = os.path.join(rv.REPO, "art", "blender", "monsters", "vampire", "explore", "SS_Vampire_R2.blend")
CARRY = rv.CARRY


def lit_reference(monster):
    """Shipped monster with its own materials (for the shelf comparison)."""
    path = os.path.join(rv.REPO, "art", "blender", "monsters", monster.lower(), "default", f"SS_{monster}_Default.blend")
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
    loaded = [o for o in dst.objects if o is not None]
    for o in loaded:
        bpy.context.scene.collection.objects.link(o)
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
            o.animation_data_clear()
    bpy.context.view_layer.update()
    root = bpy.data.objects.new(f"SHELF_{monster}", None)
    bpy.context.scene.collection.objects.link(root)
    dg = bpy.context.evaluated_depsgraph_get()
    for o in loaded:
        if o.type != "MESH":
            continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        me.transform(o.matrix_world)
        new = bpy.data.objects.new("SHELF_" + o.name, me)
        bpy.context.scene.collection.objects.link(new)
        new.parent = root
    for o in loaded:
        bpy.data.objects.remove(o, do_unlink=True)
    return root


def main():
    rv.require_background()
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    scene = bpy.context.scene
    vamp = bpy.data.objects["SS_Vampire_R2"]
    ref_mat = rv.flat_mat("M_Ref_Grey", "#8A8794")
    refs = {m: rv.import_reference(m, ref_mat) for m in rv.REFS}

    order = [(m, refs[m]) for m in rv.REFS] + [("Vampire R2", vamp)]
    n = len(order)
    for i, (name, root) in enumerate(order):
        x = (i - (n - 1) / 2) * rv.SPACING
        root.location = (x, 0, 0)
        rv.show(root, True)
        rv.label(name, x)
    rv.ground_strip(n * rv.SPACING)
    width = n * rv.SPACING
    rv.camera((0, -80, 2.9), (0, 0, 2.9), ortho=width)
    rv.setup(2400, int(2400 * 11.0 / width), "silhouette")
    rv.render(os.path.join(OUT, "r2_lineup_front.png"))
    w_px = int(width * 64 / 6.6)
    rv.setup(w_px, int(w_px * 11.0 / width), "silhouette")
    p64 = os.path.join(OUT, "r2_lineup_front_64px.png")
    rv.render(p64)
    rv.upscale_nearest(p64, os.path.join(OUT, "r2_lineup_front_64px_x4.png"), 4)
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)

    for root in refs.values():
        rv.show(root, False)
    vamp.location = (0, 0, 0)
    tiles = []
    for tag, yaw in (("shaded_front", 0), ("shaded_34", -35), ("shaded_side", -90)):
        vamp.rotation_euler = (0, 0, math.radians(yaw))
        rv.camera((0, -60, 3.5), (0, 0, 3.5), ortho=9.6)
        rv.setup(700, 860, "shaded")
        path = os.path.join(OUT, f"r2_{tag}.png")
        rv.render(path)
        tiles.append(path)
    # carry check with the numbers
    vamp.rotation_euler = (0, 0, 0)
    pm = rv.flat_mat("M_Pumpkin_Preview", "#E8741C")
    zm = rv.flat_mat("M_ClearZone_Preview", "#3FB6B0")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)
    for v in bm.verts:
        v.co = CARRY + Vector((v.co.x * 1.25, v.co.y * 1.25, v.co.z * 1.06))
    me = bpy.data.meshes.new("Pumpkin")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(pm)
    scene.collection.objects.link(bpy.data.objects.new("PREVIEW_Pumpkin", me))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.75)
    for v in bm.verts:
        v.co += CARRY
    me2 = bpy.data.meshes.new("Zone")
    bm.to_mesh(me2)
    bm.free()
    me2.materials.append(zm)
    zone = bpy.data.objects.new("PREVIEW_Zone", me2)
    scene.collection.objects.link(zone)
    zone.modifiers.new("wf", "WIREFRAME").thickness = 0.025
    bpy.context.view_layer.update()
    vs = [c.matrix_world @ v.co for c in vamp.children for v in c.data.vertices]
    dist = min((v - CARRY).length for v in vs)
    print(f"CARRY clearance to carry point {dist:.2f} (limit 1.75); pumpkin surface gap ~{(dist - 1.25):.2f} studs")
    for tag, cam in (("carry_front", (0, -60, 4.6)), ("carry_side", (60, 0, 4.6))):
        rv.camera(cam, (0, 0, 4.6), ortho=11.6)
        rv.setup(700, 860, "shaded")
        ob = rv.label(f"clearance {dist:.2f} studs (min 1.75)", 0, z=-0.6, size=0.5)
        ob.rotation_euler = (math.radians(90), 0, 0) if tag == "carry_front" else (math.radians(90), 0, math.radians(90))
        path = os.path.join(OUT, f"r2_{tag}.png")
        rv.render(path)
        bpy.data.objects.remove(ob, do_unlink=True)
        tiles.append(path)
    for ob in [o for o in bpy.data.objects if o.name.startswith("PREVIEW")]:
        bpy.data.objects.remove(ob, do_unlink=True)

    # shelf: the shipped four with their own materials, then the Vampire
    try:
        for root in refs.values():
            for c in list(root.children):
                bpy.data.objects.remove(c, do_unlink=True)
            bpy.data.objects.remove(root, do_unlink=True)
        shelf = [lit_reference(m) for m in rv.REFS]
        vamp.rotation_euler = (0, 0, math.radians(-20))
        vamp.hide_render = False
        rv.show(vamp, True)
        figs = shelf + [vamp]
        for i, root in enumerate(figs):
            root.location = ((i - (len(figs) - 1) / 2) * 5.6, 0, 0)
            root.rotation_euler = (0, 0, math.radians(-20))
        rv.camera((0, -60, 3.4), (0, 0, 3.4), ortho=len(figs) * 5.6)
        rv.setup(2400, 700, "night")
        scene.display.shading.color_type = "TEXTURE"
        shelf_path = os.path.join(OUT, "r2_shelf.png")
        rv.render(shelf_path)
        # vampire's own materials need MATERIAL colour; render again for it is not possible in one pass, so the
        # vampire shows in texture mode with its viewport colours only if the mode allows; accept that.
    except Exception as exc:  # shelf is a bonus
        print("shelf failed", exc)

    rv.tile(tiles, os.path.join(OUT, "r2_contact_sheet.png"), 3)


if __name__ == "__main__":
    main()
