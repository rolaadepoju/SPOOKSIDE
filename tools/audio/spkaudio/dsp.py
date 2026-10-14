"""DSP primitives for the SPOOKSIDE sound set.

Everything is mono float64 at 48 kHz unless a function says otherwise; stereo is (n, 2). Nothing
here reads a sample from disk: every sound is synthesised, so the set has no third-party audio.
"""

import numpy as np
from numba import njit
from scipy import signal

from . import SR

# ---------------------------------------------------------------------------------------------
# Buffers and envelopes
# ---------------------------------------------------------------------------------------------


def n_of(dur):
    return max(1, int(round(dur * SR)))


def t_axis(dur):
    return np.arange(n_of(dur)) / SR


def zeros(dur, ch=1):
    return np.zeros(n_of(dur)) if ch == 1 else np.zeros((n_of(dur), ch))


TRUNCATIONS = []


def place(buf, x, at, gain=1.0):
    """Adds x into buf starting at `at` seconds, growing buf if needed. Returns the buffer.

    A layer that does not end in silence would click where it stops: that is recorded in
    TRUNCATIONS (the build prints it) and the layer gets a 6 ms safety fade.
    """
    if len(x) > 32:
        pk = np.max(np.abs(x)) + 1e-12
        if np.max(np.abs(x[-8:])) > pk * 10 ** (-54 / 20):
            import traceback

            fr = [f for f in traceback.extract_stack() if "/sounds/" in f.filename or "materials" in f.filename]
            TRUNCATIONS.append(f"{fr[-1].filename.split('/')[-1]}:{fr[-1].lineno}" if fr else "?")
            x = fade(x, 0.0, 0.006)
    start = int(round(at * SR))
    end = start + len(x)
    if end > len(buf):
        grow = np.zeros((end - len(buf),) + buf.shape[1:])
        buf = np.concatenate([buf, grow])
    buf[start:end] += x * gain
    return buf


def mix(*layers):
    """mix((x, at, gain), ...) -> one buffer long enough for every layer."""
    out = np.zeros(1)
    for x, at, gain in layers:
        out = place(out, x, at, gain)
    return out


def env_exp(dur, tau, attack=0.0008):
    """Exponential decay with a short raised-cosine attack (no click)."""
    t = t_axis(dur)
    e = np.exp(-t / max(tau, 1e-5))
    if attack > 0:
        na = min(len(t), n_of(attack))
        e[:na] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, na))
    return e


def env_ar(dur, attack, release, curve=2.0, hold=0.0):
    """Attack-hold-release with power curves. Total length = dur."""
    n = n_of(dur)
    na, nh = n_of(attack), n_of(hold)
    nr = max(1, n - na - nh)
    a = np.linspace(0, 1, na) ** curve
    h = np.ones(nh)
    r = (1 - np.linspace(0, 1, nr)) ** curve
    e = np.concatenate([a, h, r])
    return e[:n] if len(e) >= n else np.pad(e, (0, n - len(e)))


def env_points(dur, points, shape="lin"):
    """Breakpoint envelope: points = [(t, value), ...] in seconds."""
    t = t_axis(dur)
    ts = np.array([p[0] for p in points])
    vs = np.array([p[1] for p in points])
    if shape == "log":
        vs = np.log(np.maximum(vs, 1e-6))
        return np.exp(np.interp(t, ts, vs))
    return np.interp(t, ts, vs)


def fade(x, fin=0.002, fout=0.01):
    x = x.copy()
    nin, nout = min(len(x), n_of(fin)), min(len(x), n_of(fout))
    if nin > 1:
        w = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, nin))
        x[:nin] = (x[:nin].T * w).T
    if nout > 1:
        w = 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, nout))
        x[-nout:] = (x[-nout:].T * w).T
    return x


def fit(x, dur):
    n = n_of(dur)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros((n - len(x),) + x.shape[1:])])


# ---------------------------------------------------------------------------------------------
# Noise and oscillators
# ---------------------------------------------------------------------------------------------


def white(dur, rs):
    return rs.standard_normal(n_of(dur))


def coloured(dur, rs, slope_db_oct=-3.0):
    """Noise with a spectral slope (-3 pink, -6 brown-ish), unit RMS."""
    n = n_of(dur)
    spec = np.fft.rfft(rs.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    spec *= (f / 1000.0) ** (slope_db_oct / 6.0206)
    x = np.fft.irfft(spec, n)
    return x / (np.sqrt(np.mean(x**2)) + 1e-12)


def phase_of(freq, n):
    freq = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    return 2 * np.pi * np.cumsum(freq) / SR


def sine(freq, dur, phase=0.0):
    return np.sin(phase_of(freq, n_of(dur)) + phase)


def glide(f0, f1, dur, curve="exp"):
    """Frequency trajectory array from f0 to f1."""
    n = n_of(dur)
    if curve == "exp":
        return f0 * (f1 / f0) ** np.linspace(0, 1, n)
    return np.linspace(f0, f1, n)


def triangle(freq, dur):
    ph = phase_of(freq, n_of(dur)) / (2 * np.pi)
    return 2 * np.abs(2 * (ph - np.floor(ph + 0.5))) - 1


# ---------------------------------------------------------------------------------------------
# Static filters
# ---------------------------------------------------------------------------------------------


def _sos(kind, f, order=2, q=None):
    f = np.clip(f, 10, SR * 0.49)
    if kind == "bp":
        bw = f / (q or 1.0)
        lo, hi = max(10, f - bw / 2), min(SR * 0.49, f + bw / 2)
        return signal.butter(order, [lo, hi], btype="bandpass", fs=SR, output="sos")
    return signal.butter(order, f, btype={"lp": "lowpass", "hp": "highpass"}[kind], fs=SR, output="sos")


def lp(x, f, order=2):
    return signal.sosfilt(_sos("lp", f, order), x, axis=0)


def hp(x, f, order=2):
    return signal.sosfilt(_sos("hp", f, order), x, axis=0)


def bp(x, f, q=1.0, order=2):
    return signal.sosfilt(_sos("bp", f, order, q), x, axis=0)


def _rbj(kind, f, q, gain_db):
    a_ = 10 ** (gain_db / 40)
    w = 2 * np.pi * f / SR
    cw, sw = np.cos(w), np.sin(w)
    alpha = sw / (2 * q)
    if kind == "peak":
        b = [1 + alpha * a_, -2 * cw, 1 - alpha * a_]
        a = [1 + alpha / a_, -2 * cw, 1 - alpha / a_]
    elif kind == "lowshelf":
        sq = 2 * np.sqrt(a_) * alpha
        b = [a_ * ((a_ + 1) - (a_ - 1) * cw + sq), 2 * a_ * ((a_ - 1) - (a_ + 1) * cw), a_ * ((a_ + 1) - (a_ - 1) * cw - sq)]
        a = [(a_ + 1) + (a_ - 1) * cw + sq, -2 * ((a_ - 1) + (a_ + 1) * cw), (a_ + 1) + (a_ - 1) * cw - sq]
    elif kind == "highshelf":
        sq = 2 * np.sqrt(a_) * alpha
        b = [a_ * ((a_ + 1) + (a_ - 1) * cw + sq), -2 * a_ * ((a_ - 1) + (a_ + 1) * cw), a_ * ((a_ + 1) + (a_ - 1) * cw - sq)]
        a = [(a_ + 1) - (a_ - 1) * cw + sq, 2 * ((a_ - 1) - (a_ + 1) * cw), (a_ + 1) - (a_ - 1) * cw - sq]
    else:
        raise ValueError(kind)
    return np.array(b) / a[0], np.array(a) / a[0]


def eq(x, kind, f, gain_db, q=0.8):
    b, a = _rbj(kind, f, q, gain_db)
    return signal.lfilter(b, a, x, axis=0)


# ---------------------------------------------------------------------------------------------
# Time-varying state-variable filter (Simper / Cytomic TPT form, stable under modulation)
# ---------------------------------------------------------------------------------------------


@njit(cache=True)
def _svf_kernel(x, fc, q, mode, sr):
    n = x.shape[0]
    y = np.zeros(n)
    ic1 = 0.0
    ic2 = 0.0
    for i in range(n):
        g = np.tan(np.pi * min(fc[i], sr * 0.45) / sr)
        k = 1.0 / q[i]
        a1 = 1.0 / (1.0 + g * (g + k))
        a2 = g * a1
        a3 = g * a2
        v3 = x[i] - ic2
        v1 = a1 * ic1 + a2 * v3
        v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2.0 * v1 - ic1
        ic2 = 2.0 * v2 - ic2
        if mode == 0:
            y[i] = v2
        elif mode == 1:
            y[i] = v1 * k
        else:
            y[i] = x[i] - k * v1 - v2
    return y


def svf(x, fc, q=0.7, mode="lp"):
    """Time-varying filter. fc and q may be scalars or per-sample arrays. 'bp' is unity-peak."""
    n = len(x)
    fc = np.ascontiguousarray(np.broadcast_to(np.asarray(fc, float), (n,)))
    q = np.ascontiguousarray(np.broadcast_to(np.asarray(q, float), (n,)))
    m = {"lp": 0, "bp": 1, "hp": 2}[mode]
    if x.ndim == 2:
        return np.stack([_svf_kernel(np.ascontiguousarray(x[:, c]), fc, q, m, SR) for c in range(x.shape[1])], 1)
    return _svf_kernel(np.ascontiguousarray(x, dtype=float), fc, q, m, SR)


# ---------------------------------------------------------------------------------------------
# Physical-ish models
# ---------------------------------------------------------------------------------------------


def modal(freqs, amps, taus, dur, rs=None, attack=0.0006, detune_cents=0.0, beat=0.3):
    """Sum of exponentially damped sinusoids (struck wood, bell, glass, ceramic, bone).

    `detune_cents` adds a second, slightly detuned partner per mode (amplitude `beat`) for a
    shallow slow beat (warmth, 'crooked' bells). The last 20% is tapered so a layer never stops
    while still ringing. Phases are random when rs is given, so variants differ at sample level.
    """
    t = t_axis(dur)
    out = np.zeros_like(t)
    for i, (f, a, tau) in enumerate(zip(freqs, amps, taus)):
        if f >= SR * 0.45 or a == 0:
            continue
        ph = rs.uniform(0, 2 * np.pi) if rs is not None else 0.0
        e = np.exp(-t / tau)
        if detune_cents:
            f2 = f * 2 ** (detune_cents * (1 if i % 2 == 0 else -1) / 1200)
            out += a * e * (np.sin(2 * np.pi * f * t + ph) + beat * np.sin(2 * np.pi * f2 * t + ph * 1.7)) / (1 + beat)
        else:
            out += a * e * np.sin(2 * np.pi * f * t + ph)
    if attack > 0:
        na = n_of(attack)
        out[:na] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, na))
    return fade(out, 0.0, dur * 0.2)


def resonate(exc, freqs, taus, gains=None):
    """Excites a bank of two-pole resonators with an excitation signal (mallet/contact colour)."""
    out = np.zeros(len(exc))
    gains = gains if gains is not None else [1.0] * len(freqs)
    for f, tau, g in zip(freqs, taus, gains):
        if f >= SR * 0.45:
            continue
        r = np.exp(-1.0 / (tau * SR))
        w = 2 * np.pi * f / SR
        a = [1.0, -2 * r * np.cos(w), r * r]
        b = [(1 - r * r) * np.sin(w)]
        out += g * signal.lfilter(b, a, exc)
    return fade(out, 0.0, len(out) / SR * 0.15)


def pluck(freq, dur, rs, decay=0.996, bright=0.5, pick=0.003):
    """Karplus-Strong string with fractional-delay tuning. bright 0..1 shapes the pick noise."""
    n = n_of(dur)
    period = SR / freq
    nd = int(np.floor(period - 0.5 - 0.1))
    d = period - 0.5 - nd
    c = (1 - d) / (1 + d)
    burst = rs.uniform(-1, 1, max(nd, 4))
    burst = lp(burst, 800 + 9000 * bright, 1)
    exc = np.zeros(n)
    exc[: len(burst)] = burst * np.hanning(len(burst) * 2)[len(burst):] ** 0.3
    g = decay
    a = np.zeros(nd + 3)
    a[0], a[1] = 1.0, c
    a[nd] += -0.5 * g * c
    a[nd + 1] += -0.5 * g * (1 + c)
    a[nd + 2] += -0.5 * g
    y = signal.lfilter([1.0, c], a, exc)
    return y / (np.max(np.abs(y)) + 1e-12)


def noise_burst(dur, rs, f_center, q, tau, attack=0.0005, slope=0.0):
    x = coloured(dur, rs, slope) if slope else white(dur, rs)
    return fade(bp(x, f_center, q) * env_exp(dur, tau, attack), 0.0, dur * 0.2)


def crackle(dur, rate, rs, f_lo=1200, f_hi=5000, tau=(0.0006, 0.004), density_env=None, amp_spread=0.7):
    """Sparse Poisson clicks, each a tiny resonant ping: candle wick, dry leaves, paper crinkle."""
    n = n_of(dur)
    out = np.zeros(n)
    expected = rate * dur
    count = rs.poisson(max(expected, 0.0))
    if count == 0:
        return out
    times = np.sort(rs.uniform(0, dur, count))
    if density_env is not None:
        keep = rs.uniform(0, 1, count) < np.interp(times, np.linspace(0, dur, len(density_env)), density_env)
        times = times[keep]
    for tt in times:
        f = np.exp(rs.uniform(np.log(f_lo), np.log(f_hi)))
        ta = rs.uniform(*tau)
        ln = min(n_of(ta * 7), n)
        tt_ = np.arange(ln) / SR
        click = np.sin(2 * np.pi * f * tt_ + rs.uniform(0, 6.28)) * np.exp(-tt_ / ta)
        click += 0.5 * rs.standard_normal(ln) * np.exp(-tt_ / (ta * 0.4))
        amp = np.exp(-rs.exponential(amp_spread))
        i = int(tt * SR)
        seg = min(ln, n - i)
        out[i : i + seg] += amp * click[:seg]
    return fade(out, 0.0, min(0.012, dur * 0.2))


def flutter(dur, rs, rate=30.0, depth=0.8, smooth=0.6):
    """Random amplitude modulation (paper flutter, bristles, cloth)."""
    n = n_of(dur)
    k = max(2, int(dur * rate) + 2)
    pts = rs.uniform(1 - depth, 1, k)
    m = np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)
    if smooth:
        m = lp(m, rate * (1 + smooth), 1)
    return np.clip(m, 0, None)


def breath(dur, rs, formants=((350, 6), (900, 8)), slope=-3.0):
    """Breathy noise through vowel-ish formants (ghost air, woodwind breath)."""
    x = coloured(dur, rs, slope)
    out = np.zeros_like(x)
    for f, q in formants:
        out += bp(x, f, q)
    return out


def thump(dur, f0, f1, tau, click=0.15, rs=None):
    """A warm low thump with pitch drop; soft click on top."""
    e = env_exp(dur, tau, 0.0015)
    x = sine(glide(f0, f1, dur), dur) * e
    if click and rs is not None:
        x += click * noise_burst(dur, rs, 1800, 0.8, 0.003)
    return fade(x, 0.0, dur * 0.2)


# ---------------------------------------------------------------------------------------------
# Space, colour and stereo
# ---------------------------------------------------------------------------------------------


def reverb_ir(rt60, rs, dur=None, predelay=0.006, damp=4500, stereo=False, early=6):
    """Synthetic small-room IR: decaying noise that darkens over time, plus a few early taps."""
    dur = dur or rt60 * 1.2
    n = n_of(dur)
    ch = 2 if stereo else 1
    t = np.arange(n) / SR
    decay = np.exp(-6.91 * t / rt60)
    irs = []
    for c in range(ch):
        x = rs.standard_normal(n) * decay
        dark = svf(x, damp * np.exp(-t / (rt60 * 0.6)) + 400, 0.6, "lp")
        nd = n_of(predelay)
        ir = np.concatenate([np.zeros(nd), dark])[:n]
        for _ in range(early):
            i = nd + int(rs.uniform(0.001, 0.03) * SR)
            if i < n:
                ir[i] += rs.uniform(0.3, 0.8) * rs.choice([-1, 1])
        irs.append(ir / np.sqrt(np.sum(ir**2)))
    return np.stack(irs, 1) if stereo else irs[0]


def convolve(x, ir, wet=0.15, dry=1.0):
    """Mono x with mono IR -> mono; mono x with stereo IR -> stereo."""
    if ir.ndim == 1:
        w = signal.fftconvolve(x, ir)
        out = np.zeros(len(w))
        out[: len(x)] += dry * x
        return out + wet * w
    w = np.stack([signal.fftconvolve(x, ir[:, c]) for c in range(2)], 1)
    out = np.zeros_like(w)
    out[: len(x), 0] += dry * x
    out[: len(x), 1] += dry * x
    return out + wet * w


def softclip(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def pan(x, p):
    """Equal-power pan, p in -1..1 -> stereo."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], 1)


def to_stereo(x):
    return np.stack([x, x], 1) if x.ndim == 1 else x


def pitch_shift_resample(x, ratio):
    """Varispeed (pitch and length together), like Roblox PlaybackSpeed."""
    n = int(round(len(x) / ratio))
    return signal.resample(x, n, axis=0) if n > 0 else x


# ---------------------------------------------------------------------------------------------
# Mastering helpers
# ---------------------------------------------------------------------------------------------


def peak_db(x):
    return 20 * np.log10(np.max(np.abs(x)) + 1e-12)


def gain_db(x, db):
    return x * 10 ** (db / 20)


def dc_remove(x):
    return hp(x - np.mean(x, axis=0), 18, 2)


def trim_silence(x, thresh_db=-72, keep_tail=0.02):
    """Trims trailing near-silence (keeps a short tail) so files end cleanly."""
    mag = np.max(np.abs(x), axis=1) if x.ndim == 2 else np.abs(x)
    thr = 10 ** (thresh_db / 20) * np.max(mag)
    idx = np.where(mag > thr)[0]
    if len(idx) == 0:
        return x
    end = min(len(x), idx[-1] + n_of(keep_tail))
    return x[:end]
