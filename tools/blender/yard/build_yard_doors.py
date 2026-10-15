"""The Yard's hero doors: the four Monster Hall doors and the graduation gate. Background Blender
only:

  blender -b --factory-startup --python tools/blender/yard/build_yard_doors.py

Each monster's door is its own silhouette, never the same door with a different icon:
  WEREWOLF  a heavy, hunched stone arch with gripping claw hooks and claw-raked planks
  WITCH     a crooked hat-shaped canopy with a brim, hanging charms and a plum leaf
  GHOST     a soft, stretched taffy arch that sags and drips at the feet, a pale rounded leaf
  SKELETON  a frame of stacked segments in a rattle rhythm, a slatted leaf, a round keystone with
            two candle eyes (no gore)
  GRADGATE  the town gate at the Yard's far edge: crooked stone posts, a Curl iron arch and two
            iron leaves

They reuse the Crooked Suburb kit atlas (tools/blender/environment/crooked_suburb/build_kit.py
swatches; the same uploaded colour and roughness maps), so only the meshes are new. Every door is
two meshes: <Name>_Frame (origin on the ground at the doorway centre) and <Name>_Leaf (origin on
its hinge). The gate has <Name>_LeafL and <Name>_LeafR. Units: studs, Z up, front = -Y.

Writes:
  art/blender/yard/YARD_Doors.blend                        (source, LFS)
  art/export/yard/YARD_*.fbx                               (gitignored, regenerated)
  docs/art/reference/MonsterDoors_DesignSheet.png          (front lineup, silhouettes)
  docs/art/review/yard/YARD_Doors_*.png                    (review renders)
  assets/yard/doors.json                                   (validation + import manifest)
"""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender"))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "environment", "crooked_suburb"))
import build_kit as K  # noqa: E402

BLEND = os.path.join(REPO, "art", "blender", "yard", "YARD_Doors.blend")
EXPORT_DIR = os.path.join(REPO, "art", "export", "yard")
REVIEW_DIR = os.path.join(REPO, "docs", "art", "review", "yard")
REFERENCE_DIR = os.path.join(REPO, "docs", "art", "reference")
MANIFEST = os.path.join(REPO, "assets", "yard", "doors.json")
KIT_TEX = os.path.join(REPO, "art", "textures", "environment", "crooked_suburb")

LEAF_W, LEAF_H = 4.6, 7.0  # every monster door's opening (a tall monster reads through it)


def kit_material():
    imgs = []
    for name in ("CS_Kit_Color", "CS_Kit_Roughness", "CS_Kit_Emissive"):
        path = os.path.join(KIT_TEX, name + ".png")
        img = bpy.data.images.load(path)
        if name != "CS_Kit_Color":
            img.colorspace_settings.name = "Non-Color" if name == "CS_Kit_Roughness" else "sRGB"
        imgs.append(img)
    return K.kit_material(*imgs)


def arch_points(w, h, rise, n=14, sag=0.0):
    """Points of an arch from (-w/2, h) over a crown at h + rise back to (w/2, h)."""
    pts = []
    for i in range(n + 1):
        t = i / n
        x = -w / 2 + w * t
        z = h + rise * math.sin(math.pi * t) - sag * math.sin(math.pi * t) ** 6
        pts.append(Vector((x, 0, z)))
    return pts


def plank_leaf(a, w, h, swatch, top="arch", rise=1.2, planks=4, gaps=0.06, rake=False, slats=False):
    """A door leaf whose hinge is at x = 0 (it spans x 0..w), its face at y = 0, bottom at z = 0."""
    pw = (w - gaps * (planks - 1)) / planks
    for i in range(planks):
        x0 = i * (pw + gaps)
        cx = x0 + pw / 2
        t = (cx / w) * 2 - 1  # -1 .. 1 across the leaf
        ph = h + (rise * math.sqrt(max(0.0, 1 - t * t)) if top == "arch" else 0.0)
        a.add(K.box(pw, 0.28, ph, bevel=0.04), swatch, (cx, 0, ph / 2))
    if slats:
        for z in (1.2, 2.4, 3.6, 4.8, 6.0):
            a.add(K.box(w + 0.2, 0.34, 0.32, bevel=0.06), "bone_stone", (w / 2, -0.05, z))
    else:
        for z in (1.4, h - 1.4):
            a.add(K.box(w * 0.92, 0.34, 0.22, bevel=0.03), "charcoal_iron", (w / 2, -0.04, z))
    if rake:
        # Three claw rakes gouged across the planks (dark slashes, slightly raised edges).
        for k in range(3):
            pts = [Vector((w * 0.28 + 0.42 * k + 0.9 * s, -0.17, h * 0.72 - 1.9 * s)) for s in (0, 0.5, 1)]
            a.add(K.tube(pts, [0.07, 0.09, 0.05], 5), "dark_wood")
    a.add(K.sphere(0.2, 8, 6), "old_gold", (w * 0.82, -0.3, h * 0.48))


def window(a, x, z, y_face, r=0.7):
    a.add(K.cyl(r + 0.18, r + 0.18, 0.3, 16), "aged_cream", (x, y_face - 0.05, z), (90, 0, 0))
    a.add(K.cyl(r, r, 0.12, 16), "candle_glow", (x, y_face - 0.2, z), (90, 0, 0))


# ------------------------------------------------------------------------------------------------
# The four monster doors and the graduation gate
# ------------------------------------------------------------------------------------------------


def door_werewolf():
    frame, leaf = K.Asset("YARD_Door_Werewolf_Frame"), K.Asset("YARD_Door_Werewolf_Leaf")
    w, h = LEAF_W, LEAF_H
    # Hunched posts: heavy, leaning in toward the shoulders like a crouched back.
    for side in (-1, 1):
        post = K.deform(K.box(1.9, 1.6, h + 0.6, bevel=0.18), taper=(0.8, 0.9), lean=(-0.45 * side, 0))
        frame.add(post, "moss_stone", (side * (w / 2 + 0.95), 0.1, (h + 0.6) / 2))
        # A claw hook gripping the shoulder of the arch.
        claw = [Vector((side * (w / 2 + 1.3), -0.3, h + 1.0)), Vector((side * (w / 2 + 1.6), -0.6, h + 2.0)),
                Vector((side * (w / 2 + 1.0), -0.9, h + 2.6)), Vector((side * (w / 2 + 0.5), -0.9, h + 2.3))]
        frame.add(K.tube(claw, [0.34, 0.26, 0.16, 0.06], 7), "bone_stone")
    # The hunched lintel: a thick, bulging hood over the opening.
    hood = K.deform(K.box(w + 4.2, 2.0, 1.8, bevel=0.3), taper=(0.78, 1.0), sag=-0.6)
    frame.add(hood, "moss_stone", (0, 0.1, h + 1.25))
    arch = arch_points(w + 0.6, h, 1.2, 14, sag=0.25)
    frame.add(K.tube(arch, 0.28, 8), "dark_wood", (0, -0.55, 0))
    frame.add(K.box(w + 1.0, 1.2, 0.35, bevel=0.06), "moss_stone", (0, 0.1, 0.17))  # threshold
    window(frame, 0, h + 1.35, -0.85, 0.55)
    # Fur-tuft shingles on the hood (soft overlapping blobs).
    for i in range(5):
        frame.add(K.blob(0.75, 1, (1.4, 0.8, 0.55), 0.15, seed=i), "plum_bark", (-2.6 + 1.3 * i, 0.3, h + 2.2 + 0.25 * math.sin(i)))
    plank_leaf(leaf, w, h, "dark_wood", rise=0.9, planks=4, rake=True)
    return frame, leaf


def door_witch():
    frame, leaf = K.Asset("YARD_Door_Witch_Frame"), K.Asset("YARD_Door_Witch_Leaf")
    w, h = LEAF_W, LEAF_H
    for side in (-1, 1):
        frame.add(K.deform(K.box(1.0, 1.0, h + 0.5, bevel=0.08), lean=(0.15 * side, 0)), "plum_siding", (side * (w / 2 + 0.5), 0, (h + 0.5) / 2))
    # The hat: a wide crooked brim, then a tall cone that leans and kinks.
    brim = K.deform(K.cyl(4.2, 4.2, 0.35, 20), taper=(1.0, 0.75))
    frame.add(brim, "ink_shingle", (0, -0.4, h + 0.9), (6, 0, 0))
    cone = K.deform(K.cyl(2.9, 0.18, 6.5, 14), lean=(1.4, 0.4), twist=25)
    frame.add(cone, "ink_shingle", (0, 0.2, h + 1.0 + 3.25))  # cyl is centred on its location
    frame.add(K.deform(K.cyl(2.95, 2.75, 0.7, 14), lean=(0.1, 0)), "door_plum", (0, 0.2, h + 1.4))  # hat band
    frame.add(K.box(0.9, 0.2, 0.7, bevel=0.05), "old_gold", (0, -2.55, h + 1.45))  # buckle
    # Charms hanging from the brim: little curls and a candle bauble on threads.
    for i, x in enumerate((-3.3, -1.6, 1.8, 3.4)):
        drop = 1.2 + 0.5 * (i % 2)
        frame.add(K.cyl(0.03, 0.03, drop, 4), "charcoal_iron", (x, -1.6, h + 0.8 - drop / 2))
        if i % 2 == 0:
            frame.add(K.curl(0.12, 0.22, 0.05, turns=1.1, sides=5), "old_gold", (x, -1.6, h + 0.65 - drop), (90, 0, 0))
        else:
            frame.add(K.sphere(0.22, 8, 6), "candle_glow", (x, -1.6, h + 0.6 - drop))
    arch = arch_points(w + 0.2, h, 1.0, 12)
    frame.add(K.tube(arch, 0.22, 7), "door_plum", (0, -0.5, 0))
    frame.add(K.box(w + 0.6, 1.0, 0.3, bevel=0.05), "aged_cream", (0, 0, 0.15))
    window(frame, 0.2, h + 2.6, -2.2, 0.45)
    plank_leaf(leaf, w, h, "door_plum", rise=0.8, planks=3)
    leaf.add(K.curl(0.25, 0.45, 0.07, turns=1.2, sides=6), "old_gold", (w * 0.5, -0.25, h * 0.72), (90, 0, 0))
    return frame, leaf


def door_ghost():
    frame, leaf = K.Asset("YARD_Door_Ghost_Frame"), K.Asset("YARD_Door_Ghost_Leaf")
    w, h = LEAF_W, LEAF_H
    # A soft, stretched taffy arch: thick rounded tube that bulges at the crown and sags and drips
    # into blobs at the feet.
    pts = []
    for i in range(25):
        t = i / 24
        ang = math.pi * t
        x = -(w / 2 + 0.7) * math.cos(ang) * (1 + 0.06 * math.sin(3 * ang))
        z = 0.4 + (h + 1.8) * math.sin(ang) ** 0.75 + 0.3 * math.sin(ang * 5)
        pts.append(Vector((x, 0, z)))
    radii = [0.55 + 0.25 * math.sin(math.pi * i / 24) ** 2 for i in range(25)]
    frame.add(K.tube(pts, radii, 10), "bone_stone")
    for side in (-1, 1):
        frame.add(K.blob(0.9, 2, (1.1, 1.0, 0.7), 0.18, seed=3 + side), "bone_stone", (side * (w / 2 + 0.7), 0, 0.45))
        drip = [Vector((side * (w / 2 + 1.1), -0.5, h * 0.55)), Vector((side * (w / 2 + 1.25), -0.6, h * 0.35)), Vector((side * (w / 2 + 1.15), -0.55, h * 0.22))]
        frame.add(K.tube(drip, [0.22, 0.16, 0.2], 6), "bone_stone")
    # A wispy glow ring inside the arch (teal-cream window of light).
    halo = [Vector((p.x * 0.86, -0.7, p.z * 0.96 + 0.1)) for p in pts[3:22]]
    frame.add(K.tube(halo, 0.08, 6), "candle_glow")
    frame.add(K.box(w + 0.8, 1.0, 0.25, bevel=0.06), "aged_cream", (0, 0, 0.12))
    # The leaf: one rounded, slightly warped slab (no planks), with a soft porthole.
    slab = K.deform(K.box(w, 0.32, h, bevel=0.25, segments=3), taper=(0.92, 1.0), lean=(0.15, 0))
    leaf.add(slab, "aged_cream", (w / 2, 0, h / 2))
    leaf.add(K.deform(K.cyl(w / 2, w / 2, 0.32, 18), taper=(1, 1)), "aged_cream", (w / 2, 0, h), (90, 0, 0))
    window(leaf, w / 2, h * 0.72, -0.18, 0.6)
    leaf.add(K.sphere(0.2, 8, 6), "old_gold", (w * 0.82, -0.3, h * 0.45))
    return frame, leaf


def door_skeleton():
    frame, leaf = K.Asset("YARD_Door_Skeleton_Frame"), K.Asset("YARD_Door_Skeleton_Leaf")
    w, h = LEAF_W, LEAF_H
    # Posts of stacked segments in a rattle rhythm: alternating wide and narrow knuckled blocks.
    for side in (-1, 1):
        z = 0.0
        i = 0
        while z < h + 0.4:
            seg_h = 0.7 if i % 2 == 0 else 0.4
            seg_w = 1.4 if i % 2 == 0 else 1.0
            off = 0.06 * side * (1 if i % 3 == 0 else -1)
            frame.add(K.box(seg_w, seg_w * 0.9, seg_h - 0.06, bevel=0.12), "bone_stone", (side * (w / 2 + 0.75) + off, 0, z + seg_h / 2))
            z += seg_h
            i += 1
    # Segmented arch: knuckles along the arch line.
    arch = arch_points(w + 1.5, h + 0.4, 1.6, 9)
    for p in arch:
        frame.add(K.blob(0.48, 1, (1.0, 0.9, 0.85), 0.08, seed=int(p.x * 10)), "bone_stone", (p.x, 0, p.z))
    # Round keystone with two candle eyes (a friendly skull suggestion; no teeth, no gore).
    frame.add(K.cyl(0.95, 0.95, 0.9, 16), "bone_stone", (0, -0.1, h + 2.15), (90, 0, 0))
    for side in (-1, 1):
        frame.add(K.cyl(0.2, 0.2, 0.2, 10), "candle_glow", (side * 0.32, -0.6, h + 2.25), (90, 0, 0))
    frame.add(K.box(w + 1.2, 1.1, 0.3, bevel=0.06), "moss_stone", (0, 0, 0.15))
    plank_leaf(leaf, w, h, "dark_wood", rise=0.7, planks=2, gaps=0.12, slats=True)
    return frame, leaf


def grad_gate():
    frame = K.Asset("YARD_GradGate_Frame")
    left, right = K.Asset("YARD_GradGate_LeafL"), K.Asset("YARD_GradGate_LeafR")
    span = 10.0
    for side in (-1, 1):
        x = side * (span / 2 + 1.6)
        frame.add(K.deform(K.box(3.0, 3.0, 11, bevel=0.2), taper=(0.82, 0.82), lean=(0.35 * side, 0)), "moss_stone", (x, 0, 5.5))
        frame.add(K.box(3.4, 3.4, 0.6, bevel=0.1), "aged_cream", (x + 0.35 * side, 0, 11.2))
        frame.add(K.cyl(0.55, 0.55, 0.9, 12), "candle_glow", (x + 0.35 * side, 0, 12.0))
        frame.add(K.curl(0.9, 0.7, 0.14), "charcoal_iron", (x + 0.35 * side, 0, 12.5), (0, 0, 90 if side < 0 else -90))
    crown = [Vector((-span / 2 - 0.5 + (span + 1) * t, 0, 9.5 + 3.4 * math.sin(math.pi * t) + 0.5 * math.sin(math.pi * t * 3))) for t in [i / 18 for i in range(19)]]
    frame.add(K.tube(crown, 0.2, 7), "charcoal_iron")
    frame.add(K.curl(0.6, 0.9, 0.14, turns=1.3), "charcoal_iron", (0, 0, 12.6), (0, 0, 0))
    frame.add(K.box(span + 2, 1.4, 0.3, bevel=0.06), "moss_stone", (0, 0, 0.15))
    for leaf, flip in ((left, 1), (right, -1)):
        lw = span / 2
        for i in range(7):
            x = flip * (0.4 + i * (lw - 0.6) / 6)
            hh = 8.0 + 1.3 * math.sin(math.pi * (i + 1) / 8)
            leaf.add(K.cyl(0.08, 0.08, hh, 6), "charcoal_iron", (x, 0, hh / 2))
            if i % 2 == 1:
                leaf.add(K.curl(0.14, 0.3, 0.05, turns=1.0, sides=5), "charcoal_iron", (x, 0, hh - 0.1), (0, 0, 0 if flip > 0 else 180))
        for z in (1.2, 4.6, 7.4):
            leaf.add(K.box(lw - 0.2, 0.14, 0.2), "charcoal_iron", (flip * lw / 2, 0, z))
        leaf.pivot = "hinge"
    return frame, left, right


DOORS = {
    "YARD_Door_Werewolf": door_werewolf,
    "YARD_Door_Witch": door_witch,
    "YARD_Door_Ghost": door_ghost,
    "YARD_Door_Skeleton": door_skeleton,
}


def build_object(asset, mat, location=(0, 0, 0)):
    obj = K.finalize(asset, mat)
    obj.location = location
    return obj


def tris_of(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def export(objs, name):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(EXPORT_DIR, name + ".fbx"),
        use_selection=True,
        object_types={"MESH"},
        global_scale=0.01,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        axis_forward="-Z",
        axis_up="Y",
        use_mesh_modifiers=False,
        mesh_smooth_type="FACE",
        bake_anim=False,
        path_mode="COPY",
        embed_textures=False,
    )


def roblox(v):
    return [round(-v[0], 3), round(v[2], 3), round(v[1], 3)]


def main():
    if not bpy.app.background:
        raise SystemExit("build_yard_doors.py: run in background Blender only (blender -b --factory-startup)")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    mat = kit_material()
    manifest = {"atlas": {"color": "rbxassetid://110862611782267", "roughness": "rbxassetid://103757705399792",
                          "note": "the Crooked Suburb kit atlas, already uploaded; these meshes use its swatch UVs"},
                "doors": {}}
    placed = []
    for i, (name, fn) in enumerate(DOORS.items()):
        frame_a, leaf_a = fn()
        leaf_a.pivot = "hinge"
        x = -21 + 14 * i
        frame = build_object(frame_a, mat, (x, 0, 0))
        hinge = Vector((x - LEAF_W / 2, -0.15, 0))
        leaf = build_object(leaf_a, mat, hinge)
        placed.append((name, frame, [leaf]))
        manifest["doors"][name] = {
            "frame": frame.name, "leaf": leaf.name,
            "triangles": tris_of(frame) + tris_of(leaf),
            "hingeFromPivot": roblox(hinge - Vector((x, 0, 0))),
            "opening": [LEAF_W, LEAF_H],
            "export": f"art/export/yard/{name}.fbx",
        }
    gf, gl, gr = grad_gate()
    gx = 0
    gate = build_object(gf, mat, (gx, 34, 0))
    lleaf = build_object(gl, mat, (gx - 5.0, 34 - 0.1, 0))
    rleaf = build_object(gr, mat, (gx + 5.0, 34 - 0.1, 0))
    placed.append(("YARD_GradGate", gate, [lleaf, rleaf]))
    manifest["doors"]["YARD_GradGate"] = {
        "frame": gate.name, "leaves": [lleaf.name, rleaf.name],
        "triangles": tris_of(gate) + tris_of(lleaf) + tris_of(rleaf),
        "hingeLFromPivot": roblox(Vector((-5.0, -0.1, 0))), "hingeRFromPivot": roblox(Vector((5.0, -0.1, 0))),
        "export": "art/export/yard/YARD_GradGate.fbx",
    }
    # Export each door alone, its frame pivot at the origin (move, export, move back).
    for name, frame, leaves in placed:
        offset = frame.location.copy()
        for o in [frame] + leaves:
            o.location -= offset
        export([frame] + leaves, name)
        for o in [frame] + leaves:
            o.location += offset
    for name, entry in manifest["doors"].items():
        print("DOOR", name, entry["triangles"], "tris")
    # Review renders.
    K.RENDER_DIR = REVIEW_DIR
    K.setup_render_scene()
    ground = bpy.data.materials.get("M_RenderGround")
    if ground:
        next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = 1.0
    lamp = K.warm_light((0, -14, 9), energy=2600, radius=2.0)
    lamp.data.color = (1.0, 0.82, 0.58)
    K.render("YARD_Doors_Front", (0, -62, 9), (0, 0, 6), lens=40)
    K.render("YARD_Doors_ThreeQuarter", (30, -48, 14), (0, 0, 5), lens=40)
    K.render("YARD_GradGate", (8, 4, 8), (0, 34, 6), lens=35)
    # The design sheet: the same lineup as pure silhouettes against a moonlit sky.
    sil = bpy.data.materials.new("M_Silhouette")
    sil.use_nodes = True
    bsdf = next(n for n in sil.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.01, 0.008, 0.015, 1)
    bsdf.inputs["Roughness"].default_value = 1
    saved = {}
    for _name, frame, leaves in placed:
        for o in [frame] + leaves:
            saved[o.name] = o.data.materials[0]
            o.data.materials[0] = sil
    bpy.context.scene.world.node_tree.nodes.get("Background").inputs["Color"].default_value = (0.32, 0.27, 0.42, 1)
    K.RENDER_DIR = REFERENCE_DIR
    K.render("MonsterDoors_DesignSheet", (0, -62, 9), (0, 0, 6), lens=40)
    for _name, frame, leaves in placed:
        for o in [frame] + leaves:
            o.data.materials[0] = saved[o.name]
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT") or o.name == "RenderGround":
            bpy.data.objects.remove(o)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(manifest, fh, indent=2)
        fh.write("\n")
    print("DOORS DONE")


if __name__ == "__main__":
    main()
