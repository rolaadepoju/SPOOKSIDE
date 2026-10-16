"""Stack images into a before/after sheet (background Blender only).

  blender -b --factory-startup --python tools/blender/vampire/polish_compare.py -- <out.png> <cols> <img> <img> ...
"""

import os
import sys

import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1 :]
out, cols, paths = os.path.abspath(argv[0]), int(argv[1]), [os.path.abspath(p) for p in argv[2:]]
imgs = []
for p in paths:
    img = bpy.data.images.load(p)
    w, h = img.size
    imgs.append(np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4))
th, tw = max(t.shape[0] for t in imgs), max(t.shape[1] for t in imgs)
rows = (len(imgs) + cols - 1) // cols
sheet = np.ones((rows * th, cols * tw, 4), dtype=np.float32)
for i, t in enumerate(imgs):
    r, c = divmod(i, cols)
    y0 = (rows - 1 - r) * th
    sheet[y0 : y0 + t.shape[0], c * tw : c * tw + t.shape[1]] = t
img = bpy.data.images.new("sheet", cols * tw, rows * th, alpha=True)
img.pixels = sheet.ravel()
img.filepath_raw = out
img.file_format = "PNG"
img.save()
print("sheet", out)
