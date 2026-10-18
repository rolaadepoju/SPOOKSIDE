"""Patchwork M5: FBX export with portable texture references (background Blender only; the .blend is never saved).

  blender -b --factory-startup art/blender/monsters/patchwork/default/SS_Patchwork_Default.blend \
      --python tools/blender/patchwork/export_patchwork.py -- <out_dir> [<out_dir> ...]

Uses tools/blender/export_skin.py unchanged (settings fixed by the character-framework spike), but first copies the
three textures next to the FBX and re-points the materials at those copies, so the FBX stores relative texture paths
and the 3D Importer finds them on any machine. Writes SS_Patchwork_Default.fbx plus SS_Patchwork_Default_Color.png,
_Roughness.png and _Eyes.png into every out_dir. The default out_dirs are art/export/patchwork/default (gitignored
build output) and art/blender/monsters/patchwork/default/export (committed, so the branch carries the import inputs).
"""

import os
import shutil
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import export_skin  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))


def main():
    if not bpy.app.background:
        raise SystemExit("export_patchwork.py: run in background Blender only")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    outs = argv or [
        os.path.join(REPO, "art", "export", "patchwork", "default"),
        os.path.join(REPO, "art", "blender", "monsters", "patchwork", "default", "export"),
    ]
    export_skin.sockets_to_markers()
    export_skin.select_exportable()
    for out in outs:
        os.makedirs(out, exist_ok=True)
        for img in bpy.data.images:
            if img.filepath and img.source == "FILE":
                src = bpy.path.abspath(img.filepath)
                if os.path.exists(src):
                    dst = os.path.join(out, os.path.basename(src))
                    if os.path.abspath(src) != os.path.abspath(dst):
                        shutil.copyfile(src, dst)
                    img.filepath = dst
        export_skin.export_fbx(os.path.join(out, "SS_Patchwork_Default.fbx"))
        print("exported", os.path.join(out, "SS_Patchwork_Default.fbx"))


main()
