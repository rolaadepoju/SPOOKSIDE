"""Last Train review renders (night, moon + warm lamps): the yard assembled from the real layout
(tools/mode-design/lib/last-train-graph.json boxes and dressing, exported from the Luau data), so the
art is judged in Blender before anything is imported. Writes docs/art/last_train/review/*.png."""

import json
import math
import os

import bpy

import lt_common as L
from lt_common import C

LAYOUT = os.path.join(L.REPO, "tools", "mode-design", "lib", "last-train-graph.json")


def to_blender(x, y, z):
    """Roblox world (X, Y up, Z) -> Blender world (-X, Z, Y)."""
    return (-x, z, y)


def place(objects, name, x, y, z, yaw, scale=1.0, stretch=None):
    src = objects.get(name)
    if not src:
        return None
    obj = src.copy()
    bpy.context.scene.collection.objects.link(obj)
    bx, by, bz = to_blender(x, y, z)
    obj.location = (bx, by, bz)
    obj.rotation_euler = (0, 0, math.radians(yaw))
    obj.scale = (scale, scale, scale)
    return obj


def assemble(objects, data):
    made = []
    for obj in objects.values():
        obj.location = (10000, 10000, -500)
    for box in data["boxes"]:
        asset = box.get("asset")
        if not asset:
            continue
        base_y = box["y"] - box["sy"] / 2
        made.append(place(objects, asset, box["x"], base_y, box["z"], box["yaw"], box.get("scale") or 1.0))
    for item in data.get("dressing", []):
        made.append(place(objects, item["asset"], item["x"], item.get("y", 0), item["z"], item.get("yaw", 0), item.get("scale") or 1.0))
    for lamp in data["lanterns"]:
        made.append(place(objects, "LT_LampPost", lamp["x"], lamp.get("y", 0), lamp["z"], 0))
    return made


def lamp_lights(data, limit=40):
    out = []
    for lamp in data["lanterns"][:limit]:
        bx, by, bz = to_blender(lamp["x"], lamp.get("y", 0) + 7.0, lamp["z"])
        out.append(((bx, by, bz), 900))
    return out


def render_all(objects):
    if not os.path.exists(LAYOUT):
        print("LT review: no layout export at", LAYOUT, "(run node tools/mode-design/export-last-train.mjs --write)")
        return
    with open(LAYOUT, "r", encoding="utf-8") as fh:
        data = json.load(fh)
    C.RENDER_DIR = L.REVIEW_DIR
    os.makedirs(L.REVIEW_DIR, exist_ok=True)
    made = assemble(objects, data)
    lights = lamp_lights(data)

    # Overview: a high three-quarter view down the yard, both depots in frame.
    C.render("lt_overview", (0, 340, 230), (0, 0, 10), lens=28, extra_lights=lights, size=(2400, 1200))
    # Top-down plan view.
    C.render("lt_plan", (0, 1, 420), (0, 0, 0), lens=36, extra_lights=lights, size=(2400, 1500))
    # Team A (west depot, Blender +X side): from the yard looking at the platform gate and the depot.
    ax, ay, az = to_blender(-100, 18, 52)
    bx, by, bz = to_blender(-150, 8, 0)
    C.render("lt_side_a_depot", (ax, ay, az), (bx, by, bz), lens=30, extra_lights=lights, size=(2000, 1000))
    cx, cy, cz = to_blender(-95, 6, 50)
    dx, dy, dz = to_blender(-132, 6, 8)
    C.render("lt_side_a_platform", (cx, cy, cz), (dx, dy, dz), lens=28, extra_lights=lights, size=(2000, 1000))
    # Team B (east depot): the mirror view.
    ex, ey, ez = to_blender(100, 18, -52)
    fx, fy, fz = to_blender(150, 8, 0)
    C.render("lt_side_b_depot", (ex, ey, ez), (fx, fy, fz), lens=30, extra_lights=lights, size=(2000, 1000))
    gx, gy, gz = to_blender(95, 6, -50)
    hx, hy, hz = to_blender(132, 6, -8)
    C.render("lt_side_b_platform", (gx, gy, gz), (hx, hy, hz), lens=28, extra_lights=lights, size=(2000, 1000))
    # Landmark close-ups: the turntable, the engine and the gantry.
    ix, iy, iz = to_blender(30, 9, 24)
    jx, jy, jz = to_blender(0, 3, -2)
    C.render("lt_landmark_turntable", (ix, iy, iz), (jx, jy, jz), lens=26, extra_lights=lights, size=(2000, 1000))
    kx, ky, kz = to_blender(-26, 7, -44)
    lx, ly, lz = to_blender(0, 7, -30)
    C.render("lt_landmark_engine", (kx, ky, kz), (lx, ly, lz), lens=30, extra_lights=lights, size=(2000, 1000))
    mx, my, mz = to_blender(-78, 5, 22)
    nx, ny, nz = to_blender(-30, 10, 0)
    C.render("lt_landmark_gantry", (mx, my, mz), (nx, ny, nz), lens=26, extra_lights=lights, size=(2000, 1000))
    for obj in made:
        if obj:
            bpy.data.objects.remove(obj)
