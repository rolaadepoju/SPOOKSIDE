"""The SPOOKSIDE sonic material palette (docs/audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md §2).

A small set of synthesised materials that recur across every category so the game sounds
authored: paper, ink, wood, small bells, candle, soft glass, ceramic, cloth, leaves, bone-like
wood, brush, ghost air, warm thump, charm, plucked string, felt mallet and breath. Each function
returns a mono layer; recipes in tools/audio/sounds/ combine them.
"""

import numpy as np

from . import SR
from . import dsp as d

# ---------------------------------------------------------------------------------------------
# Paper and ink (the Ink Snap core)
# ---------------------------------------------------------------------------------------------


def paper_crack(rs, bright=1.0, tau=0.0035):
    """The 'snap' of a card edge: a 3-5 ms bright crack with a short papery body."""
    dur = 0.05
    crack = d.hp(d.white(dur, rs), 2200 * bright, 2) * d.env_exp(dur, tau, 0.0002)
    body = d.bp(d.white(dur, rs), 1100 * bright, 1.4) * d.env_exp(dur, tau * 3.5, 0.0004)
    return d.fade(d.lp(crack * 0.7 + body * 0.9, 9000, 2), 0.0, 0.012)


def paper_flick(rs, bright=1.0, size=1.0):
    """A card flicked or placed: crack + crinkle + a small card-on-wood body."""
    dur = 0.12 * size
    out = d.zeros(dur)
    out = d.place(out, paper_crack(rs, bright), 0.0)
    crinkle = d.crackle(0.03 * size, 380, rs, 2500 * bright, 7000, (0.0004, 0.0015))
    out = d.place(out, d.fade(d.lp(crinkle, 9000), 0.0, 0.004), 0.002, 0.35)
    card = d.thump(0.06 * size, 260 / size, 170 / size, 0.012 * size)
    out = d.place(out, card, 0.0, 0.35)
    return out


def paper_slide(rs, dur=0.12, f=2600, rate=55.0):
    """A card sliding over paper (focus, tab, shuffle)."""
    x = d.coloured(dur, rs, -1.5)
    x = d.svf(x, d.glide(f * 0.8, f * 1.15, dur), 0.9, "bp")
    x *= d.flutter(dur, rs, rate, 0.75)
    return x * d.env_ar(dur, dur * 0.35, dur * 0.6, 1.6)


def paper_flutter(rs, dur=0.4, f=2200, rate=28.0):
    """Pages or a paper charm fluttering in air (Witch, rewards)."""
    x = d.coloured(dur, rs, -2.0)
    x = d.svf(x, f * (1 + 0.25 * np.sin(2 * np.pi * rate * 0.17 * d.t_axis(dur))), 1.3, "bp")
    x *= d.flutter(dur, rs, rate, 0.9, 0.3) ** 1.5
    return x * d.env_ar(dur, dur * 0.25, dur * 0.7, 1.5)


def ink_plip(rs, f0=620.0, rise=1.55, dur=0.045, tau=0.011):
    """The ink droplet: a short upward-chirping 'plip' (a bubble's rising resonance).

    This is the signature colour of Ink Snap: something liquid landing inside the snap.
    """
    f = d.glide(f0, f0 * rise, dur)
    e = d.env_exp(dur, tau, 0.0012)
    x = d.sine(f, dur) * e + 0.18 * d.sine(f * 2, dur) * e**1.6
    return d.fade(d.lp(x, 4500, 2), 0.0, dur * 0.3)


def stamp(rs, size=1.0, wood=1.0):
    """A rubber stamp pressed onto paper on a wooden desk: thump + wood body + paper contact."""
    dur = 0.18 * size
    low = d.thump(dur, 190 / size, 95 / size, 0.028 * size)
    f = 330 / size
    body = d.modal([f, f * 2.63, f * 4.4], [1.0, 0.45, 0.2], [0.022 * size, 0.01, 0.006], dur, rs)
    contact = d.bp(d.white(dur, rs), 2100, 1.0) * d.env_exp(dur, 0.004, 0.0003)
    return low * 0.9 + body * 0.55 * wood + contact * 0.35


# ---------------------------------------------------------------------------------------------
# Struck materials (modal)
# ---------------------------------------------------------------------------------------------


def contact(rs, f=2500, tau=0.0015, q=0.9):
    dur = max(0.02, tau * 12)
    return d.fade(d.bp(d.white(dur, rs), f, q) * d.env_exp(dur, tau, 0.0002), 0.0, dur * 0.3)


def wood_knock(rs, f=520.0, hollow=1.0, dur=0.25, hard=1.0):
    """A knuckle or mallet on a wooden board. hollow > 1 rings longer (box, door)."""
    ratios = [1.0, 2.42, 3.91, 5.6]
    amps = [1.0, 0.5 * hard, 0.28 * hard, 0.12 * hard]
    taus = [0.045 * hollow, 0.022 * hollow, 0.012, 0.007]
    jit = rs.uniform(0.985, 1.015, len(ratios))
    x = d.modal([f * r * j for r, j in zip(ratios, jit)], amps, taus, dur, rs)
    return x + 0.25 * hard * d.fit(contact(rs, 2800, 0.0012), dur)


def woodblock(rs, f=880.0, dur=0.3, hard=1.0):
    """A tuned temple/wood block: more pitch, still dry (countdown ticks)."""
    x = d.modal([f, f * 2.71, f * 4.62], [1.0, 0.32 * hard, 0.12 * hard], [0.06, 0.025, 0.012], dur, rs)
    return x + 0.18 * hard * d.fit(contact(rs, 3200, 0.0009), dur)


def bone_clack(rs, f=1650.0, dur=0.08, hard=1.0):
    """Two carved bone-like wooden pieces knocking: very dry, high, short (Skeleton)."""
    ratios = [1.0, 2.2, 3.4, 4.9]
    jit = rs.uniform(0.97, 1.03, len(ratios))
    x = d.modal([f * r * j for r, j in zip(ratios, jit)], [1.0, 0.6, 0.3, 0.15], [0.012, 0.007, 0.0045, 0.003], dur, rs)
    return x + 0.4 * hard * d.fit(contact(rs, 3600, 0.0007, 1.2), dur)


def small_bell(rs, f=1180.0, dur=1.4, crooked=5.0, soft=1.0):
    """A small, slightly crooked hand bell. `crooked` detunes mode pairs for a slow warm beat."""
    ratios = [1.0, 2.04, 2.74, 3.93, 5.42]
    amps = [1.0, 0.42 / soft, 0.33 / soft, 0.14 / soft, 0.06 / soft]
    taus = [0.9, 0.55, 0.38, 0.2, 0.11]
    scale = dur / 1.4
    x = d.modal([f * r for r in ratios], amps, [t * scale for t in taus], dur, rs, 0.0008, crooked)
    x += 0.08 * d.fit(contact(rs, 3000, 0.001), dur)
    return d.lp(x, 7500, 2)


def glass(rs, f=1400.0, dur=1.0, soft=1.0):
    """Soft glass (a felt mallet on a jar): airy, pure, beating gently."""
    ratios = [1.0, 2.32, 4.25, 6.63]
    amps = [1.0, 0.35 / soft, 0.12 / soft, 0.04 / soft]
    scale = dur / 1.0
    x = d.modal([f * r for r in ratios], amps, [0.65 * scale, 0.3 * scale, 0.14, 0.07], dur, rs, 0.003, 3.0)
    return d.lp(x, 8000, 2)


def ceramic(rs, f=1050.0, dur=0.35):
    """A small ceramic tap (cup, tile): short, slightly gritty."""
    ratios = [1.0, 1.48, 2.13, 2.9, 3.7]
    x = d.modal([f * r for r in ratios], [1.0, 0.7, 0.45, 0.25, 0.12], [0.12, 0.08, 0.05, 0.035, 0.025], dur, rs)
    return x + 0.3 * d.fit(contact(rs, 4200, 0.0008), dur)


def charm(rs, f=3100.0, dur=0.45):
    """A tiny metal charm: bright but filtered so it never stings."""
    ratios = [1.0, 2.58, 4.12, 5.9]
    x = d.modal([f * r for r in ratios], [1.0, 0.4, 0.15, 0.06], [0.28, 0.14, 0.07, 0.04], dur, rs, 0.0005, 4.0)
    return d.lp(x, 8500, 2)


def mallet(rs, freq, dur=0.9, hard=0.5, detune=4.0):
    """Felt mallet on a wooden bar (marimba-ish), softly detuned."""
    ratios = [1.0, 3.93, 9.2]
    tau0 = min(0.9, 180.0 / freq)
    amps = [1.0, 0.25 * hard, 0.06 * hard]
    x = d.modal([freq * r for r in ratios], amps, [tau0, tau0 * 0.25, tau0 * 0.08], dur, rs, 0.002, detune)
    x += 0.04 * hard * d.fit(contact(rs, 1800, 0.002), dur)
    return x


def pluck(rs, freq, dur=1.0, bright=0.45, decay=0.995, detune=3.0):
    """A plucked, slightly detuned string pair (pizzicato colour)."""
    a = d.pluck(freq, dur, rs, decay, bright)
    b = d.pluck(freq * 2 ** (detune / 1200), dur, rs, decay, bright * 0.8)
    x = (a + b * 0.8) * d.env_ar(dur, 0.001, dur, 1.0, 0)
    return d.lp(d.hp(x, freq * 0.6, 1), 6000, 2)


def breath_tone(rs, freq, dur=0.8, breathy=0.35, vib=0.004):
    """A woodwind-ish breath tone: soft partials, a breath layer, gentle vibrato."""
    t = d.t_axis(dur)
    f = freq * (1 + vib * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / 0.25, 0, 1))
    tone = d.sine(f, dur) + 0.22 * d.sine(f * 2, dur) + 0.08 * d.sine(f * 3, dur)
    air = d.bp(d.coloured(dur, rs, -1.0), freq * 2.0, 2.5) * breathy * 2
    env = d.env_ar(dur, min(0.09, dur * 0.3), dur * 0.6, 1.4, dur * 0.1)
    return (tone + air) * env


# ---------------------------------------------------------------------------------------------
# Air, fire, cloth, foliage
# ---------------------------------------------------------------------------------------------


def candle_fwoomp(rs, dur=0.4, peak=2200.0, low=1.0):
    """A candle or lantern catching: filtered air that opens then settles, a warm low bump."""
    x = d.coloured(dur, rs, -2.5)
    fc = d.env_points(dur, [(0, 160), (dur * 0.18, peak), (dur * 0.5, peak * 0.45), (dur, 300)], "log")
    x = d.svf(x, fc, 0.9, "lp")
    x *= d.env_ar(dur, dur * 0.15, dur * 0.8, 1.6)
    bump = d.thump(dur, 95, 60, dur * 0.25) * low * 0.6
    sp = d.crackle(dur, 40, rs, 1500, 4500, (0.0005, 0.002)) * d.env_ar(dur, dur * 0.2, dur * 0.7, 1.2)
    return x + bump + 0.25 * sp


def candle_crackle(rs, dur, rate=18.0, f_lo=900, f_hi=3800, density_env=None):
    """A wick crackling: sparse warm pops."""
    return d.crackle(dur, rate, rs, f_lo, f_hi, (0.0006, 0.0035), density_env)


def flame_bed(rs, dur, level=1.0):
    """The breathy roar under a flame, very soft."""
    x = d.coloured(dur, rs, -4.0)
    x = d.lp(d.hp(x, 120, 2), 1100, 2)
    return x * d.flutter(dur, rs, 9.0, 0.5) * level


def swish(rs, dur=0.28, f0=900.0, f1=3200.0, f2=1500.0, bristle=0.6, q=1.1):
    """A broom or brush swept through air: filter sweep plus a bristly grain."""
    fc = d.env_points(dur, [(0, f0), (dur * 0.45, f1), (dur, f2)], "log")
    x = d.svf(d.coloured(dur, rs, -1.5), fc, q, "bp")
    x *= 1 - bristle + bristle * d.flutter(dur, rs, 240, 0.9, 0.0)
    return x * d.env_ar(dur, dur * 0.42, dur * 0.58, 1.8)


def whoosh(rs, dur=0.4, fmin=350.0, fmax=1800.0, peak_at=0.5, q=0.8, slope=-2.0):
    """Air moving past: a Doppler-ish swell of band-passed noise."""
    tp = dur * peak_at
    fc = d.env_points(dur, [(0, fmin), (tp, fmax), (dur, fmin * 0.8)], "log")
    x = d.svf(d.coloured(dur, rs, slope), fc, q, "bp")
    env = d.env_points(dur, [(0, 0), (tp, 1), (dur, 0)])
    return x * env**1.6


def cloth(rs, dur=0.25, f=1100.0, rate=16.0):
    """Cloth or fur moving: soft, low, a little rustle."""
    x = d.lp(d.hp(d.coloured(dur, rs, -2.0), 200, 1), f, 2)
    x *= d.flutter(dur, rs, rate, 0.7)
    return x * d.env_ar(dur, dur * 0.3, dur * 0.7, 1.5)


def leaves(rs, dur=0.6, rate=600.0, density_env=None, f_lo=1800, f_hi=7500):
    """Dry leaves: a dense, quiet crackle over a breath of noise."""
    crk = d.crackle(dur, rate, rs, f_lo, f_hi, (0.0003, 0.0012), density_env, 0.9)
    bed = d.bp(d.white(dur, rs), 3500, 0.7) * 0.06
    x = crk + bed
    if density_env is not None:
        # Level follows density too: thinning the clicks alone leaves a few loud ones at the end.
        x *= np.interp(d.t_axis(dur), np.linspace(0, dur, len(density_env)), density_env)
    return d.lp(x, 9000, 2)


def gust(rs, dur=1.5, f0=380.0, f1=900.0, q=2.2, whistle=0.25):
    """A gust of wind: brown-ish body plus a resonant whistle that wanders."""
    t = d.t_axis(dur)
    wander = 1 + 0.15 * np.sin(2 * np.pi * 0.7 * t + rs.uniform(0, 6)) + 0.07 * np.sin(2 * np.pi * 1.9 * t)
    fc = d.env_points(dur, [(0, f0), (dur * 0.5, f1), (dur, f0 * 0.9)], "log") * wander
    base = d.coloured(dur, rs, -4.5)
    body = d.lp(base, 700, 2)
    wh = d.svf(d.coloured(dur, rs, -2.0), fc, q * 3, "bp") * whistle
    env = d.env_points(dur, [(0, 0), (dur * 0.45, 1), (dur, 0)]) ** 1.3
    return (body + wh) * env


def ghost_air(rs, dur=0.8, f_from=(330, 800), f_to=(300, 650), vib=0.0):
    """Airy spectral breath with vowel formants gliding ('oo' -> 'uu'). Never a voice."""
    x = d.coloured(dur, rs, -1.0)
    f1 = d.glide(f_from[0], f_to[0], dur)
    f2 = d.glide(f_from[1], f_to[1], dur)
    out = d.svf(x, f1, 5.0, "bp") + 0.7 * d.svf(x, f2, 6.0, "bp")
    out += 0.25 * d.hp(x, 4000, 2) * 0.3
    return out


def creak(rs, dur=0.7, rate0=45.0, rate1=18.0, f=420.0):
    """A wood creak: stick-slip pulses whose rate drifts, exciting a few wood modes."""
    n = d.n_of(dur)
    rate = d.glide(rate0, rate1, dur) * (1 + 0.08 * d.lp(rs.standard_normal(n), 6, 1) * 10)
    ph = np.cumsum(rate) / SR
    pulses = np.zeros(n)
    idx = np.where(np.diff(np.floor(ph)) > 0)[0]
    pulses[idx] = rs.uniform(0.5, 1.0, len(idx))
    body = d.resonate(pulses, [f, f * 1.93, f * 3.1, f * 4.7], [0.02, 0.012, 0.008, 0.005], [1.0, 0.6, 0.35, 0.2])
    return body * d.env_ar(dur, dur * 0.25, dur * 0.6, 1.3, dur * 0.15)


def cricket(rs, dur=0.3, f=4300.0, pulses=4, pulse_len=0.012, gap=0.018):
    """One cricket chirp: a few short sine pulses, softened."""
    out = d.zeros(dur)
    for i in range(pulses):
        p = d.sine(f * rs.uniform(0.995, 1.005), pulse_len) * np.hanning(d.n_of(pulse_len))
        out = d.place(out, p, i * (pulse_len + gap))
    return d.lp(out, 6000, 2)


def warm_thump(rs, f0=120.0, f1=52.0, tau=0.07, dur=0.3):
    return d.thump(dur, f0, f1, tau, 0.08, rs)


# ---------------------------------------------------------------------------------------------
# Shared space: the 'storybook room'
# ---------------------------------------------------------------------------------------------

_ROOMS = {}


def room_ir(kind="storybook"):
    """Fixed, shared impulse responses so every cue sits in the same authored space."""
    if kind not in _ROOMS:
        rs = np.random.default_rng({"storybook": 7, "hall": 11, "night": 13, "night_st": 17}[kind])
        if kind == "storybook":
            _ROOMS[kind] = d.reverb_ir(0.42, rs, predelay=0.005, damp=5200)
        elif kind == "hall":
            _ROOMS[kind] = d.reverb_ir(1.1, rs, predelay=0.012, damp=4200)
        elif kind == "night":
            _ROOMS[kind] = d.reverb_ir(1.6, rs, predelay=0.02, damp=3200)
        else:
            _ROOMS[kind] = d.reverb_ir(1.8, rs, predelay=0.025, damp=3000, stereo=True)
    return _ROOMS[kind]


def room(x, wet=0.12, kind="storybook"):
    return d.convolve(x, room_ir(kind), wet)


# ---------------------------------------------------------------------------------------------
# Ink Snap (shared by UI, score, Ready, rewards, impacts)
# ---------------------------------------------------------------------------------------------


def ink_snap(rs, weight=1.0, pitch=1.0, plip=0.35, crack=0.55, low_cut=110.0):
    """The SPOOKSIDE Ink Snap: a card-edge crack, a stamp landing, then a drop of ink.

    weight scales the stamp body (button press ~0.4, Ready ~1.0, impacts 1.3+); pitch moves the
    whole gesture; plip sets how much 'ink' is heard. Layers are offset by a few ms so the snap
    reads as one handmade gesture rather than a single synthetic click.
    """
    body = stamp(rs, size=1.0 / (0.75 + 0.25 * pitch), wood=0.8 + 0.4 * weight)
    x = d.mix(
        (paper_crack(rs, bright=pitch), 0.0, crack),
        (body, 0.0015, 0.8 * weight),
        (ink_plip(rs, f0=560 * pitch * rs.uniform(0.98, 1.02), rise=1.5), 0.011, plip),
    )
    return d.hp(x, low_cut, 2)


# ---------------------------------------------------------------------------------------------
# Pitch helpers. SPOOKSIDE's UI home key is D; Lydian (#4) for wonder, Dorian for mischief.
# ---------------------------------------------------------------------------------------------

_NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name):
    """'D5' -> 587.33, 'G#4' -> 415.30, 'Bb3' -> 233.08."""
    letter, rest = name[0], name[1:]
    acc = 0
    while rest and rest[0] in "#b":
        acc += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    midi = 12 * (int(rest) + 1) + _NOTE[letter] + acc
    return 440.0 * 2 ** ((midi - 69) / 12)


# ---------------------------------------------------------------------------------------------
# The pumpkin (Keep the Pumpkin's own voice: hollow gourd + the candle inside)
# ---------------------------------------------------------------------------------------------


def gourd(rs, f=205.0, dur=0.5, hard=1.0, cavity=1.0):
    """A hollow pumpkin knocked or landing: damped shell modes, a cavity 'boomph', fibrous contact."""
    ratios = [1.0, 1.62, 2.31, 2.95, 3.84, 5.1]
    jit = rs.uniform(0.98, 1.02, len(ratios))
    amps = [0.8, 0.7, 0.6 * hard, 0.5 * hard, 0.38 * hard, 0.25 * hard]
    taus = [0.09, 0.06, 0.04, 0.03, 0.02, 0.012]
    shell = d.modal([f * r * j for r, j in zip(ratios, jit)], amps, taus, dur, rs, 0.001)
    # The rind: a short mid-range knock so the pumpkin still reads on a phone speaker.
    rind = d.modal([f * 4.4 * jit[0], f * 6.9 * jit[1], f * 9.6], [0.55, 0.4, 0.2], [0.016, 0.01, 0.006], dur, rs)
    boom = d.thump(dur, f * 0.72, f * 0.55, 0.06) * 0.6 * cavity
    fib = d.lp(d.bp(d.white(0.05, rs), 1700, 0.8), 3500, 2) * d.env_exp(0.05, 0.007, 0.0005)
    x = d.mix((shell, 0, 0.8), (rind, 0, 0.7 * hard), (boom, 0, 1.0), (d.fade(fib, 0, 0.01), 0, 0.6 * hard))
    return d.hp(x, 60, 2)


def roll(rs, dur=0.8, f=205.0, start_rate=14.0, end_rate=5.0):
    """A pumpkin skittering to rest: decaying, slowing bonks over a soft rolling rumble."""
    out = d.zeros(dur)
    t, rate, amp = 0.0, start_rate, 1.0
    while t < dur * 0.85:
        out = d.place(out, gourd(rs, f * rs.uniform(0.95, 1.06), 0.18, 1.0, 0.4), t, amp * 0.5)
        frac = t / dur
        rate = start_rate * (1 - frac) + end_rate * frac
        t += (1 / rate) * rs.uniform(0.8, 1.25)
        amp *= 0.82
    rum = d.lp(d.coloured(dur, rs, -5), 350, 2) * d.env_ar(dur, 0.03, dur * 0.9, 1.5) * 0.25
    return d.mix((out, 0, 1.0), (rum, 0, 1.0))


def ratchet(rs, dur=0.16, rate=34.0, f=1450.0):
    """A wooden ratchet: rapid dry clicks (the steal)."""
    out = d.zeros(dur + 0.05)
    t = 0.0
    while t < dur:
        out = d.place(out, bone_clack(rs, f * rs.uniform(0.96, 1.04), 0.04, 0.8), t, rs.uniform(0.7, 1.0))
        t += 1 / rate
    return out


def sizzle(rs, dur, level=1.0, bright=1.0):
    """A burning fuse: hissing, fluttering noise (kept below 8 kHz so it never stings)."""
    x = d.bp(d.white(dur, rs), 3800 * bright, 0.9)
    x *= d.flutter(dur, rs, 60, 0.85, 0.2) ** 2
    return d.lp(x, 7500, 2) * level


def town_bell(rs, f=hz("D4"), dur=3.5, soft=1.0, crooked=3.0, bright=1.0):
    """A crooked town bell: hum, prime, minor-third tierce, quint, nominal and upper partials.

    The minor-third tierce is what makes a real church bell sound faintly sour; here it is the
    'crooked' colour of the Crooked Suburb's bell tower. Kept soft-struck and low-passed.
    """
    ratios = [0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166]
    b = bright
    amps = [0.6 / b, 0.8, 0.55, 0.3 * b, 0.7 * b / soft, 0.25 * b / soft, 0.2 * b / soft, 0.15 * b / soft, 0.08 * b / soft]
    s = dur / 3.5
    taus = [2.6 * s, 1.8 * s, 1.3 * s, 0.9 * s, 0.8 * s, 0.45 * s, 0.4 * s, 0.3 * s, 0.18 * s]
    x = d.modal([f * r for r in ratios], amps, taus, dur, rs, 0.002, crooked, 0.35)
    strike = d.lp(d.bp(d.white(0.06, rs), 1800, 0.8), 4000, 2) * d.env_exp(0.06, 0.008, 0.0005)
    return d.lp(d.mix((x, 0, 1.0), (d.fade(strike, 0, 0.02), 0, 0.15)), 6500, 2)


def chord(rs, notes, kind="pluck", dur=1.2, spread=0.018, gain=1.0, **kw):
    """Strums or rolls a chord (notes as names), with a slight human spread between notes."""
    fn = {"pluck": pluck, "mallet": mallet, "bell": small_bell, "glass": glass}[kind]
    layers = []
    for i, n in enumerate(notes):
        layers.append((fn(rs, hz(n), dur, **kw), i * spread + rs.uniform(0, 0.004), gain / (1 + 0.15 * i)))
    return d.mix(*layers)


# ---------------------------------------------------------------------------------------------
# Monster materials
# ---------------------------------------------------------------------------------------------


def scrape(rs, dur=0.12, f=2000.0, rate=140.0, q=1.6):
    """A claw dragging on wood: band-passed friction with jittery stick-slip."""
    x = d.bp(d.white(dur, rs), f, q)
    x *= d.flutter(dur, rs, rate, 0.95, 0.0) ** 2.5
    return d.fade(x * d.env_ar(dur, dur * 0.15, dur * 0.85, 1.5), 0.0, 0.008)


def rake(rs, n=3, gap=0.045, f=2300.0):
    """Claw rakes: a few quick scrapes, each a touch higher (the red slash shards)."""
    return d.mix(*[(scrape(rs, 0.07, f * (1 + 0.08 * i), 160, 1.8), i * gap, 1.0 - 0.15 * i) for i in range(n)])


# The Skeleton's 'bone xylophone': five crooked pitches (D-Dorian-ish, slightly off).
BONE_NOTES = [1180.0, 1330.0, 1495.0, 1760.0, 1990.0]


def bone_note(rs, i=None, hard=1.0):
    f = BONE_NOTES[rs.integers(0, len(BONE_NOTES)) if i is None else i] * rs.uniform(0.985, 1.015)
    tone = d.modal([f, f * 3.0, f * 5.6], [1.0, 0.28, 0.08], [0.05, 0.018, 0.007], 0.18, rs)
    return d.mix((tone, 0, 0.6), (bone_clack(rs, f * 1.35, 0.06, hard), 0, 0.7))


def clatter(rs, dur=0.3, count=18, spread=1.0, accelerate=False):
    """Pieces scattering (or, accelerate=True, flying back together): bone notes and clacks."""
    times = np.sort(rs.uniform(0, 1, count)) ** (0.5 if not accelerate else 2.2)
    if accelerate:
        times = 1 - times[::-1]
    out = d.zeros(dur + 0.2)
    for k, t in enumerate(times):
        amp = (1 - 0.5 * t) if not accelerate else (0.5 + 0.5 * t)
        out = d.place(out, bone_note(rs, None, rs.uniform(0.6, 1.0)), t * dur * spread, amp * rs.uniform(0.6, 1.0))
    return out


def taffy(rs, dur=0.35, f0=420.0, f1=760.0, wobble=7.0):
    """A taffy stretch in soft glass: glassy partials gliding together with a rubbery wobble."""
    t = d.t_axis(dur)
    depth = 0.012 * (t / dur) ** 1.5
    traj = d.env_points(dur, [(0, f0), (dur * 0.75, f1), (dur, f1 * 1.02)], "log") * (1 + depth * np.sin(2 * np.pi * wobble * t))
    tone = np.zeros_like(t)
    for r, a in ((1.0, 1.0), (2.32, 0.35), (4.25, 0.1)):
        tone += a * d.sine(traj * r, dur)
    env = d.env_points(dur, [(0, 0), (0.03, 1), (dur * 0.8, 0.8), (dur, 0)]) ** 1.2
    return d.lp(tone * env, 6000, 2)
