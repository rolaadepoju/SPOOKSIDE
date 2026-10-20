"""Premium (149 Robux) skin builder library (background Blender only).

A premium skin = the Coin-finish method (texture-space Oklab repaint of the default Color 1024 / Roughness 512, same mesh,
UVs, rig, weights, sockets as the default) PLUS one skinned accessory mesh (SS_<M>_Premium_Accessory) weighted to at most
two bones with its own 256 colour / 128 roughness band atlas (third material).

  blender -b --factory-startup art/blender/monsters/<m>/default/SS_<M>_Default.blend \
      --python tools/blender/skins/premium/build_premium.py -- <Monster>

The default blend is never saved; the result is a NEW blend. Per-monster designs live in premium/specs/<m>.py.
"""

import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import finish_core as fc  # noqa: E402
import finish_details as det  # noqa: E402
import finish_lib as fl  # noqa: E402

REPO = fc.REPO


# ---- geometry builder ---------------------------------------------------------------------------------------------


def basis_from(normal, up_hint=(0, 0, 1)):
    n = Vector(normal).normalized()
    up = Vector(up_hint)
    if abs(n.dot(up)) > 0.95:
        up = Vector((1, 0, 0))
    x = up.cross(n).normalized()
    z = n.cross(x).normalized()
    return x, n, z  # right, outward normal, up


class Acc:
    """Collects accessory geometry; every face carries a band (material swatch) index."""

    def __init__(self):
        self.bm = bmesh.new()
        self.band = {}

    def _tag(self, faces, band):
        for f in faces:
            self.band[f] = band

    def tube(self, path, radius, sides, band, closed=False, caps=False, radii=None):
        """Tube of `sides` around the polyline `path` (radii: optional per-point radius)."""
        bm = self.bm
        n = len(path)
        rings = []
        for i, c in enumerate(path):
            c = Vector(c)
            if closed:
                t = (Vector(path[(i + 1) % n]) - Vector(path[(i - 1) % n])).normalized()
            else:
                t = (Vector(path[min(i + 1, n - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
            ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            u = t.cross(ref).normalized()
            v = t.cross(u).normalized()
            r = radii[i] if radii else radius
            rings.append([bm.verts.new(c + (u * math.cos(2 * math.pi * s / sides + math.pi / sides) + v * math.sin(2 * math.pi * s / sides + math.pi / sides)) * r) for s in range(sides)])
        faces = []
        for i in range(n if closed else n - 1):
            a, b = rings[i], rings[(i + 1) % n]
            for s in range(sides):
                faces.append(bm.faces.new((a[s], a[(s + 1) % sides], b[(s + 1) % sides], b[s])))
        if caps and not closed:
            faces.append(bm.faces.new(rings[0][::-1]))
            faces.append(bm.faces.new(rings[-1]))
        self._tag(faces, band)
        return faces

    def frustum(self, a, b, r1, r2, sides, band, caps=True, squash=(1.0, 1.0)):
        a, b = Vector(a), Vector(b)
        axis = (b - a).normalized()
        ref = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))
        u = axis.cross(ref).normalized()
        v = axis.cross(u).normalized()
        ra, rb = [], []
        for s in range(sides):
            ang = 2 * math.pi * s / sides + math.pi / sides
            d = u * (math.cos(ang) * squash[0]) + v * (math.sin(ang) * squash[1])
            ra.append(self.bm.verts.new(a + d * r1))
            rb.append(self.bm.verts.new(b + d * r2))
        faces = [self.bm.faces.new((ra[s], ra[(s + 1) % sides], rb[(s + 1) % sides], rb[s])) for s in range(sides)]
        if caps:
            faces.append(self.bm.faces.new(ra[::-1]))
            faces.append(self.bm.faces.new(rb))
        self._tag(faces, band)
        return faces

    def sphere(self, c, radii, band, u=8, v=5, basis=None):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=u, v_segments=v, radius=1.0)
        m = Matrix.Translation(Vector(c))
        if basis is not None:
            bx, by, bz = basis
            m = m @ Matrix(((bx.x, by.x, bz.x, 0), (bx.y, by.y, bz.y, 0), (bx.z, by.z, bz.z, 0), (0, 0, 0, 1)))
        m = m @ Matrix.Diagonal((radii[0], radii[1], radii[2], 1.0))
        bmesh.ops.transform(self.bm, matrix=m, verts=res["verts"])
        faces = list({f for vv in res["verts"] for f in vv.link_faces})
        self._tag(faces, band)
        return faces

    def box(self, c, size, band, basis=None, taper=1.0):
        """Box (x right, y normal, z up of `basis`); taper scales the +x end of the top face pair is not used: taper
        scales the top (z+) face in x and y."""
        bx, by, bz = basis if basis else (Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)))
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        vs = []
        for sz in (-1, 1):
            for sy in (-1, 1):
                for sx in (-1, 1):
                    k = taper if sz > 0 else 1.0
                    vs.append(self.bm.verts.new(Vector(c) + bx * (sx * hx * k) + by * (sy * hy * k) + bz * (sz * hz)))
        idx = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        faces = [self.bm.faces.new([vs[i] for i in q]) for q in idx]
        self._tag(faces, band)
        return faces

    def ring_prism(self, c, right, up, normal, r_out, r_in, depth, n, band, open_inner=True):
        """Annular prism (a flat ring with thickness): outer wall, front and back annulus, optional inner wall."""
        right, up, normal = Vector(right).normalized(), Vector(up).normalized(), Vector(normal).normalized()
        c = Vector(c)

        def ring(r, z):
            return [self.bm.verts.new(c + normal * z + (right * math.cos(2 * math.pi * k / n) + up * math.sin(2 * math.pi * k / n)) * r) for k in range(n)]

        fo, fi, bo, bi = ring(r_out, depth / 2), ring(r_in, depth / 2), ring(r_out, -depth / 2), ring(r_in, -depth / 2)
        faces = []
        for k in range(n):
            j = (k + 1) % n
            faces.append(self.bm.faces.new((fo[k], fo[j], fi[j], fi[k])))  # front annulus
            faces.append(self.bm.faces.new((bo[j], bo[k], bi[k], bi[j])))  # back annulus
            faces.append(self.bm.faces.new((bo[k], bo[j], fo[j], fo[k])))  # outer wall
            if not open_inner:
                faces.append(self.bm.faces.new((fi[k], fi[j], bi[j], bi[k])))
            else:
                faces.append(self.bm.faces.new((fi[k], fi[j], bi[j], bi[k])))
        self._tag(faces, band)
        return faces

    def ring_front(self, c, right, up, normal, r_out, r_in, depth, n, band):
        """Budget ring: front annulus plus outer wall only (no back face, no inner wall): 4 tris per segment."""
        right, up, normal = Vector(right).normalized(), Vector(up).normalized(), Vector(normal).normalized()
        c = Vector(c)

        def ring(r, z):
            return [self.bm.verts.new(c + normal * z + (right * math.cos(2 * math.pi * k / n) + up * math.sin(2 * math.pi * k / n)) * r) for k in range(n)]

        fo, fi, bo = ring(r_out, depth / 2), ring(r_in, depth / 2), ring(r_out, -depth / 2)
        faces = []
        for k in range(n):
            j = (k + 1) % n
            faces.append(self.bm.faces.new((fo[k], fo[j], fi[j], fi[k])))
            faces.append(self.bm.faces.new((bo[k], bo[j], fo[j], fo[k])))
        self._tag(faces, band)
        return faces

    def disc(self, c, right, up, normal, r, n, band, depth=0.0):
        right, up, normal = Vector(right).normalized(), Vector(up).normalized(), Vector(normal).normalized()
        pts = [self.bm.verts.new(Vector(c) + (right * math.cos(2 * math.pi * k / n) + up * math.sin(2 * math.pi * k / n)) * r) for k in range(n)]
        faces = [self.bm.faces.new(pts)]
        if depth > 0:
            back = [self.bm.verts.new(p.co - normal * depth) for p in pts]
            faces.append(self.bm.faces.new(back[::-1]))
            for k in range(n):
                j = (k + 1) % n
                faces.append(self.bm.faces.new((back[k], back[j], pts[j], pts[k])))
        self._tag(faces, band)
        return faces

    def quad_strip(self, left_pts, right_pts, band, thickness_dir=None, thickness=0.0):
        """A ribbon between two polylines (e.g. a strap). With thickness_dir a back surface and an edge wall are added."""
        faces = []
        L = [self.bm.verts.new(Vector(p)) for p in left_pts]
        R = [self.bm.verts.new(Vector(p)) for p in right_pts]
        for i in range(len(L) - 1):
            faces.append(self.bm.faces.new((L[i], R[i], R[i + 1], L[i + 1])))
        if thickness_dir is not None and thickness > 0:
            td = Vector(thickness_dir).normalized() * thickness
            L2 = [self.bm.verts.new(v.co + td) for v in L]
            R2 = [self.bm.verts.new(v.co + td) for v in R]
            for i in range(len(L) - 1):
                faces.append(self.bm.faces.new((R2[i], L2[i], L2[i + 1], R2[i + 1])))
                faces.append(self.bm.faces.new((L[i], L[i + 1], L2[i + 1], L2[i])))
                faces.append(self.bm.faces.new((R[i + 1], R[i], R2[i], R2[i + 1])))
            faces.append(self.bm.faces.new((L[0], L2[0], R2[0], R[0])))
            faces.append(self.bm.faces.new((L[-1], R[-1], R2[-1], L2[-1])))
        self._tag(faces, band)
        return faces

    def poly_prism(self, pts, normal, depth, band):
        """Extrude the polygon `pts` (counter-clockwise seen from +normal) back by depth."""
        normal = Vector(normal).normalized()
        top = [self.bm.verts.new(Vector(p)) for p in pts]
        bot = [self.bm.verts.new(Vector(p) - normal * depth) for p in pts]
        faces = [self.bm.faces.new(top), self.bm.faces.new(bot[::-1])]
        n = len(pts)
        for k in range(n):
            j = (k + 1) % n
            faces.append(self.bm.faces.new((bot[k], bot[j], top[j], top[k])))
        self._tag(faces, band)
        return faces


def catmull(points, per=4):
    p = [Vector(c) for c in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(len(points) - 1):
        a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
        for k in range(per):
            t = k / per
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    out.append(p[-2].copy())
    return out


class Surface:
    """Ray casts against the REST-pose body so accessories can sit on (and just outside) the real surface."""

    def __init__(self, body):
        for o in bpy.data.objects:
            if o.type == "ARMATURE":
                o.data.pose_position = "REST"
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        ev = body.evaluated_get(dg)
        me = ev.to_mesh()
        verts = [body.matrix_world @ v.co for v in me.vertices]
        polys = [tuple(p.vertices) for p in me.polygons]
        self.tree = BVHTree.FromPolygons(verts, polys)
        ev.to_mesh_clear()

    def hit(self, origin, direction):
        loc, nrm, idx, dist = self.tree.ray_cast(Vector(origin), Vector(direction).normalized(), 50.0)
        return (loc, nrm) if loc is not None else (None, None)

    def surf(self, p, direction, lift=0.0, back=6.0):
        """Point on the body surface along `direction` starting from p - direction*back, lifted along the normal."""
        d = Vector(direction).normalized()
        loc, nrm = self.hit(Vector(p) - d * back, d)
        if loc is None:
            raise RuntimeError(f"no surface hit at {tuple(p)} along {tuple(d)}")
        return loc + nrm * lift, nrm


# ---- atlas, skinning, material ------------------------------------------------------------------------------------


def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)])


ORIENT = None  # optional spec hook orient(acc): flip open-shell faces that recalc_face_normals pointed inward
ATLAS_PAINT = None  # optional spec hook paint(color, rough): bands then use only the left half (u < 0.5)


def make_atlas(name, bands, out_dir):
    """bands = [(label, lo_hex, hi_hex, roughness)] -> 256 colour and 128 roughness PNGs (band i = u in [i/N,(i+1)/N))."""
    n = len(bands)
    size = 256
    color = np.zeros((size, size, 3))
    rough = np.zeros((size // 2, size // 2, 3))
    for i, (_, lo, hi, r) in enumerate(bands):
        half = 2 if ATLAS_PAINT else 1
        x0, x1 = i * size // n // half, (i + 1) * size // n // half
        t = np.linspace(0, 1, size)[:, None, None]
        color[:, x0:x1] = hex_rgb(lo)[None, None, :] + (hex_rgb(hi) - hex_rgb(lo))[None, None, :] * t
        rx0, rx1 = i * (size // 2) // n // half, (i + 1) * (size // 2) // n // half
        rough[:, rx0:rx1] = r
    if ATLAS_PAINT:
        ATLAS_PAINT(color, rough)
    os.makedirs(out_dir, exist_ok=True)
    paths = {}
    imgs = {}
    for nm, arr, sz, linear in (("Color", color, size, False), ("Roughness", rough, size // 2, True)):
        img = bpy.data.images.new(f"{name}_{nm}", sz, sz, alpha=False)
        if linear:
            img.colorspace_settings.name = "Non-Color"
        rgba = np.concatenate([arr[::-1], np.ones((sz, sz, 1))], axis=2)
        # image rows are bottom-first: row 0 of `arr` (gradient t=0, the dark end) must sit at v=0, so no flip is wanted
        rgba = np.concatenate([arr, np.ones((sz, sz, 1))], axis=2)
        img.pixels = rgba.astype(np.float32).ravel()
        p = os.path.join(out_dir, f"{name}_{nm}.png")
        img.filepath_raw = p
        img.file_format = "PNG"
        img.save()
        img.filepath = p
        img.source = "FILE"
        img.reload()
        if linear:
            img.colorspace_settings.name = "Non-Color"
        imgs[nm] = img
        paths[nm] = p
    return imgs, paths


def finish_accessory(acc, monster, rig, bones, wfun, bands, tex_dir, acc_name=None, mat_name=None):
    """Bake the Acc into a mesh object skinned to `bones` (2 names) with weights wfun(co) -> weight of bones[0]."""
    bm = acc.bm
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if ORIENT:
        ORIENT(acc)
    zs = [v.co.z for v in bm.verts]
    zmin, zmax = min(zs), max(zs)
    uvl = bm.loops.layers.uv.new("UVMap")
    nb = len(bands)
    for f in bm.faces:
        f.smooth = True
        b = acc.band[f]
        for loop in f.loops:
            z = (loop.vert.co.z - zmin) / max(zmax - zmin, 1e-6)
            if f in getattr(acc, "uvfn", {}):
                loop[uvl].uv = acc.uvfn[f](loop.vert.co)
            else:
                loop[uvl].uv = ((b + 0.5) / nb / (2 if ATLAS_PAINT else 1), 0.1 + 0.8 * z)
    name = acc_name or f"SS_{monster}_Premium_Accessory"
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = rig
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    g0, g1 = obj.vertex_groups.new(name=bones[0]), obj.vertex_groups.new(name=bones[1])
    for v in me.vertices:
        w = float(min(1.0, max(0.0, wfun(v.co))))
        if w > 0.001:
            g0.add([v.index], w, "REPLACE")
        if w < 0.999:
            g1.add([v.index], 1.0 - w, "REPLACE")
    imgs, paths = make_atlas(name, bands, tex_dir)
    mat = bpy.data.materials.new(mat_name or f"M_{monster}_Premium_Accessory")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t1, t2 = nt.nodes.new("ShaderNodeTexImage"), nt.nodes.new("ShaderNodeTexImage")
    t1.image, t2.image = imgs["Color"], imgs["Roughness"]
    nt.links.new(t1.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t2.outputs["Color"], bsdf.inputs["Roughness"])
    me.materials.append(mat)
    me.calc_loop_triangles()
    return obj, len(me.loop_triangles), paths


# ---- main build ---------------------------------------------------------------------------------------------------


def build(monster, spec):
    fc.need_background()
    key = monster.lower()
    src = os.path.basename(bpy.data.filepath)
    if src != f"SS_{monster}_Default.blend":
        raise SystemExit(f"open art/blender/monsters/{key}/default/SS_{monster}_Default.blend (read only) as the base")
    body = fc.body_object(monster)
    rig = bpy.data.objects[f"SS_{monster}_Default_Rig"]
    mat = body.data.materials[0]
    nodes = {n.image.name: n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image}
    color_node = next(n for k, n in nodes.items() if "Color" in k)
    rough_node = next(n for k, n in nodes.items() if "Roughness" in k)
    color_path = bpy.path.abspath(color_node.image.filepath)
    rough_path = bpy.path.abspath(rough_node.image.filepath)
    before = fc.mesh_hash(body)
    print("MESH HASH default", before)

    # 1. the accessory (built against the untouched rest-pose body)
    surf = Surface(body)
    acc = Acc()
    global ATLAS_PAINT, ORIENT
    ATLAS_PAINT = spec.get("paint")
    ORIENT = spec.get("orient")
    # Pass skins (Midnight Mail) reuse this builder with their own names; premium defaults are unchanged.
    stem = spec.get("stem", f"SS_{monster}_Skin_Premium")
    tex_dir = os.path.join(REPO, "art", "textures", key, "skins", spec.get("tex_sub", "premium"))
    tris = 0
    if spec.get("build"):  # a repaint-only skin (no accessory mesh) leaves "build" out
        spec["build"](acc, surf, rig)
        accobj, tris, acc_paths = finish_accessory(
            acc, monster, rig, spec["bones"], spec["weight"], spec["bands"], tex_dir,
            acc_name=spec.get("acc_name"), mat_name=spec.get("acc_mat"),
        )
    print("ACCESSORY triangles", tris, "bones", spec.get("bones"))

    # 2. the repaint
    tex = fc.read_png_raw(color_path)
    rough_tex = fc.read_png_raw(rough_path)
    size = tex.shape[0]
    maps = fc.bake_geometry_maps(body, size)
    sel = maps["pos"].reshape(-1, 3).any(axis=1)
    flat = tex.reshape(-1, 4)
    rgb_old = fl.srgb_to_lin(flat[sel, :3])
    rgb = fl.translate(rgb_old, spec["anchors"], spec.get("sigma", 0.075))
    pos = maps["pos"].reshape(-1, 3)[sel].astype(np.float64)
    W = maps["bbmin"] + pos * maps["bbsize"]
    ctx = det.Ctx(
        W=W,
        Q=pos * maps["bbsize"],
        H=pos[:, 2],
        nrm=maps["nrm"].reshape(-1, 3)[sel].astype(np.float64),
        old=rgb_old,
        lum=(rgb_old * np.array([0.2126, 0.7152, 0.0722])).sum(1),
        bbsize=maps["bbsize"],
        px=float(size) / 1024.0,
        fin=spec,
        lab=fl.to_oklab(rgb_old),
    )
    rough_delta = np.zeros(len(rgb))
    rgb, rough_delta = spec["details"](ctx, rgb, rough_delta)
    out = flat.copy()
    out[sel, :3] = fl.lin_to_srgb(rgb)
    out[..., 3] = 1.0
    color = out.reshape(tex.shape)
    delta_full = np.zeros(sel.size)
    delta_full[sel] = rough_delta
    delta_full = delta_full.reshape(size, size)
    rs = rough_tex.shape[0]
    f = size // rs
    delta_small = delta_full.reshape(rs, f, rs, f).mean(axis=(1, 3))
    rough = rough_tex.copy()
    rough[..., :3] = np.clip(rough[..., :3] + delta_small[..., None], 0.05, 1.0)
    rough[..., 3] = 1.0
    os.makedirs(tex_dir, exist_ok=True)
    cpath = os.path.join(tex_dir, f"{stem}_Color.png")
    rpath = os.path.join(tex_dir, f"{stem}_Roughness.png")
    fc.write_png_raw(cpath, color)
    fc.write_png_raw(rpath, rough)
    for node, path, nm in ((color_node, cpath, "Color"), (rough_node, rpath, "Roughness")):
        old = node.image
        new = bpy.data.images.load(path)
        new.name = f"{stem}_{nm}"
        new.colorspace_settings.name = old.colorspace_settings.name
        new.alpha_mode = old.alpha_mode
        node.image = new
        bpy.data.images.remove(old)
    mat.name = spec.get("body_mat", f"M_{monster}_Premium_Body")
    if spec.get("post"):
        spec["post"]()

    skin_dir = os.path.join(REPO, "art", "blender", "monsters", key, "skins")
    os.makedirs(skin_dir, exist_ok=True)
    out_blend = os.path.join(skin_dir, f"{stem}.blend")
    assert os.path.abspath(out_blend) != os.path.abspath(bpy.data.filepath)
    bpy.ops.wm.save_as_mainfile(filepath=out_blend, relative_remap=True)
    after = fc.mesh_hash(fc.body_object(monster))
    print("MESH HASH premium", after)

    doc = os.path.join(REPO, "docs", "art", key, "skins")
    os.makedirs(doc, exist_ok=True)
    rep = dict(
        monster=monster,
        skin=spec["display"],
        accessory=spec["accessory"],
        accessory_triangles=tris,
        accessory_bones=list(spec.get("bones", [])),
        mesh_hash_default=before[0],
        mesh_hash_skin=after[0],
        mesh_unchanged=before == after,
        default_color=os.path.relpath(color_path, REPO).replace("\\", "/"),
        default_roughness=os.path.relpath(rough_path, REPO).replace("\\", "/"),
        closeup_angle=spec.get("closeup_angle", 20),
        closeup_dist=spec.get("closeup_dist", 3.2),
        anchors=spec["anchors"],
        bands=[[b[0], b[1], b[2], b[3]] for b in spec.get("bands", [])],
    )
    with open(os.path.join(doc, spec.get("report", "premium_report.json")), "w") as fh:
        json.dump(rep, fh, indent=2)
    print("PREMIUM", monster, spec["display"], "->", out_blend, "mesh unchanged:", before == after)
