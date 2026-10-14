"""Sound registry and render pipeline.

A recipe is a function `fn(v, rs) -> mono or stereo float array` registered with @sound(...).
Rendering is deterministic: the RNG seed comes from the sound id, version and variant index, so a
rebuild reproduces every master bit-for-bit (given the same numpy/scipy versions).

Loudness: each spec carries `target`, the momentary-max loudness (LUFS, 400 ms, dual-mono) for a
one-shot, or the integrated loudness for a loop/bed. The relative hierarchy of the whole set is
baked into the masters (docs/audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md §6), so a Sound at the
manifest's volumeBaseline plays at the intended balance. True peak never exceeds `peak_ceiling`
(default -3 dBTP, audio-brief §4); a gentle limiter takes up to 3 dB, beyond that gain drops and
the QA notes flag that the sound sits under its target.
"""

import hashlib
import zlib

import numpy as np
import soundfile as sf
from numba import njit

from . import SR
from . import dsp as d
from . import qa

REGISTRY = []

STATUSES = ("PROTOTYPE", "REVIEW", "APPROVED_FOR_UPLOAD", "NEEDS_REWORK")
VERDICTS = ("KEEP", "REVISE", "TEMP", "REJECT", None)
GROUPS = ("UI", "SFX", "Ambience", "Music")


def sound(sid, base=None, **spec):
    """Registers a recipe. `base` is a shared defaults dict that per-sound keywords override."""
    spec = {**(base or {}), **spec}

    def deco(fn):
        s = {
            "id": sid,
            "fn": fn,
            "version": 1,
            "variants": 1,
            "group": "SFX",
            "spatial": False,
            "loop": False,
            "pitch": [1.0, 1.0],
            "target": -24.0,
            "peak_ceiling": -3.0,
            "status": "PROTOTYPE",
            "verdict": None,
            "priority": "P0",
            "event": sid.replace("SPK_", ""),
            "notes": "",
            "channels": 1,
        }
        s.update(spec)
        assert s["status"] in STATUSES, sid
        assert s["verdict"] in VERDICTS, sid
        assert s["group"] in GROUPS, sid
        REGISTRY.append(s)
        return fn

    return deco


def seed_of(sid, version, v):
    return zlib.crc32(f"{sid}|v{version}|{v}".encode())


@njit(cache=True)
def _limit_gain(env, ceiling, release):
    g = np.ones(env.shape[0])
    cur = 1.0
    for i in range(env.shape[0]):
        need = ceiling / env[i] if env[i] > ceiling else 1.0
        if need < cur:
            cur = need
        else:
            cur = cur + (1.0 - cur) * release
            if cur > need:
                cur = need
        g[i] = cur
    return g


def limit(x, ceiling_db, release_ms=60.0, look_ms=1.5):
    """Look-ahead peak limiter (sample-peak with 0.3 dB margin for inter-sample peaks)."""
    s = qa.as_stereo(x)
    ceiling = 10 ** ((ceiling_db - 0.3) / 20)
    env = np.max(np.abs(s), axis=1)
    la = max(1, int(look_ms * SR / 1000))
    padded = np.concatenate([env, np.zeros(la)])
    look = np.max(np.lib.stride_tricks.sliding_window_view(padded, la + 1), axis=1)[: len(env)]
    g = _limit_gain(np.maximum(look, 1e-9), ceiling, 1 - np.exp(-1 / (release_ms * SR / 1000)))
    g = d.lp(g, 400, 1)
    g = np.minimum(g, 1.0)
    return x * (g if x.ndim == 1 else g[:, None])


def make_loop(x, loop_len, xfade):
    """Turns a render of loop_len + xfade seconds into a seamless loop of loop_len seconds."""
    n, c = d.n_of(loop_len), d.n_of(xfade)
    assert len(x) >= n + c, "render too short for loop"
    out = x[:n].copy()
    w = np.linspace(0, np.pi / 2, c)
    fi, fo = np.sin(w), np.cos(w)
    if x.ndim == 2:
        fi, fo = fi[:, None], fo[:, None]
    out[:c] = x[:c] * fi + x[n : n + c] * fo
    return out


def master(x, spec):
    loop = spec["loop"]
    if loop:
        # Circular DC removal: filter two periods and keep the second, so no seam step.
        n = len(x)
        x = d.dc_remove(np.concatenate([x, x], axis=0))[n:]
    else:
        x = d.dc_remove(x)
    if not loop:
        x = d.trim_silence(x, -75, 0.015)
        x = d.fade(x, 0.0004, min(0.02, len(x) / SR * 0.2))
    meas = qa.integrated(x) if loop else float(np.max(qa.momentary(x)))
    x = d.gain_db(x, spec["target"] - meas)
    tp = qa.true_peak_db(x)
    if tp > spec["peak_ceiling"]:
        over = tp - spec["peak_ceiling"]
        if over > 3.0:
            x = d.gain_db(x, -(over - 3.0))
        x = limit(x, spec["peak_ceiling"])
        tp = qa.true_peak_db(x)
        if tp > spec["peak_ceiling"]:
            x = d.gain_db(x, spec["peak_ceiling"] - tp - 0.05)
    if not loop:
        x = d.fade(x, 0.0, min(0.004, len(x) / SR * 0.1))
    return x


def file_name(spec, v):
    var = f"_{v + 1:02d}" if spec["variants"] > 1 else ""
    return f"{spec['id']}{var}_v{spec['version']:02d}.wav"


def render(spec, outdir):
    files = []
    for v in range(spec["variants"]):
        rs = np.random.default_rng(seed_of(spec["id"], spec["version"], v))
        x = np.asarray(spec["fn"](v, rs), dtype=float)
        x = master(x, spec)
        name = file_name(spec, v)
        path = outdir / spec["folder"] / name
        path.parent.mkdir(parents=True, exist_ok=True)
        sf.write(str(path), x.astype(np.float32), SR, subtype="PCM_24")
        y, _ = sf.read(str(path), always_2d=False)
        m = qa.analyse(y, spec["loop"])
        files.append(
            {
                "file": f"{spec['folder']}/{name}",
                "sha256": hashlib.sha256(path.read_bytes()).hexdigest()[:16],
                "metrics": m,
                "qa_flags": qa.flags(m, spec),
                "signal": y,
            }
        )
    return files
