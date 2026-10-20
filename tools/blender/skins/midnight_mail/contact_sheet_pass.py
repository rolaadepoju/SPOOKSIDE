"""Contact sheet of the seven Midnight Mail pass skins (background Blender only; reads the review renders, saves nothing else).

  blender -b --factory-startup --python tools/blender/skins/midnight_mail/contact_sheet_pass.py

Columns in tier order: Dead Letter Clerk (witch, t1), Parcel Post (skeleton, t10), Special Handling (vampire, t16), Postage Paid
(werewolf, free t16), Lost Letter (ghost, t20), Airmail (mummy, t26), Night Courier (werewolf, t30). Rows: default 3/4, pass 3/4
(studio), pass back, pass 3/4 under the night grade approximation, close-up. Blender stand-ins, NOT Studio captures.
Writes docs/art/battle_pass/MIDNIGHT_MAIL_SKINS_SHEET.png.
"""

import os

import bpy
import numpy as np

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", ".."))
SK = os.path.join(REPO, "docs", "art", "battle_pass", "skins")
TW, TH = 350, 450
W, Hh = 700, 900  # review render size


def load(name):
    path = os.path.join(SK, name)
    if not os.path.exists(path):
        return None
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1, :, :3].copy()  # top row first
    bpy.data.images.remove(img)
    return a


def fit(a):
    if a is None:
        return np.full((TH, TW, 3), 0.1, dtype=np.float32)
    h, w = a.shape[:2]
    f = max(min(h // TH, w // TW), 1)
    a = a[: h - h % f, : w - w % f]
    a = a.reshape(a.shape[0] // f, f, a.shape[1] // f, f, 3).mean(axis=(1, 3))
    out = np.full((TH, TW, 3), 0.2, dtype=np.float32)
    hh, ww = min(TH, a.shape[0]), min(TW, a.shape[1])
    y0, x0 = (TH - hh) // 2, (TW - ww) // 2
    out[y0 : y0 + hh, x0 : x0 + ww] = a[:hh, :ww]
    return out


def crop(a, row, col, rows, cols):
    if a is None:
        return None
    h, w = a.shape[:2]
    return a[row * h // rows : (row + 1) * h // rows, col * w // cols : (col + 1) * w // cols]


# (spec, vampire?, werewolf-3-row?)
SKINS = [
    ("dead_letter_clerk", False, False),
    ("parcel_post", False, False),
    ("special_handling", True, False),
    ("postage_paid", False, True),
    ("lost_letter", False, False),
    ("airmail", False, False),
    ("night_courier", False, True),
]


def column(spec, vamp, wolf):
    if vamp:
        return [
            load(f"mm_{spec}_default_34.png"),
            load(f"mm_{spec}_34.png"),
            load(f"mm_{spec}_back.png"),
            load(f"mm_{spec}_night_34.png"),
            load(f"mm_{spec}_front.png"),
        ]
    vs = load(f"mm_{spec}_vs_default.png")
    rows = 3 if wolf else 2
    night = load(f"mm_{spec}_night.png")
    return [
        crop(vs, 1 if wolf else 0, 0, rows, 2),  # default 3/4 (the werewolf sheet is front, 3/4, back)
        load(f"mm_{spec}_34.png"),
        load(f"mm_{spec}_back.png"),
        crop(night, 0, 0, 1, 2),
        load(f"mm_{spec}_closeup.png"),
    ]


def main():
    cols = [[fit(t) for t in column(*s)] for s in SKINS]
    rows = [np.concatenate([cols[c][r] for c in range(len(SKINS))], axis=1) for r in range(5)]
    sheet = np.concatenate(rows, axis=0)
    h, w = sheet.shape[:2]
    for i in range(1, len(SKINS)):
        sheet[:, i * TW - 1 : i * TW + 1] = 0.05
    out = os.path.join(REPO, "docs", "art", "battle_pass", "MIDNIGHT_MAIL_SKINS_SHEET.png")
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
