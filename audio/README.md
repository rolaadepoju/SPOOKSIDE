# audio/

SPOOKSIDE's V1 synthesised sound set. Read [docs/audio/](../docs/audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md) first.

| Path | What |
|---|---|
| `masters/<category>/*.wav` | 48 kHz / 24-bit masters (Git LFS) |
| `previews/SPK_REEL_*.mp3` | Listening reels; cue times in `previews/REEL_CUES.md` |
| `previews/sheets/*.png` | Spectrogram contact sheets |
| `manifests/spookside_audio_v1.json` | The machine-readable manifest: metadata, QA, a sha256 for every file |
| `export/roblox/` | OGG import set, made by `tools/audio/export_roblox.py`; gitignored |

**The binaries are not on this branch yet.** The masters, reels and sheets were authored in a cloud session whose network policy blocks `lfs.github.com`, so Git LFS uploads could not complete. Every file is generated deterministically from `tools/audio/`, so you can regenerate them:

```
pip install -r tools/audio/requirements.txt
python3 tools/audio/build.py && python3 tools/audio/build_reels.py
```

This rebuilds all 183 masters with sha256 values matching the manifest (verified in the authoring session). Once LFS uploads work, commit `audio/masters`, `audio/previews/*.mp3` and `audio/previews/sheets`; `.gitattributes` already routes them to LFS.

Nothing here has been uploaded to Roblox, and nothing is approved for upload.
