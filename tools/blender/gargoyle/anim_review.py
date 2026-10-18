"""Gargoyle animation review sheets + audits (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/gargoyle/default/SS_Gargoyle_Default_Anim.blend \
      --python tools/blender/gargoyle/anim_review.py -- [out_dir]

Writes (default docs/art/gargoyle/review/anim/): strip_<Clip>.png (key frames from the 3/4-back-high gameplay camera,
second row = a side view, frame numbers and marker names printed), carry_sheet.png (worst Carry / CarryRun frames with the
gap printed), stretch_audit.md, carry_audit.md, anim_contact_sheet.png. The pumpkin is the true-size Hero Pumpkin v2.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0]) if argv else os.path.join(REPO, "docs", "art", "gargoyle", "review", "anim")
os.makedirs(OUT, exist_ok=True)
sys.argv = [sys.argv[0], "--", "final"]
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
import review_vampire as rv  # noqa: E402

PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
C0 = Vector((0, -1.5, 8.6924))
W, H = 400, 480
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = bpy.data.objects["SS_Gargoyle_Default_Body"]
eyes = bpy.data.objects["SS_Gargoyle_Default_Eyes"]
DEV = "DEV / ANIMATION PREVIEW - gameplay PROPOSED, not implemented"
STRIPS = {
    "SS_Gargoyle_Idle": [0, 16, 32, 52, 64],
    "SS_Gargoyle_Run": [0, 2, 4, 6, 8, 10, 12, 14, 16, 18],
    "SS_Gargoyle_Carry": [0, 18, 36, 54, 66],
    "SS_Gargoyle_CarryRun": [0, 2, 4, 6, 8, 10, 12, 14, 16, 18],
    "SS_Gargoyle_StoneDrop_Preview": [0, 8, 16, 22, 28, 34, 36, 42, 52, 66],
    "SS_Gargoyle_Select": [0, 30, 48, 72, 96],
    "SS_Gargoyle_Ready": [0, 8, 14, 22, 30],
    "SS_Gargoyle_TopKeepers": [0, 15, 30, 45, 54],
    "SS_Gargoyle_Mastery": [0, 14, 30, 38, 54],
}
CARRY_CLIPS = ("SS_Gargoyle_Carry", "SS_Gargoyle_CarryRun")


def upd():
    bpy.context.view_layer.update()


def cam(az, el, tgt=(0, 0, 4.2), dist=48.0, ortho=12.0):
    a, e = math.radians(az), math.radians(el)
    loc = (tgt[0] - dist * math.cos(e) * math.sin(a), tgt[1] - dist * math.cos(e) * math.cos(a), tgt[2] + dist * math.sin(e))
    return rv.camera(loc, tgt, ortho=ortho)


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


def labels(c, lines, size=0.5, ortho=12.0, w=W, h=H):
    clear_labels()
    white = rv.flat_mat("M_LblWhite", "#FFFFFF")
    hw = ortho * w / h / 2
    for i, t in enumerate(lines):
        cu = bpy.data.curves.new("lbl", "FONT")
        cu.body, cu.size, cu.align_x = t, size, "LEFT"
        ob = bpy.data.objects.new("LBL_%d" % i, cu)
        scene.collection.objects.link(ob)
        ob.data.materials.append(white)
        ob.parent = c
        ob.location = (-hw + 0.2, ortho / 2 - 0.2 - size - i * size * 1.25, -6)


def render_tile(path, az, el, lines, w=W, h=H, size=0.5, ortho=12.0, tgt=(0, 0, 4.2)):
    rv.setup(w, h, "night")
    scene.display.shading.color_type = "TEXTURE"
    c = cam(az, el, tgt=tgt, ortho=ortho)
    labels(c, lines, w=w, h=h, size=size, ortho=ortho)
    rv.render(path)
    clear_labels()


# ---- pumpkin -------------------------------------------------------------------------------------------------------
with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
    dst.objects = list(src.objects)
    dst.materials = list(src.materials)
proot = bpy.data.objects.new("PumpRoot", None)
scene.collection.objects.link(proot)
pmeshes = []
for o in dst.objects:
    if o is not None and o.type == "MESH":
        scene.collection.objects.link(o)
        o.parent = proot
        pmeshes.append(o)
proot.location = C0
upd()


def coords(obj):
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    ev.to_mesh_clear()
    m = np.array(obj.matrix_world)
    return a.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


def pump_bvh():
    vs, ts, off = [], [], 0
    for o in pmeshes:
        c = coords(o)
        me = o.data
        me.calc_loop_triangles()
        t = np.empty(len(me.loop_triangles) * 3, np.int32)
        me.loop_triangles.foreach_get("vertices", t)
        vs.append(c)
        ts.append(t.reshape(-1, 3) + off)
        off += len(c)
    pv, pt = np.vstack(vs), np.vstack(ts)
    return BVHTree.FromPolygons([tuple(map(float, c)) for c in pv], [tuple(map(int, t)) for t in pt])


PB = pump_bvh()  # the pumpkin at the canonical carry point, true size
gn = {g.index: g.name for g in body.vertex_groups}
NV = len(body.data.vertices)
Wt = {}
for v in body.data.vertices:
    for g in v.groups:
        Wt.setdefault(gn[g.group], np.zeros(NV))[v.index] = g.weight


def wsum(pred):
    t = np.zeros(NV)
    for n, w in Wt.items():
        if pred(n):
            t += w
    return t


HANDFORE = wsum(lambda n: n.endswith(("Hand", "LowerArm")) or n.startswith(("X_Finger", "X_Thumb"))) > 0.5
HAND = wsum(lambda n: n.endswith("Hand")) > 0.5
NONHAND = ~HANDFORE
HEAD = wsum(lambda n: n == "Head") > 0.5
ed = np.empty(len(body.data.edges) * 2, np.int32)
body.data.edges.foreach_get("vertices", ed)
ED = ed.reshape(-1, 2)
arm.animation_data_create()
arm.animation_data.action = None
upd()
REST = coords(body)
REST_LEN = np.linalg.norm(REST[ED[:, 0]] - REST[ED[:, 1]], axis=1)
OK = REST_LEN > 0.05
OKI = np.where(OK)[0]
EDGE_GROUP = [max((n for n in Wt if Wt[n][a] > 0), key=lambda n: Wt[n][a], default="?") for a, b in ED[OKI]]


def root_delta():
    rb = arm.pose.bones["HumanoidRootPart"]
    return arm.matrix_world @ rb.head - arm.matrix_world @ rb.bone.head_local


def mind(co, mask, d):
    best = 1e9
    for vi in np.where(mask)[0]:
        q = PB.find_nearest(Vector(co[vi] - d))[3]
        if q is not None and q < best:
            best = q
    return best


def frame_stats(act, f, carry):
    arm.animation_data.action = act
    scene.frame_set(f)
    upd()
    co = coords(body)
    r = np.linalg.norm(co[ED[OKI, 0]] - co[ED[OKI, 1]], axis=1) / REST_LEN[OKI]
    i = int(np.argmax(r))
    out = {"stretch": float(r[i]), "where": EDGE_GROUP[i]}
    if carry:
        d = np.array(root_delta())
        out.update(gap=mind(co, NONHAND, d), hand=mind(co, HAND, d), head_gap=mind(co, HEAD, d))
    return out


def mask(path, objs, w=260, h=310):
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.film_transparent = False
    scene.world.color = (0, 0, 0)
    scene.display.render_aa = "OFF"
    sh = scene.display.shading
    sh.light, sh.color_type, sh.show_cavity, sh.show_specular_highlight = "FLAT", "OBJECT", False, False
    vis = {o.name for o, _ in objs}
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o.name not in vis
    for o, col in objs:
        o.color = col
    rv.render(path)
    scene.display.render_aa = "FXAA"
    img = bpy.data.images.load(path)
    a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)[:, :, :3]
    bpy.data.images.remove(img)
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = False
    return a


def face_hidden(path):
    cam(0, 20)
    g = lambda im: int(((im[:, :, 1] > 0.6) & (im[:, :, 0] < 0.25) & (im[:, :, 2] < 0.25)).sum())
    gray = (body, (0.25, 0.25, 0.25, 1))
    eye = (eyes, (0, 1, 0, 1))
    red = [(o, (1, 0, 0, 1)) for o in pmeshes]
    no = g(mask(path, [gray, eye]))
    full = g(mask(path, [gray, eye] + red))
    return (100.0 * (1 - full / no)) if no >= 25 else None


def pumpkin_show(on):
    for p in (proot, *pmeshes):
        p.hide_render = not on


actions = {a.name: a for a in bpy.data.actions if a.name.startswith("SS_Gargoyle_")}
tmp = os.path.join(OUT, "_t")
os.makedirs(tmp, exist_ok=True)

# ---- 1. strips (<= 5 frames per row; gameplay clips from the 3/4-back-high camera, presentation clips from a 3/4-front
# slightly low camera so the grumpy face reads; the last row is a side view) ------------------------------------------
PRESENT = ("SS_Gargoyle_Select", "SS_Gargoyle_Ready", "SS_Gargoyle_TopKeepers", "SS_Gargoyle_Mastery")
strip_paths = {}
for name, frames in STRIPS.items():
    act = actions[name]
    mk = {m.frame: m.name for m in act.pose_markers}
    carry = name in CARRY_CLIPS
    pumpkin_show(carry)
    arm.animation_data.action = act
    main = (35, 3) if name in PRESENT else (135, 25)
    ortho, tgt = (13.0, (0, 0, 4.8)) if carry else ((11.0, (0, 0, 3.6)) if name in ("SS_Gargoyle_StoneDrop_Preview",) or name in PRESENT else (10.5, (0, 0, 3.3)))
    rows = [(main, frames[i : i + 5]) for i in range(0, len(frames), 5)] + [((90, 5), frames[::2][:5])]
    tiles = []
    for rowi, ((az, el), fr) in enumerate(rows):
        for ci in range(5):
            f = fr[ci] if ci < len(fr) else None
            pth = os.path.join(tmp, "t_%d_%d.png" % (rowi, ci))
            if f is None:
                rv.setup(W, H, "night")
                for o in bpy.data.objects:
                    if o.type == "MESH":
                        o.hide_render = True
                cam(az, el, ortho=ortho, tgt=tgt)
                rv.render(pth)
                for o in bpy.data.objects:
                    if o.type == "MESH":
                        o.hide_render = False
                pumpkin_show(carry)
            else:
                scene.frame_set(f)
                upd()
                if carry:
                    proot.location = C0 + root_delta()
                    upd()
                render_tile(pth, az, el, ["f%d%s" % (f, ("  " + mk[f]) if f in mk else "")], size=0.4, ortho=ortho, tgt=tgt)
            tiles.append(pth)
    sp = os.path.join(OUT, "strip_%s.png" % name.replace("SS_Gargoyle_", ""))
    rv.tile(tiles, sp, 5)
    strip_paths[name] = sp
    for t in tiles:
        os.remove(t)
pumpkin_show(True)

# ---- 2. audits ---------------------------------------------------------------------------------------------------
stretch_rows, carry_rows = [], []
for name, act in sorted(actions.items()):
    a, b = (int(x) for x in act.frame_range)
    carry = name in CARRY_CLIPS
    worst, gmin, hmax = {"stretch": 0}, {"gap": 1e9}, 0.0
    for f in range(a, b + 1):
        s = frame_stats(act, f, carry)
        if s["stretch"] > worst["stretch"]:
            worst = dict(s, f=f)
        if carry:
            if s["gap"] < gmin["gap"]:
                gmin = dict(s, f=f)
            hmax = max(hmax, s["hand"])
    stretch_rows.append((name, worst))
    print("STRETCH", name, "%.3f" % worst["stretch"], "f%d" % worst["f"], worst["where"])
    if carry:
        carry_rows.append((name, gmin, hmax))
        print("CARRY", name, "min gap %.3f at f%d" % (gmin["gap"], gmin["f"]), "head %.3f" % gmin["head_gap"], "hand max %.3f" % hmax)
with open(os.path.join(OUT, "stretch_audit.md"), "w") as fh:
    fh.write("# Gargoyle stretch audit\n\nMax edge ratio over every frame of each clip (body mesh edges longer than 0.05 at rest), vs rest. Flag > 1.5. The worst edge's dominant vertex group is listed.\n\n| Clip | max edge ratio | frame | region | flag |\n|---|---|---|---|---|\n")
    for name, w in stretch_rows:
        fh.write("| %s | %.3f | %d | %s | %s |\n" % (name, w["stretch"], w["f"], w["where"], "FLAG" if w["stretch"] > 1.5 else "ok"))

# ---- 2b. close-ups of the worst-stretch frame (shear check) at the gameplay camera ---------------------------------------
if os.environ.get("CLOSEUPS_ONLY") != "0":
    cu = []
    for name, w in stretch_rows:
        if name not in ("SS_Gargoyle_Carry", "SS_Gargoyle_Mastery", "SS_Gargoyle_Ready", "SS_Gargoyle_StoneDrop_Preview"):
            continue
        arm.animation_data.action = actions[name]
        scene.frame_set(w["f"])
        upd()
        pumpkin_show(False)
        for az, el, tg in ((135, 25, (0, 0.4, 4.0)), (180, 20, (0, 0.8, 4.0)), (35, 3, (0, -0.2, 3.8))):
            pth = os.path.join(tmp, "z_%s_%d.png" % (name, az))
            render_tile(pth, az, el, [name.replace("SS_Gargoyle_", "") + " f%d  edge %.1f" % (w["f"], w["stretch"])], w=W, h=H, size=0.3, ortho=6.5, tgt=tg)
            cu.append(pth)
    rv.tile(cu, os.path.join(OUT, "closeups_worst_frames.png"), 3)
    for q in cu:
        os.remove(q)
    pumpkin_show(True)

# ---- 3. face visibility and the carry sheet -------------------------------------------------------------------------
face = {}
for name in CARRY_CLIPS:
    act = actions[name]
    a, b = (int(x) for x in act.frame_range)
    worst = 0.0
    for f in range(a, b, 6):
        arm.animation_data.action = act
        scene.frame_set(f)
        upd()
        proot.location = C0 + root_delta()
        upd()
        worst = max(worst, face_hidden(os.path.join(tmp, "_m.png")) or 0.0)
    face[name] = worst
    print("FACE", name, "max %.1f%% hidden" % worst)
sheet = []
for name, gm, hmax in carry_rows:
    arm.animation_data.action = actions[name]
    scene.frame_set(gm["f"])
    upd()
    proot.location = C0 + root_delta()
    upd()
    for az, el in ((0, 20), (135, 25), (90, 5)):
        pth = os.path.join(tmp, "c_%s_%d.png" % (name, az))
        render_tile(pth, az, el, [name.replace("SS_Gargoyle_", "") + " f%d worst" % gm["f"], "gap %.2f head %.2f" % (gm["gap"], gm["head_gap"]), "hand %.2f face hid %.0f%%" % (gm["hand"], face[name])], w=260, h=310, size=0.42)
        sheet.append(pth)
rv.tile(sheet, os.path.join(OUT, "carry_sheet.png"), 3)
for p in sheet:
    os.remove(p)
with open(os.path.join(OUT, "carry_audit.md"), "w") as fh:
    fh.write("# Gargoyle carry audit\n\nPumpkin = true-size Hero Pumpkin v2 at the canonical point (Blender (0,-1.5,8.69), Roblox HumanoidRootPart (0,5.5,-1.5)), following the root bone translation. gap = nearest distance from every non-hand/forearm vertex (hand+LowerArm weight > 0.5 excluded) to the pumpkin surface over every frame. Rule: gap >= 0.5, no clip, face visible (front-high, sampled every 6th frame).\n\n| Clip | min gap (non-hand) | frame | head gap | max hand distance | face hidden max |\n|---|---|---|---|---|---|\n")
    for name, gm, hmax in carry_rows:
        fh.write("| %s | %.3f | %d | %.3f | %.3f | %.1f%% |\n" % (name, gm["gap"], gm["f"], gm["head_gap"], hmax, face[name]))
os.remove(os.path.join(tmp, "_m.png"))


# ---- 4. banner on the Stone Drop strip + contact sheet ---------------------------------------------------------------
def banner(text, width):
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = True
    rv.setup(width, 70, "night")
    ortho = 24.0
    c = rv.camera((0, -48, 4.2), (0, 0, 4.2), ortho=ortho)
    clear_labels()
    mat = rv.flat_mat("M_LblY", "#FFD060")
    cu = bpy.data.curves.new("lbl", "FONT")
    cu.body, cu.size, cu.align_x = text, 0.55, "LEFT"
    ob = bpy.data.objects.new("LBL_b", cu)
    scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    ob.parent = c
    ob.location = (-ortho / 2 + 0.3, -0.25, -6)
    pth = os.path.join(tmp, "_banner.png")
    rv.render(pth)
    clear_labels()
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = False
    return pth


def stack(paths, out, half=False):
    ims = []
    for q in paths:
        im = bpy.data.images.load(q)
        ims.append(np.array(im.pixels[:], dtype=np.float32).reshape(im.size[1], im.size[0], 4))
        bpy.data.images.remove(im)
    if half:
        ims = [i[::2, ::2] for i in ims]
    w = max(i.shape[1] for i in ims)
    rows = [np.pad(i, ((0, 0), (0, w - i.shape[1]), (0, 0)), constant_values=1.0) for i in ims]
    full = np.vstack(rows[::-1])  # image rows are bottom-up: first path ends on top
    img = bpy.data.images.new("stk", w, full.shape[0], alpha=True)
    img.pixels = full.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()


sd = strip_paths["SS_Gargoyle_StoneDrop_Preview"]
raw = os.path.join(tmp, "_sd_raw.png")
os.replace(sd, raw)
bn = banner(DEV, W * 5)
stack([bn, raw], sd)
stack([strip_paths[n] for n in STRIPS], os.path.join(OUT, "anim_contact_sheet.png"), half=True)
for p in (bn, raw):
    os.remove(p)
os.rmdir(tmp)
print("DONE")
