#!/usr/bin/env bash
# Build and render finishes. Usage: tools/blender/skins/run_all.sh [Monster ...]   (default: all nine)
# Every step is a separate background Blender; nothing touches an interactive Blender.
set -e
cd "$(dirname "$0")/../../.."
BLENDER="${BLENDER:-C:/Program Files/Blender Foundation/Blender 5.2/blender.exe}"
MONSTERS=("$@")
[ ${#MONSTERS[@]} -eq 0 ] && MONSTERS=(Werewolf Witch Ghost Skeleton Mummy Patchwork Scarecrow Gargoyle Slime)
for M in "${MONSTERS[@]}"; do
  m=$(echo "$M" | tr 'A-Z' 'a-z')
  "$BLENDER" -b --factory-startup "art/blender/monsters/$m/default/SS_${M}_Default.blend" --python tools/blender/skins/build_finish.py -- "$M" 2>&1 | grep -E "FINISH|MESH|Error|Traceback" || true
  "$BLENDER" -b --factory-startup "art/blender/monsters/$m/skins/SS_${M}_Skin_Alt.blend" --python tools/blender/skins/render_finish.py -- "$M" 2>&1 | grep -E "WROTE|Error|Traceback" || true
done
