"""Shared driver of the Monster Mastery animation rungs (candle 2 emote, 5 result pose, 6 social idle, 9 READY animation).

Imported by tools/blender/<monster>/mastery_animations.py (background Blender only; the skin .blend is opened and NEVER saved).
It wraps tools/blender/presentation/anim_common.py (the pipeline of the Midnight Mail pass clips): 30 fps actions named
SS_<Monster>_Mastery_<Role>, a NEW anim .blend (art/blender/monsters/<m>/anim/SS_<M>_Mastery_Anim.blend), the per-frame sampled JSON
(.../anim/export/SS_<M>_Mastery_Clips.json) that tools/roblox/build-monster-clips.mjs turns into KeyframeSequence .rbxmx files, the
validation JSON and one stacked review sheet per monster (docs/art/reference/mastery/clips/<m>_mastery.png).

Roles (src/shared/Catalog/LaunchCatalog.luau LADDER):
  Emote      candle 2, once (Action priority)
  Pose       candle 5, loops as a hold (Action2)
  SocialIdle candle 6, loops, a calm lobby loop (Idle)
  Ready      candle 9, loops (Action2)
  Mastered   candle 10, the MASTERED result pose: a bigger, prouder hold than Pose (both arms thrown up), loops as a hold (Action2)
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(TOOLS, "presentation"))
sys.path.insert(0, TOOLS)
import bpy  # noqa: E402
import numpy as np  # noqa: E402

import anim_common as ac  # noqa: E402

ROLES = ("Emote", "Pose", "SocialIdle", "Ready", "Mastered")
LOOPS = {"Emote": False, "Pose": True, "SocialIdle": True, "Ready": True, "Mastered": True}
DOCS = os.path.join(ac.REPO, "docs", "art", "reference", "mastery", "clips")


def clip(monster, role, keys, markers, interp=None, **extra):
    """One clip spec; the loop flag follows the role. keys: [(frame, key_name)] (a loop ends on its first key)."""
    spec = {"loop": LOOPS[role], "keys": keys, "markers": markers}
    if interp:
        spec["interp"] = interp
    spec.update(extra)
    return f"SS_{monster}_Mastery_{role}", spec


def run(monster, apply_key, clips, bodies=None, arm=None, cams=None, tile=(260, 340), baseline=None, sheet_frames=None, **cfg_extra):
    """clips: {name: spec} from clip(); sheet_frames: {role: [frames]} (default: every key frame once)."""
    low = monster.lower()
    sheets = {}
    for name, spec in clips.items():
        role = name.rsplit("_", 1)[-1]
        if sheet_frames and role in sheet_frames:
            sheets[name] = sheet_frames[role]
        else:
            seen = []
            for f, _ in spec["keys"]:
                if f not in seen:
                    seen.append(f)
            sheets[name] = seen[:-1] if spec["loop"] else seen
    docs_tmp = os.path.join(DOCS, "_" + low)
    cfg = {
        "monster": monster,
        "lower": low,
        "arm": arm,
        "bodies": bodies or [f"SS_{monster}_Default_Body"],
        "apply_key": apply_key,
        "clips": clips,
        "blend_name": f"SS_{monster}_Mastery_Anim.blend",
        "pres_json": f"SS_{monster}_Mastery_Clips.json",
        "docs_dir": docs_tmp,
        "validation_name": "mastery_validation.json",
        "cams": cams or [((-4.5, -13.0, 5.6), (0, 0.2, 3.4), 50), ((-14.0, 0.0, 5.0), (0, 0.2, 3.4), 50)],
        "sheets": sheets,
        "baseline_blend": os.path.join(ac.REPO, "art", "blender", "monsters", low, "default", f"SS_{monster}_Default_Anim.blend"),
        "baseline_clips": baseline or [f"SS_{monster}_Idle", f"SS_{monster}_Run"],
        "tile": tile,
    }
    cfg.update(cfg_extra)
    ac.run(cfg)
    if os.environ.get("SS_NO_RENDER"):
        return
    stack_sheets(low, docs_tmp, list(sheets))


def stack_sheets(low, docs_tmp, names):
    """Stacks the per-clip rows into docs/art/reference/mastery/clips/<m>_mastery.png and removes the temp dir."""
    os.makedirs(DOCS, exist_ok=True)
    rows = []
    paths = []
    for n in names:
        p = os.path.join(docs_tmp, n.replace("SS_", "").lower() + ".png")
        img = bpy.data.images.load(p)
        w, h = img.size
        rows.append(np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4))
        bpy.data.images.remove(img)
        paths.append(p)
    gap = 8
    width = max(r.shape[1] for r in rows)
    height = sum(r.shape[0] for r in rows) + gap * (len(rows) - 1)
    sheet = np.ones((height, width, 4), dtype=np.float32) * np.array([0.1, 0.09, 0.13, 1.0], dtype=np.float32)
    y = height  # pixel rows are bottom-up
    for r in rows:
        y -= r.shape[0]
        sheet[y : y + r.shape[0], : r.shape[1]] = r
        y -= gap
    out = os.path.join(DOCS, f"{low}_mastery.png")
    img = bpy.data.images.new("mastery_sheet", width, height, alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print("SHEET", out)
    val = os.path.join(docs_tmp, "mastery_validation.json")
    if os.path.exists(val):
        dst = os.path.join(DOCS, f"{low}_mastery_validation.json")
        if os.path.exists(dst):
            os.remove(dst)
        os.replace(val, dst)
    for p in paths:
        try:
            os.remove(p)
        except OSError:
            pass
    try:
        os.rmdir(docs_tmp)
    except OSError:
        pass
