"""P0 launch monster attack signatures. All 3D on the attacker (SFX), rolloff 'attack'.

Spectral lanes (docs/audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md §5), so the four attacks are
identifiable by ear without being louder than gameplay:
  Werewolf  low-mid physical      fur, claw-on-wood, padded thud
  Witch     mid/high wind + chime broom, paper, crooked bell, reversed breath
  Ghost     airy, smooth, glassy  taffy-stretched glass over soft air (no transient spikes)
  Skeleton  dry percussive        bone xylophone clacks, scatter and snap back

Timings follow the measured markers in docs/art/<monster>/<monster>-production.md.
"""

import numpy as np

from spkaudio import dsp as d
from spkaudio import materials as m
from spkaudio.registry import make_loop, sound

hz = m.hz


def base(name):
    return {"group": "SFX", "folder": f"monsters/{name}", "spatial": True, "rolloff": "attack", "status": "REVIEW"}


W, H, G, S = base("werewolf"), base("witch"), base("ghost"), base("skeleton")


def _room(x, wet=0.06):
    return d.lp(m.room(x, wet), 11000, 2)


# --- WEREWOLF · The Hunchback Hunter · Pounce ---------------------------------------------------


@sound("SPK_MON_Werewolf_Pounce_Start", W, variants=2, pitch=[0.96, 1.04], verdict="TEMP", status="PROTOTYPE", target=-21.0,
       notes="At WindupStart (0.15 s before AttackRelease / pwStart): fur and body coil, a short nasal "
       "huff (no growl), then claws bite the boards and push off at 0.15 s. REVISE: the synthesised "
       "huff is the weakest layer (may read as a sneeze); a performed breath would sell the coil. TEMP: organic coil (fur, breath) needs Foley and a performed huff.")
def ww_start(v, rs):
    coil = m.cloth(rs, 0.16, 900, 22)
    huff = d.lp(d.bp(d.coloured(0.12, rs, -2.0), 520, 1.2), 1500, 2) * d.env_ar(0.12, 0.02, 0.1, 1.5)
    push = m.warm_thump(rs, 130, 60, 0.04, 0.2)
    claw = m.scrape(rs, 0.09, 1700 + 120 * v, 130, 1.5)
    x = d.mix((coil, 0, 0.7), (huff, 0.02, 0.55), (push, 0.15, 0.35), (claw, 0.145, 0.9))
    return _room(d.hp(x, 110, 2))


@sound("SPK_MON_Werewolf_Pounce_Air", W, variants=2, pitch=[0.96, 1.04], verdict="KEEP", target=-22.0,
       notes="From AttackRelease for the 0.35 s lunge (DURATION): a low-mid air rush with fur flutter. "
       "Carrier variant (no lift) can play it at PlaybackSpeed 1.15.")
def ww_air(v, rs):
    rush = m.whoosh(rs, 0.38, 220, 950, 0.55, 0.9, -3.0)
    fur = m.cloth(rs, 0.3, 1300, 30) * 0.6
    return _room(d.mix((rush, 0, 1.0), (fur, 0.04, 0.5)), 0.04)


@sound("SPK_MON_Werewolf_Pounce_Land", W, variants=3, pitch=[0.95, 1.05], verdict="TEMP", status="PROTOTYPE", target=-19.0,
       notes="At pwEnd (or the Impact marker, +0.367 s) when it lands, hit or miss: a heavy padded "
       "thud, a dirt scuff and a claw skid. Padded: no hard click. TEMP: needs recorded padded body-fall and claw-skid Foley.")
def ww_land(v, rs):
    thud = m.warm_thump(rs, 105 * [1, 1.06, 0.95][v], 48, 0.07, 0.4)
    pad = d.lp(m.wood_knock(rs, 380, 0.35, 0.3, 0.7), 2200, 2)
    dirt = m.leaves(rs, 0.25, 800, [1, 0.7, 0.4, 0.15, 0], 1200, 5000)
    skid = m.scrape(rs, 0.16, 1500, 110, 1.4)
    x = d.mix((thud, 0, 0.45), (pad, 0, 0.7), (dirt, 0.004, 1.1), (skid, 0.03, 0.8))
    return _room(x, 0.05)


@sound("SPK_MON_Werewolf_Pounce_Hit", W, variants=2, pitch=[0.97, 1.03], rolloff="impact", verdict="TEMP", status="PROTOTYPE",
       target=-17.0,
       notes="On the authoritative knock (victim hBy/hTier 2), layered over Land: the gameplay Ink "
       "Snap plus three claw rakes (the red slash shards). TEMP: the Ink Snap layer is fine; the claw rakes want real claw/wood scrapes.")
def ww_hit(v, rs):
    snap = m.ink_snap(rs, 1.1, 0.85, 0.45, 0.9, 130)
    rk = m.rake(rs, 3, 0.04, 2100 + 150 * v)
    return _room(d.mix((snap, 0, 1.0), (rk, 0.01, 1.3)), 0.06)


# --- WITCH · The Hat That Walks · Hex Gust ------------------------------------------------------


def _reverse_breath(rs, dur=0.22):
    """A reversed whisper-like breath (formant noise with a swelling, reversed envelope). Never words."""
    x = d.breath(dur, rs, ((700, 7), (1800, 9), (2900, 10)), -1.0)
    return x * d.env_points(dur, [(0, 0), (dur * 0.85, 1), (dur, 0)]) ** 2


@sound("SPK_MON_Witch_HexGust_Cast", H, variants=2, pitch=[0.97, 1.03], verdict="KEEP", target=-21.0,
       notes="At WindupStart: the hat brim and robe gather (cloth, a reversed breath drawing in), then "
       "the release flick at 0.2 s (AttackRelease/SFX marker): a brush snap and a crooked bell.")
def wi_cast(v, rs):
    robe = m.cloth(rs, 0.2, 1600, 26)
    draw = _reverse_breath(rs, 0.2)
    flick = m.swish(rs, 0.12, 1800, 5200, 2600, 0.5, 1.2)
    bell = m.small_bell(rs, hz("G#5") * [1, 1.012][v], 0.9, 9.0, 1.2)
    charm = m.charm(rs, 3300, 0.35)
    x = d.mix((robe, 0, 0.5), (draw, 0, 0.55), (flick, 0.19, 0.8), (bell, 0.2, 0.3), (charm, 0.205, 0.08))
    return _room(d.hp(x, 180, 2), 0.08)


@sound("SPK_MON_Witch_HexGust_Travel", H, variants=2, pitch=[0.96, 1.04], verdict="KEEP", target=-21.0,
       notes="At gsFired (the cone fires instantly; there is no projectile): the hex wind sweeping the "
       "cone, a spiralling gust with paper flutter. Play at the cone's mid-point if possible.")
def wi_travel(v, rs):
    dur = 0.55
    gust = m.gust(rs, dur, 700, 2400, 2.0, 0.6)
    t = d.t_axis(dur)
    spiral = 1 + 0.35 * np.sin(2 * np.pi * (9 + 6 * t / dur) * t)
    gust = gust * spiral
    sw = m.swish(rs, 0.35, 1200, 4200, 1800, 0.55, 1.0)
    flut = m.paper_flutter(rs, 0.45, 2600, 32)
    x = d.mix((gust, 0, 0.8), (sw, 0, 0.7), (flut, 0.05, 0.45))
    return _room(d.hp(x, 250, 2), 0.06)


@sound("SPK_MON_Witch_HexGust_Impact", H, variants=2, pitch=[0.97, 1.03], rolloff="impact", verdict="KEEP",
       target=-19.0,
       notes="Gust hits a player (or nudges the pumpkin, PUMPKIN_NUDGE): the Ink Snap with a curl of "
       "paper and a hexed little bell flourish (G#-A, Lydian), never sparkly fantasy magic.")
def wi_impact(v, rs):
    snap = m.ink_snap(rs, 0.95, 1.0, 0.45, 0.75, 140)
    curl = m.paper_flutter(rs, 0.3, 3000, 36)
    b1 = m.small_bell(rs, hz("G#5"), 0.8, 9.0, 1.3)
    b2 = m.small_bell(rs, hz("A5"), 0.9, 7.0, 1.3)
    x = d.mix((snap, 0, 1.0), (curl, 0.01, 0.4), (b1, 0.02, 0.22), (b2, 0.09, 0.22))
    return _room(x, 0.08)


# --- GHOST · The Taffy Phantom · Phase Glide ----------------------------------------------------


@sound("SPK_MON_Ghost_Phase_Start", G, variants=2, pitch=[0.97, 1.03], verdict="KEEP", target=-21.0,
       notes="At WindupStart (PhaseStart lands at 0.1 s): an anticipation squash, then the body "
       "stretches like taffy in soft glass while the air pulls in. Satisfying on its own: no hit needed.")
def gh_start(v, rs):
    squash = m.ink_plip(rs, 520, 0.75, 0.06, 0.02)
    stretch = m.taffy(rs, 0.42, 410 * [1, 1.06][v], 780 * [1, 1.06][v])
    air = m.whoosh(rs, 0.45, 900, 4200, 0.3, 0.7, -1.0)
    glint = m.glass(rs, hz("E6"), 0.6, 1.8)
    x = d.mix((squash, 0, 0.35), (air, 0.03, 0.55), (stretch, 0.07, 0.7), (glint, 0.1, 0.12))
    return _room(x, 0.12)


@sound("SPK_MON_Ghost_Phase_Loop", G, loop=True, verdict="REVISE", target=-27.0,
       notes="Loop from PhaseStart to TrailOff (about 0.57 s; HEAT_MULT 2 means the carrier's fuse "
       "heats twice as fast). Fade out 80 ms at TrailOff. Smooth airy glass shimmer, 1.2 s loop. "
       "REVISE: the first pass read as plain hiss; this one carries more glass, but check by ear "
       "that it is not just 'wind'.")
def gh_loop(v, rs):
    L, X = 1.2, 0.3
    T = L + X
    t = d.t_axis(T)
    air = d.svf(d.coloured(T, rs, -1.2), 2200 * (1 + 0.3 * np.sin(2 * np.pi * 1.6667 * t)), 2.2, "bp")
    shimmer = np.zeros_like(t)
    for f, a in ((hz("E5"), 1.0), (hz("B5"), 0.6), (hz("E6") * 1.003, 0.3)):
        shimmer += a * np.sin(2 * np.pi * f * t + rs.uniform(0, 6)) * (0.7 + 0.3 * np.sin(2 * np.pi * 3.3333 * t + rs.uniform(0, 6)))
    x = air * 0.7 + shimmer * 0.16
    return make_loop(d.lp(x, 7000, 2), L, X)


@sound("SPK_MON_Ghost_Phase_End", G, variants=2, pitch=[0.97, 1.03], verdict="KEEP", target=-22.0,
       notes="At TrailOff (~0.667 s): the taffy snaps back (a falling glass glide) and a soft pop as "
       "it turns solid again, then a small settle.")
def gh_end(v, rs):
    back = m.taffy(rs, 0.2, 760, 430)
    pop = m.ink_plip(rs, 480 * [1, 1.08][v], 1.8, 0.05, 0.012)
    puff = m.whoosh(rs, 0.25, 1500, 3000, 0.2, 0.8, -1.0)
    glint = m.glass(rs, hz("B5"), 0.5, 1.8)
    x = d.mix((puff, 0, 0.4), (back, 0, 0.55), (pop, 0.17, 0.6), (glint, 0.18, 0.1))
    return _room(x, 0.12)


# --- SKELETON · The Rattle Bruiser · Rattle Apart -----------------------------------------------


@sound("SPK_MON_Skeleton_RattleApart_Start", S, variants=2, pitch=[0.97, 1.03], verdict="KEEP", target=-19.0,
       notes="At Collapse (collEnd set): the skull pops, the pieces scatter as a falling bone-xylophone "
       "clatter, the jaw chatters and a cloth flop. Comedic, never a crunch.")
def sk_start(v, rs):
    pop = m.ink_snap(rs, 0.7, 1.15, 0.25, 0.7, 250)
    scatter = m.clatter(rs, 0.32, 22, 1.0, False)
    jaw = d.mix(*[(m.bone_clack(rs, 2300 + 100 * k, 0.04, 0.8), 0.05 + 0.055 * k, 0.4) for k in range(3)])
    flop = m.cloth(rs, 0.2, 900, 18)
    x = d.mix((pop, 0, 0.7), (scatter, 0.01, 0.75), (jaw, 0, 1.0), (flop, 0.1, 0.4))
    return _room(x, 0.05)


@sound("SPK_MON_Skeleton_RattleApart_Burst", S, variants=2, pitch=[0.97, 1.03], verdict="KEEP", target=-24.0,
       notes="While collapsed (0.05-0.45 s, under the ragdoll): the loose pieces jiggling in a playful "
       "rhythmic rattle, decaying. A one-shot rather than a loop: the collapse is a fixed 0.5 s.")
def sk_burst(v, rs):
    dur = 0.42
    out = d.zeros(dur + 0.2)
    t, k = 0.0, 0
    while t < dur:
        amp = (1 - t / dur) ** 0.8
        out = d.place(out, m.bone_note(rs, [0, 2, 1, 3, 2, 4][k % 6], 0.6), t, amp * 0.6)
        if k % 2:
            out = d.place(out, m.bone_clack(rs, 2600, 0.03, 0.6), t + 0.012, amp * 0.3)
        t += 1 / (16 + 4 * np.sin(k)) * rs.uniform(0.85, 1.15)
        k += 1
    return _room(out, 0.05)


@sound("SPK_MON_Skeleton_RattleApart_Reform", S, variants=2, pitch=[0.97, 1.03], verdict="KEEP", target=-18.0,
       allow_lead=True,
       notes="Reassembly. The snap is at 0.15 s: start it 0.15 s before reasmAt (known when collapse "
       "begins) so the snap lands on Reassemble/Impact. Pieces fly back (an accelerating clatter), "
       "then a big clack-snap and the reassembly shove. Stop it if the Rattle is Broken by a heavy hit.")
def sk_reform(v, rs):
    gather = m.clatter(rs, 0.15, 14, 1.0, True)
    snap = d.mix(
        (m.bone_clack(rs, 1500, 0.08, 1.0), 0, 1.0),
        (m.bone_clack(rs, 2100, 0.06, 1.0), 0.004, 0.7),
        (m.ink_snap(rs, 1.1, 1.0, 0.0, 0.8, 120), 0, 0.8),
    )
    shove = m.whoosh(rs, 0.25, 500, 1800, 0.25, 0.9, -2.0)
    x = d.mix((gather, 0, 0.6), (snap, 0.15, 1.0), (shove, 0.15, 0.45))
    return _room(x, 0.05)
