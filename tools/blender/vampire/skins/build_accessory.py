"""Curtain Call accessory: a gilt monocle, its chain and a bat-wing bow (background Blender only).

  blender -b --factory-startup art/blender/vampire/skins/Vampire_CurtainCall.blend \
      --python tools/blender/vampire/skins/build_accessory.py

Run after build_skin.py CurtainCall. It adds ONE skinned mesh, SS_Vampire_CurtainCall_Accessory, to the Curtain Call
blend (its own file; the default skin is never opened here) and saves that blend in place:
  - monocle ring around the open (left) eye, outside the dark eye ring, so the carved-light eye stays fully visible
  - a square-section chain that drops along the jaw to the bow (weights blend Head to UpperTorso with height)
  - a bat-wing bow on the neck roll, below the chin (UpperTorso)
Nothing is near the crown: HatAttachment (z 6.06) and the carry crown stay free. Weighted to the contract bones
Head and UpperTorso only, at most 2 influences. About 450 triangles (the validator budget is 8,000 for the skin plus
its own accessories; the body is 7,413). Own 256 colour and 128 roughness map, third material (limit 3).
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import build_vampire_r5 as r5  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
EXPORT_DIR = os.path.join(REPO, "art", "blender", "vampire", "skins", "export")
NAME = "SS_Vampire_CurtainCall_Accessory"
GILT, IVORY = 0.25, 0.75  # texture u of the two bands

EYE_L = Vector((-0.44, -1.20, 5.04))  # the open eye plate centre (probe: eyes mesh)
RING_R, RING_TUBE = 0.60, 0.05
BOW = Vector((0.0, -1.05, 3.8))


def catmull(points, per=4):
    p = [Vector(c) for c in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(len(points) - 1):
        a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
        for k in range(per):
            t = k / per
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    out.append(p[-2].copy())
    return out


def sweep(bm, path, radius, sides, band, closed=False):
    """Tube of `sides` around `path`; returns the faces; band = texture u."""
    rings = []
    n = len(path)
    for i, c in enumerate(path):
        if closed:
            t = (path[(i + 1) % n] - path[(i - 1) % n]).normalized()
        else:
            t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        u = t.cross(ref).normalized()
        v = t.cross(u).normalized()
        ring = []
        for s in range(sides):
            a = 2 * math.pi * s / sides + math.pi / sides
            ring.append(bm.verts.new(c + (u * math.cos(a) + v * math.sin(a)) * radius))
        rings.append(ring)
    faces = []
    last = n if closed else n - 1
    for i in range(last):
        a, b = rings[i], rings[(i + 1) % n]
        for s in range(sides):
            faces.append(bm.faces.new((a[s], a[(s + 1) % sides], b[(s + 1) % sides], b[s])))
    return faces, rings


def wing(bm, side):
    """One bat-wing lobe of the bow: a thin curved plate with a scalloped trailing edge."""
    prof = [(0.06, 0.09), (0.28, 0.22), (0.5, 0.2), (0.56, 0.06), (0.47, 0.0), (0.58, -0.1), (0.42, -0.2), (0.24, -0.15), (0.06, -0.08)]
    front, back = [], []
    for x, z in [(px * 1.15, pz * 1.15) for px, pz in prof]:
        y = -0.07 * x * x * 4  # the wing bends forward, away from the chest
        front.append(bm.verts.new(BOW + Vector((side * x, y - 0.07, z))))
        back.append(bm.verts.new(BOW + Vector((side * x, y + 0.07, z))))
    faces = []
    order = (lambda f: f) if side > 0 else (lambda f: f[::-1])
    faces.append(bm.faces.new(order(front)))
    faces.append(bm.faces.new(order(back)[::-1]))
    n = len(prof)
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new(order([front[i], front[j], back[j], back[i]])))
    return faces


def build():
    bm = bmesh.new()
    groups = {}  # face -> band u
    n = r5.HR @ Vector((0, -1, 0))
    ex, ez = r5.HR @ Vector((1, 0, 0)), r5.HR @ Vector((0, 0, 1))
    centre = EYE_L + n * 0.2
    ring_path = [centre + (ex * math.cos(a) + ez * math.sin(a)) * RING_R for a in [2 * math.pi * k / 20 for k in range(20)]]
    faces, _ = sweep(bm, ring_path, RING_TUBE, 5, GILT, closed=True)
    bm_faces = list(faces)
    for f in faces:
        groups[f] = GILT
    # chain: from the ring's lower outer point, along the jaw, to the bow's left wing
    attach = centre + (ex * math.cos(math.radians(-125)) + ez * math.sin(math.radians(-125))) * RING_R
    chain = catmull([attach, (-1.02, -1.02, 4.50), (-1.04, -0.98, 4.22), (-0.8, -1.04, 3.92), BOW + Vector((-0.1, -0.02, 0.0))], 3)
    faces, _ = sweep(bm, chain, 0.035, 4, GILT)
    for f in faces:
        groups[f] = GILT
    # bow: two wings, a knot
    for side in (1, -1):
        for f in wing(bm, side):
            groups[f] = IVORY
    knot = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.12)
    bmesh.ops.translate(bm, verts=knot["verts"], vec=BOW + Vector((0, -0.07, 0.0)))
    bmesh.ops.scale(bm, verts=knot["verts"], vec=Vector((1.0, 0.8, 1.1)), space=Matrix.Translation(-(BOW + Vector((0, -0.07, 0)))))
    for v in knot["verts"]:
        for f in v.link_faces:
            groups[f] = GILT
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, groups


def main():
    if not bpy.app.background:
        raise SystemExit("build_accessory.py: run in background Blender only")
    path = bpy.data.filepath
    if "CurtainCall" not in os.path.basename(path):
        raise SystemExit("open art/blender/vampire/skins/Vampire_CurtainCall.blend")
    rig = bpy.data.objects["SS_Vampire_Default_Rig"]
    for old in [o for o in bpy.data.objects if o.name == NAME]:
        bpy.data.objects.remove(old, do_unlink=True)
    bm, groups = build()
    zs = [v.co.z for v in bm.verts]
    zmin, zmax = min(zs), max(zs)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        f.smooth = True
        for loop in f.loops:
            z = (loop.vert.co.z - zmin) / (zmax - zmin)
            loop[uv].uv = (groups[f], 0.12 + 0.76 * z)  # a vertical value gradient inside the band
    me = bpy.data.meshes.new(NAME)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(NAME, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = rig
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    vg_head, vg_torso = obj.vertex_groups.new(name="Head"), obj.vertex_groups.new(name="UpperTorso")
    for v in me.vertices:
        co = v.co
        is_bow = co.z < 4.05 and abs(co.x) < 0.7
        if co.z >= 4.4:
            wh = 1.0
        elif is_bow or co.z < 4.05:
            wh = 0.0
        else:
            wh = (co.z - 4.05) / 0.35
        if wh > 0.001:
            vg_head.add([v.index], wh, "REPLACE")
        if wh < 0.999:
            vg_torso.add([v.index], 1.0 - wh, "REPLACE")
    # textures: two bands (gilt, ivory) with a vertical value gradient; roughness per band
    size = 256

    def band(lo, hi, gap):
        t = np.linspace(0, 1, size)[:, None, None]
        lo, hi = np.array(lo)[None, None, :], np.array(hi)[None, None, :]
        return lo + (hi - lo) * t

    def srgb(h):
        return np.array([int(h[i : i + 2], 16) / 255 for i in (1, 3, 5)])

    color = np.zeros((size, size, 3))
    color[:, : size // 2] = band(srgb("#7A6034"), srgb("#EAD59C"), 0)
    color[:, size // 2 :] = band(srgb("#A9A08A"), srgb("#F1E9D6"), 0)
    rough = np.zeros((size // 2, size // 2, 3))
    rough[:, : size // 4] = 0.25
    rough[:, size // 4 :] = 0.55
    imgs = {}
    for nm, arr, sz, linear in (("Color", color, size, False), ("Roughness", rough, size // 2, True)):
        img = bpy.data.images.new(f"acc_{nm}", sz, sz, alpha=False)
        rgba = np.concatenate([arr, np.ones((sz, sz, 1))], axis=2)
        img.pixels = rgba.ravel()
        img.filepath_raw = os.path.join(EXPORT_DIR, f"SS_Vampire_CurtainCall_Accessory_{nm}.png")
        img.file_format = "PNG"
        img.save()
        img.filepath = img.filepath_raw
        img.source = "FILE"
        img.reload()
        if linear:
            img.colorspace_settings.name = "Non-Color"
        imgs[nm] = img
    mat = bpy.data.materials.new("M_Vampire_CurtainCall_Accessory")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t1, t2 = nt.nodes.new("ShaderNodeTexImage"), nt.nodes.new("ShaderNodeTexImage")
    t1.image, t2.image = imgs["Color"], imgs["Roughness"]
    nt.links.new(t1.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t2.outputs["Color"], bsdf.inputs["Roughness"])
    me.materials.append(mat)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    print("ACCESSORY triangles", tris, "verts", len(me.vertices))
    assert os.path.abspath(bpy.data.filepath).endswith("Vampire_CurtainCall.blend")
    bpy.ops.wm.save_mainfile()


if __name__ == "__main__":
    main()
