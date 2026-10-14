"""Renders the SPOOKSIDE V1 sound set, runs QA and writes the import manifest.

  python3 tools/audio/build.py                 # every category
  python3 tools/audio/build.py ui keep         # some categories (others stay in the manifest)
  python3 tools/audio/build.py --only SPK_UI_Back
  python3 tools/audio/build.py ui --out /tmp/x # render elsewhere (no manifest write)

Writes:
  audio/masters/<category>/*.wav               48 kHz / 24-bit masters (Git LFS)
  audio/manifests/spookside_audio_v1.json      machine-readable manifest (metadata + QA)
  audio/previews/sheets/<category>.png         spectrogram contact sheets (Git LFS)

Requires: pip install -r tools/audio/requirements.txt
"""

import argparse
import importlib
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))

from spkaudio import dsp  # noqa: E402
from spkaudio import registry  # noqa: E402
from spkaudio import sheets  # noqa: E402

CATEGORIES = ["ui", "keep", "match", "monsters", "presentation", "ambience", "music"]
MANIFEST = ROOT / "audio" / "manifests" / "spookside_audio_v1.json"
MASTERS = ROOT / "audio" / "masters"

ROLLOFF = {
    # Roblox Sound.RollOffMode / RollOffMinDistance / RollOffMaxDistance, in studs.
    "pumpkin": ("InverseTapered", 12, 180),
    "attack": ("InverseTapered", 10, 140),
    "impact": ("InverseTapered", 10, 160),
    "movement": ("InverseTapered", 6, 70),
    "world_oneshot": ("InverseTapered", 20, 260),
    "map_emitter": ("InverseTapered", 25, 320),
}


def load(cats):
    for c in cats:
        importlib.import_module(f"sounds.{c}")


def entry(spec, files):
    roll = ROLLOFF.get(spec.get("rolloff")) if spec["spatial"] else None
    durs = [f["metrics"]["duration_s"] for f in files]
    return {
        "id": spec["id"],
        "event": spec["event"],
        "category": spec["group"],
        "folder": spec["folder"],
        "priority": spec["priority"],
        "status": spec["status"],
        "review": spec["verdict"],
        "version": spec["version"],
        "duration": round(max(durs), 3),
        "loop": spec["loop"],
        "loopPoints": [0.0, durs[0]] if spec["loop"] else None,
        "spatial": spec["spatial"],
        "rolloffMode": roll[0] if roll else None,
        "rolloffMin": roll[1] if roll else None,
        "rolloffMax": roll[2] if roll else None,
        "volumeBaseline": spec.get("volume", 0.5),
        "variationGroup": spec["id"] if spec["variants"] > 1 else None,
        "variants": spec["variants"],
        "pitchRange": spec["pitch"],
        "loudnessTarget": {"lufs": spec["target"], "measure": "integrated" if spec["loop"] else "momentary_max"},
        "files": [{k: f[k] for k in ("file", "sha256", "metrics", "qa_flags")} for f in files],
        "origin": f"synthesised by tools/audio/sounds/{spec['module']}.py::{spec['fn'].__name__} (seeded, no samples)",
        "rights": "original; generated from project code; no third-party audio",
        "robloxAssetId": None,
        "notes": spec["notes"],
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cats", nargs="*", default=None)
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--out", default=None)
    ap.add_argument("--no-sheet", action="store_true")
    a = ap.parse_args()
    cats = a.cats or CATEGORIES
    load(cats)
    out = Path(a.out) if a.out else MASTERS
    specs = [s for s in registry.REGISTRY if not a.only or s["id"] in a.only]
    for s in specs:
        s["module"] = s["fn"].__module__.split(".")[-1]
    manifest = {"sounds": []}
    if MANIFEST.exists() and not a.out:
        manifest = json.loads(MANIFEST.read_text())
    by_id = {e["id"]: e for e in manifest["sounds"]}
    sheet_items = {}
    problems = 0
    for s in specs:
        folder = out / s["folder"]
        if folder.exists() and not a.out:
            for old in list(folder.glob(f"{s['id']}_v??.wav")) + list(folder.glob(f"{s['id']}_??_v??.wav")):
                old.unlink()
        dsp.TRUNCATIONS.clear()
        files = registry.render(s, out)
        if dsp.TRUNCATIONS:
            print(f"   ~ {s['id']}: layers ending while still sounding at {sorted(set(dsp.TRUNCATIONS))}")
        for f in files:
            label = Path(f["file"]).stem
            sheet_items.setdefault(s["module"], []).append((label, f["signal"], f["metrics"]))
            m = f["metrics"]
            flag = ("  !! " + "; ".join(f["qa_flags"])) if f["qa_flags"] else ""
            problems += bool(f["qa_flags"])
            print(
                f"{label:44s} {m['duration_s']:6.2f}s tp {m['true_peak_dbtp']:6.1f} "
                f"M {m['lufs_m_max']:6.1f} ph {m['phone']:.2f} c {m['centroid_hz']:5d}{flag}"
            )
        by_id[s["id"]] = entry(s, files)
    if not a.no_sheet:
        sheet_dir = (out / "_sheets") if a.out else (ROOT / "audio" / "previews" / "sheets")
        for mod, items in sheet_items.items():
            sheets.contact_sheet(items, sheet_dir / f"{mod}.png", f"SPOOKSIDE audio V1 · {mod}")
    if not a.out:
        order = {c: i for i, c in enumerate(CATEGORIES)}
        manifest["sounds"] = sorted(by_id.values(), key=lambda e: (order.get(e["folder"].split("/")[0], 99), e["id"]))
        manifest["schema"] = "spookside.audio.manifest/1"
        manifest["sampleRate"] = 48000
        manifest["bitDepth"] = 24
        manifest["loudness"] = "BS.1770 K-weighted; mono measured as dual-mono; one-shots by momentary max, loops integrated"
        MANIFEST.parent.mkdir(parents=True, exist_ok=True)
        MANIFEST.write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"{len(specs)} sounds rendered, {problems} files with QA flags")


if __name__ == "__main__":
    main()
