"""Build the candle-10 MASTERED skin textures for one monster (background Blender only).

  blender -b --factory-startup art/blender/monsters/<m>/default/SS_<M>_Default.blend \
      --python tools/blender/skins/mastered/build_mastered.py -- <Monster>

Same pipeline as the Coin finishes (tools/blender/skins/build_finish.py) and the same UVs: the DEFAULT blend is opened
read only (never saved) and its mesh, UVs, rig and weights are not touched. Only the body Color (1024) and Roughness
(512) textures are authored, from the default's own painted textures, into
  art/textures/<m>/skins/mastered/SS_<M>_Skin_Mastered_Color.png and _Roughness.png
and the upload manifest is written by `node tools/skins/build-finish-templates.mjs --write-manifest-mastered`.
The look (night-gold / candle-gilt) lives in mastered_defs.py and mastered_lib.py.
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import finish_core as fc  # noqa: E402
import finish_lib as fl  # noqa: E402
import mastered_defs as md  # noqa: E402
import mastered_lib as ml  # noqa: E402
from finish_lib import mix, smooth  # noqa: E402


def mixp(base, color, amt):
    c = fl.hex_lin(color) if isinstance(color, str) else np.asarray(color)
    return base + (c - base) * np.clip(amt, 0, 1)[..., None]


def hband(H, hr):
    """Optional (h0, h1) restriction of a colour rule to a band of the normalised height."""
    if not hr:
        return 1.0
    h0, h1 = hr[0]
    return smooth(H, h0 - 0.01, h0 + 0.01) * smooth(H, h1 + 0.01, h1 - 0.01)


def main():
    fc.need_background()
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if not argv or argv[0] not in md.SPECS:
        raise SystemExit(f"usage: ... -- <{'|'.join(md.SPECS)}>")
    monster = argv[0]
    spec = md.SPECS[monster]
    key = monster.lower()
    if os.path.basename(bpy.data.filepath) != f"SS_{monster}_Default.blend":
        raise SystemExit(f"open art/blender/monsters/{key}/default/SS_{monster}_Default.blend (read only) as the base")
    body = fc.body_object(monster)
    base_dir = os.path.join(fc.REPO, "art", "textures", key, md.BASE_DIR.get(key, "default"))
    color_path = os.path.join(base_dir, f"SS_{monster}_Default_Color.png")
    rough_path = os.path.join(base_dir, f"SS_{monster}_Default_Roughness.png")
    before = fc.mesh_hash(body)

    tex = fc.read_png_raw(color_path)
    rough_tex = fc.read_png_raw(rough_path)
    S = tex.shape[0]
    px = S / 1024.0
    maps = fc.bake_geometry_maps(body, S)
    pos = maps["pos"].astype(np.float64)
    sel = pos.any(axis=-1)
    cov = maps["cov"]
    bbmin, bbsize = maps["bbmin"], maps["bbsize"]
    W = bbmin + pos * bbsize
    H = pos[..., 2]
    nrm = maps["nrm"].astype(np.float64)

    if os.environ.get("SS_DEBUG_DIR"):  # dump the baked UV-space maps for inspection
        dd = os.environ["SS_DEBUG_DIR"]
        a = np.ones((S, S, 4), dtype=np.float32)
        a[..., :3] = nrm * 0.5 + 0.5
        fc.write_png_raw(os.path.join(dd, f"{key}_nrm.png"), a)
        a[..., :3] = pos
        fc.write_png_raw(os.path.join(dd, f"{key}_pos.png"), a)
    old = fl.srgb_to_lin(tex[..., :3])
    selw = sel.astype(np.float64)
    ds = spec.get("denoise", 2)
    old_s = np.stack([ml.blur(old[..., c] * selw, ds) for c in range(3)], -1) / np.maximum(ml.blur(selw, ds), 1e-4)[..., None] if ds else old
    old_s = np.where(sel[..., None], old_s, old)
    lum = (old_s * np.array([0.2126, 0.7152, 0.0722])).sum(-1)
    lab = fl.to_oklab(old_s.reshape(-1, 3)).reshape(S, S, 3)
    lo, hi = np.percentile(lum[sel], 4), np.percentile(lum[sel], 96)
    tstruct = np.clip((ml.blur(lum, 1) - lo) / max(hi - lo, 1e-6), 0, 1)

    ink = ml.ink_base(old_s, spec["ink"])
    for hx, r, new, amt, *hr in spec.get("recolor", []):
        m = ml.near(lab, hx, r) * amt * hband(H, hr)
        ink = mixp(ink, fl.hex_lin(new)[None, None, :] * (0.55 + 0.9 * tstruct)[..., None], m)

    edge = ml.edge_mask(nrm, cov, px)
    rim = ml.rim_mask(lum, cov, px)
    G = 1.0 - (1.0 - edge * spec.get("edge", 0.0)) * (1.0 - rim * spec.get("rim", 0.0))
    for hx, r, amt, *hr in spec.get("gilt_colors", []):
        G = 1.0 - (1.0 - G) * (1.0 - ml.near(lab, hx, r) * amt * hband(H, hr))
    for l0, l1, amt, *hr in spec.get("gilt_lum", []):  # default lightness window -> gold (e.g. the lit wraps)
        Ls = lab[..., 0]
        G = 1.0 - (1.0 - G) * (1.0 - smooth(Ls, l0 - 0.03, l0) * smooth(Ls, l1 + 0.03, l1) * amt * hband(H, hr))
    for hx, r, lr, amt, *hr in spec.get("gilt_ab", []):  # hue/chroma match with a lightness window
        G = 1.0 - (1.0 - G) * (1.0 - ml.near_ab(lab, hx, r, lr) * amt * hband(H, hr))
    for z0, z1, amt in spec.get("gilt_height", []):  # (h0, h1, amount) full-width zones in normalised height
        G = 1.0 - (1.0 - G) * (1.0 - smooth(H, z0 - 0.01, z0 + 0.01) * smooth(H, z1 + 0.01, z1 - 0.01) * amt)
    for b in spec.get("bands", []):
        for dh in b.get("offsets", [0.0]):
            G = 1.0 - (1.0 - G) * (1.0 - ml.pinstripe(H, b["h"] + dh, b.get("w", 0.004)) * b.get("amt", 1.0))
    for hx, r, amt in spec.get("suppress", []):  # keep these default regions ink even where edge/rim would gild them
        G = G * (1.0 - ml.near(lab, hx, r) * amt)
    G = np.clip(G, 0, 1) * sel

    # gilt reads as metal by form: candle light from above (up-facing brighter), the default's painted structure and edges
    tg = np.clip(0.40 + 0.22 * (tstruct - 0.5) + 0.42 * nrm[..., 2] + 0.25 * edge + 0.15 * rim, 0, 1)
    gilt = ml.ramp(tg)
    rgb = ink * (1 - G[..., None]) + gilt * G[..., None]

    for hx, r, amt in spec.get("keep", []):  # e.g. a jewel keeps its own colour
        rgb = mixp(rgb, old_s * 0.85, ml.near(lab, hx, r) * amt * sel)

    # embossed candle-flame roundel(s)
    emb_all = np.zeros((S, S))
    inlay_all = np.zeros((S, S))
    for em in spec.get("flames", []):
        L = ml.emblem_layers(W, nrm, em, (bbmin, bbsize))
        shade = L["shade"]
        eg = ml.ramp(0.60 + 0.34 * shade)
        solid = np.maximum(L["outer"], L["ring"])
        rgb = mixp(rgb, eg, solid)
        rgb = mixp(rgb, fl.hex_lin(ml.INLAY_INK), L["inner"] * L["outer"])
        rgb = mixp(rgb, ml.ramp(0.90 + 0.10 * shade), L["core"])
        emb_all = np.maximum(emb_all, np.maximum(solid, L["core"]))
        inlay_all = np.maximum(inlay_all, L["inner"] * L["outer"] * (1 - L["core"]))

    out = tex.copy()
    sel3 = sel[..., None]
    out[..., :3] = np.where(sel3, fl.lin_to_srgb(np.clip(rgb, 0, 1)), tex[..., :3])
    out[..., 3] = 1.0

    # roughness: gilt is polished, the ink base keeps the default's matte structure, inlays stay matte
    Gt = np.maximum(G, emb_all * (1 - inlay_all))  # the dark flame inlay is not metal
    rs = rough_tex.shape[0]
    f = S // rs

    def pool(a):
        return a.reshape(rs, f, rs, f).mean(axis=(1, 3))

    Gs, Is = pool(Gt), pool(inlay_all)
    rough = rough_tex.copy()
    r0 = rough_tex[..., 0]
    r_new = r0 * 0.92 * (1 - Gs) + spec.get("gilt_rough", 0.30) * Gs
    r_new = r_new * (1 - Is) + 0.80 * Is
    rough[..., :3] = np.clip(r_new, 0.05, 1.0)[..., None]
    rough[..., 3] = 1.0

    # metalness: 1.0 on every gilt region (trims, claws, pinstripes, emblems), 0.0 elsewhere, anti-aliased by the 1024 -> 512 pool
    metal_hi = smooth(Gt, 0.30, 0.60) * sel
    Ms = pool(metal_hi)
    metal = rough_tex.copy()
    metal[..., :3] = np.clip(Ms, 0, 1)[..., None]
    metal[..., 3] = 1.0

    tex_dir = os.path.join(fc.REPO, "art", "textures", key, "skins", "mastered")
    os.makedirs(tex_dir, exist_ok=True)
    cpath = os.path.join(tex_dir, f"SS_{monster}_Skin_Mastered_Color.png")
    rpath = os.path.join(tex_dir, f"SS_{monster}_Skin_Mastered_Roughness.png")
    fc.write_png_raw(cpath, out)
    fc.write_png_raw(rpath, rough)
    mpath = os.path.join(tex_dir, f"SS_{monster}_Skin_Mastered_Metalness.png")
    fc.write_png_raw(mpath, metal)
    after = fc.mesh_hash(fc.body_object(monster))
    print("MASTERED", monster, "->", cpath, "| mesh unchanged:", before == after, "| gilt coverage %.1f%%" % (100 * float(Gt[sel].mean())))


if __name__ == "__main__":
    main()
