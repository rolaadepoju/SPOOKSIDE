"""Shared helpers for the Select / Ready / TopKeepers / Mastery and Hub-emote clips (background Blender only).

Used by tools/blender/<monster>/presentation_animations.py. Same pipeline as the launch monsters
(tools/blender/mummy/build_animations.py, export_clips.py): 30 fps actions named SS_<Monster>_<Clip>, loops
wrapped with a CYCLES modifier, pose markers as presentation cues, in place, then a per-frame bone sample
(JSON, same schema as SS_<M>_Clips.json) that tools/roblox/build-monster-clips.mjs turns into KeyframeSequences.

Nothing here saves the skin .blend: the caller writes a NEW anim .blend with save_as_mainfile(copy=True).
"""

import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
REPO = os.path.abspath(os.path.join(TOOLS, "..", ".."))
sys.path.insert(0, TOOLS)
import export_spike_luau  # noqa: E402
import spooky_rig  # noqa: E402

M = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))  # Blender world -> Roblox root space basis
FPS = 30


def require_background():
    if not bpy.app.background:
        raise SystemExit("run in background Blender only (blender -b --factory-startup)")


def fcurves(action):
    """Blender 4.4+ layered actions keep curves in channelbags; older ones on action.fcurves."""
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                out.extend(bag.fcurves)
    return out


def coords(obj):
    """Evaluated (deformed) world-space vertex positions of a mesh object, Nx3."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    n = len(me.vertices)
    flat = np.empty(n * 3, dtype=np.float32)
    me.vertices.foreach_get("co", flat)
    ev.to_mesh_clear()
    pts = flat.reshape(n, 3)
    mw = np.array(obj.matrix_world)
    return pts @ mw[:3, :3].T + mw[:3, 3]


def reset_pose(arm):
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()


class Ground:
    """Rest ground height and the per-key snap: the lowest body vertex sits at rest ground + max(0, authored root dz)."""

    def __init__(self, arm, bodies):
        self.arm = arm
        self.bodies = bodies
        reset_pose(arm)
        self.rest_z = self.min_z()

    def min_z(self):
        bpy.context.view_layer.update()
        return float(min(coords(b)[:, 2].min() for b in self.bodies))

    def snap(self, root_dz):
        target = self.rest_z + max(0.0, root_dz)
        dz = target - self.min_z()
        rb = self.arm.pose.bones["HumanoidRootPart"]
        rb.matrix = Matrix.Translation((0, 0, dz)) @ rb.matrix
        bpy.context.view_layer.update()


def build_action(arm, name, spec, apply_key, ground=None, upper=None):
    """spec: loop, keys [(frame, key_name)], markers [(frame, label)], interp {frame: mode}.

    apply_key(arm, key_name) poses the armature; it returns the authored root dz (or None).
    """
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    for frame, key in spec["keys"]:
        dz = apply_key(arm, key)
        if ground is not None:
            ground.snap(dz or 0.0)
        for pb in arm.pose.bones:
            if upper is not None and pb.name not in upper:
                continue
            pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("location", frame=frame)
            pb.keyframe_insert("rotation_quaternion", frame=frame)
    interp = spec.get("interp", {})
    for fc in fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = interp.get(int(kp.co.x), "BEZIER")
            kp.easing = "AUTO"
        if spec["loop"]:
            fc.modifiers.new("CYCLES")
        fc.update()
    for frame, label in spec["markers"]:
        action.pose_markers.new(label).frame = frame
    action.frame_range = (spec["keys"][0][0], spec["keys"][-1][0])
    return action


def sample(arm, rig):
    out = {}
    for pb in arm.pose.bones:
        rest = arm.matrix_world @ pb.bone.matrix_local
        posed = arm.matrix_world @ pb.matrix
        delta = posed.to_3x3() @ rest.to_3x3().inverted()
        q = (M @ delta @ M.transposed()).to_quaternion()
        p = export_spike_luau.to_root(rig, posed.translation)
        out[pb.name] = [p[0], p[1], p[2], q.w, q.x, q.y, q.z]
    return out


def sample_action(arm, rig, action):
    """Per-frame samples over the action range; quaternion signs made continuous (a flip would be a bug)."""
    arm.animation_data.action = action
    start, end = (int(f) for f in action.frame_range)
    frames = []
    prev = {}
    flips = 0
    for f in range(start, end + 1):
        bpy.context.scene.frame_set(f)
        s = sample(arm, rig)
        for name, v in s.items():
            q = v[3:]
            if name in prev and sum(a * b for a, b in zip(q, prev[name])) < 0:
                flips += 1
                v[3:] = [-c for c in q]
            prev[name] = v[3:]
        frames.append({k: [round(c, 4) for c in v] for k, v in s.items()})
    return frames, flips


def export_json(arm, actions, out_path, loops):
    rig = spooky_rig.load_rig()
    data = {"fps": FPS, "bones": [b.name for b in arm.pose.bones], "clips": {}}
    for action in sorted(actions, key=lambda a: a.name):
        frames, flips = sample_action(arm, rig, action)
        data["clips"][action.name] = {
            "loop": bool(loops[action.name]),
            "upperBodyOnly": False,
            "frames": frames,
            "markers": [[m.frame, m.name] for m in action.pose_markers],
        }
        print("CLIP", action.name, len(frames), "frames", "loop" if loops[action.name] else "once", "sign_flips_fixed", flips)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, separators=(",", ":"))
    print("WROTE", out_path, os.path.getsize(out_path), "bytes")
    return data


# ---------------------------------------------------------------------------------------------------- validation


def edge_arrays(obj):
    me = obj.data
    n = len(me.edges)
    e = np.empty(n * 2, dtype=np.int32)
    me.edges.foreach_get("vertices", e)
    return e.reshape(n, 2)


def validate(arm, rig, bodies, ground_rest_z, actions, loops, template_bones, label=""):
    """Prints and returns a dict of per-clip checks. Raises on hard failures (NaN, missing bone, root drift)."""
    results = {}
    bone_names = {b.name for b in arm.pose.bones}
    missing = [b for b in template_bones if b not in bone_names]
    reset_pose(arm)
    rest = [coords(b) for b in bodies]
    edges = [edge_arrays(b) for b in bodies]
    rest_len = [np.linalg.norm(r[e[:, 0]] - r[e[:, 1]], axis=1) for r, e in zip(rest, edges)]
    for action in sorted(actions, key=lambda a: a.name):
        arm.animation_data.action = action
        start, end = (int(f) for f in action.frame_range)
        nan = 0
        worst_norm = 0.0
        drift = 0.0
        min_dz = 1e9
        max_stretch = 0.0
        p99 = 0.0
        flips = 0
        prev = {}
        rb0 = None
        for f in range(start, end + 1):
            bpy.context.scene.frame_set(f)
            s = sample(arm, rig)
            for name, v in s.items():
                if any(not math.isfinite(c) for c in v):
                    nan += 1
                worst_norm = max(worst_norm, abs(math.sqrt(sum(c * c for c in v[3:])) - 1.0))
                if name in prev and sum(a * b for a, b in zip(v[3:], prev[name])) < 0:
                    flips += 1
                prev[name] = v[3:]
            root = arm.pose.bones["HumanoidRootPart"].head.copy()
            if rb0 is None:
                rb0 = root
            drift = max(drift, math.hypot(root.x - rb0.x, root.y - rb0.y))
            zmin = float(min(coords(b)[:, 2].min() for b in bodies))
            min_dz = min(min_dz, zmin - ground_rest_z)
            for b, r, e, rl in zip(bodies, rest, edges, rest_len):
                c = coords(b)
                ln = np.linalg.norm(c[e[:, 0]] - c[e[:, 1]], axis=1)
                ratio = ln / np.maximum(rl, 1e-5)
                sel = rl > 0.02
                if sel.any():
                    max_stretch = max(max_stretch, float(ratio[sel].max()))
                    p99 = max(p99, float(np.percentile(ratio[sel], 99.5)))
        loop_err = 0.0
        if loops[action.name]:
            bpy.context.scene.frame_set(start)
            a = sample(arm, rig)
            bpy.context.scene.frame_set(end)
            b2 = sample(arm, rig)
            loop_err = max(abs(a[k][i] - b2[k][i]) for k in a for i in range(3))
        r = {
            "frames": end - start + 1,
            "seconds": round((end - start) / FPS, 3),
            "loop": bool(loops[action.name]),
            "nan": nan,
            "quat_norm_err": round(worst_norm, 6),
            "quat_sign_flips_raw": flips,
            "root_horizontal_drift": round(drift, 4),
            "lowest_vs_rest_ground": round(min_dz, 4),
            "edge_stretch_p99.5": round(p99, 3),
            "edge_stretch_max": round(max_stretch, 3),
            "loop_seam_err": round(loop_err, 4),
            "missing_bones": missing,
        }
        results[action.name] = r
        print("VALIDATE", label, action.name, json.dumps(r))
        if nan or missing or drift > 0.1:
            r["FAIL"] = True
    return results


# ---------------------------------------------------------------------------------------------------- review renders


def setup_render(width=360, height=460):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = width, height, 100
    sc.render.film_transparent = False
    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    sh = sc.display.shading
    sc.view_settings.view_transform = "Standard"
    textured = any(n.type == "TEX_IMAGE" and n.image for m in bpy.data.materials if m.use_nodes for n in m.node_tree.nodes)
    sh.light, sh.color_type = "STUDIO", ("TEXTURE" if textured else "VERTEX")
    sh.show_cavity, sh.cavity_type = True, "BOTH"
    sh.cavity_ridge_factor, sh.cavity_valley_factor = 0.6, 1.0
    sh.show_specular_highlight = True
    sc.world.color = (0.24, 0.22, 0.3)
    return textured


def set_camera(location, target, lens=45):
    for c in [o for o in bpy.data.objects if o.name.startswith("ReviewCam")]:
        bpy.data.objects.remove(c, do_unlink=True)
    data = bpy.data.cameras.new("ReviewCam")
    data.lens = lens
    cam = bpy.data.objects.new("ReviewCam", data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = Vector(location)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def label(text, size=0.42):
    for o in [o for o in bpy.data.objects if o.name.startswith("LBL_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    cam = bpy.context.scene.camera
    mat = bpy.data.materials.get("M_LblWhite") or bpy.data.materials.new("M_LblWhite")
    mat.diffuse_color = (1, 1, 1, 1)
    cu = bpy.data.curves.new("lbl", "FONT")
    cu.body, cu.size, cu.align_x = text, size, "LEFT"
    ob = bpy.data.objects.new("LBL_0", cu)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    ob.parent = cam
    ob.location = (-2.9, -3.9, -10)


def render_to(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def tile(paths, out, cols):
    imgs = []
    for p in paths:
        img = bpy.data.images.load(p)
        w, h = img.size
        imgs.append(np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4))
        bpy.data.images.remove(img)
    th = max(t.shape[0] for t in imgs)
    tw = max(t.shape[1] for t in imgs)
    rows = (len(imgs) + cols - 1) // cols
    sheet = np.ones((rows * th, cols * tw, 4), dtype=np.float32)
    for i, t in enumerate(imgs):
        r, c = divmod(i, cols)
        y0 = (rows - 1 - r) * th
        sheet[y0 : y0 + t.shape[0], c * tw : c * tw + t.shape[1]] = t
    img = bpy.data.images.new("sheet", cols * tw, rows * th, alpha=True)
    img.pixels = sheet.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return out


def review_sheet(arm, action, frames, out_path, cams, tmp_dir, cols=None, tag=""):
    """Renders key frames of an action from each camera (one row per camera), frame-numbered, tiled into one PNG.

    cams: [(location, target, lens)]."""
    os.makedirs(tmp_dir, exist_ok=True)
    arm.animation_data.action = action
    tiles = []
    for loc, tgt, lens in cams:
        for f in frames:
            bpy.context.scene.frame_set(f)
            set_camera(loc, tgt, lens)
            label(f"{tag}{action.name.split('_', 2)[-1]} f{f}")
            p = os.path.join(tmp_dir, f"{action.name}_{len(tiles):03d}.png")
            render_to(p)
            tiles.append(p)
    tile(tiles, out_path, cols or len(frames))
    for p in tiles:
        try:
            os.remove(p)
        except OSError:
            pass
    print("SHEET", out_path)
    return out_path


# ---------------------------------------------------------------------------------------------------- driver


def run(cfg):
    """One monster end to end. cfg keys:

    monster (str, 'Werewolf'), lower (str), arm (armature object name), bodies [mesh names],
    apply_key(arm, key) -> root dz, clips {name: spec}, emotes {name: spec},
    sheets {clip name: [frames]}, cam (location, target, lens), baseline_blend, baseline_clips [names],
    ground_snap (bool, default True; False for hovering bodies: the authored root dz is used as is).
    Writes: art/blender/monsters/<lower>/anim/SS_<M>_Presentation_Anim.blend (NEW; the opened blend is never saved),
    .../anim/export/SS_<M>_Presentation_Clips.json + SS_<M>_Emote_Clips.json, docs/art/<lower>/anim/<clip>.png,
    docs/art/<lower>/anim/validation.json.
    """
    require_background()
    M_, low = cfg["monster"], cfg["lower"]
    bpy.context.scene.render.fps = FPS
    arm = bpy.data.objects[cfg["arm"]] if cfg.get("arm") else next(o for o in bpy.data.objects if o.type == "ARMATURE")
    bodies = [bpy.data.objects[n] for n in cfg["bodies"]]
    rig = spooky_rig.load_rig()
    ground = Ground(arm, bodies)
    print("REST_GROUND_Z", ground.rest_z)
    out_dir = os.path.join(REPO, "art", "blender", "monsters", low, "anim")
    out_blend = os.path.join(out_dir, cfg.get("blend_name", f"SS_{M_}_Presentation_Anim.blend"))
    out_json = os.path.join(out_dir, "export", cfg.get("pres_json", f"SS_{M_}_Presentation_Clips.json"))
    out_emote = os.path.join(out_dir, "export", cfg.get("emote_json", f"SS_{M_}_Emote_Clips.json"))
    docs = cfg.get("docs_dir") or os.path.join(REPO, "docs", "art", low, "anim")  # pass clips override (Midnight Mail)
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(docs, exist_ok=True)
    loops = {}
    actions = {}
    for group in ("clips", "emotes"):
        for name, spec in cfg.get(group, {}).items():
            actions[name] = cfg.get("builder", build_action)(arm, name, spec, cfg["apply_key"], ground if cfg.get("ground_snap", True) else None,
                                       upper=spec.get("upper"))
            loops[name] = spec["loop"]
            print("CLIP", name, int(actions[name].frame_range[0]), int(actions[name].frame_range[1]), "loop" if spec["loop"] else "once",
                  [(m.frame, m.name) for m in actions[name].pose_markers])
    arm.animation_data.action = None
    reset_pose(arm)
    if os.path.exists(out_blend) and not os.environ.get("SS_OVERWRITE_NEW"):
        # never overwrite an existing blend; this tool's own previous output may be replaced only on request
        raise SystemExit(f"{out_blend} exists; set SS_OVERWRITE_NEW=1 to replace this tool's own earlier output")
    bpy.ops.wm.save_as_mainfile(filepath=out_blend, copy=True)
    print("SAVED", out_blend)
    template = [b.name for b in arm.pose.bones]
    pres = [actions[n] for n in cfg.get("clips", {})]
    emo = [actions[n] for n in cfg.get("emotes", {})]
    if pres:
        export_json(arm, pres, out_json, loops)
    if emo:
        export_json(arm, emo, out_emote, loops)
    results = validate(arm, rig, bodies, ground.rest_z, pres + emo, loops, template, "new")
    # baseline: the monster's own shipped clips, for the ground and stretch comparison
    baseline = {}
    if cfg.get("baseline_blend"):
        with bpy.data.libraries.load(cfg["baseline_blend"], link=False) as (src, dst):
            dst.actions = [a for a in src.actions if a in cfg.get("baseline_clips", [])]
        base_actions = [a for a in dst.actions if a]
        base_loops = {a.name: True for a in base_actions}
        baseline = validate(arm, rig, bodies, ground.rest_z, base_actions, base_loops, template, "baseline")
        for a in base_actions:
            bpy.data.actions.remove(a)
    failed = [n for n, r in results.items() if r.get("FAIL")]
    with open(os.path.join(docs, cfg.get("validation_name", "validation.json")), "w", encoding="utf-8", newline="\n") as fh:
        json.dump({"new": results, "baseline_existing_clips": baseline}, fh, indent=1)
    if failed:
        print("VALIDATION_FAILED", failed)
    if os.environ.get("SS_NO_RENDER"):
        return
    setup_render(cfg.get("tile", (280, 360))[0], cfg.get("tile", (280, 360))[1])
    cams = cfg["cams"]
    tmp = os.path.join(docs, "_tmp")
    for name, frames in cfg["sheets"].items():
        review_sheet(arm, actions[name], frames, os.path.join(docs, name.replace("SS_", "").lower() + ".png"), cams, tmp,
                     cols=len(frames))
    try:
        os.rmdir(tmp)
    except OSError:
        pass
