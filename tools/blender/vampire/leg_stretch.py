"""Leg stretch audit, background Blender only, on the Anim .blend (every frame of the leg-relevant clips):

  blender -b --factory-startup art/blender/monsters/vampire/default/SS_Vampire_Default_Anim.blend \
      --python tools/blender/vampire/leg_stretch.py -- [out.txt]

Per frame, three numbers (each a ratio against the rest pose):
  bone  longest leg-bone segment (pose head->tail) over its rest length: catches bone scale / IK stretch
  edge  the longest EDGE of the leg mesh (ink part) over its rest length: catches skin shear at the joints
  tube  the hip-to-ankle length of the deformed leg tube (ring centroids) over rest, taken as max(r, 1/r)
  show  how far the legs stick out BELOW THE COAT HEM, along the hem-plane normal (hem plane fitted to the coat's
        open hem each frame), over the rest value: catches the "long black stalk" look (legs rigid but exposed)
Prints the max per clip and overall (ratio = max of edge, tube, bone; show is reported separately).
"""

import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_vampire as bv  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
CLIPS = ["SS_Vampire_BatBurst", "SS_Vampire_BatBurstHop2", "SS_Vampire_Run", "SS_Vampire_CarryRun", "SS_Vampire_Select"]
LEG_BONES = ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]


def main():
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_Body"))
    scene = bpy.context.scene
    me0 = body.data
    pa = me0.attributes["part"].data
    ink_id, coat_id = bv.PARTS.index("ink"), bv.PARTS.index("coat")
    ink_v, nfaces = set(), {}
    for p in me0.polygons:
        if pa[p.index].value == ink_id:
            ink_v.update(p.vertices)
    for e in me0.edges:
        nfaces[e.index] = 0
    for p in me0.polygons:
        for ek in p.edge_keys:
            pass
    edge_of = {tuple(sorted(e.vertices)): e.index for e in me0.edges}
    for p in me0.polygons:
        if pa[p.index].value == coat_id:
            for k in p.edge_keys:
                nfaces[edge_of[tuple(sorted(k))]] += 1
    rest_pos = [v.co.copy() for v in me0.vertices]
    hem_v = set()
    for e in me0.edges:
        if nfaces[e.index] == 1:
            for vi in e.vertices:
                if rest_pos[vi].z < 1.7 and abs(rest_pos[vi].x) < 1.9:
                    hem_v.add(vi)
    hem_v = sorted(hem_v)
    edges = [tuple(e.vertices) for e in me0.edges if e.vertices[0] in ink_v and e.vertices[1] in ink_v]
    sides = {}
    for s in (1, -1):
        vs = [i for i in ink_v if rest_pos[i].x * s > 0.05 and rest_pos[i].z < 2.0]
        zs = sorted(rest_pos[i].z for i in vs)
        top = [i for i in vs if rest_pos[i].z > zs[-1] - 0.15]
        bot = [i for i in vs if 0.4 < rest_pos[i].z < 0.65 and rest_pos[i].y > 0.2]  # the ankle ring (not the shoe)
        sides[s] = (top, bot)
    leg_all = sorted(ink_v)

    def mesh_state():
        dg = bpy.context.evaluated_depsgraph_get()
        ev = body.evaluated_get(dg)
        m = ev.to_mesh()
        pos = [body.matrix_world @ v.co for v in m.vertices]
        ev.to_mesh_clear()
        return pos

    def show(pos):
        pts = np.array([pos[i] for i in hem_v])
        c = pts.mean(axis=0)
        u, sv, vt = np.linalg.svd(pts - c)
        n = vt[2]
        legc = np.array(sum((pos[i] for i in leg_all), Vector()) / len(leg_all))
        if np.dot(legc - c, n) < 0:
            n = -n
        return max(float(np.dot(np.array(pos[i]) - c, n)) for i in leg_all)

    arm.animation_data_create()
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    rest = mesh_state()
    rest_edge = [(rest[a] - rest[b]).length for a, b in edges]

    def centroid(pos, ids):
        return sum((pos[i] for i in ids), Vector()) / len(ids)

    rest_len = {s: (centroid(rest, sides[s][0]) - centroid(rest, sides[s][1])).length for s in sides}
    rest_bone = {n: (arm.pose.bones[n].tail - arm.pose.bones[n].head).length for n in LEG_BONES}
    rest_show = show(rest)
    print(f"REST show (legs below the hem plane) = {rest_show:.3f} studs")
    lines, worst, worst_show = [], (0, "", 0), (0, "", 0)
    for clip in CLIPS:
        act = bpy.data.actions[clip]
        arm.animation_data.action = act
        a, b = (int(f) for f in act.frame_range)
        cw, cshow = (0, 0, 0, 0), 0.0
        for f in range(a, b + 1):
            scene.frame_set(f)
            bpy.context.view_layer.update()
            bone_r = max((arm.pose.bones[n].tail - arm.pose.bones[n].head).length / rest_bone[n] for n in LEG_BONES)
            pos = mesh_state()
            er = max((pos[x] - pos[y]).length / max(rest_edge[k], 1e-6) for k, (x, y) in enumerate(edges))
            tr = [(centroid(pos, sides[s][0]) - centroid(pos, sides[s][1])).length / rest_len[s] for s in sides]
            tube = max(max(tr), 1.0 / min(tr))
            sh = show(pos) / rest_show
            ratio = max(er, tube, bone_r)
            if ratio > max(cw[0], cw[1], cw[2]):
                cw = (er, tube, bone_r, f)
            cshow = max(cshow, sh)
            if ratio > worst[0]:
                worst = (ratio, clip, f)
            if sh > worst_show[0]:
                worst_show = (sh, clip, f)
            lines.append(f"{clip} f{f:3d} edge={er:.3f} tube={tube:.3f} bone={bone_r:.3f} show={sh:.3f}")
        print(f"CLIPMAX {clip}: edge={cw[0]:.3f} tube={cw[1]:.3f} bone={cw[2]:.3f} at f{cw[3]}  show={cshow:.3f}")
    print(f"OVERALLMAX {worst[0]:.3f} in {worst[1]} f{worst[2]}   SHOWMAX {worst_show[0]:.3f} in {worst_show[1]} f{worst_show[2]}")
    if argv:
        with open(argv[0], "w") as fh:
            fh.write("\n".join(lines) + f"\nOVERALLMAX {worst[0]:.3f} in {worst[1]} f{worst[2]}\nSHOWMAX {worst_show[0]:.3f} in {worst_show[1]} f{worst_show[2]}\n")


main()
