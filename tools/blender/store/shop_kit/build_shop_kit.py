"""Shop v2 PRODUCTION KIT: Blender-authored meshes for the Curiosity Shop (slices A landing, B Coins).

Background Blender only:

  blender -b --factory-startup --python tools/blender/store/shop_kit/build_shop_kit.py -- [all|nomanifest]

Design: docs/design/SHOP_PRESENTATION_V2.md (including the lead review corrections). These replace the
code-built concept props of tools/blender/store/build_shop_sheet.py with real meshes in the CROOKED &
CANDLELIT house style, on the shared Crooked Suburb pass-2 atlas (CS_KitAtlas2: already uploaded, so
nothing new to upload). Units: 1 BU = 1 stud, Z up, front = -Y; the importer maps Blender (x, y, z)
to Roblox (-x, z, y).

Writes:
  art/blender/store/shop_kit/ShopKit.blend                  (source, LFS)
  art/blender/store/shop_kit/export/<piece>.fbx             (one FBX per piece, material-free: the
                                                             import file; every sub-part is its own
                                                             mesh with its pivot at its swing point)
  assets/shop/shop_kit.json                                  (THE ASSET CONTRACT the runtime codes against)
  docs/art/reference/store/shop_kit/*.png                    (review renders)
"""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit_lib as KL  # noqa: E402
from kit_lib import C, REPO, validate_skin  # noqa: E402
import shop_packs as SPK  # noqa: E402
import shop_pieces as SP  # noqa: E402
import shop_room_kit as SR  # noqa: E402
import shop_merch as SM  # noqa: E402

BLEND = os.path.join(REPO, "art", "blender", "store", "shop_kit", "ShopKit.blend")
EXPORT_DIR = os.path.join(REPO, "art", "blender", "store", "shop_kit", "export")
RENDER_DIR = os.path.join(REPO, "docs", "art", "reference", "store", "shop_kit")
MANIFEST = os.path.join(REPO, "assets", "shop", "shop_kit.json")

# ------------------------------------------------------------------------------------------------
# Layout: where each piece stands in the room (Blender room space; the contract gives Roblox space)
# ------------------------------------------------------------------------------------------------

COUNTER_AT = Vector((10.5, 9.5, 0.0))
STAGE_AT = Vector((-8.0, 6.5, 0.0))
MINI_SCALE = 0.33
PACK_ORDER = ["POCKET", "POUCH", "STASH", "HAUL", "VAULT"]
PACK_PIECE = {"POCKET": "SHOP_Coin_Pocket", "POUCH": "SHOP_Coin_Pouch", "STASH": "SHOP_Coin_Stash", "HAUL": "SHOP_Coin_Haul", "VAULT": "SHOP_Coin_Vault"}


def rl(v):
    return list(C.roblox_local(*v))


def rv(v):
    return [round(float(c), 3) for c in C.roblox_local(*v)]


def build_specs():
    specs = {}
    for fn in (SP.coin_single, SPK.pack_pocket, SPK.pack_pouch, SPK.pack_stash, SPK.pack_haul, SPK.pack_vault, SP.counter, SP.tray, SP.tag_rail, SP.ticket, SP.wax_seal, SP.stage):
        spec = fn()
        specs[spec["name"]] = spec
    # the room: shell, shelves, drapes (+lanterns), window glass, moon, flames
    flames = []
    shell = SR.room_shell(flames)
    shelves, shelf_flames = SR.shelves()
    drapes, _ = SR.drapes()
    flames += shelf_flames
    flame_part = KL.flame_asset("SHOP_Room_Flames", flames, 700)
    specs["SHOP_Room"] = {
        "name": "SHOP_Room",
        "parts": [SP.P("SHOP_Room", shell), SP.P("SHOP_Room_Moon", SR.moon_disc()), SP.P("SHOP_Room_MoonGlass", SR.window_glass()), SP.P("SHOP_Room_Flames", flame_part)],
        "anchors": {"WindowCentre": (SR.WIN_X, SR.Y_BACK + 0.6, 8.5), "MoonLight": (SR.WIN_X, SR.Y_BACK + 3.0, 9.0)},
        "meta": {"size": [2 * SR.HALF_W, SR.H, SR.Y_BACK - SR.Y_FRONT], "note": "open front (camera side); the floor centre is the pivot"},
    }
    specs["SHOP_Room_Shelves"] = {"name": "SHOP_Room_Shelves", "parts": [SP.P("SHOP_Room_Shelves", shelves)], "anchors": {}, "meta": {"note": "crooked shelving with small props, in room space (pivot = the room's)"}}
    specs.update(SM.build_specs())
    specs["SHOP_Room_Drapes"] = {"name": "SHOP_Room_Drapes", "parts": [SP.P("SHOP_Room_Drapes", drapes)], "anchors": {"LanternLight1": (-9.5, 6.5, 10.4), "LanternLight2": (7.0, 2.0, 10.8), "LanternLight3": (15.0, 11.0, 10.3), "LanternLight4": (-17.5, 2.0, 10.6)}, "meta": {"note": "window drapes, swag and four hanging paper lanterns, in room space"}}
    return specs


# ------------------------------------------------------------------------------------------------
# Realize: finalize, validate, export
# ------------------------------------------------------------------------------------------------


def bounds_centre(obj):
    vs = [v.co for v in obj.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    return (lo + hi) / 2


def realize(specs, mat):
    report = {}
    for name, spec in specs.items():
        objs = []
        parts = []
        for p in spec["parts"]:
            a = p["asset"]
            off = Vector(p["offset"])
            if not p["local"]:
                bmesh.ops.translate(a.bm, verts=a.bm.verts, vec=-off)
            bmesh.ops.triangulate(a.bm, faces=a.bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
            obj = C.finalize(a, mat)
            obj.location = off
            entry = C.validate(obj, a, validate_skin.inward_islands)
            entry["problems"] = [x for x in entry["problems"] if not x.startswith("base at z")]
            parts.append({"name": p["name"], "obj": obj, "offset": off, "entry": entry})
            objs.append(obj)
            print(f"KIT PART {p['name']}: {entry['triangles']} tris (budget {a.budget}) {entry['problems']}")
        spec["objs"] = objs
        spec["realized"] = parts
        report[name] = parts
    return report


def export_piece(spec, mat):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    objs = spec["objs"]
    for o in objs:
        o.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(EXPORT_DIR, spec["name"] + ".fbx"), use_selection=True, object_types={"MESH"}, **C.FBX_SETTINGS)
    for o in objs:
        o.data.materials.append(mat)


# ------------------------------------------------------------------------------------------------
# Review scene
# ------------------------------------------------------------------------------------------------

EMISSIVE = {"SHOP_Room_Flames": ((1.0, 0.36, 0.06), 2.6), "SHOP_Counter_Flames": ((1.0, 0.36, 0.06), 2.6), "SHOP_Stage_Flames": ((1.0, 0.36, 0.06), 2.6), "SHOP_Room_Moon": ((0.85, 0.9, 1.0), 4.0), "SHOP_Room_MoonGlass": ((0.1, 0.16, 0.38), 2.2)}
_mats = {}
temp = []


def emission_mat(name, colour, strength):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*colour, 1)
    bsdf.inputs["Emission Color"].default_value = (*colour, 1)
    bsdf.inputs["Emission Strength"].default_value = strength
    _mats[name] = m
    return m


def flat_mat(name, colour, rough=0.6):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*colour, 1)
    bsdf.inputs["Roughness"].default_value = rough
    _mats[name] = m
    return m


def overlay_mat(kit_mat):
    """The atlas colour as pure emission (a paper overlay needs no scene light)."""
    if "overlay" in _mats:
        return _mats["overlay"]
    src = next(n for n in kit_mat.node_tree.nodes if n.type == "TEX_IMAGE")
    m = bpy.data.materials.new("M_Overlay")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = src.image
    em.inputs["Strength"].default_value = 1.25
    nt.links.new(tex.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    _mats["overlay"] = m
    return m


def spawn(spec, loc=(0, 0, 0), rot_z=0.0, scale=1.0, poses=None, overlay=None, parent=None, rot=(0, 0, 0)):
    """Place a posed copy of a piece. poses: {part name: (rx, ry, rz) degrees} for sub-parts."""
    root = bpy.data.objects.new("PLACE_" + spec["name"], None)
    bpy.context.scene.collection.objects.link(root)
    root.location = loc
    root.rotation_euler = (math.radians(rot[0]), math.radians(rot[1]), math.radians(rot_z + rot[2]))
    root.scale = (scale, scale, scale)
    if parent is not None:
        root.parent = parent
    temp.append(root)
    made = {}
    for p in spec["realized"]:
        o = p["obj"]
        d = o.copy()
        d.data = o.data
        d.hide_render = False
        d.hide_viewport = False
        bpy.context.scene.collection.objects.link(d)
        d.parent = root
        d.location = p["offset"]
        if poses and p["name"] in poses:
            d.rotation_euler = tuple(math.radians(v) for v in poses[p["name"]])
        if p["name"] in EMISSIVE:
            c, s = EMISSIVE[p["name"]]
            d.data = d.data.copy()
            d.data.materials.clear()
            d.data.materials.append(emission_mat("E_" + p["name"], c, s))
        elif overlay is not None:
            d.data = d.data.copy()
            d.data.materials.clear()
            d.data.materials.append(overlay)
        temp.append(d)
        made[p["name"]] = d
    return root, made


def clear_temp():
    while temp:
        o = temp.pop()
        try:
            bpy.data.objects.remove(o)
        except ReferenceError:
            pass


def add_light(kind, loc, energy, colour=(1.0, 0.75, 0.45), size=0.4, rot=None, shadow=False):
    data = bpy.data.lights.new("L", kind)
    data.use_shadow = shadow
    data.energy = energy
    data.color = colour
    if kind == "AREA":
        data.shape = "RECTANGLE"
        data.size, data.size_y = size if isinstance(size, tuple) else (size, size)
    elif kind in ("POINT", "SPOT"):
        data.shadow_soft_size = size
    obj = bpy.data.objects.new("L", data)
    obj.location = loc
    if rot:
        obj.rotation_euler = tuple(math.radians(v) for v in rot)
    bpy.context.scene.collection.objects.link(obj)
    temp.append(obj)
    return obj


def setup_scene(size):
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.film_transparent = False
    try:
        scene.eevee.taa_render_samples = 96
    except AttributeError:
        pass
    world = bpy.data.worlds.new("ShopNight")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.035, 0.03, 0.07, 1)
    bg.inputs["Strength"].default_value = 1.0
    scene.world = world
    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        pass


def camera(name, pos, target, fov, size):
    scene = bpy.context.scene
    data = bpy.data.cameras.new(name)
    data.sensor_fit = "VERTICAL"
    data.sensor_height = 24.0
    data.lens = 12.0 / math.tan(math.radians(fov) / 2)
    data.clip_end = 400
    data.clip_start = 0.05
    cam = bpy.data.objects.new(name, data)
    cam.location = pos
    cam.rotation_euler = (Vector(target) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    temp.append(cam)
    scene.camera = cam
    return cam


def text(body, loc, size, colour, parent, align="CENTER", rot_z=0.0):
    curve = bpy.data.curves.new("T_" + body, "FONT")
    curve.body = body
    curve.size = size
    curve.align_x = align
    curve.align_y = "CENTER"
    curve.extrude = 0.0
    obj = bpy.data.objects.new("T_" + body, curve)
    obj.location = loc
    obj.rotation_euler = (0, 0, math.radians(rot_z))
    obj.parent = parent
    curve.materials.append(emission_mat("T_" + str(colour), colour, 1.0))
    bpy.context.scene.collection.objects.link(obj)
    temp.append(obj)
    return obj


def render_to(name, size):
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = size
    os.makedirs(RENDER_DIR, exist_ok=True)
    scene.render.filepath = os.path.join(RENDER_DIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDER", name)


def shop_lights(moon=True, counter_focus=None):
    L = []
    # hanging paper lanterns
    for at in ((-9.5, 6.5, 10.4), (7.0, 2.0, 10.8), (15.0, 11.0, 10.3), (-17.5, 2.0, 10.6)):
        L.append(add_light("POINT", at, 1800, (1.0, 0.7, 0.4), 0.8))
    # candle niches
    for side in (-1, 1):
        for yc in SR.NICHES_SIDE:
            L.append(add_light("POINT", (side * (SR.HALF_W - 1.5), yc, 6.0), 380, (1.0, 0.7, 0.4), 0.4))
    # counter candles and stage candles
    L.append(add_light("POINT", (COUNTER_AT.x + 5.3, COUNTER_AT.y + 1.0, 5.0), 700, (1.0, 0.72, 0.42), 0.4))
    L.append(add_light("POINT", (STAGE_AT.x + 0.0, STAGE_AT.y - 6.5, 1.5), 500, (1.0, 0.72, 0.42), 0.4))
    if moon:
        L.append(add_light("AREA", (SR.WIN_X, SR.Y_BACK + 4.0, 8.5), 14000, (0.55, 0.65, 1.0), (7.5, 9.0), (-90, 0, 0), shadow=True))
        L.append(add_light("SUN", (0, -20, 20), 0.5, (0.6, 0.65, 1.0), 0.0, (55, 0, 20)))
    if counter_focus:
        L.append(add_light("POINT", counter_focus, 1700, (1.0, 0.78, 0.5), 0.8, shadow=True))
    return L


def stand_in(at, h=5.2):
    """A faceless stand-in so the landing view has something on the stage (render only)."""
    m = flat_mat("M_StandIn", (0.36, 0.3, 0.5), 0.7)
    parts = []

    def add(bm, loc):
        me = bpy.data.meshes.new("SI")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(m)
        o = bpy.data.objects.new("RENDERONLY_StandIn", me)
        o.location = (at[0] + loc[0], at[1] + loc[1], at[2] + loc[2])
        bpy.context.scene.collection.objects.link(o)
        for p in me.polygons:
            p.use_smooth = True
        temp.append(o)
        return o

    add(KL.blob(1.5, 2, (1.0, 0.85, 1.25), 0.03), (0, 0, 1.9))
    add(KL.blob(1.1, 2, (1.0, 0.9, 1.0), 0.03), (0, 0, 4.1))
    for sx in (-1, 1):
        add(KL.blob(0.5, 1, (0.5, 0.5, 1.4), 0.02), (sx * 1.25, 0, 4.9))
        add(KL.blob(0.55, 1, (1, 1, 1.1), 0.02), (sx * 0.7, 0, 0.5))
    return parts


def build_view(specs, kit_mat, kind, pack=None):
    """Assemble one review scene. kind: landing | coins | phone."""
    ov = overlay_mat(kit_mat)
    for key in ("SHOP_Room", "SHOP_Room_Shelves", "SHOP_Room_Drapes"):
        spawn(specs[key])
    spawn(specs["SHOP_Counter"], COUNTER_AT)
    hero_anchor = COUNTER_AT + Vector(specs["SHOP_Counter"]["anchors"]["HeroAnchor"])
    tray_anchor = COUNTER_AT + Vector(specs["SHOP_Counter"]["anchors"]["TrayAnchor"])
    if kind == "landing":
        spawn(specs["SHOP_Stage"], STAGE_AT)
        stand_in(STAGE_AT + Vector((0, 0, 1.06)))
        spawn(specs["SHOP_Coin_Pouch"], hero_anchor + Vector((-2.0, 0.2, 0)), 14, 0.9)
        spawn(specs["SHOP_Coin_Stash"], hero_anchor + Vector((3.2, 0.3, 0)), -8, 0.8)
    else:
        spawn(specs["SHOP_PackTray"], tray_anchor)
        for i, nm in enumerate(PACK_ORDER):
            slot = Vector(specs["SHOP_PackTray"]["anchors"]["Slot%d" % (i + 1)])
            lift = Vector((0, 0, 0.0))
            spawn(specs[PACK_PIECE[nm]], tray_anchor + slot + lift - Vector((0, 0, 0)), 0, MINI_SCALE)
        spawn(specs[PACK_PIECE[pack]], hero_anchor, 0, 1.0)
    return hero_anchor, tray_anchor


def overlay_for(kind, cam, fov, size, specs, kit_mat, price_text, active, phone=False):
    ov = overlay_mat(kit_mat)
    asp = size[0] / size[1]
    d = 2.0
    H = 2 * d * math.tan(math.radians(fov) / 2)
    W = H * asp
    root_cam = cam
    # tag rail (top centre; a swipe strip on phone)
    sc = (W * (0.62 if phone else 0.27)) / SP.RAIL_L
    rail_root = bpy.data.objects.new("RAIL_ROOT", None)
    bpy.context.scene.collection.objects.link(rail_root)
    rail_root.parent = root_cam
    rail_root.location = (0.0 if not phone else W * 0.0, H / 2 - 0.95 * sc * 1.2 - H * 0.03, -d)
    rail_root.rotation_euler = (math.radians(-90), 0, 0)
    temp.append(rail_root)
    leans = {t["label"]: t["leanDeg"] for t in specs["SHOP_TagRail"]["meta"]["tags"]}
    poses = {}
    for i, t in enumerate(specs["SHOP_TagRail"]["meta"]["tags"]):
        poses["SHOP_TagRail_Tag%d" % (i + 1)] = (0, 0 if t["label"] == active else leans[t["label"]], 0)
    root, made = spawn(specs["SHOP_TagRail"], (0, 0, 0), 0, sc, poses=poses, overlay=ov, parent=rail_root)
    # tag labels (ink), the active tag lifted and warmer
    for i, t in enumerate(specs["SHOP_TagRail"]["meta"]["tags"]):
        lift = 0.0
        if t["label"] == active:
            made["SHOP_TagRail_Tag%d" % (i + 1)].location.z += 0.25
        col = (0.07, 0.05, 0.1)
        # the label on the tag face; the rail frame is rotated -90 about X so +Y here is -Z of the piece
        ang = math.radians(0 if t["label"] == active else leans[t["label"]])
        tx = t["centreX"] * sc
        tz = (-0.25 - SP.TAG_H / 2) * sc
        txt = text(t["label"], (0, 0, 0), 0.27 * sc if len(t["label"]) < 9 else 0.21 * sc, col, None)
        txt.parent = rail_root
        txt.location = (tx, -0.06 * sc * 0 - 0.1 * sc, tz + (0.25 * sc if t["label"] == active else 0.0))
        txt.rotation_euler = (math.radians(90), 0, ang * 0)
        txt.location = (tx, -0.12 * sc, tz + (0.25 * sc if t["label"] == active else 0.0))
    # ticket + seal (the ONLY price in the view)
    ts = (W * (0.2 if not phone else 0.34)) / 5.6
    tk_root = bpy.data.objects.new("TICKET_ROOT", None)
    bpy.context.scene.collection.objects.link(tk_root)
    tk_root.parent = root_cam
    margin = H * 0.07
    cx = W / 2 - 5.6 * ts / 2 - margin if not phone else W * 0.2
    cy = -H / 2 + 2.1 * ts / 2 + margin
    tk_root.location = (cx, cy, -d)
    tk_root.rotation_euler = (math.radians(-90), 0, 0)
    temp.append(tk_root)
    spawn(specs["SHOP_Ticket"], (0, 0, 0), 0, ts, overlay=ov, parent=tk_root)
    spawn(specs["SHOP_WaxSeal"], (1.95 * ts, -0.12 * ts, 0), 0, ts * 0.78, overlay=emission_mat("M_SealRed", (0.2, 0.025, 0.07), 0.9), parent=tk_root)
    ink = (0.07, 0.05, 0.1)
    # price text sits on the price stub; the root is rotated, so text goes straight on the camera
    px = cx + (-1.3) * ts
    t1 = text(price_text[0], (px, cy + 0.2 * ts, -d + 0.08), 0.85 * ts, ink, root_cam)
    t2 = text(price_text[1], (px, cy - 0.58 * ts, -d + 0.08), 0.3 * ts, (0.25, 0.2, 0.3), root_cam)
    t3 = text(price_text[2], (cx + 1.95 * ts, cy, -d + 0.08), 0.44 * ts, (0.95, 0.88, 0.72), root_cam)
    return W, H


def views(specs, kit_mat):
    out = {}
    # (name, kind, pack, size, cam pos, target, fov, price text, active tag, phone)
    out["01_landing"] = dict(kind="landing", pack=None, size=(1920, 1080), pos=(-2.0, -9.0, 8.0), target=(0.5, 10.0, 4.6), fov=60, price=("600", "COINS", "BUY"), active="FEATURED", phone=False)
    out["02_coins_pocket"] = dict(kind="coins", pack="POCKET", size=(1920, 1080), pos=(10.5, 3.2, 6.3), target=(10.5, 10.0, 5.0), fov=32, price=("49", "ROBUX", "BUY"), active="COINS", phone=False)
    out["03_coins_vault"] = dict(kind="coins", pack="VAULT", size=(1920, 1080), pos=(10.5, -1.0, 7.4), target=(10.5, 10.0, 5.0), fov=48, price=("999", "ROBUX", "BUY"), active="COINS", phone=False)
    out["04_phone_coins_haul"] = dict(kind="coins", pack="HAUL", size=(2340, 1080), pos=(12.6, -1.5, 7.6), target=(12.8, 10.0, 4.0), fov=48, price=("499", "ROBUX", "BUY"), active="COINS", phone=True)
    return out


def render_views(specs, kit_mat):
    for name, v in views(specs, kit_mat).items():
        clear_temp()
        setup_scene(v["size"])
        shop_lights(counter_focus=(COUNTER_AT.x, COUNTER_AT.y - 1.5, 8.0) if v["kind"] != "landing" else None)
        hero, tray = build_view(specs, kit_mat, v["kind"], v["pack"])
        cam = camera("Cam_" + name, v["pos"], v["target"], v["fov"], v["size"])
        overlay_for(v["kind"], cam, v["fov"], v["size"], specs, kit_mat, v["price"], v["active"], v["phone"])
        if v["phone"]:
            # notch and rounded bars: a phone-framed view (render only)
            W = 2 * 2.0 * math.tan(math.radians(v["fov"]) / 2) * (v["size"][0] / v["size"][1])
            Hh = 2 * 2.0 * math.tan(math.radians(v["fov"]) / 2)
            for sx in (-1, 1):
                bar = KL.box(W * 0.03, 0.02, Hh)
                me = bpy.data.meshes.new("bar")
                bar.to_mesh(me)
                bar.free()
                me.materials.append(flat_mat("M_Black", (0.0, 0.0, 0.0), 1.0))
                o = bpy.data.objects.new("PhoneBar", me)
                o.parent = cam
                o.location = (sx * (W / 2 - W * 0.015), 0, -1.9)
                bpy.context.scene.collection.objects.link(o)
                temp.append(o)
        render_to(name, v["size"])
    clear_temp()


def render_packs(specs, kit_mat):
    """Each pack alone on a felt pad, 3/4 view; then the loose props."""
    felt = flat_mat("M_FeltReview", (0.09, 0.04, 0.12), 0.9)
    size = (1200, 900)
    for nm in PACK_ORDER:
        clear_temp()
        setup_scene(size)
        piece = PACK_PIECE[nm]
        spec = specs[piece]
        # floor
        bm = KL.box(26, 26, 0.2)
        me = bpy.data.meshes.new("pad")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(felt)
        o = bpy.data.objects.new("RENDERONLY_Pad", me)
        o.location = (0, 0, -0.1)
        bpy.context.scene.collection.objects.link(o)
        temp.append(o)
        spawn(spec, (0, 0, 0))
        big = {"POCKET": 3.0, "POUCH": 4.2, "STASH": 5.5, "HAUL": 7.5, "VAULT": 10.0}[nm]
        add_light("POINT", (-big * 0.8, -big * 1.0, big * 0.9), 250 * big, (1.0, 0.72, 0.42), 0.6)
        add_light("POINT", (big * 0.9, big * 0.2, big * 0.3), 90 * big, (1.0, 0.7, 0.4), 0.4)
        add_light("AREA", (big * 0.6, big * 1.1, big * 1.3), 160 * big, (0.55, 0.65, 1.0), (6, 6), (-55, 0, 150))
        add_light("SUN", (0, 0, 10), 0.5, (0.6, 0.65, 1.0), 0.0, (40, 0, 30))
        cam_pos = (-big * 0.55, -big * 1.35, big * 0.75)
        camera("Cam_" + nm, cam_pos, (big * 0.1, 0, big * 0.2), 38, size)
        render_to("pack_" + nm.lower(), size)
    # the loose props contact: single coin, tray, tag rail, ticket, seal, counter, stage
    clear_temp()
    size = (1600, 1200)
    setup_scene(size)
    bm = KL.box(60, 40, 0.2)
    me = bpy.data.meshes.new("pad")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(felt)
    o = bpy.data.objects.new("RENDERONLY_Pad", me)
    o.location = (0, 0, -0.1)
    bpy.context.scene.collection.objects.link(o)
    temp.append(o)
    spawn(specs["SHOP_Counter"], (-13, 12, 0), 8, 0.9)
    spawn(specs["SHOP_Stage"], (14, 12, 0), 0, 0.8)
    spawn(specs["SHOP_PackTray"], (-4, 0, 0), 0, 1.0)
    spawn(specs["SHOP_Coin_Single"], (4, -1.5, 0.35), 0, 3.0)
    spawn(specs["SHOP_Coin_Single"], (7.0, -1.0, 0.7), 0, 3.0, rot=(70, 0, 0))
    spawn(specs["SHOP_Ticket"], (13.5, -7, 2.4), 0, 1.0)
    spawn(specs["SHOP_WaxSeal"], (10.0, -7, 1.4), 0, 1.6)
    rail, _ = spawn(specs["SHOP_TagRail"], (-4, -4, 9.0), 0, 1.0)
    add_light("POINT", (-6, -22, 14), 9000, (1.0, 0.72, 0.42), 1.0)
    add_light("POINT", (16, -10, 10), 2500, (1.0, 0.75, 0.5), 1.0)
    add_light("AREA", (0, 20, 22), 6000, (0.55, 0.65, 1.0), (14, 14), (-60, 0, 180))
    add_light("SUN", (0, 0, 10), 0.6, (0.6, 0.65, 1.0), 0.0, (40, 0, 30))
    camera("Cam_props", (0, -32, 13), (0, 4, 3.8), 42, size)
    render_to("props_contact", size)
    # the room alone (wide, from the open front)
    clear_temp()
    setup_scene((1920, 1080))
    for key in ("SHOP_Room", "SHOP_Room_Shelves", "SHOP_Room_Drapes"):
        spawn(specs[key])
    spawn(specs["SHOP_Counter"], COUNTER_AT)
    spawn(specs["SHOP_Stage"], STAGE_AT)
    shop_lights()
    camera("Cam_room", (0, -3.8, 8.0), (0, 12.0, 6.5), 66, (1920, 1080))
    render_to("room_wide", (1920, 1080))
    clear_temp()


# ------------------------------------------------------------------------------------------------
# Contract
# ------------------------------------------------------------------------------------------------

ROLES = {
    "SHOP_Room": "the shop shell: floor, crooked half-timbered walls, candle niches, ceiling beams, Curl ironwork, the moon window frame and lattice, bats",
    "SHOP_Room_Shelves": "crooked wall shelving with small props (jars, bottles, books, pumpkins, houses, candles)",
    "SHOP_Room_Drapes": "plum window drapes, swag and four hanging paper lanterns",
    "SHOP_Counter": "the crooked painted counter with a plum felt top, brass border, display ledge and counter dressing",
    "SHOP_Coin_Pocket": "300 Coins: a tiny teal drawstring pouch and a handful of coins",
    "SHOP_Coin_Pouch": "650 Coins: a fat plum tied pouch with a stitched patch, coins spilling from the mouth",
    "SHOP_Coin_Stash": "1,750 Coins: a crooked iron-strapped lockbox, lid ajar, coins to the brim, padlock hanging open",
    "SHOP_Coin_Haul": "3,750 Coins: a lumpy burlap sack tied with rope and a pile and stacks at its foot",
    "SHOP_Coin_Vault": "8,000 Coins: an iron-banded chest, lid thrown open, coins overflowing onto the counter",
    "SHOP_Coin_Single": "one loose coin (the confirmation spill); the coin language of reward_coin_hero.png",
    "SHOP_PackTray": "the pack selector: a velvet tray with five wooden steps",
    "SHOP_TagRail": "a small category rail with eight hanging paper tags (corrections 1 and 2)",
    "SHOP_Ticket": "the perforated purchase ticket (price stub left, seal stub right)",
    "SHOP_WaxSeal": "the wax seal pressed with the Curl",
    "SHOP_Stage": "the monster display stage with stanchions and a velvet rope (slice C)",
}

ROLES.update(SM.ROLES)

BUDGET_TOTALS = {"visibleCoinsView": 24500, "visibleLandingView": 21000}

PLACEMENT = {
    "SHOP_Room": {"pos": [0, 0, 0]},
    "SHOP_Room_Shelves": {"pos": [0, 0, 0]},
    "SHOP_Room_Drapes": {"pos": [0, 0, 0]},
    "SHOP_Counter": {"pos": list(COUNTER_AT)},
    "SHOP_Stage": {"pos": list(STAGE_AT)},
}


def cframe_look(pos, target):
    return {"position": rv(pos), "lookAt": rv(target)}


def cameras():
    hero = COUNTER_AT + Vector((0.0, 0.5, 3.8))
    return {
        "note": "Roblox model space from the SHOP_Room pivot (floor centre; the camera side is -Z, the back wall +Z). FieldOfView is vertical degrees. These are SUGGESTED starting CFrames (position + lookAt) matching the review renders; tune in Studio.",
        "CameraMain": {
            "landing": {**cframe_look((-2.0, -9.0, 8.0), (0.5, 10.0, 4.6)), "fov": 60},
            "coinsSmall": {**cframe_look((10.5, 3.2, 6.3), (10.5, 10.0, 5.0)), "fov": 32, "for": ["POCKET", "POUCH"]},
            "coinsLarge": {**cframe_look((10.5, -1.0, 7.4), (10.5, 10.0, 5.0)), "fov": 48, "for": ["STASH", "HAUL", "VAULT"]},
            "stage": {**cframe_look((-5.0, -3.0, 5.2), (-8.0, 6.5, 3.8)), "fov": 44},
        },
        "CameraPhone": {
            "landing": {**cframe_look((-1.0, -9.0, 8.0), (1.5, 10.0, 4.6)), "fov": 60},
            "coinsSmall": {**cframe_look((11.6, 3.2, 6.3), (12.1, 10.0, 5.0)), "fov": 32, "for": ["POCKET", "POUCH"]},
            "coinsLarge": {**cframe_look((12.6, -1.5, 7.6), (12.8, 10.0, 4.0)), "fov": 48, "for": ["STASH", "HAUL", "VAULT"]},
        },
        "phoneNote": "19.5:9 landscape: the hero is shifted left of centre so the ticket owns the right and bottom; keep the vertical FOV.",
        "heroAnchorRoom": rv(hero),
    }


def merch_section(specs, pieces):
    """The merchandising contract: the pass shelf props, the bundle package and the scenery list (Roblox
    room space) that UX/ShopMerchView mirrors."""
    scenery = []
    for name, pos, yaw, scale, group in SM.SCENERY:
        scenery.append({"piece": name, "position": rv(Vector(pos)), "yawDeg": yaw, "scale": scale, "group": group, "triangles": pieces[name]["triangles"]})
    visible = sum(e["triangles"] for e in scenery)
    unique = sorted({e["piece"] for e in scenery})
    return {
        "note": "SHOP_Pass_*, SHOP_Bundle_Box, SHOP_Parcel and the scenery pieces. One mesh, many instances: scenery[] places them in Roblox room space (same pivot as SHOP_Room), yawDeg about +Y, scale uniform. Upload each FBX in art/blender/store/shop_kit/export/ (material-free, CS_KitAtlas2 on the client).",
        "passShelf": {
            "plinth": "SHOP_Pass_Plinth",
            "props": {
                "night_patron": ["SHOP_Pass_Key", "SHOP_Pass_Plaque"],
                "wardrobe_plus": ["SHOP_Pass_Keyring", "SHOP_Pass_TicketRack"],
                "emote_wheel_plus": ["SHOP_Pass_MusicBox"],
                "showcase_plus": ["SHOP_Pass_Cabinet", "SHOP_Pass_Scrapbook"],
            },
        },
        "bundlePackage": {"box": "SHOP_Bundle_Box", "lid": "SHOP_Bundle_Box_Lid", "parcel": "SHOP_Parcel"},
        "scenery": scenery,
        "sceneryTrianglesVisible": visible,
        "sceneryUniquePieces": unique,
        "sceneryBudget": 12000,
    }


def write_manifest(specs, results):
    total_tris = 0
    pieces = {}
    for name, spec in specs.items():
        parts = {}
        ptot = 0
        for p in spec["realized"]:
            e = p["entry"]
            pivot_off = p["offset"]
            parts[p["name"]] = {
                "triangles": e["triangles"],
                "budget": e["budget"],
                "sizeStuds": e["sizeStuds"],
                "originFromPivot": rv(pivot_off),
                "boundsCentreFromPartOrigin": rv(bounds_centre(p["obj"])),
                "nonManifoldEdges": e["nonManifoldEdges"],
                "exposedInwardIslands": e["exposedInwardIslands"],
                "atlas": "none (plain part, the code tints it)" if p["name"] in EMISSIVE else "CS_KitAtlas2",
                "problems": e["problems"],
            }
            ptot += e["triangles"]
        total_tris += ptot
        entry = {
            "role": ROLES.get(name, ""),
            "fbx": "art/blender/store/shop_kit/export/%s.fbx" % name,
            "triangles": ptot,
            "parts": parts,
            "anchors": {k: rv(v) for k, v in spec["anchors"].items()},
            "meta": spec["meta"],
        }
        if name in PLACEMENT:
            entry["placementInRoom"] = rv(PLACEMENT[name]["pos"])
        pieces[name] = entry
    packs = {}
    for nm in PACK_ORDER:
        packs[nm] = {"piece": PACK_PIECE[nm], "coins": specs[PACK_PIECE[nm]]["meta"]["coins"], "triangles": pieces[PACK_PIECE[nm]]["triangles"]}
    t = {k: pieces[k]["triangles"] for k in pieces}
    shell = sum(t[k] for k in ("SHOP_Room", "SHOP_Room_Shelves", "SHOP_Room_Drapes"))
    coins_view = shell + t["SHOP_Counter"] + t["SHOP_PackTray"] + sum(t[PACK_PIECE[n]] for n in PACK_ORDER) + t["SHOP_TagRail"] + t["SHOP_Ticket"] + t["SHOP_WaxSeal"]
    coins_view_hero = coins_view + max(t[PACK_PIECE[n]] for n in PACK_ORDER)
    landing = shell + t["SHOP_Counter"] + t["SHOP_Stage"] + t["SHOP_Coin_Pouch"] + t["SHOP_TagRail"] + t["SHOP_Ticket"] + t["SHOP_WaxSeal"]
    problems = [f"{p}: {x}" for n, s in specs.items() for p in [n] for q in s["realized"] for x in q["entry"]["problems"]]
    data = {
        "asset": "SHOP_Kit",
        "version": 1,
        "role": "Shop V2 production kit: the Curiosity Shop room, counter, five Coin pack props, coin, tray, tag rail, ticket, seal and stage (slices A landing, B Coins), plus the merchandising pieces (Game Pass shelf props, bundle package, room scenery)",
        "design": "docs/design/SHOP_PRESENTATION_V2.md (with the Lead review corrections)",
        "builder": "tools/blender/store/shop_kit/build_shop_kit.py",
        "source": "art/blender/store/shop_kit/ShopKit.blend",
        "uploaded": False,
        "meshIds": None,
        "material": "M_CS_Kit2: the imported CS_KitAtlas2 SurfaceAppearance (EmissiveTint 255/136/36) on every part except the plain parts (Room_Flames, Counter_Flames, Stage_Flames, Room_Moon, Room_MoonGlass), which stay material-free and are tinted/Neon by the code. Nothing new to upload but the meshes.",
        "axes": "Roblox model space from each piece's pivot: X, Y up, Z; the front (the camera side) is -Z. Import each FBX with 'Set Pivot to Scene Origin' and keep every MeshPart name; each sub-part's mesh origin is its swing pivot (originFromPivot). Blender (x, y, z) maps to Roblox (-x, z, y).",
        "roomSpace": "SHOP_Room, _Shelves and _Drapes share one pivot: the floor centre of the room. Everything else is placed by placementInRoom / anchors. The room is open at the front (camera side).",
        "conventions": {
            "packPivot": "the middle of the pack's footprint on the counter top (the base); put it at SHOP_Counter.HeroAnchor",
            "_Lid": "the animatable top: the hinged lid (Stash, Vault: modelled OPEN, rotate about local X by +meta.lidClosedDeg to close) or the gathered bag mouth with its tie and tails (Pocket, Pouch, Haul: pivot at the neck)",
            "_Spill": "the loose coins, stacks and heap that jump/settle in the confirmation beat; pivot is the pack pivot",
            "miniScale": "pack models scaled uniformly by %.2f stand on the tray Slot anchors (the tray steps raise for the selected slot)" % MINI_SCALE,
            "noStarDecals": "no sparkle-star decals anywhere in the kit; glow comes from lights and the atlas candle emissive",
        },
        "packs": packs,
        "cameras": cameras(),
        "layoutInRoom": {
            "SHOP_Counter": rv(COUNTER_AT),
            "SHOP_Stage": rv(STAGE_AT),
            "SHOP_PackTray": rv(COUNTER_AT + Vector(specs["SHOP_Counter"]["anchors"]["TrayAnchor"])),
            "heroPack": rv(COUNTER_AT + Vector(specs["SHOP_Counter"]["anchors"]["HeroAnchor"])),
            "TagRail": "screen-attached: parent to the camera rig (suggested width 30-36% of the frame; a swipe strip on phone)",
            "Ticket": "screen-attached over the lower right (centred on phone); SHOP_WaxSeal sits on its seal stub (anchor SealStub)",
        },
        "pieces": pieces,
        "merch": merch_section(specs, pieces),
        "triangleSummary": {
            "kitTotalAllPieces": total_tris,
            "roomSet": shell,
            "coinsViewVisible": coins_view,
            "coinsViewVisibleWithSeparateHero": coins_view_hero,
            "landingViewVisible": landing,
            "note": "Coins view = room set + counter + tray + the five packs as minis + tag rail + ticket + seal; the separate hero adds one more pack (worst case the Vault). Proposed budgets: room set <= 25k (design doc), hero pack <= 3k, whole Coins view <= 32k.",
        },
        "problems": problems,
        "result": "PASS" if not problems else "FAIL",
    }
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, indent=2)
        fh.write("\n")
    return data


def main():
    if not bpy.app.background:
        raise SystemExit("build_shop_kit.py: run in background Blender only (blender -b --factory-startup)")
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
    specs = build_specs()
    realize(specs, mat)
    data = None
    for spec in specs.values():
        export_piece(spec, mat)
    data = write_manifest(specs, None)
    print("KIT TOTAL", data["triangleSummary"], data["result"], data["problems"])
    if mode != "norender":
        for spec in specs.values():
            for o in spec["objs"]:
                o.hide_render = True
        render_views(specs, mat)
        render_packs(specs, mat)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name.startswith(("PLACE_", "RENDERONLY")):
            bpy.data.objects.remove(o)
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("KIT DONE", data["result"])


if __name__ == "__main__":
    main()
