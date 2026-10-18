"""Patchwork animation review (background Blender only, never saves).

  blender -b --factory-startup art/blender/monsters/patchwork/default/SS_Patchwork_Default_Anim.blend \
      --python tools/blender/patchwork/review_anim.py -- [out_dir]

Writes to docs/art/patchwork/review/anim/: <clip>_strip.png (key frames from the 3/4-back-high gameplay camera, frame
numbers, plus one side view), carry_sheet.png (true-size Hero Pumpkin at the canonical point (0,-1.5,8.69), gap printed per
frame), anim_contact_sheet.png, stretch_audit.md (stretch and carry tables; also printed as STRETCH / CARRY lines).
Carry gap = min distance, pumpkin surface to every non-hand / non-forearm body vertex (both directions).
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
sys.path.insert(0, HERE)
_a = sys.argv
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

sys.argv = _a
import patchwork_clips as pc  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0]) if argv else os.path.join(REPO, "docs", "art", "patchwork", "review", "anim")
os.makedirs(OUT, exist_ok=True)
SCRATCH = os.path.join(os.environ.get("TEMP", "."), "pw_anim")
os.makedirs(SCRATCH, exist_ok=True)
PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
CARRY_C = Vector((0, -1.5, 8.6924))
DEV = "SS_Patchwork_StaticSlam_Preview"
DEV_LABEL = "DEV / ANIMATION PREVIEW - gameplay PROPOSED, not implemented"
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = next(o for o in bpy.data.objects if o.name.endswith("_Body"))
eyes = next(o for o in bpy.data.objects if o.name.endswith("_Eyes"))
TW, TH = 240, 300


def upd():
    bpy.context.view_layer.update()


def cam_pos(az, el, dist=48.0, tgt=(0, 0, 4.8)):
    a, e = math.radians(az), math.radians(el)
    return (tgt[0] - dist * math.cos(e) * math.sin(a), tgt[1] - dist * math.cos(e) * math.cos(a), tgt[2] + dist * math.sin(e)), tgt


CAMS = {"back34": cam_pos(135, 25), "side": cam_pos(90, 5), "front": cam_pos(0, 20), "select": cam_pos(28, -4, 48.0, (0, 0, 3.7))}
PRESENTATION = ("SS_Patchwork_Select", "SS_Patchwork_Ready", "SS_Patchwork_TopKeepers", "SS_Patchwork_Mastery")


def coords(obj):
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    ev.to_mesh_clear()
    m = np.array(obj.matrix_world)
    return a.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


def set_frame(clip, f):
    arm.animation_data_create()
    arm.animation_data.action = bpy.data.actions[clip]
    scene.frame_set(f)
    upd()


gn = {g.index: g.name for g in body.vertex_groups}
NV = len(body.data.vertices)
W = {}
for v in body.data.vertices:
    for g in v.groups:
        W.setdefault(gn[g.group], np.zeros(NV))[v.index] = g.weight
HANDFORE = sum((w for n, w in W.items() if n.endswith(("Hand", "LowerArm"))), np.zeros(NV)) > 0.5
NONHAND = ~HANDFORE
lt = body.data.copy()
lt.calc_loop_triangles()
TRIS = np.empty(len(lt.loop_triangles) * 3, np.int32)
lt.loop_triangles.foreach_get("vertices", TRIS)
TRIS = TRIS.reshape(-1, 3)
bpy.data.meshes.remove(lt)
ed = np.empty(len(body.data.edges) * 2, np.int32)
body.data.edges.foreach_get("vertices", ed)
EDGES = ed.reshape(-1, 2)
SEL = NONHAND[TRIS[:, 0]] & NONHAND[TRIS[:, 1]] & NONHAND[TRIS[:, 2]]

with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
    dst.objects = list(src.objects)
    dst.materials = list(src.materials)
proot = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
scene.collection.objects.link(proot)
pm = []
for o in dst.objects:
    if o is not None and o.type == "MESH":
        scene.collection.objects.link(o)
        o.name = "PREVIEW_" + o.name
        o.parent = proot
        pm.append(o)
proot.location = CARRY_C
upd()
pv, pt, off = [], [], 0
for o in pm:
    c = coords(o)
    me = o.data
    me.calc_loop_triangles()
    t = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", t)
    pv.append(c)
    pt.append(t.reshape(-1, 3) + off)
    off += len(c)
PV, PT = np.vstack(pv), np.vstack(pt)
PTREE = BVHTree.FromPolygons([tuple(map(float, c)) for c in PV], [tuple(map(int, t)) for t in PT])
for o in pm:
    o.hide_render = True


def carry_gap(co, full):
    d = min((PTREE.find_nearest(Vector(co[i]))[3] or 1e9) for i in np.where(NONHAND)[0])
    if full:
        bt = BVHTree.FromPolygons([tuple(map(float, c)) for c in co], [tuple(map(int, t)) for t in TRIS[SEL]])
        for p in PV[::3]:
            r = bt.find_nearest(Vector(p))[3]
            if r is not None and r < d:
                d = r
    return float(d)


def face_hidden(co_eyes):
    fc, _ = CAMS["front"]
    o = Vector(fc)
    hit = 0
    pts = co_eyes[::2]
    for p in pts:
        dvec = Vector(p) - o
        if PTREE.ray_cast(o, dvec.normalized(), dvec.length - 0.05)[0] is not None:
            hit += 1
    return 100.0 * hit / max(len(pts), 1)


arm.data.pose_position = "REST"
for pb in arm.pose.bones:
    pb.matrix_basis = Matrix.Identity(4)
upd()
REST = coords(body)
REST_LEN = np.linalg.norm(REST[EDGES[:, 0]] - REST[EDGES[:, 1]], axis=1)
OKE = REST_LEN > 0.05
arm.data.pose_position = "POSE"


def stretch(co):
    r = np.linalg.norm(co[EDGES[:, 0]] - co[EDGES[:, 1]], axis=1)[OKE] / REST_LEN[OKE]
    return float(r.max())


def load_img(p):
    img = bpy.data.images.load(p)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    return a[:, :, :3]


def save_img(a, p):
    a = np.concatenate([a, np.ones((a.shape[0], a.shape[1], 1), np.float32)], axis=2)
    h, w = a.shape[:2]
    img = bpy.data.images.new("o", w, h, alpha=True)
    img.pixels = a.ravel()
    img.filepath_raw = p
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print("saved", p)


def clear_lbl():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


def label(lines, ortho, w, h, size=0.42):
    cam = scene.camera
    white = rv.flat_mat("M_Lbl", "#FFFFFF")
    for i, t in enumerate(lines):
        cu = bpy.data.curves.new("l", "FONT")
        cu.body = t
        cu.size = size
        ob = bpy.data.objects.new("LBL_%d" % i, cu)
        scene.collection.objects.link(ob)
        ob.data.materials.append(white)
        ob.parent = cam
        ob.location = (-ortho * w / h / 2 + 0.2, -ortho / 2 + 0.25 + 0.55 * (len(lines) - 1 - i), -6)


def render_frame(view, lines, pumpkin=False, w=TW, h=TH, ortho=12.0):
    rv.setup(w, h, "night")
    scene.display.shading.color_type = "TEXTURE"
    loc, tgt = CAMS[view]
    rv.camera(loc, tgt, ortho=ortho)
    for o in pm:
        o.hide_render = not pumpkin
    body.hide_render = eyes.hide_render = False
    clear_lbl()
    label(lines, ortho, w, h)
    p = os.path.join(SCRATCH, "_f.png")
    rv.render(p)
    clear_lbl()
    return load_img(p)


def banner(text_lines, width):
    clear_lbl()
    hidden = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith("LBL_")]
    for o in hidden:
        o.hide_render = True
    h = 26 * len(text_lines) + 10
    rv.setup(width, h, "night")
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "OBJECT"
    rv.camera((0, -40, 0), (0, 0, 0), ortho=width / 20.0)
    cam = scene.camera
    white = rv.flat_mat("M_Lbl2", "#FFFFFF")
    for i, t in enumerate(text_lines):
        cu = bpy.data.curves.new("b", "FONT")
        cu.body = t
        cu.size = 0.8
        ob = bpy.data.objects.new("LBL_b%d" % i, cu)
        scene.collection.objects.link(ob)
        ob.data.materials.append(white)
        ob.parent = cam
        ob.location = (-width / 40.0 + 0.3, (h / 20.0) / 2 - 1.0 - 1.3 * i, -6)
    p = os.path.join(SCRATCH, "_b.png")
    rv.render(p)
    clear_lbl()
    for o in hidden:
        o.hide_render = o in pm
    return load_img(p)


def hstack(imgs):
    return np.concatenate(imgs, axis=1)


def vstack_top_down(imgs):
    """Stack images so the first is on top (Blender image rows are bottom-up), padding widths with black."""
    w = max(i.shape[1] for i in imgs)
    out = [np.concatenate([i, np.zeros((i.shape[0], w - i.shape[1], 3), np.float32)], axis=1) for i in imgs]
    return np.concatenate(out[::-1], axis=0)


def strip_frames(clip, a, b):
    if clip == DEV:
        return [0, 3, 7, 10, 12, 13, 14, 16, 18, 24, 36, 42, 54]
    return sorted({round(a + (b - a) * i / 8) for i in range(8 if clip in ("SS_Patchwork_Run", "SS_Patchwork_CarryRun") else 9)})



def main():
    clips = list(pc.CLIPS.keys())
    strips, stretch_rows = {}, []
    for clip in clips:
        act = bpy.data.actions[clip]
        a, b = int(act.frame_range[0]), int(act.frame_range[1])
        frames = strip_frames(clip, a, b)
        tiles = []
        for f in frames:
            set_frame(clip, f)
            tiles.append(render_frame("select" if clip in PRESENTATION else "back34", ["%s f%d" % (clip[12:], f)], ortho=9.0 if clip in PRESENTATION else 12.0))
        peak = 14 if clip == DEV else frames[len(frames) // 2]
        set_frame(clip, peak)
        tiles.append(render_frame("side", ["side f%d" % peak]))
        marks = ", ".join("%s@%d" % (m.name, m.frame) for m in sorted(act.pose_markers, key=lambda m: m.frame)) or "none"
        lines = ["%s%s   frames %d-%d @30fps   %s   markers: %s" % (clip, "  [3/4-front low Monster Select camera]" if clip in PRESENTATION else "", a, b, "loop" if pc.CLIPS[clip]["loop"] else "once", marks)]
        if clip == DEV:
            lines.append(DEV_LABEL)
        strip = vstack_top_down([banner(lines, TW * len(tiles)), hstack(tiles)])
        save_img(strip, os.path.join(OUT, clip[3:].lower() + "_strip.png"))
        strips[clip] = strip
        mx, mxf = 0.0, a
        for f in range(a, b + 1):
            set_frame(clip, f)
            s = stretch(coords(body))
            if s > mx:
                mx, mxf = s, f
        stretch_rows.append((clip, a, b, mx, mxf))
        print("STRETCH %s max %.3f at f%d" % (clip, mx, mxf))

    carry_rows, tiles_f, tiles_b = [], [], []
    for clip in ("SS_Patchwork_Carry", "SS_Patchwork_CarryRun"):
        act = bpy.data.actions[clip]
        a, b = int(act.frame_range[0]), int(act.frame_range[1])
        worst, fh_max = (1e9, a), 0.0
        for f in range(a, b + 1):
            set_frame(clip, f)
            g = carry_gap(coords(body), f % 2 == 0)
            fh_max = max(fh_max, face_hidden(coords(eyes)))
            if g < worst[0]:
                worst = (g, f)
        carry_rows.append((clip, worst[0], worst[1], fh_max))
        print("CARRY %s min gap %.2f at f%d face hidden max %.0f%%" % (clip, worst[0], worst[1], fh_max))
        for f in (a, a + (b - a) // 4, a + (b - a) // 2, a + 3 * (b - a) // 4):
            set_frame(clip, f)
            g = carry_gap(coords(body), True)
            lines = ["%s f%d" % (clip[12:], f), "gap %.2f (min %.2f)" % (g, worst[0])]
            tiles_f.append(render_frame("front", lines, True, 300, 360))
            tiles_b.append(render_frame("back34", lines, True, 300, 360))
    cs = vstack_top_down([hstack(tiles_f[:4]), hstack(tiles_b[:4]), hstack(tiles_f[4:]), hstack(tiles_b[4:])])
    cban = banner(["Carry sheet: true-size Hero Pumpkin at (0,-1.5,8.69); gap = min non-hand distance to the pumpkin surface (rule >= 0.5)",
                   "   ".join("%s min %.2f (f%d), face hidden %.0f%%" % (c[12:], g, f, fh) for c, g, f, fh in carry_rows)], cs.shape[1])
    save_img(vstack_top_down([cban, cs]), os.path.join(OUT, "carry_sheet.png"))
    save_img(vstack_top_down([strips[c] for c in clips]), os.path.join(OUT, "anim_contact_sheet.png"))

    with open(os.path.join(OUT, "stretch_audit.md"), "w", encoding="utf-8") as fh:
        fh.write("# Patchwork stretch audit (max edge ratio vs rest, whole body mesh, flag > 1.5)\n\n| Clip | Frames | Max ratio | At frame | Flag |\n|---|---|---|---|---|\n")
        for c, a, b, mx, f in stretch_rows:
            fh.write("| %s | %d-%d | %.3f | %d | %s |\n" % (c, a, b, mx, f, "FLAG" if mx > 1.5 else "ok"))
        fh.write("\n## Carry (rule: gap >= 0.5, face visible, no clip)\n\n| Clip | Min gap | At frame | Face hidden max |\n|---|---|---|---|\n")
        for c, g, f, fhid in carry_rows:
            fh.write("| %s | %.2f | %d | %.0f%% |\n" % (c, g, f, fhid))


main()
