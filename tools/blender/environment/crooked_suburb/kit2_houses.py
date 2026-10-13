"""Crooked Suburb pass 2: the parametric house builder and its variants.

One builder composes houses from the kit language (art-bible §9): stacked crooked storeys
(jetties, leans, twists), a choice of roof (gable, steep front gable, gambrel, saltbox, hip,
mansard, spire), round / keyhole / shuttered / arched windows of which only some are lit,
bays, dormers, porches (small, wrap, stoop, storefront awning), turrets, lean-to extensions,
balconies, chimneys (sockets for smoke), sign brackets and curl finials. Each variant is data, so
the street never repeats one silhouette.

Every house records its gameplay collider in Roblox model space (asset.collider): the body box
(ground storey + plinth), the porch deck the map builder turns into deck + steps colliders, and
extra solids (turrets, extensions). The map's Layout reads these through Kit.luau.
"""

import math
import random

from mathutils import Matrix, Vector

from build_kit import blob, box, curl, cyl, deform, sphere, tube
from kit2_common import Asset

GLASS = {True: "candle_glow", "dim": "dim_glow", False: "dark_glass"}


def rz(v, deg):
    a = math.radians(deg)
    return Vector((v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a), v[2]))


def put(a, part, swatch, origin, rot_z, local, part_rot=(0, 0, 0), uv="height"):
    """Add `part` at `local` in a frame turned rot_z about Z and moved to `origin`."""
    at = Vector(origin) + rz(Vector(local), rot_z)
    a.add(part, swatch, tuple(at), (part_rot[0], part_rot[1], part_rot[2] + rot_z), uv=uv)


# ------------------------------------------------------------------------------------------------
# Windows and doors (canonical frame: wall plane y = 0, outward = -Y, centred at x = 0)
# ------------------------------------------------------------------------------------------------


def window(a, kind, origin, rot_z, z, lit=True, frame="aged_cream", shutters=None, size=1.0):
    g = GLASS[lit]
    P = lambda part, sw, local, pr=(0, 0, 0): put(a, part, sw, origin, rot_z, local, pr)  # noqa: E731
    if kind == "round":
        r = 1.15 * size
        P(cyl(r + 0.28, r + 0.28, 0.5, 18), frame, (0, -0.12, z), (90, 0, 0))
        P(cyl(r, r, 0.12, 18), g, (0, -0.4, z), (90, 0, 0))
        P(box(0.12, 0.14, r * 2), "charcoal_iron", (0, -0.5, z))
        P(box(r * 2, 0.14, 0.12), "charcoal_iron", (0, -0.5, z))
    elif kind == "keyhole":
        s = size
        P(cyl(1.1 * s, 1.1 * s, 0.5, 18), frame, (0, -0.12, z + 0.9 * s), (90, 0, 0))
        P(deform(box(1.5 * s, 0.5, 2.2 * s), taper=(0.55, 1.0)), frame, (0, -0.12, z - 0.4 * s), (180, 0, 0))
        P(cyl(0.8 * s, 0.8 * s, 0.12, 18), g, (0, -0.4, z + 0.9 * s), (90, 0, 0))
        P(deform(box(1.05 * s, 0.12, 1.9 * s), taper=(0.5, 1.0)), g, (0, -0.42, z - 0.35 * s), (180, 0, 0))
    elif kind in ("square", "tall"):
        w, h = (1.6 * size, 2.0 * size) if kind == "square" else (1.3 * size, 2.9 * size)
        P(box(w + 0.5, 0.4, h + 0.5, bevel=0.05), frame, (0, -0.1, z))
        P(box(w, 0.12, h), g, (0, -0.32, z))
        P(box(0.12, 0.1, h), frame, (0, -0.4, z))
        P(box(w, 0.1, 0.12), frame, (0, -0.4, z + h * 0.12))
        P(box(w + 0.9, 0.6, 0.18, bevel=0.03), frame, (0, -0.3, z - h / 2 - 0.3))
        if shutters:
            for side in (-1, 1):
                board = box(w * 0.55, 0.14, h + 0.2, bevel=0.03)
                P(board, shutters, (side * (w / 2 + 0.25 + w * 0.275), -0.2, z), (0, side * 3.5, 0))
                for k in (-0.3, 0.3):
                    P(box(w * 0.45, 0.06, 0.08), "charcoal_iron", (side * (w / 2 + 0.25 + w * 0.275), -0.3, z + k * h))
    elif kind == "arch":
        w, h = 1.5 * size, 2.6 * size
        P(box(w + 0.5, 0.4, h + 0.2, bevel=0.05), frame, (0, -0.1, z))
        P(cyl(w / 2 + 0.25, w / 2 + 0.25, 0.4, 16), frame, (0, -0.1, z + h / 2), (90, 0, 0))
        P(box(w, 0.12, h), g, (0, -0.32, z))
        P(cyl(w / 2, w / 2, 0.12, 16), g, (0, -0.32, z + h / 2), (90, 0, 0))
        P(box(0.1, 0.1, h + w / 2), "charcoal_iron", (0, -0.4, z + w / 4))
    elif kind == "display":  # storefront: wide arched shop window with muntins
        w, h = 4.2 * size, 3.2 * size
        P(box(w + 0.6, 0.5, h + 0.3, bevel=0.06), frame, (0, -0.1, z))
        P(box(w, 0.14, h), g, (0, -0.36, z))
        for k in (-1, 0, 1):
            P(box(0.12, 0.1, h), frame, (k * w / 3, -0.45, z))
        P(box(w, 0.1, 0.12), frame, (0, -0.45, z + h * 0.2))
        P(box(w + 1.0, 0.8, 0.3, bevel=0.04), "dark_wood", (0, -0.4, z - h / 2 - 0.25))
        P(box(w + 0.8, 0.5, 0.9), "dark_wood", (0, -0.25, z - h / 2 - 0.85))


def door(a, origin, rot_z, x, z0, w=2.3, h=3.7, swatch="door_plum", frame="aged_cream", arch=True):
    P = lambda part, sw, local, pr=(0, 0, 0): put(a, part, sw, origin, rot_z, local, pr)  # noqa: E731
    P(box(w + 0.6, 0.45, h + 0.3, bevel=0.06), frame, (x, -0.1, z0 + h / 2))
    P(box(w, 0.3, h, bevel=0.05), swatch, (x, -0.3, z0 + h / 2))
    if arch:
        P(cyl(w / 2 + 0.3, w / 2 + 0.3, 0.45, 16), frame, (x, -0.1, z0 + h), (90, 0, 0))
        P(cyl(w / 2, w / 2, 0.3, 16), swatch, (x, -0.3, z0 + h), (90, 0, 0))
    P(sphere(0.16, 8, 6), "old_gold", (x + w * 0.3, -0.55, z0 + h * 0.45))
    P(box(w * 0.5, 0.08, 0.5), "old_gold", (x, -0.48, z0 + h * 0.72))  # letter slot plate


# ------------------------------------------------------------------------------------------------
# Roofs (base at z = 0 = eave level, ridge along X, front = -Y)
# ------------------------------------------------------------------------------------------------


def _roof_surface(profile, length, overhang, sag, skew, thickness, cols, zmax, along=None):
    """A solidified roof slab along X following a cross-section; sags and skews like its roof
    (zmax is the roof's ridge height, so strips laid on the roof bend with it)."""
    import bmesh

    bm = bmesh.new()
    hl = length / 2 + overhang * 0.6 if along is None else along / 2
    grid = []
    for y, z in profile:
        line = []
        for c in range(cols):
            t = c / (cols - 1)
            x = -hl + 2 * hl * t
            k = z / zmax if zmax > 0 else 0
            zz = z - sag * k * math.sin(math.pi * t) + skew * k * (t - 0.5) * 2
            line.append(bm.verts.new((x, y, zz)))
        grid.append(line)
    for r in range(len(grid) - 1):
        for c in range(cols - 1):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
    bm.normal_update()
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thickness)
    return bm


def roof_courses(a, profile, length, overhang, sag, skew, at, rot, course_sw, ridge_sw, every=1.15):
    """Shingle courses laid on each roof slope (thin raised bands that sag with the roof) and a
    ridge cap: the roof reads as layered shingles instead of one flat slab."""
    zmax = max(z for _, z in profile)
    for (y1, z1), (y2, z2) in zip(profile, profile[1:]):
        dy, dz = y2 - y1, z2 - z1
        seg = math.hypot(dy, dz)
        ny, nz = -dz / seg, dy / seg
        n = max(1, int(seg / every))
        for i in range(n):
            t0 = (i + 0.15) / n
            t1 = min(1.0, t0 + 0.16 / seg + 0.08)
            p = [(y1 + dy * t + ny * 0.06, z1 + dz * t + nz * 0.06) for t in (t0, t1)]
            strip = _roof_surface(p, length, overhang, sag, skew, 0.12, 7, zmax)
            a.add(strip, course_sw, at, rot, uv="face")
    top = max(profile, key=lambda pz: pz[1])
    cap = [(top[0] - 0.42, top[1] - 0.22), (top[0], top[1] + 0.16), (top[0] + 0.42, top[1] - 0.22)]
    a.add(_roof_surface(cap, length, overhang, sag, skew, 0.14, 7, zmax), ridge_sw, at, rot)


def _profile_roof(profile, length, overhang=1.0, sag=0.6, skew=0.3, thickness=0.42, cols=9):
    """Extrude a roof cross-section (list of (y, z), front to back) along X with a sagging,
    crooked ridge; returns (roof slab, gable walls under it)."""
    import bmesh

    bm = bmesh.new()
    hl = length / 2 + overhang * 0.6
    grid = []
    zmax = max(z for _, z in profile)
    for y, z in profile:
        line = []
        for c in range(cols):
            t = c / (cols - 1)
            x = -hl + 2 * hl * t
            k = z / zmax if zmax > 0 else 0
            zz = z - sag * k * math.sin(math.pi * t) + skew * k * (t - 0.5) * 2
            line.append(bm.verts.new((x, y, zz)))
        grid.append(line)
    for r in range(len(grid) - 1):
        for c in range(cols - 1):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
    bm.normal_update()  # solidify offsets along vertex normals; a new bmesh has none yet
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thickness)
    # Gable walls: the inner profile (without overhang rows) closed at both ends.
    walls = bmesh.new()
    inner = profile[1:-1]  # the eave rows overhang the walls; the walls stop at the wall line
    pts = [(profile[0][0] + overhang, 0.0)] + [(y, max(z - sag - 0.35, 0.05)) for y, z in inner] + [(profile[-1][0] - overhang, 0.0)]
    left = [walls.verts.new((-length / 2, y, z)) for y, z in pts]
    right = [walls.verts.new((length / 2, y, z)) for y, z in pts]
    walls.faces.new(left)
    walls.faces.new(list(reversed(right)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        walls.faces.new((left[j], left[i], right[i], right[j]))
    return bm, walls


def loft_spire(r, h, levels, twist, lean, tip=0.05, sides=4, tiers=True):
    """A four-sided roof lofted through several rings: it twists and leans as it rises (the
    crooked spire), and each ring flares out a little (shingle tiers)."""
    import bmesh

    bm = bmesh.new()
    rings = []
    for i in range(levels + 1):
        t = i / levels
        rad = r * (1 - t) ** 1.15 + tip * t
        heights = [t * h]
        radii = [rad]
        if tiers and 0 < i < levels:
            heights = [t * h - 0.22, t * h]
            radii = [rad + 0.32 * (1 - t), rad]
        for hh, rr in zip(heights, radii):
            tt = hh / h
            ang = math.radians(twist) * tt
            ox, oy = lean[0] * tt ** 1.5, lean[1] * tt ** 1.5
            ring = []
            for s in range(sides):
                a = 2 * math.pi * s / sides + ang
                ring.append(bm.verts.new((ox + rr * math.cos(a), oy + rr * math.sin(a), hh)))
            rings.append(ring)
    for ra, rb in zip(rings, rings[1:]):
        for s in range(sides):
            bm.faces.new((ra[s], ra[(s + 1) % sides], rb[(s + 1) % sides], rb[s]))
    bm.faces.new(list(reversed(rings[0])))
    apex = bm.verts.new((lean[0], lean[1], h + 0.6))
    last = rings[-1]
    for s in range(sides):
        bm.faces.new((last[s], last[(s + 1) % sides], apex))
    return bm


def join(*parts):
    """Merge temporary bmeshes into one (so a storey and its siding deform together)."""
    import bmesh
    import bpy

    out = bmesh.new()
    for p in parts:
        mesh = bpy.data.meshes.new("_join")
        p.to_mesh(mesh)
        p.free()
        out.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    return out


def half_disc(r, depth, segments=8):
    import bmesh

    bm = bmesh.new()
    front, back = [], []
    for i in range(segments + 1):
        a = math.pi + math.pi * i / segments  # lower half: hangs down
        front.append(bm.verts.new((r * math.cos(a), -depth / 2, r * math.sin(a))))
        back.append(bm.verts.new((r * math.cos(a), depth / 2, r * math.sin(a))))
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(front)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[j], front[i], back[i], back[j]))
    return bm


def siding(w, d, h, style, rnd):
    """Clapboard courses or half-timber framing for a storey box of (w, d, h), centred at 0."""
    parts = []
    if style == "clap":
        z = -h / 2 + 0.75
        while z < h / 2 - 0.4:
            parts.append((box(w + 0.12, 0.1, 0.14), (0, -d / 2 - 0.03, z)))
            parts.append((box(w + 0.12, 0.1, 0.14), (0, d / 2 + 0.03, z)))
            for sx in (-1, 1):
                parts.append((box(0.1, d + 0.12, 0.14), (sx * (w / 2 + 0.03), 0, z)))
            z += 0.85
    elif style == "timber":
        for face_y in (-1, 1):
            y = face_y * (d / 2 + 0.06)
            for x in (-w / 2 + 0.25, -w / 6, w / 6, w / 2 - 0.25):
                parts.append((box(0.32, 0.14, h - 0.2), (x, y, 0)))
            parts.append((box(w, 0.14, 0.3), (0, y, -h / 2 + 0.6)))
            parts.append((box(w, 0.14, 0.3), (0, y, h / 2 - 0.35)))
            for x0, sgn in ((-w / 2 + 0.25, 1), (w / 2 - 0.25, -1)):
                span = w / 2 - 0.25 - w / 6
                rise_v = h - 0.95
                brace = box(0.26, 0.14, math.hypot(span, rise_v))
                ang = math.degrees(math.atan2(span, rise_v))
                parts.append((brace, (x0 + sgn * span / 2, y, 0.125), (0, sgn * ang, 0)))
        for sx in (-1, 1):
            x = sx * (w / 2 + 0.06)
            for yy in (-d / 2 + 0.25, 0.0, d / 2 - 0.25):
                parts.append((box(0.14, 0.32, h - 0.2), (x, yy, 0)))
            parts.append((box(0.14, d, 0.3), (x, 0, h / 2 - 0.35)))
    out = []
    for p in parts:
        part, at = p[0], p[1]
        rot = p[2] if len(p) > 2 else (0, 0, 0)
        from mathutils import Matrix as M

        m = M.Translation(Vector(at)) @ M.Rotation(math.radians(rot[1]), 4, "Y")
        import bmesh

        bmesh.ops.transform(part, matrix=m, verts=part.verts)
        out.append(part)
    return out


def roof_shapes(kind, length, depth, rise, overhang=1.0):
    hd = depth / 2 + overhang
    if kind in ("gable", "steep"):
        return [(-hd, -0.3), (0, rise), (hd, -0.3)]
    if kind == "gambrel":
        return [(-hd, -0.3), (-depth * 0.36, rise * 0.62), (0, rise), (depth * 0.36, rise * 0.62), (hd, -0.3)]
    if kind == "saltbox":
        return [(-hd, -0.3), (-depth * 0.18, rise), (hd, -rise * 0.45)]
    raise ValueError(kind)


def add_roof(a, spec, top, cx, cy, w, d, siding):
    kind = spec["kind"]
    sw = spec["swatch"]
    rise = spec.get("rise", 5.0)
    oh = spec.get("overhang", 1.0)
    along_y = spec.get("ridge", "x") == "y"
    length, depth = (d, w) if along_y else (w, d)
    rot = (0, 0, 90) if along_y else (0, 0, 0)
    if kind in ("gable", "steep", "gambrel", "saltbox"):
        prof = roof_shapes(kind, length, depth, rise, oh)
        sag, skew = spec.get("sag", 0.6), spec.get("skew", 0.3)
        slab, walls = _profile_roof(prof, length, oh, sag, skew)
        a.add(slab, sw, (cx, cy, top), rot)
        a.add(walls, siding, (cx, cy, top), rot)
        roof_courses(a, prof, length, oh, sag, skew, (cx, cy, top), rot, sw, spec.get("ridge_swatch", "charcoal_iron"))
        return top + rise
    if kind in ("hip", "spire"):
        r = math.hypot(w, d) / 2 + oh
        levels = 3 if kind == "hip" else 7
        pyr = loft_spire(r, rise, levels, spec.get("twist", 0), spec.get("lean", (0.0, 0.0)), tip=0.3 if kind == "hip" else 0.05, tiers=kind == "spire" or spec.get("tiers", True))
        a.add(pyr, sw, (cx, cy, top), (0, 0, 45), scale=(w / max(w, d), d / max(w, d), 1), uv="height")
        return top + rise
    if kind == "mansard":
        lower = deform(box(w + oh * 1.2, d + oh * 1.2, rise * 0.7), taper=(0.72, 0.72))
        a.add(lower, sw, (cx, cy, top + rise * 0.35))
        cap = cyl(math.hypot(w, d) / 2 * 0.75, 0.3, rise * 0.35, 4)
        a.add(cap, sw, (cx, cy, top + rise * 0.7 + rise * 0.17), (0, 0, 45), scale=(w / max(w, d), d / max(w, d), 1))
        a.add(box((w + oh) * 0.74, (d + oh) * 0.74, 0.25), "charcoal_iron", (cx, cy, top + rise * 0.7))
        return top + rise
    raise ValueError(kind)


def dormer(a, x, y, z, swatch_roof, siding, lit, frame="aged_cream"):
    a.add(box(2.2, 2.4, 2.0, bevel=0.05), siding, (x, y + 0.6, z + 1.0))
    slab, walls = _profile_roof([(-1.6, -0.2), (0, 1.3), (1.6, -0.2)], 2.6, overhang=0.35, sag=0.1, skew=0.1, thickness=0.25, cols=3)
    a.add(slab, swatch_roof, (x, y + 0.5, z + 2.0), (0, 0, 90))
    a.add(walls, siding, (x, y + 0.5, z + 2.0), (0, 0, 90))
    window(a, "round", (x, y - 0.62, 0), 0, z + 1.0, lit, frame, size=0.55)


def chimney(a, x, y, z0, height, style="stone", index=0):
    if style == "brick":
        stack = deform(box(1.5, 1.5, height, bevel=0.06), taper=(0.85, 0.85), lean=(0.3, 0.1))
        a.add(stack, "brick_plum", (x, y, z0 + height / 2))
        a.add(box(1.8, 1.8, 0.35, bevel=0.05), "stone_dark", (x + 0.3, y + 0.1, z0 + height))
        for k in (-0.35, 0.35):
            a.add(cyl(0.28, 0.24, 0.8, 8), "brick_plum", (x + 0.3 + k, y + 0.1, z0 + height + 0.55))
        top = (x + 0.3, y + 0.1, z0 + height + 1.0)
    else:
        stack = deform(box(1.7, 1.7, height, bevel=0.08), taper=(0.7, 0.7), lean=(0.5, 0.2), twist=9)
        a.add(stack, "moss_stone", (x, y, z0 + height / 2))
        a.add(box(1.6, 1.6, 0.35, bevel=0.06), "aged_cream", (x + 0.5, y + 0.2, z0 + height + 0.1))
        a.add(curl(0.5, 0.35, 0.07), "charcoal_iron", (x + 0.5, y + 0.2, z0 + height + 0.25))
        top = (x + 0.5, y + 0.2, z0 + height + 0.4)
    a.socket(f"ChimneyTop{index}", top)


def porch(a, spec, x, y_face, w_house):
    kind = spec["kind"]
    if kind == "stoop":
        a.add(box(3.4, 1.6, 0.6, bevel=0.05), "moss_stone", (x, y_face - 0.8, 0.3))
        a.add(box(2.6, 0.9, 0.3, bevel=0.04), "moss_stone", (x, y_face - 1.9, 0.15))
        hood = deform(box(3.2, 1.4, 0.25, bevel=0.04), sag=0.15)
        a.add(hood, spec.get("roof", "ink_shingle"), (x, y_face - 0.7, 5.3), (-14, 0, 0))
        for side in (-1, 1):
            a.add(curl(0.2, 0.45, 0.08), "charcoal_iron", (x + side * 1.3, y_face - 0.2, 4.6), (0, 0, 90 if side < 0 else -90))
        return None
    width = w_house if kind == "wrap" else spec.get("width", 6.0)
    depth = spec.get("depth", 3.0)
    roof_sw = spec.get("roof", "ink_shingle")
    a.add(box(width, depth, 0.5, bevel=0.05), "dark_wood", (x, y_face - depth / 2, 1.0))
    for i, h in enumerate((0.5, 0.25)):
        a.add(box(min(width, 6) * 0.6, 0.9, h, bevel=0.04), "moss_stone", (x, y_face - depth - 0.45 - i * 0.9, h / 2))
    posts = 2 if kind == "small" else max(3, int(width / 4) + 1)
    for i in range(posts):
        px = x - width / 2 + 0.4 + (width - 0.8) * i / (posts - 1)
        post = deform(box(0.38, 0.38, 4.2), lean=(0.12 * (1 if i % 2 else -1), 0))
        a.add(post, "dark_wood", (px, y_face - depth + 0.4, 3.3))
        a.add(curl(0.2, 0.5, 0.08), "charcoal_iron", (px, y_face - depth + 0.4, 4.8), (0, 0, 90 if i < posts / 2 else -90))
    if spec.get("rail", kind == "wrap"):
        gap = min(width, 6) * 0.6
        for side in (-1, 1):
            seg = (width - gap) / 2
            if seg > 0.6:
                cxr = x + side * (gap / 2 + seg / 2)
                a.add(box(seg, 0.18, 0.18), "dark_wood", (cxr, y_face - depth + 0.3, 2.7))
                n = max(2, int(seg / 0.55))
                for k in range(n):
                    bx = cxr - seg / 2 + 0.25 + (seg - 0.5) * k / max(n - 1, 1)
                    a.add(box(0.12, 0.12, 1.4), "aged_cream", (bx, y_face - depth + 0.3, 1.95))
    roof = deform(box(width + 1.2, depth + 0.7, 0.32, bevel=0.06), sag=0.25)
    a.add(roof, roof_sw, (x, y_face - depth / 2 + 0.2, 5.6), (-10, 0, 0))
    if spec.get("lantern"):
        a.add(box(0.7, 0.7, 0.9, bevel=0.05), "charcoal_iron", (x + width / 2 - 1.0, y_face - depth + 0.9, 4.6))
        a.add(box(0.5, 0.75, 0.65), spec.get("lantern_glass", "candle_glow"), (x + width / 2 - 1.0, y_face - depth + 0.9, 4.6))
    return {"x": x, "width": width, "front": depth}


def awning(a, x, y_face, z, width, depth=2.2, colors=("awning_plum", "canvas_cream")):
    panels = max(4, int(width / 0.9))
    pw = width / panels
    for i in range(panels):
        sw = colors[i % 2]
        p = box(pw, depth, 0.14)
        a.add(p, sw, (x - width / 2 + pw * (i + 0.5), y_face - depth / 2 + 0.1, z), (-22, 0, 0))
        edge_y = y_face + 0.1 - depth / 2 - math.cos(math.radians(22)) * depth / 2
        edge_z = z - math.sin(math.radians(22)) * depth / 2
        a.add(half_disc(pw / 2 - 0.02, 0.1), sw, (x - width / 2 + pw * (i + 0.5), edge_y, edge_z))
    for side in (-1, 1):
        a.add(curl(0.4, 0.55, 0.08), "charcoal_iron", (x + side * (width / 2 - 0.2), y_face - 0.4, z - 1.3), (0, 0, 90 if side < 0 else -90))
        a.add(box(0.1, depth, 0.1), "charcoal_iron", (x + side * (width / 2 - 0.1), y_face - depth / 2, z - 0.35), (-22, 0, 0))


def sign_bracket(a, x, y, z, side=1, board="sign_teal"):
    """An iron arm off a wall corner with a hanging shop sign (static, part of the house)."""
    a.add(box(2.6, 0.16, 0.16), "charcoal_iron", (x + side * 1.3, y, z))
    a.add(curl(0.3, 0.5, 0.08), "charcoal_iron", (x + side * 0.6, y, z - 0.9), (0, 0, 0 if side > 0 else 180))
    for k in (0.5, 2.1):
        a.add(cyl(0.035, 0.035, 0.5, 5), "charcoal_iron", (x + side * k, y, z - 0.3))
    a.add(deform(box(2.2, 0.22, 1.3, bevel=0.08), taper=(0.9, 1)), board, (x + side * 1.3, y, z - 1.25), (0, side * 4, 0))
    a.add(box(2.35, 0.12, 0.16), "aged_cream", (x + side * 1.3, y - 0.06, z - 0.6))
    a.add(sphere(0.25, 10, 6), "old_gold", (x + side * 1.3, y - 0.14, z - 1.3), )


def flower_box(a, x, y_face, z, w=1.8):
    a.add(box(w, 0.6, 0.45, bevel=0.04), "crate_wood", (x, y_face - 0.35, z))
    rnd = random.Random(int(x * 13 + z * 7))
    for i in range(3):
        a.add(blob(0.32, 1, (1, 0.8, 0.8), 0.15, rnd.randint(0, 99)), rnd.choice(["dead_foliage", "moss_foliage"]), (x - w / 3 + i * w / 3, y_face - 0.35, z + 0.35))
    a.add(sphere(0.12, 6, 4), "mushroom_cap", (x - 0.2, y_face - 0.5, z + 0.55))


def finial(a, x, y, z):
    a.add(cyl(0.06, 0.06, 1.2, 5), "charcoal_iron", (x, y, z + 0.6))
    a.add(curl(0.3, 0.32, 0.07), "charcoal_iron", (x, y, z + 1.1))


def weathervane(a, x, y, z):
    a.add(cyl(0.06, 0.06, 2.4, 5), "charcoal_iron", (x, y, z + 1.2))
    a.add(box(1.8, 0.08, 0.12), "charcoal_iron", (x + 0.2, y, z + 2.0))
    a.add(cyl(0.22, 0.01, 0.4, 4), "charcoal_iron", (x + 1.15, y, z + 2.0), (0, 90, 0))
    a.add(curl(0.15, 0.3, 0.06), "charcoal_iron", (x - 0.8, y, z + 1.9), (0, 0, 180))
    a.add(cyl(0.4, 0.4, 0.06, 12), "old_gold", (x, y, z + 2.55), (90, 0, 0))  # moon disc


# ------------------------------------------------------------------------------------------------
# The builder
# ------------------------------------------------------------------------------------------------


def build_house(name, spec):
    a = Asset(name, budget=spec.get("budget", 7500))
    a.collision = "layout body + porch colliders (Kit.luau collider); mesh CanCollide off (MapOccluder)"
    rnd = random.Random(spec.get("seed", 1))
    W, D = spec["w"], spec["d"]
    frame = spec.get("frame", "aged_cream")
    trim = spec.get("trim", "aged_cream")
    a.add(box(W + 0.4, D + 0.4, 1.0, bevel=0.1), spec.get("plinth", "moss_stone"), (0, 0, 0.5))
    z = 1.0
    cx, cy = 0.0, 0.0
    w, d = W, D
    tops = []
    lit_p = spec.get("lit", 0.55)
    for si, st in enumerate(spec["storeys"]):
        h = st["h"]
        w = w + st.get("grow", 0.0)
        d = d + st.get("grow", 0.0)
        lean = st.get("lean", (0.0, 0.0))
        body = deform(box(w, d, h, bevel=0.15), taper=st.get("taper", (0.97, 0.98)), lean=lean, twist=st.get("twist", 0))
        a.add(body, st.get("siding", spec["siding"]), (cx, cy, z + h / 2), (0, 0, st.get("turn", 0)))
        style = st.get("style", spec.get("style"))
        if style:
            # Courses / framing deform exactly like the wall they sit on (same taper, lean, twist).
            cladding = join(box(0.01, 0.01, h), *siding(w, d, h, style, rnd))
            cladding = deform(cladding, taper=st.get("taper", (0.97, 0.98)), lean=lean, twist=st.get("twist", 0))
            clad_sw = st.get("clad", "dark_wood" if style == "timber" else st.get("siding", spec["siding"]))
            a.add(cladding, clad_sw, (cx, cy, z + h / 2), uv="face" if style == "clap" else "height")
        # windows on the front (and optional sides / back)
        for win in st.get("front", []):
            kind, wx = win[0], win[1]
            wz = z + h * win[2] if len(win) > 2 else z + h * 0.55
            t = (wz - z) / h
            lx = cx + lean[0] * t + wx
            fy = cy + lean[1] * t - d * (1 + (st.get("taper", (0.97, 0.98))[1] - 1) * t) / 2
            lit = win[3] if len(win) > 3 else (rnd.random() < lit_p)
            if lit is True and rnd.random() < 0.25:
                lit = "dim"
            if kind == "keyhole" and lit is False:
                lit = "dim"  # the keyhole is the street's signature: it always holds a candle
            window(a, kind, (lx, fy, 0), 0, wz, lit, frame, st.get("shutters") if kind in ("square", "tall") else None, st.get("wsize", 1.0))
            if win[0] in ("square", "tall") and st.get("boxes"):
                flower_box(a, lx, fy, wz - 1.55)
        for side in st.get("sides", []):  # (sign, kind, offset along depth)
            sg, kind, off = side
            t = 0.55
            sx = cx + lean[0] * t + sg * w * (1 + (st.get("taper", (0.97, 0.98))[0] - 1) * t) / 2
            window(a, kind, (sx, cy + lean[1] * t + off, 0), 90 * sg, z + h * 0.55, rnd.random() < lit_p * 0.7, frame, st.get("shutters") if kind in ("square", "tall") else None, st.get("wsize", 1.0))
        for back in st.get("back", []):
            window(a, back[0], (cx + lean[0] * 0.55 - back[1], cy + lean[1] * 0.55 + d / 2, 0), 180, z + h * 0.55, rnd.random() < 0.3, frame, None, st.get("wsize", 1.0))
        if st.get("balcony"):
            bw = st["balcony"]
            by = cy + lean[1] - d / 2
            a.add(box(bw, 1.5, 0.3, bevel=0.04), "dark_wood", (cx + lean[0], by - 0.7, z + 0.15))
            ring = [Vector((cx + lean[0] - bw / 2 + 0.1, by - 0.1, z + 1.25)), Vector((cx + lean[0] - bw / 2 + 0.1, by - 1.35, z + 1.25)), Vector((cx + lean[0] + bw / 2 - 0.1, by - 1.35, z + 1.25)), Vector((cx + lean[0] + bw / 2 - 0.1, by - 0.1, z + 1.25))]
            a.add(tube(ring, 0.07, 5), "charcoal_iron")
            for k in range(int(bw / 0.9)):
                a.add(curl(0.35, 0.28, 0.05, turns=1.0, sides=5), "charcoal_iron", (cx + lean[0] - bw / 2 + 0.5 + k * 0.9, by - 1.35, z + 0.3))
        cx += lean[0]
        cy += lean[1]
        z += h
        tops.append(z)
        if si < len(spec["storeys"]) - 1 or spec.get("top_band", True):
            a.add(box(w + 0.6, d + 0.6, 0.45, bevel=0.08), trim, (cx, cy, z - 0.05))
    # corner boards on the ground storey
    if spec.get("corner_boards", True):
        for sx in (-1, 1):
            a.add(box(0.4, 0.4, spec["storeys"][0]["h"], bevel=0.05), trim, (sx * (W / 2 + 0.05), -D / 2 - 0.05, 1.0 + spec["storeys"][0]["h"] / 2))
    roof_top = add_roof(a, spec["roof"], z, cx, cy, w, d, spec.get("gable_siding", spec["storeys"][-1].get("siding", spec["siding"])))
    if spec["roof"].get("ridge") == "y" and spec["roof"]["kind"] in ("gable", "steep"):
        window(a, "round", (cx, cy - d / 2 - 0.05, 0), 0, z + spec["roof"].get("rise", 5.0) * 0.32, rnd.random() < 0.5 or "dim", frame, None, 0.62)
    for dm in spec.get("dormers", []):
        dormer(a, cx + dm[0], cy - d / 2 + dm[1], z + dm[2], spec["roof"]["swatch"], spec.get("dormer_siding", spec["siding"]), rnd.random() < 0.6, frame)
    for i, ch in enumerate(spec.get("chimneys", [])):
        chimney(a, cx + ch[0], cy + ch[1], z + ch[2], ch[3], ch[4] if len(ch) > 4 else "stone", i)
    for fx in spec.get("finials", []):
        finial(a, cx + fx[0], cy + fx[1], roof_top + fx[2])
    if spec.get("weathervane"):
        wv = spec["weathervane"]
        weathervane(a, cx + wv[0], cy + wv[1], roof_top + wv[2])
    # door, porch, awning, bay, sign
    fy0 = -D / 2
    dr = spec.get("door", {"x": 0})
    door(a, (0, fy0, 0), 0, dr["x"], 1.0, dr.get("w", 2.3), dr.get("h", 3.7), dr.get("swatch", "door_plum"), frame, dr.get("arch", True))
    if spec.get("door2"):
        d2 = spec["door2"]
        door(a, (0, fy0, 0), 0, d2["x"], 1.0, d2.get("w", 2.2), d2.get("h", 3.6), d2.get("swatch", "door_plum"), frame, d2.get("arch", True))
    porch_collider = None
    if spec.get("porch"):
        pc = porch(a, spec["porch"], spec["porch"].get("x", dr["x"]), fy0, W)
        if pc:
            porch_collider = pc
    if spec.get("awning"):
        aw = spec["awning"]
        awning(a, aw["x"], fy0, aw["z"], aw["width"], aw.get("depth", 2.2), aw.get("colors", ("awning_plum", "canvas_cream")))
    if spec.get("bay"):
        bay = spec["bay"]
        bx, bwid, bz, bh = bay["x"], bay["w"], bay.get("z", 1.0), bay.get("h", 4.2)
        a.add(box(bwid, 1.6, bh, bevel=0.08), bay.get("siding", spec["siding"]), (bx, fy0 - 0.75, bz + bh / 2))
        for k, kx in enumerate((-bwid / 3, 0, bwid / 3)):
            window(a, "square", (bx + kx, fy0 - 1.55, 0), 0, bz + bh * 0.55, True if k == 1 else rnd.random() < 0.6, frame, None, 0.75)
        cap = deform(box(bwid + 0.7, 2.2, 0.4, bevel=0.06), taper=(0.85, 0.7))
        a.add(cap, spec["roof"]["swatch"], (bx, fy0 - 0.8, bz + bh + 0.2))
    if spec.get("sign"):
        sg = spec["sign"]
        sign_bracket(a, sg["x"], fy0 - 0.3, sg["z"], sg.get("side", 1), sg.get("board", "sign_teal"))
    # turret
    collider_extra = []
    if spec.get("turret"):
        t = spec["turret"]
        tx, ty, tr, th = t["x"], t["y"], t["r"], t["h"]
        a.add(deform(cyl(tr, tr * 0.92, th, 14, bevel=0.06), lean=t.get("lean", (0.3, 0))), t.get("siding", "plum_siding"), (tx, ty, 1.0 + th / 2))
        a.add(cyl(tr + 0.25, tr + 0.25, 0.4, 14), trim, (tx + t.get("lean", (0.3, 0))[0] * 0.6, ty, 1.0 + th * 0.6))
        hat = deform(cyl(tr + 0.9, 0.2, t.get("hat", 7.5), 14), lean=t.get("hat_lean", (-1.2, -0.5)), twist=18)
        a.add(hat, t.get("roof", spec["roof"]["swatch"]), (tx + t.get("lean", (0.3, 0))[0], ty, 1.0 + th + t.get("hat", 7.5) / 2))
        a.add(curl(0.4, 0.55, 0.1), "charcoal_iron", (tx + t.get("lean", (0.3, 0))[0] + t.get("hat_lean", (-1.2, -0.5))[0], ty + t.get("hat_lean", (-1.2, -0.5))[1], 1.0 + th + t.get("hat", 7.5)))
        ang = math.degrees(math.atan2(ty, tx))
        for zz in t.get("windows", [0.45, 0.75]):
            wx, wy = tx + math.cos(math.radians(ang)) * tr, ty + math.sin(math.radians(ang)) * tr
            window(a, "round", (wx, wy, 0), ang + 90, 1.0 + th * zz, rnd.random() < 0.7, frame, None, 0.6)
        collider_extra.append({"kind": "cylinder", "x": round(-tx, 3), "z": round(ty, 3), "radius": tr, "height": round(1.0 + th, 2)})
    if spec.get("extension"):
        e = spec["extension"]
        ex, ey, ew, ed, eh = e["x"], e["y"], e["w"], e["d"], e["h"]
        a.add(deform(box(ew, ed, eh, bevel=0.1), lean=e.get("lean", (0.25, 0)), taper=(0.95, 0.97)), e.get("siding", "sage_siding"), (ex, ey, 1.0 + eh / 2))
        shed = deform(box(ew + 0.9, ed + 0.9, 0.35, bevel=0.05), sag=0.2)
        a.add(shed, e.get("roof", "rust_shingle"), (ex + e.get("lean", (0.25, 0))[0], ey, 1.0 + eh + 0.5), (0, -e.get("pitch", 14) * (1 if ex > 0 else -1), 0))
        window(a, "square", (ex, ey - ed / 2, 0), 0, 1.0 + eh * 0.55, rnd.random() < 0.6, frame, e.get("shutters"), 0.7)
        if e.get("stack"):
            a.add(cyl(0.3, 0.3, 2.0, 8), "charcoal_iron", (ex + ew * 0.25, ey + ed * 0.2, 1.0 + eh + 1.2))
            a.add(cyl(0.45, 0.45, 0.2, 8), "charcoal_iron", (ex + ew * 0.25, ey + ed * 0.2, 1.0 + eh + 2.2))
            a.socket(f"ChimneyTop{len(spec.get('chimneys', []))}", (ex + ew * 0.25, ey + ed * 0.2, 1.0 + eh + 2.4))
        collider_extra.append({"kind": "box", "x": round(-ex, 3), "z": round(ey, 3), "size": [ew, round(1.0 + eh, 2), ed]})
    if spec.get("prop"):  # leaning beam braces (crooked storytelling)
        for px in spec["prop"]:
            beam = box(0.4, 0.4, 9.0, bevel=0.05)
            a.add(beam, "dark_wood", (px, -D / 2 - 1.6, 4.2), (-20, 0, 0))
    body_h = sum(st["h"] for st in spec["storeys"]) + 1.0
    a.collider = {
        "body": [round(W + 0.4, 2), round(min(body_h, 30), 2), round(D + 0.4, 2)],
        "porch": None
        if porch_collider is None
        else {"x": round(-porch_collider["x"], 3), "width": round(porch_collider["width"], 2), "front": round(D / 2 + porch_collider["front"], 2)},
        "extra": collider_extra,
    }
    return a


# ------------------------------------------------------------------------------------------------
# Variants (Blender units; front = -Y). Footprints fit the layout slots (see Layout.luau).
# ------------------------------------------------------------------------------------------------

VARIANTS = {
    # Plaza storefront: shop window and striped awning, jettied upper floor, mansard + dormers.
    "CS_House_C": {
        "w": 12.0, "d": 9.6, "siding": "slate_siding", "trim": "teal_trim", "seed": 3,
        "storeys": [
            {"h": 7.0, "front": [("display", -2.2, 0.48, True)], "sides": [(1, "square", 0)]},
            {"h": 6.4, "grow": 0.8, "lean": (0.5, -0.2), "siding": "cream_siding", "front": [("square", -3.0), ("round", 0.4), ("square", 3.4)], "shutters": "teal_trim", "boxes": True},
        ],
        "roof": {"kind": "mansard", "swatch": "slate_roof", "rise": 6.0, "overhang": 0.8},
        "dormers": [(-3.0, 1.2, 1.2), (3.0, 1.2, 1.4)],
        "chimneys": [(4.0, 2.0, 2.0, 4.0, "brick")],
        "door": {"x": 3.6, "swatch": "door_plum"},
        "porch": {"kind": "stoop", "x": 3.6, "roof": "slate_roof"},
        "awning": {"x": -2.2, "z": 6.4, "width": 6.4, "colors": ("awning_plum", "canvas_cream")},
        "sign": {"x": 6.2, "z": 7.6, "side": 1, "board": "sign_teal"},
        "weathervane": (0.0, 0.0, -0.3),
    },
    # Tall narrow townhouse: front gable, shutters, crooked lean-to, twin chimneys.
    "CS_House_D": {
        "w": 10.0, "d": 10.0, "siding": "rose_siding", "trim": "aged_cream", "seed": 4,
        "storeys": [
            {"h": 6.6, "front": [("tall", -2.4), ("tall", 2.6)], "shutters": "sign_teal"},
            {"h": 6.0, "grow": 0.4, "lean": (0.6, -0.2), "twist": 2, "front": [("square", -2.4), ("square", 2.4)], "shutters": "sign_teal", "boxes": True},
            {"h": 5.2, "grow": -0.6, "lean": (0.7, -0.1), "twist": 3, "front": [("keyhole", 0.0)]},
        ],
        "roof": {"kind": "steep", "ridge": "y", "swatch": "rust_shingle", "rise": 7.0, "overhang": 0.9, "sag": 0.5, "skew": 0.5},
        "chimneys": [(-3.0, 3.0, 2.0, 6.5, "brick"), (2.6, 3.2, 4.0, 5.0, "stone")],
        "door": {"x": 0.0, "swatch": "door_plum"},
        "porch": {"kind": "small", "width": 4.6, "depth": 2.8, "roof": "rust_shingle", "lantern": True},
        "extension": {"x": -7.3, "y": 1.0, "w": 4.6, "d": 7.0, "h": 6.0, "siding": "sage_siding", "roof": "moss_shingle", "lean": (-0.3, 0), "stack": True},
        "finials": [(0.0, -5.0, -1.2)],
    },
    # Squat cottage: one storey under a huge steep roof with dormers, wrap porch with rail.
    "CS_House_E": {
        "w": 14.0, "d": 11.0, "siding": "mustard_siding", "trim": "plum_trim", "seed": 5, "frame": "aged_cream",
        "storeys": [
            {"h": 7.0, "front": [("round", -4.4), ("round", 4.4)], "sides": [(-1, "round", 0), (1, "square", -1.5)], "back": [("round", 2.0)]},
        ],
        "roof": {"kind": "steep", "swatch": "moss_shingle", "rise": 9.5, "overhang": 1.4, "sag": 0.9, "skew": 0.6},
        "dormers": [(-3.6, 2.4, 2.0), (3.4, 2.4, 2.6)],
        "chimneys": [(3.8, 1.5, 5.0, 6.0, "stone")],
        "door": {"x": 0.0, "swatch": "door_plum"},
        "porch": {"kind": "wrap", "depth": 3.0, "roof": "moss_shingle", "lantern": True},
        "finials": [(-7.6, 0.0, -9.2), (7.6, 0.0, -8.5)],
    },
    # Gambrel house: barn-like crooked roof, bay window, side porch.
    "CS_House_F": {
        "w": 14.0, "d": 12.0, "siding": "violet_siding", "trim": "teal_trim", "seed": 6,
        "storeys": [
            {"h": 8.0, "front": [("square", 3.8)], "sides": [(-1, "square", 1.5), (1, "round", 0)], "shutters": "teal_trim", "back": [("square", 0)]},
        ],
        "roof": {"kind": "gambrel", "swatch": "teal_shingle", "rise": 8.5, "overhang": 1.1, "sag": 0.7, "skew": 0.4},
        "gable_siding": "violet_siding",
        "dormers": [(0.5, 2.8, 2.0)],
        "chimneys": [(-5.0, 3.0, 2.0, 8.0, "brick")],
        "door": {"x": 3.8, "swatch": "door_plum"},
        "porch": {"kind": "small", "x": 3.8, "width": 5.0, "depth": 3.0, "roof": "teal_shingle", "lantern": True},
        "bay": {"x": -3.2, "w": 5.4, "h": 4.4, "siding": "violet_siding"},
        "weathervane": (0.0, 0.0, -1.0),
    },
    # Turret corner house: jettied, hip roof, balcony with curl rail, witch-hat turret (right).
    "CS_House_G": {
        "w": 13.0, "d": 12.0, "siding": "sage_siding", "trim": "aged_cream", "seed": 7,
        "storeys": [
            {"h": 7.6, "front": [("square", -3.6), ("tall", 0.6)], "shutters": "door_plum", "sides": [(-1, "square", 0)]},
            {"h": 6.6, "grow": 0.8, "lean": (-0.5, 0.2), "twist": -2, "front": [("arch", -3.4), ("round", 0.8)], "balcony": 5.5, "back": [("round", 0)]},
        ],
        "roof": {"kind": "hip", "swatch": "slate_roof", "rise": 6.5, "overhang": 1.0, "lean": (-0.6, 0.3), "twist": 6},
        "chimneys": [(-3.5, 2.5, 1.0, 5.0, "stone")],
        "door": {"x": -0.8, "swatch": "door_plum"},
        "porch": {"kind": "small", "x": -0.8, "width": 5.0, "depth": 2.8, "roof": "slate_roof"},
        "turret": {"x": 6.4, "y": -5.6, "r": 2.5, "h": 15.5, "siding": "rose_siding", "roof": "rust_shingle", "hat": 8.0, "lean": (0.3, 0.0), "hat_lean": (1.3, -0.4)},
    },
    # Saltbox leaner: the whole house leans and is held up by crooked beams.
    "CS_House_H": {
        "w": 14.0, "d": 11.0, "siding": "teal_plaster", "trim": "aged_cream", "seed": 8,
        "storeys": [
            {"h": 7.4, "lean": (1.0, 0.0), "front": [("round", -4.2), ("square", 4.4)], "shutters": "plum_trim", "sides": [(1, "keyhole", 0)]},
            {"h": 6.0, "lean": (1.2, -0.2), "twist": 3, "front": [("keyhole", -3.0), ("round", 2.8)], "back": [("square", 0)]},
        ],
        "roof": {"kind": "saltbox", "swatch": "ink_shingle", "rise": 6.5, "overhang": 1.0, "sag": 0.8, "skew": 0.7},
        "chimneys": [(-4.6, 2.4, 3.0, 5.5, "stone")],
        "door": {"x": 0.4, "swatch": "door_plum"},
        "porch": {"kind": "small", "x": 0.4, "width": 5.2, "depth": 3.0, "roof": "ink_shingle"},
        "prop": [-6.2],
        "finials": [(0.0, -2.0, -0.4)],
    },
    # Tower flank (west): narrow and tall with a twisted spire roof and arched windows.
    "CS_House_I": {
        "w": 10.0, "d": 10.0, "siding": "cream_siding", "trim": "plum_trim", "seed": 9, "frame": "plum_trim",
        "storeys": [
            {"h": 7.0, "front": [("arch", -2.4), ("arch", 2.4)], "sides": [(1, "arch", 0)]},
            {"h": 6.2, "grow": 0.4, "lean": (0.4, 0.3), "twist": 3, "front": [("round", 0.0)], "sides": [(-1, "round", 0)], "back": [("arch", 0)]},
        ],
        "roof": {"kind": "spire", "swatch": "teal_shingle", "rise": 11.0, "overhang": 0.9, "lean": (-1.2, 0.5), "twist": 16},
        "chimneys": [(3.0, 3.0, 1.0, 4.0, "brick")],
        "door": {"x": 0.0, "swatch": "door_plum"},
        "porch": {"kind": "stoop", "roof": "teal_shingle"},
        "finials": [(-1.2, 0.5, -0.2)],
    },
    # Tower flank (east): narrow front-gabled house with a little bell-cote.
    "CS_House_J": {
        "w": 10.0, "d": 11.0, "siding": "plum_siding", "trim": "aged_cream", "seed": 10,
        "storeys": [
            {"h": 7.2, "front": [("tall", -2.6), ("tall", 2.6)], "shutters": "sign_teal", "sides": [(-1, "square", 1.0)]},
            {"h": 5.6, "grow": 0.5, "lean": (-0.5, 0.0), "twist": -3, "front": [("round", 0.0)], "back": [("round", 0)]},
        ],
        "roof": {"kind": "steep", "ridge": "y", "swatch": "ink_shingle", "rise": 7.5, "overhang": 1.0, "sag": 0.4, "skew": -0.5},
        "chimneys": [(3.0, 3.5, 1.0, 5.0, "stone")],
        "door": {"x": 0.0, "swatch": "door_plum"},
        "porch": {"kind": "stoop", "roof": "ink_shingle"},
        "bellcote": True,
    },
    # Duplex: two halves, two doors, two front gables, mismatched colours.
    "CS_House_K": {
        "w": 16.0, "d": 11.0, "siding": "plum_siding", "trim": "aged_cream", "seed": 11,
        "storeys": [
            {"h": 7.4, "front": [("square", -5.4), ("round", -1.6), ("round", 1.6), ("square", 5.4)], "shutters": "teal_trim", "sides": [(1, "square", 0)]},
            {"h": 5.8, "grow": 0.4, "lean": (0.4, -0.1), "twist": 2, "front": [("keyhole", -4.0), ("keyhole", 4.0)], "back": [("round", -3), ("round", 3)]},
        ],
        "roof": {"kind": "gable", "swatch": "rust_shingle", "rise": 6.0, "overhang": 1.0, "sag": 1.0, "skew": 0.5},
        "dormers": [(-4.0, 1.4, 1.2), (4.0, 1.4, 1.0)],
        "chimneys": [(0.0, 1.0, 3.0, 4.5, "brick")],
        "door": {"x": -3.4, "swatch": "door_plum"},
        "door2": {"x": 3.4, "swatch": "sign_teal"},
        "porch": {"kind": "wrap", "depth": 2.8, "roof": "rust_shingle"},
    },
    # Plaza storefront (south-east): front gable over a bay display, teal awning, hanging sign.
    "CS_House_Store": {
        "w": 12.0, "d": 9.6, "siding": "violet_siding", "trim": "aged_cream", "seed": 12,
        "storeys": [
            {"h": 7.2, "front": [("display", 2.0, 0.48, True)], "sides": [(-1, "square", 0)]},
            {"h": 5.8, "grow": 0.6, "lean": (-0.4, -0.2), "siding": "mustard_siding", "front": [("square", -2.8), ("square", 2.8)], "shutters": "plum_trim", "boxes": True},
        ],
        "roof": {"kind": "steep", "ridge": "y", "swatch": "moss_shingle", "rise": 6.5, "overhang": 0.9, "sag": 0.4, "skew": 0.4},
        "chimneys": [(-3.6, 2.4, 3.0, 4.5, "brick")],
        "door": {"x": -3.8, "swatch": "door_plum"},
        "porch": {"kind": "stoop", "x": -3.8, "roof": "moss_shingle"},
        "awning": {"x": 2.0, "z": 6.6, "width": 6.2, "colors": ("awning_teal", "canvas_cream")},
        "sign": {"x": -6.1, "z": 7.8, "side": -1, "board": "awning_plum"},
        "finials": [(0.0, -4.9, -0.5)],
    },
}


def bellcote(a, x, y, z):
    for sx in (-1, 1):
        a.add(box(0.35, 0.35, 2.2), "dark_wood", (x + sx * 0.9, y, z + 1.1))
    slab, walls = _profile_roof([(-1.0, -0.1), (0, 0.9), (1.0, -0.1)], 2.4, overhang=0.3, sag=0.05, skew=0.1, thickness=0.2, cols=3)
    a.add(slab, "ink_shingle", (x, y, z + 2.2))
    bell = cyl(0.55, 0.25, 0.8, 12)
    a.add(bell, "bell_bronze", (x, y, z + 1.3))
    a.add(curl(0.2, 0.3, 0.06), "charcoal_iron", (x, y, z + 3.1))


# Wall cladding per storey (None = smooth plaster): clapboard courses or half-timber framing.
CLADDING = {
    "CS_House_C": [None, "timber"],
    "CS_House_D": ["clap", "clap", None],
    "CS_House_E": ["clap"],
    "CS_House_F": ["clap"],
    "CS_House_G": ["clap", "timber"],
    "CS_House_H": [None, "clap"],
    "CS_House_I": [None, "timber"],
    "CS_House_J": ["clap", "clap"],
    "CS_House_K": ["clap", "timber"],
    "CS_House_Store": [None, "timber"],
}


def build_houses():
    out = []
    for name, spec in VARIANTS.items():
        for storey, style in zip(spec["storeys"], CLADDING.get(name, [])):
            if style and "style" not in storey:
                storey["style"] = style
        a = build_house(name, spec)
        if spec.get("bellcote"):
            top = 1.0 + sum(s["h"] for s in spec["storeys"])
            bellcote(a, -0.5, -2.0, top + 6.6)
        out.append(a)
    return out
