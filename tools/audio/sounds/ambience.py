"""P1 ambience: Hub, Crooked Suburb (bed + woods + town zone layers) and Beginner 'The Yard'.

Beds are stereo 2D loops on the Ambience SoundGroup. One shared gust envelope drives each bed:
wind level and brightness follow it, leaves rustle when it rises and wind chimes catch only at
its peaks, so events have a cause and the loop does not announce itself. Randomised 3D one-shots
(world emitters) sit on top at runtime. Comfort rules: no tonal drone, nothing sharp, no
recurring 'spooky' stinger, everything distant and low-passed.
"""

import numpy as np
from scipy import signal

from spkaudio import SR
from spkaudio import dsp as d
from spkaudio import materials as m
from spkaudio.registry import make_loop, sound

hz = m.hz
BED = {"group": "Ambience", "spatial": False, "loop": True, "channels": 2, "status": "REVIEW", "priority": "P1",
       "peak_ceiling": -6.0}
ONE = {"group": "Ambience", "spatial": True, "rolloff": "world_oneshot", "status": "REVIEW", "priority": "P1"}

CHIME_NOTES = ["D6", "E6", "F#6", "A6", "B6", "D7"]


# --- Building blocks (stereo) -------------------------------------------------------------------


def blend(common, sides, rho=0.55):
    """Stereo from a shared source plus per-channel detail: L/R correlation ≈ rho (not too wide)."""
    if not isinstance(sides, (list, tuple)):
        sides = [sides, sides]
    if len(sides) == 1:
        sides = [sides[0], np.roll(sides[0], d.n_of(0.37))]
    a, b = np.sqrt(rho), np.sqrt(1 - rho)
    return np.stack([a * common + b * sides[0], a * common + b * sides[1]], 1)


def gust_env(rs, dur, calm=0.35, speed=0.12):
    """Smooth random gust strength in [calm, 1]."""
    n = d.n_of(dur)
    k = int(dur * 4) + 4
    pts = rs.standard_normal(k)
    g = np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)
    g = d.lp(g, speed, 2)
    g = (g - g.min()) / (g.max() - g.min() + 1e-9)
    return calm + (1 - calm) * g**1.6


def wind(rs, dur, g, base=600.0, level=1.0, whistle=0.15, lag=0.35):
    """Stereo night wind: brown body following the gusts, a faint wandering whistle."""
    out = np.zeros((d.n_of(dur), 2))
    shift = d.n_of(lag)
    body_src = blend(d.coloured(dur, rs, -5.5), [d.coloured(dur, rs, -5.5) for _ in range(2)])
    wh_src = blend(d.coloured(dur, rs, -2.0), [d.coloured(dur, rs, -2.0) for _ in range(2)])
    t = d.t_axis(dur)
    for c in range(2):
        gc = np.roll(g, shift * c)
        body = d.svf(body_src[:, c], base * (0.45 + 0.9 * gc), 0.6, "lp") * gc**1.4
        fw = 650 * (1 + 0.2 * np.sin(2 * np.pi * 0.05 * t + 1.3)) * (0.8 + 0.4 * gc)
        wh = d.svf(wh_src[:, c], fw, 9.0, "bp") * gc**3 * whistle
        out[:, c] = (body + wh) * level
    return out


def leaves_from(rs, dur, g, level=1.0, density=420.0):
    """Leaves rustle when the gust rises (and a little at its peak)."""
    rise = np.clip(np.gradient(g) * SR * 3.0, 0, None)
    dens = np.clip(rise + 0.25 * (g - g.min()), 0, 1)
    dens = dens[:: max(1, len(dens) // 400)]
    layers = [d.fit(d.lp(m.leaves(rs, dur, density, dens, 1800, 7000), 6500, 2), dur) for _ in range(3)]
    return blend(layers[0], layers[1:]) * level


def crickets(rs, dur, voices=4, level=1.0, near=0.6):
    """A few crickets at different pitches and places, each chirping, pausing and resuming."""
    out = np.zeros((d.n_of(dur) + SR, 2))
    for i in range(voices):
        f = rs.uniform(3900, 4700)
        period = rs.uniform(0.55, 1.1)
        p = rs.uniform(-0.8, 0.8)
        amp = level * (near if i == 0 else rs.uniform(0.25, 0.6))
        t = rs.uniform(0, 2)
        on = True
        while t < dur:
            if rs.uniform() < 0.04:
                on = not on
            if on:
                pulses = int(rs.integers(3, 6))
                ch = m.cricket(rs, pulses * 0.028 + 0.03, f, pulses, 0.011, 0.017)
                ch = d.lp(ch, 5500 - 1500 * (amp < 0.4), 2)
                out = d.place(out, d.pan(ch, p), t, amp * rs.uniform(0.8, 1.0))
            t += period * rs.uniform(0.92, 1.08)
    return out[: d.n_of(dur)]


def chimes_from(rs, dur, g, level=1.0, thresh=0.82, notes=CHIME_NOTES, dist=1.0):
    """Wind chimes: a few soft tubes catch only near gust peaks. dist > 1 = further away."""
    out = np.zeros((d.n_of(dur) + 3 * SR, 2))
    hop = d.n_of(0.09)
    for i in range(0, len(g), hop):
        if g[i] > thresh and rs.uniform() < 0.22 * (g[i] - thresh) / (1 - thresh) + 0.02:
            f = hz(notes[rs.integers(0, len(notes))]) * rs.uniform(0.997, 1.003)
            x = d.modal([f, f * 2.76, f * 5.4], [1.0, 0.25, 0.06], [1.6, 0.6, 0.2], 2.5, rs, 0.002, 2.0)
            x = d.lp(x, 6000 / dist, 2)
            out = d.place(out, d.pan(x, rs.uniform(-0.5, 0.5)), i / SR, level * rs.uniform(0.3, 1.0) / dist)
    return out[: d.n_of(dur)]


def drips(rs, dur, every=(3.0, 7.0), level=1.0, f=(500, 1300)):
    """A well or gutter dripping: little bubble plips, sparse."""
    out = np.zeros((d.n_of(dur) + SR, 2))
    t = rs.uniform(0.5, 2.0)
    while t < dur:
        x = m.ink_plip(rs, rs.uniform(*f), rs.uniform(1.4, 1.9), 0.05, rs.uniform(0.008, 0.016))
        out = d.place(out, d.pan(x, rs.uniform(-0.3, 0.3)), t, level * rs.uniform(0.5, 1.0))
        if rs.uniform() < 0.3:
            t += rs.uniform(0.25, 0.5)
        else:
            t += rs.uniform(*every)
    return out[: d.n_of(dur)]


def hearth(rs, dur, level=1.0, crackle=8.0, muffle=1800.0):
    """A fire behind walls or in a chimney: soft roar and muffled pops."""
    roars = [d.lp(m.flame_bed(rs, dur, 1.0), muffle * 0.5, 2) for _ in range(3)]
    roar = blend(roars[0], roars[1:])
    pops = d.pan(d.lp(m.candle_crackle(rs, dur, crackle, 700, 2600), muffle, 2), rs.uniform(-0.3, 0.3))
    return (roar * 0.5 + pops * 0.8) * level


def distant(rs, dur, events, level=1.0, every=(6.0, 14.0)):
    """Far-off town life: knocks, a door, a clink; low-passed and placed far away."""
    out = np.zeros((d.n_of(dur) + 2 * SR, 2))
    t = rs.uniform(1.0, 4.0)
    while t < dur:
        kind = events[rs.integers(0, len(events))]
        if kind == "knock":
            x = d.mix(*[(m.wood_knock(rs, rs.uniform(260, 380), 1.5, 0.4, 0.8), k * rs.uniform(0.16, 0.22), 1.0) for k in range(int(rs.integers(2, 4)))])
        elif kind == "door":
            x = d.mix((m.creak(rs, 0.5, 30, 14, rs.uniform(300, 420)), 0, 0.6), (m.wood_knock(rs, 210, 2.0, 0.5, 1.0), 0.5, 1.0))
        elif kind == "clink":
            x = m.ceramic(rs, rs.uniform(1100, 1500), 0.3)
        else:
            x = m.creak(rs, 0.9, 20, 8, rs.uniform(350, 520))
        x = d.lp(x, 1500, 2)
        out = d.place(out, d.pan(x, rs.uniform(-0.7, 0.7)), t, level * rs.uniform(0.5, 1.0))
        t += rs.uniform(*every)
    return out[: d.n_of(dur)]


def space(x, wet=0.35):
    """Outdoor night space (stereo IR). The tail past the render is dropped; the loop crossfade covers it."""
    ir = m.room_ir("night_st")
    y = np.stack([signal.fftconvolve(x[:, c], ir[:, c])[: len(x)] for c in range(2)], 1)
    return x + wet * y


def bed(L, X, build):
    T = L + X
    x = build(T)
    return make_loop(d.lp(d.hp(x, 35, 2), 12000, 2), L, X)


# --- Beds ---------------------------------------------------------------------------------------


@sound("SPK_AMB_Hub_Bed", BED, folder="ambience/hub", target=-27.0, verdict="TEMP", status="PROTOTYPE",
       notes="Hub plaza night bed, 60 s stereo loop: soft wind, a hearth behind the walls, a well "
       "dripping now and then, distant chimes on gust peaks. Warm and safe-ish; nothing recurring "
       "spooky. Add Hub one-shots every 8-25 s at random emitters. TEMP: synthesised bed, unheard; long-session ambience should be recorded or properly generated.")
def hub_bed(v, rs):
    def build(T):
        g = gust_env(rs, T, 0.3, 0.1)
        w = wind(rs, T, g, 520, 0.55, 0.08)
        lv = leaves_from(rs, T, g, 0.10, 260)
        hr = hearth(rs, T, 0.10, 6, 1500)
        dr = drips(rs, T, (4.0, 9.0), 0.05)
        ch = chimes_from(rs, T, g, 0.035, 0.86, CHIME_NOTES, 1.6)
        return space(w + lv + hr, 0.2) + space(dr + ch, 0.6)

    return bed(60.0, 3.0, build)


@sound("SPK_AMB_CrookedSuburb_Bed", BED, folder="ambience/crooked-suburb", target=-26.0, verdict="TEMP", status="PROTOTYPE",
       notes="Crooked Suburb match bed, 60 s stereo loop (also the map's 'ambience' slot): moonlit "
       "wind with more movement, leaves on the rises, sparse far crickets, chimes on the peaks. "
       "Playful-eerie, not dead. Zone layers _Woods and _Town add on top near those areas. TEMP: synthesised bed, unheard; see the final sound-design brief.")
def cs_bed(v, rs):
    def build(T):
        g = gust_env(rs, T, 0.25, 0.14)
        w = wind(rs, T, g, 650, 0.7, 0.18)
        lv = leaves_from(rs, T, g, 0.16, 420)
        cr = crickets(rs, T, 3, 0.025, 0.5)
        ch = chimes_from(rs, T, g, 0.03, 0.84, CHIME_NOTES, 1.8)
        return space(w + lv, 0.25) + space(cr + ch, 0.55)

    return bed(60.0, 3.0, build)


@sound("SPK_AMB_CrookedSuburb_Woods", BED, folder="ambience/crooked-suburb", target=-29.0, verdict="TEMP", status="PROTOTYPE",
       notes="Zone layer near the woods' edge, 40 s stereo loop over the bed: wind in the trees "
       "(brighter, more whistle), denser leaves, closer crickets. Fade in/out by distance to the tree line. TEMP: synthesised; real night woods recordings would be stronger.")
def cs_woods(v, rs):
    def build(T):
        g = gust_env(rs, T, 0.3, 0.18)
        w = wind(rs, T, g, 900, 0.5, 0.25)
        lv = leaves_from(rs, T, g, 0.3, 700)
        cr = crickets(rs, T, 5, 0.05, 0.7)
        return space(w + lv, 0.2) + space(cr, 0.4)

    return bed(40.0, 3.0, build)


@sound("SPK_AMB_CrookedSuburb_Town", BED, folder="ambience/crooked-suburb", target=-30.0, verdict="TEMP", status="PROTOTYPE",
       notes="Zone layer among the houses, 40 s stereo loop: chimney fires behind walls, far-off "
       "doors and knocks, a clink, a weathervane creak: the town is lived in, never abandoned. TEMP: synthesised town life is thin; record or generate distant domestic sounds.")
def cs_town(v, rs):
    def build(T):
        g = gust_env(rs, T, 0.3, 0.1)
        w = wind(rs, T, g, 450, 0.25, 0.05)
        hr = hearth(rs, T, 0.18, 10, 1700)
        far = distant(rs, T, ["knock", "door", "clink", "vane"], 0.14, (5.0, 11.0))
        return space(w + hr, 0.25) + space(far, 0.7)

    return bed(40.0, 3.0, build)


@sound("SPK_AMB_Yard_Bed", BED, folder="ambience/beginner", target=-28.0, verdict="TEMP", status="PROTOTYPE",
       notes="Beginner 'The Yard' bed, 60 s stereo loop: a gentle breeze, a garden chime that rings "
       "a little more often (friendly, curious), soft crickets, a fence creak now and then. Calmer "
       "than a match. TEMP: synthesised bed, unheard.")
def yard_bed(v, rs):
    def build(T):
        g = gust_env(rs, T, 0.35, 0.08)
        w = wind(rs, T, g, 480, 0.45, 0.05)
        lv = leaves_from(rs, T, g, 0.08, 220)
        cr = crickets(rs, T, 3, 0.035, 0.6)
        ch = chimes_from(rs, T, g, 0.05, 0.75, ["D6", "F#6", "A6", "B6"], 1.2)
        fence = distant(rs, T, ["vane"], 0.08, (12.0, 22.0))
        return space(w + lv, 0.2) + space(cr + ch + fence, 0.5)

    return bed(60.0, 3.0, build)


# --- World one-shots (3D, randomised at runtime) -------------------------------------------------


def _far(x, wet=0.45, cut=3500):
    return d.lp(m.room(d.lp(x, cut, 2), wet, "night"), 9000, 2)


@sound("SPK_AMB_Hub_DistantBell", ONE, folder="ambience/hub", variants=2, pitch=[0.98, 1.02], target=-30.0,
       verdict="KEEP", notes="A far tower bell, once. At most every 60-120 s.")
def hub_bell(v, rs):
    return _far(m.town_bell(rs, hz(["D4", "A4"][v]), 4.0, 1.0, bright=1.6), 0.5, 3000)


@sound("SPK_AMB_Hub_WoodCreak", ONE, allow_lead=True, folder="ambience/hub", variants=3, pitch=[0.95, 1.05], target=-31.0,
       verdict="TEMP", status="PROTOTYPE", notes="A beam or porch board settling. Every 15-40 s at a random building emitter. TEMP: stick-slip creak model; record real wood creaks.")
def hub_creak(v, rs):
    return _far(m.creak(rs, rs.uniform(0.5, 0.9), rs.uniform(25, 40), rs.uniform(8, 16), rs.uniform(330, 480)), 0.3, 3000)


@sound("SPK_AMB_Hub_LeafRustle", ONE, allow_lead=True, folder="ambience/hub", variants=3, pitch=[0.95, 1.05], target=-31.0,
       verdict="TEMP", status="PROTOTYPE", notes="A swirl of leaves near a tree emitter. TEMP: synthesised leaves.")
def hub_leaves(v, rs):
    dur = rs.uniform(0.8, 1.4)
    env = np.concatenate([np.linspace(0, 1, 4), np.linspace(1, 0, 6)])
    return _far(m.leaves(rs, dur, 650, env, 1800, 7000), 0.2, 7000)


@sound("SPK_AMB_Hub_WindChime", ONE, folder="ambience/hub", variants=2, pitch=[0.99, 1.01], target=-31.0,
       verdict="KEEP", notes="A porch wind chime caught by a gust (D-Lydian tubes).")
def hub_chime(v, rs):
    t, layers = 0.0, []
    for _ in range(int(rs.integers(3, 6))):
        f = hz(CHIME_NOTES[rs.integers(0, len(CHIME_NOTES))])
        x = d.modal([f, f * 2.76, f * 5.4], [1.0, 0.25, 0.06], [1.4, 0.5, 0.2], 2.2, rs, 0.002, 2.0)
        layers.append((x, t, rs.uniform(0.4, 1.0)))
        t += rs.uniform(0.08, 0.3)
    return _far(d.mix(*layers), 0.35, 6000)


@sound("SPK_AMB_CrookedSuburb_SignCreak", ONE, allow_lead=True, folder="ambience/crooked-suburb", variants=2, pitch=[0.95, 1.05],
       target=-30.0, verdict="TEMP", status="PROTOTYPE", notes="A crooked shop sign swinging on its iron hooks: two slow creaks. TEMP: record a real swinging sign on iron hooks.")
def cs_sign(v, rs):
    a = m.creak(rs, 0.7, 35, 12, 520)
    b = m.creak(rs, 0.6, 30, 10, 560)
    hook = m.charm(rs, 1900, 0.3)
    return _far(d.mix((a, 0, 0.8), (hook, 0.65, 0.05), (b, 1.0, 0.6)), 0.3, 4000)


@sound("SPK_AMB_CrookedSuburb_DistantDoor", ONE, allow_lead=True, folder="ambience/crooked-suburb", variants=2, pitch=[0.96, 1.04],
       target=-31.0, verdict="TEMP", status="PROTOTYPE", notes="Somewhere a door creaks and shuts: the town is lived in. TEMP: record a real door at distance.")
def cs_door(v, rs):
    x = d.mix((m.creak(rs, 0.5, 30, 14, 380), 0, 1.0), (m.wood_knock(rs, 250, 1.6, 0.5, 1.0), 0.52, 0.6))
    return _far(x, 0.5, 2600)


# --- Beginner / The Yard: one-shots and tutorial accents ----------------------------------------


@sound("SPK_AMB_Yard_FenceCreak", ONE, allow_lead=True, folder="ambience/beginner", variants=2, pitch=[0.95, 1.05],
       target=-31.0, verdict="TEMP", status="PROTOTYPE", notes="The garden gate or fence leaning in the breeze. TEMP: record a real gate or fence creak.")
def yard_fence(v, rs):
    return _far(m.creak(rs, 0.8, 28, 12, 450), 0.25, 3500)


TUT = {"group": "UI", "folder": "ambience/beginner", "spatial": False, "status": "REVIEW", "priority": "P1"}


@sound("SPK_YARD_Tutorial_Objective", TUT, target=-25.0, verdict="KEEP",
       notes="A new FTUE objective card ('[Attack] Pounce a scarecrow'): a card placed and a curious "
       "plucked D-E-A question (unresolved, inviting). Never childish.")
def tut_objective(v, rs):
    card = m.paper_flick(rs, 1.0, 1.0)
    ph = d.mix(*[(m.pluck(rs, hz(n), 0.9, 0.45), 0.04 + 0.1 * i, 0.4) for i, n in enumerate(["D5", "E5", "A5"])])
    return m.room(d.mix((card, 0, 0.6), (ph, 0, 1.0)), 0.12)


@sound("SPK_YARD_Tutorial_StepComplete", TUT, target=-23.0, verdict="KEEP",
       notes="A tutorial step completed: an Ink Snap tick-mark and the answer to the objective's "
       "question (D-E-A resolving to F#-D).")
def tut_step(v, rs):
    snap = m.ink_snap(rs, 0.7, 1.05, 0.5, 0.55, 200)
    ph = d.mix(*[(m.pluck(rs, hz(n), 1.0, 0.5), 0.03 + 0.09 * i, 0.4) for i, n in enumerate(["F#5", "D5"])])
    bell = m.small_bell(rs, hz("D6"), 1.0, 6.0, 1.5)
    return m.room(d.mix((snap, 0, 0.9), (ph, 0, 1.0), (bell, 0.13, 0.12)), 0.12)


@sound("SPK_YARD_Tutorial_Hint", TUT, target=-30.0, verdict="KEEP",
       notes="A hint appears (idle too long): a soft glass note and a paper whisper. Gentle nudge.")
def tut_hint(v, rs):
    return m.room(d.mix((m.paper_slide(rs, 0.12, 2400, 50), 0, 0.5), (m.glass(rs, hz("A5"), 0.8, 1.6), 0.05, 0.4)), 0.14)


@sound("SPK_YARD_Scarecrow_Tumble", ONE, folder="ambience/beginner", rolloff="impact", target=-21.0, verdict="TEMP", status="PROTOTYPE",
       variants=2, pitch=[0.95, 1.05], group="SFX",
       notes="FTUE practice target: a scarecrow hit by an attack tumbles comically (straw rustle, a "
       "wooden post knock, a cloth flop). TEMP: straw and cloth want real Foley.")
def scarecrow(v, rs):
    straw = m.leaves(rs, 0.5, 900, [1, 0.8, 0.5, 0.2, 0], 1400, 6000)
    post = m.wood_knock(rs, 300 + 40 * v, 1.2, 0.3, 1.0)
    flop = m.cloth(rs, 0.3, 1000, 16)
    bonk = m.wood_knock(rs, 520, 0.8, 0.2, 0.8)
    return m.room(d.mix((post, 0, 0.8), (straw, 0.0, 0.8), (flop, 0.08, 0.6), (bonk, 0.32, 0.5)), 0.06)
