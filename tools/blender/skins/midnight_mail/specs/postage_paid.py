"""Midnight Mail, Werewolf: Postage Paid (pass tier 16, FREE track).

A repaint-only skin (no accessory mesh, no new FBX: the template is the default's with two maps swapped, like the Coin
finishes): kraft-paper tan fur with a cream chest, the harness and hump patch turned into airmail-striped canvas, two
perforated postage stamps and a postmark on the chest and a big PAID-style postmark ring on the hump.

Different from the pass's own Night Courier (dark umber fur, navy canvas, cap and satchel) and from the Coin finish Rainwalker
(wet slate): light, warm, cheerful, readable at a distance.
"""

import numpy as np

import finish_defs as fd
import finish_lib as fl
import palette as P
from finish_details import near
from finish_lib import fbm, mix, smooth

OLD = [o for o, _ in fd.FINISHES["Werewolf"]["anchors"]]
NEW = [
    "#8E7048",  # fur: kraft tan
    "#A58557",
    "#5C452E",
    "#2E2218",
    "#B7A98A",  # muzzle
    "#EADFC2",  # pale chest stays the brightest large value
    "#D3C7A5",  # rag belt / patches -> cream canvas (the airmail bars are drawn over it)
    "#E6DBBE",
    "#B3A784",
    "#6B4E30",  # leather
    "#3E232B",  # gum, small
    "#51303A",
]


def details(c, rgb, rough):
    x, y, z = c.W[:, 0], c.W[:, 1], c.W[:, 2]
    nz = c.nrm[:, 2]
    pale = near(c, "#CCB99C", 0.09, 0.05)
    canvas = np.maximum.reduce([near(c, "#44434E", 0.045, 0.03), near(c, "#716E79", 0.045, 0.03), near(c, "#3E3C44", 0.045, 0.03)])
    canvas = smooth(canvas, 0.45, 0.85) * smooth(c.H, 0.12, 0.2)  # not the dark feet
    tips = fbm(c.W, freq=20.0, octaves=2, seed=6, aniso=(1.0, 1.0, 0.07))
    guard = smooth(tips, 0.62, 0.74) * smooth(nz, -0.1, 0.6)
    rgb = mix(rgb, "#D2B685", guard * 0.18 * (1 - pale))
    # airmail bars over the canvas (harness, belt, hump patch)
    rgb, rough = P.airmail_band(c, rgb, rough, canvas, 0.0, density=26.0, slant=2.2)
    rough = rough + 0.15 * canvas
    # two perforated stamps on the chest and a postmark crossing them
    rgb, rough = P.stamp(c, rgb, rough, -0.40, 3.05, 0.50, 0.62, frame=P.OXBLOOD, mark=P.NAVY, side=-1.0)
    rgb, rough = P.stamp(c, rgb, rough, 0.18, 2.78, 0.46, 0.56, frame=P.BLUE, mark=P.OXBLOOD, side=-1.0)
    rgb, rough = P.postmark(c, rgb, rough, 0.05, 2.95, 0.40, side=-1.0, amt=0.6, lines=True, color=P.INK)
    # a big postmark ring on the hump
    rgb, rough = P.postmark(c, rgb, rough, 0.0, 4.35, 0.55, side=1.0, amt=0.7, lines=False, color=P.INK)
    return rgb, rough


SPEC = dict(
    display="Postage Paid",
    accessory="none (repaint only)",
    monster="Werewolf",
    stem="SS_Mm_Skin_Postage_Paid",
    tex_sub="pass",
    body_mat="M_Werewolf_MM_PostagePaid_Body",
    report="pass_postage_paid_report.json",
    anchors=list(zip(OLD, NEW)),
    sigma=0.075,
    details=details,
    closeup_angle=0,
    closeup_dist=1.9,
)
