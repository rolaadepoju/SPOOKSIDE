"""Per-finish detail motifs (pure numpy; no bpy). Each function gets the texel context and the translated linear
colours (N,3) and returns (rgb, rough_delta). Everything is driven by the mesh's own world position / normal baked onto
the UVs, so motifs are continuous over UV seams. Texel density is roughly 80 px per stud at 1024.
"""

from dataclasses import dataclass

import numpy as np

import finish_lib as fl
from finish_lib import fbm, mix, smooth, voronoi


@dataclass
class Ctx:
    W: np.ndarray  # world position (studs)
    Q: np.ndarray  # position from the bbox minimum (studs); Q[:, 2] is height above the base
    H: np.ndarray  # height 0..1 over the bbox
    nrm: np.ndarray  # world normal
    old: np.ndarray  # the default's linear colour
    lum: np.ndarray  # the default's luminance
    bbsize: np.ndarray
    px: float
    fin: dict
    lab: np.ndarray  # the default's Oklab colour


def near(c, hex_, r=0.07, soft=0.04):
    """Soft mask of texels whose DEFAULT colour is within Oklab distance r of hex_ (a region of the default paint)."""
    d = np.linalg.norm(fl.to_oklab(c.old) - fl.to_oklab(fl.hex_lin(hex_))[None, :], axis=1)
    return smooth(r + soft - d, 0.0, soft * 2)


def planar(c, period):
    """Two in-plane coordinates for the dominant normal axis (so a pattern reads on every side of the body)."""
    ax = np.abs(c.nrm).argmax(axis=1)
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    u = np.where(ax == 0, y, x)
    v = np.where(ax == 2, y, z)
    return u / period, v / period


def werewolf(c, rgb, rough):
    """Rain-soaked: fur plastered into long wet clumps (dark gaps, a thin moon-catching line along each clump edge),
    sparse rain beads on upward faces, a dark soaked skirt on the legs."""
    nz = c.nrm[:, 2]
    clump = fbm(c.W, freq=8.0, octaves=2, seed=4, aniso=(1.0, 1.0, 0.09))  # tall thin cells
    gap = smooth(clump, 0.50, 0.66)
    rgb = mix(rgb, "#0E141B", gap * 0.5)
    line = smooth(0.045 - np.abs(clump - 0.60), 0.0, 0.045) * (0.3 + 0.7 * smooth(nz, -0.3, 0.7))
    rgb = mix(rgb, "#8FA2B2", line * 0.5)
    rough = rough - 0.30 * gap - 0.25 * line - 0.12 * smooth(nz, 0.15, 0.8)
    f1, f2, rid = voronoi(c.W, 5.0, seed=11)
    bead = smooth(0.034 - f1, 0.0, 0.02) * (rid > 0.80) * smooth(nz, -0.1, 0.5)
    rgb = mix(rgb, "#A9BAC6", bead * 0.6)
    rough = rough - 0.35 * bead
    low = smooth(c.H, 0.36, 0.05) * smooth(fbm(c.W, 4.0, 3, 7), 0.30, 0.55)
    rgb = mix(rgb, "#12171C", low * 0.55)
    rough = rough - 0.2 * low
    return rgb, rough


def witch(c, rgb, rough):
    """Tea and ink: a steeped-tea felt hat over an ink robe, tea ring stains, ink bleeding up from the hem in wicking
    streaks, ink specks."""
    hat = smooth(c.H, 0.50, 0.54)
    tea = fl.translate(c.old, c.fin["hat_anchors"], c.fin.get("sigma", 0.075))
    rgb = rgb + (tea - rgb) * hat[:, None]
    cloth = smooth(0.52 - c.lum**0.45, 0.0, 0.2)  # everything except the cream skin and trim
    f1, f2, rid = voronoi(c.W, 1.6, seed=5)
    ring = smooth(0.022 - np.abs(f1 - 0.25), 0.0, 0.022) * (rid > 0.55) * smooth(fbm(c.W, 6.0, 2, 31), 0.42, 0.58)
    inside = smooth(0.25 - f1, 0.0, 0.14) * (rid > 0.55) * smooth(fbm(c.W, 3.0, 2, 32), 0.4, 0.6)
    rgb = mix(rgb, "#8A6A48", inside * cloth * 0.20)
    rgb = mix(rgb, "#2E1F14", ring * cloth * 0.62)
    rough = rough + 0.10 * ring * cloth
    edge = 0.30 + (fbm(c.W, 5.0, 3, 8) - 0.5) * 0.30
    ink = smooth(edge - c.H, 0.0, 0.05)
    wick = fbm(c.W, 9.0, 2, 12, aniso=(1.0, 1.0, 0.12))
    ink = np.maximum(ink, smooth(wick, 0.52, 0.66) * smooth(edge + 0.26 - c.H, 0.0, 0.26))
    rgb = mix(rgb, "#0B1019", ink * cloth * 0.8)
    rough = rough - 0.22 * ink * cloth
    g1, g2, gid = voronoi(c.W, 4.0, seed=21)
    spec = smooth(0.036 - g1, 0.0, 0.02) * (gid > 0.84) * smooth(c.H, 0.05, 0.5)
    rgb = mix(rgb, "#090D16", spec * cloth * 0.85)
    return rgb, rough


def ghost(c, rgb, rough):
    """Moonwash: moonlight ripple bands across the whole sheet (front and back), a crescent and star dust on the back."""
    ny = c.nrm[:, 1]
    back = smooth(ny, 0.15, 0.7)  # the back of the sheet faces +Y in Blender (the face looks to -Y)
    wob = fbm(c.W, 2.2, 3, 3) * 3.0
    band = 0.5 + 0.5 * np.sin(c.W[:, 2] * 9.5 + wob)
    wash = smooth(band, 0.45, 0.90) * (0.75 + 0.25 * smooth(0.9 - c.H, 0.0, 0.4))
    rgb = mix(rgb, "#7F9CC4", wash * 0.55)
    rgb = mix(rgb, "#F1F5FB", smooth(band, 0.88, 1.0) * 0.35)
    cz = c.bbsize[2] * 0.52
    d1 = np.hypot(c.W[:, 0], c.Q[:, 2] - cz)
    d2 = np.hypot(c.W[:, 0] - 0.34, c.Q[:, 2] - cz - 0.10)
    r1 = 0.78
    cres = smooth(r1 - d1, 0.0, 0.04) * (1.0 - smooth(r1 * 0.80 - d2, 0.0, 0.04)) * back
    rgb = mix(rgb, "#FAFCFF", cres * 0.85)
    rough = rough - 0.3 * cres - 0.2 * wash
    f1, f2, rid = voronoi(c.W, 6.0, seed=33)
    star = smooth(0.03 - f1, 0.0, 0.016) * (rid > 0.80) * (0.25 + 0.75 * back)
    rgb = mix(rgb, "#FFFFFF", star * 0.9)
    rgb = mix(rgb, "#3F5A82", smooth(0.20 - c.H, 0.0, 0.2) * 0.38)  # the hem darkens to a deeper moon-shadow
    return rgb, rough


def skeleton(c, rgb, rough):
    """Aged ivory, one idea: a deep antique-ivory bone, soot-umber joints and cavities, and bold muted-brass repair seams
    (kintsugi) running across the bones, readable from far away."""
    cav = smooth(0.42 - c.lum, 0.0, 0.30)  # the default's cavity and joint shading
    stain = smooth(fbm(c.W, 3.0, 3, 6), 0.20, 0.55)
    rgb = mix(rgb, "#3A2A1B", np.clip(cav * (0.55 + 0.45 * stain), 0, 1) * 0.9)
    rgb = mix(rgb, "#8F7447", smooth(fbm(c.W, 2.0, 3, 15), 0.40, 0.70) * 0.30)
    dirt = smooth(0.30 - c.H, 0.0, 0.30) * smooth(fbm(c.W, 5.0, 3, 9), 0.25, 0.55)
    rgb = mix(rgb, "#33271C", dirt * 0.75)
    f1, f2, rid = voronoi(c.W, 1.45, seed=2)
    edge = f2 - f1
    seam = (rid > 0.22) * smooth(fbm(c.W, 3.5, 2, 4), 0.22, 0.45)
    outline = smooth(0.060 - edge, 0.0, 0.020) * seam
    gilt = smooth(0.036 - edge, 0.0, 0.012) * seam
    rgb = mix(rgb, "#241A12", outline * 0.9)
    rgb = mix(rgb, "#A9843F", gilt * 0.95)  # muted brass, a thin line: never a yellow mass
    rough = rough + 0.2 * dirt + 0.1 * outline - 0.3 * gilt
    return rgb, rough


def mummy(c, rgb, rough):
    """Tea-Stained Linen, deep: alternating light and dark tea-dyed wrap bands, cream fraying wrap edges, tea blotches,
    a stamped ink border round the hood."""
    wob = fbm(c.W, 2.5, 2, 5) * 2.4
    phase = c.W[:, 2] * np.pi * 4.2 + wob
    bands = 0.5 + 0.5 * np.sin(phase)
    dark = smooth(bands, 0.42, 0.62)
    rgb = mix(rgb, "#4A2D15", dark * 0.62)
    edge = smooth(0.07 - np.abs(bands - 0.5), 0.0, 0.07)  # where light meets dark: a frayed cream edge
    fray = smooth(fbm(c.W, 14.0, 2, 3, aniso=(1.0, 1.0, 0.25)), 0.45, 0.7)
    rgb = mix(rgb, "#EADBB8", edge * fray * 0.8)
    m = fbm(c.W, 1.7, 4, 17)
    rgb = mix(rgb, "#6B3F1C", smooth(m, 0.52, 0.66) * 0.35)
    rgb = mix(rgb, "#3A2412", smooth(0.03 - np.abs(m - 0.60), 0.0, 0.03) * 0.4)
    hood_edge = smooth(0.016 - np.abs(c.H - 0.835), 0.0, 0.010) + smooth(0.010 - np.abs(c.H - 0.805), 0.0, 0.008)
    ax = np.abs(c.nrm).argmax(axis=1)
    along = np.where(ax == 0, c.W[:, 1], c.W[:, 0])
    tick = (np.sin(along * 2 * np.pi / 0.17) > -0.2).astype(float)
    rgb = mix(rgb, "#1E1B26", np.clip(hood_edge, 0, 1) * tick * 0.9 * smooth(c.H, 0.78, 0.80))
    rough = rough + 0.08 * dark + 0.1 * edge
    return rgb, rough


def patchwork(c, rgb, rough):
    """Sunday stitch: navy Sunday best with neat cream topstitch rows, sage gingham trousers, tweed flecks."""
    navy = np.clip(near(c, "#4F2C35", 0.06) + near(c, "#583136", 0.05) + near(c, "#4A2932", 0.05), 0, 1)
    sage = np.clip(near(c, "#3E4D49", 0.05) + near(c, "#3A5950", 0.05), 0, 1)
    u, v = planar(c, 0.18)
    su = (np.sin(u * 2 * np.pi) > 0).astype(float)
    sv = (np.sin(v * 2 * np.pi) > 0).astype(float)
    check = 0.5 * su + 0.5 * sv  # 0, 0.5, 1
    rgb = mix(rgb, "#DCE6DD", sage * np.clip(check - 0.5, 0, 1) * 0.35)
    rgb = mix(rgb, "#1F3028", sage * np.clip(0.5 - check, 0, 1) * 0.30)
    # topstitch rows: a thin horizontal line every 0.42 studs, dashed, on the navy cloth
    rows = np.abs(((c.W[:, 2] / 0.42) % 1.0) - 0.5)
    line = smooth(0.035 - rows, 0.0, 0.02)
    ax = np.abs(c.nrm).argmax(axis=1)
    along = np.where(ax == 0, c.W[:, 1], c.W[:, 0])
    dash = (np.sin(along * 2 * np.pi / 0.15) > 0.0).astype(float)
    rgb = mix(rgb, "#EDE3CB", navy * line * dash * 0.9)
    rough = rough + 0.12 * navy * line * dash
    brown = np.clip(near(c, "#3F2215", 0.06) + near(c, "#664025", 0.07), 0, 1)
    t1, t2, tid = voronoi(c.W, 18.0, seed=30)
    fleck = smooth(0.016 - t1, 0.0, 0.01) * (tid > 0.5)
    rgb = mix(rgb, "#C9BFA6", brown * fleck * 0.45)
    return rgb, rough


def scarecrow(c, rgb, rough):
    """Blue harvest: indigo denim with a diagonal twill, sun-bleached shoulders, oat-straw cloth mends with dark
    thread, straw left muted."""
    cloth = np.clip(near(c, "#3A2A52", 0.12) + near(c, "#70437D", 0.12) + near(c, "#522F5D", 0.10), 0, 1)
    nz = c.nrm[:, 2]
    rgb = mix(rgb, "#7A90AE", cloth * smooth(nz, 0.2, 0.9) * 0.18)  # sun fade on upward faces
    tw = np.sin((c.W[:, 0] + c.W[:, 1] + c.W[:, 2]) * 2 * np.pi / 0.085) * 0.5 + 0.5
    rgb = mix(rgb, "#0C1322", cloth * smooth(tw, 0.55, 0.95) * 0.22)
    f1, f2, rid = voronoi(c.W, 1.35, seed=41)
    patch = smooth(0.30 - f1, 0.0, 0.05) * (rid > 0.80) * cloth
    rgb = mix(rgb, "#AD9769", patch * 0.80)
    edge = smooth(0.30 - f1, 0.0, 0.03) * (1.0 - smooth(0.30 - f1 - 0.045, 0.0, 0.03)) * (rid > 0.80)
    dash = (np.sin((c.W[:, 0] + c.W[:, 1] + c.W[:, 2]) * 2 * np.pi / 0.14) > 0.0).astype(float)
    rgb = mix(rgb, "#2A2118", edge * dash * cloth * 0.9)
    rough = rough + 0.08 * cloth
    return rgb, rough


def gargoyle(c, rgb, rough):
    """Mossed slate: moss settled on upward faces and in crevices, a few pale lichen rosettes, rain streaks."""
    nz = c.nrm[:, 2]
    up = smooth(nz, 0.15, 0.7)
    cav = smooth(0.075 - c.lum, 0.0, 0.05)
    m = fbm(c.W, 3.0, 4, 12)
    moss = np.clip(up * smooth(m, 0.30, 0.46) + cav * smooth(m, 0.32, 0.46) * 0.9, 0, 1)
    tone = fbm(c.W, 11.0, 2, 3)
    rgb = mix(rgb, "#3F5A2B", moss * 0.9)
    rgb = mix(rgb, "#66854A", moss * smooth(tone, 0.5, 0.8) * 0.5)
    rough = rough + 0.28 * moss
    l1, l2, lid = voronoi(c.W, 4.0, seed=22)
    lich = smooth(0.07 - l1, 0.0, 0.03) * (lid > 0.88) * (1.0 - moss * 0.6)
    rgb = mix(rgb, "#B9C0A8", lich * 0.4)
    streak = smooth(fbm(c.W, 8.0, 2, 6, aniso=(1.0, 1.0, 0.1)), 0.55, 0.75)
    rgb = mix(rgb, "#1A2228", streak * (1.0 - moss) * 0.32)
    return rgb, rough


def slime(c, rgb, rough):
    """Blackberry: the body is packed with plump glossy drupelets (a dome per cell, dark seams, one bright glint each).
    The painted face features of the default (mouth, cheeks, belly mark) keep their own look."""
    teal = smooth(-0.012 - c.lab[:, 1], 0.0, 0.03)  # the green-cyan body colour only (cheeks, mouth keep their look)
    f1, f2, rid = voronoi(c.W, 4.2, seed=7)
    cell = 0.5 / 4.2
    dome = smooth(cell * 0.92 - f1, 0.0, cell * 0.92)
    shade = 0.62 + 0.55 * dome + (rid - 0.5) * 0.14
    rgb = rgb * (1.0 + (shade[:, None] - 1.0) * teal[:, None])
    seam = smooth(0.020 - (f2 - f1), 0.0, 0.020) * teal
    rgb = mix(rgb, "#09081A", seam * 0.75)
    glint = smooth(0.040 - np.abs(f1 - 0.0), 0.0, 0.03) * (rid > 0.3) * teal
    rgb = mix(rgb, "#BDB4E6", glint * 0.55)
    rough = rough + (-0.30 * dome + 0.2 * seam - 0.15 * glint) * teal
    return rgb, rough


DETAILS = {
    "Werewolf": werewolf,
    "Witch": witch,
    "Ghost": ghost,
    "Skeleton": skeleton,
    "Mummy": mummy,
    "Patchwork": patchwork,
    "Scarecrow": scarecrow,
    "Gargoyle": gargoyle,
    "Slime": slime,
}
