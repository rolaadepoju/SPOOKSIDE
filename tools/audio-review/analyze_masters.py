"""Objective metrics and a conservative classification for a folder of WAV masters.

This tool measures; it does not listen. Every classification it produces is derived from numbers
only, so nothing is ever marked FINAL_CANDIDATE: that needs a human ear. See
docs/audio/AUDIO_REVIEW_2026-10-15.md.

  python -I tools/audio-review/analyze_masters.py <masters_dir> <branch_manifest.json> <out.json>
      [--sheets <png_dir>]

Requires numpy, scipy, soundfile and (for --sheets) matplotlib.
"""

import argparse
import json
import math
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

SILENCE_DBFS = -60.0
CLIP_LEVEL = 0.9999

# ITU-R BS.1770-4 K-weighting at 48 kHz (pre-filter shelf, then RLB high-pass).
K1_B = [1.53512485958697, -2.69169618940638, 1.19839281085285]
K1_A = [1.0, -1.69065929318241, 0.73248077421585]
K2_B = [1.0, -2.0, 1.0]
K2_A = [1.0, -1.99004745483398, 0.99007225036621]


def db(x, floor=-150.0):
    return float(20.0 * math.log10(x)) if x > 0 else floor


def to_channels(x):
    return x[:, None] if x.ndim == 1 else x


def k_weight(ch, sr):
    if sr != 48000:
        ch = signal.resample_poly(ch, 48000, sr, axis=0)
    y = signal.lfilter(K1_B, K1_A, ch, axis=0)
    return signal.lfilter(K2_B, K2_A, y, axis=0)


def loudness(x, sr):
    """Integrated (gated) and momentary-max loudness. Mono is measured as dual-mono (+3.01 dB),
    matching the convention of the generator branch so targets stay comparable."""
    ch = to_channels(x)
    if ch.shape[1] == 1:
        ch = np.concatenate([ch, ch], axis=1)
    y = k_weight(ch, sr)
    rate = 48000
    block = int(0.4 * rate)
    hop = int(0.1 * rate)
    if y.shape[0] < block:
        y = np.concatenate([y, np.zeros((block - y.shape[0], y.shape[1]))], axis=0)
    starts = range(0, y.shape[0] - block + 1, hop)
    z = np.array([np.mean(y[s : s + block] ** 2, axis=0).sum() for s in starts])
    lk = np.where(z > 0, -0.691 + 10 * np.log10(np.maximum(z, 1e-30)), -150.0)
    m_max = float(lk.max())
    gated = z[lk > -70.0]
    if gated.size == 0:
        return -150.0, m_max
    rel = -0.691 + 10 * math.log10(gated.mean()) - 10.0
    gated2 = z[(lk > -70.0) & (lk > rel)]
    integ = -0.691 + 10 * math.log10(gated2.mean()) if gated2.size else -150.0
    return float(integ), m_max


def frame_rms(mono, sr, ms):
    n = max(1, int(sr * ms / 1000))
    usable = (mono.shape[0] // n) * n
    if usable == 0:
        return np.array([np.sqrt(np.mean(mono**2))])
    return np.sqrt(np.mean(mono[:usable].reshape(-1, n) ** 2, axis=1))


def measure(path):
    x, sr = sf.read(str(path), always_2d=False, dtype="float64")
    ch = to_channels(x)
    mono = ch.mean(axis=1)
    n = ch.shape[0]
    peak = float(np.max(np.abs(ch)))
    tp = float(np.max(np.abs(signal.resample_poly(ch, 4, 1, axis=0))))
    integ, m_max = loudness(x, sr)
    clips = int(np.sum(np.abs(ch) >= CLIP_LEVEL))
    dc = float(np.max(np.abs(ch.mean(axis=0))))
    spec = np.abs(np.fft.rfft(mono * np.hanning(n))) ** 2
    freqs = np.fft.rfftfreq(n, 1.0 / sr)
    centroid = float((freqs * spec).sum() / spec.sum()) if spec.sum() > 0 else 0.0
    # Share of energy below 200 Hz: phone and tablet speakers reproduce little of it.
    low_share = float(spec[freqs < 200].sum() / spec.sum()) if spec.sum() > 0 else 0.0
    # Envelope in 1 ms frames: attack = time from 10 % to 90 % of the envelope maximum.
    env = frame_rms(mono, sr, 1.0)
    emax = float(env.max())
    pk_i = int(np.argmax(env))
    above10 = np.nonzero(env[: pk_i + 1] >= 0.1 * emax)[0]
    above90 = np.nonzero(env[: pk_i + 1] >= 0.9 * emax)[0]
    attack_ms = float(above90[0] - above10[0]) if above10.size and above90.size else 0.0
    # Active region: first to last sample above -60 dBFS (absolute).
    thr = 10 ** (SILENCE_DBFS / 20)
    loud = np.nonzero(np.max(np.abs(ch), axis=1) > thr)[0]
    head_s = float(loud[0] / sr) if loud.size else float(n / sr)
    tail_s = float((n - 1 - loud[-1]) / sr) if loud.size else float(n / sr)
    # Noise floor: 10th percentile of 20 ms RMS frames inside the active region.
    if loud.size:
        act = mono[loud[0] : loud[-1] + 1]
        fr = frame_rms(act, sr, 20.0)
        floor_db = db(float(np.percentile(fr, 10)))
    else:
        floor_db = -150.0
    end_db = db(float(np.sqrt(np.mean(mono[-int(0.01 * sr) :] ** 2))))
    start_db = db(float(np.sqrt(np.mean(mono[: int(0.01 * sr)] ** 2))))
    d1 = np.abs(np.diff(mono))
    seam = float(abs(mono[0] - mono[-1]) / (np.percentile(d1, 99) + 1e-12))
    return {
        "sampleRate": int(sr),
        "channels": int(ch.shape[1]),
        "durationS": round(n / sr, 3),
        "peakDbfs": round(db(peak), 2),
        "truePeakDbtp": round(db(tp), 2),
        "lufsIntegrated": round(integ, 1),
        "lufsMomentaryMax": round(m_max, 1),
        "clippedSamples": clips,
        "dcOffset": round(dc, 6),
        "spectralCentroidHz": int(round(centroid)),
        "below200HzShare": round(low_share, 2),
        "attackMs": round(attack_ms, 1),
        "crestDb": round(db(peak) - db(float(np.sqrt(np.mean(mono**2)))), 1),
        "noiseFloorDbfs": round(floor_db, 1),
        "headSilenceS": round(head_s, 3),
        "tailSilenceS": round(tail_s, 3),
        "startRmsDbfs": round(start_db, 1),
        "endRmsDbfs": round(end_db, 1),
        "loopSeamRatio": round(seam, 2),
    }


# Families the review brief puts in TEMP by default: synthetic body impacts, footsteps, ambience
# beds and music. Matched against the sound id.
DEFAULT_TEMP = (
    ("_Footstep", "synthetic footstep"),
    ("_Impact_", "synthetic body impact"),
    ("Pounce_Hit", "synthetic body impact"),
    ("Pounce_Land", "synthetic body impact"),
    ("ForcedDrop", "synthetic body impact"),
    ("Scarecrow_Tumble", "synthetic body impact"),
    ("_Bed", "ambience bed"),
    ("CrookedSuburb_Town", "ambience bed"),
    ("CrookedSuburb_Woods", "ambience bed"),
)


def classify(entry, files):
    """Objective-only verdict. REVIEW is the best any sound can get here."""
    reasons = []
    reject = []
    for f in files:
        m = f["metrics"]
        tag = Path(f["file"]).stem
        if m["clippedSamples"] > 0:
            reject.append(f"{tag}: {m['clippedSamples']} clipped samples")
        if m["truePeakDbtp"] > -1.0:
            reject.append(f"{tag}: true peak {m['truePeakDbtp']} dBTP > -1")
        if m["dcOffset"] > 0.005:
            reject.append(f"{tag}: DC offset {m['dcOffset']}")
        if not entry["loop"] and m["endRmsDbfs"] > -45.0:
            reject.append(f"{tag}: ends at {m['endRmsDbfs']} dBFS (truncated tail, will click)")
        if entry["loop"] and m["loopSeamRatio"] > 1.0:
            reject.append(f"{tag}: loop seam jump {m['loopSeamRatio']}x the 99th-pct sample step")
        if entry["category"] in ("UI", "SFX") and m["headSilenceS"] > 0.03:
            reasons.append(f"{tag}: {int(m['headSilenceS'] * 1000)} ms leading silence (late onset)")
    if entry["category"] == "UI":
        low = max(f["metrics"]["below200HzShare"] for f in files)
        if low > 0.4:
            reasons.append(f"{int(low * 100)}% of energy below 200 Hz (may vanish on phone speakers)")
    if len(files) > 1:
        lm = [f["metrics"]["lufsMomentaryMax"] for f in files]
        if max(lm) - min(lm) > 3.0:
            reasons.append(f"take loudness spread {max(lm) - min(lm):.1f} LU (> 3)")
    if reject:
        return "REJECT", reject + reasons
    for key, why in DEFAULT_TEMP:
        if key in entry["id"]:
            return "TEMP_AUDIO", [f"default TEMP family: {why}"] + reasons
    if entry["category"] == "Music":
        return "TEMP_AUDIO", ["default TEMP family: synthesised music"] + reasons
    if entry["review"] in ("TEMP", "REJECT") or entry["status"] == "PROTOTYPE":
        return "TEMP_AUDIO", [f"generator marked {entry['status']}/{entry['review']}"] + reasons
    if entry["review"] == "REVISE":
        return "TEMP_AUDIO", ["generator author marked REVISE"] + reasons
    return "REVIEW", ["objective checks pass; pending human listening"] + reasons


def sheet(items, out_png, title):
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    rows = len(items)
    fig, axes = plt.subplots(rows, 2, figsize=(11, 1.6 * rows), gridspec_kw={"width_ratios": [1, 2.4]})
    if rows == 1:
        axes = [axes]
    for (label, path, m), (ax_w, ax_s) in zip(items, axes):
        x, sr = sf.read(str(path), always_2d=True, dtype="float64")
        mono = x.mean(axis=1)
        t = np.arange(mono.size) / sr
        ax_w.plot(t, mono, lw=0.4, color="#333")
        ax_w.set_ylim(-1, 1)
        ax_w.set_title(label, fontsize=7, loc="left")
        ax_w.tick_params(labelsize=6)
        f, tt, sxx = signal.spectrogram(mono, sr, nperseg=1024, noverlap=896)
        ax_s.pcolormesh(tt, f, 10 * np.log10(sxx + 1e-12), shading="auto", vmin=-130, vmax=-40, cmap="magma")
        ax_s.set_yscale("symlog", linthresh=500)
        ax_s.set_ylim(40, sr / 2)
        ax_s.tick_params(labelsize=6)
        ax_s.set_title(
            f"{m['durationS']}s  TP {m['truePeakDbtp']} dBTP  M-max {m['lufsMomentaryMax']} LUFS  "
            f"centroid {m['spectralCentroidHz']} Hz  attack {m['attackMs']} ms",
            fontsize=7,
            loc="left",
        )
    fig.suptitle(title + "  (objective render; not a listening verdict)", fontsize=9)
    fig.tight_layout()
    out_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_png, dpi=90)
    plt.close(fig)


SHEETS = {
    "ui_core": [
        "SPK_UI_Hover_Subtle",
        "SPK_UI_Focus_Controller",
        "SPK_UI_Press_Primary",
        "SPK_UI_Press_Secondary",
        "SPK_UI_Back",
        "SPK_UI_Ready_Lock",
        "SPK_UI_Open_Panel",
        "SPK_UI_Close_Panel",
        "SPK_UI_Select",
    ],
    "mastery_progression": [
        "SPK_UI_Challenge_Progress",
        "SPK_UI_Challenge_Complete",
        "SPK_UI_Level_Up",
        "SPK_UI_Reward_Unlock",
        "SPK_MAP_CS_LanternIgnite",
        "SPK_AMB_Hub_DistantBell",
        "SPK_MAP_CS_BellStinger",
    ],
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("masters")
    ap.add_argument("manifest")
    ap.add_argument("out")
    ap.add_argument("--sheets", default=None)
    a = ap.parse_args()
    root = Path(a.masters)
    branch = json.loads(Path(a.manifest).read_text())
    result = []
    by_file = {}
    for e in branch["sounds"]:
        files = []
        for f in e["files"]:
            rel = f["file"].replace("audio/masters/", "")
            p = root / rel
            m = measure(p)
            files.append({"file": rel, "metrics": m})
            by_file[e["id"]] = by_file.get(e["id"]) or (p, m)
        cls, why = classify(e, files)
        result.append(
            {
                "id": e["id"],
                "event": e["event"],
                "group": e["category"],
                "folder": e["folder"],
                "loop": e["loop"],
                "generatorStatus": e["status"],
                "generatorVerdict": e["review"],
                "classification": cls,
                "reasons": why,
                "files": files,
            }
        )
        print(f"{e['id']:40s} {cls:11s} {'; '.join(why)[:110]}")
    Path(a.out).write_text(json.dumps({"sounds": result}, indent=1) + "\n", encoding="utf-8")
    if a.sheets:
        for name, ids in SHEETS.items():
            items = [(i, *by_file[i]) for i in ids if i in by_file]
            sheet(items, Path(a.sheets) / f"{name}.png", f"SPOOKSIDE audio review: {name}")


if __name__ == "__main__":
    main()
