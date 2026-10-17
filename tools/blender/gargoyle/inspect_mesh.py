import bpy, numpy as np
o = bpy.data.objects["SS_Gargoyle_Default_Body"]
me = o.data
print("verts", len(me.vertices), "polys", len(me.polygons))
co = np.array([v.co[:] for v in me.vertices])
print("bbox", co.min(0), co.max(0))
for vg in o.vertex_groups:
    idx = [v.index for v in me.vertices if any(g.group == vg.index for g in v.groups)]
    c = co[idx]
    print(vg.name, len(idx), "min", c.min(0).round(2), "max", c.max(0).round(2))
import bmesh
bm = bmesh.new(); bm.from_mesh(me)
print("nonmanifold edges", sum(1 for e in bm.edges if not e.is_manifold))
vals = [len(v.link_edges) for v in bm.verts]
import collections; print("valence", sorted(collections.Counter(vals).items()))
