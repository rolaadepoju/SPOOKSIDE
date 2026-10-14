"""Exports the Roblox import set from the WAV masters. Masters are never modified.

  python3 tools/audio/export_roblox.py                  # every sound in the manifest
  python3 tools/audio/export_roblox.py --status REVIEW  # only sounds at a given status
  python3 tools/audio/export_roblox.py --ids SPK_UI_Back SPK_KEEP_Pickup

Writes audio/export/roblox/<category>/<name>.ogg (gitignored) plus upload_list.csv. OGG Vorbis,
not MP3: MP3 encoders pad the start and end, which puts a gap or click into every Looped Sound
(Lit Fuse stages, beds); Vorbis is gapless. Mono SFX stay mono so they spatialise.

This script never uploads anything. Uploading to Roblox, and under which owner, is the
developer's decision (CLAUDE.md, audio-brief §5); record the resulting rbxassetid in the
manifest's robloxAssetId only after an approved upload.
"""

import argparse
import csv
import json
from pathlib import Path

import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "audio" / "manifests" / "spookside_audio_v1.json"
MASTERS = ROOT / "audio" / "masters"
OUT = ROOT / "audio" / "export" / "roblox"

# libsndfile Vorbis: 0 is the highest quality, 1 the smallest. 0.35 keeps this material clean
# (about 200-250 kbps on the stereo beds; mono SFX are far smaller). Decoded length equals the
# master's sample count, so Looped Sounds stay gapless.
COMPRESSION = 0.35


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--status", nargs="*", default=None)
    ap.add_argument("--ids", nargs="*", default=None)
    a = ap.parse_args()
    manifest = json.loads(MANIFEST.read_text())
    rows = []
    for e in manifest["sounds"]:
        if a.status and e["status"] not in a.status:
            continue
        if a.ids and e["id"] not in a.ids:
            continue
        for f in e["files"]:
            src = MASTERS / f["file"]
            dst = OUT / Path(f["file"]).with_suffix(".ogg")
            dst.parent.mkdir(parents=True, exist_ok=True)
            y, sr = sf.read(str(src), always_2d=False)
            # Chunked: libsndfile's Vorbis encoder can segfault on one large write.
            ch = 1 if y.ndim == 1 else y.shape[1]
            with sf.SoundFile(str(dst), "w", sr, ch, format="OGG", subtype="VORBIS", compression_level=COMPRESSION) as fh:
                for i in range(0, len(y), 4096):
                    fh.write(y[i : i + 4096])
            rows.append(
                {
                    "id": e["id"],
                    "file": str(dst.relative_to(ROOT)),
                    "category": e["category"],
                    "status": e["status"],
                    "review": e["review"],
                    "loop": e["loop"],
                    "spatial": e["spatial"],
                    "kb": round(dst.stat().st_size / 1024, 1),
                    "robloxAssetId": "",
                }
            )
    OUT.mkdir(parents=True, exist_ok=True)
    with open(OUT / "upload_list.csv", "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()) if rows else ["id"])
        w.writeheader()
        w.writerows(rows)
    total = sum(r["kb"] for r in rows)
    print(f"{len(rows)} files, {total / 1024:.1f} MB -> {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
