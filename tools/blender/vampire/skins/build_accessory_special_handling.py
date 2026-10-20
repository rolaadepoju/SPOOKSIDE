"""Special Handling accessory: a shipping tag on a twine loop and a wax-sealed envelope in the breast (background Blender only).

  blender -b --factory-startup art/blender/vampire/skins/Vampire_SpecialHandling.blend \
      --python tools/blender/vampire/skins/build_accessory_special_handling.py

Run after `build_skin.py -- SpecialHandling`. Adds ONE skinned mesh, SS_Mm_Skin_Special_Handling_Accessory, to that blend (its
own file; the default skin is never opened here) and saves it in place:
  - a kraft shipping tag with a brass eyelet and a stamped line, hung on a twine loop that runs from the collar roll to the
    eyelet (resting on the coat's front, below the chin)
  - a parchment envelope with a wax seal tucked into the left breast, above the strapping tape
Nothing is near the crown or the eyes: HatAttachment (z 6.06) and the carry crown stay free. Everything is weighted to the
contract bone UpperTorso only (second influence Head unused). Own 256 colour and 128 roughness map, third material (limit 3).
Budget: the default body is 7,413 triangles; the validator allows 8,000.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PREM = os.path.join(HERE, "..", "..", "skins", "premium")
sys.path.insert(0, os.path.join(HERE, "..", "..", "skins"))
sys.path.insert(0, PREM)
import premium_lib as pl  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
EXPORT_DIR = os.path.join(REPO, "art", "blender", "vampire", "skins", "export")
NAME = "SS_Mm_Skin_Special_Handling_Accessory"
BANDS = [
    ("kraft", "#7A5E3C", "#BC9A68", 0.80),
    ("twine", "#7A6A44", "#C9B380", 0.88),
    ("brass", "#6C5230", "#D3B576", 0.30),
    ("paper", "#B9AE92", "#F0E7CD", 0.85),
    ("wax", "#4A2428", "#8A4A50", 0.40),
    ("ink", "#1B1824", "#4A4252", 0.75),
]


def build(acc, surf):
    up = Vector((0, 0, 1))
    right = Vector((1, 0, 0))
    # shipping tag: hangs just below the collar roll, centre-left
    p, n = surf.surf((-0.12, -8.0, 2.88), (0, 1, 0), lift=0.06, back=0.0)
    n = Vector(n)
    upv = (up - n * n.dot(up)).normalized()
    r = upv.cross(n).normalized() * -1.0
    c = p + n * 0.03
    w, h = 0.62, 0.80
    pts = [
        c + upv * h * 0.55,
        c + r * w * 0.5 + upv * h * 0.25,
        c + r * w * 0.5 - upv * h * 0.5,
        c - r * w * 0.5 - upv * h * 0.5,
        c - r * w * 0.5 + upv * h * 0.25,
    ]
    acc.poly_prism(pts, -n, 0.04, 3)  # paper tag
    acc.disc(c + upv * h * 0.35 + n * 0.025, r, upv, n, 0.06, 6, 2)  # brass eyelet
    acc.box(c - upv * h * 0.22 + n * 0.03, (0.40, 0.02, 0.06), 5, basis=(r, n, upv))  # stamped line
    acc.box(c - upv * h * 0.34 + n * 0.03, (0.30, 0.02, 0.06), 5, basis=(r, n, upv))
    # twine loop: collar roll (both sides of the neck) down to the eyelet
    eye = c + upv * h * 0.35 + n * 0.04
    for sx in (-1.0, 1.0):
        top, _ = surf.surf((sx * 0.34, -8.0, 3.62), (0, 1, 0), lift=0.07, back=0.0)
        mid, _ = surf.surf((sx * 0.22, -8.0, 3.28), (0, 1, 0), lift=0.08, back=0.0)
        acc.tube(pl.catmull([top, mid, eye], 3), 0.03, 3, 1)
    # envelope tucked into the left breast (character's right = +X on screen left): tilted, with a wax seal
    q, m = surf.surf((0.72, -8.0, 2.95), (0, 1, 0), lift=0.05, back=0.0)
    m = Vector(m)
    ez = (up - m * m.dot(up)).normalized()
    ex = ez.cross(m).normalized() * -1.0
    tilt = (ez * 0.94 + ex * 0.34).normalized()
    ex2 = (ex - tilt * ex.dot(tilt)).normalized()
    ctr = q + m * 0.04 + tilt * 0.06
    acc.box(ctr, (0.68, 0.06, 0.48), 3, basis=(ex2, m, tilt))  # envelope
    fl = ctr + tilt * 0.08 + m * 0.04
    tip = ctr - tilt * 0.02 + m * 0.04
    corners = [ctr + ex2 * -0.34 + tilt * 0.24 + m * 0.04, tip, ctr + ex2 * 0.34 + tilt * 0.24 + m * 0.04]
    acc.poly_prism(corners, m, 0.02, 0)  # flap
    acc.disc(tip + m * 0.08, ex2, tilt, m, 0.12, 8, 4, depth=0.06)  # wax seal


def main():
    if not bpy.app.background:
        raise SystemExit("build_accessory_special_handling.py: run in background Blender only")
    path = bpy.data.filepath
    if "SpecialHandling" not in os.path.basename(path):
        raise SystemExit("open art/blender/vampire/skins/Vampire_SpecialHandling.blend")
    rig = bpy.data.objects["SS_Vampire_Default_Rig"]
    body = bpy.data.objects["SS_Vampire_Default_Body"]
    for old in [o for o in bpy.data.objects if o.name == NAME]:
        bpy.data.objects.remove(old, do_unlink=True)
    surf = pl.Surface(body)
    acc = pl.Acc()
    build(acc, surf)
    obj, tris, paths = pl.finish_accessory(
        acc, "Vampire", rig, ("UpperTorso", "Head"), lambda co: 1.0, BANDS, EXPORT_DIR, acc_name=NAME, mat_name="M_Vampire_SpecialHandling_Accessory"
    )
    print("ACCESSORY triangles", tris)
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            o.data.pose_position = "POSE"
    assert os.path.abspath(bpy.data.filepath).endswith("Vampire_SpecialHandling.blend")
    bpy.ops.wm.save_mainfile()


main()
