"""The Curiosity Shop v2 PLAYER-FACING design sheet (docs/design/SHOP_PRESENTATION_V2.md).

Design and mock renders only; there is NO runtime code. One crooked shop interior (counter, shelves,
candles, paper tags, a monster stage, a wardrobe, a wardrobe-trunk crate, five distinct Coin-pack
props) is built in background Blender and rendered as seven compositions (eight frames: the Coins
category is shown with POCKET and with VAULT selected):

  landing | coins_pocket | coins_vault | monster | skin | animation | crate | phone

Run in a separate background Blender only (never the interactive one, never the Blender MCP):

  blender -b --factory-startup --python tools/blender/store/build_shop_sheet.py -- <shot|all|sheet> [--preview]

  shots go to docs/art/reference/store/shop_v2/Shop_<n>_<name>.png; `sheet` composes the contact
  sheet docs/art/reference/store/Shop_DesignSheet_v2.png from them. --preview renders at half size
  and low samples into the scratch name Shop_<n>_<name>_preview.png.

Real assets (appended read-only, nothing saved back): the Vampire and Werewolf default skins with
their baked textures and real animation clips (art/blender/monsters/<m>/default/), the Candle Moon
shrine (art/blender/mastery/MasteryShrine.blend), the house lettering engine (tools/ui-art) cut by
make_shop_lettering.mjs, and the real coin art language (assets/ui/rewards/reward_coin_hero.png).
Everything else here is a CONCEPT model built from code (shop_props.py, shop_room.py): the final
hero props are Blender-authored meshes (art bible section 17). The "concept skin" is a recolour of
the real Werewolf mesh, clearly labelled; no alternate skin exists yet.

Nothing here uploads, publishes or saves a .blend.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "marketing"))

if not bpy.app.background:
    raise SystemExit("build_shop_sheet.py: run in background Blender only (blender -b --factory-startup)")

import build_launch_art as LA  # noqa: E402  (the real-asset appenders, camera, light, post)
import shop_props as S  # noqa: E402
import shop_room as R  # noqa: E402
import shop_fx as FX  # noqa: E402
from shop_props import B, K, box, cyl, curl, empty, mat  # noqa: E402

PREVIEW = LA.PREVIEW
OUT_DIR = os.path.join(REPO, "docs", "art", "reference", "store", "shop_v2")
SHEET = os.path.join(REPO, "docs", "art", "reference", "store", "Shop_DesignSheet_v2.png")

CANDLE = (1.0, 0.72, 0.38)
MOON = (0.55, 0.68, 1.0)
TEAL = (0.2, 0.7, 0.75)

SHOTS = [
    ("1", "landing", 1920, 1080), ("2", "coins_pocket", 1920, 1080), ("3", "coins_vault", 1920, 1080),
    ("4", "monster", 1920, 1080), ("5", "skin", 1920, 1080), ("6", "animation", 1920, 1080),
    ("7", "crate", 1920, 1080), ("8", "phone", 2340, 1080),
]

# Where things stand in the one shop (x runs along the shop, the camera looks toward +Y).
STAGE = Vector((-5.2, 1.3, 0.0))
COUNTER = Vector((2.6, 0.6, 0.0))
WARDROBE = Vector((10.2, 3.4, 0.0))
TRUNK = Vector((15.2, 1.6, 0.0))
PAD_TOP = 1.05 + 0.03


# ------------------------------------------------------------------------------------------------
# The paper layer: physical paper, wood and wax kept at a fixed place in the camera's frame
# ------------------------------------------------------------------------------------------------


REF_H = 2.45  # the frame height (m) every anchored paper piece is designed for


class Frame:
    """The paper layer: physical paper, wood and wax fixed in the camera's frame (the rail, the slip,
    the ticket, the pack tray). Pieces are designed once for a REF_H-tall frame and scaled so they
    keep the same share of the screen at any camera, lens and aspect."""

    def __init__(self, cam, w, h):
        self.cam = cam
        self.w, self.h = w, h
        self.tan_h = 18.0 / cam.data.lens
        self.tan_v = self.tan_h * h / w
        self.ref_w = REF_H * w / h

    def anchor(self, u, v, d=2.8, name="Anchor", roll=0.0):
        sc = (2 * d * self.tan_v) / REF_H
        x = (u + 2 * self.cam.data.shift_x) * d * self.tan_h
        return empty(name, self.cam, (x, v * d * self.tan_v, -d), (-90, 0, roll), sc)


def hung_slip(parent, w, h, rot=0.0, name="Slip", paper="paper", emit=1.15):
    """A paper slip hung from a brass hanger bar by two cords (every info slip in the shop)."""
    tag = S.paper_tag(name, parent, w, h, (0, 0, 0), rot, paper=paper, eyelet=False, emit=emit)
    bar_z = h / 2 + 0.2
    bar = B().add(box(w * 0.9, 0.03, 0.03, 0.008), 0, (0, 0, bar_z))
    for sx in (-1, 1):
        bar.add(curl(0.07, 0.045, 0.012, 1.0, 4), 0, (sx * w * 0.45, 0, bar_z), (0, 0, 0 if sx > 0 else 180))
        pts = [Vector((sx * w * 0.36, -0.01, h / 2 - 0.02)), Vector((sx * w * 0.4, -0.01, h / 2 + 0.1)), Vector((sx * w * 0.38, -0.01, bar_z))]
        bar.add(S.tube(pts, 0.007, 4), 1)
    bar.build(name + "_Hanger", [R.brass(), mat("String", "paperLine", rough=1, grad=None, mottle=0)], parent=tag)
    return tag


def world_hung(parent, loc, w, h, rot, cord, paper="paper", name="Plate"):
    """A paper plate hung in the room from two cords up to the rafters."""
    tag = S.paper_tag(name, parent, w, h, loc, rot, paper=paper, eyelet=False, emit=1.15)
    for sx in (-1, 1):
        pts = [Vector((sx * w * 0.38, -0.012, h / 2)), Vector((sx * w * 0.2, -0.012, h / 2 + cord * 0.5)), Vector((0, -0.012, h / 2 + cord))]
        B().add(S.tube(pts, 0.012, 4), 0).build(name + "_Cord", [mat("String", "paperLine", rough=1, grad=None, mottle=0)],
                                                  parent=tag, shadow=False)
    return tag


def coin_row(parent, z, w, coins_png, scale, tint="ink", x0=0.0):
    """[coin] 1,750 COINS: a real coin model, the amount and the word, centred on the slip."""
    S.coin(parent, (x0 - w * 0.34, -0.03, z), (90, 0, 0), scale)
    S.lettering(parent, coins_png, w * 0.42, (x0 + w * 0.0, -0.012, z), tint=tint)
    S.lettering(parent, "word_coins", w * 0.3, (x0 + w * 0.0, -0.012, z - w * 0.2), tint="inkMuted")


def ticket(parent, loc, w=1.3, h=0.56, rot=0.0, label="word_buy", robux_png=None, coins_png=None, name="Ticket"):
    """The purchase action: a perforated paper ticket. Left stub: the price (the Robux mark, the
    number and the word ROBUX, or the Coin amount). Right stub: a wax stamp with the verb."""
    root = empty(name, parent, loc, (0, 0, rot))
    pts = []
    r = h * 0.12
    steps = 8
    pts.append((-w / 2, -h / 2))
    pts.append((w / 2, -h / 2))
    for i in range(steps + 1):  # right notch (inward)
        a = -math.pi / 2 + math.pi * i / steps
        pts.append((w / 2 - r * math.cos(a), r * 1.6 * math.sin(a)))
    pts.append((w / 2, h / 2))
    pts.append((-w / 2, h / 2))
    for i in range(steps + 1):  # left notch
        a = math.pi / 2 - math.pi * i / steps
        pts.append((-w / 2 + r * math.cos(a), r * 1.6 * math.sin(a)))
    plate = S.poly_extrude([(x, z) for x, z in pts], 0.016)
    mats = [mat("TicketPaper", "paper", rough=0.9, grad=(0.82, 1.0), mottle=0.03, emit=1.15, unlit=True)]
    B().add(plate, 0).build(name + "_Paper", mats, parent=root)
    tear = w * 0.2
    dash = B()
    n = 9
    for i in range(n):
        dash.add(box(0.012, 0.004, h * 0.07, 0.0), 0, (tear, -0.012, -h * 0.4 + (h * 0.8) * i / (n - 1)))
    dash.build(name + "_Perf", [mat("TicketInk", "inkMuted", rough=0.9, grad=None, mottle=0)], parent=root, shadow=False)
    if robux_png:
        S.robux_mark(root, h * 0.42, (-w * 0.39, -0.02, h * 0.1))
        S.lettering(root, robux_png, w * 0.3 if len(robux_png) < 9 else w * 0.34, (-w * 0.1, -0.012, h * 0.1), tint="ink")
        S.lettering(root, "word_robux", w * 0.3, (-w * 0.15, -0.012, -h * 0.28), tint="inkMuted")
    elif coins_png:
        S.coin(root, (-w * 0.39, -0.03, h * 0.1), (90, 0, 0), h * 2.3)
        S.lettering(root, coins_png, w * 0.3, (-w * 0.1, -0.012, h * 0.1), tint="ink")
        S.lettering(root, "word_coins", w * 0.26, (-w * 0.15, -0.012, -h * 0.28), tint="inkMuted")
    stamp = empty(name + "_Stamp", root, (w * 0.34, -0.03, 0.0), (0, 0, -7))
    disc = B().add(S.K.blob(h * 0.4, 2, (1.0, 0.18, 1.0), 0.05, seed=2), 0)
    disc.add(S.PC.torus(h * 0.37, 0.012, 22, 5), 1, (0, 0, 0), (90, 0, 0))
    disc.build(name + "_Wax", [mat("WaxSealBig", "waxSeal", rough=0.4, grad=(0.7, 1.15), mottle=0.04, emit=0.45, emit_key="waxSeal"),
                               mat("WaxRim", "plumDeep", rough=0.4, grad=None, mottle=0)], parent=stamp,
               loc=(0, -0.01, 0), smooth=True)
    S.lettering(stamp, label, h * 0.62, (0, -h * 0.1, 0), tint="paper")
    return root


def rail(fr, active, frac=0.88, v=0.9, th=0.082, d=2.8):
    """The category rail, anchored near the top: `frac` of the frame wide, tags `th` of its height."""
    return R.category_rail(fr.anchor(0.0, v, d, "RailAnchor"), (0, 0, 0), active, width=fr.ref_w * frac, tag_h=REF_H * th)


def pack_selector(fr, u, v, selected, width=2.1, d=2.8):
    """The five packs at one uniform scale on a velvet tray, the chosen one lifted on a wooden step
    ringed in candle light: quantity reads from the objects, not from numbers."""
    root = fr.anchor(u, v, d, "PackTray")
    wood = mat("TrayWood", "woodDark", rough=0.65, grad=(0.5, 1.1), mottle=0.05, emit=0.3, emit_key="woodWarm")
    velvet = mat("TrayVelvet", "plumHaze", rough=0.95, grad=(0.5, 0.9), mottle=0.06, sheen=0.1, emit=0.25, emit_key="velvet")
    tb = B().add(K.deform(box(width, 0.2, 0.1, 0.03), lean=(0, 0)), 0, (0, 0.0, 0.0))
    tb.add(box(width - 0.12, 0.17, 0.03, 0.01), 1, (0, 0, 0.06))
    tb.build("TrayBody", [wood, velvet], parent=root, loc=(0, 0, -0.05))
    stage = empty("TrayObjects", root, (0, 0.0, 0.0))
    keys = list(S.PACKS.keys())
    slot = width / len(keys)
    for i, k in enumerate(keys):
        x = -width / 2 + slot * (i + 0.5)
        sel = (k == selected)
        base = empty("Mini_" + k, stage, (x, 0.0, 0.0))
        if sel:
            step = B().add(cyl(slot * 0.5, 0.05, 20), 0, (0, 0, 0.025))
            step.add(S.PC.torus(slot * 0.47, 0.012, 24, 5), 1, (0, 0, 0.055))
            step.build("Step_" + k, [wood, mat("Ring", "candle", rough=0.4, grad=None, mottle=0, emit=3.0)], parent=base)
        lift = 0.05 if sel else 0.0
        pr = empty("MiniPack_" + k, base, (0, 0, lift + 0.01), (0, 0, 0), 0.19 * (1.22 if sel else 1.0))
        S.PACKS[k]["fn"](pr)
    return root


def pack_slip(fr, key, u, v, w=1.12, h=1.34, d=2.8):
    """The chosen pack's hanging slip: PACK NAME, the Coin amount and the word COINS."""
    p = S.PACKS[key]
    sign = hung_slip(fr.anchor(u, v, d, "SlipAnchor"), w, h, -2.0, "Slip_" + key)
    S.lettering(sign, p["name_png"], w * 0.82, (0, -0.012, h * 0.27), tint="ink")
    B().add(box(w * 0.7, 0.004, 0.012, 0), 0).build("Rule", [mat("InkRule", "inkMuted", rough=0.9, grad=None, mottle=0)], parent=sign,
                                                      loc=(0, -0.012, h * 0.07), rot=(0, 0.5, 0), shadow=False)
    coin_row(sign, -h * 0.1, w, p["coins_png"], 1.45, x0=w * 0.07)
    return sign


# ------------------------------------------------------------------------------------------------
# Monsters: real models, real poses; ghosts for the animation cue; the concept skin recolour
# ------------------------------------------------------------------------------------------------


def monster(key, action, frame, loc, height, rz=0.0, name=None):
    """A real default skin, posed on a frame of its real clip, scaled to `height` (shop metres)."""
    rig, objs = LA.monster(key, action, frame, loc=loc, rz=rz, scale=1.0)
    def zbounds():
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        zs = []
        for o in objs.values():
            if o.type != "MESH":
                continue
            eo = o.evaluated_get(dg)
            zs += [(eo.matrix_world @ Vector(c)).z for c in eo.bound_box]
        return min(zs), max(zs)

    lo, hi = zbounds()
    s = height / max(hi - lo, 1e-4)
    rig.scale = (s, s, s)
    # drop the lowest point on the stage
    lo2, _ = zbounds()
    rig.location = Vector(loc) + Vector((0, 0, -(lo2 - loc[2])))
    bpy.context.view_layer.update()
    return rig, objs


def recolour(objs, hue=0.58, sat=0.5, val=1.2):
    """The concept skin: a hue-shifted copy of the real Werewolf colour map (labelled in the render)."""
    for o in objs.values():
        if o.type != "MESH" or not o.data.materials:
            continue
        for i, m in enumerate(o.data.materials):
            if m is None or "Eyes" in m.name:
                continue
            m2 = m.copy()
            m2.name = m.name + "_concept"
            nt = m2.node_tree
            for node in list(nt.nodes):
                if node.type == "TEX_IMAGE" and node.image and "Color" in node.image.name:
                    hs = nt.nodes.new("ShaderNodeHueSaturation")
                    hs.inputs["Hue"].default_value = hue
                    hs.inputs["Saturation"].default_value = sat
                    hs.inputs["Value"].default_value = val
                    links = [lk for lk in nt.links if lk.from_node == node and lk.from_socket.name == "Color"]
                    for lk in links:
                        target = lk.to_socket
                        nt.links.remove(lk)
                        nt.links.new(hs.outputs["Color"], target)
                    nt.links.new(node.outputs["Color"], hs.inputs["Color"])
            o.data.materials[i] = m2


def ghostify(objs, rgb=(0.35, 0.85, 0.95), strength=1.4, alpha=0.2, name="Echo"):
    m = bpy.data.materials.new("M_" + name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*LA.lin(rgb), 1)
    bsdf.inputs["Alpha"].default_value = alpha
    bsdf.inputs["Roughness"].default_value = 0.6
    bsdf.inputs["Emission Color"].default_value = (*LA.lin(rgb), 1)
    bsdf.inputs["Emission Strength"].default_value = strength
    m.surface_render_method = "BLENDED"
    for o in objs.values():
        if o.type == "MESH":
            o.data = o.data.copy()
            o.data.materials.clear()
            o.data.materials.append(m)
            o.visible_shadow = False


# ------------------------------------------------------------------------------------------------
# The shop
# ------------------------------------------------------------------------------------------------


def shop_shell(x0=-10.5, x1=18.5):
    R.floor(x0, x1)
    R.wall(x0, x1)
    R.rafters(x0, x1)
    R.moon_window(None, (STAGE.x, R.WALL_Y - 0.2, 0.55), 3.4, 4.6)
    # velvet drapes pulled back at the window, and a second pair by the wardrobe
    for dx, flip in ((-2.7, -1), (2.7, 1)):
        R.S.drape(None, (STAGE.x + dx, R.WALL_Y - 0.5, 5.15), 2.6, 4.7, folds=6, seed=dx, key="velvet", name="Drape", flip=flip)
    rod = B().add(cyl(0.05, 9.0, 10), 0, (0, 0, 0), (0, 90, 0))
    rod.add(K.sphere(0.12, 8, 6), 0, (4.6, 0, 0))
    rod.add(K.sphere(0.12, 8, 6), 0, (-4.6, 0, 0))
    rod.build("DrapeRod", [R.brass()], loc=(STAGE.x, R.WALL_Y - 0.5, 5.2))
    # counter, display pad, bell, ledger, receipt spike, candles
    R.counter(None, COUNTER)
    R.counter_pad(None, (COUNTER.x, COUNTER.y - 0.05, 1.05))
    R.bell(None, (COUNTER.x + 1.9, COUNTER.y - 0.3, 1.05), 1.0)
    R.ledger(None, (COUNTER.x - 2.7, COUNTER.y - 0.1, 1.05), 16)
    R.spike(None, (COUNTER.x - 2.0, COUNTER.y + 0.3, 1.05))
    # shelves on the back wall behind the counter and by the trunk
    for i, (x, z, ln) in enumerate(((0.3, 2.25, 3.3), (4.6, 2.5, 3.6), (1.6, 3.55, 2.6), (5.2, 3.9, 2.2))):
        R.shelf(None, (x + 0.8, R.WALL_Y - 0.45, z), ln, seed=i + 2, name="Shelf%d" % i)
    R.shelf(None, (-9.0, R.WALL_Y - 0.45, 2.1), 2.2, seed=21, name="ShelfFar")
    R.shelf(None, (13.2, R.WALL_Y - 0.45, 2.3), 3.0, seed=23, name="ShelfTrunk")
    R.shelf(None, (16.5, R.WALL_Y - 0.45, 3.0), 2.6, seed=24, name="ShelfTrunk2")
    # lanterns and a chandelier
    for x, z, dr in ((-1.0, 5.2, 1.0), (6.4, 5.2, 0.8), (-8.4, 5.2, 1.2), (12.0, 5.2, 1.0), (17.0, 5.2, 0.9)):
        R.lantern(None, (x, 1.4, z), 1.0, dr, name="Lantern")
    R.chandelier(None, (COUNTER.x, COUNTER.y, 4.35), 0.7)
    FX.bats(None, ((STAGE.x - 0.9, R.WALL_Y - 0.55, 4.5, 0.55, 12), (STAGE.x + 1.25, R.WALL_Y - 0.55, 3.9, 0.4, -18), (STAGE.x + 0.4, R.WALL_Y - 0.55, 5.0, 0.3, 8)))
    FX.dust((STAGE.x, STAGE.y - 2.0, 2.6), (3.2, 3.0, 2.2), 90, 1)
    FX.dust((COUNTER.x, COUNTER.y - 1.0, 2.4), (3.6, 2.4, 1.6), 60, 2)
    FX.dust((TRUNK.x, TRUNK.y - 1.0, 2.2), (2.6, 2.4, 1.6), 50, 3)
    # the stage with its rope, candles at its foot
    R.stage(None, STAGE)
    for k, ang in enumerate((200, 330)):
        a = math.radians(ang)
        S.candle_holder(None, (STAGE.x + math.cos(a) * 3.0, STAGE.y - 1.4 + math.sin(a) * 0.4, 0.0), n=3, seed=k + 4, name="FloorCandles")
    # the wardrobe, with two plinths in front
    R.wardrobe(None, WARDROBE, 3.2, 1.2, 4.3, open_left=64, open_right=18)
    R.plinth(None, (WARDROBE.x - 2.15, WARDROBE.y - 2.3, 0.0), 1.15, "PlinthCurrent")
    R.plinth(None, (WARDROBE.x + 2.15, WARDROBE.y - 2.3, 0.0), 1.15, "PlinthPreview")
    # the trunk and the owned-monsters shelf
    R.trunk(None, TRUNK)
    S.candle_holder(None, (TRUNK.x - 1.8, TRUNK.y - 0.2, 0.0), n=3, seed=9, name="TrunkCandles")
    S.candle_holder(None, (TRUNK.x + 1.8, TRUNK.y - 0.4, 0.0), n=2, seed=10, name="TrunkCandles2")


def pack_on_counter(key, scale=1.0, yaw=0.0):
    p = S.PACKS[key]
    root = empty("HERO_" + key, None, (COUNTER.x, COUNTER.y - 0.1, PAD_TOP), (0, 0, yaw), scale)
    p["fn"](root)
    return root


# ------------------------------------------------------------------------------------------------
# Render setup, lights, post
# ------------------------------------------------------------------------------------------------


def setup(w, h, strength=0.16, haze=0.006):
    LA.reset(w, h, samples=96)
    LA.world(top=(0.04, 0.03, 0.08), horizon=(0.16, 0.09, 0.22), glow=(0.08, 0.2, 0.26), strength=strength, haze=haze,
             haze_color=(0.62, 0.55, 0.85))
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.eevee.use_volumetric_shadows = True


def shop_lights(focus, spot_target, moon_to=None, spot_energy=2600, extra=(), cone=30):
    """The shop's light: a cool moon key through the window, warm candle pools, a stage spot."""
    LA.light("AREA", (STAGE.x + 0.4, R.WALL_Y - 0.9, 3.6), 900, MOON, target=(STAGE.x, STAGE.y - 2.5, 1.6), size=3.6, name="MoonKey")
    # moon shafts: a wide cone from the window into the haze
    LA.light("SPOT", (STAGE.x + 0.3, R.WALL_Y - 0.5, 3.3), 7000, (0.62, 0.74, 1.0), target=(STAGE.x + 2.0, STAGE.y - 4.5, 0.3), size=0.5, spot=62, name="MoonShaft")
    LA.light("SPOT", (spot_target[0] - 1.8, spot_target[1] - 6.0, 6.6), spot_energy, (1.0, 0.84, 0.62), target=spot_target, size=0.5, spot=cone, name="StageSpot")
    LA.light("AREA", (spot_target[0] - 4.0, spot_target[1] - 4.0, spot_target[2] + 2.6), spot_energy * 0.2, (1.0, 0.82, 0.62), target=spot_target, size=3.5, name="HeroKick")
    LA.light("AREA", (COUNTER.x, COUNTER.y - 4.5, 5.2), 140, (1.0, 0.8, 0.55), target=(COUNTER.x, COUNTER.y, 1.2), size=6, name="CounterFill")
    LA.light("POINT", (COUNTER.x, COUNTER.y, 4.0), 320, CANDLE, size=0.4, name="ChandelierLight")
    LA.light("POINT", (COUNTER.x - 2.0, COUNTER.y - 0.5, 1.9), 120, CANDLE, size=0.25, name="CounterCandle")
    LA.light("AREA", (focus[0] - 6, focus[1] - 6, 6), 110, (0.5, 0.65, 1.0), target=focus, size=6, name="CoolFill")
    for e in extra:
        e()


def render_and_post(name, num, bloom=0.55, vignette=0.5, threshold=0.66, warm=0.03, grade=0.0):
    os.makedirs(OUT_DIR, exist_ok=True)
    scene = bpy.context.scene
    LA.RAW = os.path.join(OUT_DIR, "_raw")
    raw = LA.render("Shop_%s_%s" % (num, name))
    out = os.path.join(OUT_DIR, "Shop_%s_%s%s.png" % (num, name, "_preview" if PREVIEW else ""))
    LA.post(raw, out, bloom=bloom, threshold=threshold, vignette=vignette, warm=warm, lift=grade)
    print("SHOP SHOT", out)


# ------------------------------------------------------------------------------------------------
# The shots
# ------------------------------------------------------------------------------------------------


def shot_camera(pos, target, lens, shift=0.0, fstop=9.0):
    return LA.camera(pos, target, lens=lens, shift=(shift, 0), dof=(None, fstop))


def monster_slip(fr, u, v, w=1.3, h=1.5, ability=True, stamp="stamp_locked", name="InfoSlip", stamp_at=(0.22, 0.47, 12.0)):
    """VAMPIRE, its title, the ability, the price and the ownership stamp on one paper slip."""
    sign = hung_slip(fr.anchor(u, v, 2.8, name + "Anchor"), w, h, -2.0, name)
    S.lettering(sign, "word_vampire", w * 0.86, (0, -0.012, h * 0.34), tint="ink")
    S.lettering(sign, "word_title_flicker", w * 0.84, (0, -0.012, h * 0.2), tint="inkMuted")
    B().add(box(w * 0.74, 0.004, 0.012, 0), 0).build("Rule", [mat("InkRule", "inkMuted", rough=0.9, grad=None, mottle=0)], parent=sign,
                                                       loc=(0, -0.012, h * 0.12), rot=(0, 0.5, 0), shadow=False)
    if ability:
        S.lettering(sign, "word_bat_burst", w * 0.5, (-w * 0.2, -0.012, h * 0.03), tint="waxSeal")
        S.body_text(sign, "A short, sharp zig-zag hop,\nthen a bow. Flicker out of\ndanger and back again.", 0.072,
                    (-w * 0.43, -0.012, -h * 0.09), "ink", "LEFT")
    coin_row(sign, -h * 0.29, w, "num_600", 1.45, x0=w * 0.07)
    if stamp:
        S.ui_letter(sign, stamp, w * 0.5, (w * stamp_at[0], -0.02, h * stamp_at[1]), stamp_at[2], tint="waxSeal")
    return sign


def shot_landing():
    W, H = 1920, 1080
    setup(W, H)
    shop_shell()
    monster("vampire", "Select", 90, (STAGE.x, STAGE.y, 0.39), 3.3, rz=24.0)
    cam = shot_camera((-1.0, -7.6, 2.45), (-3.0, 1.4, 2.25), 28, shift=0.08)
    fr = Frame(cam, W, H)
    # foreground props for depth: a pouch on the counter edge, big candles near the lens
    pk = empty("FG_Pouch", None, (COUNTER.x - 2.2, COUNTER.y - 0.35, 1.05), (0, 0, 15), 1.0)
    S.PACKS["POUCH"]["fn"](pk)
    sign = monster_slip(fr, 0.68, -0.1, 1.0, 1.2, ability=False, stamp="stamp_new", name="FeaturedSlip", stamp_at=(-0.3, 0.5, -9.0))
    rail(fr, "FEATURED")
    shop_lights((STAGE.x, STAGE.y, 2), (STAGE.x, STAGE.y, 1.8), spot_energy=3000)
    render_and_post("landing", "1")


def _coins_scene(key, W, H, cam_pos, cam_target, lens, hero_scale, num, name, shift=0.14):
    setup(W, H)
    shop_shell()
    pack_on_counter(key, hero_scale)
    cam = shot_camera(cam_pos, cam_target, lens, shift=shift)
    fr = Frame(cam, W, H)
    p = S.PACKS[key]
    rail(fr, "COINS")
    pack_slip(fr, key, 0.68, 0.1, w=1.0, h=1.2)
    pack_selector(fr, -0.33, -0.8, key, width=2.1)
    LA.light("AREA", (COUNTER.x - 1.5, R.WALL_Y - 1.2, 3.2), 520, (0.35, 0.8, 0.85), target=(COUNTER.x, COUNTER.y - 0.5, 1.4), size=2.5, name="TealBack")
    FX.sparkles((COUNTER.x, COUNTER.y - 0.7, PAD_TOP + 0.9 * hero_scale), (0.9 * hero_scale, 0.4, 0.8 * hero_scale), 10, seed=5, size=(0.025, 0.08))
    ticket(fr.anchor(0.64, -0.74, 2.7, "TicketAnchor", roll=-2.0), (0, 0, 0), 1.1, 0.48, 0, "word_buy", robux_png=p["robux_png"])
    shop_lights((COUNTER.x, COUNTER.y, 1.5), (COUNTER.x, COUNTER.y - 0.2, 1.1), spot_energy=1800)
    LA.light("POINT", (COUNTER.x, COUNTER.y - 0.6, PAD_TOP + 1.2 * hero_scale), 160 + 90 * hero_scale, (1.0, 0.72, 0.36), size=0.6, name="HeroGlow")
    render_and_post(name, num, bloom=0.55)


def shot_coins_pocket():
    _coins_scene("POCKET", 1920, 1080, (COUNTER.x + 0.2, -3.2, 1.95), (COUNTER.x + 0.15, 0.4, 1.3), 38, 1.45, "2", "coins_pocket", shift=0.13)


def shot_coins_vault():
    _coins_scene("VAULT", 1920, 1080, (COUNTER.x + 0.1, -6.4, 2.6), (COUNTER.x, 0.6, 1.75), 32, 1.0, "3", "coins_vault", shift=0.14)


def shrine(loc, scale, lit=3):
    """The real Candle Moon shrine, small, with `lit` of its ten candles burning."""
    objs, _ = LA.append("mastery/MasteryShrine.blend")
    template = objs["MASTERY_Flame"]
    template.hide_render = True
    objs["MASTERY_Wick"].hide_render = True
    wax_lit = LA.matte("M_LA_WaxLit", (0.96, 0.88, 0.74), 0.45)
    wax_unlit = LA.matte("M_LA_WaxUnlit", (0.67, 0.68, 0.77), 0.5)
    moon = objs["MASTERY_MoonGlass"]
    moon.data.materials.clear()
    moon.data.materials.append(LA.emission_mat("M_LA_MoonGlass", (0.86, 0.87, 0.98), 1.4))
    root = empty("Shrine", None, loc, (0, 0, -8), scale)
    for o in objs.values():
        if o.parent is None:
            o.parent = root
    bpy.context.view_layer.update()
    for i in range(1, 11):
        body = objs["MASTERY_Candle%02d" % i]
        body.data.materials.clear()
        body.data.materials.append(wax_lit if i <= lit else wax_unlit)
        if i <= lit:
            tip = LA.socket(objs, "Candle%02d_FlameSocket" % i)
            LA.flame_at(template, tip, scale=scale)
            LA.light("POINT", tip + Vector((0, -0.4 * scale, 0.5 * scale)), 90 * scale * 3, CANDLE, size=0.1, name="ShrineCandle")
    for o in objs.values():
        if o.type == "EMPTY":
            o.hide_render = True
    return root


def shot_monster():
    W, H = 1920, 1080
    setup(W, H)
    shop_shell()
    monster("vampire", "Select", 96, (STAGE.x, STAGE.y, 0.39), 3.5, rz=14.0)
    cam = shot_camera((STAGE.x + 2.4, -8.2, 2.7), (STAGE.x, 1.3, 2.5), 38, shift=0.17)
    fr = Frame(cam, W, H)
    monster_slip(fr, 0.68, -0.1, 1.1, 1.5)
    ticket(fr.anchor(0.64, -0.78, 2.6, "TicketAnchor", roll=-2.0), (0, 0, 0), 1.1, 0.48, 0, "word_buy", coins_png="num_600")
    FX.sparkles((STAGE.x, STAGE.y - 0.8, 2.3), (1.6, 1.0, 1.4), 9, seed=8, size=(0.03, 0.09))
    # the Mastery shrine and its candles, small, beside the stage (three candles burning)
    shrine((STAGE.x + 2.1, STAGE.y - 1.5, 0.0), 0.12, lit=3)
    rail(fr, "MONSTERS")
    shop_lights((STAGE.x, STAGE.y, 2), (STAGE.x, STAGE.y - 0.3, 1.9), spot_energy=3600)
    LA.light("AREA", (STAGE.x + 3.5, STAGE.y - 2.0, 3.0), 260, TEAL, target=(STAGE.x, STAGE.y, 2.0), size=3, name="TealRim")
    render_and_post("monster", "4", bloom=0.55)


def shot_skin():
    W, H = 1920, 1080
    setup(W, H)
    shop_shell()
    px = WARDROBE.x - 2.15
    qx = WARDROBE.x + 2.15
    py = WARDROBE.y - 2.3
    monster("werewolf", "Idle", 8, (px, py, 0.35), 2.7, rz=14)
    prv, o2 = monster("werewolf", "Idle", 8, (qx, py, 0.35), 2.7, rz=-10)
    recolour(o2, hue=0.97, sat=1.25, val=1.25)
    cam = shot_camera((WARDROBE.x, -8.6, 2.5), (WARDROBE.x, py + 3.0, 1.5), 28, shift=0.0)
    fr = Frame(cam, W, H)
    # two paper plates on the plinths: CURRENT and PREVIEW, with the ownership stamp
    for x, png, paper, rot in ((px, "word_current", "paper", 2.5), (qx, "word_preview", "candleTag", -2.5)):
        side = -1 if x < WARDROBE.x else 1
        plate = world_hung(None, (x + side * 2.55, py - 0.4, 2.6), 1.7, 0.66, rot, 1.8, paper=paper, name="Plate_" + png)
        S.lettering(plate, png, 1.4, (0, -0.012, 0.0), tint="ink")
    S.lettering(None, "stamp_owned", 1.2, (px - 2.55, py - 0.8, 1.95), 8.0, tint="mossInk")
    # the paper strip: skin name, CONCEPT SKIN, price (anchored, centre-bottom)
    sw, sh = 2.3, 0.62
    strip = hung_slip(fr.anchor(-0.12, -0.8, 2.8, "SkinSlipAnchor"), sw, sh, 0.0, "SkinSlip")
    S.lettering(strip, "word_werewolf_skin", sw * 0.34, (-sw * 0.27, -0.012, sh * 0.2), tint="ink")
    S.lettering(strip, "word_concept_skin", sw * 0.3, (-sw * 0.27, -0.012, -sh * 0.18), tint="waxSeal")
    S.coin(strip, (sw * 0.1, -0.03, 0.0), (90, 0, 0), 1.45)
    S.lettering(strip, "num_300", sw * 0.2, (sw * 0.22, -0.012, sh * 0.06), tint="ink")
    S.lettering(strip, "word_coins", sw * 0.14, (sw * 0.22, -0.012, -sh * 0.24), tint="inkMuted")
    ticket(fr.anchor(0.58, -0.8, 2.6, "TicketAnchor", roll=-2.0), (0, 0, 0), 1.1, 0.48, 0, "word_buy", coins_png="num_300")
    rail(fr, "SKINS")
    LA.light("SPOT", (px, py - 4.5, 6.0), 1900, (1.0, 0.82, 0.58), target=(px, py, 1.8), size=0.5, spot=34, name="SpotCurrent")
    LA.light("SPOT", (qx, py - 4.5, 6.0), 2700, (0.78, 0.86, 1.0), target=(qx, py, 1.8), size=0.5, spot=34, name="SpotPreview")
    LA.light("AREA", (WARDROBE.x, WARDROBE.y - 0.5, 3.0), 500, (1.0, 0.72, 0.4), target=(WARDROBE.x, py, 1.5), size=3, name="WardrobeGlow")
    LA.light("AREA", (WARDROBE.x, py - 4.0, 5.0), 700, (1.0, 0.8, 0.55), target=(WARDROBE.x, py, 1.2), size=6, name="Fill")
    LA.light("AREA", (WARDROBE.x - 7, py - 2.0, 4.0), 700, MOON, target=(WARDROBE.x, py, 1.5), size=5, name="MoonFill")
    LA.light("AREA", (WARDROBE.x + 7, py - 2.0, 4.0), 500, TEAL, target=(WARDROBE.x, py, 1.5), size=5, name="TealFill")
    render_and_post("skin", "5", bloom=0.5)


def shot_animation():
    W, H = 1920, 1080
    setup(W, H, haze=0.010)
    shop_shell()
    monster("vampire", "Select", 100, (STAGE.x, STAGE.y, 0.39), 3.4, rz=14.0)
    # onion-skin echoes of earlier frames of the same clip, trailing behind the hero pose
    for f, k, dx in ((24, 0, -1.55), (56, 1, -0.8)):
        er, eo = monster("vampire", "Select", f, (STAGE.x + dx, STAGE.y + 0.15, 0.39), 3.4, rz=14.0 - 10 * (1 - k))
        ghostify(eo, rgb=(0.35, 0.85, 0.95) if k else (0.85, 0.45, 0.9), name="Echo%d" % k, alpha=0.06 + 0.04 * k, strength=0.6 + 0.4 * k)
    cam = shot_camera((STAGE.x + 2.4, -8.2, 2.7), (STAGE.x, 1.3, 2.5), 38, shift=0.17)
    fr = Frame(cam, W, H)
    w, h = 1.1, 1.4
    sign = hung_slip(fr.anchor(0.68, -0.06, 2.8, "AnimSlipAnchor"), w, h, -2.0, "AnimSlip")
    S.lettering(sign, "word_velvet_bow", w * 0.88, (0, -0.012, h * 0.32), tint="ink")
    S.body_text(sign, "SELECT ANIMATION", 0.062, (0, -0.012, h * 0.17), "inkMuted", "CENTER", italic=False)
    B().add(box(w * 0.74, 0.004, 0.012, 0), 0).build("Rule", [mat("InkRule", "inkMuted", rough=0.9, grad=None, mottle=0)], parent=sign,
                                                       loc=(0, -0.012, h * 0.1), rot=(0, 0.5, 0), shadow=False)
    S.body_text(sign, "A flourish and a deep bow\nwhen you step into the\nselect room.", 0.072, (-w * 0.43, -0.012, -h * 0.02), "ink", "LEFT")
    coin_row(sign, -h * 0.27, w, "num_250", 1.45, x0=w * 0.07)
    S.lettering(sign, "word_concept", w * 0.34, (w * 0.22, -0.02, h * 0.46), 10.0, tint="waxSeal")
    ticket(fr.anchor(0.64, -0.78, 2.6, "TicketAnchor", roll=-2.0), (0, 0, 0), 1.1, 0.48, 0, "word_buy", coins_png="num_250")
    # the playback strip: a paper film strip with frame ticks, a wax playhead, PLAYING and level bars
    strip = hung_slip(fr.anchor(-0.4, -0.82, 2.8, "StripAnchor"), 2.3, 0.4, 0.0, "Strip")
    for i in range(14):
        x = -1.0 + i * 0.155
        B().add(box(0.012, 0.004, 0.1 if i % 5 else 0.17, 0), 0).build("Tick", [mat("TickInk", "ink", rough=0.9, grad=None, mottle=0)],
                                                                       parent=strip, loc=(x, -0.012, -0.06), shadow=False)
    ph = empty("Playhead", strip, (-0.06, -0.03, 0.02))
    B().add(K.blob(0.06, 2, (1, 0.5, 1), 0.05, seed=3), 0).build("PlayheadWax", [mat("PlayheadWaxMat", "waxSeal", rough=0.4, grad=None, mottle=0, emit=0.6)], parent=ph, smooth=True)
    for i, hh in enumerate((0.1, 0.18, 0.13)):
        B().add(box(0.035, 0.01, hh, 0.004), 0).build("Bar%d" % i, [mat("PlayBar", "candle", rough=0.5, grad=None, mottle=0, emit=2.5)], parent=strip,
                                                      loc=(0.85 + i * 0.07, -0.02, hh / 2 - 0.02), shadow=False)
    S.lettering(strip, "word_playing", 0.55, (-0.7, -0.012, 0.09), tint="ink")
    rail(fr, "ANIMATIONS")
    shop_lights((STAGE.x, STAGE.y, 2), (STAGE.x, STAGE.y - 0.3, 1.9), spot_energy=4200)
    LA.light("AREA", (STAGE.x + 3.6, STAGE.y - 2.0, 3.0), 380, TEAL, target=(STAGE.x, STAGE.y, 2.0), size=3, name="TealRim")
    LA.light("AREA", (STAGE.x - 3.6, STAGE.y - 1.0, 3.0), 300, (0.9, 0.35, 0.8), target=(STAGE.x, STAGE.y, 2.0), size=3, name="PlumRim")
    render_and_post("animation", "6", bloom=0.6)


def shot_crate():
    W, H = 1920, 1080
    setup(W, H)
    shop_shell()
    cam = shot_camera((TRUNK.x - 0.2, -5.6, 2.4), (TRUNK.x - 0.2, 1.6, 1.2), 32, shift=0.04)
    fr = Frame(cam, W, H)
    # owned monsters on the shelf above the trunk: the crate only holds cosmetics for these
    R.shelf(None, (TRUNK.x, R.WALL_Y - 0.45, 2.75), 5.4, dress=False, name="OwnedShelf")
    for i, (key, act, fr_) in enumerate((("werewolf", "Idle", 6), ("witch", "Idle", 6), ("ghost", "Idle", 6), ("skeleton", "Idle", 6))):
        monster(key, act, fr_, (TRUNK.x - 2.0 + i * 1.35, R.WALL_Y - 0.5, 2.8), 0.95, rz=10 * (1.5 - i))
    w, h = 1.12, 1.1
    sign = hung_slip(fr.anchor(0.66, 0.1, 2.8, "CrateSlipAnchor"), w, h, -2.0, "CrateSlip")
    S.lettering(sign, "word_crate", w * 0.88, (0, -0.012, h * 0.3), tint="ink")
    B().add(box(w * 0.7, 0.004, 0.012, 0), 0).build("Rule", [mat("InkRule", "inkMuted", rough=0.9, grad=None, mottle=0)], parent=sign,
                                                      loc=(0, -0.012, h * 0.15), rot=(0, 0.5, 0), shadow=False)
    coin_row(sign, -h * 0.08, w, "num_300", 1.45, x0=w * 0.07)
    ticket(fr.anchor(0.62, -0.68, 2.6, "TicketAnchor", roll=-2.0), (0, 0, 0), 1.25, 0.54, 0, "word_open", coins_png="num_300")
    # the odds slip and the ownership note, anchored on the left
    ow, oh = 0.98, 0.9
    odds = hung_slip(fr.anchor(-0.7, -0.22, 2.8, "OddsAnchor"), ow, oh, 3.0, "OddsSlip", paper="paperShade")
    S.lettering(odds, "word_odds", ow * 0.46, (0, -0.012, oh * 0.3), tint="ink")
    S.body_text(odds, "Every cosmetic you can win\nis listed with its exact\nchance. Nothing hidden,\nno pity timer.", 0.058, (-ow * 0.42, -0.012, oh * 0.02), "ink", "LEFT")
    nw, nh = 1.15, 0.5
    note = hung_slip(fr.anchor(-0.7, -0.82, 2.8, "NoteAnchor"), nw, nh, -2.0, "OwnNote")
    S.body_text(note, "ONLY FOR THE MONSTERS\nYOU OWN", 0.08, (0, -0.012, nh * 0.06), "ink", "CENTER", italic=False)
    rail(fr, "CRATES")
    LA.light("POINT", (TRUNK.x, TRUNK.y - 0.8, 1.4), 260, (1.0, 0.7, 0.3), size=0.5, name="SeamLight")
    LA.light("SPOT", (TRUNK.x + 0.8, TRUNK.y - 5.0, 6.2), 2600, (1.0, 0.82, 0.58), target=(TRUNK.x, TRUNK.y, 1.0), size=0.5, spot=38, name="TrunkSpot")
    LA.light("AREA", (TRUNK.x - 4.0, TRUNK.y - 2.0, 3.5), 380, MOON, target=(TRUNK.x, TRUNK.y, 1.0), size=4, name="MoonFill")
    LA.light("AREA", (TRUNK.x, TRUNK.y - 4.5, 5.0), 260, (1.0, 0.8, 0.55), target=(TRUNK.x, TRUNK.y, 1.0), size=6, name="Fill")
    render_and_post("crate", "7", bloom=0.55)


def shot_phone():
    W, H = 2340, 1080
    setup(W, H)
    shop_shell()
    key = "HAUL"
    pack_on_counter(key, 1.0)
    cam = shot_camera((COUNTER.x + 0.3, -5.8, 2.5), (COUNTER.x + 0.5, 0.55, 2.05), 28, shift=0.13)
    fr = Frame(cam, W, H)
    p = S.PACKS[key]
    # a horizontal swipe strip: the tags run off both edges (it scrolls), COINS centred and lit
    rail(fr, "COINS", frac=1.12, v=0.9, th=0.11)
    pack_slip(fr, key, 0.74, 0.08, w=1.1, h=1.32)
    pack_selector(fr, -0.58, -0.8, key, width=1.9)
    # one large purchase action across the bottom
    ticket(fr.anchor(0.4, -0.76, 2.6, "TicketAnchor", roll=-1.5), (0, 0, 0), 2.1, 0.88, 0, "word_buy", robux_png=p["robux_png"])
    shop_lights((COUNTER.x, COUNTER.y, 1.5), (COUNTER.x, COUNTER.y - 0.2, 1.1), spot_energy=1800)
    LA.light("POINT", (COUNTER.x + 0.5, COUNTER.y - 0.6, PAD_TOP + 1.6), 240, (1.0, 0.72, 0.36), size=0.6, name="HeroGlow")
    render_and_post("phone", "8", bloom=0.55)


SHOT_FNS = {
    "landing": shot_landing, "coins_pocket": shot_coins_pocket, "coins_vault": shot_coins_vault,
    "monster": shot_monster, "skin": shot_skin, "animation": shot_animation, "crate": shot_crate, "phone": shot_phone,
}


# ------------------------------------------------------------------------------------------------
# The contact sheet: the frames on a night card, with house lettering captions
# ------------------------------------------------------------------------------------------------


def contact_sheet():
    import numpy as np
    tiles = []
    for num, name, w, h in SHOTS:
        path = os.path.join(OUT_DIR, "Shop_%s_%s%s.png" % (num, name, "_preview" if PREVIEW else ""))
        if not os.path.exists(path):
            raise SystemExit("missing shot " + path)
        tiles.append((num, name, w, h, LA.load_rgba(path)))
    tw = 1180
    gap = 36
    cols = 2
    rows = (len(tiles) + cols - 1) // cols
    cap = 132
    cell_h = int(tw * 1080 / 1920) + cap
    W = cols * tw + (cols + 1) * gap
    H = rows * cell_h + (rows + 1) * gap + 110
    sheet = np.zeros((H, W, 4), dtype=np.float32)
    sheet[..., :3] = np.array(S_NIGHT, dtype=np.float32)
    sheet[..., 3] = 1.0
    for k, (num, name, w, h, arr) in enumerate(tiles):
        th = int(tw * h / w)
        small = LA.resize(arr, tw, th)
        c, r = k % cols, k // cols
        x0 = gap + c * (tw + gap)
        y0 = 110 + gap + r * (cell_h + gap)
        sheet[y0:y0 + th, x0:x0 + tw, :3] = small[..., :3]
    caps = {"1": "cap_landing", "2": "cap_pocket", "3": "cap_vault", "4": "cap_monster", "5": "cap_skin", "6": "cap_anim", "7": "cap_crate", "8": "cap_phone"}
    paper = np.array([0.94, 0.89, 0.79], dtype=np.float32)
    def blit(img_name, x, y, hh):
        img = LA.load_rgba(os.path.join(S.LETTERS, img_name + ".png"))
        width = int(hh * img.shape[1] / img.shape[0])
        img = LA.resize(img, width, hh)
        a = img[..., 3:4]
        rgb = img[..., :3] * paper  # white face tinted paper, ink outline stays dark
        reg = sheet[y:y + hh, x:x + width, :3]
        sheet[y:y + hh, x:x + width, :3] = reg * (1 - a) + rgb * a
    blit("cap_title", gap, 14, 84)
    for k, (num, name, w, h, arr) in enumerate(tiles):
        c, r = k % cols, k // cols
        x0 = gap + c * (tw + gap)
        y0 = 110 + gap + r * (cell_h + gap)
        th = int(tw * h / w)
        blit(caps[num], x0, y0 + th + 6, 96)
    out = SHEET.replace(".png", "_preview.png") if PREVIEW else SHEET
    LA.save_rgb(sheet[..., :3], out)
    print("SHOP SHEET (frames only, captions added by the caption pass)", out)
    return out


S_NIGHT = (0.04, 0.035, 0.07)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = [a for a in args if not a.startswith("--")] or ["all"]
    todo = []
    want_sheet = False
    for n in names:
        if n == "all":
            todo += [s[1] for s in SHOTS]
        elif n == "sheet":
            want_sheet = True
        else:
            todo.append(n)
    for n in todo:
        SHOT_FNS[n]()
        S._mats.clear()
        S._images.clear()
        S._coin_mesh.clear()
        print("SHOP DONE", n)
    if want_sheet:
        contact_sheet()


if __name__ == "__main__":
    main()
