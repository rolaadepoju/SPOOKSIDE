"""SPOOKSIDE game icon / PFP: the 3D layers, rendered from the game's real Blender assets.

Every layer is a transparent-film Cycles render (with a shadow catcher where figures stand), so the
painted sky, moon, glow pools, vignette, grain and the logo are composited around it by
art/launch/source/icon/compose_icon.mjs.

Real assets only, through the helpers of tools/blender/marketing/build_launch_art.py:
  - the Hero Pumpkin v2 (art/blender/objective/SPK_HeroPumpkin_v2.blend) in its Lit Fuse states
  - the default skins of the Werewolf, Witch, Ghost and Vampire, each posed on a frame of one of
    its real actions (art/blender/monsters/<m>/default/SS_<M>_Default(_Anim).blend)
  - Crooked Suburb kit 2 houses and bell tower (art/blender/environment/crooked_suburb/CS_Kit2.blend)
Read-only on every source .blend; nothing is saved back, uploaded or published.

  PYTHONDONTWRITEBYTECODE=1 <bpy python> art/launch/source/icon/render_icon.py <layer...> [--preview]
  <layer> = c1 | c2 | c2_town | c3 | c4 | c4_town | final | final_town | concepts | finals | all
  --preview renders at 50% with 16 samples (concept quality); the default is the full-quality pass.
"""

import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "marketing"))
import build_launch_art as la  # noqa: E402

OUT = os.path.join(REPO, "art", "launch", "icon", "source", "renders")
PREVIEW = "--preview" in sys.argv
SIZE = 1024


def setup(samples=96, exposure=-0.35):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16 if PREVIEW else samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2  # the CPU is shared with other render lanes
    scene.render.resolution_x = SIZE
    scene.render.resolution_y = SIZE
    scene.render.resolution_percentage = 50 if PREVIEW else 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    # Standard, not AgX: AgX washes the pumpkin's orange out
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = exposure
    world = bpy.data.worlds.new("IC_World") if not scene.world else scene.world
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (*la.lin((0.16, 0.12, 0.24)), 1.0)
    bg.inputs[1].default_value = 0.6
    return scene


def shadow_catcher(z=0.0, size=80):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    plane = bpy.context.active_object
    plane.name = "IC_ShadowCatcher"
    plane.is_shadow_catcher = True
    return plane


def render(name):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, f"{name}{'_preview' if PREVIEW else ''}.png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("RENDERED", path)
    return path


def rims(target=(0, 0, 4), k=1.0):
    """Cool moon rims from behind (lavender left, teal right) and a plum top light."""
    la.light("AREA", (-7, 9, 9), 2600 * k, la.MOONLIGHT, target=target, size=6, name="IC_RimL")
    la.light("AREA", (7, 9, 8), 2200 * k, (0.45, 0.85, 0.85), target=target, size=6, name="IC_RimR")
    la.light("AREA", (0, 4, 14), 800 * k, (0.75, 0.6, 1.0), target=target, size=12, name="IC_Top")


# ------------------------------------------------------------------------------------------------
# Concept 1: the huddle. The Hot pumpkin big and low in front; the four monsters' faces ring it.
# ------------------------------------------------------------------------------------------------


def huddle(name, cam_dist=12.2):
    setup()
    shadow_catcher()
    picks = (
        ("witch", "HexGust", 6, (-1.55, 2.5, 0.0), -6),
        ("ghost", "Idle", 8, (1.55, 2.7, 1.9), 10),
        ("werewolf", "Pounce", 4, (-3.05, -0.2, 0.0), 32),
        ("vampire", "Ready", 10, (3.05, -0.2, 0.0), -32),
    )
    for key, act, frame, loc, rz in picks:
        la.monster(key, act, frame, loc=loc, rz=rz)
    la.pumpkin((0.0, -3.2, 1.4), rz=-16, scale=1.45, state="Hot", tilt=(4, -5))
    la.camera((0.15, -3.2 - cam_dist, 5.6), (0.15, 0.0, 3.35), lens=40)
    la.light("AREA", (4.5, -10, 3.0), 750, la.CANDLE, target=(0, 0, 3.5), size=6, name="IC_Key")
    la.light("AREA", (-6, -10, 6), 320, (0.85, 0.78, 1.0), target=(0, 0, 4), size=10, name="IC_Fill")
    # warm uplight from the pumpkin onto the faces (the glow light inside it does the rest)
    la.light("AREA", (0, -4.0, 2.4), 260, (1.0, 0.6, 0.28), target=(0, 1.5, 5.0), size=3, shadow=False, name="IC_Up")
    rims()
    return render(name)


# ------------------------------------------------------------------------------------------------
# Concept 2: the pumpkin on the town's Pumpkin Shrine under the moon; monsters peek in from the sides.
# ------------------------------------------------------------------------------------------------


C2_CAM = ((0.0, -19.0, 4.0), (0.0, 0.0, 5.4), 38)


def plinth():
    setup()
    shadow_catcher()
    la.kit("CS_PumpkinShrine2", (0, 0, 0), rz=8, scale=0.6)
    la.pumpkin((0.0, 0.0, 6.5), rz=-16, scale=1.7, state="Hot", tilt=(3, -4))
    la.monster("werewolf", "Idle", 10, loc=(-5.4, 1.0, 0.0), rz=35)
    la.monster("witch", "HexGust", 26, loc=(-3.2, 4.2, 0.0), rz=18)
    la.monster("vampire", "Ready", 10, loc=(5.4, 1.0, 0.0), rz=-35)
    la.monster("ghost", "Idle", 24, loc=(3.2, 4.2, 2.2), rz=-18)
    la.camera(*C2_CAM)
    la.light("AREA", (5, -12, 4), 700, la.CANDLE, target=(0, 0, 4), size=6, name="IC_Key")
    la.light("AREA", (-6, -12, 6), 320, (0.85, 0.78, 1.0), target=(0, 0, 4), size=10, name="IC_Fill")
    rims(target=(0, 0, 5))
    return render("c2_figures")


def town(name, cam, target, lens, pieces):
    """A row of Crooked Suburb kit houses and the bell tower as its own back layer, lit by the moon
    with the kit's own window emissive raised a little."""
    setup(exposure=-0.2)
    for piece, loc, rz, sc in pieces:
        la.kit(piece, loc, rz=rz, scale=sc)
    la.kit_emissive_boost(3.0)
    la.camera(cam, target, lens=lens)
    la.light("SUN", (0, 0, 30), 0.6, la.MOONLIGHT, size=3, name="IC_Moon").rotation_euler = (
        math.radians(55), 0, math.radians(200))
    la.light("AREA", (0, -30, 10), 900, (0.6, 0.45, 0.9), target=(0, 40, 10), size=30, name="IC_PlumFill")
    return render(name)


def plinth_town():
    return town("c2_town", *C2_CAM, (
        ("CS_House_G", (-26, 46, 0), 18, 1.0),
        ("CS_BellTower2", (6, 70, 0), -12, 1.0),
        ("CS_House_C", (26, 48, 0), -20, 1.0),
        ("CS_House_K", (-50, 70, 0), 25, 1.0),
        ("CS_House_D", (48, 68, 0), -28, 1.0),
    ))


# ------------------------------------------------------------------------------------------------
# Concept 3: the Werewolf carries the Hot pumpkin overhead (real Carry pose + carry point); the
# Witch, Ghost and Vampire reach for it.
# ------------------------------------------------------------------------------------------------


def carry():
    setup()
    shadow_catcher()
    rig, _ = la.monster("werewolf", "Carry", 30, loc=(0, 0.6, 0), rz=-6)
    la.pumpkin(la.carry_point(rig), rz=-20, state="Hot", scale=1.15)
    la.monster("witch", "HexGust", 6, loc=(-3.9, -0.6, 0.0), rz=40)
    la.monster("vampire", "Select", 12, loc=(3.9, -0.4, 0.0), rz=-40)
    la.monster("ghost", "Phase", 10, loc=(-1.9, 2.0, 3.4), rz=-25, scale=0.85)
    la.camera((0.6, -13.8, 3.2), (0.0, 0.0, 5.2), lens=34)
    la.light("AREA", (4.5, -9, 3.5), 700, la.CANDLE, target=(0, 0, 4), size=6, name="IC_Key")
    la.light("AREA", (-6, -10, 6), 320, (0.85, 0.78, 1.0), target=(0, 0, 4), size=10, name="IC_Fill")
    rims(target=(0, 0, 5.5))
    return render("c3_figures")


# ------------------------------------------------------------------------------------------------
# Concept 4: the pumpkin is the moon. The Hot pumpkin hangs huge in the sky over a crooked town; the
# monsters stand small on the street below, looking up at it.
# ------------------------------------------------------------------------------------------------


def pumpkin_moon():
    setup()
    shadow_catcher()
    la.pumpkin((0.0, 30.0, 15.0), rz=-14, scale=6.0, state="Hot", tilt=(6, -4))
    for key, act, frame, loc, rz in (
        ("werewolf", "Idle", 10, (-3.3, -1.0, 0.0), 145),
        ("witch", "HexGust", 26, (-1.1, 0.8, 0.0), 150),
        ("ghost", "Idle", 24, (1.3, 0.6, 1.2), 210),
        ("vampire", "Ready", 10, (3.4, -0.8, 0.0), 215),
    ):
        la.monster(key, act, frame, loc=loc, rz=rz, scale=0.9)
    la.camera((0.0, -15.0, 2.0), (0.0, 0.0, 6.5), lens=30)
    la.light("AREA", (0, 8, 6), 1800, (1.0, 0.55, 0.22), target=(0, 0, 3), size=10, name="IC_PumpkinBack")
    la.light("AREA", (0, -10, 4), 160, (0.7, 0.65, 1.0), target=(0, 0, 3), size=10, name="IC_Fill")
    la.light("AREA", (0, -6, 16), 600, (0.75, 0.6, 1.0), target=(0, 0, 3), size=10, name="IC_Top")
    return render("c4_figures")


def pumpkin_moon_town():
    return town("c4_town", (0.0, -15.0, 2.0), (0.0, 0.0, 6.5), 30, (
        ("CS_House_G", (-17, 22, 0), 20, 0.75),
        ("CS_BellTower2", (14, 34, 0), -14, 0.75),
        ("CS_House_C", (24, 20, 0), -24, 0.75),
        ("CS_House_K", (-36, 34, 0), 26, 0.75),
    ))


# ------------------------------------------------------------------------------------------------
# FINAL: concept 3, corrected. The group is tightened inside the icon's safe area, the Ghost moves
# off the moon disc onto dark sky (white on the pale moon lost its shape), and the town is the real
# kit (house left, bell tower right) instead of painted rooftops.
# ------------------------------------------------------------------------------------------------

FINAL_CAM = ((0.5, -14.6, 3.0), (0.0, 0.0, 6.2), 34)
FINAL_PCT = 112
PUMPKIN_DROP = 0.75  # studs below the carry point  # composited at ~1.1x, so render a little larger than the 1024 canvas


def final():
    setup(samples=96)
    bpy.context.scene.render.resolution_percentage = 50 if PREVIEW else FINAL_PCT
    shadow_catcher()
    rig, _ = la.monster("werewolf", "Carry", 30, loc=(0, 0.6, 0), rz=-6)
    # lead review: the pumpkin sits lower and a little bigger, down into the hands, so no moon shows
    # through between it and the Werewolf's head (that gap read as a white bar at 64 px)
    held = la.carry_point(rig)
    held.z -= PUMPKIN_DROP
    la.pumpkin(held, rz=-20, state="Hot", scale=1.32)
    la.monster("witch", "HexGust", 6, loc=(-3.35, -0.5, 0.0), rz=38)
    la.monster("vampire", "Select", 12, loc=(3.35, -0.3, 0.0), rz=-38)
    la.monster("ghost", "Phase", 10, loc=(3.9, 2.4, 5.0), rz=-30, scale=0.8)
    la.camera(*FINAL_CAM)
    la.light("AREA", (4.5, -9, 3.5), 720, la.CANDLE, target=(0, 0, 4), size=6, name="IC_Key")
    la.light("AREA", (-6, -10, 6), 340, (0.85, 0.78, 1.0), target=(0, 0, 4), size=10, name="IC_Fill")
    # (no extra downlight under the held pumpkin: it cut a hard bright band across the pumpkin's
    # underside; the pumpkin's own unshadowed Lit Fuse glow light warms the faces below it)
    la.light("AREA", (0, -6.0, 5.0), 220, (1.0, 0.62, 0.3), target=(0, 0, 4.5), size=5, shadow=False, name="IC_WarmFront")
    rims(target=(0, 0, 6.0))
    # lead review: a strong cool rim on the Witch so her hat separates from the night at 64 px
    la.light("AREA", (-8.5, 5.5, 9.5), 6500, (0.45, 0.9, 0.88), target=(-3.4, -0.5, 4.5), size=3, name="IC_WitchRim")
    la.light("AREA", (-9.0, -1.0, 7.0), 1800, la.MOONLIGHT, target=(-3.4, -0.5, 5.0), size=2, name="IC_WitchHat")
    return render("final_figures")


def final_town():
    setup(exposure=-0.2)
    bpy.context.scene.render.resolution_percentage = 50 if PREVIEW else FINAL_PCT
    for piece, loc, rz, sc in (
        ("CS_House_G", (-24, 40, 0), 22, 1.0),
        ("CS_BellTower2", (22, 56, 0), -14, 0.85),
        ("CS_House_K", (-48, 66, 0), 28, 1.0),
        ("CS_House_C", (44, 44, 0), -26, 1.0),
    ):
        la.kit(piece, loc, rz=rz, scale=sc)
    la.kit_emissive_boost(3.0)
    la.camera(*FINAL_CAM)
    la.light("SUN", (0, 0, 30), 0.6, la.MOONLIGHT, size=3, name="IC_Moon").rotation_euler = (
        math.radians(55), 0, math.radians(200))
    la.light("AREA", (0, -30, 10), 900, (0.6, 0.45, 0.9), target=(0, 40, 10), size=30, name="IC_PlumFill")
    return render("final_town")


LAYERS = {
    "c1": lambda: huddle("c1_figures"),
    "c2": plinth,
    "c2_town": plinth_town,
    "c3": carry,
    "c4": pumpkin_moon,
    "c4_town": pumpkin_moon_town,
    "final": final,
    "final_town": final_town,
}
GROUPS = {"concepts": ["c1", "c2", "c2_town", "c3", "c4", "c4_town"], "finals": ["final", "final_town"]}
GROUPS["all"] = GROUPS["concepts"] + GROUPS["finals"]


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--") and not a.endswith(".py")]
    todo = []
    for n in args or ["concepts"]:
        todo += GROUPS.get(n, [n])
    for n in todo:
        la._kit_cache.clear()
        LAYERS[n]()


if __name__ == "__main__":
    main()
