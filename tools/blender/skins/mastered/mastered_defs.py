"""Per-monster MASTERED specs (pure data, no bpy). See mastered_lib.py / build_mastered.py for what each key does.

Shared rules (art bible section 5, docs/art/skins/MASTERED_SKINS.md): ink-dark base that keeps the monster's own
structure; warm antique gold (never flat yellow) on trim regions, pinstripes and one or two embossed candle-flame
roundels; no emissive, no noise; eyes/face/glow textures stay the default's; UVs are the default's.

ink: gain/off/gamma on Oklab lightness, ck = chroma kept, tint = (a, b) Oklab ink tint pulled into the shadows.
Colour rules take hex colours of the DEFAULT texture (Oklab radius r) and an optional (h0, h1) band of normalised height:
  recolor    (hex, r, new_hex, amount[, (h0, h1)])   repaint a default region in a flat-ish new colour that keeps its light
  gilt_colors(hex, r, amount[, (h0, h1)])             lightness+chroma match -> gold
  gilt_ab    (hex, r_ab, (L0, L1), amount[, (h0, h1)]) hue/chroma match inside a lightness window -> gold
  gilt_height[(h0, h1, amount)]                       full-width gold zones
  bands      [dict(h=, offsets=[...], w=, amt=)]      horizontal pinstripes
  keep       (hex, r, amount)                         restore the default colour (e.g. a jewel)
  edge, rim  0..1                                     gold on geometric edges / on the default's painted rim light
  flames     [dict(fx, fz, s, face, ring, lean, y)]   embossed candle-flame roundels (bbox fractions)
"""

# the folder under art/textures/<m>/ that holds the default Color/Roughness the default blend was baked from
BASE_DIR = {"gargoyle": "rigready"}


def ink(**kw):
    d = dict(gain=0.72, off=0.05, gamma=2.0, ck=0.36, tint=(0.012, -0.024))
    d.update(kw)
    return d


SPECS = {
    "Werewolf": dict(
        ink=ink(),
        recolor=[("#CCB99C", 0.07, "#4A3A28", 0.9, (0.30, 0.80))],
        gilt_colors=[("#CCB99C", 0.07, 1.0, (0.0, 0.40)), ("#867C6C", 0.05, 1.0, (0.0, 0.38))],
        gilt_ab=[("#5A5864", 0.015, (0.15, 0.80), 0.95)],  # the cool-grey spikes, ear tufts and back plate
        flames=[dict(fz=0.58, s=0.17, face="front", ring=False), dict(fz=0.46, s=0.13, face="back", ring=False)],
    ),
    "Witch": dict(
        ink=ink(ck=0.5, tint=(-0.004, -0.030)),
        gilt_ab=[("#5F2D50", 0.02, (0.2, 0.6), 0.95), ("#D2C9B5", 0.02, (0.55, 1.0), 0.9)],
        edge=0.5,
        flames=[dict(fx=0.55, fz=0.28, s=0.20, face="front", ring=False), dict(fz=0.30, s=0.20, face="back", ring=False)],
    ),
    "Ghost": dict(
        ink=ink(gain=0.44, ck=0.45, tint=(0.016, -0.040)),
        bands=[
            dict(h=0.10, offsets=[-0.014, 0.0, 0.014], w=0.0035),
            dict(h=0.20, offsets=[0.0], w=0.005),
            dict(h=0.335, offsets=[-0.012, 0.0, 0.012], w=0.0035),
        ],
        gilt_height=[(0.0, 0.02, 1.0)],
        flames=[dict(fz=0.70, s=0.17, face="back", ring=True), dict(fz=0.20, s=0.09, face="front", ring=False)],
    ),
    "Skeleton": dict(
        # cream bone stays the main surface; gold only on joints (edges), the crown ridge and the flames
        ink=ink(gain=1.0, off=0.0, gamma=1.0, ck=1.0, tint=(0.0, 0.0)),
        edge=0.75,
        gilt_height=[(0.955, 1.0, 1.0)],
        flames=[
            dict(fz=0.86, s=0.10, face="back", ring=False),
            dict(fz=0.50, s=0.07, face="front", ring=False),
        ],
    ),
    "Mummy": dict(
        ink=ink(gain=0.45, ck=0.25, tint=(0.016, -0.030)),
        gilt_lum=[(0.80, 1.0, 0.95)],
        keep=[("#2E8480", 0.06, 1.0)],
        flames=[dict(fz=0.36, s=0.15, face="front", ring=False), dict(fz=0.46, s=0.14, face="back", ring=False)],
    ),
    "Patchwork": dict(
        ink=ink(),
        recolor=[("#E5C699", 0.08, "#6B5A44", 0.9, (0.0, 0.85))],
        gilt_colors=[("#957C5F", 0.05, 0.9, (0.0, 0.7)), ("#FFDBA3", 0.06, 0.9, (0.0, 0.7))],
        gilt_height=[(0.93, 1.0, 1.0)],
        bands=[dict(h=0.45, offsets=[-0.012, 0.012], w=0.004)],
        flames=[dict(fz=0.34, s=0.15, face="front", ring=False), dict(fz=0.36, s=0.15, face="back", ring=False)],
    ),
    "Scarecrow": dict(
        ink=ink(ck=0.45),
        recolor=[("#CEAA74", 0.07, "#5E4E36", 0.9, (0.60, 1.0))],
        gilt_colors=[("#CEAA74", 0.07, 1.0, (0.0, 0.58)), ("#9B7D53", 0.06, 0.9, (0.0, 0.7)), ("#CEAA74", 0.07, 1.0, (0.89, 1.0))],
        flames=[dict(fz=0.52, s=0.12, face="front", ring=False), dict(fz=0.52, s=0.12, face="back", ring=False)],
    ),
    "Gargoyle": dict(
        ink=ink(ck=0.45),
        gilt_colors=[("#CCBBA7", 0.06, 1.0, (0.0, 0.20)), ("#CCBBA7", 0.06, 1.0, (0.72, 1.0))],
        gilt_ab=[("#E8B66A", 0.05, (0.55, 1.0), 1.0)],  # the default's own crack lines, kintsugi
        flames=[
            dict(fz=0.34, s=0.18, face="front", ring=False),
            dict(fx=0.27, fz=0.52, s=0.13, face="back", ring=False),
            dict(fx=0.73, fz=0.52, s=0.13, face="back", ring=False),
        ],
    ),
    "Slime": dict(
        ink=ink(gain=0.64, ck=0.6, tint=(0.010, -0.040)),
        keep=[("#141729", 0.08, 1.0), ("#2A1D3D", 0.06, 1.0)],  # the painted mouth stays readable
        gilt_height=[(0.92, 1.0, 1.0)],
        bands=[dict(h=0.14, offsets=[-0.010, 0.010], w=0.004)],
        flames=[dict(fz=0.40, s=0.14, face="front", ring=True), dict(fz=0.45, s=0.20, face="back", ring=False)],
    ),
    "Vampire": dict(
        ink=ink(ck=0.5, tint=(0.016, -0.034)),
        gilt_ab=[("#D9AE35", 0.05, (0.5, 1.0), 1.0)],  # the default's own gold trim, brought up to gilt
        flames=[dict(fz=0.33, s=0.12, face="front", ring=False), dict(fz=0.40, s=0.16, face="back", ring=False)],
    ),
}
