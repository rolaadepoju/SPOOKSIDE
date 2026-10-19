"""Contact sheet of the nine premium skins (background Blender only; reads the review renders, saves nothing else).

  blender -b --factory-startup --python tools/blender/skins/premium/contact_sheet_premium.py

Columns: werewolf, witch, ghost, skeleton, mummy, patchwork, scarecrow, gargoyle, slime. Rows: default 3/4 (studio),
premium 3/4 (studio), premium 3/4 (night approximation), accessory close-up. Writes docs/art/skins/PREMIUM_SKINS_SHEET.png.
"""

import os

import bpy
import numpy as np

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", ".."))
MONSTERS = ["werewolf", "witch", "ghost", "skeleton", "mummy", "patchwork", "scarecrow", "gargoyle", "slime"]
TW, TH = 350, 450


def load(path):
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1, :, :3].copy()  # top row first
    bpy.data.images.remove(img)
    return a


def fit(a):
    h, w = a.shape[:2]
    fy, fx = max(h // TH, 1), max(w // TW, 1)
    f = min(fy, fx)
    a = a[: h - h % f, : w - w % f]
    a = a.reshape(a.shape[0] // f, f, a.shape[1] // f, f, 3).mean(axis=(1, 3))
    out = np.full((TH, TW, 3), 0.2, dtype=np.float32)
    hh, ww = min(TH, a.shape[0]), min(TW, a.shape[1])
    y0, x0 = (TH - hh) // 2, (TW - ww) // 2
    out[y0 : y0 + hh, x0 : x0 + ww] = a[:hh, :ww]
    return out


def tile(key, which):
    d = os.path.join(REPO, "docs", "art", key, "skins")
    p = {"vs": "premium_vs_default.png", "night": "premium_night.png", "close": "premium_closeup.png"}[
        {"default": "vs", "premium": "vs", "night": "night", "close": "close"}[which]
    ]
    path = os.path.join(d, p)
    if not os.path.exists(path):
        return np.full((TH, TW, 3), 0.1, dtype=np.float32)
    a = load(path)
    h, w = a.shape[:2]
    if which == "default":
        a = a[: h // 2, : w // 2]
    elif which == "premium":
        a = a[: h // 2, w // 2 :]
    elif which == "night":
        a = a[:, : w // 2]
    return fit(a)


def main():
    rows = []
    for which in ("default", "premium", "night", "close"):
        rows.append(np.concatenate([tile(k, which) for k in MONSTERS], axis=1))
    sheet = np.concatenate(rows, axis=0)
    h, w = sheet.shape[:2]
    for i in range(1, len(MONSTERS)):  # thin separators
        sheet[:, i * TW - 1 : i * TW + 1] = 0.05
    out = os.path.join(REPO, "docs", "art", "skins", "PREMIUM_SKINS_SHEET.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    img = bpy.data.images.new("sheet", w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    a = np.concatenate([sheet[::-1], np.ones((h, w, 1), dtype=np.float32)], axis=-1)
    img.pixels = a.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    print("WROTE", out, w, h)


main()
