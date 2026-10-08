"""Tile review renders into one contact sheet (background Blender, numpy).

  blender -b --factory-startup --python tools/blender/werewolf/contact_sheet.py -- <out.png> <cols> <in1.png> <in2.png> ...
"""
import sys

import bpy
import numpy as np


def load(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    return px


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out, cols, paths = argv[0], int(argv[1]), argv[2:]
    tiles = [load(p) for p in paths]
    th = max(t.shape[0] for t in tiles)
    tw = max(t.shape[1] for t in tiles)
    rows = (len(tiles) + cols - 1) // cols
    sheet = np.ones((rows * th, cols * tw, 4), dtype=np.float32)
    for i, t in enumerate(tiles):
        r, c = divmod(i, cols)
        y0 = (rows - 1 - r) * th  # Blender pixels are bottom-up
        sheet[y0:y0 + t.shape[0], c * tw:c * tw + t.shape[1]] = t
    img = bpy.data.images.new("sheet", cols * tw, rows * th, alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    print("sheet", out)


main()
