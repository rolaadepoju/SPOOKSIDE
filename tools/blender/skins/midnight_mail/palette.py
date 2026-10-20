"""Midnight Mail palette and shared painted motifs (pure numpy, no bpy).

The pass is one visual family: a night-post-office. Every skin draws from this palette so the seven read as one set and
as DIFFERENT from the Coin finishes (single-hue repaints) and the premium skins (costume accessories on a repaint):

  kraft paper   #8E6F48   parcel wrap, hat cones, satchel leather
  twine         #B6A06E   string, stitching, tags
  parchment     #DACDAA   envelope paper, labels, the bright large value
  postal navy   #25314F   mailcoat wool
  slate         #5B6379   dead-letter grey-blue
  airmail blue  #46618F   muted (never cyan) chevron blue
  stamp oxblood #70343C   muted ink (never a red mass: a thin stripe or a postmark only)
  brass         #B08D4A   buckles, seals, clasps
  wax           #6E3A3F   sealing wax (small)

Rules kept from the art bible: no saturated red, magenta, cyan, yellow or orange MASS; the face stays the brightest large
value; nothing reads magenta under the Crooked Suburb night grade (lavender ambient, tint 240/234/255).
"""

import numpy as np

import finish_lib as fl
from finish_lib import fbm, mix, smooth

KRAFT = "#8E6F48"
KRAFT_DARK = "#5E4630"
TWINE = "#B6A06E"
PARCHMENT = "#DACDAA"
PARCH_DARK = "#B8AA86"
NAVY = "#25314F"
NAVY_DARK = "#161E33"
SLATE = "#5B6379"
BLUE = "#46618F"
OXBLOOD = "#70343C"
BRASS = "#B08D4A"
INK = "#1B1824"


def shade_of(c, lo=0.55, hi=1.45, ref=0.12):
    """The default's lightness structure as a multiplier (so a flat colour keeps the painted AO / edge light)."""
    return np.clip(c.lum / ref, lo, hi)


def tint(c, rgb, hex_, amt, lo=0.55, hi=1.45, ref=0.12):
    """Replace colour with hex_ where amt, keeping the default's lightness structure."""
    base = fl.hex_lin(hex_)[None, :] * shade_of(c, lo, hi, ref)[:, None]
    return rgb + (np.clip(base, 0, 1) - rgb) * np.clip(amt, 0, 1)[:, None]


def airmail_band(c, rgb, rough, mask, phase, density=40.0, slant=6.0, ang=None):
    """Diagonal airmail bars (muted blue / cream / oxblood) inside `mask`, around the z axis."""
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    a = np.arctan2(y, x) if ang is None else ang
    t = (a / (2 * np.pi) * density + z * slant + phase) % 1.0
    blue = smooth(0.30 - np.abs(t - 0.15), 0.0, 0.03)
    red = smooth(0.30 - np.abs(t - 0.65), 0.0, 0.03)
    cream = np.clip(1.0 - blue - red, 0, 1)
    rgb = mix(rgb, BLUE, blue * mask * 0.95)
    rgb = mix(rgb, OXBLOOD, red * mask * 0.95)
    rgb = mix(rgb, PARCHMENT, cream * mask * 0.92)
    rough = rough + 0.10 * mask
    return rgb, rough


def postmark(c, rgb, rough, cx, cz, r, side=-1.0, amt=0.65, lines=True, color=OXBLOOD, ycut=0.2):
    """A circular postmark (double ring, a date bar and wavy cancellation lines) on the front (side -1) or back."""
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    facing = smooth(c.nrm[:, 1] * side, 0.0, 0.35)  # side -1 = front (-Y normals), +1 = back
    d = np.hypot(x - cx, z - cz)
    ring = smooth(0.018 - np.abs(d - r), 0.0, 0.012) + smooth(0.014 - np.abs(d - r * 0.76), 0.0, 0.010)
    bar = smooth(r * 0.12 - np.abs(z - cz), 0.0, 0.01) * smooth(r * 0.7 - np.abs(x - cx), 0.0, 0.015)
    m = np.clip(ring + bar, 0, 1)
    if lines:
        wob = 0.045 * np.sin((x - cx) * 14.0)
        for k in range(4):
            ln = smooth(0.011 - np.abs(z - (cz - r * 0.55 + k * 0.085 + wob)), 0.0, 0.008) * smooth(x - (cx + r * 1.05), 0.0, 0.02) * smooth(
                cx + r * 3.0 - x, 0.0, 0.05
            )
            m = np.maximum(m, ln)
    m = m * facing
    rgb = mix(rgb, color, m * amt)
    return rgb, rough


def stamp(c, rgb, rough, cx, cz, w, h, paper=PARCHMENT, frame=BLUE, mark=OXBLOOD, side=-1.0, amt=0.95):
    """A postage stamp: perforated (scalloped) paper edge, a coloured frame and a dark value mark. Front (side -1) or back."""
    x, z = c.W[:, 0], c.W[:, 2]
    facing = smooth(c.nrm[:, 1] * side, 0.0, 0.35)
    dx = np.abs(x - cx) - w / 2
    dz = np.abs(z - cz) - h / 2
    d = np.maximum(dx, dz)
    scallop = 0.016 * np.abs(np.cos((np.where(dx > dz, z, x)) * 2 * np.pi / 0.07))
    inside = smooth(-d - scallop, 0.0, 0.008)
    inner = smooth(-d - 0.06, 0.0, 0.008)
    core = smooth(-d - 0.11, 0.0, 0.008)
    m = inside * facing
    rgb = mix(rgb, paper, m * amt)
    rgb = mix(rgb, frame, inner * (1.0 - core) * facing * amt)
    rgb = mix(rgb, paper, core * facing * amt * 0.9)
    mk = smooth(0.1 * min(w, h) - np.hypot(x - cx, (z - cz) * 0.8), 0.0, 0.01) * core * facing
    rgb = mix(rgb, mark, mk * amt)
    rough = rough + 0.1 * m
    return rgb, rough
