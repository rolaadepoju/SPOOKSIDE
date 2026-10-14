"""P0 match lifecycle, Top 3, and the Crooked Suburb map presentation slots.

All 2D. Countdown/GO/final-seconds/TIME! are SFX (gameplay-critical); menus are UI; stingers are
Music. Short cues on purpose: one stinger per moment, nothing orchestral. Hooks:
docs/audio/AUDIO_EVENT_MAP_V1.md §3.
"""

from spkaudio import dsp as d
from spkaudio import materials as m
from spkaudio.registry import sound

hz = m.hz
SFX = {"group": "SFX", "folder": "match", "spatial": False, "status": "REVIEW"}
UIG = {"group": "UI", "folder": "match", "spatial": False, "status": "REVIEW"}
MUS = {"group": "Music", "folder": "match", "spatial": False, "status": "REVIEW"}


def _room(x, wet=0.12, kind="storybook"):
    return d.lp(m.room(x, wet, kind), 10500, 2)


# --- Pre-match ----------------------------------------------------------------------------------


@sound("SPK_MATCH_Intermission_Start", UIG, verdict="KEEP", target=-27.0,
       notes="Phase Waiting / Beginner next round (NEXT_ROUND_SECONDS): a page turns and a low "
       "plucked D-A settles. Calm.")
def intermission(v, rs):
    page = m.paper_slide(rs, 0.3, 1800, 35)
    page = d.svf(page, d.env_points(0.3, [(0, 900), (0.15, 3200), (0.3, 1200)], "log"), 0.7, "lp")
    ch = m.chord(rs, ["D3", "A3", "D4"], "pluck", 1.4, 0.03, 0.6, bright=0.35)
    return _room(d.mix((page, 0, 0.6), (ch, 0.2, 0.7)))


@sound("SPK_MATCH_Loadout_Open", UIG, verdict="KEEP", target=-25.0,
       notes="Cue LoadoutSelect: a hand of monster cards fans out (three slides) and a soft bell.")
def loadout_open(v, rs):
    fan = d.mix(*[(m.paper_slide(rs, 0.09, 2300 + 250 * i, 60), i * 0.06, 0.6) for i in range(4)])
    bell = m.small_bell(rs, hz("A5"), 1.2, 6.0, 1.4)
    return _room(d.mix((fan, 0, 1.0), (bell, 0.24, 0.22)))


@sound("SPK_MATCH_Ready_All", UIG, verdict="KEEP", target=-23.0,
       notes="MatchState.Ready == Present (loadout shrinks to READY_GRACE_SECONDS): three small "
       "stamps land in a row and a plucked D-major-Lydian chord answers.")
def ready_all(v, rs):
    stamps = d.mix(*[(m.ink_snap(rs, 0.5, 1.0 + 0.05 * i, 0.4, 0.5, 220), i * 0.075, 0.7) for i in range(3)])
    ch = m.chord(rs, ["D4", "F#4", "A4", "D5"], "pluck", 1.2, 0.02, 0.6)
    return _room(d.mix((stamps, 0, 1.0), (ch, 0.2, 0.6)))


# --- Countdown and live -------------------------------------------------------------------------


def _count(rs, weight, note):
    snap = m.ink_snap(rs, weight, 0.95, 0.35, 0.6, 120)
    blk = m.woodblock(rs, hz("A5"), 0.3, 0.9)
    low = m.pluck(rs, hz(note), 0.7, 0.4)
    return _room(d.mix((snap, 0, 0.9), (blk, 0.001, 0.45), (low, 0.004, 0.35)), 0.1)


@sound("SPK_MATCH_Countdown_3", SFX, verdict="KEEP", target=-21.0,
       notes="Countdown '3' stamp on the server deadline (PhaseEndsAt - 3). Woodblock A5, pluck D3.")
def count3(v, rs):
    return _count(rs, 0.7, "D3")


@sound("SPK_MATCH_Countdown_2", SFX, verdict="KEEP", target=-20.5,
       notes="Countdown '2': the same gesture, slightly heavier, pluck F#3.")
def count2(v, rs):
    return _count(rs, 0.85, "F#3")


@sound("SPK_MATCH_Countdown_1", SFX, verdict="KEEP", target=-20.0,
       notes="Countdown '1': heaviest stamp, pluck A3. Never replays if the client snaps forward.")
def count1(v, rs):
    return _count(rs, 1.0, "A3")


@sound("SPK_MATCH_Live_Start", SFX, verdict="KEEP", target=-16.0,
       notes="GO! (phase Live after Countdown; cue MatchStart): the biggest Ink Snap, a bright D-A-D "
       "bell chord, a candle whoosh outward. Duck ambience ~3 dB for 0.8 s.")
def live_start(v, rs):
    snap = m.ink_snap(rs, 1.3, 0.9, 0.5, 0.8, 70)
    ch = m.chord(rs, ["D5", "A5", "D6"], "bell", 1.6, 0.012, 0.5, crooked=6.0, soft=1.3)
    pl = m.chord(rs, ["D3", "A3", "D4", "F#4"], "pluck", 1.2, 0.015, 0.7, bright=0.55)
    fw = m.candle_fwoomp(rs, 0.6, 3200, 0.4)
    sw = m.whoosh(rs, 0.5, 400, 2600, 0.25, 0.8)
    return _room(d.mix((snap, 0, 1.0), (pl, 0.005, 0.5), (ch, 0.01, 0.35), (fw, 0.0, 0.45), (sw, 0, 0.35)), 0.13)


@sound("SPK_MATCH_Final30", SFX, verdict="KEEP", target=-21.0,
       notes="'Last 30 seconds!' (client derives from PhaseEndsAt while Live; copy key hud.final). "
       "A crooked tower bell double-strike and a paper slide. A heads-up, not an alarm.")
def final30(v, rs):
    b1 = m.town_bell(rs, hz("A4"), 2.2, 1.0, bright=1.8)
    b2 = m.town_bell(rs, hz("A4"), 2.4, 1.0, bright=1.8)
    sl = m.paper_slide(rs, 0.2, 2200, 40)
    return _room(d.mix((sl, 0, 0.4), (b1, 0.02, 0.6), (b2, 0.36, 0.5)), 0.12, "hall")


@sound("SPK_MATCH_Final10", SFX, verdict="KEEP", target=-20.0,
       notes="Start of the final 10 s: three quickening woodblocks over a low pluck, then per-second "
       "SPK_MATCH_Final10_Tick. Escalates without beeping.")
def final10(v, rs):
    ts = [0.0, 0.16, 0.28]
    blk = d.mix(*[(m.woodblock(rs, hz(n), 0.3, 0.9), t, 0.6) for t, n in zip(ts, ["E5", "F#5", "A5"])])
    low = m.pluck(rs, hz("D3"), 1.0, 0.4)
    return _room(d.mix((blk, 0, 1.0), (low, 0.28, 0.55), (m.ink_snap(rs, 0.6, 1.0, 0.3, 0.5, 200), 0.28, 0.6)), 0.1)


@sound("SPK_MATCH_Final10_Tick", SFX, variants=2, pitch=[0.995, 1.005], verdict="KEEP", target=-27.0,
       priority="P0", notes="Once per second for the last 9 s (TEAM_MODE_HUD_REQUIREMENTS final 10 s "
       "tick). A dry low woodblock; alternate the two takes like a clock's tick-tock.")
def final10_tick(v, rs):
    return _room(d.hp(m.woodblock(rs, hz(["D5", "C#5"][v]), 0.25, 0.7), 300, 2), 0.06)


@sound("SPK_MATCH_End", SFX, verdict="KEEP", target=-16.0,
       notes="TIME! / '<NAME> WINS!' stamp (phase Ending, cue MatchEnding; 180 ms stamp, 1.5 s hold): "
       "heavy Ink Snap, a town-bell strike, and the candles snuffing (a falling breath).")
def match_end(v, rs):
    snap = m.ink_snap(rs, 1.3, 0.9, 0.5, 0.9, 90)
    bell = m.town_bell(rs, hz("D4"), 2.8, 0.9, bright=2.0)
    snuff = d.svf(d.coloured(0.7, rs, -2.0), d.glide(2600, 300, 0.7), 1.0, "lp") * d.env_ar(0.7, 0.04, 0.66, 1.6)
    return _room(d.mix((snap, 0, 1.0), (bell, 0.005, 0.55), (snuff, 0.12, 0.4)), 0.12, "hall")


# --- Top 3 (phase Podium, cue TopThree; ≈ 4 s, skippable) ---------------------------------------


def _rise(rs, dur):
    """A paper doorway sliding up 40 u: a rising paper slide that starts audibly at t=0."""
    x = m.paper_slide(rs, dur, 1800, 30)
    x = d.svf(x, d.glide(900, 3400, dur), 0.7, "lp")
    return x * d.env_points(dur, [(0, 0.5), (dur * 0.7, 1.0), (dur, 0.0)])


@sound("SPK_MATCH_Top3_Third", MUS, verdict="KEEP", target=-22.0, allow_lead=True,
       notes="3rd doorway rises: a soft creak, one candle lights, a plucked D-A dyad and a paper rank stamp.")
def top3_third(v, rs):
    cr = m.creak(rs, 0.4, 30, 18, 380)
    rise = _rise(rs, 0.38)
    fw = m.candle_fwoomp(rs, 0.35, 1800, 0.2)
    ch = m.chord(rs, ["D4", "A4"], "pluck", 1.2, 0.03, 0.7)
    st = m.ink_snap(rs, 0.6, 1.0, 0.3, 0.5, 200)
    return _room(d.mix((rise, 0, 0.5), (cr, 0, 0.55), (fw, 0.3, 0.5), (st, 0.38, 0.6), (ch, 0.4, 0.6)))


@sound("SPK_MATCH_Top3_Second", MUS, verdict="KEEP", target=-20.0, allow_lead=True,
       notes="2nd: the same gesture one step up: two candles, a D-F#-A chord, a small bell.")
def top3_second(v, rs):
    cr = m.creak(rs, 0.45, 30, 16, 360)
    rise = _rise(rs, 0.45)
    fw = d.mix((m.candle_fwoomp(rs, 0.35, 2000, 0.2), 0, 0.5), (m.candle_fwoomp(rs, 0.35, 2300, 0.2), 0.12, 0.45))
    ch = m.chord(rs, ["D4", "F#4", "A4"], "pluck", 1.4, 0.03, 0.7)
    bell = m.small_bell(rs, hz("A5"), 1.3, 6.0, 1.4)
    st = m.ink_snap(rs, 0.75, 1.0, 0.35, 0.55, 180)
    return _room(d.mix((rise, 0, 0.5), (cr, 0, 0.55), (fw, 0.3, 1.0), (st, 0.45, 0.7), (ch, 0.47, 0.65), (bell, 0.5, 0.2)), 0.13)


@sound("SPK_MATCH_Top3_First", MUS, verdict="KEEP", target=-17.0, allow_lead=True,
       notes="1st, clearly the strongest: a deeper creak, three candles lighting one by one, a "
       "heavy rank stamp, a full D-Lydian chord with a low mallet root, a bell pair and a small "
       "paper flourish. Storybook victory: no coins, no jackpot, no drop.")
def top3_first(v, rs):
    cr = m.creak(rs, 0.55, 28, 14, 330)
    rise = _rise(rs, 0.62)
    fws = d.mix(*[(m.candle_fwoomp(rs, 0.4, 2000 + 300 * i, 0.25), 0.12 * i, 0.5) for i in range(3)])
    st = m.ink_snap(rs, 1.15, 0.9, 0.45, 0.7, 90)
    root = m.mallet(rs, hz("D3"), 2.0, 0.4)
    ch = m.chord(rs, ["A3", "D4", "F#4", "A4", "D5"], "pluck", 1.8, 0.025, 0.75, bright=0.5)
    top = m.chord(rs, ["G#5", "A5"], "pluck", 1.4, 0.09, 0.4, bright=0.55)
    bells = d.mix((m.small_bell(rs, hz("D6"), 1.8, 6.0, 1.3), 0, 0.25), (m.small_bell(rs, hz("A5"), 1.8, 6.0, 1.3), 0.06, 0.2))
    fl = m.paper_flutter(rs, 0.5, 2400, 26)
    x = d.mix((rise, 0, 0.55), (cr, 0, 0.55), (fws, 0.3, 1.0), (st, 0.62, 0.9), (root, 0.63, 0.45), (ch, 0.64, 0.6),
              (top, 0.95, 0.55), (bells, 1.04, 1.0), (fl, 0.66, 0.2))
    return _room(x, 0.14)


# --- Results and exit ---------------------------------------------------------------------------


@sound("SPK_MATCH_Scoreboard", UIG, verdict="KEEP", target=-27.0,
       notes="Cue Scoreboard: the sheet slides up and rows deal in 25 ms apart (max 400 ms): a long "
       "paper slide and a quick soft deal of cards.")
def scoreboard(v, rs):
    sl = m.paper_slide(rs, 0.35, 1900, 35)
    sl = d.svf(sl, d.glide(900, 3200, 0.35), 0.7, "lp")
    deal = d.mix(*[(m.paper_flick(rs, 1.1, 0.6), 0.025 * i, 0.25 * (0.92**i)) for i in range(12)])
    return _room(d.mix((sl, 0, 0.6), (d.hp(deal, 500, 2), 0.3, 0.8)), 0.1)


@sound("SPK_MATCH_Rewards", UIG, verdict="KEEP", target=-25.0,
       notes="Cue Rewards screen opens: a candle catches and a soft bell. Individual lines use "
       "SPK_UI_Coin_Gain / XP_Gain / Reward_Unlock / Level_Up.")
def rewards(v, rs):
    fw = m.candle_fwoomp(rs, 0.45, 2200, 0.2)
    bell = m.small_bell(rs, hz("D6"), 1.4, 6.0, 1.4)
    sl = m.paper_slide(rs, 0.18, 2200, 40)
    return _room(d.mix((sl, 0, 0.5), (fw, 0.06, 0.6), (bell, 0.16, 0.25)))


@sound("SPK_MATCH_PlayNext", UIG, verdict="KEEP", target=-24.0,
       notes="Play Again / next match chosen (intent casual.playAgain): an Ink Snap and a rising "
       "plucked A-D-F#: forward motion.")
def play_next(v, rs):
    st = m.ink_snap(rs, 0.8, 1.0, 0.45, 0.6, 160)
    seq = d.mix(*[(m.pluck(rs, hz(n), 0.8, 0.5), 0.03 + 0.07 * i, 0.4) for i, n in enumerate(["A4", "D5", "F#5"])])
    return _room(d.mix((st, 0, 0.9), (seq, 0, 1.0)))


@sound("SPK_MATCH_ReturnSocial", UIG, verdict="KEEP", target=-26.0,
       notes="Back to Hub (intent hub.return, staging 'returning'): a page closes, a soft door-ish "
       "wood knock and a warm, settled low D chord.")
def return_social(v, rs):
    page = m.paper_slide(rs, 0.25, 1700, 35)
    page = d.svf(page, d.glide(3000, 900, 0.25), 0.7, "lp")
    knock = m.wood_knock(rs, 430, 1.6, 0.4, 0.9)
    ch = m.chord(rs, ["D4", "A4", "F#5"], "pluck", 1.6, 0.04, 0.6, bright=0.4)
    return _room(d.mix((page, 0, 0.6), (knock, 0.2, 0.45), (ch, 0.24, 0.6)))


# --- Crooked Suburb presentation slots (src/shared/Maps/CrookedSuburb/Audio.luau) ---------------

MAP = {"group": "Music", "folder": "match", "spatial": False, "status": "REVIEW", "priority": "P1"}


@sound("SPK_MAP_CS_IntroSting", MAP, verdict="TEMP", status="PROTOTYPE", target=-19.0,
       notes="Slot intro_sting (bus music, t=0.2 of crooked_suburb_intro): a short storybook "
       "opening on plucks, a low mallet and a breathy woodwind colour. 3 s. TEMP: music sting sketch; a composer replaces it.")
def cs_intro(v, rs):
    root = m.mallet(rs, hz("D2") * 2, 3.0, 0.35)
    line = [("A3", 0.0), ("D4", 0.22), ("E4", 0.44), ("F#4", 0.66), ("G#4", 0.88), ("A4", 1.1)]
    pl = d.mix(*[(m.pluck(rs, hz(n), 1.2, 0.45), t, 0.45) for n, t in line])
    br = m.breath_tone(rs, hz("D5"), 1.8, 0.4, 0.004)
    bell = m.small_bell(rs, hz("A5"), 2.0, 6.0, 1.4)
    return _room(d.mix((root, 0, 0.5), (pl, 0.05, 1.0), (br, 1.0, 0.12), (bell, 1.12, 0.2)), 0.16, "hall")


@sound("SPK_MAP_CS_LanternIgnite", MAP, group="SFX", verdict="KEEP", target=-21.0,
       notes="Slot lantern_ignite (bus sfx, t=1.1): the street lanterns catch one after another, "
       "receding (each later one quieter and duller).")
def cs_lanterns(v, rs):
    layers = []
    for i in range(5):
        fw = m.candle_fwoomp(rs, 0.4, 2600 - 280 * i, 0.3)
        tk = m.ceramic(rs, 1500 - 60 * i, 0.15)
        layers += [(d.lp(fw, 6000 - 700 * i, 2), 0.16 * i, 0.6 * 0.8**i), (tk, 0.16 * i, 0.1 * 0.8**i)]
    return _room(d.mix(*layers), 0.14, "hall")


@sound("SPK_MAP_CS_BellStinger", MAP, group="SFX", verdict="KEEP", target=-20.0,
       notes="Slot bell_stinger (bus sfx, t=2.0): one strike of the crooked tower bell on D4, with a "
       "high answering strike. ~4 s tail.")
def cs_bell_stinger(v, rs):
    b = m.town_bell(rs, hz("D4"), 4.0, 1.0, bright=2.0)
    hi = m.town_bell(rs, hz("A5"), 2.0, 1.5)
    return _room(d.mix((b, 0, 0.8), (hi, 0.0, 0.15)), 0.18, "hall")


@sound("SPK_MAP_CS_OutroSting", MAP, verdict="TEMP", status="PROTOTYPE", target=-20.0,
       notes="Slot outro_sting (bus music, outro t=0): the intro phrase answered downward, settling "
       "on D. 2.5 s. TEMP: music sting sketch; a composer replaces it.")
def cs_outro(v, rs):
    line = [("A4", 0.0), ("G#4", 0.2), ("F#4", 0.4), ("E4", 0.6), ("D4", 0.85)]
    pl = d.mix(*[(m.pluck(rs, hz(n), 1.2, 0.4), t, 0.45) for n, t in line])
    root = m.chord(rs, ["D3", "A3"], "mallet", 2.0, 0.03, 0.6, hard=0.3)
    return _room(d.mix((pl, 0, 1.0), (root, 0.85, 0.5)), 0.16, "hall")


@sound("SPK_MAP_CS_BellToll", MAP, group="SFX", verdict="KEEP", target=-19.0,
       notes="Slot bell_toll (bus sfx, outro t=0.4): two slow tolls of the tower bell on D4 (an A3 "
       "bell measured 2% phone-band energy, inaudible on phones). Ends the match on the town.")
def cs_bell_toll(v, rs):
    b1 = m.town_bell(rs, hz("D4"), 4.0, 0.8, bright=2.4)
    b2 = m.town_bell(rs, hz("D4"), 4.0, 0.8, bright=2.4)
    return _room(d.mix((b1, 0, 0.8), (b2, 1.6, 0.65)), 0.2, "hall")
