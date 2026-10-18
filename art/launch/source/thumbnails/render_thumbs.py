"""SPOOKSIDE Roblox experience thumbnails (1920x1080): the 3D layers.

Each thumbnail is a real-asset Blender scene (default skins posed on single frames of their real
actions, the Hero Pumpkin v2 in its Lit Fuse states, the Crooked Suburb kit, the Yard doors, the
Top Keepers stage) rendered on a TRANSPARENT film: the ground, the kit and the figures are
opaque, the sky is left empty so compose.mjs paints the moon, clouds and sky behind it and the
lettering, glow, vignette and grain over it.

It reuses the asset helpers of tools/blender/marketing/build_launch_art.py (monster, pumpkin,
kit, append, light, camera). Every source .blend is read-only here; nothing is saved back,
uploaded or published. Cycles CPU (EEVEE crashes under pip bpy).

  python art/launch/source/thumbnails/render_thumbs.py <scene ...|all> [--preview] [--pct N] [--samples N]

Output: art/launch/source/thumbnails/renders/<scene>.png (RGBA).
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "marketing"))
import build_launch_art as la  # noqa: E402

OUT = os.path.join(HERE, "renders")
PREVIEW = "--preview" in sys.argv


def _arg(name, default):
    if name in sys.argv:
        return int(sys.argv[sys.argv.index(name) + 1])
    return default


PCT = _arg("--pct", 30 if PREVIEW else 100)
SAMPLES = _arg("--samples", 16 if PREVIEW else 80)

MOON = la.MOONLIGHT
TEALRIM = (0.45, 0.85, 0.85)
SIGNAL = dict(la.SIGNAL, vampire=(0.75, 0.35, 1.0))


def setup(world_rgb=(0.16, 0.12, 0.24), world_strength=0.6, exposure=-0.3):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    la._kit_cache.clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 3
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.render.resolution_percentage = PCT
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    # Standard, not AgX: AgX washes the pumpkin's orange and the painted skins out
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = exposure
    world = scene.world or bpy.data.worlds.new("TH_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (*la.lin(world_rgb), 1.0)
    bg.inputs[1].default_value = world_strength
    return scene


def shadow_catcher(z=0.0, size=200):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    plane = bpy.context.active_object
    plane.name = "TH_ShadowCatcher"
    plane.is_shadow_catcher = True
    return plane


MARKS = {}


def mark(name, world):
    """Remember a world point; render() writes its pixel position (1920x1080) to <scene>.json."""
    MARKS[name] = Vector(world)


def render(name):
    from bpy_extras.object_utils import world_to_camera_view
    import json

    scene = bpy.context.scene
    pts = {}
    for k, v in MARKS.items():
        c = world_to_camera_view(scene, scene.camera, v)
        pts[k] = [round(c.x * 1920, 1), round((1 - c.y) * 1080, 1)]
    MARKS.clear()
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, f"{name}.json"), "w") as fh:
        json.dump(pts, fh, indent=1)
    path = os.path.join(OUT, f"{name}{'_preview' if PREVIEW else ''}.png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("RENDERED", path)
    return path


def tint(objs, key, energy=400, size=0.8, sock="SS_VFX_Core"):
    """A light-only gameplay-signal tint at the monster's VFX socket (no VFX geometry)."""
    if sock in objs:
        la.light("POINT", la.socket(objs, sock), energy, SIGNAL[key], size=size, shadow=False, name="TH_Tint")


def street(depth=0.0, lamps=True, paving=True):
    """The Crooked Suburb plaza edge: real kit houses, bell tower, trees and woods behind a
    lighter play lane. No moon disc: the painted moon goes behind in compose.mjs."""
    la.ground((0.085, 0.065, 0.115), size=400)
    if paving:
        la.kit("CS_PlazaPaving", (0, 2 + depth, 0.01))
    la.kit("CS_House_D", (-32, 36 + depth, 0), rz=8)
    la.kit("CS_House_G", (-12, 46 + depth, 0), rz=-4)
    la.kit("CS_BellTower2", (12, 56 + depth, 0), rz=-10)
    la.kit("CS_House_C", (34, 36 + depth, 0), rz=-12)
    la.kit("CS_House_I", (-52, 48 + depth, 0), rz=14)
    la.kit("CS_House_K", (54, 50 + depth, 0), rz=-16)
    la.kit("CS_Tree_Dead", (-22, 26 + depth, 0), rz=40)
    la.kit("CS_Tree_Pine", (26, 54 + depth, 0))
    la.kit("CS_Tree_Pine", (-40, 56 + depth, 0), rz=30)
    la.kit("CS_WoodsBackdrop", (0, 88 + depth, 0))
    la.kit("CS_WoodsBackdrop", (-62, 78 + depth, 0), rz=20)
    la.kit("CS_WoodsBackdrop", (62, 78 + depth, 0), rz=-20)
    if lamps:
        for x, y in ((-18, 12 + depth), (19, 11 + depth)):
            la.kit("CS_LampDouble", (x, y, 0))
            la.light("POINT", (x, y - 0.5, 8.6), 700, la.CANDLE, size=0.6, name="TH_Lamp")
    la.kit("CS_StringLights", (0, 24 + depth, 0))
    la.kit("CS_PumpkinRow", (-13, 20 + depth, 0), rz=10)
    la.kit("CS_HayBales", (14, 21 + depth, 0), rz=-20)
    la.kit_emissive_boost(2.2)


def moon_lights(key=(6, -12, 9), key_e=1800, rim_e=2600):
    la.light("AREA", key, key_e, la.CREAM, target=(0, 0, 4), size=7, name="TH_Key")
    la.light("AREA", (-8, 12, 11), rim_e, MOON, target=(-1, 0, 4), size=7, name="TH_RimL")
    la.light("AREA", (9, 12, 9), rim_e * 0.8, TEALRIM, target=(1, 0, 4), size=7, name="TH_RimR")
    la.sun((55, 0, 200), 0.8, MOON, angle=3)


# ------------------------------------------------------------------------------------------------


def main_gameplay():
    """The Werewolf runs the Hot pumpkin overhead toward camera-left; the Witch hexes it, the
    Skeleton charges, the Vampire bursts in and the Ghost phases overhead."""
    setup()
    street()
    ww, wobjs = la.monster("werewolf", "Carry", 20, loc=(-4.4, -5.0, 0), rz=-20)
    la.pumpkin(la.carry_point(ww), rz=-20, scale=1.0, state="Hot", tilt=(6, -8))
    mark("pumpkin", la.carry_point(ww) + Vector((0, 0, 1.0)))
    wi, wiobjs = la.monster("witch", "HexGust", 14, loc=(4.6, -1.2, 0), rz=-66)
    sk, skobjs = la.monster("skeleton", "Run", 6, loc=(13.4, -2.6, 0), rz=-58)
    va, vaobjs = la.monster("vampire", "BatBurst", 10, loc=(8.0, -4.4, 0), rz=-56)
    gh, ghobjs = la.monster("ghost", "Phase", 12, loc=(-0.6, 3.4, 5.6), rz=-46)
    la.camera((0.8, -25.0, 2.8), (0.8, 0.0, 5.4), lens=30)
    moon_lights()
    la.light("AREA", (-5.5, -11, 5.5), 900, (1.0, 0.66, 0.36), target=(-4.4, -5, 5.2), size=3, name="TH_Face")
    tint(wiobjs, "witch", 700, sock="SS_VFX_Cast")
    tint(ghobjs, "ghost", 450)
    tint(skobjs, "skeleton", 300)
    tint(vaobjs, "vampire", 350)
    return render("main_gameplay")


def who_are_you_picking():
    """The five in a crooked arc, each on a frame of a personality action, faces to camera."""
    setup(exposure=-0.25)
    shadow_catcher()
    picks = (
        # key, action, frame, location, facing
        ("werewolf", "Pounce", 4, (-9.9, -0.4, 0), 30),
        ("witch", "HexGust", 6, (-5.1, 2.4, 0), 12),
        ("ghost", "Idle", 8, (0.2, 3.6, 1.4), -4),
        ("skeleton", "Rattle", 6, (5.4, 2.0, 0), -14),
        ("vampire", "Ready", 10, (9.9, -0.4, 0), -30),
    )
    for key, act, frame, loc, rz in picks:
        rig, objs = la.monster(key, act, frame, loc=loc, rz=rz)
        c = Vector(loc) + Vector((0, 0, 3.4))
        la.light("AREA", c + Vector((0, 7, 3.5)), 1100, SIGNAL[key], target=c, size=3, name="TH_Rim_" + key)
    la.camera((0, -27.5, 3.4), (0, 0, 4.4), lens=39)
    la.light("AREA", (0, -15, 10), 2400, la.CREAM, target=(0, 0, 3.5), size=12, name="TH_Key")
    la.light("AREA", (0, -19, 4), 900, (0.85, 0.8, 1.0), target=(0, 0, 4), size=16, name="TH_FaceFill")
    la.light("AREA", (0, 14, 12), 1400, MOON, target=(0, 0, 4), size=12, name="TH_Back")
    return render("who_are_you_picking")


def keep_the_pumpkin():
    """The NearPop pumpkin dead centre, low camera; every monster lunging for it."""
    setup(exposure=-0.3)
    street(depth=6, lamps=True)
    body, _ = la.pumpkin((0.2, -6.5, 1.25), rz=-16, scale=1.3, state="NearPop", tilt=(5, -7))
    # promo liberty: the NearPop seam glow pushed past its in-game strength so it reads at 320 px
    bsdf = next(n for n in body.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Emission Strength"].default_value *= 1.8
    mark("pumpkin", (0.2, -6.5, 2.2))
    ww, wobjs = la.monster("werewolf", "Pounce", 14, loc=(-6.2, -5.6, 0), rz=42)
    sk, skobjs = la.monster("skeleton", "Run", 12, loc=(6.4, -5.4, 0), rz=-58)
    wi, wiobjs = la.monster("witch", "HexGust", 16, loc=(-2.6, 4.2, 0), rz=24)
    va, vaobjs = la.monster("vampire", "BatBurstHop2", 8, loc=(4.4, 1.8, 0), rz=-28)
    gh, ghobjs = la.monster("ghost", "Phase", 16, loc=(0.4, 3.6, 2.4), rz=-6)
    la.camera((0.2, -23.5, 2.6), (0.2, 0.0, 4.6), lens=30)
    moon_lights(key=(5, -14, 10), key_e=1200)
    la.light("POINT", (0.2, -8.6, 1.8), 1100, (1.0, 0.42, 0.15), size=1.4, shadow=False, name="TH_PumpkinSpill")
    tint(wobjs, "werewolf", 450)
    tint(skobjs, "skeleton", 300)
    tint(wiobjs, "witch", 600, sock="SS_VFX_Cast")
    tint(vaobjs, "vampire", 350)
    tint(ghobjs, "ghost", 450)
    return render("keep_the_pumpkin")


def ranked():
    """The Top Keepers stage under a cold moon: the Vampire on the top plinth (its real
    TopKeepers action), the Witch and the Werewolf on two and three."""
    setup(world_rgb=(0.10, 0.16, 0.22), world_strength=0.55, exposure=-0.3)
    objs, _ = la.append("top3/Top3Stage.blend")
    # staging: the backdrop, the arch and its lanterns are hidden so the painted moon and the
    # left text column read clean (the arch's pillar cut through the badges)
    for name in ("TOP3_Backdrop", "TOP3_Arch", "TOP3_Lanterns"):
        if name in objs:
            objs[name].hide_render = True
    bpy.context.view_layer.update()

    def top(name):
        o = objs[name]
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        cx = sum(v.x for v in bb) / 8
        cy = sum(v.y for v in bb) / 8
        return Vector((cx, cy, max(v.z for v in bb)))

    p1, p2, p3 = top("TOP3_Plinth1"), top("TOP3_Plinth2"), top("TOP3_Plinth3")
    print("PLINTHS", p1, p2, p3)
    va, vaobjs = la.monster("vampire", "TopKeepers", 34, loc=p1, rz=0)
    mark("top", p1 + Vector((0, 0, 3.5)))
    wi, wiobjs = la.monster("witch", "Idle", 30, loc=p2, rz=10 if p2.x < 0 else -10)
    ww, wobjs = la.monster("werewolf", "Idle", 20, loc=p3, rz=14 if p3.x < 0 else -14)
    la.camera((-5.0, -31.0, 6.0), (-5.0, 0.0, 6.4), lens=36)
    la.light("AREA", (0, -16, 14), 1700, (0.86, 0.9, 1.0), target=(0, 0, 5), size=12, name="TH_Key")
    la.light("AREA", (-10, 8, 14), 2600, MOON, target=(0, 0, 6), size=8, name="TH_RimL")
    la.light("AREA", (10, 8, 14), 2600, TEALRIM, target=(0, 0, 6), size=8, name="TH_RimR")
    la.light("SPOT", (p1.x, p1.y - 6, p1.z + 14), 4000, (0.92, 0.94, 1.0), target=p1 + Vector((0, 0, 2)),
             size=1.5, spot=34, name="TH_Spot")
    la.light("AREA", (0, -10, 2), 400, la.CANDLE, target=(0, 0, 3), size=10, name="TH_Candles")
    return render("ranked")


DOOR_XS = {"Werewolf": -21, "Witch": -7, "Ghost": 7, "Skeleton": 21}


def monster_unlock():
    """The Monster Hall doors in their three real states: the Werewolf's door OPEN and the
    Werewolf stepping out; the Witch's UNLOCK AVAILABLE (ajar 22 deg, warm); the Ghost's and the
    Skeleton's LOCKED (lock bar, cold) with the monsters waiting in their doorways' shadow."""
    setup(exposure=-0.25)
    la.ground((0.085, 0.065, 0.115), size=400)
    doors, _ = la.append("yard/YARD_Doors.blend", names=[f"YARD_Door_{k}_{p}" for k in DOOR_XS for p in ("Frame", "Leaf")])
    props, _ = la.append("yard/YARD_Props.blend", names=["YARD_LockBar_LockBar", "YARD_Candle_Wax", "YARD_Candle_FlameCup",
                                                          "YARD_DoorInterior_Vestibule", "YARD_DoorInterior_Interior"])
    # staging: the authored row is 14 apart (18 in the Hall); closed up and curved for the camera
    layout = {"Werewolf": (0.0, -1.0, 0), "Witch": (-12.5, 1.5, 14), "Ghost": (12.0, 2.5, -14),
              "Skeleton": (-23.0, 8.0, 26)}
    state = {"Werewolf": "open", "Witch": "ajar", "Ghost": "locked", "Skeleton": "locked"}
    lockbar = props["YARD_LockBar_LockBar"]
    vest, inter = props["YARD_DoorInterior_Vestibule"], props["YARD_DoorInterior_Interior"]
    warm = la.emission_mat("M_TH_Interior", (1.0, 0.7, 0.36), 2.2)
    inter.data.materials.clear()
    inter.data.materials.append(warm)
    first_bar = True
    first_int = True
    for key, (nx, ny, rz) in layout.items():
        x = DOOR_XS[key]
        frame = doors[f"YARD_Door_{key}_Frame"]
        leaf = doors[f"YARD_Door_{key}_Leaf"]
        pivot = Matrix.Translation((nx, ny, 0)) @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Translation((-x, 0, 0))
        for o in (frame, leaf):
            o.matrix_world = pivot @ o.matrix_world
        door_pivot = Matrix.Translation((nx, ny, 0)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
        if state[key] in ("open", "ajar"):
            hinge = leaf.matrix_world.translation.copy()
            ang = -96 if state[key] == "open" else -22
            leaf.matrix_world = Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(ang), 4, "Z") @ Matrix.Translation(-hinge) @ leaf.matrix_world
            for src in (vest, inter):
                o = src if first_int else src.copy()
                if not first_int:
                    bpy.context.scene.collection.objects.link(o)
                o.matrix_world = door_pivot.copy()  # its origin is its doorway's ground centre
            first_int = False
            inside = door_pivot @ Vector((0, 2.5, 4.0))
            front = door_pivot @ Vector((0, -5, 3.0))
            mark("door_" + key, door_pivot @ Vector((0, 0.5, 4.0)))
            la.light("AREA", inside, 1400 if state[key] == "open" else 700, la.CANDLE, target=front, size=3, name="TH_DoorGlow")
        else:
            o = lockbar if first_bar else lockbar.copy()
            if not first_bar:
                bpy.context.scene.collection.objects.link(o)
            first_bar = False
            o.matrix_world = door_pivot @ Matrix.Translation((0, -0.35, 3.4))
            la.light("POINT", door_pivot @ Vector((0, -3.0, 9.0)), 160, MOON, size=0.4, name="TH_DoorCold")
    # the monsters: the Werewolf stepping out (Run, mid-stride), the Witch peeking at her ajar
    # door, the Ghost and the Skeleton waiting at their locked doors (Idle), dimmer
    def at(key, local):
        nx, ny, rz = layout[key]
        return Matrix.Translation((nx, ny, 0)) @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Vector(local)

    ww, wobjs = la.monster("werewolf", "Run", 4, loc=at("Werewolf", (0.3, -3.2, 0)), rz=-8)
    wi, wiobjs = la.monster("witch", "Idle", 40, loc=at("Witch", (1.5, -3.0, 0)), rz=layout["Witch"][2] + 14)
    gh, ghobjs = la.monster("ghost", "Idle", 30, loc=at("Ghost", (-4.4, -2.2, 0.5)), rz=layout["Ghost"][2] - 20)
    sk, skobjs = la.monster("skeleton", "Idle", 50, loc=at("Skeleton", (-4.6, -2.0, 0)), rz=layout["Skeleton"][2] - 10)
    # the candle path to the open door (YARD_Props candles)
    wax, cup = props["YARD_Candle_Wax"], props["YARD_Candle_FlameCup"]
    cup.data.materials.clear()
    cup.data.materials.append(la.emission_mat("M_TH_Flame", (1.0, 0.68, 0.3), 6.0))
    bw, bc = wax.location.copy(), cup.location.copy()
    spots = ((-3.8, -6.8), (3.8, -6.8), (-4.4, -11.5), (4.4, -11.5))
    for i, (x, y) in enumerate(spots):
        for src, base in ((wax, bw), (cup, bc)):
            o = src if i == 0 else src.copy()
            if i:
                bpy.context.scene.collection.objects.link(o)
            o.location = Vector((x, y, base.z))
            o.scale = (1.4, 1.4, 1.4)
        la.light("POINT", (x, y - 0.2, 2.2), 70, la.CANDLE, size=0.15, name="TH_PathCandle")
    la.kit("CS_Path_Cobble", (0, -8, 0.02), rz=90)
    la.kit("CS_Path_Cobble", (0, -18, 0.02), rz=90)
    la.kit("CS_House_E", (-34, 30, 0), rz=12)
    la.kit("CS_House_H", (36, 34, 0), rz=-14)
    la.kit("CS_BellTower2", (-4, 52, 0), rz=-8)
    la.kit("CS_WoodsBackdrop", (0, 80, 0))
    la.kit("CS_Tree_Dead", (-24, 18, 0), rz=30)
    la.kit_emissive_boost(2.0)
    la.camera((-1.0, -28.0, 4.4), (-1.0, 0.0, 5.6), lens=29)
    la.light("AREA", (0, -18, 12), 1100, la.CREAM, target=(0, 0, 3), size=10, name="TH_Key")
    la.light("AREA", (0, 14, 14), 1500, MOON, target=(0, 0, 4), size=12, name="TH_Back")
    la.light("AREA", (-2, -11, 5), 1100, (1.0, 0.7, 0.42), target=at("Werewolf", (0.3, -3.2, 4.5)), size=4, name="TH_WolfFace")
    tint(wiobjs, "witch", 260)
    return render("monster_unlock")


def friends_chaos():
    """Twelve monsters (duplicates are real: 16 players share five monsters) scrambling across
    the plaza after one Vampire carrying the Lit pumpkin."""
    setup(exposure=-0.3)
    street(depth=4)
    cast = (
        # key, action, frame, location, facing
        ("vampire", "CarryRun", 6, (-1.0, -5.0, 0), -40),
        ("werewolf", "Pounce", 10, (4.8, -3.2, 0.6), -60),
        ("ghost", "Phase", 8, (-8.8, -1.8, 2.6), 46),
        ("skeleton", "Run", 4, (9.6, -6.4, 0), -54),
        ("witch", "HexGust", 18, (-12.5, -6.6, 0), 56),
        ("witch", "Run", 8, (10.0, 2.0, 0), -40),
        ("skeleton", "Rattle", 12, (-5.4, 4.6, 0), 30),
        ("werewolf", "Run", 10, (0.8, 6.0, 0), -20),
        ("ghost", "Run", 6, (14.2, -1.0, 1.2), -60),
        ("vampire", "BatBurst", 14, (-13.0, 3.6, 0), 40),
        ("ghost", "Idle", 20, (5.6, 8.4, 3.6), -10),
        ("skeleton", "Run", 14, (-16.8, -0.6, 0), 60),
    )
    rigs = []
    for key, act, frame, loc, rz in cast:
        rig, objs = la.monster(key, act, frame, loc=loc, rz=rz)
        rigs.append((key, rig, objs))
    carrier = rigs[0][1]
    la.pumpkin(la.carry_point(carrier), rz=-18, state="Lit", tilt=(4, -6))
    mark("pumpkin", la.carry_point(carrier) + Vector((0, 0, 1.0)))
    la.camera((0.6, -25.0, 3.2), (0.4, 0.0, 6.4), lens=31)
    moon_lights(key=(4, -14, 10), key_e=2000)
    la.light("AREA", (0, -12, 4), 600, (0.9, 0.82, 1.0), target=(0, 0, 4), size=14, name="TH_FaceFill")
    for key, rig, objs in rigs[1:6]:
        tint(objs, key, 260)
    return render("friends_chaos")


SCENES = {
    "main_gameplay": main_gameplay,
    "who_are_you_picking": who_are_you_picking,
    "keep_the_pumpkin": keep_the_pumpkin,
    "ranked": ranked,
    "monster_unlock": monster_unlock,
    "friends_chaos": friends_chaos,
}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--") and not a.endswith(".py") and not a.isdigit()]
    names = args or ["all"]
    for n in names:
        for todo in SCENES if n == "all" else [n]:
            SCENES[todo]()


if __name__ == "__main__":
    main()
