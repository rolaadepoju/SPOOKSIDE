"""Objective audio QA: level, loudness, DC, clipping, spectrum balance and loop seams.

Loudness follows ITU-R BS.1770 K-weighting (48 kHz coefficients). Mono files are measured as
dual-mono, the way Roblox plays a mono Sound on two speakers, so mono SFX and stereo beds are on
the same scale. These numbers are measurements, not a listening test.
"""

import numpy as np
from scipy import signal

from . import SR

_K1 = ([1.53512485958697, -2.69169618940638, 1.19839281085285], [1.0, -1.69065929318241, 0.73248077421585])
_K2 = ([1.0, -2.0, 1.0], [1.0, -1.99004745483398, 0.99007225036621])

BANDS = [(20, 150), (150, 500), (500, 4000), (4000, 10000), (10000, 24000)]
BAND_NAMES = ["sub_low", "low_mid", "phone", "presence", "air"]


def as_stereo(x):
    return np.stack([x, x], 1) if x.ndim == 1 else x


def k_weight(x):
    y = signal.lfilter(*_K1, x, axis=0)
    return signal.lfilter(*_K2, y, axis=0)


def momentary(x, step=0.01, win=0.4):
    """Momentary loudness series (LUFS) over 400 ms windows; pads short sounds with silence."""
    s = as_stereo(x)
    n_win = int(win * SR)
    if len(s) < n_win:
        s = np.concatenate([s, np.zeros((n_win - len(s), 2))])
    kw = k_weight(s) ** 2
    csum = np.concatenate([np.zeros((1, 2)), np.cumsum(kw, axis=0)])
    hop = int(step * SR)
    starts = np.arange(0, len(s) - n_win + 1, hop)
    ms = (csum[starts + n_win] - csum[starts]) / n_win
    return -0.691 + 10 * np.log10(np.sum(ms, axis=1) + 1e-15)


def integrated(x):
    """BS.1770 integrated loudness with absolute (-70) and relative (-10 LU) gating."""
    s = as_stereo(x)
    if len(s) < int(0.4 * SR):
        return float(np.max(momentary(x)))
    m = momentary(s, step=0.1)
    m = m[m > -70]
    if len(m) == 0:
        return -70.0
    lin = 10 ** ((m + 0.691) / 10)
    rel = -0.691 + 10 * np.log10(np.mean(lin)) - 10
    g = lin[m > rel]
    return float(-0.691 + 10 * np.log10(np.mean(g)))


def true_peak_db(x):
    s = as_stereo(x)
    up = signal.resample_poly(s, 4, 1, axis=0)
    return float(20 * np.log10(np.max(np.abs(up)) + 1e-12))


def band_energy(x):
    mono = np.mean(as_stereo(x), axis=1)
    f, p = signal.welch(mono, SR, nperseg=min(4096, max(256, len(mono))))
    tot = np.sum(p) + 1e-20
    out = {}
    for (lo, hi), name in zip(BANDS, BAND_NAMES):
        out[name] = float(np.sum(p[(f >= lo) & (f < hi)]) / tot)
    out["centroid_hz"] = float(np.sum(f * p) / tot)
    return out


def loop_seam(x):
    """How audible the wrap from last sample to first is, judged against the loop itself.

    jump_pct: percentile of the wrap step among all sample-to-sample steps (information).
    local_jump: wrap step / mean step within 2 ms of the seam (≈1 continuous; > 4 a splice).
    hf_pct: percentile of >9 kHz energy in the 10 ms straddling the seam among every 10 ms window
    of the loop played twice (clean ≲ 99.5). A click is broadband and an outlier there; crickets,
    leaves and crackle sit below ~7 kHz in this set, so they do not trip it.
    spec_db: band-energy difference between the last and first 0.5 s (information only; rhythmic
    loops legitimately differ).
    """
    s = as_stereo(x)
    steps = np.max(np.abs(np.diff(s, axis=0)), axis=1)
    wrap = np.max(np.abs(s[0] - s[-1]))
    jump_pct = float(100 * np.mean(steps < wrap))
    # Local continuity: the wrap step against the steps within 2 ms either side of it.
    k = int(0.002 * SR)
    near = np.concatenate([steps[-k:], steps[:k]])
    local_jump = float(wrap / (np.mean(near) + 1e-12))
    # Clicks are broadband; content (crickets, leaves, crackle) lives below ~7 kHz in this set.
    hpf = signal.butter(4, 9000, "highpass", fs=SR, output="sos")
    two = signal.sosfilt(hpf, np.concatenate([s, s]), axis=0)
    e = np.sum(two**2, axis=1)
    w, hop = int(0.01 * SR), int(0.005 * SR)
    cs = np.concatenate([[0], np.cumsum(e)])
    starts = np.arange(len(s) // 2, len(s) + len(s) // 2 - w, hop)
    wins = cs[starts + w] - cs[starts]
    seam = cs[len(s) + w // 2] - cs[len(s) - w // 2]
    hf_pct = float(100 * np.mean(wins < seam))
    q = int(0.5 * SR)
    a, b = band_energy(s[-q:]), band_energy(s[:q])
    spec = max(abs(10 * np.log10((a[k] + 1e-9) / (b[k] + 1e-9))) for k in BAND_NAMES[1:4])
    return {
        "jump_pct": round(jump_pct, 2),
        "local_jump": round(local_jump, 2),
        "hf_pct": round(hf_pct, 1),
        "spec_db": round(float(spec), 2),
    }


def analyse(x, loop=False):
    s = as_stereo(x)
    peak = float(20 * np.log10(np.max(np.abs(s)) + 1e-12))
    mag = np.max(np.abs(s), axis=1)
    thr = np.max(mag) * 10 ** (-50 / 20)
    active = np.where(mag > thr)[0]
    lead_ms = float(active[0] / SR * 1000) if len(active) else 0.0
    rms = float(10 * np.log10(np.mean(s**2) + 1e-20))
    act = s[active[0] : active[-1] + 1] if len(active) else s
    m = momentary(x)
    res = {
        "duration_s": round(len(s) / SR, 3),
        "channels": 1 if x.ndim == 1 else x.shape[1],
        "peak_dbfs": round(peak, 2),
        "true_peak_dbtp": round(true_peak_db(x), 2),
        "rms_dbfs": round(rms, 2),
        "crest_db": round(peak - float(10 * np.log10(np.mean(act**2) + 1e-20)), 1),
        "lufs_m_max": round(float(np.max(m)), 1),
        "lufs_i": round(integrated(x), 1) if len(s) >= SR else None,
        "dc_offset": float(f"{np.max(np.abs(np.mean(s, axis=0))):.2e}"),
        "clipped_samples": int(np.sum(np.abs(s) >= 0.999)),
        "lead_silence_ms": round(lead_ms, 1),
        "end_level_dbfs": round(float(20 * np.log10(np.max(np.abs(s[-int(0.002 * SR) :])) + 1e-12)), 1),
    }
    res.update({k: round(v, 3) if k != "centroid_hz" else round(v) for k, v in band_energy(x).items()})
    if x.ndim == 2:
        mid, side = (s[:, 0] + s[:, 1]) / 2, (s[:, 0] - s[:, 1]) / 2
        res["stereo_corr"] = round(float(np.corrcoef(s[:, 0], s[:, 1])[0, 1]), 3)
        res["side_mid_db"] = round(float(10 * np.log10((np.mean(side**2) + 1e-20) / (np.mean(mid**2) + 1e-20))), 1)
    if loop:
        res["loop"] = loop_seam(x)
    return res


def flags(metrics, spec):
    """Human-readable QA problems for one rendered file against its spec."""
    out = []
    if metrics["clipped_samples"]:
        out.append("clipping")
    if metrics["true_peak_dbtp"] > spec.get("peak_ceiling", -3.0) + 0.5:
        out.append(f"true peak {metrics['true_peak_dbtp']} dBTP over ceiling")
    if metrics["dc_offset"] > 1e-3:
        out.append("dc offset")
    if not spec.get("loop") and metrics["end_level_dbfs"] > -60:
        out.append(f"tail not clean ({metrics['end_level_dbfs']} dBFS at end)")
    if metrics["lead_silence_ms"] > 15 and not spec.get("loop") and not spec.get("allow_lead"):
        out.append(f"{metrics['lead_silence_ms']} ms leading silence")
    if spec.get("phone_min") and metrics["phone"] < spec["phone_min"]:
        out.append(f"phone band {metrics['phone']:.2f} < {spec['phone_min']}")
    if spec.get("loop"):
        lp = metrics["loop"]
        # A splice click is both locally discontinuous and a broadband outlier; content that merely
        # happens to sit on the seam (a crackle, a chirp) is continuous.
        if lp["local_jump"] > 4 or (lp["hf_pct"] > 99.5 and lp["local_jump"] > 2):
            out.append(f"loop seam {lp}")
    if metrics.get("stereo_corr") is not None:
        if metrics["stereo_corr"] < -0.1:
            out.append("stereo out of phase")
        elif metrics["stereo_corr"] < 0.25:
            out.append(f"stereo too wide (L/R corr {metrics['stereo_corr']})")
    return out
