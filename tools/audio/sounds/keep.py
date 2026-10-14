"""P0 Keep the Pumpkin, including the three-stage Lit Fuse and the burst.

The pumpkin has two voices that every cue reuses: the hollow gourd (materials.gourd) and the
candle inside it (fwoomp, crackle, flame). Hooks: docs/audio/AUDIO_EVENT_MAP_V1.md §2.
"""

import numpy as np

from spkaudio import dsp as d
from spkaudio import materials as m
from spkaudio.registry import make_loop, sound

hz = m.hz
K3 = {"group": "SFX", "folder": "keep", "spatial": True, "rolloff": "pumpkin"}
K2 = {"group": "SFX", "folder": "keep", "spatial": False}


def _room(x, wet=0.08):
    return d.lp(m.room(x, wet), 11000, 2)


@sound("SPK_KEEP_Pumpkin_Appear", K3, status="REVIEW", verdict="KEEP", target=-20.0,
       notes="Pumpkin spawns / the intro beat's pumpkin_cue (t=3.0): the candle inside catches, "
       "two crooked bell notes, the gourd settles. Also fills the CrookedSuburb Audio slot pumpkin_cue.")
def appear(v, rs):
    fw = m.candle_fwoomp(rs, 0.7, 2600, 0.5)
    b1 = m.small_bell(rs, hz("A5"), 1.4, 6.0, 1.3)
    b2 = m.small_bell(rs, hz("D6"), 1.4, 6.0, 1.5)
    settle = m.gourd(rs, 215, 0.4, 0.6)
    sp = m.candle_crackle(rs, 1.0, 22, density_env=np.linspace(1, 0, 8))
    x = d.mix((fw, 0, 0.8), (b1, 0.14, 0.22), (b2, 0.3, 0.2), (settle, 0.05, 0.5), (sp, 0.1, 0.25))
    return _room(x, 0.1)


@sound("SPK_KEEP_Pickup", K3, variants=3, pitch=[0.96, 1.04], verdict="TEMP", status="PROTOTYPE", target=-21.0,
       notes="Grab or recovery (PossessionTracker gain 'grab'/'recovery'): a soft gourd thunk into "
       "arms, cloth, and a short candle fwoomp (audio-brief GP-01). TEMP: a modal gourd is a stand-in; record real pumpkin Foley (hands on rind, lifts).")
def pickup(v, rs):
    th = m.gourd(rs, 225 * [1, 1.04, 0.97][v], 0.35, 0.6, 0.9)
    fw = m.candle_fwoomp(rs, 0.3, 2000, 0.3)
    cl = m.cloth(rs, 0.18, 1400, 18)
    x = d.mix((cl, 0, 0.5), (th, 0.02, 0.8), (fw, 0.03, 0.55))
    return _room(d.hp(x, 70, 2))


@sound("SPK_KEEP_Carry_Start", K2, status="REVIEW", verdict="KEEP", target=-25.0,
       notes="LOCAL carrier only, 2D, layered on Pickup: 'it's yours' — a plucked D4-A4 and an ink plip.")
def carry_start(v, rs):
    p1 = m.pluck(rs, hz("D4"), 0.6, 0.45)
    p2 = m.pluck(rs, hz("A4"), 0.8, 0.5)
    plip = m.ink_plip(rs, 640, 1.5)
    return _room(d.mix((p1, 0, 0.5), (p2, 0.07, 0.55), (plip, 0.075, 0.25)), 0.1)


def _glow(rs, dur):
    t = d.t_axis(dur)
    tone = np.zeros_like(t)
    for f, a in ((hz("D5"), 1.0), (hz("A5"), 0.5), (hz("D6"), 0.22)):
        tone += a * np.sin(2 * np.pi * f * t + rs.uniform(0, 6)) * (0.75 + 0.25 * np.sin(2 * np.pi * 0.25 * t * (1 + f / 2000)))
    air = d.bp(d.coloured(dur, rs, -1.0), 1200, 1.2) * 0.35
    return (tone * 0.5 + air) * (0.8 + 0.2 * d.flutter(dur, rs, 3, 0.6))


@sound("SPK_KEEP_Carry_Loop_Subtle", K3, loop=True, status="REVIEW", verdict="REVISE", target=-38.0,
       notes="Loop, on the pumpkin for the whole carry: the carved-light glow, a quiet glass shimmer "
       "on D/A so others can locate the carrier. Lit Fuse stage loops layer over it. 6.0 s. REVISE: "
       "a sustained sine shimmer risks reading as a hum over long carries; test at game volume.")
def carry_loop(v, rs):
    L, X = 6.0, 0.5
    x = _glow(rs, L + X)
    return make_loop(d.lp(x, 6000, 2), L, X)


@sound("SPK_KEEP_QuickThrow", K3, variants=2, pitch=[0.96, 1.04], status="REVIEW", verdict="KEEP", target=-22.0,
       notes="Throw with charge < 0.6: a quick swish and a light snap. Short and high so it is "
       "clearly the opposite of the heavy release.")
def quick_throw(v, rs):
    sw = m.swish(rs, 0.2, 900, 3600, 1800, 0.3, 1.0)
    snap = m.ink_snap(rs, 0.4, 1.15, 0.0, 0.5, 250)
    cl = m.cloth(rs, 0.1, 1800, 25)
    return _room(d.mix((cl, 0, 0.4), (snap, 0.02, 0.6), (sw, 0.015, 0.9)), 0.05)


@sound("SPK_KEEP_HeavyThrow_Charge", K3, status="REVIEW", verdict="REVISE", target=-26.0,
       notes="Starts on charge press (attr chg). Wood tension and candle rise for 0.8 s "
       "(THROW_CHARGE_TIME); a soft 'armed' knock at 0.48 s marks the heavy threshold (charge 0.6). "
       "Holds quietly to 1.6 s. Stop it on release. REVISE: the synthesised wood-creak layer is the "
       "least proven texture; a recorded creak would be stronger.")
def heavy_charge(v, rs):
    dur = 1.6
    cr = m.creak(rs, 0.85, 22, 60, 380)
    rise = d.svf(d.coloured(dur, rs, -2.0), d.env_points(dur, [(0, 300), (0.8, 2400), (dur, 2000)], "log"), 2.0, "bp")
    rise *= d.env_points(dur, [(0, 0.05), (0.8, 1.0), (1.2, 0.55), (dur, 0.0)])
    flame = m.flame_bed(rs, dur, 1.0) * d.env_points(dur, [(0, 0.2), (0.8, 1.0), (dur, 0.0)])
    armed = d.mix(
        (m.ink_snap(rs, 0.5, 1.1, 0.6, 0.5, 300), 0, 0.8),
        (m.woodblock(rs, hz("A5"), 0.25, 0.7), 0.002, 0.35),
    )
    # Duck the riser around the threshold so the 'armed' mark reads as its own event.
    duck = d.env_points(dur, [(0, 1), (0.46, 1), (0.48, 0.45), (0.62, 1), (dur, 1)])
    x = d.mix((cr * duck[: len(cr)], 0, 0.35), (rise * duck, 0, 0.45), (flame * duck, 0, 0.5), (armed, 0.48, 1.0))
    return d.hp(x, 90, 2)


@sound("SPK_KEEP_HeavyThrow_Release", K3, status="REVIEW", verdict="KEEP", target=-18.0,
       notes="Throw with charge >= 0.6 (CHARGED_THROW): a deep swing, a heavy snap and the candle "
       "roaring as the pumpkin leaves.")
def heavy_release(v, rs):
    sw = m.whoosh(rs, 0.42, 280, 1500, 0.35, 0.9, -3.0)
    snap = m.ink_snap(rs, 1.1, 0.85, 0.3, 0.6, 70)
    fw = m.candle_fwoomp(rs, 0.5, 2000, 0.6)
    x = d.mix((snap, 0, 0.9), (sw, 0.0, 1.0), (fw, 0.02, 0.5))
    return _room(x, 0.06)


@sound("SPK_KEEP_Impact_Light", K3, variants=3, pitch=[0.95, 1.05], rolloff="impact", verdict="TEMP", status="PROTOTYPE", target=-22.0,
       notes="Thrown pumpkin lands or bumps something without a heavy hit: a gourd bonk and a dirt/leaf scuff. TEMP: synthesised gourd; record real pumpkins dropped on grass, dirt and boards.")
def impact_light(v, rs):
    b = m.gourd(rs, 200 * [1, 1.06, 0.95][v], 0.45, 1.2, 0.6)
    sc = m.leaves(rs, 0.18, 900, np.linspace(1, 0, 6), 1500, 6000)
    return _room(d.mix((b, 0, 1.0), (sc, 0.005, 1.4)), 0.05)


@sound("SPK_KEEP_Impact_Heavy", K3, variants=2, pitch=[0.97, 1.03], rolloff="impact", verdict="TEMP", status="PROTOTYPE", target=-17.5,
       notes="Heavy thrown hit on a player (THROWN_HEAVY_CHARGE; victim hTier 2). The gameplay Ink "
       "Snap: heavy stamp, gourd bonk, a low thump, the candle guttering. Lines up with hit-stop 0.12 s. TEMP: synthesised gourd under the Ink Snap; needs real pumpkin impact Foley.")
def impact_heavy(v, rs):
    b = m.gourd(rs, 185 * [1, 0.95][v], 0.6, 1.4, 0.8)
    snap = m.ink_snap(rs, 1.2, 0.9, 0.55, 1.0, 90)
    th = m.warm_thump(rs, 110, 45, 0.09, 0.4)
    gut = m.candle_fwoomp(rs, 0.45, 1400, 0.0) * d.env_points(0.45, [(0, 1), (0.45, 0.3)])
    sc = m.leaves(rs, 0.25, 700, np.linspace(1, 0, 6), 1500, 6000)
    x = d.mix((snap, 0, 0.9), (b, 0.002, 0.9), (th, 0, 0.35), (gut, 0.05, 0.35), (sc, 0.01, 1.0))
    return _room(x, 0.07)


@sound("SPK_KEEP_ForcedDrop", K3, verdict="TEMP", status="PROTOTYPE", target=-19.0,
       notes="Release reason 'forcedDrop' (heavy hit knocks it loose): a hollow bonk and a "
       "skittering roll (audio-brief GP-03). TEMP: needs a recorded pumpkin bounce-and-roll.")
def forced_drop(v, rs):
    b = m.gourd(rs, 195, 0.5, 1.4, 0.7)
    r = m.roll(rs, 0.9, 205, 15, 5)
    sk = m.leaves(rs, 0.8, 500, [1, 0.8, 0.6, 0.3, 0.1, 0], 1500, 6000)
    pop = m.paper_crack(rs, 0.8)
    return _room(d.mix((pop, 0, 0.5), (b, 0, 0.9), (r, 0.12, 0.6), (sk, 0.1, 0.8)), 0.06)


@sound("SPK_KEEP_Regrab_SamePlayer", K3, status="REVIEW", verdict="KEEP", target=-22.0,
       notes="LitFuse HolderChange 'restored' (same player within FUSE_PERSIST 3 s): the fuse "
       "flicks back alight; a rising crackle tells them the heat was kept.")
def regrab(v, rs):
    fl = m.candle_fwoomp(rs, 0.25, 3000, 0.2)
    cr = m.candle_crackle(rs, 0.4, 60, density_env=[0.2, 1, 1, 0.6, 0.2])
    th = m.gourd(rs, 240, 0.3, 0.5, 0.7)
    sz = m.sizzle(rs, 0.35, 1.0) * d.env_ar(0.35, 0.12, 0.23, 1.5)
    return _room(d.mix((th, 0, 0.5), (fl, 0.01, 0.6), (cr, 0.03, 0.45), (sz, 0.06, 0.25)), 0.06)


@sound("SPK_KEEP_NewCarrier", K3, variants=2, pitch=[0.97, 1.03], status="REVIEW", verdict="KEEP", target=-17.0,
       notes="Steal (PossessionTracker gain 'steal', carrier changes to another player): a sharp "
       "wooden ratchet and a whoosh that must cut through the scrum (audio-brief GP-02).")
def new_carrier(v, rs):
    rt = m.ratchet(rs, 0.15, 34 + 3 * v, 1500)
    sw = m.whoosh(rs, 0.3, 600, 2600, 0.4, 1.0)
    snap = m.ink_snap(rs, 0.8, 1.0, 0.35, 0.6, 120)
    return _room(d.mix((rt, 0, 0.7), (sw, 0.0, 0.6), (snap, 0.15, 0.8)), 0.05)


@sound("SPK_KEEP_ScoreTick_Subtle", K2, variants=4, pitch=[0.98, 1.02], status="REVIEW", verdict="KEEP", target=-35.0,
       notes="LOCAL carrier, each whole point scored (rate-limit 1/s). An ember pop in a soft "
       "ceramic tick. Very quiet: the carrier hears it every second.")
def score_tick(v, rs):
    tk = m.ceramic(rs, 1250 * [1, 1.03, 0.98, 1.05][v], 0.18)
    em = m.candle_crackle(rs, 0.05, 80)
    plip = m.ink_plip(rs, 900, 1.3, 0.035, 0.008)
    return _room(d.hp(d.mix((tk, 0, 0.5), (em, 0.002, 0.4), (plip, 0.004, 0.25)), 400, 2), 0.05)


@sound("SPK_KEEP_LeaderChange", K2, status="REVIEW", verdict="KEEP", target=-21.0,
       notes="LOCAL player takes the lead (derived from MatchState.Scores order), over "
       "SPK_UI_Leader_Change: the candle catches and a plucked D-A-D rises with a crooked bell.")
def leader_change(v, rs):
    fw = m.candle_fwoomp(rs, 0.4, 2600, 0.2)
    seq = [m.pluck(rs, hz(n), 0.9, 0.5) for n in ("D4", "A4", "D5")]
    bell = m.small_bell(rs, hz("A5"), 1.2, 7.0, 1.4)
    x = d.mix((fw, 0, 0.45), (seq[0], 0.02, 0.4), (seq[1], 0.1, 0.4), (seq[2], 0.18, 0.5), (bell, 0.185, 0.18))
    return _room(x, 0.12)


@sound("SPK_KEEP_LeaderLost", K2, status="REVIEW", verdict="KEEP", target=-27.0, priority="P0",
       notes="LOCAL player loses the lead: a soft falling A4-F4 pluck. Informative, never a sad trombone.")
def leader_lost(v, rs):
    p1 = m.pluck(rs, hz("A4"), 0.6, 0.35)
    p2 = m.pluck(rs, hz("F4"), 0.8, 0.3)
    return _room(d.mix((p1, 0, 0.5), (p2, 0.11, 0.5)), 0.1)


# --- Lit Fuse ---------------------------------------------------------------------------------

FUSE = {
    # stage: loop seconds, pulse Hz (L * rate is whole), crackle/s, flame cutoff, sizzle, tension
    1: (4.0, 1.5, 14, 900, 0.0, 0.0),
    2: (3.0, 2.0, 34, 1500, 0.35, 0.5),
    3: (2.0, 3.0, 70, 2400, 0.8, 1.0),
}


def _pulse(rs, stage):
    p = m.gourd(rs, 150 + 15 * stage, 0.3, 0.15 + 0.18 * stage, 1.4)
    glow = m.candle_fwoomp(rs, 0.28, 900 + 400 * stage, 0.0)
    return d.mix((p, 0, 0.8), (glow, 0, 0.35 + 0.1 * stage))


def fuse_engine(rs, stage):
    L, rate, crk, fc, sz, ten = FUSE[stage]
    X = 0.25
    n = d.n_of(L)
    # Perfectly periodic pulse layer: identical pulse every beat, wrapped around the loop end.
    # Beats sit half a beat in, so the loop point falls in the quiet between two pulses.
    beat = _pulse(rs, stage)
    pulses = np.zeros(n + len(beat) + d.n_of(1 / rate))
    for k in range(int(round(L * rate))):
        i = int(round((k + 0.5) * n / (L * rate)))
        pulses[i : i + len(beat)] += beat * (1.0 if k % 2 == 0 else 0.85)
    wrapped = pulses[:n].copy()
    tail = pulses[n:]
    wrapped[: len(tail)] += tail[: n]
    # Noise layers, crossfaded into a loop.
    T = L + X
    t = d.t_axis(T)
    pulse_env = 0.75 + 0.25 * np.cos(2 * np.pi * rate * t) ** 2
    flame = d.lp(m.flame_bed(rs, T, 1.0), fc, 2) * pulse_env
    crackle = m.candle_crackle(rs, T, crk, 900, 3800 + 500 * stage)
    hiss = m.sizzle(rs, T, sz, 0.9 + 0.1 * stage)
    layers = flame * 0.9 + crackle * (0.5 + 0.12 * stage) + hiss
    if ten:
        wob = 1 + (0.004 + 0.01 * (stage == 3)) * np.sin(2 * np.pi * (5.0 + stage) * t)
        tone = _sustain(rs, hz("D4"), T, wob)
        if stage == 3:
            tone += 0.7 * _sustain(rs, hz("G#4"), T, wob[::-1])
            whistle = d.svf(d.coloured(T, rs, -1.0), 1250 * wob * (1 + 0.05 * np.sin(2 * np.pi * 0.5 * t)), 18.0, "bp")
            tone += whistle * 1.2
        layers = layers + tone * 0.13 * ten
    noise_loop = make_loop(layers, L, X)
    return noise_loop + wrapped * 0.9


def _sustain(rs, f, dur, wob):
    t = d.t_axis(dur)
    ff = f * wob
    tone = d.sine(ff, dur) + 0.3 * d.sine(ff * 2, dur) + 0.12 * d.sine(ff * 3, dur)
    air = d.bp(d.coloured(dur, rs, -1.0), f * 2, 3.0) * 0.6
    return (tone + air) * (0.85 + 0.15 * np.sin(2 * np.pi * 0.5 * t))


@sound("SPK_KEEP_LitFuse_Stage1", K3, loop=True, status="REVIEW", verdict="KEEP", target=-31.0,
       notes="Loop while fuse stage = 1 (heat >= 0.02). Warm flicker, sparse crackle, a soft gourd "
       "'heartbeat' at 1.5 Hz. 4.0 s = 6 beats. Crossfade 0.25 s between stage loops.")
def fuse1(v, rs):
    return fuse_engine(rs, 1)


@sound("SPK_KEEP_LitFuse_Stage2", K3, loop=True, status="REVIEW", verdict="KEEP", target=-27.0,
       notes="Loop while stage = 2 (heat >= 0.5). Same engine: pulse 2 Hz, denser crackle, the fuse "
       "starts to sizzle, a breathy D tension tone. 3.0 s = 6 beats.")
def fuse2(v, rs):
    return fuse_engine(rs, 2)


@sound("SPK_KEEP_LitFuse_Stage3", K3, loop=True, status="REVIEW", verdict="REVISE", target=-23.5,
       notes="Loop while stage = 3 (heat >= 0.8). Pulse 3 Hz (the art bible's ceiling, no faster), "
       "busy crackle, a hot sizzle, a wobbling D/G# tritone and a flame whistle: unstable, not an "
       "alarm. 2.0 s = 6 beats. REVISE: check the tritone wobble and whistle are not grating over "
       "many rounds; fallback is pulse + crackle + sizzle only.")
def fuse3(v, rs):
    return fuse_engine(rs, 3)


@sound("SPK_KEEP_LitFuse_Burst", K3, rolloff="world_oneshot", status="REVIEW", verdict="KEEP",
       target=-13.0,
       notes="Burst (objective burstAt): the loudest SFX in the game. The pop is at t=0: a big "
       "paper-firework pop with a moderate low end (no explosion boom), the candle flaring, air "
       "pushed outward and paper confetti with a comic crooked bell. Duck music ~4 dB for 0.6 s.")
def burst(v, rs):
    pop = d.mix((m.paper_crack(rs, 0.8, 0.006), 0, 1.0), (m.ink_snap(rs, 1.6, 0.75, 0.4, 0.9, 45), 0, 1.0))
    boom = m.warm_thump(rs, 95, 38, 0.13, 0.7)
    flare = m.candle_fwoomp(rs, 1.0, 3200, 0.6)
    push = m.whoosh(rs, 0.7, 250, 1400, 0.12, 0.7, -3.0)
    conf = d.mix(*[(m.paper_flutter(rs, 0.5, 2200 + 300 * i, 24 + 4 * i), 0.08 + 0.17 * i, 0.5 - 0.08 * i) for i in range(4)])
    spark = m.candle_crackle(rs, 1.2, 70, 1500, 5000, density_env=[1, 0.8, 0.4, 0.1, 0])
    bell = m.small_bell(rs, hz("A5"), 1.4, 9.0, 1.2)
    x = d.mix((pop, 0, 0.9), (boom, 0, 0.6), (flare, 0.01, 0.75), (push, 0, 0.6),
              (conf, 0.04, 0.35), (spark, 0.04, 0.35), (bell, 0.18, 0.12))
    return _room(x, 0.1)


@sound("SPK_KEEP_Pumpkin_Reset", K3, rolloff="world_oneshot", status="REVIEW", verdict="KEEP", target=-22.0,
       notes="Objective.reset (out of bounds, loose 10 s, new round): a paper 'poof' where it "
       "vanishes, then the candle relighting and a settle where it reappears. Play at the home "
       "marker; for out-of-bounds also play the poof at the old position (0.0-0.3 s).")
def reset(v, rs):
    poof = d.mix((m.paper_flutter(rs, 0.3, 2400, 30), 0, 0.6), (m.whoosh(rs, 0.3, 900, 3000, 0.25, 0.9), 0, 0.5))
    fw = m.candle_fwoomp(rs, 0.45, 2200, 0.3)
    settle = m.gourd(rs, 220, 0.35, 0.5)
    chime = m.glass(rs, hz("D6"), 0.8, 1.5)
    return _room(d.mix((poof, 0, 0.8), (chime, 0.3, 0.12), (fw, 0.35, 0.6), (settle, 0.42, 0.55)), 0.1)
