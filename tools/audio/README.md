# tools/audio

The SPOOKSIDE sound set, synthesised from code: no samples, no downloads, no third-party audio. Design rules: [docs/audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md](../../docs/audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md).

```
pip install -r tools/audio/requirements.txt

python3 tools/audio/build.py                   # render every master, run QA, write the manifest and sheets
python3 tools/audio/build.py keep monsters     # some categories (others stay in the manifest)
python3 tools/audio/build.py --only SPK_UI_Back
python3 tools/audio/build.py ui --out /tmp/x   # render elsewhere, no manifest write (experiments)
python3 tools/audio/build_reels.py             # listening reels + cue sheets in audio/previews/
python3 tools/audio/write_manifest_doc.py      # regenerate docs/audio/AUDIO_IMPORT_MANIFEST_V1.md
python3 tools/audio/export_roblox.py           # OGG import set in audio/export/roblox/ (gitignored)
```

| Path | What |
|---|---|
| `spkaudio/dsp.py` | Primitives: envelopes, filters (including a numba time-varying SVF), modal synthesis, Karplus-Strong, crackle, reverb |
| `spkaudio/materials.py` | The material palette: paper, ink plip, Ink Snap, wood, gourd, candle, bells, glass, cloth, wind, bone xylophone, taffy |
| `spkaudio/registry.py` | `@sound(...)` specs, seeding, mastering (BS.1770 loudness target, −3 dBTP limiter), loop crossfades |
| `spkaudio/qa.py` | Measurements: true peak, loudness, DC, clipping, band shares, stereo correlation, loop seams |
| `sounds/*.py` | One module per category; each recipe's notes say where it plays |

**Determinism.** The RNG seed comes from the sound id, its version and the take. A rebuild reproduces every master bit for bit on the same numpy/scipy/numba versions. To change a sound, edit its recipe and bump `version` if the design changes meaningfully; `build.py` removes the old version's files. Git history keeps the old ones.

**Checks a build prints.** Each file's QA flags. "Layers ending while still sounding" means a recipe layer would click where it stops; fix its duration or envelope.
