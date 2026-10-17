"""Final 10-monster family shelf review (background Blender only, read-only on every .blend, never saves):

  blender -b --factory-startup --python tools/blender/launch_monsters/family_shelf.py -- [out_dir]

Loads the shipped five (Ghost, Werewolf, Witch, Skeleton, Vampire) at rest WITH textures through
review_vampire_r5.load_ref and the five new ones (Mummy, Patchwork, Scarecrow, Gargoyle, Slime) from their
SS_<M>_Mesh.blend, all at native scale on one ground, and writes shelf_night.png, shelf_studio.png,
silhouettes_64px.png (+ _x4) and proportions.txt.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0]) if argv else os.path.join(REPO, "docs", "art", "launch-monsters", "shelf")
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import review_vampire_r5 as rr5  # noqa: E402

SHIPPED = ["Werewolf", "Witch", "Ghost", "Skeleton", "Vampire"]
NEW = ["Mummy", "Patchwork", "Scarecrow", "Gargoyle", "Slime"]
ORDER = SHIPPED + NEW
SPACING = 7.0
scene = bpy.context.scene
failures = []


def fix_images(imgs, blend_dir, tag):
    ok = True
    for img in imgs:
        if img.source != "FILE":
            continue
        if img.packed_file is None:
            fp = img.filepath
            if fp.startswith("//"):
                fp = os.path.normpath(os.path.join(blend_dir, fp[2:]))
            elif not os.path.isabs(fp):
                fp = os.path.normpath(os.path.join(blend_dir, fp))
            img.filepath = fp
            try:
                img.reload()
            except Exception as e:  # noqa: BLE001
                print("  reload failed", img.name, e)
        size = tuple(img.size)
        good = size[0] > 0 and size[1] > 0
        print(f"IMAGE {tag} {img.name} size={size} packed={img.packed_file is not None} {'OK' if good else 'FAIL'}")
        if not good:
            ok = False
            failures.append(f"{tag}:{img.name}")
    return ok


def load_new(monster):
    path = os.path.join(REPO, "art", "blender", "monsters", monster.lower(), "default", f"SS_{monster}_Mesh.blend")
    blend_dir = os.path.dirname(path)
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = list(src.objects)
        dst.materials = list(src.materials)
        dst.images = list(src.images)
    loaded = [o for o in dst.objects if o is not None]
    root = bpy.data.objects.new(f"REF_{monster}", None)
    scene.collection.objects.link(root)
    kept = []
    for o in loaded:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
            o.animation_data_clear()
        scene.collection.objects.link(o)
        if o.type != "MESH":
            o.hide_render = o.hide_viewport = True
            continue
        if o.hide_render or o.hide_viewport:
            print(f"  skip hidden {o.name}")
            continue
        kept.append(o)
    for o in loaded:
        if o.parent is None:
            o.parent = root
    ok = fix_images([i for i in dst.images if i is not None], blend_dir, monster)
    print(f"LOAD {monster}: {len(kept)} meshes ({', '.join(o.name for o in kept)}) images_ok={ok}")
    return root


def measure(root, monster):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    mn = Vector((1e9,) * 3)
    mx = Vector((-1e9,) * 3)
    tris = 0
    head = []
    for o in [root] + list(root.children_recursive):
        if o.type != "MESH" or o.hide_render:
            continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        me.transform(o.matrix_world)
        tris += sum(len(p.vertices) - 2 for p in me.polygons)
        gn = [g.name for g in o.vertex_groups]
        for i, v in enumerate(me.vertices):
            co = v.co
            for k in range(3):
                mn[k] = min(mn[k], co[k])
                mx[k] = max(mx[k], co[k])
            if i < len(o.data.vertices):
                for g in o.data.vertices[i].groups:
                    if gn[g.group].lower() == "head" and g.weight > 0.5:
                        head.append(co.z)
        bpy.data.meshes.remove(me)
    h = mx.z - mn.z
    hp = None
    if head and h > 0:
        hp = (max(head) - min(head)) / h * 100
    return {"name": monster, "height": h, "width": mx.x - mn.x, "depth": mx.y - mn.y, "zmin": mn.z, "head": hp, "tris": tris}


def label(text, x):
    c = bpy.data.curves.new("LBL_" + text, "FONT")
    c.body = text
    c.size = 0.55
    c.align_x = "CENTER"
    o = bpy.data.objects.new("LBL_" + text, c)
    scene.collection.objects.link(o)
    o.location = (x, -2.2, -1.0)
    o.rotation_euler = (math.radians(90), 0, 0)
    return o


def main():
    os.makedirs(OUT, exist_ok=True)
    for o in list(bpy.data.objects):  # factory-startup cube, light, camera
        bpy.data.objects.remove(o, do_unlink=True)
    roots = {}
    for m in ["Werewolf", "Witch", "Ghost", "Skeleton", "Vampire"]:
        roots[m], _ = rr5.load_ref(m)
    for m in NEW:
        roots[m] = load_new(m)
    mets = [measure(roots[m], m) for m in ORDER]
    # place
    n = len(ORDER)
    labels = []
    for i, m in enumerate(ORDER):
        x = (i - (n - 1) / 2) * SPACING
        roots[m].location = (x, 0, 0)
        roots[m].rotation_euler = (0, 0, math.radians(-20))
        labels.append(label(m, x))
    hmax = max(x["height"] for x in mets)
    with open(os.path.join(OUT, "proportions.txt"), "w") as f:
        f.write("monster     height  width  depth  zmin  head%   tris   (native scale, rest pose)\n")
        for x in mets:
            hp = f"{x['head']:.1f}" if x["head"] is not None else "n/a"
            f.write(f"{x['name']:<11} {x['height']:6.2f} {x['width']:6.2f} {x['depth']:6.2f} {x['zmin']:5.2f} {hp:>6} {x['tris']:6d}\n")
            print("PROP", x)
        f.write(f"\nimage load failures: {failures or 'none'}\n")
    # colour shelves
    zc = hmax / 2 - 0.2
    W = n * SPACING
    pxh = int(3600 * (hmax + 2.4) / W)
    rv.camera((0, -60, zc), (0, 0, zc), ortho=W)
    for tag, mode in (("shelf_night", "night"), ("shelf_studio", "studio")):
        rv.setup(3600, pxh, mode)
        scene.display.shading.color_type = "TEXTURE"
        rv.render(os.path.join(OUT, tag + ".png"))
    # silhouettes: front view, yaw 0, ~64 px per figure height (tallest)
    for l in labels:
        l.hide_render = True
    for m in ORDER:
        roots[m].rotation_euler = (0, 0, 0)
    ppu = 64.0 / hmax
    wpx = int(round(W * ppu))
    hpx = int(round(64 + 12))
    rv.camera((0, -60, hmax / 2 + 0.2), (0, 0, hmax / 2 + 0.2), ortho=W)
    rv.setup(wpx, hpx, "silhouette")
    p = os.path.join(OUT, "silhouettes_64px.png")
    rv.render(p)
    rv.upscale_nearest(p, os.path.join(OUT, "silhouettes_64px_x4.png"), 4)
    print("DONE failures:", failures or "none")


main()
