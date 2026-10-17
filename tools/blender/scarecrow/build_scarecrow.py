"""Scarecrow final geometry (background Blender only):

  blender -b --factory-startup --python tools/blender/scarecrow/build_scarecrow.py -- [LOD]

Builds the approved, corrected "Coat Hanger" design from blockout_scarecrow.py at a lower level of detail, joins
every part into ONE body mesh (SS_Scarecrow_Default_Body) with an int face attribute `part` (index into
blockout_scarecrow.PARTS, used by the bake to paint each region) plus the emissive eyes (SS_Scarecrow_Default_Eyes),
unwraps both and saves art/blender/monsters/scarecrow/default/SS_Scarecrow_Mesh.blend. bake_scarecrow.py paints it.
Units are studs, Z up, faces -Y, ground z = 0.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import blockout_scarecrow as bs  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
LOD = float(argv[0]) if argv else 0.5
BLEND_OUT = os.path.join(bs.REPO, "art", "blender", "monsters", "scarecrow", "default", "SS_Scarecrow_Mesh.blend")
BODY, EYES = "SS_Scarecrow_Default_Body", "SS_Scarecrow_Default_Eyes"
SHARP_DEG = 66.0


def join(P, names, layer_name="part"):
    master = bmesh.new()
    layer = master.faces.layers.int.new(layer_name)
    for name in names:
        bm = P.bms[name]
        if not bm.verts:
            continue
        vmap = {v: master.verts.new(v.co) for v in bm.verts}
        for f in bm.faces:
            nf = master.faces.new([vmap[v] for v in f.verts])
            nf[layer] = bs.PARTS.index(name)
            nf.smooth = name not in bs.FLAT_PARTS
    bmesh.ops.recalc_face_normals(master, faces=master.faces)
    # one id per connected primitive shell (the bake paints stitches, rims and straw tips per shell)
    shell = master.faces.layers.int.new("shell")
    seen, sid = set(), 0
    for f0 in master.faces:
        if f0 in seen:
            continue
        stack = [f0]
        seen.add(f0)
        while stack:
            cur = stack.pop()
            cur[shell] = sid
            for v in cur.verts:
                for nb in v.link_faces:
                    if nb not in seen:
                        seen.add(nb)
                        stack.append(nb)
        sid += 1
    for e in master.edges:  # hard edges where the faces turn sharply (cone caps, box corners): no smoothing across them
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(SHARP_DEG):
            e.smooth = False
    return master


def to_object(bm, name):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def unwrap(obj, margin):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=margin, area_weight=0.6)
    bpy.ops.object.mode_set(mode="OBJECT")


def main():
    bs.require_background()
    bs.reset_scene()
    for blk in (bpy.data.meshes, bpy.data.materials):
        for d in list(blk):
            blk.remove(d)
    bs.LOD = LOD
    P = bs.Parts()
    bs.build_main(P)
    body_names = [p for p in bs.PARTS if p != "eyes"]
    body = to_object(join(P, body_names), BODY)
    eyes = to_object(join(P, ["eyes"]), EYES)
    for p in bs.PARTS:
        P.bms[p].free() if P.bms[p].is_valid else None
    tris = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)  # noqa: E731
    vs = [v.co for o in (body, eyes) for v in o.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    near = min((v - bs.CARRY).length for v in vs)
    print(
        f"FINAL LOD {LOD}: body {tris(body)} eyes {tris(eyes)} total {tris(body) + tris(eyes)} "
        f"height {hi.z - lo.z:.2f} bounds x {lo.x:.2f}..{hi.x:.2f} y {lo.y:.2f}..{hi.y:.2f} z {lo.z:.2f}..{hi.z:.2f} "
        f"carry gap {near - bs.PUMPKIN_R:.2f}"
    )
    if "--dry" in sys.argv:
        return
    unwrap(body, 0.003)
    unwrap(eyes, 0.02)
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("saved", BLEND_OUT)


main()
