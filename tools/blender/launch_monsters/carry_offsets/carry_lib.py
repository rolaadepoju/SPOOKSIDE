"""Carry-offset study library (background Blender only, never saves).

The runtime pumpkin centre is HumanoidRootPart + (0, 4.72, 0) = Blender (0, 0, 7.91) (Config.CARRY_OFFSET (0,4.5,0) +
PumpkinVisual.CARRY_LIFT 0.22; the root is 3.19 above the ground). A per-monster downward carry offset d moves it to
(0, 0, 7.91 - d). This module poses a monster's two-hand hold at any centre, measures it and renders it.

Posing: the per-monster pose modules (gargoyle_poses ...) are direction specs: absolute world direction per arm segment,
rotating about the MESH joints. A 2-bone IK (segment lengths from MESH_SEG) turns a hand target on the pumpkin into
those directions; optional telescoping (shoulder shrug and segment extension, as the shipped Gargoyle/Patchwork carry
clips use) is allowed ONLY when the caller's cap is above zero, and always reported.
"""

import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "vampire"))
_argv = sys.argv
sys.argv = [sys.argv[0], "--", "final"]
import review_vampire as rv  # noqa: E402

sys.argv = _argv

RUNTIME = Vector((0.0, 0.0, 7.91))
R = 1.25
PUMPKIN = os.path.join(REPO, "art", "blender", "objective", "SPK_HeroPumpkin_v2.blend")
CAMS = {  # the two gameplay cameras (same as the rig review scripts): front-high, 3/4-back-high
    "front_high": ((0, -48, 30.0), (0, 0, 6.0)),
    "back34_high": ((-38, 42, 28.0), (0, 0, 5.8)),
}
W_PX, H_PX, ORTHO = 520, 620, 15.0
scene = bpy.context.scene


def upd():
    bpy.context.view_layer.update()


# ---- rig access ---------------------------------------------------------------------------------------------------


class Rig:
    def __init__(self, mod):
        self.mod = mod
        self.arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        self.body = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_Body"))
        self.eyes = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_Eyes"))
        names = {g.index: g.name for g in self.body.vertex_groups}
        nv = len(self.body.data.vertices)
        dom = []
        region = np.zeros(nv, bool)
        for v in self.body.data.vertices:
            best = max(v.groups, key=lambda g: g.weight, default=None)
            dom.append(names[best.group] if best else "")
            for g in v.groups:
                n = names[g.group]
                if n.endswith(("UpperArm", "LowerArm", "Hand")) and not n.startswith("X_") and g.weight > 0.15:
                    region[v.index] = True
        dom = np.array(dom)
        self.hand = {s: np.where(dom == s + "Hand")[0] for s in ("Left", "Right")}
        self.armv = {s: np.where((dom == s + "UpperArm") | (dom == s + "LowerArm"))[0] for s in ("Left", "Right")}
        self.head_idx = np.where(dom == "Head")[0]
        isarm = np.zeros(nv, bool)
        for s in ("Left", "Right"):
            isarm[self.hand[s]] = True
            isarm[self.armv[s]] = True
        self.nonarm = np.where(~isarm)[0]
        self.region = region
        e = np.empty(len(self.body.data.edges) * 2, np.int32)
        self.body.data.edges.foreach_get("vertices", e)
        e = e.reshape(-1, 2)
        keep = region[e[:, 0]] & region[e[:, 1]]
        self.edges = e[keep]
        self.arm.data.pose_position = "REST"
        for pb in self.arm.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
        upd()
        self.rest = self.coords(self.body)
        self.rest_eyes = self.coords(self.eyes)
        self.rest_len = np.linalg.norm(self.rest[self.edges[:, 0]] - self.rest[self.edges[:, 1]], axis=1)
        self.edge_ok = self.rest_len > 0.05
        self.arm.data.pose_position = "POSE"
        upd()
        hv = self.rest[self.head_idx]
        self.head_lo, self.head_hi = hv.min(axis=0), hv.max(axis=0)
        ev = self.rest_eyes
        self.eye_lo, self.eye_hi = ev.min(axis=0), ev.max(axis=0)
        self.top = self.rest[:, 2].max()

    def coords(self, obj):
        dg = bpy.context.evaluated_depsgraph_get()
        ev = obj.evaluated_get(dg)
        me = ev.to_mesh()
        a = np.empty(len(me.vertices) * 3, np.float64)
        me.vertices.foreach_get("co", a)
        ev.to_mesh_clear()
        a = a.reshape(-1, 3)
        m = np.array(obj.matrix_world)
        return a @ m[:3, :3].T + m[:3, 3]

    def stretch(self, co):
        ln = np.linalg.norm(co[self.edges[:, 0]] - co[self.edges[:, 1]], axis=1)
        r = ln[self.edge_ok] / self.rest_len[self.edge_ok]
        return float(r.max()), float(np.percentile(r, 99.5))


# ---- generic direction-spec poser ---------------------------------------------------------------------------------


def D(rx=0.0, ry=0.0, rz=0.0):
    return ("d", (rx, ry, rz))


def _rot_about(pb, q, pivot):
    pb.matrix = Matrix.Translation(pivot) @ q.to_matrix().to_4x4() @ Matrix.Translation(-pivot) @ pb.matrix


def apply_spec(mod, arm, spec):
    pose = arm.pose.bones
    for pb in pose:
        pb.matrix_basis = Matrix.Identity(4)
    upd()
    seg = mod.MESH_SEG
    piv = getattr(mod, "PIVOT", None) or getattr(mod, "MESH_PIV", {})
    for bone in mod.ORDER:
        if bone not in spec or bone not in pose:
            continue
        t = spec[bone]
        pb = pose[bone]
        m = pb.matrix @ pb.bone.matrix_local.inverted()
        if isinstance(t, tuple) and t and t[0] == "d":
            q = Euler([math.radians(a) for a in t[1]]).to_quaternion()
            if bone in seg:
                pivot = m @ seg[bone][0]
            elif bone in piv:
                pivot = m @ piv[bone]
            else:
                pivot = pb.head.copy()
            _rot_about(pb, q, pivot)
        else:
            a, b = seg[bone]
            cur = (m.to_3x3() @ (b - a)).normalized()
            q = cur.rotation_difference(Vector(t).normalized())
            _rot_about(pb, q, m @ a)
        sh = spec.get("__shift__", {}).get(bone)
        if sh and any(abs(c) > 1e-9 for c in sh):
            upd()
            pb.matrix = Matrix.Translation(Vector(sh)) @ pb.matrix
        upd()
    if hasattr(mod, "_wing"):
        for side in ("L", "R"):
            key = "__wing_%s__" % side
            if key in spec and "X_Wing_" + side in pose:
                mod._wing(arm, side, spec[key])


def ik(S, Wt, l1, l2, pole):
    d = Wt - S
    dist = max(d.length, 1e-6)
    axis = d / dist
    dc = min(max(dist, abs(l1 - l2) + 1e-3), l1 + l2 - 1e-3)
    a = (l1 * l1 - l2 * l2 + dc * dc) / (2 * dc)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    pp = pole - axis * pole.dot(axis)
    pp = pp.normalized() if pp.length > 1e-6 else Vector((0, 0, -1))
    return S + axis * a + pp * h, S + axis * dc


ARMS = ("LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand")


class ArmFit:
    """Two-hand hold fitted for one pumpkin centre. cap = (shrug, seg1 extension, seg2 extension) in studs (0 = none)."""

    def __init__(self, rig, cap=(0.0, 0.0, 0.0), seed=3):
        self.rig = rig
        self.mod = rig.mod
        self.cap = cap
        self.rng = random.Random(seed)
        base = dict(self.mod.POSES["carry"])
        for k in list(base):
            if k in ARMS or k.startswith("__ik") or k == "__shift__":
                del base[k]
        self.base = base
        tb = base.get("UpperTorso", D(0))
        hb = base.get("Head", D(0))
        self.p0 = (tb[1][0], hb[1][0])
        seg = self.mod.MESH_SEG
        self.L = {s: [(seg[s + n][1] - seg[s + n][0]).length for n in ("UpperArm", "LowerArm", "Hand")] for s in ("Left", "Right")}

    def spec(self, P, g, C):
        """P: {'Left': [...], 'Right': [...]}, g = (torso pitch, head pitch). Returns (spec dict, hand targets)."""
        sp = dict(self.base)
        sp["UpperTorso"] = D(g[0])
        sp["Head"] = D(g[1])
        apply_spec(self.mod, self.rig.arm, sp)
        shifts = {}
        for s, sg in (("Left", 1), ("Right", -1)):
            pb = self.rig.arm.pose.bones[s + "UpperArm"]
            m = pb.matrix @ pb.bone.matrix_local.inverted()
            S0 = m @ self.mod.MESH_SEG[s + "UpperArm"][0]
            az, el, t, haz, hel, phi, py, shrug, e1, e2 = P[s]
            shrug = min(max(shrug, 0.0), self.cap[0])
            e1 = min(max(e1, 0.0), self.cap[1])
            e2 = min(max(e2, 0.0), self.cap[2])
            ra, re_, rh, rhe = map(math.radians, (az, el, haz, hel))
            n = Vector((sg * math.cos(re_) * math.cos(ra), math.cos(re_) * math.sin(ra), math.sin(re_)))
            T = C + (R + t) * n
            h = Vector((sg * math.cos(rhe) * math.cos(rh), math.cos(rhe) * math.sin(rh), math.sin(rhe))).normalized()
            l1, l2, l3 = self.L[s]
            W = T - h * (l3 * 0.5)
            S = S0 + Vector((0, 0, shrug))
            pole = Vector((sg * math.cos(math.radians(phi)), py, -math.sin(math.radians(phi))))
            E, W2 = ik(S, W, l1 + e1, l2 + e2, pole)
            u = (E - S).normalized()
            lo = (W2 - E).normalized()
            sp[s + "UpperArm"], sp[s + "LowerArm"], sp[s + "Hand"] = tuple(u), tuple(lo), tuple(h)
            shifts[s + "UpperArm"] = (0, 0, shrug)
            shifts[s + "LowerArm"] = tuple(u * e1)
            shifts[s + "Hand"] = tuple(lo * e2)
        sp["__shift__"] = shifts
        return sp

    def evaluate(self, P, g, C, full=False):
        sp = self.spec(P, g, C)
        apply_spec(self.mod, self.rig.arm, sp)
        co = self.rig.coords(self.rig.body)
        ey = self.rig.coords(self.rig.eyes) if full else None
        return sp, co, ey

    def cost(self, P, g, C):
        sp, co, _ = self.evaluate(P, g, C)
        rig = self.rig
        c = 0.0
        info = {}
        hl, hh = rig.head_lo, rig.head_hi
        for s in ("Left", "Right"):
            dh = float(np.linalg.norm(co[rig.hand[s]] - np.array(C), axis=1).min() - R)
            info[s] = dh
            c += 80 * (max(0.0, dh - 0.07) ** 2 + 4 * max(0.0, 0.02 - dh) ** 2)
            deep = np.linalg.norm(co[rig.hand[s]] - np.array(C), axis=1) - R
            c += 40 * float(np.clip(-0.10 - deep, 0, None).sum()) * 0.02
            av = co[rig.armv[s]]
            gap = np.linalg.norm(av - np.array(C), axis=1) - R
            c += 30 * float((np.clip(0.0 - gap, 0, None) ** 2).sum()) * 0.5
            allv = np.vstack([av, co[rig.hand[s]]])
            # arm clipping into the head: distance to head vertices
            hv = co[rig.head_idx]
            for chunk in (allv[::3],):
                dm = np.min(np.linalg.norm(chunk[:, None, :] - hv[None, ::4, :], axis=2), axis=1)
                c += 40 * float((np.clip(0.3 - dm, 0, None) ** 2).sum()) * 0.3
            # in front of the face
            fx = rig.eye_hi[0] + 0.5
            front = (np.abs(allv[:, 0]) < fx) & (allv[:, 1] < rig.eye_hi[1] + 0.3) & (allv[:, 2] > rig.eye_lo[2] - 0.4) & (allv[:, 2] < rig.eye_hi[2] + 0.6)
            c += 0.05 * float(front.sum())
            p = P[s]
            c += 1.5 * (min(max(p[7], 0), self.cap[0]) + min(max(p[8], 0), self.cap[1]) + min(max(p[9], 0), self.cap[2]))
            # elbow naturalness: no fully folded arm
            u = Vector(sp[s + "UpperArm"])
            lo = Vector(sp[s + "LowerArm"])
            ang = math.degrees(u.angle(lo))
            c += 0.002 * max(0.0, ang - 110) ** 2
        mx, _ = rig.stretch(co)
        c += 0.5 * max(0.0, mx - 1.3)
        c += 0.01 * ((g[0] - self.p0[0]) ** 2 + (g[1] - self.p0[1]) ** 2) * 0.1
        return c, info, mx

    def fit(self, C, iters=300, restarts=2):
        C = Vector(C)
        best = None
        inits = []
        for k in range(restarts):
            P = {}
            for s in ("Left", "Right"):
                P[s] = [self.rng.uniform(-15, 15), self.rng.uniform(-45, -5), 0.45, 180 + self.rng.uniform(-30, 30), self.rng.uniform(20, 70),
                        self.rng.uniform(20, 70), self.rng.uniform(-0.3, 0.3), 0.0, 0.0, 0.0]
                if self.cap[0] > 0:
                    P[s][7] = self.cap[0] * 0.5
                if self.cap[1] > 0:
                    P[s][8] = self.cap[1] * 0.3
                if self.cap[2] > 0:
                    P[s][9] = self.cap[2] * 0.3
            inits.append((P, [self.p0[0], self.p0[1]]))
        for P, g in inits:
            cur, info, mx = self.cost(P, g, C)
            step = 18.0
            for it in range(iters):
                Q = {s: list(v) for s, v in P.items()}
                g2 = list(g)
                s = self.rng.choice(("Left", "Right", "G"))
                for _ in range(self.rng.randint(1, 3)):
                    if s == "G":
                        j = self.rng.randrange(2)
                        g2[j] = min(14.0, max(-14.0, g2[j] + self.rng.gauss(0, 3)))
                    else:
                        j = self.rng.randrange(10)
                        if j in (2,):
                            Q[s][j] = min(1.2, max(0.15, Q[s][j] + self.rng.gauss(0, 0.1)))
                        elif j == 6:
                            Q[s][j] = min(1.0, max(-1.0, Q[s][j] + self.rng.gauss(0, 0.2)))
                        elif j >= 7:
                            Q[s][j] = min(self.cap[j - 7], max(0.0, Q[s][j] + self.rng.gauss(0, 0.15)))
                        else:
                            Q[s][j] += self.rng.gauss(0, step)
                c2, info2, mx2 = self.cost(Q, g2, C)
                if c2 < cur:
                    cur, P, g, info, mx = c2, Q, g2, info2, mx2
                if it % 100 == 99:
                    step = max(3.0, step * 0.6)
            if best is None or cur < best[0]:
                best = (cur, P, g, info, mx)
        return best


# ---- measurement ----------------------------------------------------------------------------------------------------


def measure(rig, C, co=None):
    co = rig.coords(rig.body) if co is None else co
    c = np.array(C)
    dist = np.linalg.norm(co - c, axis=1) - R
    out = {}
    for s, k in (("Left", "handL"), ("Right", "handR")):
        out[k] = float(dist[rig.hand[s]].min())
    arm_idx = np.concatenate([rig.armv["Left"], rig.armv["Right"]])
    out["arm_gap"] = float(dist[arm_idx].min())
    out["body_gap"] = float(dist[rig.nonarm].min())
    out["head_gap"] = float(dist[rig.head_idx].min())
    out["stretch"], out["stretch995"] = rig.stretch(co)
    out["clip_verts"] = int((dist[rig.nonarm] < 0).sum())
    return out


# ---- pumpkin + rendering ------------------------------------------------------------------------------------------------


class Pumpkin:
    def __init__(self):
        with bpy.data.libraries.load(PUMPKIN, link=False) as (src, dst):
            dst.objects = [n for n in src.objects]
            dst.materials = list(src.materials)
        self.root = bpy.data.objects.new("PREVIEW_PumpkinRoot", None)
        scene.collection.objects.link(self.root)
        self.meshes = []
        for o in dst.objects:
            if o is None or o.type != "MESH":
                continue
            scene.collection.objects.link(o)
            o.name = "PREVIEW_" + o.name
            o.parent = self.root
            self.meshes.append(o)
        upd()
        body = next(o for o in self.meshes if o.name.endswith("Body"))
        xs = np.array([tuple(body.matrix_world @ v.co) for v in body.data.vertices])
        lo, hi = xs.min(axis=0), xs.max(axis=0)
        s = R / (max(hi[0] - lo[0], hi[1] - lo[1]) / 2)
        self.root.scale = (s, s, s)
        self.off = -Vector((lo + hi) / 2) * s
        self.move(Vector((0, 0, 0)))

    def move(self, C):
        self.root.location = Vector(C) + self.off
        upd()

    def show(self, on):
        for o in self.meshes:
            o.hide_render = o.hide_viewport = not on


def _set_cam(view):
    loc, tgt = CAMS[view]
    rv.camera(loc, tgt, ortho=ORTHO)


def _load(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    return a


def mask_render(path, view, objs_colors):
    """Flat unlit render with per-object colours at the gameplay camera, no anti-aliasing; returns RGB array."""
    _set_cam(view)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = W_PX, H_PX, 100
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.world.color = (0, 0, 0)
    scene.display.render_aa = "OFF"
    sh = scene.display.shading
    sh.light = "FLAT"
    sh.color_type = "OBJECT"
    sh.show_cavity = False
    sh.show_specular_highlight = False
    vis = {o.name for o, _ in objs_colors}
    allm = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith("LBL_")]
    for o in allm:
        o.hide_render = o.name not in vis
    for o, col in objs_colors:
        o.color = col
    rv.render(path)
    scene.display.render_aa = "FXAA"
    return _load(path)[:, :, :3]


def count(img, which):
    r, g, b = img[:, :, 0], img[:, :, 1], img[:, :, 2]
    if which == "red":
        return int(((r > 0.6) & (g < 0.25) & (b < 0.25)).sum())
    return int(((g > 0.6) & (r < 0.25) & (b < 0.25)).sum())


def visibility(rig, pump, tmp):
    """Pumpkin silhouette visible % and face (eyes) obstruction % from both gameplay cameras."""
    res = {}
    body, eyes = rig.body, rig.eyes
    gray = (0.25, 0.25, 0.25, 1)
    for view in CAMS:
        p = lambda n: os.path.join(tmp, f"_m_{view}_{n}.png")  # noqa: E731
        a = count(mask_render(p("pump"), view, [(o, (1, 0, 0, 1)) for o in pump.meshes]), "red")
        b = count(mask_render(p("full"), view, [(o, (1, 0, 0, 1)) for o in pump.meshes] + [(body, gray), (eyes, (0, 1, 0, 1))]), "red")
        e_alone = count(mask_render(p("eyes"), view, [(eyes, (0, 1, 0, 1))]), "green")
        e_nopump = count(mask_render(p("nop"), view, [(body, gray), (eyes, (0, 1, 0, 1))]), "green")
        e_full = count(mask_render(p("efull"), view, [(body, gray), (eyes, (0, 1, 0, 1))] + [(o, (1, 0, 0, 1)) for o in pump.meshes]), "green")
        res[view] = {
            "pump_vis": 100.0 * b / max(a, 1),
            "face_by_pumpkin": (100.0 * (1 - e_full / e_nopump)) if e_nopump >= 25 else None,
            "eyes_px": e_alone,
            "eyes_vs_alone": 100.0 * e_nopump / max(e_alone, 1),
        }
        for n in ("pump", "full", "eyes", "nop", "efull"):
            try:
                os.remove(p(n))
            except OSError:
                pass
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
    _set_cam(view)
    cam = scene.camera
    white = rv.flat_mat("M_LblWhite", "#FFFFFF")
    for i, text in enumerate(lines):
        cu = bpy.data.curves.new("lbl", "FONT")
        cu.body = text
        cu.size = 0.46
        cu.align_x = "LEFT"
        ob = bpy.data.objects.new("LBL_%d" % i, cu)
        scene.collection.objects.link(ob)
        ob.data.materials.append(white)
        ob.parent = cam
        ob.location = (-ORTHO * W_PX / H_PX / 2 + 0.25, -ORTHO / 2 + 0.3 + 0.62 * (len(lines) - 1 - i), -6)
    rv.render(path)
    clear_labels()
