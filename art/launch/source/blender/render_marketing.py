"""SPOOKSIDE launch marketing: the 3D figure layers for the TikTok cover and end card.

Renders the game's real Blender assets (default skins posed on frames of their real actions, the
Hero Pumpkin v2) on a transparent film with a shadow catcher, so the painted background, the
lettering and the frame are composited around them (art/launch/source/marketing.mjs).

It reuses the asset helpers of tools/blender/marketing/build_launch_art.py (append, monster,
pumpkin, light, camera) so the posing and the pumpkin's Lit Fuse states match the earlier launch
art. Read-only on every source .blend; nothing is saved back, uploaded or published.

Cycles on CPU (this works without a GPU, unlike EEVEE).

  python -m pip install bpy   (5.2, matching Blender 5.2)
  python art/launch/source/blender/render_marketing.py <layer> [--preview]
  <layer> = cover_figures | endcard_pumpkin | all
"""

import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "marketing"))
import build_launch_art as la  # noqa: E402

OUT = os.path.join(REPO, "art", "launch", "marketing", "source", "renders")
PREVIEW = "--preview" in sys.argv


def setup(res_x, res_y, samples=96):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16 if PREVIEW else samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 40 if PREVIEW else 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    # Standard, not AgX: the skins are painted colour maps and AgX washes the pumpkin's orange out
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = -0.35
    # a dim plum/teal world: it lights the figures a little and stays out of the (transparent) film
    world = bpy.data.worlds.new("LM_World") if not scene.world else scene.world
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (*la.lin((0.16, 0.12, 0.24)), 1.0)
    bg.inputs[1].default_value = 0.6
    return scene


def shadow_catcher(z=0.0, size=60):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    plane = bpy.context.active_object
    plane.name = "LM_ShadowCatcher"
    plane.is_shadow_catcher = True
    return plane


def render(name):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, f"{name}{'_preview' if PREVIEW else ''}.png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("RENDERED", path)
    return path


def cover_figures():
    """WHO ARE YOU PICKING? The Hero Pumpkin big and lit in the foreground; the Werewolf, Witch,
    Ghost and Vampire crowd in behind it, each on a frame of one of its real actions."""
    setup(1080, 1920)
    shadow_catcher()
    picks = (
        # key, action, frame, location, facing (deg)
        ("witch", "HexGust", 6, (1.0, 4.6, 0.0), -14),
        ("ghost", "Idle", 8, (-2.4, 3.0, 2.3), 20),
        ("werewolf", "Pounce", 4, (-3.6, 0.2, 0.0), 28),
        ("vampire", "Ready", 10, (3.3, 0.6, 0.0), -28),
    )
    for key, act, frame, loc, rz in picks:
        la.monster(key, act, frame, loc=loc, rz=rz)
    la.pumpkin((0.0, -5.2, 1.25), rz=-18, scale=1.25, state="Hot", tilt=(4, -6))
    la.camera((0.3, -15.5, 3.75), (0.15, 0.0, 3.4), lens=33)
    # warm key from the pumpkin's side, low and in front (candlelight), cool moon rims behind
    la.light("AREA", (5, -11, 3.5), 800, la.CANDLE, target=(0, 0, 3.5), size=6, name="LM_Key")
    la.light("AREA", (-6, -10, 6), 380, (0.85, 0.78, 1.0), target=(0, 0, 4), size=10, name="LM_Fill")
    la.light("AREA", (-7, 9, 9), 2600, la.MOONLIGHT, target=(-1.5, 1, 4), size=6, name="LM_RimL")
    la.light("AREA", (7, 9, 8), 2200, (0.45, 0.85, 0.85), target=(1.5, 1, 4), size=6, name="LM_RimR")
    la.light("AREA", (0, 4, 14), 900, (0.75, 0.6, 1.0), target=(0, 1, 3), size=12, name="LM_Top")
    return render("cover_figures")


def endcard_pumpkin():
    """The Hero Pumpkin alone, Lit, three-quarter, for the end card's logo focus."""
    setup(1080, 1080)
    shadow_catcher()
    la.pumpkin((0, 0, 1.0), rz=-24, scale=1.0, state="Hot", tilt=(3, -4))
    la.camera((0.0, -7.8, 2.4), (0.0, 0.0, 1.35), lens=50)
    la.light("AREA", (4, -5, 3), 380, la.CANDLE, target=(0, 0, 1.2), size=4, name="LM_Key")
    la.light("AREA", (-5, 4, 5), 900, la.MOONLIGHT, target=(0, 0, 1.4), size=4, name="LM_Rim")
    la.light("AREA", (3, 5, 4), 600, (0.45, 0.85, 0.85), target=(0, 0, 1.4), size=4, name="LM_Rim2")
    return render("endcard_pumpkin")


LAYERS = {"cover_figures": cover_figures, "endcard_pumpkin": endcard_pumpkin}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--") and not a.endswith(".py")]
    names = args or ["all"]
    for n in names:
        for todo in LAYERS if n == "all" else [n]:
            la._kit_cache.clear()
            LAYERS[todo]()


if __name__ == "__main__":
    main()
