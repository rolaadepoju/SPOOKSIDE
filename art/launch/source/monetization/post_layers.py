"""Post step for the monetization 3D layers (system python3 + Pillow; no Blender needed).

- Trims each pack render to its object (alpha > 0.5), centres it with an even margin on a 1024
  transparent square, keeping the real contact shadow inside the crop:
  art/launch/monetization/coin_packs/<pack>_render.png
- Writes art/launch/monetization/_layers/layers.json: the object box of every layer (px, in the
  layer's own frame), which the 2D compositor uses to place renders by their feet.

  python3 art/launch/source/monetization/post_layers.py
"""

import json
import os
import sys

from PIL import Image, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
LAYERS = os.path.join(REPO, "art", "launch", "monetization", "_layers")
PACKS = os.path.join(REPO, "art", "launch", "monetization", "coin_packs")


def obj_box(im, thr=128):
    a = im.getchannel("A").point(lambda v: 255 if v > thr else 0)
    return a.getbbox()


def square(im, size=1024, margin=0.08):
    x0, y0, x1, y1 = obj_box(im)
    w, h = x1 - x0, y1 - y0
    side = int(max(w, h) / (1 - 2 * margin))
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    # sit the object a touch low so the shadow under it has room and the top breathes
    box = (int(cx - side / 2), int(cy - side / 2 - side * 0.02), int(cx + side / 2), int(cy + side / 2 - side * 0.02))
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.alpha_composite(im.crop(box))
    out = canvas.resize((size, size), Image.LANCZOS)
    return feather(out, 0.07)


def feather(im, edge):
    """Fade alpha to 0 over the outer `edge` of the frame, so a wide soft shadow never ends in a
    hard crop line. The object sits inside the margin and is untouched."""
    w, h = im.size
    ramp = [min(1.0, min(i, w - 1 - i) / (edge * w)) for i in range(w)]
    rampy = [min(1.0, min(j, h - 1 - j) / (edge * h)) for j in range(h)]
    mask = Image.new("L", (w, h))
    mask.putdata([int(255 * ramp[i] * rampy[j]) for j in range(h) for i in range(w)])
    r, g, b, a = im.split()
    a = ImageChops.multiply(a, mask)
    return Image.merge("RGBA", (r, g, b, a))



def main():
    # --preview: use the quick *_preview layers (for layout work before the finals exist)
    preview = "--preview" in sys.argv
    meta = {}
    for name in sorted(os.listdir(LAYERS)):
        if not name.endswith(".png") or ("_preview" in name) != preview:
            continue
        im = Image.open(os.path.join(LAYERS, name)).convert("RGBA")
        key = name[:-4].replace("_preview", "")
        if preview:
            im = im.resize((round(im.width / 0.35), round(im.height / 0.35)), Image.LANCZOS)
            stand_in = os.path.join(LAYERS, key + ".png")
            if os.path.exists(stand_in):
                continue  # a final exists; never overwrite it with a preview
            im.save(stand_in)  # a stand-in until the final render replaces it
        meta[key] = {"size": list(im.size), "box": list(obj_box(im))}
        if key.startswith("pack_"):
            os.makedirs(PACKS, exist_ok=True)
            sq = square(im)
            out = os.path.join(PACKS, f"{key[5:]}_render.png")
            sq.save(out, optimize=True)
            meta[key]["square_box"] = list(obj_box(sq))
            print("wrote", out)
    with open(os.path.join(LAYERS, "layers.json"), "w") as f:
        json.dump(meta, f, indent=1)
    print("layers.json", len(meta))


if __name__ == "__main__":
    main()
