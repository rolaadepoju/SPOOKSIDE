"""Shared driver of the Monster Collection clips: the three Coin animation cosmetics every monster sells and the Monster Trunk rolls.

Imported by tools/blender/<monster>/collection_animations.py (background Blender only; the skin .blend is opened and NEVER saved).
Same pipeline as tools/blender/mastery/mastery_common.py (it wraps tools/blender/presentation/anim_common.py): 30 fps actions named
SS_<Monster>_Collection_<Role>, a NEW anim .blend (art/blender/monsters/<m>/anim/SS_<M>_Collection_Anim.blend), the per-frame sampled
JSON (.../anim/export/SS_<M>_Collection_Clips.json) that tools/roblox/build-monster-clips.mjs turns into KeyframeSequence .rbxmx files,
the validation JSON and one stacked review sheet per monster (docs/art/reference/collection/clips/<m>_collection.png).

Roles (src/shared/Catalog/CollectionArt.luau, item ids <monster>_idle_coin / _ready_coin / _pose_coin):
  SocialIdle  loops, the Hub plaza body's idle (Idle priority)
  Ready       loops, the hero preview's READY clip (Monster Select, Locker) (Action2)
  Pose        loops as a hold, the Top 3 stage and the Locker / Monster Select result pose (Action2)

These are everyday personality moments, never the Mastery candle-flame pride (no raised "flame" fist): each must read as a
different clip from the monster's Mastery, Midnight Mail and default presentation clips at gameplay camera distance.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(TOOLS, "mastery"))
sys.path.insert(0, os.path.join(TOOLS, "presentation"))
sys.path.insert(0, TOOLS)

import anim_common as ac  # noqa: E402
import mastery_common as mc  # noqa: E402

ROLES = ("SocialIdle", "Ready", "Pose")
LOOPS = {"SocialIdle": True, "Ready": True, "Pose": True}
DOCS = os.path.join(ac.REPO, "docs", "art", "reference", "collection", "clips")


def clip(monster, role, keys, markers, interp=None, **extra):
    """One clip spec. keys: [(frame, key_name)]; every role loops, so the last key repeats the first."""
    assert role in ROLES, role
    spec = {"loop": LOOPS[role], "keys": keys, "markers": markers}
    if interp:
        spec["interp"] = interp
    spec.update(extra)
    return f"SS_{monster}_Collection_{role}", spec


def run(monster, apply_key, clips, bodies=None, arm=None, cams=None, tile=(260, 340), baseline=None, sheet_frames=None, **cfg_extra):
    """clips: {name: spec} from clip(). Writes the Collection files (never the Mastery ones)."""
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
        "blend_name": f"SS_{monster}_Collection_Anim.blend",
        "pres_json": f"SS_{monster}_Collection_Clips.json",
        "docs_dir": docs_tmp,
        "validation_name": "collection_validation.json",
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
    mc_stack(low, docs_tmp, list(sheets))


def mc_stack(low, docs_tmp, names):
    """Stacks the rows into docs/art/reference/collection/clips/<m>_collection.png (mastery_common's stacker, other names)."""
    os.makedirs(DOCS, exist_ok=True)
    val = os.path.join(docs_tmp, "collection_validation.json")
    if os.path.exists(val):
        os.replace(val, os.path.join(DOCS, f"{low}_collection_validation.json"))
    saved = mc.DOCS
    mc.DOCS = DOCS
    try:
        mc.stack_sheets(low, docs_tmp, names)
    finally:
        mc.DOCS = saved
    # stack_sheets names its outputs <m>_mastery*; give them the collection names.
    for old, new in ((f"{low}_mastery.png", f"{low}_collection.png"), (f"{low}_mastery_validation.json", f"{low}_collection_validation.json")):
        src = os.path.join(DOCS, old)
        if os.path.exists(src):
            os.replace(src, os.path.join(DOCS, new))
