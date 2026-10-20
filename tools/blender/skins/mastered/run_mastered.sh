#!/usr/bin/env bash
# Build and render the MASTERED finishes. Usage: tools/blender/skins/mastered/run_mastered.sh [Monster ...]  (default: all ten)
# env: SS_MODES=night,studio (default both), SS_VIEWS=front,34,closeup. Every step is a separate background Blender.
set -e
cd "$(dirname "$0")/../../../.."
BLENDER="${BLENDER:-C:/Program Files/Blender Foundation/Blender 5.2/blender.exe}"
MONSTERS=("$@")
[ ${#MONSTERS[@]} -eq 0 ] && MONSTERS=(Werewolf Witch Ghost Skeleton Mummy Patchwork Scarecrow Gargoyle Slime Vampire)
for M in "${MONSTERS[@]}"; do
  m=$(echo "$M" | tr 'A-Z' 'a-z')
  "$BLENDER" -b --factory-startup "art/blender/monsters/$m/default/SS_${M}_Default.blend" --python tools/blender/skins/mastered/build_mastered.py -- "$M" 2>&1 | grep -E "MASTERED|Error|Traceback" || true
  "$BLENDER" -b --factory-startup "art/blender/monsters/$m/default/SS_${M}_Default.blend" --python tools/blender/skins/mastered/render_mastered.py -- "$M" "${SS_VIEWS:--}" 2>&1 | grep -E "WROTE|Error|Traceback" || true
done
