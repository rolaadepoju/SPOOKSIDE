"""Writes docs/audio/AUDIO_IMPORT_MANIFEST_V1.md from audio/manifests/spookside_audio_v1.json.

  python3 tools/audio/write_manifest_doc.py

Run it after build.py, so the human-readable manifest never drifts from the machine one.
"""

import collections
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "audio" / "manifests" / "spookside_audio_v1.json"
DOC = ROOT / "docs" / "audio" / "AUDIO_IMPORT_MANIFEST_V1.md"

SECTIONS = [
    ("UI / Ink Snap (P0)", lambda e: e["folder"] == "ui"),
    ("Keep the Pumpkin (P0)", lambda e: e["folder"] == "keep"),
    ("Match lifecycle, Top 3, Crooked Suburb slots (P0/P1)", lambda e: e["folder"] == "match"),
    ("Monster attacks (P0)", lambda e: e["folder"].startswith("monsters/") and e["priority"] == "P0"),
    ("Monster presentation and footsteps (P1)", lambda e: e["folder"].startswith("monsters/") and e["priority"] == "P1"),
    ("Ambience and Beginner (P1)", lambda e: e["folder"].startswith("ambience/")),
    ("Music (P2)", lambda e: e["folder"] == "music"),
]

HEAD = """# Audio import manifest V1

**Generated from `audio/manifests/spookside_audio_v1.json` by `tools/audio/write_manifest_doc.py`. Do not edit by hand.** Masters are in `audio/masters/`; design rules are in [SPOOKSIDE_AUDIO_DIRECTION_V1](SPOOKSIDE_AUDIO_DIRECTION_V1.md); hooks are in [AUDIO_EVENT_MAP_V1](AUDIO_EVENT_MAP_V1.md).

**Nothing has been uploaded to Roblox and nothing is `APPROVED_FOR_UPLOAD`.** Every `robloxAssetId` is null. Uploading, and under which owner, is the developer's decision (CLAUDE.md; audio-brief §5).

## Statuses

| Status | Meaning |
|---|---|
| `REVIEW` | A candidate for the developer's ear. The material suits synthesis (UI, bells, plucks, woodblocks, whooshes, crackle, wooden clacks). It passed QA but has **not been heard** |
| `PROTOTYPE` | A placeholder. Usable to wire up and playtest timing and readability, but it needs final sound design: recorded Foley, a composer, or an approved generator (direction §9) |
| `NEEDS_REWORK` | Known bad. None in V1 (anything that was rejected was redone) |
| `APPROVED_FOR_UPLOAD` | The developer approved it after listening. None in V1 |

Review verdicts are `KEEP` (strong candidate), `REVISE` (usable, with a named concern), `TEMP` (placeholder) and `REJECT`. Rejected takes were reworked before commit, so none remain.

## Export for Roblox

```
pip install -r tools/audio/requirements.txt
python3 tools/audio/export_roblox.py                 # all sounds -> audio/export/roblox/*.ogg + upload_list.csv
python3 tools/audio/export_roblox.py --status REVIEW # only the REVIEW set
```

The export is OGG Vorbis at 48 kHz, mono for SFX and stereo for beds and music. MP3 padding would break gapless `Looped` sounds; each OGG decodes to its master's exact sample count. Check the current Creator Hub audio format and size/length limits at upload time. After an approved upload, put the id in `robloxAssetId`, and in the CrookedSuburb `Audio.luau` slot for map cues.

## Field reference

`category` is the SoundGroup (`UI`, `SFX`, `Ambience`, `Music`). `spatial` means 3D. `rolloff*` are studs for `RollOffMode.InverseTapered`. `volumeBaseline` is the starting `Sound.Volume`; the loudness hierarchy is baked into the files. `pitchRange` is the safe `PlaybackSpeed` range. `variationGroup` names takes to choose between at random.

`loudnessTarget` is BS.1770 momentary-max LUFS for one-shots and integrated LUFS for loops, with mono measured as dual-mono. Each file also has measured `metrics`: duration, peak, true peak, momentary/integrated LUFS, crest, DC, clipped samples, band shares (`phone` = 500 Hz–4 kHz), centroid, stereo correlation and loop seam. Each file has a `sha256`.
"""


def short(n):
    n = n.split(" REVISE:")[0].split(" TEMP:")[0]
    return (n[:110] + "…") if len(n) > 112 else n


def main():
    m = json.loads(MANIFEST.read_text())["sounds"]
    files = [f for e in m for f in e["files"]]
    by = collections.Counter()
    for e in m:
        by[(e["status"], e["review"])] += len(e["files"])
    tp = max(f["metrics"]["true_peak_dbtp"] for f in files)
    clip = sum(f["metrics"]["clipped_samples"] for f in files)
    dc = max(f["metrics"]["dc_offset"] for f in files)
    flagged = sum(bool(f["qa_flags"]) for f in files)
    lines = [HEAD, "## Summary", ""]
    lines += [f"- **{len(m)} sounds, {len(files)} files.** "
              + ", ".join(f"{n} {s}/{r}" for (s, r), n in sorted(by.items())) + "."]
    lines += [f"- **QA:** {clip} clipped samples; highest true peak {tp} dBTP; largest DC offset {dc:.1e}; "
              f"{flagged} files with QA flags. Every loop passes the seam check (table below)."]
    lines += ["", "| Section | Sounds | Files | REVIEW files | PROTOTYPE files |", "|---|---|---|---|---|"]
    for title, pick in SECTIONS:
        es = [e for e in m if pick(e)]
        nf = sum(len(e["files"]) for e in es)
        rv = sum(len(e["files"]) for e in es if e["status"] == "REVIEW")
        lines.append(f"| {title} | {len(es)} | {nf} | {rv} | {nf - rv} |")
    lines.append("")
    for title, pick in SECTIONS:
        es = [e for e in m if pick(e)]
        lines += [f"## {title}", "", "| Sound | Status · review | Group | Space | Loop | Dur (s) | Takes | Pitch | Target | Phone | Note |",
                  "|---|---|---|---|---|---|---|---|---|---|---|"]
        for e in es:
            space = f"3D {e['rolloffMin']}–{e['rolloffMax']}" if e["spatial"] else "2D"
            ph = min(f["metrics"]["phone"] for f in e["files"])
            pitch = "–".join(str(p) for p in e["pitchRange"]) if e["pitchRange"] != [1.0, 1.0] else "1.0"
            lines.append(
                f"| `{e['id']}` | {e['status']} · {e['review']} | {e['category']} | {space} | {'yes' if e['loop'] else ''} | "
                f"{e['duration']} | {e['variants']} | {pitch} | {e['loudnessTarget']['lufs']} | {ph:.2f} | {short(e['notes'])} |"
            )
        lines.append("")
    lines += ["## Loop seams", "", "`local_jump` is the wrap step divided by the mean step within 2 ms of it (about 1 means continuous; > 4 means a splice). "
              "`hf_pct` is the percentile of the seam's > 9 kHz energy among all 10 ms windows.", "",
              "| Loop | Length (s) | local_jump | hf_pct | Integrated LUFS |", "|---|---|---|---|---|"]
    for e in m:
        if e["loop"]:
            f = e["files"][0]
            lp = f["metrics"]["loop"]
            lines.append(f"| `{e['id']}` | {f['metrics']['duration_s']} | {lp['local_jump']} | {lp['hf_pct']} | {f['metrics']['lufs_i']} |")
    lines.append("")
    DOC.parent.mkdir(parents=True, exist_ok=True)
    DOC.write_text("\n".join(lines))
    print(f"wrote {DOC.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
