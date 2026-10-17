"""Carry regression for one launch monster at two pumpkin placements (background Blender only, never saves).

  blender -b --factory-startup <monster blend> --python run_reconcile.py -- <Name> <out_dir> <scratch_dir>

Shipped five (Werewolf Witch Ghost Skeleton Vampire): open SS_<M>_Default_Anim.blend, use the SS_<M>_Carry action at its
first and middle frame (the worst case is reported). New five (Mummy Patchwork Scarecrow Gargoyle Slime): open
SS_<M>_Default.blend, apply POSES["carry"] from tools/blender/<m>/<m>_poses.py.
Pumpkin = Hero Pumpkin v2 at TRUE size (never scaled), origin = ball centre, identity orientation (stem up, faces -Y like
the monster). Placements in Blender (x, y, z) = (0, roblox_z, roblox_y + 3.1924):  OLD (0,4.72,0) -> (0,0,7.9124),
CANDIDATE (0,5.5,-1.5) -> (0,-1.5,8.6924).  NOTE: Blender y == Roblox z here (monsters face -Y, Roblox forward is -Z),
which is also what the pose modules use (CARRY = (0,-1.5,8.69)); the brief's "-z" would put the pumpkin behind the monster.
Prints `RESULT {json}` and writes <out_dir>/<name>_carry_reconcile.png plus <scratch>/lineup_<Name>.png.
"""

import importlib
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
_argv = sys.argv
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

sys.argv = _argv
argv = sys.argv[sys.argv.index("--") + 1 :]
NAME, OUT, SCRATCH = argv[0], os.path.abspath(argv[1]), os.path.abspath(argv[2])
os.makedirs(OUT, exist_ok=True)
os.makedirs(SCRATCH, exist_ok=True)
SHIPPED = NAME in ("Werewolf", "Witch", "Ghost", "Skeleton", "Vampire")
HRP = 3.1924
PLACEMENTS = {"OLD": Vector((0, 0.0, 4.72 + HRP)), "CANDIDATE": Vector((0, -1.5, 5.5 + HRP))}
PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
W_PX, H_PX, ORTHO = 520, 620, 16.0


def _cam_pos(az_deg, elev_deg, dist=48.0, tgt=(0, 0, 5.6)):
    a, e = math.radians(az_deg), math.radians(elev_deg)
    # az 0 = in front of the monster (-Y); +az swings to the monster's right (-X) then behind (+Y)
    return (tgt[0] - dist * math.cos(e) * math.sin(a), tgt[1] - dist * math.cos(e) * math.cos(a), tgt[2] + dist * math.sin(e)), tgt


CAMS = {"front_high": _cam_pos(0, 20), "back34_high": _cam_pos(135, 25)}
scene = bpy.context.scene


def upd():
    bpy.context.view_layer.update()


arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_Body"))
face_obj = None
for suf in ("_Eyes", "_Face", "_Glow"):
    face_obj = next((o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith(suf)), None)
    if face_obj is not None:
        break
print("ARM loc", tuple(arm.location), "body", body.name, "face", face_obj.name)

# ---- vertex classes from weights ------------------------------------------------------------------------------------
gn = {g.index: g.name for g in body.vertex_groups}
NV = len(body.data.vertices)
W = {}
for v in body.data.vertices:
    for g in v.groups:
        W.setdefault(gn[g.group], np.zeros(NV))[v.index] = g.weight


def wsum(pred):
    t = np.zeros(NV)
    for n, w in W.items():
        if pred(n):
            t += w
    return t


def is_hand(n):
    return n.endswith("Hand") or n.startswith(("X_Finger", "X_Thumb"))


def is_fore(n):
    return n.endswith("LowerArm")


HAND = wsum(is_hand) > 0.5
HANDFORE = wsum(lambda n: is_hand(n) or is_fore(n)) > 0.5
HEAD_KEYS = ("Head", "Hat", "Ear", "Brow", "Jaw", "Eye", "Lid", "Grin", "Headcloth", "Crow", "Mouth", "Iris", "Curl", "Drip_Lip")
HEAD = wsum(lambda n: any(k in n for k in HEAD_KEYS) and not n.endswith("Hand")) > 0.5
TORSO = (wsum(lambda n: "Torso" in n or "Cape" in n or "Wing" in n or "Goo" in n) > 0.5) & ~HEAD
BODYNH = ~HANDFORE  # every non-hand/forearm vertex (head, torso, upper arms, legs, accessories)
SKINREG = wsum(lambda n: n.endswith(("UpperArm", "LowerArm")) and not n.startswith("X_")) > 0.15
ed = np.empty(len(body.data.edges) * 2, np.int32)
body.data.edges.foreach_get("vertices", ed)
ed = ed.reshape(-1, 2)
EDGES = ed[SKINREG[ed[:, 0]] & SKINREG[ed[:, 1]]]
lt = body.data.copy()
lt.calc_loop_triangles()
TRIS = np.empty(len(lt.loop_triangles) * 3, np.int32)
lt.loop_triangles.foreach_get("vertices", TRIS)
TRIS = TRIS.reshape(-1, 3)
bpy.data.meshes.remove(lt)
print("classes: hand %d handfore %d head %d torso %d bodynh %d skin edges %d" % (HAND.sum(), HANDFORE.sum(), HEAD.sum(), TORSO.sum(), BODYNH.sum(), len(EDGES)))


def coords(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    ev.to_mesh_clear()
    m = np.array(obj.matrix_world)
    return a.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


# ---- pumpkin (true size) --------------------------------------------------------------------------------------------
with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
    dst.objects = list(src.objects)
    dst.materials = list(src.materials)
proot = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
scene.collection.objects.link(proot)
pmeshes = []
for o in dst.objects:
    if o is not None and o.type == "MESH":
        scene.collection.objects.link(o)
        o.name = "PREVIEW_" + o.name
        o.parent = proot
        pmeshes.append(o)
assert tuple(proot.scale) == (1.0, 1.0, 1.0)


def place(C):
    proot.location = Vector(C)
    upd()


def pumpkin_tris():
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
    return np.vstack(vs), np.vstack(ts)


# ---- posing ---------------------------------------------------------------------------------------------------------
mod = None
if not SHIPPED:
    sys.path.insert(0, os.path.join(REPO, "tools", "blender", NAME.lower()))
    mod = importlib.import_module(NAME.lower() + "_poses")
POSES = []  # (label, frame)
if SHIPPED:
    act = bpy.data.actions["SS_%s_Carry" % NAME]
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    arm.animation_data_create()
    arm.animation_data.action = act
    for lab, f in (("frame %d (first)" % f0, f0), ("frame %d (middle)" % ((f0 + f1) // 2), (f0 + f1) // 2)):
        POSES.append((lab, f))
else:
    POSES.append(("POSES['carry'] (%s)" % ("uses bone translation" if "__shift__" in mod.POSES["carry"] else "no bone translation"), None))


def set_pose(f):
    arm.data.pose_position = "POSE"
    if SHIPPED:
        scene.frame_set(f)
    else:
        mod.apply("carry", arm)
    upd()


def rest_coords():
    arm.data.pose_position = "REST"
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    upd()
    c = coords(body)
    arm.data.pose_position = "POSE"
    upd()
    return c


REST = rest_coords()
REST_LEN = np.linalg.norm(REST[EDGES[:, 0]] - REST[EDGES[:, 1]], axis=1)
EDGE_OK = REST_LEN > 0.05
LEFT = REST[:, 0] > 0  # Blender +X is the monster's left (it faces -Y)


def stretch(co):
    r = np.linalg.norm(co[EDGES[:, 0]] - co[EDGES[:, 1]], axis=1)[EDGE_OK] / REST_LEN[EDGE_OK]
    return float(r.max()), float(np.percentile(r, 99.5))


print("stretch sanity at rest (must be 1.0): %.4f" % stretch(REST)[0])


# ---- geometry metrics -----------------------------------------------------------------------------------------------
def mesh_gap(co, mask, ptree, pv):
    """Exact min distance between the pumpkin surface and the masked part of the body mesh (both directions)."""
    best = 1e9
    for i in np.where(mask)[0]:
        d = ptree.find_nearest(Vector(co[i]))[3]
        if d is not None and d < best:
            best = d
    sel = mask[TRIS[:, 0]] & mask[TRIS[:, 1]] & mask[TRIS[:, 2]]
    if sel.any():
        bt = BVHTree.FromPolygons([tuple(map(float, c)) for c in co], [tuple(map(int, t)) for t in TRIS[sel]])
        for p in pv:
            d = bt.find_nearest(Vector(p))[3]
            if d is not None and d < best:
                best = d
    return best


def geom(C):
    pv, pt = pumpkin_tris()
    ptree = BVHTree.FromPolygons([tuple(map(float, c)) for c in pv], [tuple(map(int, t)) for t in pt])
    co = coords(body)
    out = {
        "body_gap": mesh_gap(co, BODYNH, ptree, pv),
        "head_gap": mesh_gap(co, HEAD, ptree, pv),
        "torso_gap": mesh_gap(co, TORSO, ptree, pv),
    }
    for s, side in (("L", LEFT), ("R", ~LEFT)):
        ds = [ptree.find_nearest(Vector(co[i]))[3] for i in np.where(HAND & side)[0]]
        out["hand" + s] = float(min(ds)) if ds else None
    d = np.linalg.norm(co - np.array(C), axis=1) - 1.25
    out["sphere_gap"] = float(d[BODYNH].min())
    out["stretch"], out["stretch995"] = stretch(co)
    return out


# ---- rendering ------------------------------------------------------------------------------------------------------
def set_cam(view):
    loc, tgt = CAMS[view]
    rv.camera(loc, tgt, ortho=ORTHO)


def load_img(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    return a


def mask_render(path, view, objs_colors):
    set_cam(view)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = W_PX, H_PX, 100
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.world.color = (0, 0, 0)
    scene.display.render_aa = "OFF"
    sh = scene.display.shading
    sh.light, sh.color_type, sh.show_cavity, sh.show_specular_highlight = "FLAT", "OBJECT", False, False
    vis = {o.name for o, _ in objs_colors}
    for o in bpy.data.objects:
        if o.type == "MESH" and not o.name.startswith("LBL_"):
            o.hide_render = o.name not in vis
    for o, col in objs_colors:
        o.color = col
    rv.render(path)
    scene.display.render_aa = "FXAA"
    return load_img(path)[:, :, :3]


def count(img, which):
    r, g, b = img[:, :, 0], img[:, :, 1], img[:, :, 2]
    if which == "red":
        return int(((r > 0.6) & (g < 0.25) & (b < 0.25)).sum())
    return int(((g > 0.6) & (r < 0.25) & (b < 0.25)).sum())


def visibility():
    res = {}
    gray = (0.25, 0.25, 0.25, 1)
    red = [(o, (1, 0, 0, 1)) for o in pmeshes]
    for view in CAMS:
        p = os.path.join(SCRATCH, "_m.png")
        a = count(mask_render(p, view, red), "red")
        b = count(mask_render(p, view, red + [(body, gray), (face_obj, (0, 1, 0, 1))]), "red")
        e_alone = count(mask_render(p, view, [(face_obj, (0, 1, 0, 1))]), "green")
        e_nop = count(mask_render(p, view, [(body, gray), (face_obj, (0, 1, 0, 1))]), "green")
        e_full = count(mask_render(p, view, [(body, gray), (face_obj, (0, 1, 0, 1))] + red), "green")
        res[view] = {
            "pump_vis": 100.0 * b / max(a, 1),
            "face_hidden_by_pumpkin": (100.0 * (1 - e_full / e_nop)) if e_nop >= 25 else None,
            "face_px_alone": e_alone,
            "face_px_in_view_no_pumpkin": e_nop,
        }
    for o in bpy.data.objects:
        if o.type == "MESH" and not o.name.startswith("LBL_"):
            o.hide_render = False
    return res


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


def shaded(path, view, lines):
    clear_labels()
    rv.setup(W_PX, H_PX, "night")
    scene.display.shading.color_type = "TEXTURE"
    set_cam(view)
    cam = scene.camera
    white = rv.flat_mat("M_LblWhite", "#FFFFFF")
    for i, text in enumerate(lines):
        cu = bpy.data.curves.new("lbl", "FONT")
        cu.body = text
        cu.size = 0.42
        cu.align_x = "LEFT"
        ob = bpy.data.objects.new("LBL_%d" % i, cu)
        scene.collection.objects.link(ob)
        ob.data.materials.append(white)
        ob.parent = cam
        ob.location = (-ORTHO * W_PX / H_PX / 2 + 0.25, -ORTHO / 2 + 0.3 + 0.58 * (len(lines) - 1 - i), -6)
    rv.render(path)
    clear_labels()


# ---- run ------------------------------------------------------------------------------------------------------------
def fm(x, f="%.2f"):
    return "n/a" if x is None else f % x


results = {}
for pl, C in PLACEMENTS.items():
    place(C)
    per = []
    for lab, f in POSES:
        set_pose(f)
        g = geom(C)
        g["vis"] = visibility()
        g["pose"] = lab
        per.append((f, g))
    P = [p[1] for p in per]
    worst = min(per, key=lambda fg: fg[1]["body_gap"])
    agg = {
        "body_gap": min(p["body_gap"] for p in P),
        "head_gap": min(p["head_gap"] for p in P),
        "torso_gap": min(p["torso_gap"] for p in P),
        "sphere_gap": min(p["sphere_gap"] for p in P),
        "handL": max((p["handL"] for p in P if p["handL"] is not None), default=None),
        "handR": max((p["handR"] for p in P if p["handR"] is not None), default=None),
        "stretch": max(p["stretch"] for p in P),
        "stretch995": max(p["stretch995"] for p in P),
        "pump_vis_front": min(p["vis"]["front_high"]["pump_vis"] for p in P),
        "pump_vis_back": min(p["vis"]["back34_high"]["pump_vis"] for p in P),
        "face_hidden_front": max((p["vis"]["front_high"]["face_hidden_by_pumpkin"] or 0.0) for p in P),
        "face_hidden_back": max((p["vis"]["back34_high"]["face_hidden_by_pumpkin"] or 0.0) for p in P),
        "face_px_front": P[0]["vis"]["front_high"]["face_px_in_view_no_pumpkin"],
    }
    crit = {
        "gap>=0.15": agg["body_gap"] >= 0.15,
        "face<=10%": agg["face_hidden_front"] <= 10.0,
        "vis>=80%": min(agg["pump_vis_front"], agg["pump_vis_back"]) >= 80.0,
        "stretch<=1.5": agg["stretch"] <= 1.5,
        "hands<=1.5": max(h for h in (agg["handL"], agg["handR"]) if h is not None) <= 1.5,
    }
    agg["criteria"] = crit
    agg["PASS"] = all(crit.values())
    agg["failing"] = [k for k, v in crit.items() if not v]
    results[pl] = {"worst_frame": worst[0], "pose": worst[1]["pose"], "per_pose": P, "agg": agg}
    set_pose(worst[0])
    wg = worst[1]
    for view in CAMS:
        r = wg["vis"][view]
        fh = r["face_hidden_by_pumpkin"]
        lines = [
            "%s  %s  pumpkin (%.2f,%.2f,%.2f)" % (NAME, pl, C.x, C.y, C.z),
            "pose: %s" % wg["pose"],
            "gap body %.2f head %.2f torso %.2f  sphere-0.5 %.2f" % (agg["body_gap"], agg["head_gap"], agg["torso_gap"], agg["sphere_gap"] - 0.5),
            "hands L %s R %s  stretch %.2f (p99.5 %.2f)" % (fm(agg["handL"]), fm(agg["handR"]), agg["stretch"], agg["stretch995"]),
            "pumpkin vis %.0f%%  face hidden %s  %s" % (r["pump_vis"], (fm(fh, "%.0f%%") if fh is not None else "n/a (not in view)"), "PASS" if agg["PASS"] else "FAIL " + ",".join(agg["failing"])),
        ]
        shaded(os.path.join(SCRATCH, "_t_%s_%s.png" % (pl, view)), view, lines)
    if pl == "CANDIDATE":
        shaded(os.path.join(SCRATCH, "lineup_%s.png" % NAME), "back34_high", ["%s  CANDIDATE  body gap %.2f  %s" % (NAME, agg["body_gap"], "PASS" if agg["PASS"] else "FAIL")])

paths = [os.path.join(SCRATCH, "_t_%s_%s.png" % (pl, v)) for v in CAMS for pl in PLACEMENTS]
rv.tile(paths, os.path.join(OUT, "%s_carry_reconcile.png" % NAME.lower()), 2)
for p in paths:
    os.remove(p)
print("RESULT " + json.dumps({"monster": NAME, **results}, default=lambda o: None))
