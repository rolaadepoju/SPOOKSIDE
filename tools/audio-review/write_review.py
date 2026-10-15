"""Writes the audio review report, copies the REVIEW-class masters and writes the manifest.

  python -I tools/audio-review/write_review.py <review.json> <masters_dir> <repo_root>

Reads the output of analyze_masters.py. Writes:
  docs/audio/AUDIO_REVIEW_2026-10-15.md   per-sound metrics and classification
  assets/audio/review/<folder>/*.wav      the REVIEW-class masters only (Git LFS)
  assets/audio/audio_manifest.json        those masters: group, classification, metrics, robloxId 0

No file is uploaded anywhere. Classifications are objective only (nobody listened).
"""

import json
import platform
import shutil
import sys
from pathlib import Path

import numpy
import scipy
import soundfile

DATE = "2026-10-15"

SECTIONS = [
    (
        "UI: Ink Snap and button feel (hover, focus, press, back, Ready)",
        [
            "SPK_UI_Press_Primary",
            "SPK_UI_Press_Secondary",
            "SPK_UI_Hover_Subtle",
            "SPK_UI_Focus_Controller",
            "SPK_UI_Back",
            "SPK_UI_Tab",
            "SPK_UI_Select",
            "SPK_UI_Ready_Lock",
        ],
        "The Ink Snap is the generator's shared material (`ink_snap`): Press_Primary, Select and "
        "Ready_Lock are built on it.",
    ),
    (
        "UI: Paper_Open / Paper_Close / Stamp_Hit",
        ["SPK_UI_Open_Panel", "SPK_UI_Close_Panel"],
        "**GAP: no dedicated Stamp_Hit master exists.** The runtime cue `UI_Stamp` points at "
        "`SPK_UI_Select` as its nearest stand-in and stays silent.",
    ),
    (
        "Mastery candle ignition (candle 1-9, stronger candle 10)",
        [
            "SPK_UI_Challenge_Progress",
            "SPK_UI_Challenge_Complete",
            "SPK_UI_Level_Up",
            "SPK_MAP_CS_LanternIgnite",
        ],
        "**GAP: the branch has no Mastery candle sounds.** These are the nearest candle-tier "
        "masters (`candle_fwoomp` material). Runtime cues `Mastery_CandleLit` and "
        "`Mastery_CandleTen` are wired and silent.",
    ),
    (
        "Monster unlock door",
        ["SPK_UI_Reward_Unlock"],
        "**GAP: no door sound exists** (Yard_DoorWake / Yard_DoorOpen have no master). "
        "`Roster_Unlock` uses Reward_Unlock as its source.",
    ),
    (
        "Graduation bell and gate",
        ["SPK_MAP_CS_BellToll", "SPK_MAP_CS_BellStinger", "SPK_AMB_Hub_DistantBell"],
        "**GAP: no gate sound exists.** The bells are the nearest stand-ins for `Yard_Bell`.",
    ),
    (
        "Keep the Pumpkin: pickup, carry, throw, impact",
        [
            "SPK_KEEP_Pickup",
            "SPK_KEEP_Carry_Start",
            "SPK_KEEP_Carry_Loop_Subtle",
            "SPK_KEEP_QuickThrow",
            "SPK_KEEP_HeavyThrow_Charge",
            "SPK_KEEP_HeavyThrow_Release",
            "SPK_KEEP_Impact_Light",
            "SPK_KEEP_Impact_Heavy",
            "SPK_KEEP_ForcedDrop",
            "SPK_KEEP_NewCarrier",
            "SPK_KEEP_Regrab_SamePlayer",
            "SPK_KEEP_Pumpkin_Appear",
            "SPK_KEEP_Pumpkin_Reset",
            "SPK_KEEP_ScoreTick_Subtle",
            "SPK_KEEP_LeaderChange",
            "SPK_KEEP_LeaderLost",
        ],
        "",
    ),
    (
        "Lit Fuse escalation",
        [
            "SPK_KEEP_LitFuse_Stage1",
            "SPK_KEEP_LitFuse_Stage2",
            "SPK_KEEP_LitFuse_Stage3",
            "SPK_KEEP_LitFuse_Burst",
        ],
        "Stages are loops; the seam ratio column is the start/end sample jump over the 99th "
        "percentile sample step (below 1 means no audible-step evidence at the loop point).",
    ),
    ("Monster abilities", "MON_ABILITY", ""),
    ("Monster presentation (select, spawn, result pose)", "MON_PRESENT", ""),
    ("Monster footsteps", "MON_FOOT", "Synthetic footsteps default to TEMP_AUDIO by policy."),
    ("Match lifecycle", "MATCH", ""),
    ("Tutorial", ["SPK_YARD_Tutorial_Hint", "SPK_YARD_Tutorial_Objective", "SPK_YARD_Tutorial_StepComplete"], ""),
    ("The Yard", ["SPK_AMB_Yard_Bed", "SPK_AMB_Yard_FenceCreak", "SPK_YARD_Scarecrow_Tumble"], ""),
    ("Hub", "AMB_HUB", ""),
    ("Ambience: Crooked Suburb", "AMB_CS", "Ambience beds default to TEMP_AUDIO by policy."),
    ("Music", "MUSIC", "Synthesised music defaults to TEMP_AUDIO by policy."),
    ("Other UI", "UI_REST", ""),
]


def members(key, ids, used):
    if isinstance(key, list):
        return [i for i in key if i in ids]
    if key == "MON_ABILITY":
        out = [i for i in ids if i.startswith("SPK_MON_") and not any(t in i for t in ("Footstep", "Select", "Spawn", "ResultPose"))]
    elif key == "MON_PRESENT":
        out = [i for i in ids if i.startswith("SPK_MON_") and any(t in i for t in ("Select", "Spawn", "ResultPose"))]
    elif key == "MON_FOOT":
        out = [i for i in ids if i.startswith("SPK_MON_") and "Footstep" in i]
    elif key == "MATCH":
        out = [i for i in ids if i.startswith("SPK_MATCH_") and "Top3" not in i]
        out += ["SPK_UI_Countdown_Tick", "SPK_UI_Countdown_Final", "SPK_UI_MatchFound"]
    elif key == "AMB_HUB":
        out = [i for i in ids if i.startswith("SPK_AMB_Hub_")]
    elif key == "AMB_CS":
        out = [i for i in ids if i.startswith("SPK_AMB_CrookedSuburb_")]
    elif key == "MUSIC":
        out = [i for i in ids if i.startswith("SPK_MUS_") or "Top3" in i or i in ("SPK_MAP_CS_IntroSting", "SPK_MAP_CS_OutroSting")]
    elif key == "UI_REST":
        out = [i for i in ids if i.startswith("SPK_UI_") and i not in used]
    else:
        out = []
    return [i for i in out if i in ids and i not in used]


def rng(values, fmt="{:.1f}"):
    lo, hi = min(values), max(values)
    return fmt.format(lo) if lo == hi else (fmt.format(lo) + "…" + fmt.format(hi))


def row(s):
    ms = [f["metrics"] for f in s["files"]]
    cols = [
        f"`{s['id']}`",
        str(len(ms)),
        s["group"],
        rng([m["durationS"] for m in ms], "{:.2f}"),
        rng([m["peakDbfs"] for m in ms]),
        rng([m["truePeakDbtp"] for m in ms]),
        rng([m["lufsIntegrated"] for m in ms]),
        rng([m["lufsMomentaryMax"] for m in ms]),
        str(sum(m["clippedSamples"] for m in ms)),
        "{:.4f}".format(max(m["dcOffset"] for m in ms)),
        rng([m["spectralCentroidHz"] for m in ms], "{:d}"),
        "{:.0f}%".format(100 * max(m["below200HzShare"] for m in ms)),
        rng([m["attackMs"] for m in ms], "{:.0f}"),
        rng([m["noiseFloorDbfs"] for m in ms], "{:.0f}"),
        rng([m["headSilenceS"] * 1000 for m in ms], "{:.0f}"),
        rng([m["tailSilenceS"] for m in ms], "{:.2f}"),
        ("{:.2f}".format(max(m["loopSeamRatio"] for m in ms)) if s["loop"] else "–"),
        f"**{s['classification']}**",
        "; ".join(s["reasons"]).replace("|", "/"),
    ]
    return "| " + " | ".join(cols) + " |"


HEADER = (
    "| Sound | Takes | Group | Dur s | Peak dBFS | TP dBTP | LUFS-I | LUFS-M max | Clipped | |DC| | "
    "Centroid Hz | <200 Hz | Attack ms | Floor dBFS | Head ms | Tail s | Seam | Class | Why |\n"
    "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"
)


def main():
    review = json.loads(Path(sys.argv[1]).read_text())
    masters = Path(sys.argv[2])
    root = Path(sys.argv[3])
    sounds = review["sounds"]
    by_id = {s["id"]: s for s in sounds}
    ids = list(by_id)
    counts = {}
    file_counts = {}
    for s in sounds:
        counts[s["classification"]] = counts.get(s["classification"], 0) + 1
        file_counts[s["classification"]] = file_counts.get(s["classification"], 0) + len(s["files"])

    # REVIEW-class masters -> assets/audio/review, plus the manifest.
    out_dir = root / "assets" / "audio" / "review"
    if out_dir.exists():
        shutil.rmtree(out_dir)
    manifest = {
        "schema": "spookside.audio.review-manifest/1",
        "reviewed": DATE,
        "note": "Objective metrics only; nobody has listened to these files. Nothing is uploaded or approved. "
        "status stays pending-human-review until a human listens; robloxId stays 0 until an approved upload.",
        "source": "regenerated locally from origin/cloud/audio-system-v1 tools/audio (seeded synthesis, no samples)",
        "masters": [],
        "notCopied": [],
    }
    for s in sounds:
        if s["classification"] != "REVIEW":
            manifest["notCopied"].append({"name": s["id"], "classification": s["classification"], "reasons": s["reasons"]})
            continue
        files = []
        for f in s["files"]:
            src = masters / f["file"]
            dst = out_dir / f["file"]
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dst)
            files.append({"file": "assets/audio/review/" + f["file"], "metrics": f["metrics"]})
        manifest["masters"].append(
            {
                "name": s["id"],
                "event": s["event"],
                "group": s["group"],
                "loop": s["loop"],
                "classification": "REVIEW",
                "status": "pending-human-review",
                "robloxId": 0,
                "generator": {"status": s["generatorStatus"], "verdict": s["generatorVerdict"]},
                "notes": s["reasons"],
                "files": files,
            }
        )
    (root / "assets" / "audio" / "audio_manifest.json").write_text(
        json.dumps(manifest, indent=1) + "\n", encoding="utf-8", newline="\n"
    )

    # The report.
    lines = []
    w = lines.append
    w(f"# Audio review {DATE}")
    w("")
    w(
        "**Nobody listened to these sounds.** This review is objective analysis only: every number "
        "below was measured by `tools/audio-review/analyze_masters.py` from the WAV files, and every "
        "classification comes from those numbers plus the policy defaults listed under Method. "
        "No sound is FINAL_CANDIDATE, because that requires a human ear. The best any sound "
        "reaches here is **REVIEW (pending human listening)**. Nothing has been uploaded to Roblox."
    )
    w("")
    w("## Summary")
    w("")
    w("| Classification | Sounds | Files |")
    w("|---|---|---|")
    for c in ("FINAL_CANDIDATE", "REVIEW", "TEMP_AUDIO", "REJECT"):
        w(f"| {c} | {counts.get(c, 0)} | {file_counts.get(c, 0)} |")
    w(f"| **Total** | {len(sounds)} | {sum(file_counts.values())} |")
    w("")
    w(
        f"The {counts.get('REVIEW', 0)} REVIEW sounds ({file_counts.get('REVIEW', 0)} files) are copied to "
        "`assets/audio/review/` (Git LFS) and listed in `assets/audio/audio_manifest.json` with "
        "`status: pending-human-review` and `robloxId: 0`. TEMP_AUDIO and REJECT files are not copied; "
        "they stay reproducible from the generator branch."
    )
    w("")
    w("No sound failed a hard objective check (clipping, true peak above −1 dBTP, DC offset, a truncated tail that would click, a loop seam step), so REJECT is empty. That says the files are technically clean, not that they sound good.")
    w("")
    w("## Source and reproducibility")
    w("")
    w(
        "- Source: branch `origin/cloud/audio-system-v1` (not merged). Its WAV binaries were never pushed "
        "(the authoring session could not reach Git LFS), so the 183 masters were regenerated locally by "
        "running its `tools/audio/build.py --out <scratch>` with `python -I`, as its README describes."
    )
    w(
        f"- Local toolchain: Python {platform.python_version()}, numpy {numpy.__version__}, scipy {scipy.__version__}, "
        f"soundfile {soundfile.__version__}, numba (from requirements)."
    )
    w(
        "- **The regenerated files do not match the branch manifest's sha256 values (0 of 183).** The generator "
        "promises bit-for-bit output only on the same numpy/scipy/numba versions, which were not pinned. The "
        "measured files are therefore this machine's renders; they may differ numerically from the author's. "
        "The build's own QA reported 0 flagged files."
    )
    w("- The generator branch's own self-assessment (status/verdict) is recorded in the manifest and used as an input below, not trusted as a listening result.")
    w("")
    w("## Method")
    w("")
    w("Metrics, per file (ranges shown across a sound's takes):")
    w("")
    w("- **Peak dBFS**: sample peak. **TP dBTP**: true peak at 4× oversampling.")
    w("- **LUFS-I / LUFS-M max**: ITU-R BS.1770-4 K-weighted integrated (gated) and momentary-max (400 ms) loudness; mono measured as dual-mono (+3 dB), the generator's convention, so its targets stay comparable.")
    w("- **Clipped**: samples at |x| ≥ 0.9999. **|DC|**: largest per-channel mean.")
    w("- **Centroid Hz**: power-weighted spectral centroid of the whole file. **<200 Hz**: share of energy below 200 Hz (phone and tablet speakers reproduce little of it).")
    w("- **Attack ms**: 10 % to 90 % rise of the 1 ms RMS envelope before its maximum (onset sharpness).")
    w("- **Floor dBFS**: 10th percentile of 20 ms RMS frames inside the active region (first to last sample above −60 dBFS). For a decaying one-shot this is its quiet tail, not a hiss floor.")
    w("- **Head ms / Tail s**: leading and trailing time below −60 dBFS. **Seam** (loops only): start/end sample jump divided by the 99th-percentile sample step.")
    w("")
    w("Classification rules (objective only):")
    w("")
    w("- **REJECT**: any clipped sample, true peak above −1 dBTP, |DC| above 0.005, a one-shot whose last 10 ms is louder than −45 dBFS (truncated tail, clicks), or a loop seam ratio above 1.")
    w("- **TEMP_AUDIO**: by policy, synthetic body impacts and footsteps, ambience beds and synthesised music; also anything the generator itself marked PROTOTYPE/TEMP or REVISE.")
    w("- **REVIEW**: everything else. Objective checks pass; **pending human listening**.")
    w("- **FINAL_CANDIDATE**: never assigned by this tool. Only a human listening pass can promote a REVIEW sound.")
    w("")
    w("Notes in the Why column flag late onsets (over 30 ms of leading silence on UI/SFX), take loudness spreads over 3 LU and UI sounds with over 40 % of their energy below 200 Hz.")
    w("")
    w("Spectrogram sheets (objective renders, not listening verdicts): [UI core](review/ui_core.png), [Mastery and progression](review/mastery_progression.png).")
    w("")
    used = set()
    for title, key, note in SECTIONS:
        group_ids = members(key, ids, used)
        if not group_ids:
            continue
        used.update(group_ids)
        w(f"## {title}")
        w("")
        if note:
            w(note)
            w("")
        w(HEADER)
        for i in group_ids:
            w(row(by_id[i]))
        w("")
    rest = [i for i in ids if i not in used]
    if rest:
        w("## Other")
        w("")
        w(HEADER)
        for i in rest:
            w(row(by_id[i]))
        w("")
    w("## What needs a human ear")
    w("")
    w("Before any id goes into `src/shared/Audio/SoundRegistry.luau`, a person must listen, on a phone speaker and on headphones, and decide:")
    w("")
    w("1. **The Ink Snap family** (Press_Primary, Press_Secondary, Back, Tab, Select, Ready_Lock): does it read as paper and ink, not a generic click; is it tiring at 20 presses a minute; Press_Primary has the lowest spectral centroid of the UI set (about 470 Hz, 27 % of its energy below 200 Hz), so check it on a phone speaker; Ready_Lock runs 1.15 s, long for a confirm.")
    w("2. **Hover and focus** (Hover_Subtle, Focus_Controller): quiet enough under the throttle (at most 3 hovers per 0.6 s sweep, focus only where it settles)?")
    w("3. **Paper open / close**: do they match the panel motion (paper slide, unfold)?")
    w("4. **Progression stand-ins** (Challenge_Complete, Level_Up, Reward_Unlock, LanternIgnite, the bells): good enough as Mastery candle / candle 10 / unlock / graduation stand-ins, or must dedicated sounds be made (the GAPs above)?")
    w("5. **Pumpkin and Lit Fuse**: is the fuse escalation legible (Stage1 → 3 loops, then the burst) and does Stage 3 (generator: REVISE) need rework?")
    w("6. **Abilities and match lifecycle**: Witch, Ghost and Skeleton ability starts; countdown 3/2/1, GO, final 30/10, end.")
    w("7. **Everything TEMP_AUDIO** needs replacement by recorded or professionally designed audio before launch: footsteps, body impacts, ambience beds, music.")
    w("")
    w("Listening protocol: import a REVIEW master locally in Studio (no upload) or play the WAV; mark the result in `assets/audio/audio_manifest.json` (status `approved` or `rejected`); only after approval upload it and put the id in the registry and the manifest (`tools/tests/ui-static-checks.mjs` rule 14 checks they agree).")
    w("")
    (root / "docs" / "audio" / f"AUDIO_REVIEW_{DATE}.md").write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(counts, file_counts)


if __name__ == "__main__":
    main()
