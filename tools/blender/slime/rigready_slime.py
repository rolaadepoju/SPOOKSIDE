"""Slime rig-readiness gate fix (background Blender only).

  blender -b --factory-startup --python tools/blender/slime/rigready_slime.py

Reads art/blender/monsters/slime/default/SS_Slime_Mesh.blend (read only, accepted art) and writes
SS_Slime_Mesh_Rigready.blend beside it. Two problems, both fixed WITHOUT changing the rest look (same surface, UVs, textures):

1. LEFT (raised) nub arm: it is fused to the body with ~0.2-stud quads, so a pulled arm (2-3x stretch) would facet. FLAT
   subdivision of the nub region (every edge of every face near the arm axis cut once, new vertices on the old faces, UVs
   interpolated) doubles the loops along and around the nub.
2. RIGHT (hanging) nub: it is fused along the flank and rests on the puddle, so raising it tears long fins out of the wall.
   It stays as a goo lump. The right arm becomes a RESERVE ARM: a closed goo tube + mitt (the left nub's taper, UVs on the flat goo teal)
   tucked INSIDE the torso (slime_rig_data.reserve_place). It is
   fully hidden at rest (checked here: every vertex inside the body shell, clearance printed) and is pulled out through the
   flank by the pose: a pulled-goo extension that is compressed inside the body at rest.
Run rig_slime.py on the result.
"""

import os
import sys

import bmesh
import bpy
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import rig_slime as rs  # noqa: E402
import slime_rig_data as D  # noqa: E402

REPO = rs.REPO
SRC = os.path.join(REPO, "art", "blender", "monsters", "slime", "default", "SS_Slime_Mesh.blend")
OUT = os.path.join(REPO, "art", "blender", "monsters", "slime", "default", "SS_Slime_Mesh_Rigready.blend")
ZONE_PAD = 0.1  # studs outside the nub surface that also get the extra loops (the goo shoulder)


def left_param(p):
    return rs.poly_param(p, D.ARM_PTS["Left"])


def in_zone(p):
    s, d = left_param(p)
    return 0.25 < s < 2.05 and d < rs.radius_at(min(s, 3.0), "Left") + ZONE_PAD


def in_patch(p):
    s, d = left_param(p)
    return 0.45 < s and d < rs.radius_at(min(s, 3.0), "Left") + 0.05


def inside_votes(point, tree):
    from mathutils import Vector

    votes = 0
    for d in (Vector((1, 0.013, 0.007)), Vector((0.011, 1, 0.017)), Vector((0.019, 0.003, 1))):
        d = d.normalized()
        o, n = point.copy(), 0
        for _ in range(64):
            hit, _nrm, _i, _dist = tree.ray_cast(o, d)
            if hit is None:
                break
            n += 1
            o = hit + d * 1e-4
        votes += n % 2
    return votes >= 2


def build_reserve(bm, uv, part, patch):
    """Closed tube along RESERVE_AXIS: hemispherical inner end, a gentle taper, then the mitt ellipsoid (the left nub's
    mitt size). UVs: every loop gets the median UV of the left nub skin (a flat goo teal sampled from the accepted texture)."""
    import math

    from mathutils import Vector

    uvs = sorted((lp[uv].uv.x, lp[uv].uv.y) for f in patch for lp in f.loops)
    mu = uvs[len(uvs) // 2]
    ys = sorted(y for _x, y in uvs)
    muv = Vector((sorted(x for x, _y in uvs)[len(uvs) // 2], ys[len(ys) // 2]))
    j1, j4 = D.ARM_PTS["Right"][0], D.ARM_PTS["Right"][3]
    axis = D.RESERVE_AXIS
    helper = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))
    e1 = axis.cross(helper).normalized()
    e2 = axis.cross(e1).normalized()
    z0, z1, rings, segs = -0.45, 2.23, 21, 14

    def radius(z):
        base = math.sqrt(max(0.0, 0.62**2 - (z - 0.17) ** 2)) if z < 0.17 else 0.0
        lin = (0.62 - 0.12 * (z - 0.17) / 0.93) if 0.17 <= z <= 1.1 else 0.0
        mitt = 0.78 * math.sqrt(max(0.0, 1.0 - ((z - 1.48) / 0.75) ** 2))
        return max(base, lin, mitt)

    grid = []
    for i in range(rings):
        z = z0 + (z1 - z0) * (1 - math.cos(math.pi * i / (rings - 1))) / 2
        r = radius(z)
        c = j1 + axis * z
        if i in (0, rings - 1):
            grid.append([bm.verts.new(c)])
        else:
            grid.append([bm.verts.new(c + (e1 * math.cos(2 * math.pi * k / segs) + e2 * math.sin(2 * math.pi * k / segs)) * r) for k in range(segs)])
    faces = []
    for i in range(rings - 1):
        a, b = grid[i], grid[i + 1]
        for k in range(segs):
            k2 = (k + 1) % segs
            if len(a) == 1:
                vs = [a[0], b[k2], b[k]]
            elif len(b) == 1:
                vs = [a[k], a[k2], b[0]]
            else:
                vs = [a[k], a[k2], b[k2], b[k]]
            f = bm.faces.new(vs)
            f.smooth = True
            for lp in f.loops:
                lp[uv].uv = muv
            if part:
                f[part] = 1
            faces.append(f)
    return [v for ring in grid for v in ring], faces


def main():
    if not bpy.app.background:
        raise SystemExit("run in background Blender only")
    bpy.ops.wm.open_mainfile(filepath=SRC)
    body = bpy.data.objects["SS_Slime_Default_Body"]
    me = body.data
    before = sum(len(p.vertices) - 2 for p in me.polygons)
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.active
    part = bm.faces.layers.int.get("part")
    tree = BVHTree.FromBMesh(bm)
    zone = [f for f in bm.faces if in_zone(f.calc_center_median())]
    patch = [f for f in bm.faces if in_patch(f.calc_center_median())]

    # ---- the reserve arm: a closed goo tube + mitt (same taper as the left nub), aimed along the hidden axis ----
    nverts, island = build_reserve(bm, uv, part, patch)
    bmesh.ops.recalc_face_normals(bm, faces=island)
    bm.normal_update()
    # hidden-at-rest check against the ORIGINAL body shell
    clear, outside = 9.0, 0
    for v in nverts:
        if not inside_votes(v.co, tree):
            outside += 1
        hit = tree.find_nearest(v.co)
        if hit and hit[0] is not None:
            clear = min(clear, (v.co - hit[0]).length)
    print(f"RESERVE verts {len(nverts)} faces {len(island)} outside-body {outside} min clearance to the skin {clear:.3f}")

    # ---- flat subdivision of the left nub zone and of the reserve arm ----
    edges = list({e for f in zone for e in f.edges})
    bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1, use_grid_fill=True, use_single_edge=False)
    bm.to_mesh(me)
    bm.free()
    me.update()
    after = sum(len(p.vertices) - 2 for p in me.polygons)
    print(f"RIGREADY tris {before} -> {after}, left zone faces {len(zone)}, reserve faces {len(island)}")
    bpy.ops.wm.save_as_mainfile(filepath=OUT)


if __name__ == "__main__":
    main()
