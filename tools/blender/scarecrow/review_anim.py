"""Scarecrow animation review: key-pose strips, carry sheet with gaps, stretch audit, contact sheet (background Blender only).

  blender -b --factory-startup art/blender/monsters/scarecrow/default/SS_Scarecrow_Default_Anim.blend \
      --python tools/blender/scarecrow/review_anim.py -- docs/art/scarecrow/review/anim [clip,clip,...]

Never saves the .blend. Writes per clip <Clip>_strip.png (key frames from the 3/4-back-high gameplay camera plus one side
view, frame numbers printed), carry_sheet.png (Carry + CarryRun frames with the true-size Hero Pumpkin at the carry point,
the gap printed), anim_audit.md (stretch audit max edge ratio vs rest per clip, carry gaps, floor contact) and
anim_contact_sheet.png (the strips tiled).
"""

import math
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "vampire"))
sys.path.insert(0, HERE)
argv = sys.argv[sys.argv.index("--") + 1 :]
OUT = os.path.abspath(argv[0])
ONLY = argv[1].split(",") if len(argv) > 1 else None
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402
import scarecrow_clip_poses as cp  # noqa: E402

REPO = rv.REPO
PUMPKIN_BLEND = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
CARRY = Vector((0, -1.5, 8.69))
PREVIEW = "SS_Scarecrow_CrowScatter_Preview"
FRONT_LOW = {"SS_Scarecrow_Select", "SS_Scarecrow_Ready", "SS_Scarecrow_TopKeepers", "SS_Scarecrow_Mastery"}  # seen from the front, slightly low
os.makedirs(OUT, exist_ok=True)
scene = bpy.context.scene
ARM = next(o for o in bpy.data.objects if o.type == "ARMATURE")
BODY = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_Body"))
rv.require_background()
ARM.animation_data_create()
CLIP_ORDER = ["Idle", "Run", "Carry", "CarryRun", "CrowScatter_Preview", "Select", "Ready", "TopKeepers", "Mastery"]
ACTIONS = {a.name: a for a in bpy.data.actions if a.name.startswith("SS_Scarecrow_")}


def fcurves(action):
    out = []
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out


def key_frames(action, loop):
    fr = sorted({int(kp.co.x) for fc in fcurves(action) for kp in fc.keyframe_points})
    if loop and len(fr) > 1:
        fr = fr[:-1]
    if len(fr) > 9:
        fr = [fr[round(i * (len(fr) - 1) / 8)] for i in range(9)]
    return fr


def is_loop(action):
    return any(m.type == "CYCLES" for fc in fcurves(action)[:1] for m in fc.modifiers)


def set_frame(action, f):
    ARM.animation_data.action = action
    scene.frame_set(f)
    bpy.context.view_layer.update()


def evaluated(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    pts = [ev.matrix_world @ v.co for v in me.vertices]
    ev.to_mesh_clear()
    return pts


# ---------------------------------------------------------------- pumpkin + weights for the carry audit
def append_pumpkin():
    with bpy.data.libraries.load(PUMPKIN_BLEND, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith("SPK_HeroPumpkin_v2")]
    objs = [o for o in dst.objects if o is not None]
    root = bpy.data.objects.new("PREVIEW_Pumpkin", None)
    scene.collection.objects.link(root)
    for o in objs:
        scene.collection.objects.link(o)
        o.parent = root
    root.location = CARRY
    bpy.context.view_layer.update()
    return root, objs


PUMP_ROOT, PUMP_OBJS = append_pumpkin()
PUMP_BODY = next(o for o in PUMP_OBJS if o.name.endswith("Body"))
dg0 = bpy.context.evaluated_depsgraph_get()
BVH = BVHTree.FromObject(PUMP_BODY, dg0)
PINV = PUMP_BODY.matrix_world.inverted()
VG = {g.index: g.name for g in BODY.vertex_groups}


def weights(name_set):
    out = []
    for v in BODY.data.vertices:
        out.append(sum(g.weight for g in v.groups if VG[g.group] in name_set))
    return out


W_HAND = weights({"LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm"})
W_CROW = weights({"X_Crow"})
W_HEAD = weights({"Head"})
SHOW = [(f, o) for f, o in ((0, PUMP_ROOT),)]


def pump_dist(p):
    loc, n, idx, d = BVH.find_nearest(PINV @ p)
    return d if loc is not None else 99.0


def carry_metrics():
    pts = evaluated(BODY)
    best_nh, best_crow, best_head, hand = 99.0, 99.0, 99.0, 99.0
    for i, p in enumerate(pts):
        if (p - CARRY).length > 6.0:
            continue
        d = pump_dist(p)
        if W_CROW[i] > 0.5:
            best_crow = min(best_crow, d)
        elif W_HAND[i] > 0.5:
            hand = min(hand, d)
        else:
            best_nh = min(best_nh, d)
            if W_HEAD[i] > 0.5:
                best_head = min(best_head, d)
    return best_nh, best_crow, best_head, hand


def show_pumpkin(on):
    for o in [PUMP_ROOT] + PUMP_OBJS:
        o.hide_render = not on
        o.hide_viewport = not on


# ---------------------------------------------------------------- renders
def cam_loc(az, el, tgt, dist=48.0):
    a, e = math.radians(az), math.radians(el)
    return (tgt[0] - dist * math.cos(e) * math.sin(a), tgt[1] - dist * math.cos(e) * math.cos(a), tgt[2] + dist * math.sin(e))


def clear_labels():
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)


def billboard(text, cam, pos, size):
    cu = bpy.data.curves.new("lbl", "FONT")
    cu.body = text
    cu.size = size
    cu.align_x = "CENTER"
    ob = bpy.data.objects.new("LBL_" + text[:12], cu)
    scene.collection.objects.link(ob)
    ob.rotation_euler = cam.rotation_euler
    ob.location = pos
    return ob


def panel(path, az, el, lines, tgt=(0, 0, 4.4), ortho=12.5, size=(300, 400), dev=False):
    clear_labels()
    cam = rv.camera(cam_loc(az, el, tgt), tgt, ortho=ortho)
    bpy.context.view_layer.update()
    right = cam.matrix_world.to_3x3() @ Vector((1, 0, 0))
    up = cam.matrix_world.to_3x3() @ Vector((0, 1, 0))
    base = Vector(tgt) - up * (ortho * 0.5 - 0.5) * 0.0
    for i, t in enumerate(lines):
        billboard(t, cam, Vector(tgt) + up * (-ortho * 0.5 * 1.0 + 0.45 + 0.5 * (len(lines) - 1 - i)) * 1.0 + Vector((0, 0, 0)), 0.42)
    if dev:
        billboard("DEV / ANIMATION PREVIEW", cam, Vector(tgt) + up * (ortho * 0.5 - 0.7 - 0.0), 0.5)
        billboard("gameplay PROPOSED, not implemented", cam, Vector(tgt) + up * (ortho * 0.5 - 1.3), 0.4)
    rv.setup(size[0], size[1], "night")
    scene.display.shading.color_type = "TEXTURE"
    rv.render(path)


def tmp(name):
    return os.path.join(OUT, "_" + name + ".png")


def strip(clip):
    action = ACTIONS[clip]
    loop = is_loop(action)
    frames = key_frames(action, loop)
    carry = clip in ("SS_Scarecrow_Carry", "SS_Scarecrow_CarryRun")
    show_pumpkin(carry)
    dev = clip == PREVIEW
    paths = []
    for i, f in enumerate(frames):
        set_frame(action, f)
        label = [f"f{f}"]
        if carry:
            m = carry_metrics()
            label = [f"f{f} gap {m[0]:.2f}"]
        p = tmp(f"{clip}_{i}")
        panel(p, *((0, -6) if clip in FRONT_LOW else (135, 25)), label, dev=dev)
        paths.append(p)
    f_side = frames[min(len(frames) - 1, max(0, len(frames) // 2))]
    if clip.endswith("Run"):
        f_side = frames[0]
    set_frame(action, f_side)
    p = tmp(f"{clip}_side")
    panel(p, 90, 0, [f"side f{f_side}"], dev=dev)
    paths.append(p)
    out = os.path.join(OUT, f"{clip.replace('SS_Scarecrow_', '')}_strip.png")
    rv.tile(paths, out, len(paths))
    for p in paths:
        os.remove(p)
    show_pumpkin(False)
    return out, frames


# ---------------------------------------------------------------- audits
def edge_pairs():
    return [(e.vertices[0], e.vertices[1]) for e in BODY.data.edges]


ARM.animation_data.action = None
for pb in ARM.pose.bones:
    pb.matrix_basis = __import__("mathutils").Matrix.Identity(4)
bpy.context.view_layer.update()
EDGES = edge_pairs()
REST_PTS = evaluated(BODY)
REST_LEN = [(REST_PTS[a] - REST_PTS[b]).length for a, b in EDGES]


def stretch_for(action):
    a, b = (int(x) for x in action.frame_range)
    worst, wf, bad = 0.0, a, 0
    for f in range(a, b + 1):
        set_frame(action, f)
        pts = evaluated(BODY)
        r = 0.0
        n = 0
        for (i, j), l0 in zip(EDGES, REST_LEN):
            if l0 > 1e-3:
                q = (pts[i] - pts[j]).length / l0
                if q > r:
                    r = q
                if q > 1.5:
                    n += 1
        if r > worst:
            worst, wf, bad = r, f, n
    return worst, wf, bad


def carry_audit(action):
    a, b = (int(x) for x in action.frame_range)
    nh = (99.0, 0)
    crow = (99.0, 0)
    head = (99.0, 0)
    hand = (0.0, 0)
    for f in range(a, b + 1):
        set_frame(action, f)
        m = carry_metrics()
        if m[0] < nh[0]:
            nh = (m[0], f)
        if m[1] < crow[0]:
            crow = (m[1], f)
        if m[2] < head[0]:
            head = (m[2], f)
        if m[3] > hand[0]:
            hand = (m[3], f)
    return nh, crow, head, hand


def floor_audit(action):
    a, b = (int(x) for x in action.frame_range)
    lo, hi = 99.0, -99.0
    for f in range(a, b + 1):
        set_frame(action, f)
        z = cp.ap.lowest_leg_z(BODY)
        lo, hi = min(lo, z), max(hi, z)
        if f % 1 == 0 and action.name.endswith("Run"):
            print(f"FLOOR {action.name} f{f} {z:.3f}")
    return lo, hi


def main():
    names = [f"SS_Scarecrow_{c}" for c in CLIP_ORDER]
    if ONLY:
        names = [n for n in names if any(o in n for o in ONLY)]
    lines = ["| clip | frames | markers | max edge ratio (frame) | edges >1.5 | flag |", "|---|---|---|---|---|---|"]
    strips = []
    notes = []
    for clip in names:
        action = ACTIONS[clip]
        out, frames = strip(clip)
        strips.append(out)
        mx, wf, bad = stretch_for(action)
        a, b = (int(x) for x in action.frame_range)
        mk = ", ".join(f"{m.name}@{m.frame}" for m in action.pose_markers) or "-"
        tag = clip.replace("SS_Scarecrow_", "") + (" (DEV / ANIMATION PREVIEW - gameplay PROPOSED, not implemented)" if clip == PREVIEW else "")
        lines.append(f"| {tag} | {a}-{b} | {mk} | {mx:.2f} (f{wf}) | {bad} | {'FLAG' if mx > 1.5 else 'ok'} |")
        print(f"STRETCH {clip} max {mx:.2f} at f{wf}, edges>1.5: {bad}")
        if clip in ("SS_Scarecrow_Carry", "SS_Scarecrow_CarryRun"):
            nh, crow, head, hand = carry_audit(action)
            notes.append(f"- {clip}: min non-hand gap to the true-size Hero Pumpkin {nh[0]:.2f} (f{nh[1]}); head/brim {head[0]:.2f} (f{head[1]}); crow {crow[0]:.2f} (f{crow[1]}); farthest hand-to-pumpkin {hand[0]:.2f} (f{hand[1]})")
            print("CARRYGAP", clip, f"nonhand {nh[0]:.3f} f{nh[1]} head {head[0]:.3f} crow {crow[0]:.3f} hand_far {hand[0]:.3f} f{hand[1]}")
        if clip in ("SS_Scarecrow_Run", "SS_Scarecrow_CarryRun", "SS_Scarecrow_Idle"):
            lo, hi = floor_audit(action)
            notes.append(f"- {clip}: lowest leg vertex z over the clip {lo:.2f} to {hi:.2f} (0 = floor)")
    sheet_src = [os.path.join(OUT, f"{c}_strip.png") for c in ("Carry", "CarryRun") if os.path.exists(os.path.join(OUT, f"{c}_strip.png"))]
    if sheet_src:
        rv.tile(sheet_src, os.path.join(OUT, "carry_sheet.png"), 1)
    rv.tile(strips, os.path.join(OUT, "anim_contact_sheet.png"), 1)
    with open(os.path.join(OUT, "anim_audit.md"), "w", encoding="utf-8") as fh:
        fh.write("# Scarecrow animation audit (generated by tools/blender/scarecrow/review_anim.py)\n\n")
        fh.write("\n".join(lines) + "\n\nCarry / floor notes\n\n" + "\n".join(notes) + "\n")


main()
