# usage: powershell -File tools/blender/run_mastery.ps1 <monster>
# Background Blender builds the four Mastery actions, samples them to JSON and renders the review sheet (the skin blend is never saved);
# then node turns the JSON into KeyframeSequence .rbxmx files. Nothing is uploaded.
param([string]$m)
$M = $m.Substring(0,1).ToUpper() + $m.Substring(1)
$env:SS_OVERWRITE_NEW = "1"
$B = if ($env:BLENDER) { $env:BLENDER } else { "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" }
& $B -b --factory-startup "art/blender/monsters/$m/default/SS_${M}_Default.blend" --python "tools/blender/$m/mastery_animations.py" 2>&1 |
  Select-String "^VALIDATE new|^SHEET|KEYS_|Error|Traceback|VALIDATION_FAILED|line \d+|Exception" | ForEach-Object { $_.Line.Substring(0,[Math]::Min(330,$_.Line.Length)) }
node tools/roblox/build-monster-clips.mjs $m --clips "art/blender/monsters/$m/anim/export/SS_${M}_Mastery_Clips.json" 2>&1 | Select-Object -Last 6
