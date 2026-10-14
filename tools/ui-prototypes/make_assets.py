"""Cut the Blender review renders into transparent WebP portraits for the static UI mockups.

The renders live in Git LFS (art/renders/**). Pull them first:

    git lfs pull --include="art/renders/werewolf/e2_moonkey_34.png,art/renders/witch/passC_shaded_34.png,art/renders/ghost/g2c_shaded_34.png,art/renders/skeleton/s2b_shaded_34.png,art/renders/hub/hub_gate_front.png"
    python3 tools/ui-prototypes/make_assets.py

These are WIP review renders (viewport shading, some with visible topology), used only as stand-ins
until the approved Blender beauty renders for UI portraits exist (art-bible section 17). They are
mockup inputs, never runtime assets.
"""

import math
import os

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(os.path.dirname(__file__), "assets")


def key(im, bg, t0=14, t1=46):
    """Make pixels near the flat background colour transparent, with a soft edge."""
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            d = math.sqrt((r - bg[0]) ** 2 + (g - bg[1]) ** 2 + (b - bg[2]) ** 2)
            alpha = 0 if d < t0 else (255 if d > t1 else int(255 * (d - t0) / (t1 - t0)))
            px[x, y] = (r, g, b, min(a, alpha))
    return im


def first_figure(im):
    """The first figure in a turnaround strip: columns separated by empty background."""
    alpha = im.split()[3]
    w, h = im.size
    start = None
    for x in range(w):
        filled = any(alpha.getpixel((x, y)) > 40 for y in range(0, h, 3))
        if filled and start is None:
            start = x
        if not filled and start is not None and x - start > 30:
            return im.crop((start, 0, x, h))
    return im


def save(im, name, height):
    im = im.crop(im.getbbox())
    im = im.resize((int(im.width * height / im.height), height), Image.LANCZOS)
    im.save(os.path.join(OUT, name), "WEBP", quality=88, method=6)
    print(name, im.size)


def main():
    os.makedirs(OUT, exist_ok=True)
    r = lambda p: Image.open(os.path.join(ROOT, p))
    save(key(r("art/renders/werewolf/e2_moonkey_34.png"), (41, 53, 76)), "werewolf.webp", 640)
    grey = (206, 206, 212)
    save(first_figure(key(r("art/renders/witch/passC_shaded_34.png"), grey)), "witch.webp", 640)
    save(first_figure(key(r("art/renders/ghost/g2c_shaded_34.png"), grey)), "ghost.webp", 640)
    save(first_figure(key(r("art/renders/skeleton/s2b_shaded_34.png"), grey)), "skeleton.webp", 640)
    save(key(r("art/renders/hub/hub_gate_front.png"), (41, 43, 64)), "gate.webp", 720)


if __name__ == "__main__":
    main()
