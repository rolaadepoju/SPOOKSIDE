"""P1 monster presentation accents and per-monster footsteps.

Each monster has a small leitmotif made of its attack's materials, reused for selection, spawn
and the result pose, so a player learns the four identities outside combat too:
  Werewolf  low plucked D3-A3, fur, a padded thump
  Witch     the crooked G#-A bell, a broom flick
  Ghost     a glass taffy glide E5-B5
  Skeleton  a bone-xylophone run
Footsteps (audio-brief CH-01..04) are per monster, not per surface, and very quiet.
"""

from spkaudio import dsp as d
from spkaudio import materials as m
from spkaudio.registry import sound

hz = m.hz


def sel(mon):
    return {"group": "UI", "folder": f"monsters/{mon}", "spatial": False, "status": "REVIEW", "priority": "P1"}


def spawn(mon):
    return {"group": "SFX", "folder": f"monsters/{mon}", "spatial": True, "rolloff": "attack", "status": "REVIEW",
            "priority": "P1"}


def res(mon):
    return {"group": "SFX", "folder": f"monsters/{mon}", "spatial": False, "status": "REVIEW", "priority": "P1"}


def step(mon):
    return {"group": "SFX", "folder": f"monsters/{mon}", "spatial": True, "rolloff": "movement", "status": "REVIEW",
            "priority": "P1", "variants": 4, "pitch": [0.94, 1.06]}


def _room(x, wet=0.1):
    return d.lp(m.room(x, wet), 11000, 2)


def motif(rs, mon, big=1.0):
    if mon == "werewolf":
        return d.mix((m.pluck(rs, hz("D3"), 1.0, 0.4), 0, 0.6), (m.pluck(rs, hz("A3"), 1.2, 0.45), 0.12, 0.6),
                     (m.cloth(rs, 0.2, 1100, 22), 0, 0.3 * big), (m.warm_thump(rs, 120, 55, 0.05, 0.3), 0.12, 0.35 * big))
    if mon == "witch":
        return d.mix((m.swish(rs, 0.16, 1500, 4800, 2400, 0.5, 1.2), 0, 0.5 * big),
                     (m.small_bell(rs, hz("G#5"), 1.1, 9.0, 1.3), 0.1, 0.35), (m.small_bell(rs, hz("A5"), 1.2, 7.0, 1.3), 0.2, 0.35))
    if mon == "ghost":
        return d.mix((m.taffy(rs, 0.4, hz("E5"), hz("B5")), 0, 0.6), (m.glass(rs, hz("E6"), 1.0, 1.6), 0.3, 0.25),
                     (m.whoosh(rs, 0.4, 1200, 4000, 0.4, 0.8, -1.0), 0, 0.3 * big))
    return d.mix(*[(m.bone_note(rs, i, 0.8), 0.06 * k, 0.7) for k, i in enumerate([0, 2, 4, 3])])


for _mon, _title in (("werewolf", "Werewolf"), ("witch", "Witch"), ("ghost", "Ghost"), ("skeleton", "Skeleton")):

    def _sel(v, rs, mon=_mon):
        return _room(d.mix((m.ink_snap(rs, 0.6, 1.0, 0.35, 0.5, 200), 0, 0.7), (motif(rs, mon, 0.6), 0.03, 0.8)))

    def _spawn(v, rs, mon=_mon):
        poof = d.mix((m.paper_flutter(rs, 0.35, 2400, 30), 0, 0.5), (m.candle_fwoomp(rs, 0.4, 2200, 0.3), 0, 0.6))
        return _room(d.mix((poof, 0, 0.8), (motif(rs, mon, 1.0), 0.12, 0.8)), 0.08)

    def _res(v, rs, mon=_mon):
        st = m.ink_snap(rs, 1.0, 0.95, 0.4, 0.7, 120)
        tail = m.chord(rs, ["D4", "A4", "D5"], "pluck", 1.2, 0.03, 0.4)
        return _room(d.mix((motif(rs, mon, 1.2), 0, 0.9), (st, 0.25, 0.7), (tail, 0.27, 0.45)), 0.12)

    _sel.__name__, _spawn.__name__, _res.__name__ = f"{_mon}_select", f"{_mon}_spawn", f"{_mon}_result"
    sound(f"SPK_MON_{_title}_Select", sel(_mon), target=-25.0, verdict="KEEP",
          notes=f"{_title} card chosen in loadout / Locker, layered with SPK_UI_Select: the {_title}'s leitmotif.")(_sel)
    sound(f"SPK_MON_{_title}_Spawn", spawn(_mon), target=-23.0, verdict="KEEP",
          notes=f"{_title} spawns into the map (or respawns after OOB): a paper-and-candle poof, then the leitmotif.")(_spawn)
    sound(f"SPK_MON_{_title}_ResultPose", res(_mon), target=-22.0, verdict="KEEP",
          notes=f"{_title} strikes its Top 3 / results pose: the leitmotif, a rank stamp and a plucked D chord.")(_res)


@sound("SPK_MON_Werewolf_Footstep", step("werewolf"), target=-33.0, verdict="TEMP", status="PROTOTYPE",
       notes="Footstep marker (run lope): a padded paw thump and a claw tick. Rate-limit to the marker. TEMP: needs padded-paw Foley.")
def ww_step(v, rs):
    pad = d.lp(m.wood_knock(rs, 300 * rs.uniform(0.9, 1.1), 0.35, 0.15, 0.7), 1800, 2)
    claw = m.bone_clack(rs, 2600 * rs.uniform(0.9, 1.1), 0.03, 0.4)
    dirt = m.leaves(rs, 0.08, 500, [1, 0.5, 0], 1500, 5000)
    return d.mix((pad, 0, 0.8), (dirt, 0, 0.6), (claw, 0.012, 0.2))


@sound("SPK_MON_Witch_Footstep", step("witch"), target=-34.0, verdict="TEMP", status="PROTOTYPE",
       notes="Footstep marker f0/f8: a scuttle under the robe: a robe swish and a soft heel tap. TEMP: needs robe and soft-shoe Foley.")
def wi_step(v, rs):
    robe = m.cloth(rs, 0.12, 1700, 30)
    tap = d.lp(m.wood_knock(rs, 640 * rs.uniform(0.9, 1.1), 0.4, 0.12, 0.6), 3000, 2)
    return d.mix((robe, 0, 0.7), (tap, 0.03, 0.6))


@sound("SPK_MON_Ghost_Footstep", step("ghost"), target=-37.0, verdict="KEEP",
       notes="The Ghost floats, so no step: a faint glass breath on the run cycle (audio-brief CH-03). "
       "Quietest of the four; drop it entirely if it clutters.")
def gh_step(v, rs):
    air = m.whoosh(rs, 0.18, 1800, 3600, 0.4, 1.4, -1.0)
    g = m.glass(rs, hz(["E6", "B5", "E6", "G#5"][v]), 0.5, 2.0)
    return d.mix((air, 0, 0.5), (g, 0.02, 0.12))


@sound("SPK_MON_Skeleton_Footstep", step("skeleton"), target=-33.0, verdict="KEEP",
       notes="Footstep marker f0/f10: a heavy knuckle-stride knock with a dry bone click on top.")
def sk_step(v, rs):
    knock = d.lp(m.wood_knock(rs, 520 * rs.uniform(0.9, 1.1), 0.5, 0.15, 1.0), 3000, 2)
    click = m.bone_clack(rs, 2000 * rs.uniform(0.9, 1.1), 0.04, 0.8)
    return d.hp(d.mix((knock, 0, 0.7), (click, 0.004, 0.8)), 250, 2)
