"""Pass-2 review renders for heroes, ground, dressing and woods (Blender, night lighting)."""

import math

import bpy

import kit2_common as C


def dup(objects, name, x, y, rot=0.0, z=0.0, scale=1.0):
    src = objects.get(name)
    if not src:
        return None
    obj = src.copy()
    bpy.context.scene.collection.objects.link(obj)
    obj.location = (x, y, z)
    obj.rotation_euler = (0, 0, math.radians(rot))
    obj.scale = (scale, scale, scale)
    return obj


def hide_all(objects, made=None):
    for obj in objects.values():
        obj.location = (10000, 10000, -500)
    if made:
        for obj in made:
            if obj:
                bpy.data.objects.remove(obj)
        made.clear()


def render(objects, built):
    made = []
    if built.get("heroes"):
        hide_all(objects)
        made += [dup(objects, "CS_BellTower2", 0, 0), dup(objects, "CS_Terrace", 0, -14.0), dup(objects, "CS_PumpkinShrine2", 0, -64)]
        C.render("hero_tower_terrace", (18, -70, 14), (0, -6, 20), lens=30, extra_lights=[((0, -9, 3.2), 600), ((-3.4, -8.1, 3.2), 300), ((3.4, -8.1, 3.2), 300)])
        C.render("hero_tower_moonside", (-10, -40, 6), (0, 0, 30), lens=24)
        C.render("hero_shrine2", (9, -82, 6.5), (0, -64, 2.0), lens=40, extra_lights=[((0, -64, 4.0), 900), ((0, -64, 5.9), 300)])
        made += [dup(objects, "CS_WoodsGate2", 60, -20)]
        C.render("hero_woods_gate2", (64, -44, 6), (60, -20, 7), lens=34, extra_lights=[((53.1, -21, 8.0), 400), ((66.9, -21, 8.0), 400)])
    if built.get("ground"):
        hide_all(objects, made)
        made += [dup(objects, "CS_PlazaPaving", 0, 0)]
        for k in range(4):
            made.append(dup(objects, "CS_RingPaving", 0, 0, k * 90))
        if "CS_PumpkinShrine2" in objects:
            made.append(dup(objects, "CS_PumpkinShrine2", 0, 0))
        for k, (name, ang) in enumerate((("CS_Path_Cobble", 180), ("CS_Path_Flag", 90), ("CS_Path_Dirt", 270), ("CS_Path_Cobble", 0))):
            for i in range(4):
                r = 42 + i * 8
                a = math.radians(ang)
                made.append(dup(objects, name, math.cos(a) * r, math.sin(a) * r, ang - 90 + (180 if i % 2 else 0)))
        for gx in (-60, -20, 20, 60):
            for gy in (-60, -20, 20, 60):
                made.append(dup(objects, "CS_Ground_A" if (gx + gy) % 80 else "CS_Ground_B", gx, gy, ((gx * 7 + gy) // 20 % 4) * 90))
        for name, x, y in (("CS_LeafPile", 26, -14), ("CS_GrassClump", 40, 12), ("CS_Roots", -30, 30), ("CS_StonePatch", 28, 22), ("CS_Mushrooms", -26, -30), ("CS_Puddle", 33, -32)):
            made.append(dup(objects, name, x, y))
        lights = [((math.cos(t) * 39.5, math.sin(t) * 39.5, 7.0), 500) for t in [math.radians(22.5 + 45 * i) for i in range(8)]] + [((0, 0, 4), 900)]
        C.render("ground_plaza_high", (0, -78, 52), (0, -4, 0), lens=30, extra_lights=lights)
        C.render("ground_plaza_low", (14, -44, 6), (0, -10, 1), lens=28, extra_lights=lights)
    if built.get("dressing"):
        hide_all(objects, made)
        x = 0.0
        names = built["dressing"]
        for name in names:
            w = objects[name].dimensions.x
            x += w / 2 + 2
            made.append(dup(objects, name, x, 0))
            x += w / 2 + 2
        mid = x / 2
        lights = [((mid + d, -10, 6), 500) for d in range(-int(mid), int(mid), 14)]
        C.render("dressing_lineup", (mid, -x * 0.55, 18), (mid, 0, 3), lens=30, extra_lights=lights, size=(2400, 900))
        half = len(names) // 2
        for part, sel in enumerate((names[:half], names[half:])):
            xs = [o.location.x for o in made if o and o.name.split(".")[0] in sel]
            if xs:
                cx = (min(xs) + max(xs)) / 2
                C.render(f"dressing_close_{part}", (cx, -(max(xs) - min(xs)) * 0.75 - 10, 9), (cx, 0, 2.5), lens=32, extra_lights=lights, size=(2400, 900))
    if built.get("woods"):
        hide_all(objects, made)
        for i, name in enumerate(built["woods"]):
            if name == "CS_WoodsBackdrop":
                for k in range(3):
                    made.append(dup(objects, name, 20 + k * 58, 70 + k * 18))
            else:
                made.append(dup(objects, name, i * 14, 0))
        C.render("woods_lineup", (36, -52, 8), (36, 20, 9), lens=26)
    for obj in made:
        if obj:
            bpy.data.objects.remove(obj)
