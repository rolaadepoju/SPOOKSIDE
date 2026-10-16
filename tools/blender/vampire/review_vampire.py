"""Vampire blockout review renders (background Blender only).

  blender -b --factory-startup --python tools/blender/vampire/review_vampire.py

Opens art/blender/monsters/vampire/explore/SS_Vampire_Blockout.blend (built by blockout_vampire.py),
pulls the four production monsters in at rest pose from their Default .blend files (read only,
nothing is saved back), and writes to docs/art/vampire/review/:
  vampire_lineup_front.png        black fills on light, Ghost / Werewolf / Witch / Skeleton / A / B / C
  vampire_lineup_front_64px.png   the same lineup at about 64 px per figure, plus a x4 nearest copy
  vampire_lineup_side.png         side silhouettes of A / B / C
  vampire_<V>_shaded_front.png, vampire_<V>_shaded_34.png     review lighting, palette colours
  vampire_<V>_carry_front.png, vampire_<V>_carry_side.png     pumpkin (1.25 x 1.25 x 1.06) at the
                                  carry anchor with the 1.75 clearance sphere as a wireframe
  vampire_contact_sheet.png       the per-variant renders tiled (columns A, B, C)
Same Workbench review lighting as tools/blender/werewolf/render_review.py.
"""

import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BLEND_IN = os.path.join(
    REPO, "art", "blender", "monsters", "vampire", "explore", "SS_Vampire_Blockout.blend"
)
OUT = os.path.join(REPO, "docs", "art", "vampire", "review")
REFS = ["Ghost", "Werewolf", "Witch", "Skeleton"]
VARS = [("A", "A_ScallopFan"), ("B", "B_QuestionMark"), ("C", "C_StorkTailcoat")]
CARRY = Vector((0, -1.5, 8.69))
SPACING = 6.6


def require_background():
    if not bpy.app.background:
        raise RuntimeError("run with blender -b --factory-startup, never in a live Blender session")


def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def flat_mat(name, hx):
    m = bpy.data.materials.new(name)
    m.diffuse_color = lin(hx)
    return m


def import_reference(monster, mat):
    """Bring a production monster in at rest pose as plain baked meshes under an empty."""
    path = os.path.join(
        REPO, "art", "blender", "monsters", monster.lower(), "default", f"SS_{monster}_Default.blend"
    )
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects]
    loaded = [o for o in dst.objects if o is not None]
    for o in loaded:
        bpy.context.scene.collection.objects.link(o)
    for o in loaded:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
            o.animation_data_clear()
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    root = bpy.data.objects.new(f"REF_{monster}", None)
    bpy.context.scene.collection.objects.link(root)
    for o in loaded:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(ev)
        me.transform(o.matrix_world)
        me.materials.append(mat)
        new = bpy.data.objects.new(f"REF_{monster}_{o.name}", me)
        bpy.context.scene.collection.objects.link(new)
        new.parent = root
    for o in loaded:
        bpy.data.objects.remove(o, do_unlink=True)
    vs = [c.matrix_world @ v.co for c in root.children for v in c.data.vertices]
    print(
        f"REF {monster}: x {min(v.x for v in vs):.2f}..{max(v.x for v in vs):.2f} "
        f"y {min(v.y for v in vs):.2f}..{max(v.y for v in vs):.2f} "
        f"z {min(v.z for v in vs):.2f}..{max(v.z for v in vs):.2f}"
    )
    return root


def setup(width, height, mode):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    shading = scene.display.shading
    scene.view_settings.view_transform = "Standard"
    if mode == "silhouette":
        shading.light = "FLAT"
        shading.color_type = "SINGLE"
        shading.single_color = (0, 0, 0)
        scene.world.color = (0.94, 0.93, 0.92)
        shading.show_cavity = False
        shading.show_specular_highlight = False
    else:
        shading.light = "STUDIO"
        shading.color_type = "MATERIAL"
        shading.show_cavity = True
        shading.cavity_type = "BOTH"
        shading.cavity_ridge_factor = 0.6
        shading.cavity_valley_factor = 1.0
        shading.show_specular_highlight = True
        scene.world.color = (0.24, 0.22, 0.3) if mode == "night" else (0.62, 0.6, 0.66)


def camera(location, target, ortho=None, lens=50):
    for c in [o for o in bpy.data.objects if o.name.startswith("ReviewCam")]:
        bpy.data.objects.remove(c, do_unlink=True)
    data = bpy.data.cameras.new("ReviewCam")
    if ortho:
        data.type = "ORTHO"
        data.ortho_scale = ortho
    else:
        data.lens = lens
    cam = bpy.data.objects.new("ReviewCam", data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = Vector(location)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def show(root, visible):
    for c in root.children:
        c.hide_render = not visible
        c.hide_viewport = not visible


def label(text, x, z=-1.2, size=0.62):
    cu = bpy.data.curves.new("lbl_" + text, "FONT")
    cu.body = text
    cu.size = size
    cu.align_x = "CENTER"
    ob = bpy.data.objects.new("LBL_" + text, cu)
    bpy.context.scene.collection.objects.link(ob)
    ob.rotation_euler = (math.radians(90), 0, 0)
    ob.location = (x, 0, z)
    return ob


def ground_strip(width):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= width
        v.co.y *= 0.2
        v.co.z *= 0.06
    me = bpy.data.meshes.new("LineupGround")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("LBL_Ground", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = (0, 0, -0.03)
    return ob


def tile(paths, out, cols):
    imgs = []
    for p in paths:
        img = bpy.data.images.load(p)
        w, h = img.size
        imgs.append(np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4))
        bpy.data.images.remove(img)
    th = max(t.shape[0] for t in imgs)
    tw = max(t.shape[1] for t in imgs)
    rows = (len(imgs) + cols - 1) // cols
    sheet = np.ones((rows * th, cols * tw, 4), dtype=np.float32)
    for i, t in enumerate(imgs):
        r, c = divmod(i, cols)
        y0 = (rows - 1 - r) * th
        sheet[y0 : y0 + t.shape[0], c * tw : c * tw + t.shape[1]] = t
    img = bpy.data.images.new("sheet", cols * tw, rows * th, alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    print("sheet", out)


def upscale_nearest(src, out, k):
    img = bpy.data.images.load(src)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    px = np.repeat(np.repeat(px, k, axis=0), k, axis=1)
    big = bpy.data.images.new("big", w * k, h * k, alpha=True)
    big.pixels = px.ravel()
    big.filepath_raw = out
    big.file_format = "PNG"
    big.save()
    print("upscaled", out)


def main():
    require_background()
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    scene = bpy.context.scene
    vamps = {k: bpy.data.objects["SS_Vampire_" + full] for k, full in VARS}
    ref_mat = flat_mat("M_Ref_Grey", "#8A8794")
    refs = {m: import_reference(m, ref_mat) for m in REFS}

    # ---- front silhouette lineup: the four production monsters + A/B/C ----
    order = [(m, refs[m]) for m in REFS] + [(f"Vampire {k}", vamps[k]) for k, _ in VARS]
    n = len(order)
    for i, (name, root) in enumerate(order):
        x = (i - (n - 1) / 2) * SPACING
        root.location = (x, 0, 0)
        root.rotation_euler = (0, 0, 0)
        show(root, True)
        label(name, x)
    ground_strip(n * SPACING)
    width = n * SPACING
    camera((0, -80, 2.9), (0, 0, 2.9), ortho=width)
    setup(2800, int(2800 * 11.0 / width), "silhouette")
    render(os.path.join(OUT, "vampire_lineup_front.png"))
    # phone-size check: each figure about 64 px tall
    px_per_stud = 64 / 6.6
    w_px = int(width * px_per_stud)
    setup(w_px, int(w_px * 11.0 / width), "silhouette")
    p64 = os.path.join(OUT, "vampire_lineup_front_64px.png")
    render(p64)
    upscale_nearest(p64, os.path.join(OUT, "vampire_lineup_front_64px_x4.png"), 4)
    for ob in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(ob, do_unlink=True)

    # ---- side silhouettes of A/B/C ----
    for m, root in refs.items():
        show(root, False)
    # camera on +X looks toward -X: screen right is +Y and the figures (facing -Y) face left
    for i, (k, _) in enumerate(VARS):
        vamps[k].location = (0, (i - 1) * 5.5, 0)
        vamps[k].rotation_euler = (0, 0, 0)
    camera((80, 0, 3.4), (0, 0, 3.4), ortho=18)
    setup(1800, 900, "silhouette")
    render(os.path.join(OUT, "vampire_lineup_side.png"))

    # ---- per-variant shaded and carry renders ----
    pumpkin_mat = flat_mat("M_Pumpkin_Preview", "#E8741C")
    zone_mat = flat_mat("M_ClearZone_Preview", "#3FB6B0")
    tiles = {k: [] for k, _ in VARS}
    for k, _ in VARS:
        for kk, r in vamps.items():
            show(r, kk == k)
            r.location = (0, 0, 0)
            r.rotation_euler = (0, 0, 0)
        root = vamps[k]
        # shaded front + 3/4
        for tag, yaw in (("shaded_front", 0), ("shaded_34", -35)):
            root.rotation_euler = (0, 0, math.radians(yaw))
            camera((0, -60, 3.7), (0, 0, 3.7), ortho=9.6)
            setup(600, 760, "shaded")
            path = os.path.join(OUT, f"vampire_{k}_{tag}.png")
            render(path)
            tiles[k].append(path)
        # carry check
        root.rotation_euler = (0, 0, 0)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)
        for v in bm.verts:
            v.co = CARRY + Vector((v.co.x * 1.25, v.co.y * 1.25, v.co.z * 1.06))
        me = bpy.data.meshes.new("Pumpkin")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(pumpkin_mat)
        pump = bpy.data.objects.new("PREVIEW_Pumpkin", me)
        scene.collection.objects.link(pump)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.75)
        for v in bm.verts:
            v.co += CARRY
        me2 = bpy.data.meshes.new("Zone")
        bm.to_mesh(me2)
        bm.free()
        me2.materials.append(zone_mat)
        zone = bpy.data.objects.new("PREVIEW_Zone", me2)
        scene.collection.objects.link(zone)
        wf = zone.modifiers.new("wf", "WIREFRAME")
        wf.thickness = 0.025
        for tag, cam_loc in (("carry_front", (0, -60, 4.6)), ("carry_side", (60, 0, 4.6))):
            camera(cam_loc, (0, 0, 4.6), ortho=11.6)
            setup(600, 760, "shaded")
            path = os.path.join(OUT, f"vampire_{k}_{tag}.png")
            render(path)
            tiles[k].append(path)
        bpy.data.objects.remove(pump, do_unlink=True)
        bpy.data.objects.remove(zone, do_unlink=True)

    # contact sheet: columns A B C, rows shaded front / shaded 3/4 / carry front / carry side
    paths = []
    for row in range(4):
        for k, _ in VARS:
            paths.append(tiles[k][row])
    tile(paths, os.path.join(OUT, "vampire_contact_sheet.png"), 3)


if __name__ == "__main__":
    main()
