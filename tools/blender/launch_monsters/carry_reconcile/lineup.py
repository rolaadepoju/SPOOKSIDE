"""Tile the ten lineup_<Name>.png (CANDIDATE, 3/4-back-high) made by run_reconcile.py into one 5x2 sheet.
blender -b --factory-startup --python lineup.py -- <scratch_dir> <out.png>"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "vampire"))
_a = sys.argv
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

sys.argv = _a
scratch, out = sys.argv[sys.argv.index("--") + 1 :][:2]
names = ["Werewolf", "Witch", "Ghost", "Skeleton", "Vampire", "Mummy", "Patchwork", "Scarecrow", "Gargoyle", "Slime"]
rv.tile([os.path.join(scratch, "lineup_%s.png" % n) for n in names], out, 5)
