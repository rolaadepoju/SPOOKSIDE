"""SPOOKSIDE launch monetization art: the 3D layers (Cycles CPU, transparent film).

Renders the game's REAL authored meshes, read-only (nothing is saved back, uploaded or published):

  art/blender/store/shop_kit/ShopKit.blend     SHOP_Coin_<Pack> (+ _Lid, _Spill) and SHOP_Coin_Single,
                                               textured by the CS_KitAtlas2 atlas (M_CS_Kit2)
  art/blender/vampire/skins/Vampire_CurtainCall.blend   the Curtain Call premium skin (body, eyes,
                                               monocle/bow accessory) with its exported maps
  art/blender/monsters/vampire/default/SS_Vampire_Default_Anim.blend   the Vampire's real actions

Layers (written to art/launch/monetization/_layers/ unless noted):
  pack_<id>          one pack framed alone, 1024 square (also copied to coin_packs/<id>_render.png)
  lineup             all five packs on one shelf, sizes normalised to an escalating ladder
  coin               the single Coin, face-on 3/4, 512 square
  vampire            Curtain Call on a frame of its real Ready action, 1024x1280 (frame window)

  PYTHONDONTWRITEBYTECODE=1 <bpy python> art/launch/source/monetization/render_monetization.py <layer|packs|all> [--preview]
"""

import math
import os
import shutil
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
SHOP = os.path.join(REPO, "art", "blender", "store", "shop_kit", "ShopKit.blend")
CC = os.path.join(REPO, "art", "blender", "vampire", "skins", "Vampire_CurtainCall.blend")
CC_TEX = os.path.join(REPO, "art", "blender", "vampire", "skins", "export")
VAMP_ANIM = os.path.join(REPO, "art", "blender", "monsters", "vampire", "default", "SS_Vampire_Default_Anim.blend")
OUT = os.path.join(REPO, "art", "launch", "monetization", "_layers")
PACK_OUT = os.path.join(REPO, "art", "launch", "monetization", "coin_packs")
PREVIEW = "--preview" in sys.argv
PACKS = ("POCKET", "POUCH", "STASH", "HAUL", "VAULT")

CANDLE = (1.0, 0.72, 0.40)
MOON = (0.62, 0.72, 1.0)
TEAL = (0.45, 0.85, 0.85)


def lin(c):
    return tuple(max(0.0, x) ** 2.2 for x in c)


def setup(res_x, res_y, samples=80):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16 if PREVIEW else samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2  # four cores are shared with other lanes
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 35 if PREVIEW else 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = -0.2
    world = bpy.data.worlds.new("MZ_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (*lin((0.18, 0.14, 0.26)), 1.0)
    bg.inputs[1].default_value = 0.45
    return scene


def shadow_catcher(z=0.0, size=80):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    plane = bpy.context.active_object
    plane.name = "MZ_ShadowCatcher"
    plane.is_shadow_catcher = True
    return plane


def aim(obj, target):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def light(kind, loc, energy, rgb, target, size=1.0, name="MZ_Light"):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = rgb
    if kind == "AREA":
        data.size = size
    else:
        data.shadow_soft_size = size
    obj = bpy.data.objects.new(name, data)
    obj.location = loc
    bpy.context.scene.collection.objects.link(obj)
    aim(obj, target)
    return obj


def world_bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi, pts


def fit_camera(objs, direction, lens=50, margin=1.12, lift=0.0):
    """Perspective camera looking along -direction, pulled back until every bbox corner fits."""
    bpy.context.view_layer.update()
    lo, hi, pts = world_bbox(objs)
    centre = (lo + hi) / 2
    centre.z += lift
    data = bpy.data.cameras.new("MZ_Cam")
    data.lens = lens
    data.sensor_fit = "AUTO"
    cam = bpy.data.objects.new("MZ_Cam", data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    d = Vector(direction).normalized()
    cam.location = centre + d * 50
    aim(cam, centre)
    bpy.context.view_layer.update()
    loc, scale = cam.camera_fit_coords(bpy.context.evaluated_depsgraph_get(), [c for p in pts for c in p])
    cam.location = Vector(loc)
    # pull back along the view axis for a margin
    dist = (cam.location - centre).length
    cam.location = centre + (cam.location - centre).normalized() * dist * margin
    return cam, centre


def three_point(centre, r):
    """Candle key low front-left, cool moon rim behind, a teal kicker right, a soft top."""
    k = r * r
    light("AREA", centre + Vector((-1.6 * r, -2.0 * r, 1.0 * r)), 95 * k, CANDLE, centre, size=r * 1.4, name="MZ_Key")
    light("AREA", centre + Vector((1.8 * r, -1.2 * r, 0.6 * r)), 26 * k, (0.85, 0.78, 1.0), centre, size=r * 2.0, name="MZ_Fill")
    light("AREA", centre + Vector((-1.4 * r, 2.2 * r, 1.8 * r)), 120 * k, MOON, centre, size=r * 1.2, name="MZ_RimL")
    light("AREA", centre + Vector((2.0 * r, 1.8 * r, 1.0 * r)), 85 * k, TEAL, centre, size=r * 1.2, name="MZ_RimR")
    light("AREA", centre + Vector((0, -0.4 * r, 3.0 * r)), 40 * k, (0.8, 0.7, 1.0), centre, size=r * 2.5, name="MZ_Top")


def clean_alpha(path, floor=0.05):
    """The shadow catcher leaves a faint veil over the whole frame; cut it below `floor` alpha
    with a soft ramp, keeping the real contact shadow."""
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    a = px[:, 3]
    px[:, 3] = np.where(a >= 3 * floor, a, a * np.clip((a - floor) / (2 * floor), 0, 1))
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def render(name):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, f"{name}{'_preview' if PREVIEW else ''}.png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    clean_alpha(path)
    print("RENDERED", path)
    return path


# ---------------------------------------------------------------------------------------------
# Shop kit


def open_shop(keep):
    bpy.ops.wm.open_mainfile(filepath=SHOP)
    for o in list(bpy.data.objects):
        if o.name not in keep:
            bpy.data.objects.remove(o)
    for img in bpy.data.images:
        if img.filepath and not os.path.exists(bpy.path.abspath(img.filepath)):
            raise SystemExit(f"missing texture {img.filepath}")
    objs = [bpy.data.objects[n] for n in keep if n in bpy.data.objects]
    for o in objs:
        o.hide_render = False  # the kit file stores its pieces render-hidden (review renders spawn copies)
        o.hide_viewport = False
        if o.name not in bpy.context.scene.collection.objects and not o.users_collection:
            bpy.context.scene.collection.objects.link(o)
    return objs


def pack_parts(pid):
    base = "SHOP_Coin_" + pid.capitalize()
    return [base, base + "_Lid", base + "_Spill"]


# 3/4 from the front-left and a little above, the shop's own "coins" camera feel
VIEW = (-0.55, -1.35, 0.62)


def pack(pid):
    objs = open_shop(pack_parts(pid))
    setup(1200, 1200, samples=40)
    shadow_catcher()
    cam, centre = fit_camera(objs, VIEW, lens=55, margin=1.1)
    lo, hi, _ = world_bbox(objs)
    three_point(centre, max((hi - lo).length / 2, 0.8))
    path = render("pack_" + pid.lower())
    if not PREVIEW:
        os.makedirs(PACK_OUT, exist_ok=True)
        pass  # post_layers.py trims, centres and writes coin_packs/<id>_render.png


# Lineup ladder: the shop tray scales every pack by the same factor, which makes POCKET a speck
# next to VAULT. For a readable poster the heights are normalised to this ladder instead
# (relative units), so the escalation reads as steps.
LADDER = {"POCKET": 1.0, "POUCH": 1.32, "STASH": 1.62, "HAUL": 2.0, "VAULT": 2.45}


def lineup(project_only=False):
    keep = [n for p in PACKS for n in pack_parts(p)]
    objs = open_shop(keep)
    setup(2400, 1000, samples=32)
    shadow_catcher()
    x = 0.0
    placed = []
    gap = 0.18
    for p in PACKS:
        parts = [bpy.data.objects[n] for n in pack_parts(p)]
        main = parts[0]
        lo, hi, _ = world_bbox([main])
        s = LADDER[p] / (hi.z - lo.z)
        lo, hi, _ = world_bbox(parts)
        w = (hi.x - lo.x) * s * 0.78  # spills overlap the next pack a little, like a crowded shelf
        x += w / 2
        for o in parts:
            o.scale = (s, s, s)
            o.location = (o.location.x * s + x, o.location.y * s, o.location.z * s)
        x += w / 2 + gap
        placed += parts
    # every part's location is relative to the pack pivot (0,0,0; the lids sit at their hinge),
    # so rescaling the location about the origin and shifting it is exact
    bpy.context.view_layer.update()
    cam, centre = fit_camera(placed, (-0.15, -1.4, 0.42), lens=70, margin=1.06)
    lo, hi, _ = world_bbox(placed)
    r = (hi - lo).length / 2
    light("AREA", centre + Vector((-0.5 * r, -1.6 * r, 0.7 * r)), 46 * r * r, CANDLE, centre, size=r * 1.2, name="MZ_Key")
    light("AREA", centre + Vector((0.8 * r, -1.2 * r, 0.4 * r)), 12 * r * r, (0.85, 0.78, 1.0), centre, size=r * 1.6, name="MZ_Fill")
    light("AREA", centre + Vector((-0.6 * r, 1.4 * r, 0.9 * r)), 60 * r * r, MOON, centre, size=r * 1.0, name="MZ_Rim")
    light("AREA", centre + Vector((0.8 * r, 1.2 * r, 0.6 * r)), 40 * r * r, TEAL, centre, size=r * 1.0, name="MZ_Rim2")
    if project_only:
        # each pack's projected body box in lineup.png pixels (labels go under it)
        from bpy_extras.object_utils import world_to_camera_view

        bpy.context.view_layer.update()  # the camera moved in fit_camera; refresh matrix_world
        scene = bpy.context.scene
        W, H = scene.render.resolution_x, scene.render.resolution_y
        boxes = {}
        for p in PACKS:
            main = bpy.data.objects[pack_parts(p)[0]]
            _, _, pts = world_bbox([main])
            uv = [world_to_camera_view(scene, cam, q) for q in pts]
            boxes[p] = [min(u.x for u in uv) * W, (1 - max(u.y for u in uv)) * H, max(u.x for u in uv) * W, (1 - min(u.y for u in uv)) * H]
        import json

        os.makedirs(OUT, exist_ok=True)
        with open(os.path.join(OUT, "lineup_boxes.json"), "w") as f:
            json.dump(boxes, f, indent=1)
        print("BOXES", boxes)
        return
    render("lineup")


def coin():
    objs = open_shop(["SHOP_Coin_Single"])
    setup(512, 512, samples=32)
    c = objs[0]
    c.rotation_euler = (math.radians(62), math.radians(-8), math.radians(14))
    c.location = (0, 0, 0.6)
    cam, centre = fit_camera(objs, (0, -1, 0.15), lens=80, margin=1.05)
    three_point(centre, 0.6)
    render("coin")


# ---------------------------------------------------------------------------------------------
# Curtain Call Vampire


def vampire(action="Ready", frame=10, name="vampire", rz=-22):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(CC, link=False) as (src, dst):
        dst.objects = [n for n in src.objects]
    for o in dst.objects:
        if o is not None:
            bpy.context.scene.collection.objects.link(o)
    for img in bpy.data.images:
        if img.source == "FILE" and img.filepath:
            cand = os.path.join(CC_TEX, os.path.basename(img.filepath.replace("\\", "/")))
            if not os.path.exists(cand):
                raise SystemExit(f"missing Curtain Call map {img.filepath}")
            img.filepath = cand
            img.reload()
    with bpy.data.libraries.load(VAMP_ANIM, link=False) as (src, dst):
        dst.actions = [a for a in src.actions if a.endswith("_" + action)]
    act = dst.actions[0]
    rig = bpy.data.objects["SS_Vampire_Default_Rig"]
    rig.animation_data_create()
    rig.animation_data.action = act
    slots = getattr(act, "slots", None)
    if slots and getattr(rig.animation_data, "action_slot", None) is None:
        rig.animation_data.action_slot = slots[0]
    print("ACTION RANGE", act.frame_range[:])
    bpy.context.scene.frame_set(int(frame))
    rig.rotation_euler = (0, 0, math.radians(rz))
    for o in bpy.data.objects:
        if o.type == "EMPTY":
            o.hide_render = True
    bpy.context.view_layer.update()
    setup(1024, 1280, samples=48)
    shadow_catcher()
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and not o.is_shadow_catcher]
    # evaluated (posed) bounds
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in meshes:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        pts += [o.matrix_world @ v.co for v in me.vertices]
        ev.to_mesh_clear()
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    print("POSED BOUNDS", tuple(lo), tuple(hi))
    centre = (lo + hi) / 2
    data = bpy.data.cameras.new("MZ_Cam")
    data.lens = 60
    data.sensor_fit = "VERTICAL"
    cam = bpy.data.objects.new("MZ_Cam", data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    h = hi.z - lo.z
    # frame: feet at ~88% down the 1280 frame, head with headroom; slight low angle (heroic, not epic)
    dist = h / (2 * math.tan(data.angle_y / 2)) * 1.42
    target = Vector((centre.x, centre.y, lo.z + h * 0.47))
    cam.location = target + Vector((0.0, -1.0, 0.08)).normalized() * dist
    aim(cam, target)
    r = h * 0.6
    light("AREA", target + Vector((-1.4 * r, -1.8 * r, 0.9 * r)), 70 * r * r, CANDLE, target, size=r, name="MZ_Key")
    light("AREA", target + Vector((1.6 * r, -1.4 * r, 0.3 * r)), 18 * r * r, (0.85, 0.8, 1.0), target, size=r * 1.6, name="MZ_Fill")
    light("AREA", target + Vector((-1.6 * r, 1.8 * r, 1.4 * r)), 110 * r * r, MOON, target, size=r, name="MZ_RimL")
    light("AREA", target + Vector((1.8 * r, 1.6 * r, 0.9 * r)), 90 * r * r, TEAL, target, size=r, name="MZ_RimR")
    render(name)


LAYERS = {"lineup": lineup, "lineup_proj": lambda: lineup(True), "coin": coin, "vampire": vampire}
for _p in PACKS:
    LAYERS["pack_" + _p.lower()] = (lambda p: (lambda: pack(p)))(_p)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--") and not a.endswith(".py")]
    names = args or ["all"]
    for n in names:
        if n == "all":
            todo = [k for k in LAYERS if k != "lineup_proj"]
        elif n == "packs":
            todo = ["pack_" + p.lower() for p in PACKS]
        elif n.startswith("vampire:"):
            _, act, fr = n.split(":")
            vampire(act, int(fr), f"vampire_{act.lower()}_{fr}")
            continue
        else:
            todo = [n]
        for t in todo:
            LAYERS[t]()


if __name__ == "__main__":
    main()
