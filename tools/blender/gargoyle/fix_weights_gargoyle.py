"""Gargoyle targeted weight fix (background Blender only; RE-SAVES SS_Gargoyle_Default.blend, authorised by the lead).

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default.blend \
      --python tools/blender/gargoyle/fix_weights_gargoyle.py

Problem: the smoothing in rig_gargoyle.py leaked about 0.6 Head weight onto the shoulder / collar vertices (and wing
roots), so any head turn, hunch or shoulder lift sheared them. Fix (mesh, bones, sockets and UVs untouched):
  1. Head weight falls to 0 below the jaw line inside a short neck band (z 3.1 -> 3.6) and to 0 on low lateral vertices
     (|x| > 1.35 below the horns), the removed weight moves to the vertex's own non-Head influences (UpperTorso /
     UpperArm / X_Wing...), or to UpperTorso when it has none (the neck band).
  1b. Wing-root vertices behind the skull (y > 0.45, some X_Wing weight) lose their Head weight too.
  1c. A wide (1.6 stud) UpperTorso <-> X_Wing ramp around each wing root so opening the wing no longer shears the root.
  2. The shoulder / collar / wing-root region (UpperTorso <-> UpperArm and UpperTorso <-> X_Wing) is smoothed over mesh
     adjacency (8 passes).
  3. Max 4 influences, normalised. Idempotent (custom property weightfix_v1).
"""
import os

import bpy
from mathutils import Vector

BODY = "SS_Gargoyle_Default_Body"


def ss(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def main():
    if not bpy.app.background:
        raise SystemExit("fix_weights_gargoyle.py: run in background Blender only")
    body = bpy.data.objects[BODY]
    if body.get("weightfix_v1"):
        print("ALREADY FIXED")
        return
    me = body.data
    gname = {vg.index: vg.name for vg in body.vertex_groups}
    W = [{gname[g.group]: g.weight for g in v.groups} for v in me.vertices]
    for i, v in enumerate(me.vertices):
        w = W[i]
        h = w.get("Head", 0.0)
        if h <= 0:
            continue
        z, ax = v.co.z, abs(v.co.x)
        keep = ss(3.1, 3.6, z) * (1.0 - ss(1.35, 1.9, ax) * (1.0 - ss(4.4, 5.0, z)))
        xw = w.get("X_Wing_L", 0.0) + w.get("X_Wing_R", 0.0) + w.get("X_WingFold_L", 0.0) + w.get("X_WingFold_R", 0.0)
        keep *= 1.0 - ss(0.45, 0.8, v.co.y) * ss(0.03, 0.12, xw) * (1.0 - ss(4.9, 5.3, z))  # wing roots behind the skull
        moved = h * (1.0 - keep)
        w["Head"] = h - moved
        others = {k: x for k, x in w.items() if k != "Head" and x > 0}
        tot = sum(others.values())
        if tot > 1e-6:
            for k, x in others.items():
                w[k] += moved * x / tot
        else:
            w["UpperTorso"] = w.get("UpperTorso", 0.0) + moved
    # 1c. a wide wing-root blend: the wing hinges low on the back, so a wing-root vertex 1.5 studs from the root moves about
    # 1.8 studs when the wing opens; the blend UpperTorso <-> X_Wing has to ramp over about 1.6 studs so no edge shears
    roots = {"L": Vector((1.2, 0.95, 3.85)), "R": Vector((-1.2, 0.95, 3.85))}
    for i, v in enumerate(me.vertices):
        w = W[i]
        for side in ("L", "R"):
            wing = {k: x for k, x in w.items() if k in ("X_Wing_" + side, "X_WingFold_" + side)}
            xw = sum(wing.values())
            if xw < 0.3:
                continue
            tw = 1.0 - ss(0.15, 1.6, (v.co - roots[side]).length)
            keep = xw * (1.0 - tw)
            if 1.0 - keep <= w.get("UpperTorso", 0.0):
                continue
            nw = {k: x * keep / xw for k, x in wing.items()}
            nw["UpperTorso"] = 1.0 - keep
            W[i] = nw
    nb = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        nb[a].append(b)
        nb[b].append(a)
    region = [i for i, v in enumerate(me.vertices) if 2.4 < v.co.z < 4.7 and (abs(v.co.x) > 0.9 or v.co.y > 0.4) and W[i].get("Head", 0.0) < 0.5]
    rs = set(region)
    for _ in range(8):
        new = {}
        for i in region:
            acc = {k: x * 0.5 for k, x in W[i].items()}
            for j in nb[i]:
                for k, x in W[j].items():
                    acc[k] = acc.get(k, 0.0) + 0.5 * x / len(nb[i])
            new[i] = acc
        for i, w in new.items():
            W[i] = w
    for vg in list(body.vertex_groups):
        body.vertex_groups.remove(vg)
    groups = {}
    for i, w in enumerate(W):
        top = sorted(w.items(), key=lambda kv: kv[1], reverse=True)[:4]
        top = [(k, x) for k, x in top if x > 0.01]
        tot = sum(x for _, x in top)
        for bone, x in top:
            if bone not in groups:
                groups[bone] = body.vertex_groups.new(name=bone)
            groups[bone].add([i], x / tot, "REPLACE")
    body["weightfix_v1"] = True
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
    print("WEIGHTFIX saved", bpy.data.filepath, "region verts", len(rs))


main()
