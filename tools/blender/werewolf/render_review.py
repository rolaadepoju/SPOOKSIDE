"""Review renders for a werewolf skin .blend (background Blender, never saves the .blend).

  blender -b --factory-startup <skin.blend> --python tools/blender/werewolf/render_review.py -- <prefix> [views] [pose]

views: comma list of front,34,side,back,top34,face,sil_front,sil_side,sil_34,gameplay,thumb (default: front,34,side,back,face,sil_side,gameplay)
pose:  optional name from poses.py (applied to the armature before rendering)

Preview colours come from the "paint" region attribute (workbench, attribute colour) unless the
.blend already has a baked texture material, in which case "textured" renders use it.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import spooky_rig  # noqa: E402

RENDERS = os.path.join(spooky_rig.REPO, "art", "renders", "werewolf")

# Provisional default palette (art bible: charcoal/brown fur, rust undertone, cream chest/snout,
# bone claws, amber carved-light eyes, restrained red accent). Linear RGB.
PALETTE = {
    0: (0.105, 0.075, 0.062),  # fur: charcoal brown
    1: (0.052, 0.038, 0.034),  # dark fur
    2: (0.62, 0.52, 0.38),  # cream
    3: (0.78, 0.72, 0.58),  # bone
    4: (0.015, 0.012, 0.012),  # nose
    5: (0.32, 0.13, 0.11),  # inner ear (rust-red accent)
    6: (0.01, 0.006, 0.004),  # pupil
    7: (0.18, 0.03, 0.03),  # mouth
}
EYE_GLOW = (1.0, 0.62, 0.08)


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    prefix = argv[0] if argv else "review"
    views = argv[1].split(",") if len(argv) > 1 and argv[1] else ["front", "34", "side", "back", "face", "sil_side", "gameplay"]
    pose = argv[2] if len(argv) > 2 else None
    return prefix, views, pose


def textured():
    return any(n.type == "TEX_IMAGE" and n.image for m in bpy.data.materials if m.use_nodes for n in m.node_tree.nodes)


def preview_colors():
    if textured():
        return  # baked atlas present (Pass E): review the real texture
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        mesh = obj.data
        if "preview" in mesh.color_attributes:
            mesh.color_attributes.remove(mesh.color_attributes["preview"])
        col = mesh.color_attributes.new("preview", "FLOAT_COLOR", "CORNER")
        paint = mesh.attributes.get("paint")
        is_eyes = obj.name.endswith("_Eyes")
        for poly in mesh.polygons:
            pid = paint.data[poly.index].value if paint else 0
            rgb = PALETTE.get(pid, PALETTE[0])
            if is_eyes:
                rgb = PALETTE[6] if pid == 6 else EYE_GLOW
            # painted vertical gradient: rust undertone low and in the mid fur, cooler on top
            if pid in (0, 1) and not is_eyes:
                z = poly.center.z
                warm = max(0.0, min(1.0, (3.6 - z) / 2.4))
                rgb = (rgb[0] + 0.07 * warm, rgb[1] + 0.022 * warm, rgb[2] + 0.004 * warm)
            for li in poly.loop_indices:
                col.data[li].color = (*rgb, 1.0)
        mesh.color_attributes.active_color = col


def setup(width, height, mode):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    shading = scene.display.shading
    scene.view_settings.view_transform = "Standard"
    if mode == "silhouette":
        shading.light = "FLAT"
        shading.color_type = "SINGLE"
        shading.single_color = (0, 0, 0)
        scene.world.color = (1, 1, 1)
        shading.show_cavity = False
        shading.show_specular_highlight = False
    else:
        shading.light = "STUDIO"
        shading.color_type = "TEXTURE" if textured() else "VERTEX"
        shading.show_cavity = True
        shading.cavity_type = "BOTH"
        shading.cavity_ridge_factor = 0.6
        shading.cavity_valley_factor = 1.0
        shading.show_specular_highlight = True
        scene.world.color = (0.24, 0.22, 0.3) if mode == "night" else (0.62, 0.6, 0.66)


def camera(location, target, lens=50, ortho=None):
    data = bpy.data.cameras.new("ReviewCam")
    if ortho:
        data.type = "ORTHO"
        data.ortho_scale = ortho
    else:
        data.lens = lens
    cam = bpy.data.objects.new("ReviewCam", data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = Vector(location)
    direction = Vector(target) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def orbit(angle_deg, distance=13.0, height=3.2, target_z=3.0):
    a = math.radians(angle_deg)
    return (math.sin(a) * distance, -math.cos(a) * distance, height), (0, 0, target_z)


def ground():
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=40)
    mesh = bpy.data.meshes.new("ReviewGround")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("ReviewGround", mesh)
    bpy.context.scene.collection.objects.link(obj)
    col = mesh.color_attributes.new("preview", "FLOAT_COLOR", "CORNER")
    for d in col.data:
        d.color = (0.06, 0.07, 0.08, 1)
    return obj


def main():
    prefix, views, pose = args()
    os.makedirs(RENDERS, exist_ok=True)
    preview_colors()
    if pose:
        import poses
        for name in pose.split(","):
            poses.apply(name)
            render_views(f"{prefix}_{name}", views)
    else:
        render_views(prefix, views)


def head_offset():
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if arm is None or "Head" not in arm.pose.bones:
        return Vector((0, 0, 0))
    pb = arm.pose.bones["Head"]
    return arm.matrix_world @ pb.head - arm.matrix_world @ pb.bone.head_local


def pose_offset():
    """Where the posed root sits relative to rest, so cameras follow Pounce/ragdoll root motion."""
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if arm is None or "HumanoidRootPart" not in arm.pose.bones:
        return Vector((0, 0, 0))
    pb = arm.pose.bones["HumanoidRootPart"]
    return arm.matrix_world @ pb.head - arm.matrix_world @ pb.bone.head_local


def camera_at(location, target, **kw):
    d = OFFSET
    return camera(Vector(location) + d, Vector(target) + d, **kw)


OFFSET = Vector((0, 0, 0))


def render_views(prefix, views):
    global OFFSET
    OFFSET = pose_offset()
    for view in views:
        out = os.path.join(RENDERS, f"{prefix}_{view}.png")
        if view in ("front", "34", "side", "back"):
            angle = {"front": 0, "34": 35, "side": 90, "back": 180}[view]
            setup(900, 1100, "studio")
            camera_at(*orbit(angle), lens=50)
        elif view == "top34":
            setup(900, 1100, "studio")
            camera_at((7, -9, 9), (0, 0, 3.2), lens=50)
        elif view == "face":
            setup(900, 900, "studio")
            d = head_offset()
            camera(Vector((1.6, -5.2, 4.6)) + d, Vector((0, -1.0, 4.15)) + d, lens=60)
        elif view.startswith("sil_"):
            angle = {"sil_front": 0, "sil_side": 90, "sil_34": 35}[view]
            setup(700, 900, "silhouette")
            camera_at(*orbit(angle), lens=50)
        elif view == "gameplay":
            g = ground()
            setup(1280, 720, "night")
            # Roblox-like third-person framing: another player seen from ~22 studs, camera high.
            camera_at((9, -20, 9.5), (0, 0, 2.6), lens=22)
            render(out)
            bpy.data.objects.remove(g, do_unlink=True)
            continue
        elif view == "thumb":
            setup(110, 140, "studio")
            camera_at(*orbit(30), lens=50)
        else:
            continue
        render(out)


if __name__ == "__main__":
    main()
