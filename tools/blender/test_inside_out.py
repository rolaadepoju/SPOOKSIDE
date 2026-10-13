"""Self-test for validate_skin.inside_out_islands. Builds throwaway meshes in memory, never saves.

Run in a separate background Blender:
  blender -b --factory-startup --python tools/blender/test_inside_out.py

Prints "PASS" or "FAIL <case>" lines and exits 1 on any failure.
"""

import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import validate_skin  # noqa: E402


def cube_mesh(name, flip=False, open_top=False, offset=(0.0, 0.0, 0.0)):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.translate(bm, verts=bm.verts, vec=offset)
    if open_top:
        top = max(bm.faces, key=lambda f: f.calc_center_median().z)
        bmesh.ops.delete(bm, geom=[top], context="FACES_ONLY")
    if flip:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return mesh


def combined(name, parts):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for part in parts:
        bm.from_mesh(part)
    bm.to_mesh(mesh)
    bm.free()
    return mesh


CASES = [
    ("outward cube", cube_mesh("a"), (0, 0)),
    ("inside-out cube", cube_mesh("b", flip=True), (1, 0)),
    ("open box is skipped", cube_mesh("c", open_top=True), (0, 1)),
    (
        "one good and one flipped island",
        combined("d", [cube_mesh("d1"), cube_mesh("d2", flip=True, offset=(5.0, 0.0, 0.0))]),
        (1, 0),
    ),
    ("cube away from the origin", cube_mesh("e", offset=(10.0, -7.0, 3.0)), (0, 0)),
]

failed = False
for label, mesh, expected in CASES:
    got = validate_skin.inside_out_islands(mesh)
    if got != expected:
        failed = True
        print(f"FAIL {label}: expected {expected}, got {got}")
print("FAIL" if failed else "PASS")
sys.exit(1 if failed else 0)
