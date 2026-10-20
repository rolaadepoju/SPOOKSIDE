# Build and render the MASTERED finishes (Windows twin of run_mastered.sh).
#   powershell -File tools/blender/skins/mastered/run_mastered.ps1 [-Modes night,studio] [-Views front,34,closeup] [-NoRender] Werewolf Witch ...
# Every step is a separate background Blender (-b --factory-startup); nothing touches an interactive Blender.
param([string]$Modes = "night,studio", [string]$Views = "-", [switch]$NoRender, [Parameter(ValueFromRemainingArguments = $true)][string[]]$Monsters)
$root = Resolve-Path (Join-Path $PSScriptRoot "..\..\..\..")
Set-Location $root
$B = if ($env:BLENDER) { $env:BLENDER } else { "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" }
if ($Monsters) { $Monsters = @($Monsters | ForEach-Object { $_ -split "," } | Where-Object { $_ }) }
if (-not $Monsters -or $Monsters.Count -eq 0) { $Monsters = "Werewolf", "Witch", "Ghost", "Skeleton", "Mummy", "Patchwork", "Scarecrow", "Gargoyle", "Slime", "Vampire" }
$env:SS_MODES = $Modes
foreach ($M in $Monsters) {
  $key = $M.ToLower()
  $blend = "art/blender/monsters/$key/default/SS_${M}_Default.blend"
  & $B -b --factory-startup $blend --python tools/blender/skins/mastered/build_mastered.py -- $M 2>&1 | Select-String "MASTERED|Error|Traceback"
  if (-not $NoRender) {
    & $B -b --factory-startup $blend --python tools/blender/skins/mastered/render_mastered.py -- $M $Views 2>&1 | Select-String "WROTE|Error|Traceback"
  }
}
