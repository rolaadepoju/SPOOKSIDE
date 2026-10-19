"""Contact sheet of the nine Coin finishes (background Blender only; numpy + bpy images, no extra packages).

  blender -b --factory-startup --python tools/blender/skins/contact_sheet.py -- [night|studio]

Tiles docs/art/<m>/skins/<look>_compare.png (left = default, right = finish; top = 3/4 view, bottom = back) for the nine
monsters into docs/art/skins/COIN_FINISHES_SHEET.png (night look) or COIN_FINISHES_SHEET_STUDIO.png, each cell halved in
size and labelled in a built-in 5x7 bitmap font.
"""

import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))

CELLS = [
    ("werewolf", "WEREWOLF", "RAINWALKER"),
    ("witch", "WITCH", "TEA AND INK"),
    ("ghost", "GHOST", "MOONWASH"),
    ("skeleton", "SKELETON", "AGED IVORY"),
    ("mummy", "MUMMY", "TEA-STAINED LINEN"),
    ("patchwork", "PATCHWORK", "SUNDAY STITCH"),
    ("scarecrow", "SCARECROW", "BLUE HARVEST"),
    ("gargoyle", "GARGOYLE", "MOSSED SLATE"),
    ("slime", "SLIME", "BLACKBERRY"),
]

FONT = {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01111 10000 10000 10000 10000 10000 01111", "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01111 10000 10000 10011 10001 10001 01111", "H": "10001 10001 10001 11111 10001 10001 10001",
    "I": "11111 00100 00100 00100 00100 00100 11111", "J": "00111 00010 00010 00010 00010 10010 01100",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 11001 10101 10011 10001 10001 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
    "Q": "01110 10001 10001 10001 10101 10010 01101", "R": "11110 10001 10001 11110 10100 10010 10001",
    "S": "01111 10000 10000 01110 00001 00001 11110", "T": "11111 00100 00100 00100 00100 00100 00100",
    "U": "10001 10001 10001 10001 10001 10001 01110", "V": "10001 10001 10001 10001 10001 01010 00100",
    "W": "10001 10001 10001 10101 10101 11011 10001", "X": "10001 10001 01010 00100 01010 10001 10001",
    "Y": "10001 10001 01010 00100 00100 00100 00100", "Z": "11111 00001 00010 00100 01000 10000 11111",
    "-": "00000 00000 00000 11111 00000 00000 00000", " ": "00000 00000 00000 00000 00000 00000 00000",
    ":": "00000 00100 00100 00000 00100 00100 00000", "/": "00001 00010 00010 00100 01000 01000 10000",
}


def text_mask(s, scale):
    cols = []
    for ch in s:
        rows = FONT.get(ch, FONT[" "]).split()
        g = np.array([[int(c) for c in r] for r in rows], dtype=np.float32)
        cols.append(np.pad(g, ((0, 0), (0, 1))))
    m = np.concatenate(cols, axis=1)
    return np.kron(m, np.ones((scale, scale), dtype=np.float32))


def put_text(img, s, x, y, scale, color):
    """img is top-first (h, w, 3)."""
    m = text_mask(s, scale)
    h, w = m.shape
    img[y : y + h, x : x + w] = img[y : y + h, x : x + w] * (1 - m[..., None]) + np.array(color) * m[..., None]


def load_top_first(path):
    im = bpy.data.images.load(path)
    im.colorspace_settings.name = "Non-Color"
    w, h = im.size
    a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1, :, :3]
    bpy.data.images.remove(im)
    return a


def half(a):
    h, w = a.shape[:2]
    return a.reshape(h // 2, 2, w // 2, 2, 3).mean(axis=(1, 3))


def main():
    look = (sys.argv[sys.argv.index("--") + 1 :] or ["night"])[0]
    out = os.path.join(REPO, "docs", "art", "skins", "COIN_FINISHES_SHEET.png" if look == "night" else "COIN_FINISHES_SHEET_STUDIO.png")
    cells = []
    for key, name, finish in CELLS:
        a = half(load_top_first(os.path.join(REPO, "docs", "art", key, "skins", f"{look}_compare.png")))
        h, w = a.shape[:2]
        bar = np.full((52, w, 3), 0.09, dtype=np.float32)
        put_text(bar, f"{name} - {finish}", 12, 8, 3, (0.93, 0.89, 0.78))
        put_text(bar, "DEFAULT", 12, 36, 2, (0.65, 0.65, 0.72))
        put_text(bar, "FINISH", w // 2 + 12, 36, 2, (0.65, 0.65, 0.72))
        cells.append(np.concatenate([bar, a], axis=0))
    ch, cw = cells[0].shape[:2]
    gap = 6
    sheet = np.full((3 * ch + 4 * gap, 3 * cw + 4 * gap, 3), 0.04, dtype=np.float32)
    for i, c in enumerate(cells):
        r, k = divmod(i, 3)
        sheet[gap + r * (ch + gap) : gap + r * (ch + gap) + ch, gap + k * (cw + gap) : gap + k * (cw + gap) + cw] = c
    os.makedirs(os.path.dirname(out), exist_ok=True)
    h, w = sheet.shape[:2]
    img = bpy.data.images.new("sheet", w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels = np.concatenate([sheet[::-1], np.ones((h, w, 1), dtype=np.float32)], axis=-1).ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    print("SHEET", out, w, "x", h)


main()
