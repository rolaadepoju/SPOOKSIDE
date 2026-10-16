"""Tile PNGs into one sheet (background Blender only; uses bpy images, no extra Python packages).

  blender -b --factory-startup --python tools/blender/vampire/skins/compose_sheet.py -- <out.png> <cols> <a.png> <b.png> ...

Images are placed row by row, `cols` per row; all must share one size.
"""

import sys

import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1 :]
out, cols, files = argv[0], int(argv[1]), argv[2:]
imgs = []
for f in files:
    im = bpy.data.images.load(f)
    w, h = im.size
    imgs.append(np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4))
h, w = imgs[0].shape[:2]
rows = (len(imgs) + cols - 1) // cols
sheet = np.ones((rows * h, cols * w, 4), dtype=np.float32)
for i, a in enumerate(imgs):
    r, c = divmod(i, cols)
    sheet[(rows - 1 - r) * h : (rows - r) * h, c * w : (c + 1) * w] = a  # image rows run bottom-up
res = bpy.data.images.new("sheet", cols * w, rows * h, alpha=False)
res.pixels = sheet.ravel()
res.filepath_raw = out
res.file_format = "PNG"
res.save()
print("sheet", out, cols * w, "x", rows * h)
