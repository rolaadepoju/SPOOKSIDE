"""Export a Vampire skin variant blend as FBX (background Blender only; the .blend is never saved).

  blender -b --factory-startup art/blender/vampire/skins/Vampire_<Variant>.blend \
      --python tools/blender/vampire/skins/export_skin_variant.py

Same settings as the default (tools/blender/export_skin.py, unchanged). Writes SS_Vampire_<Variant>.fbx next to the
variant's texture PNGs in art/blender/vampire/skins/export/ (the materials already reference those PNGs, so the FBX
stores relative texture paths the 3D Importer finds).
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, os.path.join(HERE, "..", ".."))
import export_skin  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
OUT = os.path.join(REPO, "art", "blender", "vampire", "skins", "export")


def main():
    if not bpy.app.background:
        raise SystemExit("export_skin_variant.py: run in background Blender only")
    stem = os.path.splitext(os.path.basename(bpy.data.filepath))[0].replace("Vampire_", "SS_Vampire_")
    for img in bpy.data.images:
        if img.filepath and img.source == "FILE":
            img.filepath = os.path.join(OUT, os.path.basename(bpy.path.abspath(img.filepath)))
    export_skin.sockets_to_markers()
    export_skin.select_exportable()
    export_skin.export_fbx(os.path.join(OUT, stem + ".fbx"))
    print("exported", os.path.join(OUT, stem + ".fbx"))


main()
