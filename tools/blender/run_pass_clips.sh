#!/usr/bin/env bash
# Midnight Mail pass clips for one monster: background Blender builds the actions, samples them to JSON and renders review
# sheets; node turns the JSON into KeyframeSequence .rbxmx files (assets/skins_draft/anims/<m>/). Nothing is uploaded.
#   tools/blender/run_pass_clips.sh <witch|skeleton|werewolf|ghost> [blender|rbxmx]      (default: both steps)
set -e
cd "$(dirname "$0")/../.."
BLENDER="${BLENDER:-C:/Program Files/Blender Foundation/Blender 5.2/blender.exe}"
m="$1"; shift || true
STEPS="${*:-blender rbxmx}"
M="$(echo "${m:0:1}" | tr 'a-z' 'A-Z')${m:1}"
for step in $STEPS; do
  case "$step" in
    blender)
      SS_OVERWRITE_NEW=1 "$BLENDER" -b --factory-startup "art/blender/monsters/$m/default/SS_${M}_Default.blend" \
        --python "tools/blender/$m/pass_animations.py" 2>&1 | grep -E "^CLIP|^VALIDATE new|^WROTE|^SHEET|KEYS_|Error|Traceback|VALIDATION_FAILED" ;;
    rbxmx)
      node tools/roblox/build-monster-clips.mjs "$m" --clips "art/blender/monsters/$m/anim/export/SS_${M}_Pass_Clips.json" ;;
  esac
done
