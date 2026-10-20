"""Pumpkin skins v1: three cosmetic coats for the hero pumpkin v2. Background Blender only:

  blender -b --factory-startup --python tools/blender/objective/build_pumpkin_skins.py
  blender -b --factory-startup --python tools/blender/objective/build_pumpkin_skins.py -- --only tallow

They reuse build_hero_pumpkin_v2.py's geometry unchanged (same body, same crooked stem, same leaf,
same UV layout and triangle budget, so the silhouette, the carry volume, the StemBase pivot and
the Lit Fuse seams are the hero pumpkin's own) and repaint the ONE material: colour, roughness
and the emissive mask. Rules: docs/content/PUMPKIN_AND_SOCIAL_COSMETICS.md section 1.2 (the
openings and the seams glow in the objective's orange, nothing on the stem reads as a wick, candle
or flame, no clock or number, mid-to-dark shells or pale shells with a dark carved rim) and the
art bible (Midnight Paper & Ink: hand-made, a little crooked, never generic).

  Tallow      a candle-wax pumpkin: cream tallow poured over the shell, frozen drips running down
              from the shoulders, pooled wax round a plain waxy stem (no wick), grooves burnt
              amber-brown so the seams glow through the wax.
  Inkwell     an ink-black shell with bone-cream pen line art (lobe contours, shoulder hatching,
              wet ink drips), a crooked carved face whose openings take the Lit Fuse glow.
  Patchwork   stitched quilt cloth: every lobe its own mended fabric (gingham, dots, stripes,
              weave), darned seams with the fuse glowing between the stitches, two sewn-on buttons
              and a twine-cuffed stem.

Writes (per skin):
  art/blender/objective/SPK_PumpkinSkin_<Name>.blend          (source, LFS)
  art/textures/objective/SPK_PumpkinSkin_<Name>_*.png         (colour, roughness, emissive mask; LFS)
  art/blender/objective/export/SPK_PumpkinSkin_<Name>.fbx     (Body + Stem, the upload file)
  docs/art/reference/pumpkins/<Name>_*.png                    (review renders; LFS)
  assets/objective/pumpkin_skins.json                         (validation + import manifest)
"""

import importlib
import json
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
H = importlib.import_module("build_hero_pumpkin_v2")
K = H.K

EXPORT_DIR = os.path.join(REPO, "art", "blender", "objective", "export")
REVIEW_DIR = os.path.join(REPO, "docs", "art", "reference", "pumpkins")
BLEND_DIR = os.path.join(REPO, "art", "blender", "objective")
MANIFEST = os.path.join(REPO, "assets", "objective", "pumpkin_skins.json")

TEX = H.TEX
BODY_U = H.BODY_U
STUD_PER_LOBE = 1.17  # about 9.4 studs of equator over eight lobes
STUD_PER_T = 5.0  # about the arc length from the south pole to the north pole

SKINS = [
    # key, display name, runtime template (ReplicatedStorage.ObjectiveArt.<template>)
    ("tallow", "Tallow", "PumpkinSkin_Tallow"),
    ("inkwell", "Inkwell", "PumpkinSkin_Inkwell"),
    ("patchwork", "Patchwork", "PumpkinSkin_Patchwork"),
]


def lin(rgb):
    return H.srgb_to_linear(rgb)


def smooth(e0, e1, x):
    return H.smoothstep(e0, e1, x)


def box_blur(a, r):
    """Separable box blur by cumulative sums (edge-clamped); r in pixels."""
    if r <= 0:
        return a
    out = a.astype(np.float32)
    for axis in (0, 1):
        pad = [(0, 0)] * out.ndim
        pad[axis] = (r + 1, r)
        padded = np.pad(out, pad, mode="edge")
        c = np.cumsum(padded, axis=axis, dtype=np.float64)
        n = out.shape[axis]
        hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
        lo = np.take(c, np.arange(0, n), axis=axis)
        out = ((hi - lo) / (2 * r + 1)).astype(np.float32)
    return out


class Fields:
    """UV-space fields for the body strip: lobe, position in the lobe, height, stud coordinates and
    the angle round the pumpkin (0 = front, -Y)."""

    def __init__(self):
        vs = (np.arange(TEX) + 0.5) / TEX
        us = (np.arange(TEX) + 0.5) / TEX
        self.U, self.V = np.meshgrid(us, vs)
        self.body = self.U < BODY_U + 0.006
        lobe_f = np.clip(self.U / BODY_U * H.LOBES, 0, H.LOBES - 1e-6)
        self.k = np.floor(lobe_f).astype(int)
        self.s = lobe_f - self.k
        self.p = H.lobe_profile(self.k, self.s)
        self.gf = 1 - self.p
        self.t = self.V
        self.x = lobe_f * STUD_PER_LOBE  # studs round the equator
        self.y = self.t * STUD_PER_T  # studs up the pumpkin
        grooves = np.asarray(H.GROOVES)
        wobble = np.asarray(H.GROOVE_WOBBLE)
        t = self.t

        def groove_at(kk):
            turns, km = np.divmod(kk, H.LOBES)
            return grooves[km] + 2 * math.pi * turns + H.TWIST * (t - 0.5) + wobble[km] * np.sin(math.pi * t)

        th0, th1 = groove_at(self.k), groove_at(self.k + 1)
        self.theta = th0 + self.s * (th1 - th0)
        self.d = (self.theta + math.pi) % (2 * math.pi) - math.pi  # 0 = front
        phi = (self.t - 0.5) * math.pi
        self.fx = np.sin(self.d) * H.R * np.abs(np.cos(phi)) ** 0.8  # studs across the front
        self.fz = np.where(phi >= 0, H.H_TOP * np.sin(phi), H.H_BOT * np.sin(phi))  # studs up the front


def swatch(F, box):
    u0, v0, u1, v1 = box
    inside = (F.U >= u0 - 0.008) & (F.U <= u1 + 0.008) & (F.V >= v0 - 0.008) & (F.V <= v1 + 0.008)
    uu = np.clip((F.U - u0) / (u1 - u0), 0, 1)
    vv = np.clip((F.V - v0) / (v1 - v0), 0, 1)
    return inside, uu, vv


def mix(a, b, w):
    w = np.asarray(w)[..., None] if np.ndim(w) == 2 else w
    return a * (1 - w) + b * w


def seam_mask(F):
    """The default Lit Fuse mask on the body strip: the grooves and the stem well."""
    seam = np.exp(-((np.minimum(F.s, 1 - F.s) / 0.065) ** 2)) * smooth(0.03, 0.2, F.t)
    well = 0.85 * smooth(0.88, 0.975, F.t)
    return np.clip(np.maximum(seam, well), 0, 1)


def poly_mask(X, Z, pts, feather=0.02):
    """Soft mask of a convex polygon (counter-clockwise points) in stud space."""
    d = None
    n = len(pts)
    for i in range(n):
        ax, az = pts[i]
        bx, bz = pts[(i + 1) % n]
        ex, ez = bx - ax, bz - az
        length = math.hypot(ex, ez)
        dist = ((X - ax) * (-ez) + (Z - az) * ex) / length  # positive on the left = inside
        d = dist if d is None else np.minimum(d, dist)
    return np.clip(d / feather, 0, 1)


def carved_face(F):
    """A crooked jack-o'-lantern face in stud space on the front of the pumpkin. Returns the
    opening mask (1 = cut through)."""
    scale = 0.7  # the face sits inside one wide lobe pair, small enough not to fight the grooves
    X = (F.fx - 0.08 * F.fz) / scale  # the whole face leans a little
    Z = (F.fz - 0.05) / scale
    left = poly_mask(X, Z, [(-0.86, 0.30), (-0.30, 0.42), (-0.60, 0.92)])
    right = poly_mask(X, Z, [(0.26, 0.46), (0.84, 0.28), (0.52, 0.98)])
    nose = poly_mask(X, Z, [(-0.10, 0.12), (0.14, 0.14), (0.02, 0.34)], feather=0.015)
    # The grin: a lopsided band with crooked teeth cut out of its top and bottom edges.
    tooth_top = 0.13 * np.abs(((X * 2.4 + 0.3) % 1.0) - 0.5) * 2  # 0..0.13 triangle wave
    tooth_bottom = 0.15 * np.abs(((X * 1.9 + 0.7) % 1.0) - 0.5) * 2
    top = -0.18 - 0.16 * (X / 1.0) ** 2 + 0.05 * X - tooth_top * 0.6
    bottom = -0.62 - 0.34 * (X / 1.0) ** 2 - 0.05 * X + tooth_bottom
    inside_x = smooth(1.0, 0.88, np.abs(X + 0.04))
    grin = np.clip(np.minimum((top - Z) / 0.02, (Z - bottom) / 0.02), 0, 1) * inside_x
    return np.clip(np.maximum.reduce([left, right, nose, grin]), 0, 1)


# ------------------------------------------------------------------------------------------------
# TALLOW
# ------------------------------------------------------------------------------------------------


def paint_tallow(F, base_color, base_rough, base_mask):
    rng = np.random.default_rng(101)
    t, p, k = F.t, F.p, F.k
    # Candle wax: pale ivory-honey, lighter on the crowns, a deeper amber down in the grooves.
    top, bottom = lin((234, 217, 181)), lin((217, 185, 138))
    wax = mix(bottom, top, smooth(0.1, 0.8, t))
    tilt = np.array([0.0, 0.03, -0.02, 0.04, -0.015, 0.025, -0.03, 0.015])[k][..., None]
    wax = wax * (1 + tilt)
    # Subsurface feel: crowns glow ivory, flanks drift to honey, grooves fill with amber.
    honey, amber, umber = lin((222, 184, 120)), lin((190, 116, 44)), lin((104, 60, 26))
    flank = (smooth(0.35, 0.95, F.gf) * (1 - smooth(0.7, 1.0, F.gf)))[..., None]
    col = wax * (1 - 0.35 * flank) + honey * 0.35 * flank
    g = (F.gf**2.4)[..., None]
    col = col * (1 - 0.8 * g) + amber * 0.8 * g
    deep = (F.gf**4.5)[..., None]
    col = col * (1 - 0.7 * deep) + umber * 0.7 * deep
    wave = 0.035 * np.sin(F.x * 2.1 + F.y * 1.3 + 0.6) * np.sin(F.y * 0.9 + F.x * 0.7)
    col *= (1 + wave * p)[..., None]

    # Poured cap round the stem: a wavy, crisp lower edge drawn in amber.
    def cap_edge_at(x):
        return 0.80 - 0.05 * np.sin(x * 3.7 + 0.4) - 0.03 * np.sin(x * 9.1)

    cap_edge = cap_edge_at(F.x)
    cap_m = smooth(cap_edge - 0.006, cap_edge + 0.006, t) * (t < 0.975)
    cap_line = np.exp(-(((t - cap_edge + 0.004) / 0.012) ** 2)) * (t < 0.975)
    cap_col = lin((255, 238, 192))
    col = col * (1 - cap_m[..., None]) + cap_col * cap_m[..., None]
    col = col * (1 - 0.55 * cap_line[..., None]) + lin((184, 118, 46)) * 0.55 * cap_line[..., None]

    # Wax pours: broad rivulets that leave the cap edge, wobble down the lobes and end in round
    # drops. Pale glossy core, a darker honey edge, a bright highlight stripe on the lit side.
    drip_mask = np.zeros_like(t)
    hi = np.zeros_like(t)
    for lobe in range(H.LOBES):
        n = int(rng.integers(2, 4))
        slots = rng.permutation(n)
        for j in range(n):
            s_c = 0.2 + 0.6 * (slots[j] + rng.uniform(0.15, 0.85)) / n
            xc0 = (lobe + s_c) * STUD_PER_LOBE
            hw = rng.uniform(0.075, 0.12)
            t_top = cap_edge_at(xc0) + 0.035
            length = rng.uniform(0.22, 0.5)
            along = (t_top - t) / length
            ph = rng.uniform(0, 6.28)
            xc = xc0 + 0.04 * np.sin(along * 5.0 + ph)
            width = hw * (1.0 - 0.3 * np.clip(along, 0, 1))
            # Edges are analytic one-pixel ramps (about 0.012 studs), so every outline is
            # anti-aliased instead of a stair-stepped boolean.
            px = 0.012
            a_st = (t_top - t) * STUD_PER_T
            len_st = length * STUD_PER_T
            run = (
                np.clip((width - np.abs(F.x - xc)) / px + 0.5, 0, 1)
                * np.clip((a_st + 0.05) / px + 0.5, 0, 1)
                * np.clip((len_st - a_st) / px + 0.5, 0, 1)
            )
            end_y = (t_top - length) * STUD_PER_T
            bulb_r = hw * 1.5
            bulb = np.clip((bulb_r - np.hypot(F.x - xc, F.y - end_y)) / px + 0.5, 0, 1)
            soft = box_blur(np.maximum(run, bulb).astype(np.float32), 1)
            drip_mask = np.maximum(drip_mask, soft)
            hl = np.exp(-(((F.x - (xc - 0.35 * width)) / (0.2 * width + 0.01)) ** 2))
            hl = hl * (along >= 0.05) * (along <= 0.97)
            bh = np.exp(-(((F.x - (xc - 0.4 * bulb_r)) ** 2 + (F.y - (end_y + 0.3 * bulb_r)) ** 2) / (0.28 * bulb_r) ** 2))
            hi = np.maximum(hi, np.maximum(hl * 0.8, bh) * soft)
    dm = drip_mask[..., None]
    core = np.clip((box_blur(drip_mask, 3) - 0.9) * 10.0, 0, 1) * drip_mask
    off_cap = 1 - cap_m
    ring = (np.clip(drip_mask - core, 0, 1) * off_cap)[..., None]
    drip_col = lin((255, 248, 226)) * (1 - 0.75 * ring) + lin((206, 138, 56)) * 0.75 * ring
    col = col * (1 - dm) + drip_col * dm
    hl3 = (np.clip(hi, 0, 1) * drip_mask)[..., None]
    col = col * (1 - 0.7 * hl3) + lin((255, 253, 240)) * 0.7 * hl3
    # Dark amber contact line around every pour so it reads as raised wax at distance.
    outline = np.clip(box_blur(drip_mask, 4) * 3.0, 0, 1) * (1 - np.clip(drip_mask * 1.6, 0, 1)) * off_cap
    outline = outline[..., None]
    col = col * (1 - 0.75 * outline) + lin((150, 92, 36)) * 0.75 * outline
    # The well itself is shaded green-brown like the hero's, a little waxier.
    ring_w = smooth(0.95, 0.99, t)[..., None]
    col = col * (1 - 0.55 * ring_w) + lin((118, 96, 52)) * 0.55 * ring_w
    scar = smooth(0.035, 0.0, t)[..., None]
    col = col * (1 - scar) + lin((120, 84, 44)) * scar
    color = np.where(F.body[..., None], np.clip(col, 0, 1), base_color)

    # Matte body, glossy fresh pours and cap.
    gloss = np.clip(np.maximum(drip_mask, cap_m * 0.9), 0, 1)
    rough = (0.5 + 0.12 * F.gf) * (1 - gloss) + 0.3 * gloss
    rough = np.where(F.body, np.clip(rough, 0.1, 0.9), base_rough)
    # The seams glow as on the other skins; the pours' amber edges and the cap line glow faintly.
    wax_glow = np.clip(
        np.maximum.reduce([outline[..., 0] * 0.5, cap_line * 0.4, core * off_cap * 0.22]), 0, 1
    )
    mask = np.where(F.body, np.maximum(base_mask, wax_glow), 0.0)

    # Stem and leaf: plain pale wax, ridges catching light, honey toward the hook. No dark core,
    # no wick: the tip is the same tallow as the foot.
    inside, uu, vv = swatch(F, H.STEM_BOX)
    a = 2 * np.pi * uu + 0.55 * vv
    foot, shaft, tip = lin((232, 214, 168)), lin((222, 196, 140)), lin((196, 158, 98))
    sc = mix(foot, shaft, smooth(0.0, 0.45, vv))
    sc = mix(sc, tip, smooth(0.6, 1.0, vv))
    sc = sc * (1 + 0.12 * np.cos(H.STEM_RIDGES * a) + 0.03 * np.sin(a * 23 + vv * 9))[..., None]
    runs = (np.abs(np.sin(a * 3.0 + 1.0)) ** 14 * smooth(0.1, 0.7, vv))[..., None]
    sc = sc * (1 - 0.5 * runs) + lin((250, 242, 214)) * 0.5 * runs
    color = np.where(inside[..., None], np.clip(sc, 0, 1), color)
    rough = np.where(inside, 0.4, rough)
    mask = np.where(inside, 0.0, mask)

    inside, uu, vv = swatch(F, H.LEAF_BOX)
    edge_l = np.abs(uu * 2 - 1)
    lc = lin((158, 160, 108)) * (1 - edge_l[..., None] * 0.3) + lin((200, 190, 140)) * edge_l[..., None] * 0.3
    rib = np.exp(-((edge_l / 0.08) ** 2))[..., None]
    lc = lc * (1 - 0.4 * rib) + lin((110, 108, 70)) * 0.4 * rib
    color = np.where(inside[..., None], np.clip(lc, 0, 1), color)
    rough = np.where(inside, 0.45, rough)
    return color, rough, mask


# ------------------------------------------------------------------------------------------------
# INKWELL
# ------------------------------------------------------------------------------------------------


def line_mask(dist, width, soft=0.35):
    """An anti-aliased line from a distance field in pixels-ish units."""
    return np.clip((width - np.abs(dist)) / soft, 0, 1)


def paint_inkwell(F, base_color, base_rough, base_mask):
    rng = np.random.default_rng(202)
    t, p, k, s = F.t, F.p, F.k, F.s
    # Ink-blue black, a hair lighter on the crowns so the form still reads under a lamp.
    ink_lo, ink_hi = lin((34, 36, 54)), lin((60, 62, 86))
    col = mix(ink_lo, ink_hi, (p ** 2.2 * smooth(0.2, 0.85, t)))
    col = col * (1 + 0.05 * np.sin(F.x * 1.7 + F.y * 2.3) * p)[..., None]
    cream, cream_dim = lin((234, 222, 190)), lin((190, 176, 146))
    ink_black = lin((18, 18, 30))
    g = (F.gf ** 1.5)[..., None]
    col = col * (1 - 0.6 * g) + ink_black * 0.6 * g

    # Pen line art, hand-drawn and a little unsteady: a contour on each side of every groove ...
    line = np.zeros_like(t)
    wob = 0.012 * np.sin(F.y * 4.1 + k * 1.3)
    for off in (0.16, 0.84):
        line = np.maximum(line, line_mask((s - off - wob) * (TEX * BODY_U / H.LOBES), 2.2))
    # ... fine hatching on the shoulders (short slanted strokes, denser toward the stem) ...
    hatch_phase = (F.x * 7.5 + F.y * 1.1 + 0.6 * np.sin(F.y * 2.0 + k)) % 1.0
    strokes = np.clip((0.16 - np.abs(hatch_phase - 0.5)) / 0.05, 0, 1)
    shoulder = smooth(0.62, 0.78, t) * smooth(0.95, 0.88, t)
    hatch = strokes * shoulder * (p > 0.25) * (0.55 + 0.45 * np.sin(F.x * 3.1 + F.y * 5.0) ** 2)
    # ... and a loose spiral round the belly, drawn in dashes.
    spiral = (F.y * 1.4 - F.x * 0.5) % 1.0
    dashes = np.clip((0.07 - np.abs(spiral - 0.5)) / 0.025, 0, 1) * (np.sin(F.x * 6.0 + F.y * 2.0) > 0.15)
    belly = dashes * smooth(0.18, 0.3, t) * smooth(0.6, 0.5, t) * (p > 0.3)
    opening = carved_face(F) * smooth(0.3, 0.45, np.cos(F.d))  # front only, never wrapped to the back
    clear = 1 - np.clip(box_blur(opening, 12) * 4.0, 0, 1)  # no line art through the face
    art = (np.clip(np.maximum.reduce([line * 0.9, hatch * 0.75, belly * 0.8]), 0, 1) * clear)[..., None]
    col = col * (1 - art) + cream_dim * art

    # Wet ink drips from the stem well down the shoulders (glossier and darker than the shell).
    drip_mask = np.zeros_like(t)
    for lobe in range(H.LOBES):
        if lobe % 2 == 1 and rng.random() < 0.5:
            continue
        s_c = rng.uniform(0.25, 0.75)
        xc = (lobe + s_c) * STUD_PER_LOBE
        hw = rng.uniform(0.05, 0.1)
        t_top = 0.93
        length = rng.uniform(0.2, 0.5)
        along = (t_top - t) / length
        width = hw * (1.0 - 0.5 * np.clip(along, 0, 1))
        run = (np.abs(F.x - xc) < width) & (along >= 0) & (along <= 1)
        bulb = (F.x - xc) ** 2 + (F.y - (t_top - length) * STUD_PER_T) ** 2 < (hw * 1.5) ** 2
        drip_mask = np.maximum(drip_mask, box_blur(np.maximum(run, bulb).astype(np.float32), 2))
    col = col * (1 - 0.85 * drip_mask[..., None]) + lin((10, 10, 20)) * 0.85 * drip_mask[..., None]
    # A bone-cream rim on the drip's lit side keeps it drawn rather than smudged.
    rim = np.clip(box_blur(drip_mask, 3) - drip_mask, 0, 1) * 1.6
    col = col * (1 - rim[..., None] * 0.5) + cream_dim * (rim[..., None] * 0.5)

    # The carved face: a dark cavity with a burnt rim and a bone-cream outline.
    grow = np.clip(box_blur(opening, 3) * 2.6, 0, 1)
    outline = grow * (1 - opening)
    rim_ring = np.clip(box_blur(opening, 9) * 2.6, 0, 1) * (1 - grow)
    ember = mix(lin((92, 30, 12)), lin((40, 12, 8)), np.clip(F.fz * 0.9 + 0.5, 0, 1))
    col = col * (1 - outline[..., None] * 0.8) + cream * (outline[..., None] * 0.8)
    col = col * (1 - rim_ring[..., None] * 0.75) + lin((70, 30, 14)) * (rim_ring[..., None] * 0.75)
    col = col * (1 - opening[..., None]) + ember * opening[..., None]

    ring = smooth(0.95, 0.99, t)[..., None]
    col = col * (1 - 0.5 * ring) + lin((70, 66, 52)) * 0.5 * ring
    color = np.where(F.body[..., None], np.clip(col, 0, 1), base_color)

    # Dry ink is satin; a wet drip is near-glossy; line art is chalky.
    rough = 0.55 + 0.1 * F.gf
    rough = rough - 0.33 * drip_mask + 0.2 * np.clip(art[..., 0], 0, 1)
    rough = np.where(F.body, np.clip(rough, 0.18, 0.9), base_rough)
    mask = np.where(F.body, np.clip(np.maximum(base_mask, opening), 0, 1), 0.0)
    mask = np.where(F.body, np.clip(mask * (1 - 0.0 * art[..., 0]), 0, 1), 0.0)

    # Stem: ink-black, cream ridges, a run of ink down it; leaf: black with cream veins.
    inside, uu, vv = swatch(F, H.STEM_BOX)
    a = 2 * np.pi * uu + 0.55 * vv
    sc = mix(lin((44, 44, 64)), lin((28, 28, 44)), smooth(0.0, 1.0, vv))
    ridge = (np.cos(H.STEM_RIDGES * a) > 0.82).astype(np.float32)
    sc = sc * (1 - 0.55 * ridge[..., None]) + cream_dim * 0.55 * ridge[..., None]
    runs = (np.abs(np.sin(a * 2.0 + 0.7)) ** 18 * smooth(0.0, 0.6, vv))[..., None]
    sc = sc * (1 - 0.7 * runs) + lin((10, 10, 20)) * 0.7 * runs
    color = np.where(inside[..., None], np.clip(sc, 0, 1), color)
    rough = np.where(inside, 0.5 - 0.2 * runs[..., 0], rough)
    mask = np.where(inside, 0.0, mask)

    inside, uu, vv = swatch(F, H.LEAF_BOX)
    edge_l = np.abs(uu * 2 - 1)
    lc = lin((26, 28, 42)) * np.ones(uu.shape + (3,))
    rib = np.exp(-((edge_l / 0.06) ** 2))
    veins = np.clip((0.05 - np.abs(((vv * 7 - edge_l * 2.6) % 1.0) - 0.5) + 0.0) / 0.03, 0, 1) * (edge_l > 0.06) * (edge_l < 0.92)
    leaf_line = np.clip(np.maximum(rib, veins * 0.8), 0, 1)[..., None]
    lc = lc * (1 - leaf_line * 0.85) + cream_dim * (leaf_line * 0.85)
    color = np.where(inside[..., None], np.clip(lc, 0, 1), color)
    rough = np.where(inside, 0.55, rough)
    return color, rough, mask


# ------------------------------------------------------------------------------------------------
# PATCHWORK
# ------------------------------------------------------------------------------------------------

FABRICS = [
    # (base, accent, pattern)
    ((126, 62, 92), (170, 100, 130), "dots"),  # plum
    ((196, 148, 62), (150, 104, 38), "gingham"),  # mustard
    ((66, 112, 116), (110, 156, 150), "stripes"),  # slate teal
    ((164, 74, 54), (206, 124, 92), "weave"),  # brick
    ((70, 78, 124), (122, 132, 176), "gingham"),  # faded indigo
    ((186, 164, 124), (130, 108, 72), "stripes"),  # oatmeal
    ((104, 116, 64), (156, 168, 104), "dots"),  # moss
    ((176, 104, 104), (214, 156, 150), "weave"),  # rose
]


def fabric(base, accent, pattern, x, y, seed):
    """A woven fabric in stud space: thread grid under a printed pattern."""
    base_l, accent_l = lin(base), lin(accent)
    weave = 0.5 + 0.5 * np.sin(x * 2 * math.pi * 11) * np.sin(y * 2 * math.pi * 11)
    col = base_l * np.ones(x.shape + (3,)) * (1 + 0.08 * (weave - 0.5))[..., None]
    if pattern == "gingham":
        cell = 0.2
        bx = ((x / cell) % 2.0) < 1.0
        by = ((y / cell) % 2.0) < 1.0
        w = (bx.astype(np.float32) * 0.5 + by.astype(np.float32) * 0.5)
        col = col * (1 - 0.55 * w[..., None]) + accent_l * (0.55 * w[..., None])
    elif pattern == "stripes":
        w = ((x * 1.0 + y * 0.18 + seed) / 0.17 % 2.0) < 1.0
        col = col * (1 - 0.6 * w[..., None]) + accent_l * (0.6 * w[..., None])
    elif pattern == "dots":
        cell = 0.26
        cx = ((x / cell) % 1.0) - 0.5
        cy = (((y + (np.floor(x / cell) % 2) * cell * 0.5) / cell) % 1.0) - 0.5
        w = np.clip((0.2 - np.sqrt(cx * cx + cy * cy)) / 0.04, 0, 1)
        col = col * (1 - 0.8 * w[..., None]) + accent_l * (0.8 * w[..., None])
    else:  # weave: a larger twill herringbone
        w = (((x + y) / 0.1) % 2.0) < 1.0
        col = col * (1 - 0.25 * w[..., None]) + accent_l * (0.25 * w[..., None])
    return col


def paint_patchwork(F, base_color, base_rough, base_mask):
    rng = np.random.default_rng(303)
    t, k, s = F.t, F.k, F.s
    col = np.zeros(F.U.shape + (3,), np.float32)
    for lobe, (base, accent, pattern) in enumerate(FABRICS):
        sel = k == lobe
        fab = fabric(base, accent, pattern, F.x, F.y, lobe * 0.37)
        col = np.where(sel[..., None], fab, col)
    # Patches: three mismatched squares sewn on with a running stitch.
    stitch = np.zeros_like(t)
    patch_defs = [(1.755, 1.55, 0.27, 4), (5.265, 2.3, 0.26, 6), (7.605, 1.35, 0.27, 1)]
    for cx, cy, half, fab_i in patch_defs:
        base, accent, pattern = FABRICS[fab_i]
        # a slightly rotated square
        ang = rng.uniform(-0.25, 0.25)
        dx, dy = F.x - cx, F.y - cy
        rx = dx * math.cos(ang) + dy * math.sin(ang)
        ry = -dx * math.sin(ang) + dy * math.cos(ang)
        inside = (np.abs(rx) < half) & (np.abs(ry) < half) & (F.gf < 0.35)
        fab = fabric(base, accent, "gingham" if pattern != "gingham" else "dots", rx + 5, ry + 5, 0.0)
        col = np.where(inside[..., None], fab * 0.95, col)
        border = np.abs(np.maximum(np.abs(rx), np.abs(ry)) - (half - 0.05))
        dash = (((rx + ry) / 0.07) % 1.0) < 0.55
        stitch = np.maximum(stitch, (border < 0.011) * dash * inside * 1.0)
        shadow = np.clip(1 - np.abs(np.maximum(np.abs(rx), np.abs(ry)) - half) / 0.025, 0, 1) * (~inside)
        col = col * (1 - 0.3 * shadow[..., None])
    thread = lin((238, 226, 190))
    col = col * (1 - stitch[..., None]) + thread * stitch[..., None]

    # Darned seams: the groove is a dark gap, crossed by cream thread stitches every few
    # millimetres, so the Lit Fuse glows between the stitches.
    gap = F.gf ** 1.6
    col = col * (1 - 0.7 * gap[..., None]) + lin((40, 22, 18)) * (0.7 * gap[..., None])
    groove_c = np.minimum(s, 1 - s)  # 0 at the groove
    cross = (((F.y + 0.05 * np.sin(F.x * 40) ) / 0.16) % 1.0) < 0.42
    darn = (groove_c < 0.13) * cross * np.clip((0.13 - groove_c) / 0.03, 0, 1)
    # tiny slant on each stitch
    darn = darn * (1 - 0.15 * np.sin(F.y * 60))
    col = col * (1 - darn[..., None] * 0.92) + thread * (darn[..., None] * 0.92)

    # Two sewn-on buttons, four holes and a cross of thread.
    buttons = np.zeros_like(t)
    holes = np.zeros_like(t)
    rim_b = np.zeros_like(t)
    for cx, cy in ((2.925, 3.0), (6.435, 3.25)):
        dx, dy = F.x - cx, F.y - cy
        r = np.sqrt(dx * dx + dy * dy)
        buttons = np.maximum(buttons, np.clip((0.2 - r) / 0.012, 0, 1))
        rim_b = np.maximum(rim_b, np.clip(1 - np.abs(r - 0.15) / 0.014, 0, 1) * (r < 0.2))
        for hx, hy in ((-0.045, -0.045), (0.045, -0.045), (-0.045, 0.045), (0.045, 0.045)):
            hr = np.sqrt((dx - hx) ** 2 + (dy - hy) ** 2)
            holes = np.maximum(holes, np.clip((0.017 - hr) / 0.005, 0, 1))
    cream_b, brown = lin((212, 196, 154)), lin((76, 54, 38))
    b = buttons[..., None]
    col = col * (1 - b) + cream_b * b
    col = col * (1 - 0.55 * rim_b[..., None]) + lin((150, 128, 92)) * 0.55 * rim_b[..., None]
    col = col * (1 - holes[..., None]) + brown * holes[..., None]

    # Stem well: dark tied-off gathering, like a drawstring bag.
    ring = smooth(0.93, 0.985, t)[..., None]
    col = col * (1 - 0.7 * ring) + lin((86, 66, 38)) * 0.7 * ring
    gather = ((np.sin(F.x * 38) * 0.5 + 0.5) * smooth(0.9, 0.97, t) * 0.25)[..., None]
    col = col * (1 - gather)
    scar = smooth(0.035, 0.0, t)[..., None]
    col = col * (1 - scar) + lin((70, 52, 34)) * scar
    color = np.where(F.body[..., None], np.clip(col, 0, 1), base_color)

    cloth = 0.86 - 0.18 * buttons + 0.05 * F.gf
    rough = np.where(F.body, np.clip(cloth, 0.3, 0.95), base_rough)
    # The glow shows through the gaps between the stitches, not through the thread.
    mask = np.where(F.body, np.clip(base_mask * (1 - 0.85 * darn) * (1 - stitch * 0.5), 0, 1), 0.0)

    # Stem: burlap wrapped in twine cuffs with a stitched band.
    inside, uu, vv = swatch(F, H.STEM_BOX)
    a = 2 * np.pi * uu + 0.55 * vv
    burlap = mix(lin((170, 138, 92)), lin((140, 108, 70)), smooth(0.0, 1.0, vv))
    weave_s = 0.5 + 0.5 * np.sin(uu * 2 * math.pi * 30) * np.sin(vv * 2 * math.pi * 26)
    sc = burlap * (1 + 0.14 * (weave_s - 0.5))[..., None]
    cuff = (np.abs(((vv * 5 + uu * 0.6) % 1.0) - 0.5) < 0.1) * smooth(0.12, 0.2, vv)
    twine = lin((222, 204, 160))
    sc = sc * (1 - 0.6 * cuff[..., None]) + twine * (0.6 * cuff[..., None]) * (1 + 0.1 * np.sin(vv * 160))[..., None]
    band = (np.abs(vv - 0.08) < 0.04)
    sc = sc * (1 - band[..., None] * 0.85) + lin((120, 56, 48)) * (band[..., None] * 0.85)
    color = np.where(inside[..., None], np.clip(sc, 0, 1), color)
    rough = np.where(inside, 0.88, rough)
    mask = np.where(inside, 0.0, mask)

    # Leaf: felt, with a blanket stitch round the edge.
    inside, uu, vv = swatch(F, H.LEAF_BOX)
    edge_l = np.abs(uu * 2 - 1)
    felt = lin((92, 112, 62)) * (1 + 0.1 * np.sin(uu * 180) * np.sin(vv * 160))[..., None]
    rib = np.exp(-((edge_l / 0.06) ** 2))[..., None]
    felt = felt * (1 - 0.35 * rib)
    blanket = ((edge_l > 0.78) & (edge_l < 0.9) & ((vv * 26) % 1.0 < 0.5))[..., None]
    felt = felt * (1 - blanket * 0.85) + twine * (blanket * 0.85)
    color = np.where(inside[..., None], np.clip(felt, 0, 1), color)
    rough = np.where(inside, 0.9, rough)
    return color, rough, mask


PAINTERS = {"tallow": paint_tallow, "inkwell": paint_inkwell, "patchwork": paint_patchwork}


# ------------------------------------------------------------------------------------------------
# Build / render
# ------------------------------------------------------------------------------------------------


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    for img in list(bpy.data.images):
        bpy.data.images.remove(img)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)


def render_skin(key, mat, body_obj, stem_obj, stem_base):
    """Review renders: Front, ThreeQuarter, Top, plus two Lit Fuse states (the glow as the
    runtime drives it). Same camera and lamp as the hero pumpkin's review set."""
    K.RENDER_DIR = REVIEW_DIR
    K.setup_render_scene()
    ground = bpy.data.materials.get("M_RenderGround")
    if ground:
        next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = 1.0
    body_obj.location = (0, 0, 1.25)
    stem_obj.parent = body_obj
    stem_obj.matrix_parent_inverse.identity()
    stem_obj.location = stem_base
    fill = K.warm_light((2.6, -4.2, 3.6), energy=160, radius=0.6)
    fill.data.color = (1.0, 0.86, 0.62)
    inner = K.warm_light((0.0, 0.0, 1.25), energy=0, radius=0.5)
    objs = [body_obj]
    H.set_state(mat, objs, inner, "Normal")
    centre = (0.05, 0, 1.3)
    K.render(f"{key}_Front", (0.0, -7.6, 2.9), centre, lens=50)
    K.render(f"{key}_ThreeQuarter", (5.2, -5.4, 3.6), centre, lens=50)
    K.render(f"{key}_Back", (-5.0, 5.4, 3.4), centre, lens=50)
    K.render(f"{key}_Top", (0.4, -1.6, 8.2), (0.05, 0, 1.6), lens=50)
    moon = bpy.data.objects.get("Moon")
    if moon:
        moon.data.energy = 0.9
    fill.data.energy = 70
    for state in ("Lit", "Hot", "NearPop"):
        H.set_state(mat, objs, inner, state)
        K.render(f"{key}_LitFuse_{state}", (0.0, -7.6, 2.9), centre, lens=50)
    H.set_state(mat, objs, inner, "Normal")
    stem_obj.parent = None
    stem_obj.location = stem_base
    body_obj.location = (0, 0, 0)
    for obj in list(bpy.data.objects):
        if obj not in (body_obj, stem_obj):
            bpy.data.objects.remove(obj)


def build_one(key, display, template, render):
    name = f"SPK_PumpkinSkin_{display}"
    H.NAME = name
    H.BODY = name + "_Body"
    H.STEM = name + "_Stem"
    H.EXPORT_DIR = EXPORT_DIR
    clear_scene()
    F = Fields()
    base_color, base_rough, base_mask = H.paint()
    color, rough, mask = PAINTERS[key](F, base_color, base_rough, base_mask)
    mat = H.material(
        H.save_image(name + "_Color", color.astype(np.float32), True),
        H.save_image(name + "_Roughness", rough.astype(np.float32), False),
        H.save_image(name + "_EmissiveMask", mask.astype(np.float32), False),
    )
    mat.name = "M_" + name
    body_obj, stem_obj, stem_base = H.build(mat)
    entry = H.validate(body_obj, stem_obj, stem_base)
    H.export_fbx([body_obj, stem_obj])
    print(f"SKIN {entry['result']} {name}: {entry['triangles']} tris, {entry['sizeStuds']} studs {entry['problems']}")
    if render:
        render_skin(display, mat, body_obj, stem_obj, stem_base)
    blend = os.path.join(BLEND_DIR, name + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    return {
        "key": key,
        "name": display,
        "asset": name,
        "template": template,
        "source": os.path.relpath(blend, REPO).replace("\\", "/"),
        "fbx": os.path.relpath(os.path.join(EXPORT_DIR, name + ".fbx"), REPO).replace("\\", "/"),
        "textures": {
            "color": f"art/textures/objective/{name}_Color.png",
            "roughness": f"art/textures/objective/{name}_Roughness.png",
            "emissiveMask": f"art/textures/objective/{name}_EmissiveMask.png",
        },
        "parts": {"Body": name + "_Body", "Stem": name + "_Stem"},
        "stemBaseFromBody": entry["stemBaseFromBody"],
        "validation": entry,
    }


def main():
    if not bpy.app.background:
        raise SystemExit("build_pumpkin_skins.py: run in background Blender only (blender -b --factory-startup)")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    only = argv[argv.index("--only") + 1] if "--only" in argv else None
    render = "--no-renders" not in argv
    os.makedirs(REVIEW_DIR, exist_ok=True)
    results = []
    for key, display, template in SKINS:
        if only and key != only:
            continue
        results.append(build_one(key, display, template, render))
    if only:
        print("SKINS DONE (partial run: manifest not rewritten)")
        return
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(
            {
                "asset": "SPK_PumpkinSkins_v1",
                "role": "Cosmetic coats for the Keep the Pumpkin objective (docs/content/PUMPKIN_AND_SOCIAL_COSMETICS.md section 1). Same geometry as the hero pumpkin v2; only the material differs.",
                "builder": "tools/blender/objective/build_pumpkin_skins.py",
                "base": "assets/objective/hero_pumpkin.json",
                "roblox": {
                    "container": "ReplicatedStorage.ObjectiveArt",
                    "template": "one Model per skin, named by `template`, built exactly like HeroPumpkin (WorldPivot at the ball centre; Body and Stem MeshParts, each with a SurfaceAppearance, the Body's carrying the EmissiveMaskContent; Stem has the StemBase attachment)",
                    "fallback": "a missing template falls back to the default hero pumpkin (Shared/Pumpkin/PumpkinSkins)",
                },
                "imported": False,
                "skins": results,
            },
            fh,
            indent=2,
        )
        fh.write("\n")
    print("SKINS DONE " + ", ".join(r["validation"]["result"] for r in results))


if __name__ == "__main__":
    main()
