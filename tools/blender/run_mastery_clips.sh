#!/usr/bin/env bash
# Monster Mastery clips (ladder candles 2, 5, 6, 9) for one monster: background Blender builds the four actions, samples them to JSON and
# renders the review sheet; node turns the JSON into KeyframeSequence .rbxmx files (assets/skins_draft/anims/<m>/). Nothing is uploaded.
#   tools/blender/run_mastery_clips.sh <monster> [blender|rbxmx]      (default: both steps)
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
        --python "tools/blender/$m/mastery_animations.py" 2>&1 | grep -E "^CLIP|^VALIDATE new|^WROTE|^SHEET|KEYS_|Error|Traceback|VALIDATION_FAILED|line [0-9]+" ;;
    rbxmx)
      node tools/roblox/build-monster-clips.mjs "$m" --clips "art/blender/monsters/$m/anim/export/SS_${M}_Mastery_Clips.json" ;;
  esac
done
