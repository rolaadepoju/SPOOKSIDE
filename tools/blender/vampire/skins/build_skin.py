"""Vampire skin variant: repaint the approved default on its own UVs (background Blender only).

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default.blend \
      --python tools/blender/vampire/skins/build_skin.py -- <VelvetMoth|CurtainCall>

Opens the DEFAULT skin blend read-only (it is never saved: the result goes to a NEW file,
art/blender/vampire/skins/Vampire_<Variant>.blend) and keeps the mesh, UVs, rig, weights and sockets byte for byte.
Only the paint changes:
  1. the default's vertex colours "Col" are translated region by region to the variant palette (skins/skin_defs.py)
  2. the same hi-res (2x Catmull-Clark) paint shader, AO and roughness bake as the default is re-run on the
     existing UVs with the variant hair colours and a per-variant 3D detail hook (hand-placed painted details)
  3. the Eyes texture is the default's, untouched (eyelights are a separate cosmetic category)
Writes SS_Vampire_<Variant>_Color.png (1024), _Roughness.png (512), _Eyes.png (256) to
art/blender/vampire/skins/export/ and the new blend. Object names stay SS_Vampire_Default_* on purpose: the
runtime finds the body by `MonsterCatalog.vampire.presentation.skinBody` and the animation rig by the bone names.
"""

import os
import shutil
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
VAMP = os.path.abspath(os.path.join(HERE, ".."))
sys.path.insert(0, VAMP)
sys.path.insert(0, HERE)
import bake_vampire as bk  # noqa: E402
import skin_defs as sd  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
OUT_DIR = os.path.join(REPO, "art", "blender", "vampire", "skins")
EXPORT_DIR = os.path.join(OUT_DIR, "export")
DEFAULT_EYES = os.path.join(REPO, "art", "blender", "monsters", "vampire", "default", "export", "SS_Vampire_Default_Eyes.png")


# ---- Oklab (linear sRGB in and out) ------------------------------------------------------------------------


def to_oklab(rgb):
    rgb = np.asarray(rgb, dtype=np.float64)
    m1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929], [0.2119034982, 0.6806995451, 0.1073969566], [0.0883024619, 0.2817188376, 0.6299787005]])
    m2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468], [1.9779984951, -2.4285922050, 0.4505937099], [0.0259040371, 0.7827717662, -0.8086757660]])
    return np.cbrt(rgb @ m1.T) @ m2.T


def from_oklab(lab):
    lab = np.asarray(lab, dtype=np.float64)
    m2i = np.array([[1.0, 0.3963377774, 0.2158037573], [1.0, -0.1055613458, -0.0638541728], [1.0, -0.0894841775, -1.2914855480]])
    m1i = np.array([[4.0767416621, -3.3077115913, 0.2309699292], [-1.2684380046, 2.6097574011, -0.3413193965], [-0.0041960863, -0.7034186147, 1.7076147010]])
    return np.clip(((lab @ m2i.T) ** 3) @ m1i.T, 0.0, 1.0)


def lin(hex_):
    return bk.r5.hex_to_linear(hex_)[:3]


# ---- palette remap of the vertex colours ---------------------------------------------------------------------


def remap_col(body, regions):
    me = body.data
    part, mi = me.attributes["part"].data, me.attributes["mi"].data
    names = {v: k for k, v in sd.PART_ID.items()}
    col = me.color_attributes["Col"]
    n = len(col.data)
    flat = np.zeros(n * 4, dtype=np.float32)
    col.data.foreach_get("color", flat)
    rgba = flat.reshape(n, 4).astype(np.float64)
    key = np.empty(n, dtype=object)
    for poly in me.polygons:
        k = f"{names[part[poly.index].value]}:{mi[poly.index].value}"
        for li in poly.loop_indices:
            key[li] = k
    out = rgba.copy()
    # Regions of one part can share loops' colours (the collar blends its outer and inner colour by normal), so a
    # part with several regions is mapped by a soft assignment: each loop takes the translation of the nearby old
    # medians in Oklab, weighted by distance, which keeps those blends smooth in the new palette.
    by_part: dict = {}
    for k in regions:
        by_part.setdefault(k.split(":")[0], []).append(k)
    for pname, ks in by_part.items():
        psel = np.array([x is not None and x.split(":")[0] == pname for x in key])
        lab = to_oklab(rgba[psel, :3])
        olds, news = [], []
        for k in ks:
            sel = np.array([x == k for x in key])
            if not sel.any():
                print("REMAP: no loops for", k)
                continue
            old = np.median(rgba[sel, :3], axis=0)
            olds.append(to_oklab(old))
            news.append(to_oklab(lin(regions[k])))
            print(f"REMAP {k}: {int(sel.sum())} loops, old median {np.round(old, 3)} -> {regions[k]}")
        d = np.stack([np.linalg.norm(lab - o, axis=1) for o in olds], axis=1)
        e = (d / 0.11) ** 2
        w = np.exp(-(e - e.min(axis=1, keepdims=True)))  # stable softmax: the nearest median always has weight 1
        w = w / w.sum(axis=1, keepdims=True)
        def soft(delta):  # tame extreme deltas (the teal glow, amber highlights) so the new hue stays in gamut
            c = np.linalg.norm(delta[:, 1:], axis=1, keepdims=True)
            k = np.tanh(c / 0.05) * 0.05 / np.maximum(c, 1e-9)
            return np.concatenate([delta[:, :1], delta[:, 1:] * k], axis=1)

        shifted = sum(w[:, i : i + 1] * (news[i] + soft(lab - olds[i])) for i in range(len(olds)))
        shifted[:, 0] = np.clip(shifted[:, 0], 0.0, 1.0)
        m2i = np.array([[1.0, 0.3963377774, 0.2158037573], [1.0, -0.1055613458, -0.0638541728], [1.0, -0.0894841775, -1.2914855480]])
        m1i = np.array([[4.0767416621, -3.3077115913, 0.2309699292], [-1.2684380046, 2.6097574011, -0.3413193965], [-0.0041960863, -0.7034186147, 1.7076147010]])
        for _ in range(12):  # gamut map: pull chroma toward grey until every channel is inside [0, 1]
            raw = ((shifted @ m2i.T) ** 3) @ m1i.T
            bad = ((raw < 0) | (raw > 1)).any(axis=1)
            if not bad.any():
                break
            shifted[bad, 1:] *= 0.85
        out[psel, :3] = from_oklab(shifted)
    col.data.foreach_set("color", out.astype(np.float32).ravel())


# ---- per-variant 3D detail hooks (painted into the hi-res bake) ---------------------------------------------


def region_mask(g, name_attr, value, width=0.5):
    """1 where the face attribute `name_attr` equals `value` (part / mi are per-face ints)."""
    a = g.node("ShaderNodeAttribute", attribute_name=name_attr).outputs["Fac"]
    d = g.math("ABSOLUTE", g.math("SUBTRACT", a, float(value)))
    return g.smooth(d, width, width * 0.4)


def detail_velvet_moth(g, lit, ctx):
    """Moth-wing eyespots on the back of the capelet: a copper ring, an ink centre, a bone dot."""
    cape0 = g.math("MULTIPLY", region_mask(g, "part", sd.PART_ID["cape"]), region_mask(g, "mi", 0))
    back = g.smooth(ctx["y"], 0.2, 0.7)  # only the back of the capelet (the front is hidden by the arms)
    for sx in (1.0, -1.0):
        dx = g.math("SUBTRACT", ctx["x"], 0.78 * sx)
        dz = g.math("SUBTRACT", ctx["z"], 2.6)
        d = g.math("POWER", g.math("ADD", g.math("MULTIPLY", dx, dx), g.math("MULTIPLY", dz, dz)), 0.5)
        m = g.math("MULTIPLY", cape0, back)
        ring = g.math("MULTIPLY", g.smooth(d, 0.42, 0.36), g.smooth(d, 0.2, 0.26))
        lit = g.mix(lit, lin("#B2704A"), g.math("MULTIPLY", g.math("MULTIPLY", ring, m), 0.9))
        core = g.smooth(d, 0.24, 0.16)
        lit = g.mix(lit, lin("#2D282F"), g.math("MULTIPLY", g.math("MULTIPLY", core, m), 0.92))
        dot = g.smooth(d, 0.09, 0.05)
        lit = g.mix(lit, lin("#E2D7C2"), g.math("MULTIPLY", g.math("MULTIPLY", dot, m), 0.95))
    # wing-dust dapple on the bone collar: soft cells, a touch darker and warmer, never a hard pattern
    collar0 = g.math("MULTIPLY", region_mask(g, "part", sd.PART_ID["collar"]), region_mask(g, "mi", 0))
    tc = g.node("ShaderNodeTexCoord")
    vor = g.node("ShaderNodeTexVoronoi", voronoi_dimensions="3D", feature="F1")
    vor.inputs["Scale"].default_value = 9.0
    g.nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
    cell = g.smooth(vor.outputs["Distance"], 0.1, 0.32)
    lit = g.mix(lit, lin("#CFC2A6"), g.math("MULTIPLY", g.math("MULTIPLY", cell, collar0), 0.3))
    return lit


def detail_curtain_call(g, lit, ctx):
    """Bone pinstripes on the coat, starlit dust on the capelet, a gilt rim along the capelet hem."""
    nt = g.nt
    coat = region_mask(g, "part", sd.PART_ID["coat"])
    ang = g.math("ARCTAN2", ctx["y"], ctx["x"])
    stripe = g.math("COSINE", g.math("MULTIPLY", ang, 22.0))
    line = g.smooth(stripe, 0.9, 0.975)
    fade = g.smooth(ctx["z"], 1.2, 1.8)  # the stripes thin out toward the hem scallops
    lit = g.mix(lit, lin("#9CA6C4"), g.math("MULTIPLY", g.math("MULTIPLY", line, coat), g.math("MULTIPLY", fade, 0.55)))
    cape0 = g.math("MULTIPLY", region_mask(g, "part", sd.PART_ID["cape"]), region_mask(g, "mi", 0))
    tc = g.node("ShaderNodeTexCoord")
    vor = g.node("ShaderNodeTexVoronoi", voronoi_dimensions="3D", feature="F1")
    vor.inputs["Scale"].default_value = 7.0
    nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
    star = g.smooth(vor.outputs["Distance"], 0.085, 0.03)
    lit = g.mix(lit, lin("#E4D9BD"), g.math("MULTIPLY", g.math("MULTIPLY", star, cape0), 0.9))
    rim = g.math("MULTIPLY", cape0, g.smooth(ctx["z"], 2.42, 2.28))
    lit = g.mix(lit, lin("#D2B87E"), g.math("MULTIPLY", rim, 0.8))
    return lit


def detail_special_handling(g, lit, ctx):
    """Envelope security-tint lines on the capelet lining, a cream strapping tape with oxblood ticks round the coat, a
    circular special-handling stamp (double ring and a centre dot) on the back of the capelet."""
    cape1 = g.math("MULTIPLY", region_mask(g, "part", sd.PART_ID["cape"]), region_mask(g, "mi", 1))
    wave = g.math("SINE", g.math("MULTIPLY", g.math("ADD", ctx["x"], ctx["z"]), 40.0))
    line = g.smooth(wave, 0.55, 0.85)
    lit = g.mix(lit, lin("#2C3A66"), g.math("MULTIPLY", g.math("MULTIPLY", line, cape1), 0.6))
    coat = region_mask(g, "part", sd.PART_ID["coat"])
    dz = g.math("ABSOLUTE", g.math("SUBTRACT", ctx["z"], 2.85))
    tape = g.math("MULTIPLY", g.smooth(dz, 0.11, 0.085), coat)
    lit = g.mix(lit, lin("#D8CBA8"), g.math("MULTIPLY", tape, 0.95))
    ang = g.math("ARCTAN2", ctx["y"], ctx["x"])
    tick = g.smooth(g.math("COSINE", g.math("MULTIPLY", ang, 26.0)), 0.78, 0.9)
    lit = g.mix(lit, lin("#70343C"), g.math("MULTIPLY", g.math("MULTIPLY", tape, tick), 0.9))
    cape0 = g.math("MULTIPLY", region_mask(g, "part", sd.PART_ID["cape"]), region_mask(g, "mi", 0))
    back = g.smooth(ctx["y"], 0.2, 0.7)
    dx = ctx["x"]
    dzs = g.math("SUBTRACT", ctx["z"], 2.55)
    d = g.math("POWER", g.math("ADD", g.math("MULTIPLY", dx, dx), g.math("MULTIPLY", dzs, dzs)), 0.5)
    m = g.math("MULTIPLY", cape0, back)
    ring1 = g.math("MULTIPLY", g.smooth(d, 0.64, 0.6), g.smooth(d, 0.54, 0.58))
    ring2 = g.math("MULTIPLY", g.smooth(d, 0.42, 0.38), g.smooth(d, 0.33, 0.37))
    dot = g.smooth(d, 0.12, 0.08)
    mark = g.math("MAXIMUM", g.math("MAXIMUM", ring1, ring2), dot)
    lit = g.mix(lit, lin("#D8CBA8"), g.math("MULTIPLY", g.math("MULTIPLY", mark, m), 0.9))
    return lit


DETAILS = {"VelvetMoth": detail_velvet_moth, "CurtainCall": detail_curtain_call, "SpecialHandling": detail_special_handling}


# ---- the bake --------------------------------------------------------------------------------------------------


def main():
    if not bpy.app.background:
        raise SystemExit("build_skin.py: run in background Blender only")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if not argv or argv[0] not in sd.VARIANTS:
        raise SystemExit(f"usage: ... -- <{'|'.join(sd.VARIANTS)}>")
    tag = argv[0]
    var = sd.VARIANTS[tag]
    src = os.path.basename(bpy.data.filepath)
    if src != "SS_Vampire_Default.blend":
        raise SystemExit("open art/blender/monsters/vampire/default/SS_Vampire_Default.blend (read only) as the base")
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bk.TEX_DIR = EXPORT_DIR
    for k, v in var.get("rough", {}).items():
        bk.ROUGH[k] = v
    real_save = bk.save_png
    bk.save_png = lambda name, px, size, linear=False: real_save(name.replace("Default", tag), px, size, linear)

    body = bpy.data.objects["SS_Vampire_Default_Body"]
    eyes = bpy.data.objects["SS_Vampire_Default_Eyes"]
    remap_col(body, var["regions"])
    for o in (body, eyes):
        o.data.materials.clear()
    hi = bk.subdivided_copy(body)
    print("HI-RES part ids", sorted(set(int(a.value) for a in hi.data.attributes["part"].data)))
    hi.data.materials.append(
        bk.hi_material(lin(var["hair_lo"]), lin(var["hair_hi"]), lin(var["hair_strand"]), lin(var["hair_sheen"]), DETAILS[tag])
    )
    target = bk.new_image("color_raw", 1024)
    body.data.materials.append(bk.low_target_material(target))
    color = bk.bake_to(body, target, "EMIT", samples=8, selected=hi)
    body.data.materials.clear()
    bpy.data.objects.remove(hi, do_unlink=True)
    world = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = world
    ao_big = bk.bake_ao(body, 0.75, 96)
    ao_tight = bk.bake_ao(body, 0.16, 96)
    shade = (0.42 + 0.58 * ao_big[..., :1]) * (0.74 + 0.26 * ao_tight[..., :1])
    color[..., :3] *= shade
    rgb = bk.to_srgb(color[..., :3])
    color = np.concatenate([np.clip(rgb, 0, 1), np.ones_like(color[..., :1])], axis=-1)
    color_img = bk.save_png("SS_Vampire_Default_Color", color, 1024)
    rough_img = bk.bake_roughness(body, 512)
    eyes_path = os.path.join(EXPORT_DIR, f"SS_Vampire_{tag}_Eyes.png")
    shutil.copyfile(DEFAULT_EYES, eyes_path)
    eye_img = bpy.data.images.load(eyes_path)
    body.data.materials.append(bk.final_material(f"M_Vampire_{tag}_Body", color_img, rough_img))
    eyes.data.materials.append(bk.final_material(f"M_Vampire_{tag}_Eyes", eye_img, emissive=True))
    for m in [m for m in bpy.data.materials if m.name.startswith("SS_Bake") or m.name.startswith("M_Vampire_Default")]:
        bpy.data.materials.remove(m)
    for i in [i for i in bpy.data.images if i.name.endswith("_raw") or "Default" in i.name]:
        bpy.data.images.remove(i)
    out = os.path.join(OUT_DIR, var["blend"])
    assert os.path.abspath(out) != os.path.abspath(bpy.data.filepath)
    bpy.ops.wm.save_as_mainfile(filepath=out)
    print("SKIN", tag, "->", out)


if __name__ == "__main__":
    main()
