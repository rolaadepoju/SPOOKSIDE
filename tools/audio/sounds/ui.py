"""P0 UI / Ink Snap family. All 2D, SoundGroup 'UI' (the existing 'Menu sounds' setting).

Tiers (docs/audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md §3):
  0 whisper   hover, focus: paper only, no ink
  1 snap      press, tab, back: crack + small stamp + a drop of ink
  2 stamp     select, Ready, success: full Ink Snap + one pitched wood/string note
  3 candle    challenge complete, reward, level up: Ink Snap + candle catch + a short D-Lydian motif
"""

from spkaudio import dsp as d
from spkaudio import materials as m
from spkaudio.registry import sound

hz = m.hz
UI = {"group": "UI", "folder": "ui", "spatial": False, "status": "REVIEW"}


def _room(x, wet=0.09):
    return d.lp(m.room(x, wet), 10000, 2)


# --- Tier 0: whisper --------------------------------------------------------------------------


@sound("SPK_UI_Hover_Subtle", **UI, variants=3, pitch=[0.97, 1.03], target=-38.0, verdict="KEEP",
       notes="Paper card lifting. Rate-limit to one per 80 ms; skip on mobile touch (no hover).")
def hover(v, rs):
    x = m.paper_slide(rs, 0.05, 3000 + 300 * v, 70)
    x = d.mix((x, 0, 1.0), (m.contact(rs, 4200, 0.0007), 0.0, 0.12))
    return _room(d.hp(x, 900, 2), 0.02)


@sound("SPK_UI_Focus_Controller", **UI, variants=3, pitch=[0.98, 1.02], target=-33.0, verdict="KEEP",
       notes="Gamepad/TV focus move: card straightens onto the candle mat plus a felt tick on D6. "
       "Louder than hover because it is the only focus feedback on console.")
def focus(v, rs):
    slide = m.paper_slide(rs, 0.07, 2400, 60)
    tick = m.mallet(rs, hz("D6") * [1.0, 1.003, 0.997][v], 0.25, 0.25, 3.0)
    x = d.mix((slide, 0, 0.8), (tick, 0.012, 0.32))
    return _room(d.hp(x, 350, 2), 0.07)


# --- Tier 1: snap ------------------------------------------------------------------------------


@sound("SPK_UI_Press_Primary", **UI, variants=3, pitch=[0.97, 1.03], target=-27.0, verdict="KEEP",
       notes="Ink Snap tier 1. Lands on the 70 ms press-in; the ink plip covers the 140 ms Back Out.")
def press_primary(v, rs):
    x = m.ink_snap(rs, weight=0.5, pitch=1.0 + 0.03 * (v - 1), plip=0.55, crack=0.5, low_cut=260)
    return _room(x, 0.07)


@sound("SPK_UI_Press_Secondary", **UI, variants=3, pitch=[0.97, 1.03], target=-30.0, verdict="KEEP",
       notes="Lighter sibling of Press_Primary: crack and a small wood knock, no ink.")
def press_secondary(v, rs):
    x = d.mix(
        (m.paper_crack(rs, 1.15), 0, 0.5),
        (m.wood_knock(rs, 740 * (1 + 0.02 * (v - 1)), 0.6, 0.12, 0.8), 0.001, 0.5),
    )
    return _room(d.hp(x, 220, 2))


@sound("SPK_UI_Back", **UI, variants=2, pitch=[0.97, 1.02], target=-30.0, verdict="KEEP",
       notes="Card slid back into the deck: falling paper slide, then a lower knock. The ink plip "
       "is reversed (falls) so Back reads as the opposite of Press.")
def back(v, rs):
    slide = m.paper_slide(rs, 0.08, 2600, 60)
    slide = d.svf(slide, d.glide(3200, 1400, 0.08), 0.8, "lp")
    plip = m.ink_plip(rs, 820, 1 / 1.6, 0.045)
    x = d.mix((slide, 0, 0.9), (m.wood_knock(rs, 560, 0.7, 0.14, 0.7), 0.05, 0.55), (plip, 0.052, 0.22))
    return _room(d.hp(x, 260, 2), 0.07)


@sound("SPK_UI_Tab", **UI, variants=3, pitch=[0.96, 1.04], target=-30.0, verdict="KEEP",
       notes="Page-tab flick. Three takes so fast tabbing does not machine-gun.")
def tab(v, rs):
    x = d.mix((m.paper_flick(rs, 1.1 + 0.05 * v, 0.8), 0, 0.9), (m.paper_slide(rs, 0.05, 3400, 80), 0.004, 0.25))
    return _room(d.hp(x, 420, 2), 0.05)


@sound("SPK_UI_Open_Panel", **UI, target=-30.0, verdict="KEEP",
       notes="Panel slides 24 u over 200 ms; the plate lands 30 ms after (UI_MOTION_V1).")
def open_panel(v, rs):
    dur = 0.2
    slide = m.paper_slide(rs, dur, 2000, 45)
    slide = d.svf(slide, d.glide(1200, 3600, dur), 0.7, "lp")
    land = m.ink_snap(rs, weight=0.35, pitch=1.05, plip=0.0, crack=0.35, low_cut=300)
    return _room(d.mix((slide, 0, 0.8), (land, 0.175, 0.7)))


@sound("SPK_UI_Close_Panel", **UI, target=-31.0, verdict="KEEP",
       notes="140 ms Quad In exit; shorter and darker than Open.")
def close_panel(v, rs):
    dur = 0.13
    slide = m.paper_slide(rs, dur, 1800, 45)
    slide = d.svf(slide, d.glide(3400, 1100, dur), 0.7, "lp")
    tuck = m.wood_knock(rs, 520, 0.6, 0.14, 0.5)
    return _room(d.hp(d.mix((slide, 0, 0.8), (tuck, 0.11, 0.4)), 260, 2), 0.07)


# --- Tier 2: stamp -----------------------------------------------------------------------------


@sound("SPK_UI_Select", **UI, variants=3, pitch=[0.98, 1.02], target=-27.0, verdict="KEEP",
       notes="Card/monster selection: Ink Snap plus a felt-mallet A5 (the 2-frame ink wipe).")
def select(v, rs):
    snap = m.ink_snap(rs, weight=0.55, pitch=1.0 + 0.02 * (v - 1), plip=0.5, low_cut=200)
    note = m.mallet(rs, hz("A5"), 0.45, 0.35)
    return _room(d.mix((snap, 0, 1.0), (note, 0.006, 0.28)), 0.1)


@sound("SPK_UI_Ready_Lock", **UI, target=-23.0, verdict="KEEP",
       notes="READY! stamp: 180 ms Back Out from 1.25, then a 60 ms settle. Heavy Ink Snap, then a "
       "plucked A3-D4 'locked in' answer with a crooked little bell.")
def ready_lock(v, rs):
    snap = m.ink_snap(rs, weight=1.0, pitch=0.92, plip=0.5, crack=0.6, low_cut=100)
    p1 = m.pluck(rs, hz("A3"), 0.6, 0.4)
    p2 = m.pluck(rs, hz("D4"), 0.9, 0.45)
    bell = m.small_bell(rs, hz("D6"), 0.9, 6.0, 1.6)
    x = d.mix((snap, 0, 1.0), (p1, 0.05, 0.35), (p2, 0.16, 0.42), (bell, 0.165, 0.09))
    return _room(x, 0.11)


@sound("SPK_UI_Success", **UI, target=-26.0, verdict="KEEP",
       notes="Moss stamp lands (180 ms): Ink Snap and a rising D5-A5 mallet pair.")
def success(v, rs):
    snap = m.ink_snap(rs, weight=0.6, pitch=1.05, plip=0.4, low_cut=200)
    a = m.mallet(rs, hz("D5"), 0.5, 0.35)
    b = m.mallet(rs, hz("A5"), 0.7, 0.35)
    return _room(d.mix((snap, 0, 1.0), (a, 0.01, 0.3), (b, 0.085, 0.34)), 0.1)


@sound("SPK_UI_Error", **UI, target=-28.0, verdict="KEEP",
       notes="Two muffled knocks a semitone apart with the ±4 u shake. Never a buzzer; always "
       "paired with the rose tone bar and a message.")
def error(v, rs):
    k1 = m.wood_knock(rs, 520, 0.9, 0.2, 0.7)
    k2 = m.wood_knock(rs, 491, 0.9, 0.25, 0.7)
    x = d.mix((k1, 0, 0.9), (k2, 0.095, 0.85), (m.paper_crack(rs, 0.7), 0.0, 0.12))
    x = d.lp(x, 4000, 2)
    return _room(d.hp(x, 220, 2), 0.07)


@sound("SPK_UI_Warning", **UI, target=-27.0, verdict="REVISE",
       notes="A heads-up, not a failure: a soft woodblock and a low breathy D4-G#4 (tritone) "
       "wobble. Pair with the amber text. REVISE: the breath tone is sine-based and may read as a "
       "synth pad; a real woodwind or bowed-glass layer would sell it.")
def warning(v, rs):
    blk = m.woodblock(rs, 640, 0.25, 0.6)
    b1 = m.breath_tone(rs, hz("D4"), 0.42, 0.25)
    b2 = m.breath_tone(rs, hz("G#4"), 0.42, 0.25)
    x = d.mix((blk, 0, 0.7), (b1, 0.02, 0.18), (b2, 0.02, 0.12))
    return _room(d.lp(d.hp(x, 220, 2), 5000, 2), 0.1)


@sound("SPK_UI_Save", **UI, target=-31.0, verdict="KEEP",
       notes="Settings saved: a paper tucked into a folio, a ceramic tick, a tiny charm.")
def save(v, rs):
    x = d.mix(
        (m.paper_slide(rs, 0.09, 2200, 50), 0, 0.6),
        (m.ceramic(rs, 1300, 0.2), 0.07, 0.3),
        (m.charm(rs, 2900, 0.3), 0.075, 0.06),
    )
    return _room(d.hp(x, 250, 2))


@sound("SPK_UI_Toast", **UI, target=-29.0, verdict="KEEP",
       notes="Toast slides in (160 ms): paper slide and a soft glass F#5. Use for MEDIUM toasts; "
       "LOW toasts may stay silent (NOTIFICATION_SYSTEM_V1).")
def toast(v, rs):
    slide = m.paper_slide(rs, 0.15, 2600, 50)
    g = m.glass(rs, hz("F#5"), 0.7, 1.4)
    return _room(d.mix((slide, 0, 0.6), (g, 0.12, 0.3)), 0.1)


@sound("SPK_UI_Countdown_Tick", **UI, variants=2, pitch=[0.995, 1.005], target=-27.0, verdict="KEEP",
       notes="Generic UI timer tick (loadout last 5 s, ready timers). A dry A5 woodblock.")
def countdown_tick(v, rs):
    x = m.woodblock(rs, hz("A5"), 0.22, 0.8)
    return _room(d.hp(x, 300, 2), 0.06)


@sound("SPK_UI_Countdown_Final", **UI, target=-24.0, verdict="KEEP",
       notes="Final UI timer beat: the tick an octave up with a crooked bell.")
def countdown_final(v, rs):
    blk = m.woodblock(rs, hz("D6"), 0.25, 0.9)
    bell = m.small_bell(rs, hz("D6"), 0.9, 5.0, 1.3)
    return _room(d.hp(d.mix((blk, 0, 0.8), (bell, 0.002, 0.25)), 250, 2), 0.1)


# --- Gains (very frequent: quiet, varied, short) ------------------------------------------------


@sound("SPK_UI_Coin_Gain", **UI, variants=4, pitch=[0.97, 1.03], target=-29.0, verdict="KEEP",
       notes="One old-metal coin set down on a wooden tray. Play 1-6 staggered 45-70 ms apart, "
       "scaled by amount (MIDNIGHT_PAPER_AND_INK §13). Low and warm; no casino sparkle.")
def coin_gain(v, rs):
    f = [1880, 2010, 2140, 1950][v]
    ring = d.modal([f, f * 1.51, f * 2.37, f * 3.1], [1.0, 0.55, 0.25, 0.1], [0.11, 0.07, 0.04, 0.025], 0.3, rs, 0.0004, 5.0)
    tray = m.wood_knock(rs, 610, 0.5, 0.1, 0.7)
    x = d.mix((ring, 0.002, 0.55), (tray, 0, 0.45), (m.contact(rs, 3800, 0.0006), 0, 0.15))
    return _room(d.lp(d.hp(x, 300, 2), 7000, 2), 0.07)


@sound("SPK_UI_XP_Gain", **UI, variants=3, pitch=[0.98, 1.02], target=-31.0, verdict="KEEP",
       notes="XP drip: a high ink plip and a glass breath. Pairs with the XP bar fill.")
def xp_gain(v, rs):
    plip = m.ink_plip(rs, [880, 940, 1000][v], 1.45, 0.05, 0.014)
    g = m.glass(rs, hz("A5") * [1, 1.122, 1.26][v], 0.45, 1.6)
    return _room(d.mix((plip, 0, 0.6), (g, 0.01, 0.18)), 0.1)


@sound("SPK_UI_Score_Gain", **UI, variants=4, pitch=[0.98, 1.02], target=-31.0, verdict="KEEP",
       notes="HUD score count-up tick with the 1.06 squash. Felt tick plus a tiny ink drop. "
       "Rate-limit to about 3 per second during a count-up.")
def score_gain(v, rs):
    tick = m.mallet(rs, hz("E5") * [1.0, 1.004, 0.996, 1.002][v], 0.22, 0.4, 2.0)
    plip = m.ink_plip(rs, 700 * [1.0, 1.03, 0.97, 1.0][v], 1.4, 0.04, 0.009)
    x = d.mix((tick, 0, 0.6), (plip, 0.004, 0.35), (m.contact(rs, 3000, 0.0006), 0, 0.08))
    return _room(d.hp(x, 300, 2), 0.06)


# --- Tier 2/3 moments ---------------------------------------------------------------------------


@sound("SPK_UI_Leader_Change", **UI, target=-26.0, verdict="KEEP",
       notes="Leader plaque flips (220 ms): a card flip whoosh and a stamp. Neutral; the local "
       "player's own lead gain/loss is SPK_KEEP_LeaderChange / _LeaderLost on top.")
def leader_change(v, rs):
    dur = 0.22
    flip = m.paper_slide(rs, dur, 2400, 40)
    flip = d.svf(flip, d.env_points(dur, [(0, 1200), (0.11, 3600), (dur, 1500)], "log"), 0.8, "lp")
    snap = m.ink_snap(rs, weight=0.55, pitch=1.0, plip=0.35, low_cut=200)
    return _room(d.mix((flip, 0, 0.7), (snap, 0.2, 0.9)), 0.1)


@sound("SPK_UI_Challenge_Progress", **UI, target=-30.0, verdict="KEEP",
       notes="'Challenge +1': a short pen tick on paper and a soft F#5 felt note.")
def challenge_progress(v, rs):
    dur = 0.07
    pen = d.svf(d.white(dur, rs), d.glide(2600, 4200, dur), 2.5, "bp")
    pen *= d.flutter(dur, rs, 400, 0.8, 0) * d.env_ar(dur, 0.01, 0.06, 1.5)
    note = m.mallet(rs, hz("F#5"), 0.4, 0.3)
    return _room(d.mix((pen, 0, 0.5), (note, 0.05, 0.4)), 0.1)


@sound("SPK_UI_Challenge_Complete", **UI, target=-23.0, verdict="KEEP",
       notes="Challenge complete: Ink Snap, a candle catch and a plucked D-F#-A rise.")
def challenge_complete(v, rs):
    snap = m.ink_snap(rs, weight=0.8, pitch=1.0, plip=0.45, low_cut=160)
    fw = m.candle_fwoomp(rs, 0.4, 1800, 0.15)
    notes = [m.pluck(rs, hz(n), 0.8, 0.45) for n in ("D5", "F#5", "A5")]
    x = d.mix((snap, 0, 0.9), (fw, 0.0, 0.35), (notes[0], 0.04, 0.3), (notes[1], 0.12, 0.3), (notes[2], 0.2, 0.36))
    return _room(x, 0.12)


@sound("SPK_UI_Reward_Unlock", **UI, target=-22.0, verdict="KEEP",
       notes="Reward reveal / claim: tile drops (240 ms), candle catches, stamp lands, crooked bell. "
       "The candle 'fwoomp' is the claim sound from MIDNIGHT_PAPER_AND_INK §13.")
def reward_unlock(v, rs):
    drop = m.paper_slide(rs, 0.22, 2000, 45)
    fw = m.candle_fwoomp(rs, 0.5, 2400, 0.25)
    snap = m.ink_snap(rs, weight=0.9, pitch=0.95, plip=0.45, low_cut=150)
    bell = m.small_bell(rs, hz("A5"), 1.4, 7.0, 1.2)
    sparkle = d.mix(*[(m.charm(rs, f, 0.35), t, 0.05) for f, t in ((3300, 0.33), (3700, 0.39))])
    x = d.mix((drop, 0, 0.45), (fw, 0.12, 0.5), (snap, 0.24, 1.0), (bell, 0.25, 0.22), (sparkle, 0, 1.0))
    return _room(x, 0.12)


@sound("SPK_UI_Level_Up", **UI, target=-21.0, verdict="KEEP",
       notes="Level up (≤ 1.2 s): the bar fills on a rising glass breath, LEVEL stamp lands, then a "
       "plucked D-Lydian answer (A4 D5 F#5 G#5-A5). Storybook, not casino.")
def level_up(v, rs):
    dur = 0.45
    fill = d.svf(d.coloured(dur, rs, -1.0), d.glide(500, 2600, dur), 4.0, "bp")
    fill *= d.env_points(dur, [(0, 0.3), (dur * 0.9, 1.0), (dur, 0.0)])
    snap = m.ink_snap(rs, weight=1.0, pitch=0.9, plip=0.5, crack=0.6, low_cut=110)
    seq = [("A4", 0.47), ("D5", 0.56), ("F#5", 0.65), ("G#5", 0.74), ("A5", 0.8)]
    layers = [(fill, 0, 0.3), (snap, 0.44, 1.0)]
    for n, t in seq:
        layers.append((m.pluck(rs, hz(n), 0.9, 0.5), t, 0.3 if n != "A5" else 0.4))
    layers.append((m.small_bell(rs, hz("A6"), 1.2, 6.0, 1.8), 0.8, 0.08))
    layers.append((m.mallet(rs, hz("D4"), 1.0, 0.3), 0.44, 0.2))
    return _room(d.mix(*layers), 0.13)


@sound("SPK_UI_MatchFound", **UI, target=-24.0, verdict="KEEP", priority="P0",
       notes="'MATCH FOUND' stamp (staging stage matchFound): soft bell per MIDNIGHT_PAPER_AND_INK §13.")
def match_found(v, rs):
    snap = m.ink_snap(rs, weight=0.7, pitch=0.95, plip=0.35, low_cut=160)
    b1 = m.small_bell(rs, hz("D5"), 1.5, 6.0, 1.3)
    b2 = m.small_bell(rs, hz("A5"), 1.3, 6.0, 1.5)
    return _room(d.mix((snap, 0, 0.8), (b1, 0.02, 0.35), (b2, 0.17, 0.3)), 0.12)
