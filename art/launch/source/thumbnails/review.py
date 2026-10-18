"""Review sheets for the SPOOKSIDE thumbnails: a contact sheet and the small-size checks.

Roblox shows experience thumbnails small in lists and carousels, so every thumbnail is also
written at 480x270 and 320x180 (Lanczos), plus one sheet that shows all six at those sizes 1:1
on a dark page.

  python3 art/launch/source/thumbnails/review.py      (needs Pillow)

Writes art/launch/thumbnails/review/contact_sheet.png, small_sizes.png and small/<name>_<w>.png.
"""

import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
OUT = os.path.join(REPO, "art", "launch", "thumbnails")
REVIEW = os.path.join(OUT, "review")
NAMES = ["main_gameplay", "who_are_you_picking", "keep_the_pumpkin", "ranked", "monster_unlock", "friends_chaos"]
PAGE = (25, 27, 29)  # a dark list page
LABEL = (200, 200, 205)


def main():
    os.makedirs(os.path.join(REVIEW, "small"), exist_ok=True)
    imgs = {n: Image.open(os.path.join(OUT, n + ".png")).convert("RGB") for n in NAMES}
    # contact sheet: 3 x 2 at 640x360 with a 24 px gutter and labels
    cw, ch, g, lab = 640, 360, 24, 30
    sheet = Image.new("RGB", (3 * cw + 4 * g, 2 * (ch + lab) + 3 * g), PAGE)
    d = ImageDraw.Draw(sheet)
    for i, n in enumerate(NAMES):
        x = g + (i % 3) * (cw + g)
        y = g + (i // 3) * (ch + lab + g)
        sheet.paste(imgs[n].resize((cw, ch), Image.LANCZOS), (x, y))
        d.text((x, y + ch + 8), f"{i + 1}. {n}.png", fill=LABEL)
    sheet.save(os.path.join(REVIEW, "contact_sheet.png"))
    # small sizes, 1:1
    rows = [(480, 270), (320, 180)]
    sw = g + 6 * (480 + g)
    sh = g + sum(h + lab + g for _, h in rows)
    small = Image.new("RGB", (sw, sh), PAGE)
    d = ImageDraw.Draw(small)
    y = g
    for w, h in rows:
        x = g
        for n in NAMES:
            im = imgs[n].resize((w, h), Image.LANCZOS)
            im.save(os.path.join(REVIEW, "small", f"{n}_{w}.png"))
            small.paste(im, (x, y))
            d.text((x, y + h + 6), f"{n} {w}x{h}", fill=LABEL)
            x += w + g
        y += h + lab + g
    small.save(os.path.join(REVIEW, "small_sizes.png"))
    print("review sheets written")


if __name__ == "__main__":
    main()
