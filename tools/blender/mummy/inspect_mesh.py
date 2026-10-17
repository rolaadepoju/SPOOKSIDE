"""Mummy rig-readiness gate inspection (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/mummy/default/SS_Mummy_Mesh.blend --python tools/blender/mummy/inspect_mesh.py

Lists the face islands of the body mesh with part, centroid, bounds, vertex count and non-manifold edge count.
"""

import bmesh
import bpy

PARTS = ["body", "head", "cloth", "limb", "tail", "accent", "lid"]
ob = bpy.data.objects["SS_Mummy_Default_Body"]
bm = bmesh.new()
bm.from_mesh(ob.data)
bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
lay = bm.faces.layers.int["part"]
seen, isl = set(), []
for f in bm.faces:
    if f.index in seen:
        continue
    seen.add(f.index)
    st, cur = [f], []
    while st:
        x = st.pop()
        cur.append(x)
        for e in x.edges:
            for o in e.link_faces:
                if o.index not in seen:
                    seen.add(o.index)
                    st.append(o)
    isl.append(cur)
print("ISLANDS", len(isl))
for i, fs in enumerate(isl):
    vs = {v for f in fs for v in f.verts}
    es = {e for f in fs for e in f.edges}
    nm = sum(1 for e in es if not e.is_manifold)
    c = sum((v.co for v in vs), bm.verts[0].co * 0) / len(vs)
    lo = [min(v.co[k] for v in vs) for k in range(3)]
    hi = [max(v.co[k] for v in vs) for k in range(3)]
    print(f"ISL {i:2d} {PARTS[fs[0][lay]]:6s} v={len(vs):4d} f={len(fs):4d} nonmanifold={nm:3d} c=({c.x:5.2f},{c.y:5.2f},{c.z:5.2f}) lo=({lo[0]:5.2f},{lo[1]:5.2f},{lo[2]:5.2f}) hi=({hi[0]:5.2f},{hi[1]:5.2f},{hi[2]:5.2f})")
