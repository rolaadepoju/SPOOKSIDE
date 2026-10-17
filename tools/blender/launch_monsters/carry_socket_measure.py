import bpy, sys, os
from mathutils import Vector
REPO = r"C:\Users\rolaa\Documents\SPOOKSIDE"
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
sys.argv = [sys.argv[0], "--", "measure"]
import review_vampire_r5 as rr5
R = 1.25
C = {"D(0,5.0,-2.0)": Vector((0,-2.0,8.19)), "E(0,4.75,-2.25)": Vector((0,-2.25,7.94)), "F(0,4.5,-2.5)": Vector((0,-2.5,7.69)), "G(0,5.25,-1.75)": Vector((0,-1.75,8.44)),
     "H(0,4.5,-2.0)": Vector((0,-2.0,7.69))}
def verts_of(objs):
    dg = bpy.context.evaluated_depsgraph_get(); out=[]
    for o in objs:
        if o.type!='MESH': continue
        ev=o.evaluated_get(dg); me=ev.to_mesh()
        out += [ev.matrix_world @ v.co for v in me.vertices]; ev.to_mesh_clear()
    return out
rows=[]
for m in ["Werewolf","Witch","Ghost","Skeleton","Vampire"]:
    root,_ = rr5.load_ref(m); vs = verts_of(root.children); rows.append((m,vs))
    for c in list(root.children): bpy.data.objects.remove(c, do_unlink=True)
for m in ["Mummy","Patchwork","Scarecrow","Gargoyle","Slime"]:
    p = os.path.join(REPO,"art","blender","monsters",m.lower(),"default",f"SS_{m}_Default.blend")
    with bpy.data.libraries.load(p, link=False) as (s,d): d.objects=list(s.objects)
    objs=[o for o in d.objects if o]
    for o in objs:
        bpy.context.scene.collection.objects.link(o)
        if o.type=='ARMATURE': o.data.pose_position='REST'; o.animation_data_clear()
    bpy.context.view_layer.update()
    rows.append((m, verts_of([o for o in objs if o.type=='MESH' and not o.name.startswith(('PREVIEW','REF'))])))
    for o in objs: bpy.data.objects.remove(o, do_unlink=True)
print("RESULT monster top frontY | " + " | ".join(C.keys()))
for m,vs in rows:
    top=max(v.z for v in vs); fy=min(v.y for v in vs)
    gaps=[min((v-c).length for v in vs)-R for c in C.values()]
    print("RESULT %-9s %.2f %.2f | %s" % (m, top, fy, " | ".join("%.2f"%g for g in gaps)))
