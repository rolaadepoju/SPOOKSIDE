"""P2 music: one short motif sketch to make the direction audible. NOT a composition.

docs/audio/SPOOKSIDE_AUDIO_DIRECTION_V1.md §8 holds the music direction. This is a synthesised
sketch of the harmonic idea (D with a borrowed Bb for 'spooky' and E/D, the Lydian #4, for
'storybook magic'), on the palette the direction asks for: pizzicato, a plucked low bass,
felt-mallet comping and brushes. Real instruments and a composer would replace all of it.
"""

import numpy as np
from scipy import signal

from spkaudio import dsp as d
from spkaudio import materials as m
from spkaudio.registry import sound

hz = m.hz
BPM = 100
BEAT = 60.0 / BPM

MELODY = [
    # bar, beat, note, beats
    (0, 0, "A4", 0.5), (0, 0.5, "D5", 0.5), (0, 1, "E5", 0.5), (0, 1.5, "F#5", 1.0), (0, 3, "E5", 0.5), (0, 3.5, "D5", 0.5),
    (1, 0, "E5", 0.5), (1, 0.5, "G5", 0.5), (1, 1, "E5", 1.0), (1, 2, "C5", 1.0),
    (2, 0, "D5", 0.5), (2, 0.5, "F5", 0.5), (2, 1, "D5", 0.5), (2, 1.5, "Bb4", 1.0), (2, 3, "A4", 0.5), (2, 3.5, "Bb4", 0.5),
    (3, 0, "C#5", 1.0), (3, 1, "E5", 0.5), (3, 1.5, "A4", 1.5),
    (4, 0, "A4", 0.5), (4, 0.5, "D5", 0.5), (4, 1, "E5", 0.5), (4, 1.5, "F#5", 1.0), (4, 3, "E5", 0.5), (4, 3.5, "D5", 0.5),
    (5, 0, "G#5", 0.5), (5, 0.5, "F#5", 0.5), (5, 1, "E5", 0.5), (5, 1.5, "G#5", 1.0), (5, 3, "B5", 0.5), (5, 3.5, "A5", 0.5),
    (6, 0, "F5", 0.5), (6, 0.5, "D5", 0.5), (6, 1, "Bb4", 1.0), (6, 2, "D5", 0.5), (6, 2.5, "F5", 0.5), (6, 3, "E5", 1.0),
    (7, 0, "C#5", 0.5), (7, 0.5, "E5", 0.5), (7, 1, "A4", 0.5), (7, 1.5, "C#5", 0.5), (7, 2, "D5", 2.0),
]
# Per bar: bass root, bass fifth, comping chord.
HARMONY = [
    ("D2", "A2", ["D4", "F#4", "A4"]),
    ("D2", "G2", ["C4", "E4", "G4"]),
    ("Bb1", "F2", ["Bb3", "D4", "F4"]),
    ("A1", "E2", ["A3", "C#4", "E4"]),
    ("D2", "A2", ["D4", "F#4", "A4"]),
    ("D2", "A2", ["E4", "G#4", "B4"]),
    ("Bb1", "F2", ["Bb3", "D4", "F4"]),
    ("A1", "E2", ["A3", "C#4", "E4"]),
]


@sound("SPK_MUS_Motif_Sketch", group="Music", folder="music", spatial=False, channels=2, status="PROTOTYPE",
       verdict="TEMP", priority="P2", target=-21.0,
       notes="Direction sketch only: 8 bars at 100 BPM in D (D | C/D | Bb | A | D | E/D | Bb | A-D). "
       "Pizzicato melody, plucked low bass, felt-mallet comping, brushes. Shows the harmonic "
       "identity, not production music: synthesised instruments, no composer.")
def motif_sketch(v, rs):
    bars = len(HARMONY)
    total = bars * 4 * BEAT + 3.0
    out = np.zeros((d.n_of(total), 2))

    def at(bar, beat):
        return (bar * 4 + beat) * BEAT + rs.normal(0, 0.006)

    for bar, beat, note, beats in MELODY:
        vel = rs.uniform(0.75, 1.0) * (1.1 if beat == 0 else 1.0)
        x = m.pluck(rs, hz(note), max(0.6, beats * BEAT + 0.5), 0.5, 0.996, 4.0)
        out = d.place(out, d.pan(x, -0.2), max(0, at(bar, beat)), 0.32 * vel)
    for bar, (root, fifth, chord) in enumerate(HARMONY):
        for beat, note in ((0, root), (2, root), (2.5, fifth)):
            b = m.pluck(rs, hz(note) * 2, 0.9, 0.3, 0.993, 2.0)
            out = d.place(out, d.pan(b, 0.0), max(0, at(bar, beat)), 0.42 * rs.uniform(0.85, 1.0))
        for beat in (1, 3):
            c = m.chord(rs, chord, "mallet", 0.8, 0.012, 0.6, hard=0.3)
            out = d.place(out, d.pan(c, 0.3), max(0, at(bar, beat)), 0.12 * rs.uniform(0.8, 1.0))
        for beat in (1, 3):
            sw = m.swish(rs, 0.18, 1800, 4200, 2600, 0.7, 1.0)
            out = d.place(out, d.pan(sw, -0.4), max(0, at(bar, beat) - 0.04), 0.07)
        if bar % 2 == 1:
            wb = m.woodblock(rs, hz("A5"), 0.2, 0.6)
            out = d.place(out, d.pan(wb, 0.45), at(bar, 3.5), 0.05)
    bell = m.small_bell(rs, hz("D6"), 2.5, 6.0, 1.4)
    out = d.place(out, d.pan(bell, 0.1), at(7, 2), 0.1)
    ir = m.room_ir("night_st")
    wet = np.stack([signal.fftconvolve(out[:, c], ir[:, c])[: len(out)] for c in range(2)], 1)
    return d.lp(out + 0.22 * wet, 11000, 2)
