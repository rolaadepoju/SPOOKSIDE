"""Werewolf Pass I: INK SNAP impact-frame prototype for the Pounce (presentation only).

Background Blender only, on the animation .blend (never saved):
  blender -b --factory-startup art/blender/monsters/werewolf/default/SS_Werewolf_Default_Anim.blend \
      --python tools/blender/werewolf/ink_snap_prototype.py

Renders the Pounce contact as a 5-beat strip at 30 fps (art bible section 6: impact frames DARKEN,
never flash white; one ink frame per heavy hit keeps far under the 3 Hz limit):
  i1_0_pre    f15  normal night shading, claws arriving
  i1_1_ink    f16  ink frame: plum world, attacker -> flat ink silhouette with lit eyes and a cream rim
                   edge, victim -> exaggerated (squash + stretch away) cream silhouette, 3 claw-rake
                   shards along the attack direction, warm local pulse
  i1_2_hold   f17  hit-stop hold: colour returns at 50%, shards still bright, world still plum-tinted
  i1_3_follow f19  normal shading, shards fading + stretching, victim launched (ragdoll start)
  i1_4_settle f24  clean read again
Outputs art/renders/werewolf/sheet_i1_inksnap.png via contact_sheet.py (run separately).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.dirname(HERE))
import render_review as rr  # noqa: E402

PLUM = (0.055, 0.018, 0.05)
NIGHT = (0.03, 0.04, 0.08)
INK = (0.012, 0.006, 0.014)
CREAM = (0.95, 0.85, 0.66)
AMBER = (1.0, 0.62, 0.08)


def flat(name, color, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*color, 1)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def victim():
    """Stand-in player: R15-ish capsule body + head, ~5.5 studs, standing in the Pounce path."""
    bm = bmesh.new()
    for center, radii in [((0, 0, 2.6), (0.9, 0.55, 1.3)), ((0, 0, 4.6), (0.65, 0.65, 0.65)), ((0.45, 0, 0.9), (0.32, 0.32, 0.9)), ((-0.45, 0, 0.9), (0.32, 0.32, 0.9))]:
        geom = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
        for v in geom["verts"]:
            v.co = Vector(center) + Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    mesh = bpy.data.meshes.new("Victim")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Victim", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = (0, -3.3, 0)
    for p in mesh.polygons:
        p.use_smooth = True
    return obj


def shards(origin, direction):
    """Claw rakes: three curved, tapering crescents swept along the attack direction."""
    sys.path.insert(0, HERE)
    import build_werewolf as bw  # reuse the carved-clump primitive
    bm = bmesh.new()
    d = Vector(direction).normalized()
    side = d.cross(Vector((0, 0, 1))).normalized()
    for k in (-1, 0, 1):
        base = Vector(origin) + side * (k * 0.45) + Vector((0, 0, 0.9 + k * 0.25))
        tip = base + d * 2.6 + Vector((0, 0, -1.7))
        ctrl = base + d * 1.6 + Vector((0, 0, 0.3))
        bw.tuft(bm, base, ctrl, tip, 0.16, flat=0.25, segs=6, steps=8, up=tuple(side))
    mesh = bpy.data.meshes.new("ClawRakes")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("ClawRakes", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def set_world(color):
    w = bpy.context.scene.world or bpy.data.worlds.new("World")
    bpy.context.scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (*color, 1)


def light(name, kind, loc, energy, color):
    data = bpy.data.lights.new(name, kind)
    data.energy, data.color = energy, color
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (Vector((0, -1.5, 3)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return obj


def assign(objs, mat):
    saved = {}
    for o in objs:
        saved[o.name] = list(o.data.materials)
        o.data.materials.clear()
        o.data.materials.append(mat)
    return saved


def restore(objs, saved):
    for o in objs:
        o.data.materials.clear()
        for m in saved[o.name]:
            o.data.materials.append(m)


def main():
    if not bpy.app.background:
        raise SystemExit("ink_snap_prototype.py: background Blender only")
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 960, 720
    scene.view_settings.view_transform = "Standard"
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.animation_data.action = bpy.data.actions["SS_Werewolf_Pounce"]
    body = bpy.data.objects["SS_Werewolf_Default_Body"]
    eyes = bpy.data.objects["SS_Werewolf_Default_Eyes"]
    vic = victim()
    vic_mat = bpy.data.materials.new("VictimClay")
    vic_mat.diffuse_color = (0.35, 0.42, 0.6, 1)
    vic.data.materials.append(vic_mat)
    rakes = shards((0, -1.9, 1.6), (0.25, -1, 0))
    rake_mat = flat("RakeCream", CREAM, 2.0)
    rakes.data.materials.append(rake_mat)
    moon = light("Moon", "SUN", (-7, -8, 12), 2.5, (0.62, 0.72, 1.0))
    rim = light("Rim", "AREA", (3, 9, 7), 900, (0.55, 0.65, 1.0))
    pulse = light("Pulse", "POINT", (0.2, -2.6, 2.4), 0, (1.0, 0.6, 0.25))
    ink_mat, vic_ink, eye_ink = flat("Ink", INK), flat("VictimInk", CREAM, 0.75), flat("EyeInk", AMBER, 6.0)
    cam_from, cam_to = (8.5, -6.5, 4.2), (0, -2.0, 2.4)
    beats = [("0_pre", 15), ("1_ink", 16), ("2_hold", 17), ("3_follow", 19), ("4_settle", 24)]
    out = []
    for tag, frame in beats:
        scene.frame_set(frame)
        rakes.hide_render = tag in ("0_pre", "4_settle")
        vic.scale = (1, 1, 1)
        vic.rotation_euler = (0, 0, 0)
        vic.location = (0, -3.3, 0)
        pulse.data.energy = 0
        set_world(NIGHT)
        saved_b = saved_e = saved_v = None
        if tag == "1_ink":
            set_world(PLUM)
            saved_b = assign([body], ink_mat)
            saved_e = assign([eyes], eye_ink)
            saved_v = assign([vic], vic_ink)
            vic.scale = (0.8, 1.35, 1.12)  # squash across, stretch away from the hit
            vic.rotation_euler = (math.radians(-14), 0, math.radians(8))
            rake_mat.node_tree.nodes["Emission"].inputs["Strength"].default_value = 2.4
            pulse.data.energy = 900
        elif tag == "2_hold":
            set_world(tuple((a + b) / 2 for a, b in zip(PLUM, NIGHT)))
            vic.scale = (0.9, 1.18, 1.06)
            vic.rotation_euler = (math.radians(-10), 0, math.radians(6))
            rake_mat.node_tree.nodes["Emission"].inputs["Strength"].default_value = 1.8
            pulse.data.energy = 450
        elif tag == "3_follow":
            vic.location = (1.6, -4.4, 0.7)  # launched into ragdoll
            vic.rotation_euler = (math.radians(-55), 0, math.radians(15))
            rakes.scale = (1.0, 1.25, 1.0)
            rake_mat.node_tree.nodes["Emission"].inputs["Strength"].default_value = 0.7
        cam = rr.camera(cam_from, cam_to, lens=32)
        path = os.path.join(rr.RENDERS, f"i1_{tag}.png")
        rr.render(path)
        out.append(path)
        bpy.data.objects.remove(cam, do_unlink=True)
        if saved_b:
            restore([body], saved_b)
            restore([eyes], saved_e)
            restore([vic], saved_v)
    print("INK", ";".join(out))


main()
