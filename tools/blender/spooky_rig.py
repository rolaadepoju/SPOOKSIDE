"""Shared helpers for the SPOOKSIDE rig contract in Blender.

Coordinate convention (1 Blender unit = 1 stud):
  Roblox is Y up, characters face -Z, character right = +X.
  The Blender template is Z up, characters face -Y, character left = +X (the usual Blender
  convention), so  blender = (-X_rbx, Z_rbx, Y_rbx + rootAboveGround).
  The origin sits on the ground directly under HumanoidRootPart.
"""

import json
import os

from mathutils import Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RIG_JSON = os.path.join(REPO, "art", "rig", "rig_reference.json")

CONTRACT_BONES = [
    "HumanoidRootPart",
    "LowerTorso",
    "UpperTorso",
    "Head",
    "LeftUpperArm",
    "LeftLowerArm",
    "LeftHand",
    "RightUpperArm",
    "RightLowerArm",
    "RightHand",
    "LeftUpperLeg",
    "LeftLowerLeg",
    "LeftFoot",
    "RightUpperLeg",
    "RightLowerLeg",
    "RightFoot",
]


def load_rig():
    with open(RIG_JSON, "r", encoding="utf-8") as handle:
        return json.load(handle)


def to_blender(rig, point):
    """Roblox root-space point (studs) -> Blender world point."""
    ground = rig["hull"]["rootAboveGround"]
    return Vector((-point[0], point[2], point[1] + ground))


def attachment_pos(rig, part, name):
    value = rig["attachments"][part][name]
    return value["pos"] if isinstance(value, dict) else value


def joint_points(rig):
    """Root-space position of each part's parent joint (its bone head), from the measured
    part centres plus the child-side rig attachment of the joint that drives the part."""
    parts = rig["parts"]
    points = {"HumanoidRootPart": [0.0, 0.0, 0.0]}
    for joint in rig["joints"]["animationConstraints"]:
        child = joint["child"]
        part_name, attachment = joint["a1"].split(".")
        center = parts[part_name]["posInRoot"]
        offset = attachment_pos(rig, part_name, attachment)
        points[child] = [center[i] + offset[i] for i in range(3)]
    return points


def parent_of(rig):
    parents = {}
    for parent, children in rig["hierarchy"].items():
        for child in children:
            parents[child] = parent
    return parents


def leaf_tail(rig, bone, head):
    """Tail for bones without a single child: run to the far end of the part."""
    parts = rig["parts"]
    center = parts[bone]["posInRoot"]
    size = parts[bone]["size"]
    if bone == "Head":
        return [center[0], center[1] + size[1] / 2, center[2]]
    if bone.endswith("Hand"):
        return [center[0], center[1] - size[1] / 2, center[2]]
    if bone.endswith("Foot"):
        return [center[0], center[1] - size[1] / 2, center[2] - size[2] / 2]
    if bone == "HumanoidRootPart":
        return [0.0, 1.0, 0.0]
    return [center[0], center[1] - size[1] / 2, center[2]]
