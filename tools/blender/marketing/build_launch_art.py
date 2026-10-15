"""SPOOKSIDE launch-art CANDIDATES (game icon and thumbnails), composed from the game's real Blender
assets. Background Blender only; it APPENDS from the source .blend files into a fresh factory
scene and never saves anything back (every source is read-only here):

  blender -b --factory-startup --python tools/blender/marketing/build_launch_art.py -- <piece> [--preview]

  <piece> = icon_A | icon_B | icon_C | thumb_keep_chaos | thumb_roster | thumb_mastery | thumb_yard
          | icons | thumbs | all

Real assets used (nothing is generated, nothing is copied):
  art/blender/objective/SPK_HeroPumpkin_v2.blend           the hero pumpkin (Lit Fuse = its emissive seams)
  art/blender/monsters/<m>/default/SS_<M>_Default_Anim.blend  the four default skins + their real actions
  art/blender/mastery/MasteryShrine.blend                  the Candle Moon shrine, candles, flame template
  art/blender/hub/HUB_Gate.blend                           the Hub gate
  art/blender/yard/YARD_Doors.blend, YARD_Props.blend      the Monster Hall doors and Yard props
  art/blender/firstknock/FK_Props.blend                    the First Knock door
  art/blender/environment/crooked_suburb/CS_Kit*.blend     the Crooked Suburb kit
  assets/ui/lettering/logo_spookside.png                   the SPOOKSIDE lettering (thumbnails only)

Render-only additions (not game assets, listed in Launch_Art_Notes.md): the sky gradient, a moon
disc, a ground plane under the kit tiles, light-only ability tints, volumetric haze and the
post pass (bloom, vignette, grade, the logo overlay).

Output: docs/marketing/launch-art/2026-10-15/<piece>.png (+ _review/ downscaled icon checks).
These are private candidates. Nothing here uploads or publishes anything.
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
import spooky_rig  # noqa: E402

ART = os.path.join(REPO, "art", "blender")
TEX = os.path.join(REPO, "art", "textures")
LOGO = os.path.join(REPO, "assets", "ui", "lettering", "logo_spookside.png")
OUT = os.path.join(REPO, "docs", "marketing", "launch-art", "2026-10-15")
REVIEW = os.path.join(OUT, "_review")
RAW = os.path.join(REVIEW, "raw")
PREVIEW = "--preview" in sys.argv

CARRY_OFFSET = (0.0, 4.5, 0.0)  # Config.CARRY_OFFSET, Roblox root space

# Palette (sRGB 0..1): art bible §1/§5 world palette.
INK = (0.05, 0.035, 0.08)
PLUM = (0.20, 0.10, 0.27)
TEAL = (0.10, 0.30, 0.33)
MOONLIGHT = (0.62, 0.72, 1.0)
CANDLE = (1.0, 0.72, 0.38)
CREAM = (1.0, 0.86, 0.66)
SIGNAL = {  # gameplay signal colours (art bible §5), used here only as light tints
    "werewolf": (1.0, 0.22, 0.16),
    "witch": (0.95, 0.25, 0.85),
    "ghost": (0.30, 0.95, 1.0),
    "skeleton": (1.0, 0.85, 0.25),
}
LIT_FUSE = {  # src/shared/Objective/PumpkinVisual.luau LOOKS analogs (build_hero_pumpkin_v2.STATES)
    "Normal": (0.0, (1.0, 0.55, 0.18), 0),
    "Lit": (0.45, (1.0, 0.58, 0.2), 10),
    "Hot": (1.3, (1.0, 0.4, 0.1), 32),
    "NearPop": (3.0, (1.0, 0.24, 0.06), 75),
}


def lin(c):
    return tuple(max(0.0, x) ** 2.2 for x in c)


# ------------------------------------------------------------------------------------------------
# Scene
# ------------------------------------------------------------------------------------------------


def reset(res_x, res_y, samples=64):
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 50 if PREVIEW else 100
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    ee = scene.eevee
    for attr, value in (("taa_render_samples", 16 if PREVIEW else samples), ("use_raytracing", True),
                        ("use_shadows", True), ("volumetric_end", 260.0), ("volumetric_tile_size", "4"),
                        ("use_volumetric_shadows", True), ("shadow_ray_count", 2), ("shadow_step_count", 8),
                        ("fast_gi_method", "GLOBAL_ILLUMINATION"), ("shadow_pool_size", "1024")):
        try:
            setattr(ee, attr, value)
        except (AttributeError, TypeError):
            pass
    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    looks = [i.identifier for i in bpy.types.ColorManagedViewSettings.bl_rna.properties["look"].enum_items]
    for want in ("AgX - Punchy", "Punchy"):
        if want in looks:
            scene.view_settings.look = want
            break
    return scene


def world(top=INK, horizon=PLUM, glow=TEAL, strength=1.0, haze=0.0, haze_color=(0.55, 0.5, 0.75)):
    """Sky: ink at the zenith, plum toward the horizon with a teal band; optional volumetric haze."""
    w = bpy.data.worlds.new("LA_Sky")
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(coord.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    els = ramp.color_ramp.elements
    els[0].position = 0.42
    els[0].color = (*lin(glow), 1)
    mid = els.new(0.52)
    mid.color = (*lin(horizon), 1)
    els[1].position = 0.85
    els[1].color = (*lin(top), 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    nt.links.new(bg.outputs[0], out.inputs["Surface"])
    if haze > 0:
        vol = nt.nodes.new("ShaderNodeVolumePrincipled")
        vol.inputs["Density"].default_value = haze
        vol.inputs["Color"].default_value = (*lin(haze_color), 1)
        vol.inputs["Anisotropy"].default_value = 0.35
        nt.links.new(vol.outputs[0], out.inputs["Volume"])
    bpy.context.scene.world = w
    return w


def emission_mat(name, rgb, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*lin(rgb), 1)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def matte(name, rgb, rough=0.9):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*lin(rgb), 1)
    bsdf.inputs["Roughness"].default_value = rough
    return mat


def ground(rgb=(0.09, 0.07, 0.12), size=600):
    mesh = bpy.data.meshes.new("LA_Ground")
    s = size / 2
    mesh.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    mesh.materials.append(matte("M_LA_Ground", rgb, 0.95))
    obj = bpy.data.objects.new("LA_Ground", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _radial(nt, centre, radius, stops):
    """Object-space radial ramp: stops = [(pos, rgb)] from the centre (0) to `radius` (1)."""
    coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Location"].default_value = (-centre[0] / radius, -centre[1] / radius, -centre[2] / radius)
    mapping.inputs["Scale"].default_value = (1 / radius, 1 / radius, 1 / radius)
    grad = nt.nodes.new("ShaderNodeTexGradient")
    grad.gradient_type = "SPHERICAL"
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], grad.inputs["Vector"])
    nt.links.new(grad.outputs["Fac"], ramp.inputs["Fac"])
    els = ramp.color_ramp.elements
    # Gradient SPHERICAL is 1 at the centre, 0 at radius: stops are given centre-out.
    stops = sorted(((1 - p, c) for p, c in stops), key=lambda s: s[0])
    els[0].position, els[0].color = stops[0][0], (*lin(stops[0][1]), 1)
    els[1].position, els[1].color = stops[-1][0], (*lin(stops[-1][1]), 1)
    for p, c in stops[1:-1]:
        e = els.new(p)
        e.color = (*lin(c), 1)
    return ramp


def studio(subject=(0, 0, 3), back_y=14, glow=(0.30, 0.14, 0.36), edge=(0.035, 0.025, 0.06),
           floor_near=(0.16, 0.11, 0.2), strength=1.0, glow_at=None, radius=16):
    """An icon cyc: a radial-glow back card and a floor that fades to ink, so no horizon line
    reads at 50 px. Render-only."""
    s = 80
    card = bpy.data.meshes.new("LA_Back")
    card.from_pydata([(-s, 0, -5), (s, 0, -5), (s, 0, s), (-s, 0, s)], [], [(0, 1, 2, 3)])
    mat = bpy.data.materials.new("M_LA_Back")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = strength
    g = glow_at or (subject[0], subject[2] + 1.5)
    ramp = _radial(nt, (g[0], 0, g[1]), radius, [(0.0, glow), (0.55, tuple((a + b) / 2 for a, b in zip(glow, edge))), (1.0, edge)])
    # The card fades to the floor's far colour at its foot, so the floor/card seam never reads.
    coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    rng = nt.nodes.new("ShaderNodeMapRange")
    rng.inputs["From Min"].default_value = 0.0
    rng.inputs["From Max"].default_value = max(2.0, subject[2] * 0.9)
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = (0.0005, 0.0004, 0.001, 1)
    nt.links.new(coord.outputs["Object"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], rng.inputs["Value"])
    nt.links.new(rng.outputs["Result"], mix.inputs["Factor"])
    nt.links.new(ramp.outputs["Color"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    card.materials.append(mat)
    obj = bpy.data.objects.new("LA_Back", card)
    obj.location = (0, back_y, 0)
    obj.visible_shadow = False
    bpy.context.scene.collection.objects.link(obj)
    fl = bpy.data.meshes.new("LA_Floor")
    fl.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    fm = bpy.data.materials.new("M_LA_Floor")
    fm.use_nodes = True
    bsdf = next(n for n in fm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.85
    r2 = _radial(fm.node_tree, (subject[0], subject[1], 0), back_y * 0.75, [(0.0, floor_near), (0.6, edge), (1.0, (0.0, 0.0, 0.0))])
    fm.node_tree.links.new(r2.outputs["Color"], bsdf.inputs["Base Color"])
    fl.materials.append(fm)
    f = bpy.data.objects.new("LA_Floor", fl)
    bpy.context.scene.collection.objects.link(f)
    return obj, f


def moon_disc(at, radius, rgb=(0.92, 0.93, 1.0), strength=2.2, face=None):
    """A flat emissive disc in the sky (render-only backdrop, never a game asset)."""
    mesh = bpy.data.meshes.new("LA_Moon")
    n = 64
    verts = [(0, 0, 0)] + [(radius * math.cos(2 * math.pi * i / n), 0, radius * math.sin(2 * math.pi * i / n)) for i in range(n)]
    faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(emission_mat("M_LA_Moon", rgb, strength))
    obj = bpy.data.objects.new("LA_Moon", mesh)
    obj.location = at
    bpy.context.scene.collection.objects.link(obj)
    if face is not None:
        aim(obj, face, track="NEG_Y")
    obj.visible_shadow = False
    return obj


def aim(obj, target, track="NEG_Z"):
    d = Vector(target) - obj.location
    # Cameras and lights point -Z with +Y up (no roll); the moon disc points -Y with +Z up.
    obj.rotation_euler = d.to_track_quat("-Z" if track == "NEG_Z" else "-Y", "Y" if track == "NEG_Z" else "Z").to_euler()


def camera(loc, target, lens=35, shift=(0, 0), dof=None):
    data = bpy.data.cameras.new("LA_Cam")
    data.lens = lens
    data.shift_x, data.shift_y = shift
    data.clip_end = 1000
    cam = bpy.data.objects.new("LA_Cam", data)
    cam.location = loc
    bpy.context.scene.collection.objects.link(cam)
    aim(cam, target)
    if dof:
        data.dof.use_dof = True
        data.dof.focus_distance = (Vector(target) - Vector(loc)).length if dof[0] is None else dof[0]
        data.dof.aperture_fstop = dof[1]
    bpy.context.scene.camera = cam
    return cam


def light(kind, loc, energy, rgb, target=None, size=1.0, spot=None, shadow=True, name="LA_Light"):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = tuple(min(1.0, c) for c in rgb)
    if kind == "AREA":
        data.size = size
    elif kind in ("POINT", "SPOT"):
        data.shadow_soft_size = size
    elif kind == "SUN":
        data.angle = math.radians(size)
    if kind == "SPOT" and spot:
        data.spot_size = math.radians(spot)
        data.spot_blend = 0.6
    try:
        data.use_shadow = shadow
    except AttributeError:
        pass
    obj = bpy.data.objects.new(name, data)
    obj.location = loc
    bpy.context.scene.collection.objects.link(obj)
    if target is not None:
        aim(obj, target)
    return obj


def sun(rot_deg, energy, rgb, angle=3.0):
    obj = light("SUN", (0, 0, 30), energy, rgb, size=angle, name="LA_Sun")
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    return obj


# ------------------------------------------------------------------------------------------------
# Real assets
# ------------------------------------------------------------------------------------------------


def remap_images():
    """Point every texture at this checkout's art/textures (the .blend files store absolute paths
    to the main checkout or relative ones that break when appended)."""
    for img in bpy.data.images:
        if img.source != "FILE" or not img.filepath:
            continue
        norm = img.filepath.replace("\\", "/")
        idx = norm.rfind("textures/")
        if idx < 0:
            continue
        cand = os.path.join(TEX, *norm[idx + len("textures/"):].split("/"))
        if os.path.exists(cand) and os.path.normcase(bpy.path.abspath(img.filepath)) != os.path.normcase(cand):
            img.filepath = cand
            img.reload()


def append(rel, names=None, actions=False):
    path = os.path.join(ART, rel)
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        wanted = [n for n in src.objects if names is None or n in names]
        dst.objects = list(wanted)
        if actions:
            dst.actions = list(src.actions)
    objs = {}
    for name, obj in zip(wanted, dst.objects):
        if obj is None:
            continue
        bpy.context.scene.collection.objects.link(obj)
        objs[name] = obj
    remap_images()
    bpy.context.view_layer.update()  # fresh appends have stale matrix_world until evaluated
    acts = [a for a in dst.actions if a is not None] if actions else []
    return objs, acts


RIG = spooky_rig.load_rig()
_action_cache = {}


def _actions(rel):
    if rel not in _action_cache:
        with bpy.data.libraries.load(os.path.join(ART, rel), link=False) as (src, dst):
            dst.actions = list(src.actions)
        _action_cache[rel] = [a for a in dst.actions if a is not None]
    return _action_cache[rel]


def monster(key, action=None, frame=0, loc=(0, 0, 0), rz=0.0, scale=1.0):
    """A default skin from its animation file, posed on a frame of one of its real actions."""
    title = key.capitalize()
    # The mesh and rig come from the shipping skin file (its UVs match the current painted
    # textures; the _Anim copy's witch UVs predate the last texture bake); the actions come from
    # the _Anim file, on the same contract rig.
    objs, _ = append(f"monsters/{key}/default/SS_{title}_Default.blend")
    acts = _actions(f"monsters/{key}/default/SS_{title}_Default_Anim.blend")
    rig = objs[f"SS_{title}_Default_Rig"]
    if action:
        act = next(a for a in acts if a.name.endswith("_" + action))
        rig.animation_data_create()
        rig.animation_data.action = act
        slots = getattr(act, "slots", None)
        if slots and getattr(rig.animation_data, "action_slot", None) is None:
            rig.animation_data.action_slot = slots[0]
        bpy.context.scene.frame_set(int(frame))
        basis = {pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones}
        rig.animation_data.action = None
        for pb in rig.pose.bones:
            pb.matrix_basis = basis[pb.name]
    rig.location = loc
    rig.rotation_euler = (0, 0, math.radians(rz))
    rig.scale = (scale, scale, scale)
    for o in objs.values():
        if o.type == "EMPTY":
            o.hide_render = True
    bpy.context.view_layer.update()
    return rig, objs


def carry_point(rig):
    local = spooky_rig.to_blender(RIG, CARRY_OFFSET)
    return rig.matrix_world @ local


def socket(objs, name):
    bpy.context.view_layer.update()
    return objs[name].matrix_world.translation.copy()


def pumpkin(loc, rz=0.0, scale=1.0, state="Normal", tilt=(0.0, 0.0)):
    objs, _ = append("objective/SPK_HeroPumpkin_v2.blend")
    body = next(o for n, o in objs.items() if n.endswith("_Body"))
    stem = next(o for n, o in objs.items() if n.endswith("_Stem"))
    base = stem.location.copy()
    mat = body.data.materials[0].copy()
    body.data = body.data.copy()
    body.data.materials[0] = mat
    stem.parent = body
    stem.matrix_parent_inverse.identity()
    stem.location = base
    body.location = loc
    body.rotation_euler = (math.radians(tilt[0]), math.radians(tilt[1]), math.radians(rz))
    body.scale = (scale, scale, scale)
    strength, tint, energy = LIT_FUSE[state]
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Emission Strength"].default_value = strength
    rgb = [n for n in mat.node_tree.nodes if n.type == "RGB"]
    if rgb:
        rgb[0].outputs[0].default_value = (*tint, 1.0)
    if energy:
        # The in-game Lit Fuse light sits inside the pumpkin; here it must not be shadowed by the
        # pumpkin's own shell, or the warm spill on the carrier disappears.
        light("POINT", Vector(loc), energy * 8 * scale, (1.0, 0.5, 0.2), size=1.2 * scale, shadow=False,
              name="LA_PumpkinGlow")
    return body, stem


KIT2 = "environment/crooked_suburb/CS_Kit2.blend"
KIT1 = "environment/crooked_suburb/CS_Kit.blend"
_kit_cache = {}


def kit(name, loc, rz=0.0, scale=1.0, src=KIT2):
    """One Crooked Suburb kit piece. The kit files hold each piece once; later uses copy it."""
    key = (src, name)
    if key not in _kit_cache:
        objs, _ = append(src, names=[name])
        _kit_cache[key] = objs[name]
        obj = objs[name]
    else:
        obj = _kit_cache[key].copy()
        bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (0, 0, math.radians(rz))
    obj.scale = (scale, scale, scale)
    return obj


def kit_emissive_boost(factor):
    """The kit atlas's emissive (windows, lamp glass) as authored, raised for the night key art."""
    for mat in bpy.data.materials:
        if not mat.name.startswith("M_CS_Kit") or not mat.use_nodes:
            continue
        bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is not None and bsdf.inputs["Emission Strength"].is_linked is False:
            bsdf.inputs["Emission Strength"].default_value *= factor


def flame_at(template, tip, scale=1.0, big=False):
    """Mastery flame template copies (outer + core), as the shrine's own review renders do."""
    made = []
    flame = emission_mat("M_LA_Flame", (1.0, 0.62, 0.25), 4.0)
    core = emission_mat("M_LA_FlameCore", (1.0, 0.9, 0.65), 8.0)
    s = scale * (1.25 if big else 1.0)
    for mat, k, dz in ((flame, 1.0, 0.0), (core, 0.55, 0.01)):
        f = template.copy()
        f.data = template.data.copy()
        f.data.materials.clear()
        f.data.materials.append(mat)
        f.location = tip + Vector((0, -0.02 if k < 1 else 0, dz))
        f.scale = (s * k, s * k, s * k * (1.1 if k < 1 else 1))
        f.hide_render = False
        f.visible_shadow = False
        bpy.context.scene.collection.objects.link(f)
        made.append(f)
    return made


# ------------------------------------------------------------------------------------------------
# Post: bloom, grade, vignette, logo (numpy over the rendered PNG)
# ------------------------------------------------------------------------------------------------


def _box(a, r, axis):
    n = a.shape[axis]
    pad = [(0, 0)] * a.ndim
    pad[axis] = (r + 1, r)
    c = np.cumsum(np.pad(a, pad, mode="edge"), axis=axis)
    hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
    lo = np.take(c, np.arange(0, n), axis=axis)
    return (hi - lo) / (2 * r + 1)


def blur(a, r):
    r = max(1, int(r))
    for _ in range(3):
        a = _box(_box(a, r, 0), r, 1)
    return a


def load_rgba(path):
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape(h, w, 4)[::-1].copy()  # top-down


def save_rgb(arr, path):
    h, w = arr.shape[:2]
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(arr[..., :3], 0, 1)
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=False)
    img.pixels.foreach_set(rgba[::-1].ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def resize(arr, w, h):
    """Area-average downscale (or bilinear-ish upscale) through Blender's own image scaler."""
    hh, ww = arr.shape[:2]
    img = bpy.data.images.new("LA_tmp", ww, hh, alpha=True, float_buffer=True)
    img.pixels.foreach_set(arr[::-1].astype(np.float32).ravel())
    img.scale(w, h)
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape(h, w, 4)[::-1].copy()


def logo_over(arr, cx, cy, width, shadow=True):
    """The SPOOKSIDE lettering (assets/ui/lettering) centred at (cx, cy) in pixels."""
    logo = load_rgba(LOGO)
    lh, lw = logo.shape[:2]
    w = int(width)
    h = int(lh * w / lw)
    logo = resize(logo, w, h)
    x0, y0 = int(cx - w / 2), int(cy - h / 2)
    H, W = arr.shape[:2]
    if shadow:  # a soft ink drop so it sits on bright and dark areas alike
        pad = 40
        sh = np.zeros((h + 2 * pad, w + 2 * pad), dtype=np.float32)
        sh[pad:pad + h, pad:pad + w] = logo[..., 3]
        sh = blur(sh, 10) * 0.75
        sx0, sy0 = x0 - pad, y0 - pad + 8
        ys, xs = slice(max(0, sy0), min(H, sy0 + sh.shape[0])), slice(max(0, sx0), min(W, sx0 + sh.shape[1]))
        sub = sh[ys.start - sy0:ys.stop - sy0, xs.start - sx0:xs.stop - sx0, None]
        arr[ys, xs, :3] = arr[ys, xs, :3] * (1 - sub) + np.array(INK) * sub
    ys, xs = slice(max(0, y0), min(H, y0 + h)), slice(max(0, x0), min(W, x0 + w))
    sub = logo[ys.start - y0:ys.stop - y0, xs.start - x0:xs.stop - x0]
    a = sub[..., 3:4]
    arr[ys, xs, :3] = arr[ys, xs, :3] * (1 - a) + sub[..., :3] * a
    return arr


def post(raw, out, bloom=0.45, threshold=0.72, vignette=0.38, lift=0.0, warm=0.0, logo=None, size=None):
    a = load_rgba(raw)[..., :3]
    H, W = a.shape[:2]
    lum = a @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    bright = a * (np.clip((lum - threshold) / (1 - threshold), 0, 1)[..., None])
    scale = W / 1920.0
    glow = blur(bright, 6 * scale) * 0.6 + blur(bright, 22 * scale) * 0.8 + blur(bright, 60 * scale) * 0.9
    a = 1 - (1 - a) * (1 - np.clip(glow * bloom, 0, 1))
    if warm:
        a = a * np.array([1 + warm, 1 + warm * 0.35, 1 - warm * 0.4], dtype=np.float32)
    if lift:
        a = a + lift * np.array(PLUM, dtype=np.float32) * (1 - a)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    d = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2) / math.sqrt(2)
    v = 1 - vignette * np.clip((d - 0.35) / 0.65, 0, 1) ** 1.6
    a = a * v[..., None]
    if logo:
        a = logo_over(a, logo[0] * W, logo[1] * H, logo[2] * W)
    if size and (W, H) != size:
        rgba = np.ones((H, W, 4), dtype=np.float32)
        rgba[..., :3] = a
        a = resize(rgba, size[0], size[1])[..., :3]
    save_rgb(a, out)
    return a


def render(name):
    os.makedirs(RAW, exist_ok=True)
    scene = bpy.context.scene
    path = os.path.join(RAW, name + ("_preview" if PREVIEW else "") + ".png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def final_path(name):
    os.makedirs(OUT, exist_ok=True)
    return os.path.join(OUT, name + ("_preview" if PREVIEW else "") + ".png")


# ------------------------------------------------------------------------------------------------
# Icons (rendered 1024 square, delivered 512)
# ------------------------------------------------------------------------------------------------


def icon_review(name, arr):
    """Downscaled checks: 64 px and 50 px, and a 4x nearest-neighbour blow-up of the 64 px."""
    os.makedirs(REVIEW, exist_ok=True)
    rgba = np.ones(arr.shape[:2] + (4,), dtype=np.float32)
    rgba[..., :3] = arr[..., :3]
    for px in (64, 50):
        small = resize(rgba, px, px)
        save_rgb(small, os.path.join(REVIEW, f"{name}_{px}px.png"))
        if px == 64:
            save_rgb(np.repeat(np.repeat(small, 4, 0), 4, 1), os.path.join(REVIEW, f"{name}_64px_x4.png"))


def icon_A():
    """The Werewolf carrying the Lit Fuse pumpkin overhead (the real Carry pose and carry point),
    seen from low: the pumpkin and the wolf's face are the two big shapes."""
    reset(1024, 1024, samples=96)
    world(top=(0.04, 0.03, 0.07), horizon=(0.22, 0.11, 0.30), glow=(0.12, 0.30, 0.34), strength=1.0)
    studio(subject=(0, 0, 5), back_y=16, glow=(0.13, 0.32, 0.36), edge=(0.03, 0.02, 0.05), radius=13,
           glow_at=(0.3, 7.6))
    rig, objs = monster("werewolf", "Carry", 30, loc=(0, 0, 0), rz=-6)
    pumpkin(carry_point(rig), rz=-20, state="NearPop")
    camera((1.1, -8.2, 4.6), (0.0, 0, 5.5), lens=32)
    light("AREA", (5, -6, 6), 900, CREAM, target=(0, 0, 4), size=4)  # warm key
    light("AREA", (0.4, -3.6, 4.6), 260, (1.0, 0.6, 0.3), target=(0, -0.8, 4.4), size=1.5)  # warm fill on the face
    light("AREA", (-5, 6, 9), 2400, MOONLIGHT, target=(0, 0, 5), size=4)  # cool rim
    light("AREA", (5, 5, 6), 1600, SIGNAL["werewolf"], target=(0, 0, 4.5), size=3)  # pounce-red rim
    raw = render("icon_A")
    arr = post(raw, final_path("icon_A"), bloom=0.55, threshold=0.62, vignette=0.42, size=(512, 512))
    icon_review("icon_A", arr)


def icon_B():
    """The Ghost (the thief) peeking over the hero pumpkin, big carved eyes, curl tail."""
    reset(1024, 1024, samples=96)
    world(top=(0.03, 0.05, 0.08), horizon=(0.09, 0.22, 0.26), glow=(0.20, 0.10, 0.27), strength=1.0)
    studio(subject=(0, 0, 3), back_y=14, glow=(0.32, 0.15, 0.40), edge=(0.03, 0.025, 0.06), radius=12,
           glow_at=(0.0, 4.5))
    rig, objs = monster("ghost", "Idle", 24, loc=(0.3, 1.4, -0.4), rz=6)
    pumpkin((-0.2, -2.0, 1.25), rz=20, state="Lit")
    camera((-0.5, -8.8, 3.6), (0, 0, 3.2), lens=46)
    light("AREA", (-5, -6, 7), 900, CREAM, target=(0, 0, 3), size=4)
    light("AREA", (5, 6, 7), 1600, SIGNAL["ghost"], target=(0, 0, 3.5), size=4)
    light("AREA", (-5, 5, 6), 900, (0.75, 0.55, 1.0), target=(0, 0, 3.5), size=4)
    light("POINT", (0, -3.5, 0.6), 100, CANDLE, size=0.6)
    raw = render("icon_B")
    arr = post(raw, final_path("icon_B"), bloom=0.5, threshold=0.65, vignette=0.42, size=(512, 512))
    icon_review("icon_B", arr)


def icon_C():
    """The Witch's crooked hat over the pumpkin, crescent eyes, casting hand raised; moon behind."""
    reset(1024, 1024, samples=96)
    world(top=(0.04, 0.03, 0.07), horizon=(0.24, 0.10, 0.28), glow=(0.10, 0.26, 0.30), strength=1.0)
    studio(subject=(0, 0, 3.5), back_y=16, glow=(0.12, 0.30, 0.34), edge=(0.03, 0.02, 0.05), radius=13,
           glow_at=(0.0, 6.0))
    rig, objs = monster("witch", "HexGust", 26, loc=(0, 1.4, 0), rz=-10)
    pumpkin((1.6, -1.6, 1.25), rz=10, state="Lit")
    moon_disc((-0.6, 15.5, 7.6), 5.0, strength=1.8)
    camera((1.0, -9.8, 2.9), (0.2, 0, 4.0), lens=38)
    light("AREA", (5, -6, 7), 1300, CREAM, target=(0, 0, 3), size=4)
    light("AREA", (-5, 6, 8), 2600, MOONLIGHT, target=(0, 0, 4.5), size=4)
    light("AREA", (5, 5, 6), 1600, SIGNAL["witch"], target=(0, 0, 4.5), size=3)
    light("POINT", (0.5, -4, 0.6), 100, CANDLE, size=0.6)
    raw = render("icon_C")
    arr = post(raw, final_path("icon_C"), bloom=0.5, threshold=0.65, vignette=0.42, size=(512, 512))
    icon_review("icon_C", arr)


# ------------------------------------------------------------------------------------------------
# Thumbnails (1920 x 1080)
# ------------------------------------------------------------------------------------------------


def suburb_backdrop(z_moon=(16, 120, 46)):
    """Crooked Suburb street behind the plaza: houses, bell tower, trees, woods; lamps with pools."""
    kit("CS_PlazaPaving", (0, 2, 0.01))
    kit("CS_House_D", (-30, 34, 0), rz=8)
    kit("CS_House_G", (-11, 44, 0), rz=-4)
    kit("CS_BellTower2", (14, 52, 0), rz=-10)
    kit("CS_House_C", (33, 34, 0), rz=-12)
    kit("CS_Tree_Dead", (-21, 24, 0), rz=40)
    kit("CS_Tree_Pine", (27, 52, 0))
    kit("CS_Tree_Pine", (-40, 54, 0), rz=30)
    kit("CS_WoodsBackdrop", (0, 85, 0))
    kit("CS_WoodsBackdrop", (-60, 75, 0), rz=20)
    kit("CS_WoodsBackdrop", (60, 75, 0), rz=-20)
    for x, y, rz in ((-17, 10, 0), (18, 9, 0)):
        kit("CS_LampDouble", (x, y, 0), rz=rz)
        light("POINT", (x, y - 0.5, 8.6), 900, CANDLE, size=0.6, name="LA_Lamp")
    kit("CS_StringLights", (0, 22, 0))
    kit("CS_PumpkinRow", (-12, 18, 0), rz=10)
    kit("CS_HayBales", (13, 19, 0), rz=-20)
    kit("CS_LeafPile", (-6, -9, 0.02))
    moon_disc(z_moon, 11, strength=2.0, face=(0, -20, 5))


def thumb_keep_chaos():
    """KEEP CHAOS: the Werewolf runs the Lit Fuse pumpkin overhead; the Witch casts, the Ghost
    dives and the Skeleton rattles in pursuit, on the Crooked Suburb plaza."""
    reset(1920, 1080, samples=64)
    world(top=(0.03, 0.025, 0.06), horizon=(0.20, 0.10, 0.27), glow=(0.10, 0.28, 0.32), strength=1.0, haze=0.006)
    ground((0.08, 0.06, 0.11))
    suburb_backdrop()
    kit_emissive_boost(2.0)
    # Facing: rz = 0 faces the camera (-Y); +rz turns the face toward +X.
    ww, wobjs = monster("werewolf", "Carry", 20, loc=(-1.2, -1.0, 0), rz=-12)
    pumpkin(carry_point(ww), rz=-20, state="NearPop")
    wi, wiobjs = monster("witch", "HexGust", 14, loc=(-6.4, -4.2, 0), rz=34)
    gh, ghobjs = monster("ghost", "Phase", 12, loc=(7.4, 1.0, 2.2), rz=-42)
    sk, skobjs = monster("skeleton", "Run", 6, loc=(4.2, -4.6, 0), rz=-34)
    camera((0.4, -21.0, 3.6), (0.4, -2.0, 4.9), lens=28)
    sun((52, 0, 205), 1.4, MOONLIGHT, angle=2)  # moon key
    light("AREA", (6, -10, 9), 1800, CREAM, target=(0, 0, 4), size=6)  # warm key on the cast
    light("AREA", (-6, 10, 10), 2400, MOONLIGHT, target=(0, 0, 4), size=6)  # cool rim
    light("POINT", socket(wiobjs, "SS_VFX_Cast"), 500, SIGNAL["witch"], size=0.4)
    light("POINT", socket(ghobjs, "SS_VFX_Core"), 350, SIGNAL["ghost"], size=0.8)
    light("POINT", socket(skobjs, "SS_VFX_Core"), 300, SIGNAL["skeleton"], size=0.8)
    raw = render("thumb_keep_chaos")
    post(raw, final_path("thumb_keep_chaos"), bloom=0.5, threshold=0.66, vignette=0.4,
         logo=(0.5, 0.115, 0.36))


def thumb_roster():
    """MONSTER ROSTER: the four launch monsters in their ability poses before the Hub gate,
    each rimmed in its gameplay signal colour."""
    reset(1920, 1080, samples=64)
    world(top=(0.03, 0.025, 0.06), horizon=(0.18, 0.09, 0.25), glow=(0.10, 0.25, 0.30), strength=0.9, haze=0.004)
    ground((0.07, 0.055, 0.10))
    gate, _ = append("hub/HUB_Gate.blend")
    for o in gate.values():
        o.location = o.location + Vector((0, 20, 0))
    kit("CS_PlazaPaving", (0, 4, 0.01))
    kit("CS_WoodsBackdrop", (0, 60, 0))
    kit_emissive_boost(2.5)
    moon_disc((0, 120, 40), 12, strength=1.6, face=(0, -20, 5))
    picks = (
        ("werewolf", "Pounce", 4, (-9.0, -1.0, 0), 12),
        ("witch", "HexGust", 6, (-3.0, 1.5, 0), -4),
        ("ghost", "Phase", 10, (3.0, 1.0, 0.6), -10),
        ("skeleton", "Rattle", 6, (9.0, -1.0, 0), -22),
    )
    for key, act, frame, loc, rz in picks:
        rig, objs = monster(key, act, frame, loc=loc, rz=rz)
        c = Vector(loc) + Vector((0, 0, 3.2))
        light("AREA", c + Vector((0, 6, 3)), 900, SIGNAL[key], target=c, size=3, name="LA_Rim_" + key)
    pumpkin((0.0, -5.0, 1.25), rz=-15, state="Lit")
    camera((0, -27, 4.6), (0, 0, 4.6), lens=34)
    light("AREA", (0, -14, 12), 2200, CREAM, target=(0, 0, 3), size=10)
    light("AREA", (0, -18, 4.5), 700, (0.85, 0.8, 1.0), target=(0, 0, 4), size=14)  # face fill
    light("AREA", (0, 14, 12), 1400, MOONLIGHT, target=(0, 0, 4), size=10)
    raw = render("thumb_roster")
    post(raw, final_path("thumb_roster"), bloom=0.45, threshold=0.68, vignette=0.4, logo=(0.5, 0.11, 0.34))


def thumb_mastery():
    """MASTERY: the Candle Moon shrine with the Witch on the dais; seven candles lit, three to go."""
    reset(1920, 1080, samples=64)
    world(top=(0.03, 0.025, 0.06), horizon=(0.16, 0.08, 0.22), glow=(0.08, 0.20, 0.24), strength=0.8)
    studio(subject=(0, 0, 6), back_y=12, glow=(0.12, 0.30, 0.34), edge=(0.04, 0.025, 0.06), radius=22,
           glow_at=(0.25, 7.4), floor_near=(0.14, 0.09, 0.17))
    objs, _ = append("mastery/MasteryShrine.blend")
    template = objs["MASTERY_Flame"]
    template.hide_render = True
    objs["MASTERY_Wick"].hide_render = True
    moon = objs["MASTERY_MoonGlass"]
    moon.data.materials.clear()
    moon.data.materials.append(emission_mat("M_LA_MoonGlass", (0.86, 0.87, 0.98), 1.6))
    wax_lit = matte("M_LA_WaxLit", (0.96, 0.88, 0.74), 0.45)
    wax_unlit = matte("M_LA_WaxUnlit", (0.67, 0.68, 0.77), 0.5)
    lit = 7
    for i in range(1, 11):
        body = objs["MASTERY_Candle%02d" % i]
        body.data.materials.clear()
        body.data.materials.append(wax_lit if i <= lit else wax_unlit)
        tip = socket(objs, "Candle%02d_FlameSocket" % i)
        if i <= lit:
            flame_at(template, tip, big=i in (5, 10))
            light("POINT", tip + Vector((0, -0.3, 0.35)), 60 if i != 5 else 90, CANDLE, size=0.15, name="LA_Candle")
    for o in objs.values():
        if o.type == "EMPTY":
            o.hide_render = True
    stand = socket(objs, "MonsterStand")
    rig, mobjs = monster("witch", "Idle", 20, loc=stand, rz=-8)
    camera((3.0, -21.0, 5.0), (0.2, 0, 5.4), lens=38)
    light("AREA", (0.2, 3.5, 7.5), 300, MOONLIGHT, target=(0, 0, 3.5), size=5)  # moon through the glass
    light("AREA", (-7, -6, 8), 500, CREAM, target=(0, 0, 3), size=5)
    light("AREA", (6, 4, 5), 500, SIGNAL["witch"], target=(0, 0, 4), size=3)
    sun((60, 0, 200), 0.6, MOONLIGHT)
    raw = render("thumb_mastery")
    post(raw, final_path("thumb_mastery"), bloom=0.55, threshold=0.62, vignette=0.45, logo=(0.82, 0.1, 0.26))


def thumb_yard():
    """THE YARD / FIRST KNOCK: the Monster Hall doors, one open on its monster; the knock door
    and the candle path; the starter journey before the Hub."""
    reset(1920, 1080, samples=64)
    world(top=(0.03, 0.025, 0.06), horizon=(0.20, 0.10, 0.27), glow=(0.10, 0.28, 0.32), strength=1.0, haze=0.005)
    ground((0.08, 0.06, 0.11))
    doors, _ = append("yard/YARD_Doors.blend", names=[
        "YARD_Door_Werewolf_Frame", "YARD_Door_Werewolf_Leaf", "YARD_Door_Witch_Frame", "YARD_Door_Witch_Leaf",
        "YARD_Door_Ghost_Frame", "YARD_Door_Ghost_Leaf", "YARD_Door_Skeleton_Frame", "YARD_Door_Skeleton_Leaf"])
    # The authored row is x = -21, -7, 7, 21 (the Monster Hall spaces them 18 apart); the
    # thumbnail closes it up to 10.5 apart and stages the outer doors a little back.
    for key, x, nx, y, rz in (("Werewolf", -21, -15.5, 3, 10), ("Witch", -7, -5.2, 0, 3),
                              ("Ghost", 7, 5.2, 0, -3), ("Skeleton", 21, 15.5, 3, -10)):
        frame = doors[f"YARD_Door_{key}_Frame"]
        leaf = doors[f"YARD_Door_{key}_Leaf"]
        pivot = Matrix.Translation((nx, y, 0)) @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Translation((-x, 0, 0))
        for o in (frame, leaf):
            o.matrix_world = pivot @ o.matrix_world
        if key == "Ghost":  # SELECTED: the leaf open on a warm interior
            hinge = leaf.matrix_world.translation.copy()
            leaf.matrix_world = Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(-96), 4, "Z") @ Matrix.Translation(-hinge) @ leaf.matrix_world
            light("AREA", Vector((nx, y + 2.5, 4.5)), 900, CANDLE, target=(nx, y - 4, 3), size=3, name="LA_DoorGlow")
        else:
            light("POINT", Vector((nx, y - 2.5, 8.5)), 220, CANDLE, size=0.3, name="LA_DoorLamp")
    kit("CS_BellTower2", (2, 60, 0), rz=-8)
    kit("CS_House_E", (-34, 40, 0), rz=12)
    kit("CS_House_H", (36, 42, 0), rz=-14)
    kit("CS_WoodsBackdrop", (0, 90, 0))
    kit("CS_Path_Cobble", (0, -8, 0.02), rz=90)
    kit("CS_Path_Cobble", (0, -18, 0.02), rz=90)
    kit("CS_StringLights", (0, 14, 0))
    kit_emissive_boost(2.0)
    props, _ = append("yard/YARD_Props.blend", names=["YARD_Candle_Wax", "YARD_Candle_FlameCup"])
    wax, cup = props["YARD_Candle_Wax"], props["YARD_Candle_FlameCup"]
    flame = emission_mat("M_LA_YardFlame", (1.0, 0.68, 0.3), 6.0)
    cup.data.materials.clear()
    cup.data.materials.append(flame)
    base_w, base_c = wax.location.copy(), cup.location.copy()
    for i, (x, y) in enumerate(((-4.5, -6), (4.5, -6), (-4.5, -12), (4.5, -12), (-4.5, -18), (4.5, -18))):
        for src, base in ((wax, base_w), (cup, base_c)):
            o = src if i == 0 else src.copy()
            if i:
                bpy.context.scene.collection.objects.link(o)
            o.location = Vector((x, y, base.z))
        light("POINT", (x, y - 0.2, 1.8), 45, CANDLE, size=0.15, name="LA_PathCandle")
    gh, ghobjs = monster("ghost", "Idle", 30, loc=(5.2, -3.2, 0.3), rz=-12)
    ww, _ = monster("werewolf", "Idle", 10, loc=(-12.8, -3.0, 0), rz=16)
    wi, _ = monster("witch", "Idle", 40, loc=(-5.2, -3.6, 0), rz=8)
    sk, _ = monster("skeleton", "Idle", 50, loc=(12.8, -3.0, 0), rz=-16)
    camera((0, -31, 5.0), (0, 0, 5.4), lens=33)
    sun((55, 0, 195), 1.2, MOONLIGHT, angle=2)
    light("AREA", (0, -18, 12), 1600, CREAM, target=(0, 0, 3), size=10)
    light("AREA", (0, 16, 14), 1800, MOONLIGHT, target=(0, 0, 4), size=12)
    light("POINT", socket(ghobjs, "SS_VFX_Core"), 200, SIGNAL["ghost"], size=0.8)
    raw = render("thumb_yard")
    post(raw, final_path("thumb_yard"), bloom=0.5, threshold=0.66, vignette=0.42, logo=(0.5, 0.105, 0.32))


PIECES = {
    "icon_A": icon_A,
    "icon_B": icon_B,
    "icon_C": icon_C,
    "thumb_keep_chaos": thumb_keep_chaos,
    "thumb_roster": thumb_roster,
    "thumb_mastery": thumb_mastery,
    "thumb_yard": thumb_yard,
}
GROUPS = {"icons": ["icon_A", "icon_B", "icon_C"],
          "thumbs": ["thumb_keep_chaos", "thumb_roster", "thumb_mastery", "thumb_yard"]}
GROUPS["all"] = GROUPS["icons"] + GROUPS["thumbs"]


def main():
    if not bpy.app.background:
        raise SystemExit("build_launch_art.py: run in background Blender only (blender -b --factory-startup)")
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = [a for a in args if not a.startswith("--")] or ["all"]
    todo = []
    for n in names:
        todo += GROUPS.get(n, [n])
    for n in todo:
        _kit_cache.clear()
        PIECES[n]()
        print("LAUNCH ART DONE", n)


if __name__ == "__main__":
    main()
