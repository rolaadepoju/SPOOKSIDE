"""Skeleton default skin builder (production track). Background Blender only:

  blender -b --factory-startup --python tools/blender/skeleton/build_skeleton.py

Builds D "Maw Bruiser" at production density on the gameplay rig (layout from skeleton_rigfit.py,
face rig from skeleton_face.py). Two meshes, because a Roblox MeshPart carries one
SurfaceAppearance and only the ember slits glow:
  SS_Skeleton_Default_Body  (every bone chunk, rigid on its own bone; M_Skeleton_Default_Body)
  SS_Skeleton_Default_Face  (the ember carved-light slits on X_Eye_L/R; M_Skeleton_Default_Face, emissive)
Every chunk stays a separate island with a 1.0 weight on one bone: nothing stretches, joints are
real gaps, and Rattle Apart can separate the chunks per bone.

Face-region ids (the "region" face attribute, for the bake): the skeleton_round2 palette
(0 bone, 1 shade, 2 plum cavity, 3 ember). Renders key-pose tiles to the tile folder and saves
art/blender/monsters/skeleton/default/SS_Skeleton_Default.blend.
"""

import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import skeleton_face as sf  # noqa: E402

fit, sk, rf, poses = sf.fit, sf.sk, sf.rf, sf.poses
OUT = os.path.join(sk.REPO, "art", "blender", "monsters", "skeleton", "default", "SS_Skeleton_Default.blend")


def outward(bm):
    """Every closed island faces out: recalc_face_normals alone left some islands inside-out (the
    brow, limb shafts, feet and the ember slits), which Blender draws but Roblox back-face culls.
    Each island's signed volume decides: negative means inside-out, so its faces are reversed."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    seen, flipped = set(), 0
    for face in bm.faces:
        if face in seen:
            continue
        island, stack = [], [face]
        while stack:
            f = stack.pop()
            if f in seen:
                continue
            seen.add(f)
            island.append(f)
            stack.extend(g for e in f.edges for g in e.link_faces if g not in seen)
        volume = 0.0
        for f in island:
            co = [v.co for v in f.verts]
            volume += sum(co[0].dot(co[i].cross(co[i + 1])) for i in range(1, len(co) - 1))
        if volume < 0:
            bmesh.ops.reverse_faces(bm, faces=island)
            flipped += 1
    return flipped


def part(name, src, bone):
    bm = src if isinstance(src, bmesh.types.BMesh) else bmesh.new()
    if not isinstance(src, bmesh.types.BMesh):
        src(bm)
    if outward(bm):
        print("NORMALS fixed", name)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    reg = mesh.attributes.new("region", "INT", "FACE")
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")  # review colours (removed by the bake)
    for p in mesh.polygons:
        p.use_smooth = True
        reg.data[p.index].value = p.material_index
        c = sk.PAL[p.material_index][1]
        for li in p.loop_indices:
            col.data[li].color = (*c, 1.0)
        p.material_index = 0
    mesh.color_attributes.active_color = col
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["bone"] = bone
    fit.rigid(obj, arm_ref[0])
    return obj


arm_ref = [None]


def build_parts():
    parts = [part(n, bm, b) for n, bm, b in sf.face_parts()]
    parts += [part("Barrel", fit.torso, "UpperTorso"), part("Pelvis", fit.pelvis, "LowerTorso")]
    for s, side in ((1, "Left"), (-1, "Right")):
        big = s < 0  # the character's right fist is the big one
        parts += [part(f"{side}UpperArm", fit.upper_arm(s), f"{side}UpperArm"),
                  part(f"{side}LowerArm", fit.lower_arm(s, 0.4 if big else 0.36), f"{side}LowerArm"),
                  part(f"{side}Fist", fit.fist(s, (0.72, 0.6, 0.64) if big else (0.62, 0.54, 0.56)), f"{side}Hand"),
                  part(f"{side}UpperLeg", fit.upper_leg(s), f"{side}UpperLeg"),
                  part(f"{side}LowerLeg", fit.lower_leg(s), f"{side}LowerLeg"),
                  part(f"{side}Foot", fit.foot(s), f"{side}Foot")]
    return parts


def join(objs, name, mat):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
        del o["bone"]
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = objs[0]
    obj.name = obj.data.name = name
    obj.data.materials.clear()
    obj.data.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    return obj


def main():
    if not bpy.app.background:
        raise SystemExit("background Blender only")
    sk.w3.DETAIL = 1.0
    sk.ADAPT = 17.0  # small teeth and knuckles get few segments, the skull dome keeps its curve
    sk.BAND_N, sk.BAND_SEGS, sk.BONE_SEGS = 16, 8, 12
    for b in ("X_Jaw", "X_Brow", "X_Eye_L", "X_Eye_R"):
        if b not in poses.ORDER:
            poses.ORDER.append(b)
    os.makedirs(fit.TILES, exist_ok=True)
    arm = fit.open_rig()
    arm_ref[0] = arm
    sf.add_face_bones(arm)
    parts = build_parts()
    for o in parts:
        o.data.calc_loop_triangles()
    print("PARTS", " ".join(f"{o.name.replace('SS_Skel_', '')}={len(o.data.loop_triangles)}" for o in parts))
    eyes = [o for o in parts if o.name.startswith("SS_Skel_Eye")]
    body = join([o for o in parts if o not in eyes], "SS_Skeleton_Default_Body", "M_Skeleton_Default_Body")
    face = join(eyes, "SS_Skeleton_Default_Face", "M_Skeleton_Default_Face")
    rf.SOCKETS = fit.SOCKETS
    rf.sockets(arm)
    for o in (body, face):
        o.data.calc_loop_triangles()
    print("TRIS", sum(len(o.data.loop_triangles) for o in (body, face)), "body", len(body.data.loop_triangles),
          "face", len(face.data.loop_triangles))
    worst = 1e9
    for name in fit.S_POSES:
        fit.apply_pose(arm, name)
        g, who, _ = rf.carry_gap([body, face], arm)
        worst = min(worst, g)
    print(f"CARRY worst gap {worst:.2f}")

    if not os.environ.get("SS_NO_RENDER"):
        ref = bpy.data.collections["SS_Reference_DoNotExport"]
        for o in ref.objects:
            o.hide_render = True
        tiles = []
        for body_pose, expr in (("idle", "stubborn"), ("run", "grit"), ("carry", "victory"), ("throw", "grit"),
                                ("hit", "hit"), ("rattle_brace_open", "collapse")):
            sf.apply_expr(arm, expr, body=body_pose)
            rf.setup_render(480, 640)
            rf.ortho_cam("Cam_K", (-9, -11, 6.6), (0, 0, 3.4), 9.5)
            tiles.append(os.path.join(fit.TILES, f"skkey_{body_pose}.png"))
            rf.bv_render(tiles[-1])
        fit.contact_sheet(tiles, 6, os.path.join(fit.RENDERS, "key_poses.png"))

    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    ref = bpy.data.collections["SS_Reference_DoNotExport"]
    for obj in list(ref.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(ref)
    for cam in [o for o in bpy.data.objects if o.type == "CAMERA"]:
        bpy.data.objects.remove(cam, do_unlink=True)
    arm.name = "SS_Skeleton_Default_Rig"
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("SAVED", OUT)


if __name__ == "__main__":
    main()
