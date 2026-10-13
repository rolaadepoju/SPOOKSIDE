"""Pass-2 review renders: lay the built assets out per group and render night views, so the art
is judged in Blender before anything is imported (Studio review follows after import)."""

import kit2_common as C


def _place(objects, name, x, y, rot=0.0):
    import math

    obj = objects.get(name)
    if obj:
        obj.location = (x, y, 0)
        obj.rotation_euler = (0, 0, math.radians(rot))


def render_houses(objects, names):
    # A street: houses side by side, fronts toward the camera (-Y).
    x = 0.0
    spots = []
    for name in names:
        w = objects[name].dimensions.x
        x += w / 2 + 3
        _place(objects, name, x, 0)
        spots.append((name, x))
        x += w / 2 + 3
    mid = x / 2
    lights = [((sx, -9.0, 4.5), 650) for _, sx in spots]
    C.render("houses_street", (mid, -x * 0.62, 26), (mid, 0, 11), lens=30, extra_lights=lights, size=(2400, 900))
    for i in range(0, len(spots), 3):
        group = spots[i : i + 3]
        gx = sum(s for _, s in group) / len(group)
        C.render(f"houses_close_{i // 3}", (gx + 6, -38, 9), (gx, 0, 10), lens=32, extra_lights=lights)


def render_all(objects, built):
    if built.get("houses"):
        render_houses(objects, built["houses"])
    try:
        import kit2_world_review

        kit2_world_review.render(objects, built)
    except ImportError:
        pass
