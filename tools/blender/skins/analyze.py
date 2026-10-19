"""Print the dominant colours of a default Color texture (to choose anchor pairs). Background Blender only.

  blender -b --factory-startup <default.blend> --python tools/blender/skins/analyze.py -- <Monster> [k]
"""
import os, sys
import bpy
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import finish_core as fc, finish_lib as fl

fc.need_background()
argv = sys.argv[sys.argv.index("--") + 1 :]
monster = argv[0]
k = int(argv[1]) if len(argv) > 1 else 12
body = fc.body_object(monster)
img = next(n.image for n in body.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE" and "Color" in n.image.name)
path = bpy.path.abspath(img.filepath)
print("COLOR", path)
tex = fc.read_png_raw(path)
maps = fc.bake_geometry_maps(body, 1024)
cov = maps["cov"]
print("cov frac", cov.mean(), "bbmin", maps["bbmin"], "bbsize", maps["bbsize"], "alpha min", tex[..., 3].min())
rgb = fl.srgb_to_lin(tex[cov][:, :3])
for hx, fr in fl.kmeans_oklab(rgb, k):
    print("ANCHOR", hx, round(fr, 3))
# also list the sub-palettes of the rarer hues (the main k-means is dominated by the biggest colour family)
lab = fl.to_oklab(rgb)
for name, m in (("COOL", lab[:, 2] < -0.012), ("RED", (lab[:, 1] > 0.05)), ("BRIGHT", lab[:, 0] > 0.8), ("GREEN", (lab[:, 1] < -0.02) & (lab[:, 2] > 0.0))):
    if m.sum() > 200:
        print(name, "frac", round(float(m.mean()), 4), [(h, round(f, 2)) for h, f in fl.kmeans_oklab(rgb[m], 4)])
