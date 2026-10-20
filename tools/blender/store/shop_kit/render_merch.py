"""Review renders for the merchandising kit (shop_merch.py): the pass shelf props, the scenery and the
room with the scenery placed, from the shop's own cameras. Background Blender only:

  blender -b --factory-startup --python tools/blender/store/shop_kit/render_merch.py -- [all|sheets|room]

Writes docs/art/reference/store/shop_kit/merch_*.png. Touches nothing else (no FBX, no manifest, no .blend).
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_shop_kit as B  # noqa: E402
import kit_lib as KL  # noqa: E402
from kit_lib import C  # noqa: E402
import shop_merch as SM  # noqa: E402


def pad(size_x, size_y):
    felt = B.flat_mat("M_FeltReview", (0.09, 0.04, 0.12), 0.9)
    bm = KL.box(size_x, size_y, 0.2)
    me = bpy.data.meshes.new("pad")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(felt)
    o = bpy.data.objects.new("RENDERONLY_Pad", me)
    o.location = (0, 0, -0.1)
    bpy.context.scene.collection.objects.link(o)
    B.temp.append(o)


def lights(w):
    B.add_light("POINT", (-w * 0.3, -w * 0.9, w * 0.55), 520 * w, (1.0, 0.72, 0.42), 1.0)
    B.add_light("POINT", (w * 0.45, -w * 0.3, w * 0.3), 220 * w, (1.0, 0.7, 0.4), 0.8)
    B.add_light("AREA", (0, w * 0.8, w * 0.9), 380 * w, (0.55, 0.65, 1.0), (10, 10), (-55, 0, 180))
    B.add_light("SUN", (0, 0, 10), 0.6, (0.6, 0.65, 1.0), 0.0, (40, 0, 30))


def sheet(specs, name, rows, size=(1800, 1000), cam=None):
    B.clear_temp()
    B.setup_scene(size)
    span = max(sum(w for _n, w, *_r in row) for row in rows)
    pad(span * 1.4, 12 * len(rows) + 6)
    y = 0.0
    for row in rows:
        total = sum(w for _n, w, *_r in row)
        x = -total / 2
        for piece, w, *rest in row:
            scale = rest[0] if rest else 1.0
            rz = rest[1] if len(rest) > 1 else 0
            B.spawn(specs[piece], (x + w / 2, y, 0), rz, scale)
            x += w
        y += 9
    lights(span)
    cy = (len(rows) - 1) * 4.5
    B.camera("Cam_" + name, cam[0] if cam else (0, cy - span * 0.7, span * 0.3), cam[1] if cam else (0, cy, 2.0), 40, size)
    B.render_to(name, size)


def room(specs, name, v):
    B.clear_temp()
    B.setup_scene(v["size"])
    B.shop_lights(counter_focus=(B.COUNTER_AT.x, B.COUNTER_AT.y - 1.5, 8.0) if v.get("counter") else None)
    for key in ("SHOP_Room", "SHOP_Room_Shelves", "SHOP_Room_Drapes"):
        B.spawn(specs[key])
    B.spawn(specs["SHOP_Counter"], B.COUNTER_AT)
    B.spawn(specs["SHOP_Stage"], B.STAGE_AT)
    B.stand_in(B.STAGE_AT + Vector((0, 0, 1.06)))
    B.spawn(specs["SHOP_Coin_Stash"], B.COUNTER_AT + Vector((0.0, 0.5, 3.8)), 0, 0.8)
    for piece, pos, yaw, scale, _g in SM.SCENERY:
        B.spawn(specs[piece], pos, yaw, scale)
    B.camera("Cam_" + name, v["pos"], v["target"], v["fov"], v["size"])
    B.render_to(name, v["size"])


def main():
    mode = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "all"
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    imgs = []
    for name, srgb in (("CS_Kit2_Color", True), ("CS_Kit2_Roughness", False), ("CS_Kit2_Emissive", True)):
        img = bpy.data.images.load(os.path.join(C.TEX_DIR, name + ".png"))
        if not srgb:
            img.colorspace_settings.name = "Non-Color"
        imgs.append(img)
    mat = C.kit_material(*imgs)
    specs = B.build_specs()
    B.realize(specs, mat)
    for spec in specs.values():
        for o in spec["objs"]:
            o.hide_render = True
    if mode in ("all", "sheets"):
        sheet(specs, "merch_pass_night_wardrobe", [[("SHOP_Pass_Plinth", 6.4), ("SHOP_Pass_Key", 4.0), ("SHOP_Pass_Plaque", 5.4), ("SHOP_Pass_Keyring", 4.6), ("SHOP_Pass_TicketRack", 5.4)]])
        sheet(specs, "merch_pass_emote_showcase", [[("SHOP_Pass_MusicBox", 4.6), ("SHOP_Pass_Cabinet", 5.6), ("SHOP_Pass_Scrapbook", 4.6), ("SHOP_Bundle_Box", 4.4), ("SHOP_Parcel", 2.4)]])
        sheet(specs, "merch_scenery_a", [[("SHOP_Mannequin", 3.4), ("SHOP_WardrobeRack", 5.4), ("SHOP_TitleBoard", 4.6), ("SHOP_FrameWall", 5.0), ("SHOP_BannerRack", 4.4), ("SHOP_BadgeBoard", 4.6)]])
        sheet(specs, "merch_scenery_b", [[("SHOP_Register", 3.0), ("SHOP_CrateCorner", 4.4), ("SHOP_TicketRoll", 2.2), ("SHOP_CandleStand", 2.6), ("SHOP_Sign", 3.6), ("SHOP_BPBoard", 5.8), ("SHOP_EmoteStage", 6.2), ("SHOP_Shelf", 5.2)]], size=(2200, 1000))
    if mode in ("all", "room"):
        room(specs, "merch_room_landing", dict(size=(1920, 1080), pos=(-2.0, -9.0, 8.0), target=(0.5, 10.0, 4.6), fov=60))
        room(specs, "merch_room_left", dict(size=(1920, 1080), pos=(8.0, -8.0, 7.0), target=(-17.0, 7.0, 3.5), fov=62))
        room(specs, "merch_room_right", dict(size=(1920, 1080), pos=(-8.0, -8.0, 7.0), target=(17.0, 6.0, 3.5), fov=62))
        room(specs, "merch_room_stage", dict(size=(1920, 1080), pos=(-5.0, -3.0, 5.2), target=(-8.0, 6.5, 3.8), fov=44))
        room(specs, "merch_room_coins", dict(size=(1920, 1080), pos=(10.5, 3.2, 6.3), target=(10.5, 10.0, 5.0), fov=32, counter=True))
    B.clear_temp()


if __name__ == "__main__":
    if not bpy.app.background:
        raise SystemExit("render_merch.py: run in background Blender only (blender -b --factory-startup)")
    main()
