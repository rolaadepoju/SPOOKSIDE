"""Where does the Scarecrow stretch? Prints the most stretched edges (dominant bone groups, rest position) for given frames.

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Default_Anim.blend \
      --python tools/blender/scarecrow/stretch_where.py -- SS_Scarecrow_Run:0 SS_Scarecrow_Carry:33
"""

import sys

import bpy

ARM = next(o for o in bpy.data.objects if o.type == "ARMATURE")
BODY = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_Body"))
VG = {g.index: g.name for g in BODY.vertex_groups}
ARM.animation_data_create()


def pts():
    dg = bpy.context.evaluated_depsgraph_get()
    ev = BODY.evaluated_get(dg)
    me = ev.to_mesh()
    out = [v.co.copy() for v in me.vertices]
    ev.to_mesh_clear()
    return out


def dom(v):
    return max(v.groups, key=lambda g: g.weight) and VG[max(v.groups, key=lambda g: g.weight).group] if v.groups else "-"


ARM.animation_data.action = None
bpy.context.view_layer.update()
REST = pts()
E = [(e.vertices[0], e.vertices[1]) for e in BODY.data.edges]
for arg in sys.argv[sys.argv.index("--") + 1 :]:
    name, f = arg.split(":")
    ARM.animation_data.action = bpy.data.actions[name]
    bpy.context.scene.frame_set(int(f))
    bpy.context.view_layer.update()
    now = pts()
    rows = []
    for a, b in E:
        l0 = (REST[a] - REST[b]).length
        if l0 > 1e-3:
            rows.append(((now[a] - now[b]).length / l0, a, b, l0))
    rows.sort(reverse=True)
    print("WHERE", arg)
    for r, a, b, l0 in rows[:6]:
        va, vb = BODY.data.vertices[a], BODY.data.vertices[b]
        p = REST[a]
        print(f"  {r:.2f} len0 {l0:.2f} {dom(va)}/{dom(vb)} at ({p.x:.2f},{p.y:.2f},{p.z:.2f})")
