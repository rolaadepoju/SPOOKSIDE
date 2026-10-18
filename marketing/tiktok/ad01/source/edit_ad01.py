# SPOOKSIDE TikTok Ad #1 builder (Blender VSE, background, factory startup). Usage:
#   blender -b --factory-startup --python edit_ad01.py -- <final|clean> <out.mp4>
#   blender -b --factory-startup --python edit_ad01.py -- <final|clean> <out.wav> --mixdown
#   blender -b --factory-startup --python edit_ad01.py -- <final|clean> <out.png> --still <seconds>
#
# All picture is real SPOOKSIDE gameplay recorded from live Studio Play sessions of the capture
# place (capture.project.json): the Crooked Suburb map, the five launch monsters, the production
# simulation. Sources are 1080x1920 / 60 fps OBS recordings (see CAPTURE_NOTES.md), so every shot is
# placed 1:1, no crop. "final" adds the ad's lettering; "clean" is the same edit with no text.
import bpy, sys, os

argv = sys.argv[sys.argv.index("--") + 1:]
CUT, OUT = argv[0], argv[1]
MIXDOWN = "--mixdown" in argv
STILL = float(argv[argv.index("--still") + 1]) if "--still" in argv else None

HERE = os.path.dirname(os.path.abspath(__file__))
RAW = "C:/Users/rolaa/Videos/SPOOKSIDE_AD01_raw/"
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
LET = os.path.join(HERE, "lettering")
AUD = os.path.join(REPO, "assets", "audio", "review")
SHADE = os.path.join(REPO, "docs", "marketing", "tiktok", "2026-10-15", "source", "shade.png")
FPS = 60
W, H = 1080, 1920
TEXT = CUT == "final"

# Takes (OBS file per take; names logged in RAW/takes.log).
TAKE = {
    "burst": RAW + "AD01_2026-10-17_23-48-58.mkv",  # B2_burst_hook
    "id_werewolf": RAW + "AD01_2026-10-17_23-37-01.mkv",
    "id_witch": RAW + "AD01_2026-10-17_23-37-05.mkv",
    "id_ghost": RAW + "AD01_2026-10-17_23-37-09.mkv",
    "id_skeleton": RAW + "AD01_2026-10-17_23-37-21.mkv",
    "id_vampire": RAW + "AD01_2026-10-17_23-37-26.mkv",
    "grab": RAW + "AD01_2026-10-17_23-56-24.mkv",  # G2_grab_close
    "pounce": RAW + "AD01_2026-10-17_23-33-57.mkv",  # P2_pounce34
    "batburst": RAW + "AD01_2026-10-17_23-34-45.mkv",  # V2_batburst
    "chase": RAW + "AD01_2026-10-17_23-36-15.mkv",  # C2_chase34 (wide: the pack)
    "chase_close": RAW + "AD01_2026-10-17_23-58-31.mkv",  # C4_chase_close
    "chaos": RAW + "AD01_2026-10-17_23-38-42.mkv",  # X1_chaos
    "hero": RAW + "AD01_2026-10-17_23-57-48.mkv",  # H4_hero_close
}

scn = bpy.context.scene
scn.render.resolution_x, scn.render.resolution_y = W, H
scn.render.resolution_percentage = 100
scn.render.fps = FPS
scn.render.fps_base = 1
# Keep the game's colours: no filmic/AgX tone mapping on the edit.
scn.view_settings.view_transform = "Standard"
scn.view_settings.look = "None"
scn.view_settings.exposure = 0
scn.view_settings.gamma = 1
scn.render.ffmpeg.audio_mixrate = 48000
scn.audio_volume = 1.4  # master gain (+2.9 dB); the loudest hit peaks near -1.5 dBFS
scn.sequence_editor_create()
ed = scn.sequence_editor
seqs = ed.strips if hasattr(ed, "strips") else ed.sequences


def F(t):
    return int(round(t * FPS)) + 1


def shot(take, src_in, src_out, at, ch=1, punch=None):
    """Source seconds [src_in, src_out) of a take placed at timeline second `at` (1:1, no crop).
    punch=(t, amount): a restrained push at timeline second t (in fast, out over ~0.2 s)."""
    s = seqs.new_movie("v%d" % len(seqs), TAKE[take], ch, F(at), fit_method="ORIGINAL")
    off = int(round(src_in * FPS))
    s.frame_start = F(at) - off
    s.frame_final_start = F(at)
    s.frame_final_end = F(at + (src_out - src_in))
    if punch:
        t, amount = punch
        tr = s.transform
        for fr, k, dx in ((F(t) - 1, 1.0, 0), (F(t) + 2, 1.0 + amount, 6), (F(t) + 4, 1.0 + amount * 0.8, -5), (F(t) + 14, 1.0, 0)):
            tr.scale_x = tr.scale_y = k
            tr.offset_x = dx
            tr.keyframe_insert("scale_x", frame=fr)
            tr.keyframe_insert("scale_y", frame=fr)
            tr.keyframe_insert("offset_x", frame=fr)
    return s


def word(name, at, end, ch, width, y, x=0, tilt=0.0, stamp=True):
    """A lettering PNG stamped in (overshoot, settle), centred at (x, y) from frame centre."""
    if not TEXT:
        return None
    s = seqs.new_image("w%d" % len(seqs), os.path.join(LET, name + ".png"), ch, F(at), fit_method="ORIGINAL")
    s.frame_final_end = F(end)
    s.blend_type = "ALPHA_OVER"
    k = width / s.elements[0].orig_width
    t = s.transform
    t.offset_x, t.offset_y = x, y
    t.rotation = tilt
    if stamp:
        for fr, m in ((F(at), 1.3), (F(at) + 4, 0.95), (F(at) + 8, 1.0)):
            t.scale_x = t.scale_y = k * m
            t.keyframe_insert("scale_x", frame=fr)
            t.keyframe_insert("scale_y", frame=fr)
    else:
        t.scale_x = t.scale_y = k
    return s


def shade(at, end, ch, height=760):
    """An ink fade over the bottom of the frame so the end-card words read over the cobbles."""
    if not TEXT:
        return None
    s = seqs.new_image("shade%d" % len(seqs), SHADE, ch, F(at), fit_method="ORIGINAL")
    s.frame_final_end = F(end)
    s.blend_type = "ALPHA_OVER"
    t = s.transform
    t.scale_x = W / s.elements[0].orig_width
    t.scale_y = height / s.elements[0].orig_height
    t.offset_y = -H / 2 + height / 2
    return s


SOUND_CH = [60]


def sfx(rel, at, vol=0.8, src_in=0.0, end=None, fade_out=0.0):
    path = os.path.join(AUD, rel)
    if not os.path.exists(path):
        print("MISSING", path)
        return None
    SOUND_CH[0] = 60 + (SOUND_CH[0] - 59) % 30
    s = seqs.new_sound("s%d" % len(seqs), path, SOUND_CH[0], F(at))
    if src_in:
        off = int(round(src_in * FPS))
        s.frame_start = F(at) - off
        s.frame_final_start = F(at)
    if end is not None:
        s.frame_final_end = min(s.frame_final_end, F(end))
    s.volume = vol
    if fade_out > 0:
        e = s.frame_final_end
        s.keyframe_insert("volume", frame=max(s.frame_final_start, e - int(fade_out * FPS)))
        s.volume = 0.0
        s.keyframe_insert("volume", frame=e)
    return s


# ---------------------------------------------------------------------------------------------
# PICTURE (hard cuts)

# 0.00 HOOK: a Lit Fuse burst inside a five-monster crowd on the shrine; the Vampire vaults for it.
shot("burst", 2.05, 2.85, 0.00, punch=(0.32, 0.05))
# 0.80 WHO ARE YOU PICKING: five identity beats, 0.30 s each.
shot("id_werewolf", 1.42, 1.72, 0.80)
shot("id_witch", 1.72, 2.02, 1.10)
shot("id_ghost", 1.62, 1.92, 1.40)
shot("id_skeleton", 1.30, 1.60, 1.70)
shot("id_vampire", 1.05, 1.35, 2.00)
# 2.30 GRAB: the Witch hops the shrine, the pumpkin pops onto her, the camera swings to the front
# and she runs at the lens with the crowd behind.
shot("grab", 0.30, 2.20, 2.30)
# 4.20 POUNCE: the Werewolf lunges (Ink Snap), the pumpkin flies loose and bounces.
shot("pounce", 0.50, 2.45, 4.20, punch=(5.29, 0.06))
# 6.15 BAT BURST: the Vampire vaults over the plaza, lands on the shrine and steals it.
shot("batburst", 1.20, 3.25, 6.15)
# 8.20 CHASE: wide (the Vampire and the pack), then close (the Werewolf at her shoulder).
shot("chase", 2.30, 3.40, 8.20)
shot("chase_close", 2.55, 3.75, 9.30)
# 10.50 CONVERGE: the Ghost grabs at the shrine and the whole crowd rushes the lens.
shot("chaos", 1.55, 3.55, 10.50)
# 12.50 HERO: the Vampire holds the pumpkin on the candlelit shrine, under the moon; the others
# close in; a slow in-game push.
shot("hero", 0.30, 2.80, 12.50)
T_END = 15.00

# ---------------------------------------------------------------------------------------------
# LETTERING (final cut only)

word("who_are_you", 0.00, 2.30, 40, 800, -250, tilt=0.02)
word("picking", 0.08, 2.30, 41, 900, -440, tilt=-0.03)
shade(12.50, T_END, 39, height=980)
word("spookside", 12.62, T_END, 40, 940, 650)
word("keep_the_pumpkin", 12.95, T_END, 41, 900, -395, stamp=True)
word("drops_this_week", 13.30, T_END, 42, 800, -520, tilt=-0.02)

# ---------------------------------------------------------------------------------------------
# SOUND (project SFX only; no music). Every file is the take the owner approved on the
# 2026-10-15 listening pass (assets/audio/audio_approval_2026-10-15.json).

sfx("keep/SPK_KEEP_LitFuse_Stage2_v01.wav", 0.00, 1.4, src_in=2.2, end=0.34)
sfx("keep/SPK_KEEP_LitFuse_Burst_v01.wav", 0.30, 1.25)
sfx("monsters/werewolf/SPK_MON_Werewolf_Pounce_Air_02_v01.wav", 0.76, 1.6)
sfx("monsters/witch/SPK_MON_Witch_HexGust_Cast_02_v01.wav", 1.10, 1.6, end=1.45, fade_out=0.08)
sfx("monsters/ghost/SPK_MON_Ghost_Phase_Start_02_v01.wav", 1.40, 1.7, end=1.75, fade_out=0.08)
sfx("monsters/skeleton/SPK_MON_Skeleton_RattleApart_Start_02_v01.wav", 1.70, 1.4, end=2.05, fade_out=0.08)
sfx("monsters/werewolf/SPK_MON_Werewolf_Pounce_Air_02_v01.wav", 1.96, 1.6)
sfx("ambience/hub/SPK_AMB_Hub_DistantBell_01_v01.wav", 2.30, 3.0)
sfx("keep/SPK_KEEP_NewCarrier_01_v01.wav", 2.76, 1.2)
sfx("keep/SPK_KEEP_Carry_Start_v01.wav", 2.76, 1.8)
sfx("monsters/witch/SPK_MON_Witch_HexGust_Travel_01_v01.wav", 3.05, 1.2)
sfx("monsters/werewolf/SPK_MON_Werewolf_Spawn_v01.wav", 4.22, 1.6, end=5.0, fade_out=0.15)
sfx("monsters/werewolf/SPK_MON_Werewolf_Pounce_Air_02_v01.wav", 5.08, 1.6)
sfx("monsters/witch/SPK_MON_Witch_HexGust_Impact_02_v01.wav", 5.29, 1.4)
sfx("keep/SPK_KEEP_HeavyThrow_Release_v01.wav", 5.31, 1.1)
sfx("keep/SPK_KEEP_Pumpkin_Reset_v01.wav", 5.62, 1.0)
sfx("monsters/werewolf/SPK_MON_Werewolf_Pounce_Air_02_v01.wav", 6.38, 1.5)
sfx("monsters/witch/SPK_MON_Witch_HexGust_Travel_01_v01.wav", 6.40, 1.4)
sfx("keep/SPK_KEEP_NewCarrier_01_v01.wav", 6.75, 1.3)
sfx("keep/SPK_KEEP_LeaderChange_v01.wav", 6.90, 1.1)
sfx("keep/SPK_KEEP_LitFuse_Stage1_v01.wav", 7.10, 2.4, end=10.50, fade_out=0.3)
# Holding scores: the score ticks while the Witch, then the Vampire, carry.
for i, t in enumerate((3.30, 3.62, 3.94, 7.25, 7.57, 7.89)):
    sfx("keep/SPK_KEEP_ScoreTick_Subtle_02_v01.wav", t, 2.4)
sfx("match/SPK_MATCH_Final10_v01.wav", 8.20, 1.2)
for i, t in enumerate((8.70, 9.20, 9.70, 10.20)):
    sfx("match/SPK_MATCH_Final10_Tick_02_v01.wav", t, 1.4)
sfx("ambience/hub/SPK_AMB_Hub_WindChime_02_v01.wav", 8.20, 2.6)
sfx("keep/SPK_KEEP_NewCarrier_01_v01.wav", 10.56, 1.3)
sfx("monsters/witch/SPK_MON_Witch_HexGust_Impact_02_v01.wav", 11.35, 1.1)
sfx("monsters/skeleton/SPK_MON_Skeleton_RattleApart_Burst_02_v01.wav", 11.80, 1.4)
sfx("monsters/ghost/SPK_MON_Ghost_Phase_End_02_v01.wav", 12.05, 1.0)
sfx("match/SPK_MAP_CS_BellStinger_v01.wav", 12.52, 1.7, end=T_END, fade_out=0.6)
sfx("ui/SPK_UI_Reward_Unlock_v01.wav", 12.62, 1.2)
sfx("keep/SPK_KEEP_Regrab_SamePlayer_v01.wav", 12.95, 0.9)
sfx("keep/SPK_KEEP_Carry_Start_v01.wav", 13.30, 1.2)
scn.frame_start = 1
scn.frame_end = F(T_END) - 1
print("CUT", CUT, "seconds", T_END, "frames", scn.frame_end)

if MIXDOWN:
    bpy.ops.sound.mixdown(filepath=OUT, container="WAV", codec="PCM", format="S16", mixrate=48000, accuracy=1024)
    print("WROTE", OUT)
elif STILL is not None:
    scn.render.image_settings.file_format = "PNG"
    scn.frame_set(F(STILL))
    scn.render.filepath = OUT
    bpy.ops.render.render(write_still=True)
    print("WROTE", OUT)
else:
    r = scn.render
    try:
        r.image_settings.media_type = "VIDEO"
    except Exception:
        pass
    r.image_settings.file_format = "FFMPEG"
    r.ffmpeg.format = "MPEG4"
    r.ffmpeg.codec = "H264"
    r.ffmpeg.constant_rate_factor = "HIGH"
    r.ffmpeg.ffmpeg_preset = "GOOD"
    r.ffmpeg.gopsize = 30
    r.ffmpeg.audio_codec = "AAC"
    r.ffmpeg.audio_bitrate = 192
    r.ffmpeg.audio_channels = "STEREO"
    r.filepath = OUT
    bpy.ops.render.render(animation=True)
    print("WROTE", OUT)
