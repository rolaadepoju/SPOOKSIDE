"""Build a Coin finish skin (Skin Alt) for one monster (background Blender only).

  blender -b --factory-startup art/blender/monsters/<m>/default/SS_<M>_Default.blend \
      --python tools/blender/skins/build_finish.py -- <Monster>

Opens the DEFAULT blend (never saved: the result goes to a NEW file, art/blender/monsters/<m>/skins/SS_<M>_Skin_Alt.blend)
and keeps mesh, UVs, rig, weights, sockets and the Eyes/Face/Glow object byte for byte. Only the body Color and
Roughness textures change (same sizes as the default: 1024 and 512):
  1. the default Color texture is translated region by region to the finish palette (finish_defs.py anchors, Oklab
     soft assignment, gamut mapped), which keeps the default's painted structure (AO, edge light, strands)
  2. a per-finish detail pass (finish_details.py) paints motifs from the mesh's own world position and normal baked
     onto the existing UVs, plus a roughness delta
Writes art/textures/<m>/skins/alt/SS_<M>_Skin_Alt_Color.png and _Roughness.png, the new blend and
docs/art/<m>/skins/finish_report.json (sizes, mesh hash before/after, palette).
Object names stay SS_<M>_Default_* ON PURPOSE (the runtime finds the body and bones by those names).
"""

import json
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import finish_core as fc  # noqa: E402
import finish_defs as fd  # noqa: E402
import finish_details as det  # noqa: E402
import finish_lib as fl  # noqa: E402


def main():
    fc.need_background()
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if not argv or argv[0] not in fd.FINISHES:
        raise SystemExit(f"usage: ... -- <{'|'.join(fd.FINISHES)}>")
    monster = argv[0]
    fin = fd.FINISHES[monster]
    key = monster.lower()
    src = os.path.basename(bpy.data.filepath)
    if src != f"SS_{monster}_Default.blend":
        raise SystemExit(f"open art/blender/monsters/{key}/default/SS_{monster}_Default.blend (read only) as the base")
    body = fc.body_object(monster)
    mat = body.data.materials[0]
    nodes = {n.image.name: n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image}
    color_node = next(n for k, n in nodes.items() if "Color" in k)
    rough_node = next(n for k, n in nodes.items() if "Roughness" in k)
    color_path = bpy.path.abspath(color_node.image.filepath)
    rough_path = bpy.path.abspath(rough_node.image.filepath)
    before = fc.mesh_hash(body)
    print("MESH HASH default", before)

    tex = fc.read_png_raw(color_path)
    rough_tex = fc.read_png_raw(rough_path)
    size = tex.shape[0]
    maps = fc.bake_geometry_maps(body, size)
    sel = (maps["pos"].reshape(-1, 3).any(axis=1))  # painted texels and their bleed margin
    flat = tex.reshape(-1, 4)
    rgb_old = fl.srgb_to_lin(flat[sel, :3])
    print("texels translated:", int(sel.sum()), "of", sel.size)
    rgb = fl.translate(rgb_old, fin["anchors"], fin.get("sigma", 0.075))

    pos = maps["pos"].reshape(-1, 3)[sel].astype(np.float64)
    W = maps["bbmin"] + pos * maps["bbsize"]
    ctx = det.Ctx(
        W=W,
        Q=pos * maps["bbsize"],
        H=pos[:, 2],
        nrm=maps["nrm"].reshape(-1, 3)[sel].astype(np.float64),
        old=rgb_old,
        lum=(rgb_old * np.array([0.2126, 0.7152, 0.0722])).sum(1),
        bbsize=maps["bbsize"],
        px=float(size) / 1024.0,
        fin=fin,
        lab=fl.to_oklab(rgb_old),
    )
    rough_delta = np.zeros(len(rgb))
    rgb, rough_delta = det.DETAILS[monster](ctx, rgb, rough_delta)

    out = flat.copy()
    out[sel, :3] = fl.lin_to_srgb(rgb)
    out[..., 3] = 1.0
    color = out.reshape(tex.shape)

    delta_full = np.zeros(sel.size)
    delta_full[sel] = rough_delta
    delta_full = delta_full.reshape(size, size)
    rs = rough_tex.shape[0]
    f = size // rs
    delta_small = delta_full.reshape(rs, f, rs, f).mean(axis=(1, 3))
    rough = rough_tex.copy()
    rough[..., :3] = np.clip(rough[..., :3] + delta_small[..., None], 0.05, 1.0)
    rough[..., 3] = 1.0

    tex_dir = os.path.join(fc.REPO, "art", "textures", key, "skins", "alt")
    os.makedirs(tex_dir, exist_ok=True)
    cpath = os.path.join(tex_dir, f"SS_{monster}_Skin_Alt_Color.png")
    rpath = os.path.join(tex_dir, f"SS_{monster}_Skin_Alt_Roughness.png")
    fc.write_png_raw(cpath, color)
    fc.write_png_raw(rpath, rough)

    # swap the images on the body material and save as a NEW blend
    for node, path, nm in ((color_node, cpath, "Color"), (rough_node, rpath, "Roughness")):
        old = node.image
        new = bpy.data.images.load(path)
        new.name = f"SS_{monster}_Skin_Alt_{nm}"
        new.colorspace_settings.name = old.colorspace_settings.name
        new.alpha_mode = old.alpha_mode
        node.image = new
        bpy.data.images.remove(old)
    mat.name = f"M_{monster}_SkinAlt_Body"
    skin_dir = os.path.join(fc.REPO, "art", "blender", "monsters", key, "skins")
    os.makedirs(skin_dir, exist_ok=True)
    out_blend = os.path.join(skin_dir, f"SS_{monster}_Skin_Alt.blend")
    assert os.path.abspath(out_blend) != os.path.abspath(bpy.data.filepath)
    bpy.ops.wm.save_as_mainfile(filepath=out_blend, relative_remap=True)
    after = fc.mesh_hash(fc.body_object(monster))
    print("MESH HASH skin   ", after)

    doc = os.path.join(fc.REPO, "docs", "art", key, "skins")
    os.makedirs(doc, exist_ok=True)
    rep = dict(
        monster=monster,
        finish=fin["display"],
        color_size=list(color.shape[:2]),
        roughness_size=list(rough.shape[:2]),
        mesh_hash_default=before[0],
        mesh_hash_skin=after[0],
        mesh_unchanged=before == after,
        vertices=before[1],
        polygons=before[2],
        default_color=os.path.relpath(color_path, fc.REPO).replace("\\", "/"),
        default_roughness=os.path.relpath(rough_path, fc.REPO).replace("\\", "/"),
        anchors=fin["anchors"],
    )
    with open(os.path.join(doc, "finish_report.json"), "w") as fh:
        json.dump(rep, fh, indent=2)
    print("FINISH", monster, fin["display"], "->", out_blend, "mesh unchanged:", before == after)


if __name__ == "__main__":
    main()
